var/global/list/clockwork_holomap_claim_overlays = list()
var/global/clockwork_slab_ark_state = null

var/global/list/clockwork_component_info = list(
	CLOCK_BELLIGERENT = list("name" = "Belligerent eye", "role" = "offense", "icon" = "belligerent"),
	CLOCK_VANGUARD = list("name" = "Vanguard cogwheel", "role" = "defense", "icon" = "vanguard"),
	CLOCK_GEIS = list("name" = "Geis capacitor", "role" = "binding and conversion", "icon" = "geis"),
	CLOCK_REPLICANT = list("name" = "Replicant alloy", "role" = "construction", "icon" = "replicant"),
	CLOCK_HIEROPHANT = list("name" = "Hierophant ansible", "role" = "signals", "icon" = "hierophant"),
)

var/global/list/clockwork_guide = list(
	list(
		"title" = "Getting Started",
		"body" = "You serve Ratvar, the Clockwork Justiciar. Keep your slab in hand so it can make the components of your focus. The Recital tab holds the scripture you may speak; the Records tab tells you what the cult must do next.",
	),
	list(
		"title" = "Components",
		"body" = "Components fuel every scripture. Belligerent eyes drive offense, vanguard cogwheels defend, geis capacitors bind and convert, replicant alloy builds, and hierophant ansibles carry voices and power.",
	),
	list(
		"title" = "Scripture",
		"body" = "Every scripture lists what it holds and what it consumes. Reciting takes time and needs the listed servants beside you. Once a tier opens, it stays open.",
	),
	list(
		"title" = "Conversions",
		"body" = "Servants convert the crew with the Sigil of Submission. A held target may accept, refuse and be bound, or stay silent and join. Silicons join without a choice. The Chaplain and the implanted cannot be turned.",
	),
	list(
		"title" = "Brass and Machines",
		"body" = "Brass spreads through the station's floors, walls, airlocks and machines. Tinkerer's caches make components beside a brass wall. Integration cogs sit in APCs and drink their power.",
	),
	list(
		"title" = "Hierophant",
		"body" = "The Hierophant link lets the slab carry a servant's voice and nearby whispers to the whole cult. The Recital tab also sends a direct message to every servant.",
	),
	list(
		"title" = "Objectives",
		"body" = "Every round is scored on three goals: bring the enlightened to the shuttle, convert the station's silicons, and harvest the chosen minds.",
	),
)

/datum/asset/spritesheet/clockwork_slab
	name = CLOCK_SLAB_SPRITESHEET

/datum/asset/spritesheet/clockwork_slab/register()
	var/icon/items = 'icons/obj/clockwork/items.dmi'
	Insert("belligerent", items, "eye")
	Insert("vanguard", items, "cogwheel")
	Insert("geis", items, "capacitor")
	Insert("replicant", items, "alloy")
	Insert("hierophant", items, "ansible")
	Insert("recital", CLOCK_SLAB_TAB_ICON_PATH)
	Insert("recollection", CLOCK_SLAB_RECOLLECTION_ICON_PATH)
	Insert("records", CLOCK_SLAB_RECORDS_ICON_PATH)
	Insert("repository", CLOCK_SLAB_REPOSITORY_ICON_PATH)
	return ..()

/obj/item/clockwork_slab/ui_state(mob/user)
	return global.inventory_state

/obj/item/clockwork_slab/ui_assets(mob/user)
	return list(/datum/asset/spritesheet/clockwork_slab)

/obj/item/clockwork_slab/tgui_interact(mob/user, datum/tgui/ui)
	if(!isclockworkservant(user))
		return FALSE
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ClockworkSlab", name)
		ui.open()
		ui.set_autoupdate(TRUE)

