var/global/list/clockwork_holomap_claim_overlays = list()
var/global/list/clockwork_holomap_claimed_areas = list()
var/global/list/clockwork_holomap_watchers = list()
var/global/datum/faction/clockwork/clockwork_slab_faction = null
var/global/list/clockwork_slab_records = list("conversions" = 0, "harvests" = 0)
var/global/list/clockwork_objectives_cache = list()
var/global/datum/faction/clockwork/clockwork_objectives_cache_faction = null
var/global/clockwork_objectives_cache_tick = -1
var/global/clockwork_holomap_building = FALSE
var/global/clockwork_holomap_pending = FALSE

var/global/list/clockwork_component_info = list(
	CLOCK_BELLIGERENT = list("name" = "Belligerent eye", "role" = "offense"),
	CLOCK_VANGUARD = list("name" = "Vanguard cogwheel", "role" = "defense"),
	CLOCK_GEIS = list("name" = "Geis capacitor", "role" = "binding and conversion"),
	CLOCK_REPLICANT = list("name" = "Replicant alloy", "role" = "construction"),
	CLOCK_HIEROPHANT = list("name" = "Hierophant ansible", "role" = "signals"),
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
	var/icon/items = CLOCK_SLAB_ICON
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

/datum/faction/clockwork/proc/ensure_clockwork_slab_listener()
	if(clockwork_slab_faction != src)
		clockwork_slab_faction = src
		clockwork_slab_records = list("conversions" = 0, "harvests" = 0)
		clockwork_holomap_claimed_areas = list()
		clockwork_holomap_claim_overlays = list()
	if(!has_event(/event/clockwork_area_claimed, src, nameof(src::clockwork_slab_area_claimed())))
		register_event(/event/clockwork_area_claimed, src, nameof(src::clockwork_slab_area_claimed()))
	if(!has_event(/event/clockwork_structure_changed, src, nameof(src::clockwork_slab_structure_changed())))
		register_event(/event/clockwork_structure_changed, src, nameof(src::clockwork_slab_structure_changed()))
	if(!has_event(/event/clockwork_brass_changed, src, nameof(src::clockwork_slab_brass_changed())))
		register_event(/event/clockwork_brass_changed, src, nameof(src::clockwork_slab_brass_changed()))
	if(!has_event(/event/clockwork_servant_added, src, nameof(src::clockwork_slab_servant_added())))
		register_event(/event/clockwork_servant_added, src, nameof(src::clockwork_slab_servant_added()))
	if(!has_event(/event/clockwork_harvested, src, nameof(src::clockwork_slab_harvested())))
		register_event(/event/clockwork_harvested, src, nameof(src::clockwork_slab_harvested()))

/datum/faction/clockwork/proc/clockwork_slab_area_claimed(area/A, claimed)
	if(claimed)
		clockwork_holomap_claimed_areas[A] = TRUE
	else
		clockwork_holomap_claimed_areas -= A
	clockwork_holomap_changed()

/datum/faction/clockwork/proc/clockwork_slab_structure_changed(atom/S, built)
	clockwork_holomap_changed()

/datum/faction/clockwork/proc/clockwork_slab_brass_changed(area/A)
	clockwork_holomap_changed()

/datum/faction/clockwork/proc/clockwork_slab_servant_added(datum/mind/M, source)
	if(source != CLOCK_SERVANT_SOURCE_ROUNDSTART)
		clockwork_slab_records["conversions"]++

/datum/faction/clockwork/proc/clockwork_slab_harvested(datum/mind/M)
	clockwork_slab_records["harvests"]++

/proc/clockwork_holomap_changed()
	clockwork_holomap_claim_overlays = list()
	if(clockwork_holomap_building)
		clockwork_holomap_pending = TRUE
		return
	for(var/obj/machinery/station_map/M in station_holomaps)
		if(M.holomap_datum)
			M.holomap_datum.update_clockwork_claims(M.original_zLevel)
	for(var/mob/living/carbon/C in mob_list)
		if(C.displayed_holomap)
			C.displayed_holomap.update_holomap()
	for(var/obj/item/clockwork_slab/S in clockwork_holomap_watchers)
		S.holomap_image_z = 0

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

/obj/item/clockwork_slab/ui_static_data(mob/user)
	var/list/static_data = list()
	var/list/components = list()
	for(var/id in CLOCK_COMPONENT_IDS)
		var/list/info = clockwork_component_info[id]
		components += list(list("id" = id, "name" = info["name"], "role" = info["role"]))
	static_data["components"] = components
	static_data["guide"] = clockwork_guide
	return static_data

/obj/item/clockwork_slab/ui_data(mob/user)
	var/list/data = list()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.ensure_clockwork_slab_listener()

	var/list/slab_count = list()
	var/list/pool_count = list()
	for(var/id in CLOCK_COMPONENT_IDS)
		slab_count[id] = stored_components[id]
		pool_count[id] = faction ? faction.get_components(id) : 0
	data["slab"] = slab_count
	data["pool"] = pool_count
	data["slab_capacity"] = CLOCK_SLAB_CAPACITY
	data["focus"] = get_focus()
	var/datum/role/clockwork/servant/focus_role = get_servant_role(user)
	data["focus_change_ready"] = (!focus_role || !get_focus() || focus_role.focus_change_ready_at <= world.time) ? TRUE : FALSE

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
	data["hierophant_progress"] = 0
	if(hierophant_active())
		var/hierophant_total = max(hierophant_until - hierophant_started, 1)
		data["hierophant_progress"] = clamp((hierophant_until - world.time) / hierophant_total, 0, 1)
	data["quickbind_full"] = quickbound.len >= CLOCK_QUICKBIND_MAX

	var/list/tier_unlocked = list()
	for(var/tier = CLOCK_TIER_DRIVER to CLOCK_TIER_JUDGEMENT)
		tier_unlocked["[tier]"] = faction ? (faction.tier_unlocked(tier) ? TRUE : FALSE) : (tier == CLOCK_TIER_DRIVER)

	var/cannot_recite_reason = null
	if(!isclockworkservant(user))
		cannot_recite_reason = "Only servants of Ratvar may recite scripture."
	else if(user.stat != CONSCIOUS)
		cannot_recite_reason = "You must be awake to recite."
	else if(!user.is_holding_item(src))
		cannot_recite_reason = "You must hold your slab to recite."
	else if(!faction)
		cannot_recite_reason = "The Clockwork is silent."
	var/list/invokers = list()
	var/total_weight = 0
	if(!cannot_recite_reason)
		var/datum/clockwork_scripture/gather_probe = new /datum/clockwork_scripture()
		gather_probe.invokers_max = INFINITY
		var/list/gathered = gather_probe.gather_invokers(user)
		invokers = gathered[1]
		total_weight = gathered[2]
	var/living_count = invokers.len

	initialize_clockwork_scriptures()
	var/list/scriptures = list()
	for(var/id in clockwork_scriptures)
		var/datum/clockwork_scripture/S = clockwork_scriptures[id]
		var/reason = cannot_recite_reason
		if(!reason && !tier_unlocked["[S.tier]"])
			reason = "This scripture is not yet unlocked."
		if(!reason)
			var/weight = S.living_invokers_only ? living_count : total_weight
			var/weight_cap = S.invokers_max > 0 ? S.invokers_max : S.invokers_required
			if(weight_cap > 0 && weight > weight_cap)
				weight = weight_cap
			if(weight < S.invokers_required)
				reason = "More servants or machines must join the recital."
			else if(living_count < S.min_living_invokers)
				reason = "Not enough living servants stand in the recital."
		if(!reason && S.held && length(S.held))
			for(var/component_id in S.held)
				if((pool_count[component_id] || 0) + (stored_components[component_id] || 0) < S.held[component_id])
					reason = "Not enough components remain."
					break
		if(!reason && S.consumed && length(S.consumed))
			for(var/component_id in S.consumed)
				if((pool_count[component_id] || 0) + (stored_components[component_id] || 0) < S.consumed[component_id])
					reason = "Not enough components remain."
					break
		if(!reason && S.metal_cost > 0 && !S.find_metal_stack(user, S.metal_cost))
			reason = "You need more metal."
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
			"unlocked" = tier_unlocked["[S.tier]"] ? TRUE : FALSE,
			"available" = !reason,
			"blocked_reason" = reason,
		))
	data["scripture"] = scriptures

	var/current_tier = CLOCK_TIER_DRIVER
	for(var/tier = CLOCK_TIER_JUDGEMENT to CLOCK_TIER_DRIVER step -1)
		if(tier_unlocked["[tier]"])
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

	if(clockwork_objectives_cache_faction != faction || clockwork_objectives_cache_tick != world.time)
		clockwork_objectives_cache = list()
		clockwork_objectives_cache_faction = faction
		clockwork_objectives_cache_tick = world.time
		if(faction && faction.objective_holder)
			for(var/datum/objective/O in faction.objective_holder.objectives)
				clockwork_objectives_cache += list(list("text" = O.explanation_text ? O.explanation_text : O.name, "done" = O.IsFulfilled() ? TRUE : FALSE))
	data["objectives"] = clockwork_objectives_cache

	var/ark_state = null
	var/obj/structure/clockwork/ark/ark = get_clockwork_ark()
	if(ark)
		ark_state = ark.vars["state"]
	else if(faction && ("ark_state" in faction.vars))
		ark_state = faction.vars["ark_state"]
	var/ark_text = null
	switch(ark_state)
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
	data["schism"] = get_clockwork_schism_line()
	data["records"] = list(
		"conversions" = faction ? clockwork_slab_records["conversions"] : 0,
		"harvests" = faction ? clockwork_slab_records["harvests"] : 0,
		"caches" = caches,
		"daemons" = daemons,
		"cv_progress" = clamp(cv / CLOCK_JUDGEMENT_CV, 0, 1),
	)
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
			if(world.time < next_hierophant_message)
				return TRUE
			var/message = params["message"]
			if(!istext(message))
				return TRUE
			message = trim(strip_html(message, MAX_MESSAGE_LEN))
			if(!message)
				return TRUE
			var/datum/faction/clockwork/faction = get_clockwork_faction()
			if(faction)
				faction.hierophant_send(user, message)
			next_hierophant_message = world.time + CLOCK_SLAB_HIEROPHANT_COOLDOWN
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
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.ensure_clockwork_slab_listener()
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
		stop_holomap()
		return
	if(holomap_image && holomap_image_z != T.z)
		var/image/old_image = holomap_image
		var/client/old_client = user.client
		animate(old_image, alpha = 0, time = 5, easing = LINEAR_EASING)
		spawn(5)
			if(old_client)
				old_client.images -= old_image
		holomap_image = null
		holomap_cursor = null
	if(!holomap_image)
		holomap_image_z = T.z
		holomap_image = image(extraMiniMaps[HOLOMAP_EXTRA_STATIONMAP+"_[T.z]"])
		var/icon/claims = get_clockwork_claim_overlay(T.z)
		if(claims)
			holomap_image.overlays += image(claims)
		for(var/marker_key in holomap_markers)
			var/datum/holomap_marker/marker = holomap_markers[marker_key]
			if(marker.z != T.z || !(marker.filter & CLOCK_HOLOMAP_FILTER))
				continue
			var/image/marker_image = image(marker.icon, marker.id)
			marker_image.color = marker.color
			if(map.holomap_offset_x.len >= T.z)
				marker_image.pixel_x = marker.x + marker.offset_x + map.holomap_offset_x[T.z]
				marker_image.pixel_y = marker.y + marker.offset_y + map.holomap_offset_y[T.z]
			else
				marker_image.pixel_x = marker.x + marker.offset_x
				marker_image.pixel_y = marker.y + marker.offset_y
			marker_image.appearance_flags = RESET_COLOR
			holomap_image.overlays += marker_image
		holomap_image.loc = user.hud_used.holomap_obj
		holomap_image.alpha = 0
		animate(holomap_image, alpha = 255, time = 5, easing = LINEAR_EASING)
		user.client.images |= holomap_image
		clockwork_holomap_watchers |= src
	if(!holomap_cursor)
		holomap_cursor = image(CLOCK_HOLOMAP_ICON, CLOCK_HOLOMAP_CURSOR)
	holomap_image.overlays -= holomap_cursor
	if(map.holomap_offset_x.len >= T.z)
		holomap_cursor.pixel_x = (T.x - CLOCK_HOLOMAP_CURSOR_OFFSET + map.holomap_offset_x[T.z]) * PIXEL_MULTIPLIER
		holomap_cursor.pixel_y = (T.y - CLOCK_HOLOMAP_CURSOR_OFFSET + map.holomap_offset_y[T.z]) * PIXEL_MULTIPLIER
	else
		holomap_cursor.pixel_x = (T.x - CLOCK_HOLOMAP_CURSOR_OFFSET) * PIXEL_MULTIPLIER
		holomap_cursor.pixel_y = (T.y - CLOCK_HOLOMAP_CURSOR_OFFSET) * PIXEL_MULTIPLIER
	holomap_image.overlays += holomap_cursor