/obj/item/clockwork_slab/ui_data(mob/user)
	var/list/data = list()
	var/datum/faction/clockwork/faction = get_clockwork_faction()

	var/list/components = list()
	var/list/slab_count = list()
	var/list/pool_count = list()
	for(var/id in CLOCK_COMPONENT_IDS)
		var/list/info = clockwork_component_info[id]
		components += list(list("id" = id, "name" = info["name"], "role" = info["role"], "icon" = info["icon"]))
		slab_count[id] = stored_components[id]
		pool_count[id] = faction ? faction.get_components(id) : 0
	data["components"] = components
	data["slab"] = slab_count
	data["pool"] = pool_count
	data["slab_capacity"] = CLOCK_SLAB_CAPACITY
	data["focus"] = get_focus()

	var/caches = 0
	var/daemons = 0
	var/obelisk_count = 0
	var/powered_machines = 0
	if(faction)
		caches = faction.count_structures(/obj/structure/clockwork/cache)
		daemons = faction.count_structures(/obj/structure/clockwork/daemon)
		obelisk_count = faction.count_structures(/obj/structure/clockwork/obelisk)
		powered_machines = faction.count_structures(/obj/structure/clockwork/mania_motor, TRUE) + faction.count_structures(/obj/structure/clockwork/mending_motor, TRUE) + faction.count_structures(/obj/structure/clockwork/interdiction_lens, TRUE) + faction.count_structures(/obj/structure/clockwork/daemon, TRUE)
	data["pool_capacity"] = CLOCK_POOL_BASE_CAPACITY + caches * CLOCK_CACHE_STORAGE

	var/production = 0
	if(production_interval)
		production = clamp(1 - (next_production - world.time) / production_interval, 0, 1)
	var/mob/living/holder = loc
	data["production"] = production
	data["production_active"] = (istype(holder) && holder.is_holding_item(src) && isclockworkservant(holder)) ? TRUE : FALSE

	data["hierophant_active"] = hierophant_active()
	if(hierophant_active())
		var/hierophant_total = max(hierophant_until - hierophant_started, 1)
		data["hierophant_progress"] = clamp((hierophant_until - world.time) / hierophant_total, 0, 1)
	else
		data["hierophant_progress"] = 0

	data["quickbound"] = quickbound.Copy()
	data["quickbind_full"] = quickbound.len >= CLOCK_QUICKBIND_MAX

	initialize_clockwork_scriptures()
	var/list/scriptures = list()
	for(var/id in clockwork_scriptures)
		var/datum/clockwork_scripture/S = clockwork_scriptures[id]
		var/blocked = S.can_recite(user, src)
		scriptures += list(list(
			"id" = S.id,
			"name" = S.name,
			"plain_role" = S.plain_role,
			"desc" = S.desc,
			"tier" = S.tier,
			"invokers" = S.invokers_required,
			"held" = S.held ? S.held : list(),
			"consumed" = S.consumed ? S.consumed : list(),
			"quickbind_allowed" = S.quickbind_allowed,
			"bound" = (S.id in quickbound),
			"unlocked" = faction ? faction.tier_unlocked(S.tier) : (S.tier == CLOCK_TIER_DRIVER),
			"available" = !blocked,
			"blocked_reason" = blocked,
		))
	data["scripture"] = scriptures

	var/current_tier = CLOCK_TIER_DRIVER
	if(faction)
		for(var/tier = CLOCK_TIER_JUDGEMENT to CLOCK_TIER_DRIVER step -1)
			if(faction.tier_unlocked(tier))
				current_tier = tier
				break
	data["tier"] = current_tier

	var/cv = faction ? faction.station_cv() : 0
	var/list/tier_progress = list()
	if(current_tier < CLOCK_TIER_JUDGEMENT)
		var/next_tier = current_tier + 1
		var/list/gate = list()
		switch(next_tier)
			if(CLOCK_TIER_SCRIPT)
				gate = list("caches" = CLOCK_SCRIPTS_CACHES, "cv" = CLOCK_SCRIPTS_CV)
			if(CLOCK_TIER_APPLICATION)
				gate = list("caches" = CLOCK_APPS_CACHES, "cv" = CLOCK_APPS_CV, "obelisks" = CLOCK_APPS_OBELISKS)
			if(CLOCK_TIER_REVENANT)
				gate = list("cv" = CLOCK_REVENANT_CV, "machines" = CLOCK_REVENANT_MACHINES)
			if(CLOCK_TIER_JUDGEMENT)
				gate = list("cv" = CLOCK_JUDGEMENT_CV)
		var/list/amounts = list("caches" = caches, "cv" = cv, "obelisks" = obelisk_count, "machines" = powered_machines)
		for(var/key in gate)
			var/goal = gate[key]
			tier_progress += list(list("key" = key, "progress" = goal ? clamp(amounts[key] / goal, 0, 1) : 1))
	data["tier_progress"] = tier_progress

	var/list/objectives = list()
	if(faction && faction.objective_holder)
		for(var/datum/objective/O in faction.objective_holder.objectives)
			objectives += list(list("text" = O.explanation_text ? O.explanation_text : O.name, "done" = O.IsFulfilled()))
	data["objectives"] = objectives

	var/ark_text = null
	switch(clockwork_slab_ark_state)
		if(CLOCK_ARK_STATE_FORMING)
			ark_text = "The Ark is taking shape."
		if(CLOCK_ARK_STATE_CHARGING)
			ark_text = "The Ark is charging."
		if(CLOCK_ARK_STATE_WAITING)
			ark_text = "The Ark awaits its offering."
		if(CLOCK_ARK_STATE_COMPLETE)
			ark_text = "Ratvar has awoken."
		if(CLOCK_ARK_STATE_DESTROYED)
			ark_text = "The Ark has been destroyed."
	data["ark"] = ark_text
	data["records"] = list("cv" = cv, "cv_progress" = clamp(cv / CLOCK_JUDGEMENT_CV, 0, 1), "caches" = caches, "daemons" = daemons)
	data["guide"] = clockwork_guide
	return data

/obj/item/clockwork_slab/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/living/user = usr
	if(!istype(user) || !isclockworkservant(user))
		return TRUE
	if(!(src in user) || user.stat != CONSCIOUS || user.incapacitated())
		return TRUE
	switch(action)
		if("recite")
			var/datum/clockwork_scripture/S = get_clockwork_scripture(params["scripture"])
			if(!S)
				return TRUE
			S.recite(user, src)
			return TRUE
		if("set_focus")
			set_focus(params["component"])
			return TRUE
		if("quickbind")
			quickbind_scripture(params["scripture"])
			return TRUE
		if("unbind")
			unbind_scripture(params["scripture"])
			return TRUE
		if("hierophant")
			var/message = params["message"]
			if(!istext(message))
				return TRUE
			message = trim(strip_html(message, MAX_MESSAGE_LEN))
			if(!message)
				return TRUE
			var/datum/faction/clockwork/faction = get_clockwork_faction()
			if(faction)
				faction.hierophant_send(user, message)
			return TRUE
	return FALSE

/obj/item/clockwork_slab/proc/toggle_holomap(mob/living/user)
	if(!istype(user) || !user.client || !user.hud_used || !user.hud_used.holomap_obj)
		return
	if(holomap_watcher)
		if(holomap_watcher == user)
			stop_holomap()
			return
		stop_holomap()
	var/turf/T = get_turf(user)
	if(!T || !((HOLOMAP_EXTRA_STATIONMAP+"_[T.z]") in extraMiniMaps))
		to_chat(user, "<span class='warning'>The slab cannot find a map of this place.</span>")
		return
	holomap_watcher = user
	update_holomap()
	if(holomap_image)
		to_chat(user, "<span class='notice'>A golden map of the station shimmers before you.</span>")

/obj/item/clockwork_slab/proc/update_holomap()
	var/mob/living/user = holomap_watcher
	if(!user || !user.client || !user.hud_used || !user.hud_used.holomap_obj || !(src in user) || user.stat == DEAD)
		stop_holomap()
		return
	var/turf/T = get_turf(user)
	if(!T || !((HOLOMAP_EXTRA_STATIONMAP+"_[T.z]") in extraMiniMaps))
		return
	if(!holomap_image || holomap_image_z != T.z)
		if(holomap_image && user.client)
			user.client.images -= holomap_image
		holomap_image_z = T.z
		holomap_image = prepare_clockwork_holomap(T.z)
		holomap_image.loc = user.hud_used.holomap_obj
		holomap_image.alpha = 0
		animate(holomap_image, alpha = 255, time = 5, easing = LINEAR_EASING)
		user.client.images |= holomap_image
		holomap_cursor = null
	if(!holomap_cursor)
		holomap_cursor = image(CLOCK_HOLOMAP_ICON, CLOCK_HOLOMAP_CURSOR)
	holomap_image.overlays -= holomap_cursor
	if(map.holomap_offset_x.len >= T.z)
		holomap_cursor.pixel_x = T.x - CLOCK_HOLOMAP_MARKER_OFFSET + map.holomap_offset_x[T.z]
		holomap_cursor.pixel_y = T.y - CLOCK_HOLOMAP_MARKER_OFFSET + map.holomap_offset_y[T.z]
	else
		holomap_cursor.pixel_x = T.x - CLOCK_HOLOMAP_MARKER_OFFSET
		holomap_cursor.pixel_y = T.y - CLOCK_HOLOMAP_MARKER_OFFSET
	holomap_image.overlays += holomap_cursor