/obj/item/clockwork_slab/proc/stop_holomap()
	var/mob/living/user = holomap_watcher
	var/image/old_image = holomap_image
	holomap_watcher = null
	holomap_image = null
	holomap_cursor = null
	holomap_image_z = 0
	clockwork_holomap_watchers -= src
	if(old_image)
		animate(old_image, alpha = 0, time = 5, easing = LINEAR_EASING)
		if(user && user.client)
			var/client/old_client = user.client
			spawn(5)
				if(old_client)
					old_client.images -= old_image

/proc/get_clockwork_claim_overlay(var/z)
	if(!z || clockwork_holomap_building)
		return null
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return null
	var/key = "[z]"
	if(key in clockwork_holomap_claim_overlays)
		return clockwork_holomap_claim_overlays[key] || null
	faction.ensure_clockwork_slab_listener()
	clockwork_holomap_building = TRUE
	var/icon/canvas = icon('icons/480x480.dmi', "blank")
	var/max_coord = (2 * world.view + 1) * WORLD_ICON_SIZE
	var/tinted = FALSE
	for(var/area/A in areas)
		if(isspace(A))
			continue
		var/list/turfs = A.area_turfs
		if(!turfs || !turfs.len)
			continue
		var/claimed = (A in clockwork_holomap_claimed_areas)
		var/brass = 0
		for(var/turf/T in turfs)
			if(T.z == z && T.is_clockwork_brass())
				brass++
		if(!claimed)
			if(brass > 0)
				claimed = is_clockwork_claimed(A) ? TRUE : FALSE
			if(!claimed && brass < CLOCK_HOLOMAP_TINT_THRESHOLD)
				continue
		var/color = claimed ? CLOCK_HOLOMAP_AREACOLOR_CLAIMED : CLOCK_HOLOMAP_AREACOLOR_BRASS
		for(var/turf/T in turfs)
			if(T.z != z)
				continue
			tinted = TRUE
			if(map.holomap_offset_x.len >= z)
				canvas.DrawBox(color, min(T.x+map.holomap_offset_x[z], max_coord), min(T.y+map.holomap_offset_y[z], max_coord))
			else
				canvas.DrawBox(color, T.x, T.y)
	clockwork_holomap_building = FALSE
	if(!tinted)
		clockwork_holomap_claim_overlays[key] = FALSE
		if(clockwork_holomap_pending)
			clockwork_holomap_pending = FALSE
			clockwork_holomap_changed()
		return null
	clockwork_holomap_claim_overlays[key] = canvas
	if(clockwork_holomap_pending)
		clockwork_holomap_pending = FALSE
		clockwork_holomap_changed()
	return canvas