/obj/item/clockwork_slab/proc/stop_holomap()
	var/mob/living/user = holomap_watcher
	holomap_watcher = null
	holomap_image_z = 0
	holomap_cursor = null
	if(holomap_image)
		if(user && user.client)
			user.client.images -= holomap_image
		animate(holomap_image, alpha = 0, time = 5, easing = LINEAR_EASING)
		holomap_image = null

/proc/get_clockwork_claim_overlay(var/z)
	if(!z)
		return null
	var/key = "[z]"
	if(key in clockwork_holomap_claim_overlays)
		return clockwork_holomap_claim_overlays[key]
	var/icon/canvas = icon('icons/480x480.dmi', "blank")
	var/max_coord = (2 * world.view + 1) * WORLD_ICON_SIZE
	var/list/tinted = list()
	for(var/area/A in areas)
		if(is_clockwork_claimed(A))
			for(var/turf/T in A)
				if(T.z == z)
					tinted += list(list(T, CLOCK_HOLOMAP_AREACOLOR_CLAIMED))
			continue
		var/brass = 0
		for(var/turf/T in A)
			if(T.z == z && T.is_clockwork_brass())
				brass++
		if(brass >= CLOCK_HOLOMAP_TINT_THRESHOLD)
			for(var/turf/T in A)
				if(T.z == z && T.is_clockwork_brass())
					tinted += list(list(T, CLOCK_HOLOMAP_AREACOLOR_BRASS))
	for(var/list/entry in tinted)
		var/turf/T = entry[1]
		if(map.holomap_offset_x.len >= z)
			canvas.DrawBox(entry[2], min(T.x+map.holomap_offset_x[z], max_coord), min(T.y+map.holomap_offset_y[z], max_coord))
		else
			canvas.DrawBox(entry[2], T.x, T.y)
	clockwork_holomap_claim_overlays[key] = canvas
	return canvas

/proc/refresh_clockwork_holomap_claims()
	clockwork_holomap_claim_overlays = list()
	for(var/obj/machinery/station_map/M in station_holomaps)
		if(M.holomap_datum)
			M.holomap_datum.update_clockwork_claims(M.original_zLevel)
	for(var/mob/living/carbon/C in mob_list)
		if(C.displayed_holomap)
			C.displayed_holomap.update_holomap()

/proc/prepare_clockwork_holomap(var/z)
	var/image/I = image(extraMiniMaps[HOLOMAP_EXTRA_STATIONMAP+"_[z]"])
	var/icon/claims = get_clockwork_claim_overlay(z)
	if(claims)
		I.overlays += image(claims)
	for(var/marker_key in holomap_markers)
		var/datum/holomap_marker/marker = holomap_markers[marker_key]
		if(marker.z != z || !(marker.filter & CLOCK_HOLOMAP_FILTER))
			continue
		var/image/marker_image = image(marker.icon, marker.id)
		marker_image.color = marker.color
		if(map.holomap_offset_x.len >= z)
			marker_image.pixel_x = marker.x - CLOCK_HOLOMAP_MARKER_OFFSET + map.holomap_offset_x[z]
			marker_image.pixel_y = marker.y - CLOCK_HOLOMAP_MARKER_OFFSET + map.holomap_offset_y[z]
		else
			marker_image.pixel_x = marker.x - CLOCK_HOLOMAP_MARKER_OFFSET
			marker_image.pixel_y = marker.y - CLOCK_HOLOMAP_MARKER_OFFSET
		marker_image.appearance_flags = RESET_COLOR
		I.overlays += marker_image
	return I