/datum/mind_ui/clockwork_servant_hud
	uniqueID = CLOCK_SERVANT_HUD_ID
	schema_id = CLOCK_SERVANT_HUD_SCHEMA
	display_with_parent = TRUE

/datum/mind_ui/clockwork_servant_hud/proc/get_servant_slab()
	var/mob/M = mind.current
	if(!M)
		return null
	for(var/obj/item/clockwork_slab/S in M)
		return S
	var/datum/role/clockwork/servant/role = isclockworkservant(M)
	if(role && role.slab && !QDELETED(role.slab))
		return role.slab
	return null

/datum/mind_ui/clockwork_servant_hud/Valid()
	var/mob/M = mind.current
	return (M && isclockworkservant(M)) ? TRUE : FALSE

/datum/mind_ui/clockwork_servant_hud/GetSchemaData()
	var/obj/item/clockwork_slab/slab = get_servant_slab()
	return list(
		"has_slab" = slab ? TRUE : FALSE,
		"hierophant" = (slab && slab.hierophant_active()) ? TRUE : FALSE,
	)

/datum/mind_ui/clockwork_servant_hud/SchemaAct(action, list/params, mob/user)
	if(action == "open_slab")
		var/obj/item/clockwork_slab/slab = get_servant_slab()
		if(slab)
			slab.tgui_interact(user)
			return TRUE
	return ..()
