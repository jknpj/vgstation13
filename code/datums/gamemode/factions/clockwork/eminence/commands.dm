/datum/action/eminence
	background_icon_state = CLOCK_EMINENCE_ACTION_BG
	button_icon = CLOCK_EMINENCE_ACTION_ICON
	icon_icon = CLOCK_EMINENCE_ACTION_ICON

/datum/action/eminence/IsAvailable()
	if(!..())
		return FALSE
	return owner && owner == clockwork_eminence

/datum/action/eminence/descend
	name = "Descend"
	desc = "Return to your body in the spire."
	button_icon_state = CLOCK_EMINENCE_DESCEND_ICON

/datum/action/eminence/descend/IsAvailable()
	if(!..())
		return FALSE
	var/mob/camera/eminence/E = owner
	return E.body && !QDELETED(E.body)

/datum/action/eminence/descend/Trigger()
	if(!IsAvailable())
		return FALSE
	var/mob/camera/eminence/E = owner
	return E.descend(FALSE)

/datum/action/eminence/command
	name = "Issue Command"
	desc = "Mark an area or give the servants an order."
	button_icon_state = CLOCK_EMINENCE_RALLY_ICON

/datum/action/eminence/command/Trigger()
	if(!IsAvailable())
		return FALSE
	var/mob/camera/eminence/E = owner
	E.issue_command(E)
	return TRUE

/datum/action/eminence/recall
	name = "Mass Recall"
	desc = "Call every servant to the Ark."
	button_icon_state = CLOCK_EMINENCE_RECALL_ICON

/datum/action/eminence/recall/IsAvailable()
	if(!..())
		return FALSE
	var/mob/camera/eminence/E = owner
	return E.can_mass_recall()

/datum/action/eminence/recall/Trigger()
	if(!IsAvailable())
		return FALSE
	var/mob/camera/eminence/E = owner
	return E.request_mass_recall()

/datum/action/eminence/holomap
	name = "Brass Holomap"
	desc = "See the station and the works of Ratvar."
	button_icon_state = CLOCK_EMINENCE_HOLOMAP_ICON

/datum/action/eminence/holomap/Trigger()
	if(!IsAvailable())
		return FALSE
	var/mob/camera/eminence/E = owner
	return E.toggle_eminence_holomap()

/obj/effect/eminence_command_marker
	name = "command marker"
	desc = "An area of importance marked by the Eminence."
	icon = CLOCK_EMINENCE_ACTION_ICON
	icon_state = CLOCK_EMINENCE_RALLY_ICON
	mouse_opacity = 0
	layer = FLY_LAYER
	anchored = TRUE
	density = FALSE
	var/timer_id = null

/obj/effect/eminence_command_marker/New(loc, marker_icon)
	..()
	if(marker_icon)
		icon_state = marker_icon
	timer_id = addtimer(new /callback(src, nameof(src::expire())), CLOCK_EMINENCE_COMMAND_MARKER_TIME, TIMER_STOPPABLE)

/obj/effect/eminence_command_marker/proc/expire()
	timer_id = null
	qdel(src)

/obj/effect/eminence_command_marker/Destroy()
	if(timer_id)
		deltimer(timer_id)
		timer_id = null
	return ..()

/obj/effect/eminence_cradle_open
	name = "opening cradle"
	desc = "The brass cradle opens."
	icon = 'icons/effects/clockwork_effects.dmi'
	icon_state = "eminence_cradle_open"
	mouse_opacity = 0
	layer = FLY_LAYER
	anchored = TRUE
	density = FALSE
	var/timer_id = null

/obj/effect/eminence_cradle_open/New()
	..()
	timer_id = addtimer(new /callback(src, nameof(src::expire())), CLOCK_EMINENCE_CRADLE_FLASH_TIME, TIMER_STOPPABLE)

/obj/effect/eminence_cradle_open/proc/expire()
	timer_id = null
	qdel(src)

/obj/effect/eminence_cradle_open/Destroy()
	if(timer_id)
		deltimer(timer_id)
		timer_id = null
	return ..()

/mob/camera/eminence/proc/issue_command(atom/A)
	if(QDELETED(src) || clockwork_eminence != src)
		return FALSE
	var/list/commands
	if(!A || A == src)
		commands = list("Defend the Ark", "Advance", "Retreat", "Build Defenses", "Repair Defenses")
	else
		commands = list("Rally Here", "Defend Here", "Avoid This Area", "Build Here", "Repair Here")
	var/choice = input(src, "Choose a command to issue to your servants!", "Issue Command") as null|anything in commands
	if(!choice || QDELETED(src) || clockwork_eminence != src)
		return FALSE
	var/atom/command_location = (A && A != src && !QDELETED(A)) ? A : src
	var/turf/marker_turf = get_turf(command_location) || get_turf(src)
	if(!marker_turf)
		return FALSE
	var/command_text
	var/marker_icon
	switch(choice)
		if("Defend the Ark")
			command_text = "The Eminence orders immediate defense of the Ark!"
			marker_icon = CLOCK_EMINENCE_REINFORCE_ICON
		if("Advance")
			command_text = "The Eminence commands you push forward!"
			marker_icon = CLOCK_EMINENCE_RALLY_ICON
		if("Retreat")
			command_text = "The Eminence has sounded the retreat! Fall back!"
			marker_icon = CLOCK_EMINENCE_AVOID_ICON
		if("Build Defenses")
			command_text = "The Eminence orders defenses built up!"
			marker_icon = CLOCK_EMINENCE_REINFORCE_ICON
		if("Repair Defenses")
			command_text = "The Eminence orders repairs made!"
			marker_icon = CLOCK_EMINENCE_REPAIR_ICON
		if("Rally Here")
			command_text = "The Eminence orders an offensive rally here, to the GETDIR!"
			marker_icon = CLOCK_EMINENCE_RALLY_ICON
		if("Defend Here")
			command_text = "The Eminence orders this area held, to the GETDIR!"
			marker_icon = CLOCK_EMINENCE_REINFORCE_ICON
		if("Avoid This Area")
			command_text = "The Eminence marks the area to the GETDIR as dangerous and to be avoided!"
			marker_icon = CLOCK_EMINENCE_AVOID_ICON
		if("Build Here")
			command_text = "The Eminence orders defenses built here, to the GETDIR!"
			marker_icon = CLOCK_EMINENCE_REINFORCE_ICON
		if("Repair Here")
			command_text = "The Eminence orders repairs here, to the GETDIR!"
			marker_icon = CLOCK_EMINENCE_REPAIR_ICON
	if(!command_text)
		return FALSE
	new /obj/effect/eminence_command_marker(marker_turf, marker_icon)
	var/datum/faction/clockwork/faction = clockwork_faction || get_clockwork_faction()
	if(!faction)
		return TRUE
	var/location_command = (A && A != src)
	for(var/datum/role/clockwork/servant/R in faction.members)
		var/mob/M = R.antag ? R.antag.current : null
		if(!M || !M.client || !(isliving(M) || istype(M, /mob/camera/eminence)))
			continue
		var/text = command_text
		if(location_command)
			var/direction = get_dir(M, command_location)
			var/dir_text = direction ? dir2text(direction) : "your tile"
			text = replacetext(text, "GETDIR", dir_text)
		to_chat(M, "<span class='large_brass'>[text]</span>")
		M.playsound_local(get_turf(M), 'sound/machines/clockcult/eminence_command.ogg', CLOCK_EMINENCE_SOUND_VOLUME, FALSE, 0, 0, FALSE)
	return TRUE

/mob/camera/eminence/proc/toggle_superheated_wall(turf/simulated/wall/W)
	if(QDELETED(src) || !istype(W))
		return FALSE
	if(!istype(W, /turf/simulated/wall/mineral/clockwork) && !istype(W, /turf/simulated/wall/r_wall/mineral/clockwork))
		return FALSE
	for(var/turf/old in clockwork_superheated_walls)
		if(QDELETED(old) || !old.loc)
			clockwork_superheated_walls -= old
	if(W in clockwork_superheated_walls)
		clockwork_superheated_walls -= W
		W.set_light(0)
		to_chat(src, "<span class='neovgre_small'>You cool [W].</span>")
		return TRUE
	if(clockwork_superheated_walls.len >= CLOCK_EMINENCE_SUPERHEAT_MAX)
		to_chat(src, "<span class='warning'>You are already holding as many walls hot as you can!</span>")
		return FALSE
	clockwork_superheated_walls += W
	W.set_light(CLOCK_EMINENCE_SUPERHEAT_LIGHT_RANGE, CLOCK_EMINENCE_SUPERHEAT_LIGHT_POWER, CLOCK_EMINENCE_SUPERHEAT_COLOR)
	to_chat(src, "<span class='neovgre_small'>You superheat [W].</span>")
	return TRUE

/turf/simulated/wall/mineral/clockwork/dismantle_wall(devastated = 0, explode = 0)
	if(!explode && (src in clockwork_superheated_walls))
		return
	clockwork_superheated_walls -= src
	return ..()

/turf/simulated/wall/r_wall/mineral/clockwork/dismantle_wall(devastated = 0, explode = 0)
	if(!explode && (src in clockwork_superheated_walls))
		return
	clockwork_superheated_walls -= src
	return ..()

/mob/camera/eminence/proc/can_mass_recall()
	if(QDELETED(src) || clockwork_eminence != src)
		return FALSE
	if(recalls_used >= CLOCK_EMINENCE_RECALLS || recall_pending)
		return FALSE
	var/obj/structure/clockwork/ark/ark = get_clockwork_ark()
	if(!ark)
		return FALSE
	if(ark_state == CLOCK_ARK_STATE_COMPLETE || ark_state == CLOCK_ARK_STATE_DESTROYED)
		return FALSE
	return TRUE

/mob/camera/eminence/proc/request_mass_recall()
	if(!can_mass_recall())
		var/obj/structure/clockwork/ark/ark_check = get_clockwork_ark()
		if(!ark_check)
			to_chat(src, "<span class='warning'>There is no Ark to recall to!</span>")
		else
			to_chat(src, "<span class='warning'>The Ark can no longer recall!</span>")
		return FALSE
	if(alert(src, "Initiate mass recall?", "Mass Recall", "Yes", "No") != "Yes")
		return FALSE
	if(QDELETED(src) || clockwork_eminence != src || !can_mass_recall())
		return FALSE
	return mass_recall()

/mob/camera/eminence/proc/mass_recall()
	if(!can_mass_recall())
		return FALSE
	recall_pending = TRUE
	if(recall_delay > 0)
		recall_timer = addtimer(new /callback(src, nameof(src::finish_mass_recall())), recall_delay, TIMER_STOPPABLE)
		return TRUE
	return finish_mass_recall()

/mob/camera/eminence/proc/finish_mass_recall()
	recall_timer = null
	recall_pending = FALSE
	if(QDELETED(src) || clockwork_eminence != src)
		return FALSE
	var/obj/structure/clockwork/ark/ark = get_clockwork_ark()
	if(!ark)
		return FALSE
	if(ark_state == CLOCK_ARK_STATE_COMPLETE || ark_state == CLOCK_ARK_STATE_DESTROYED)
		return FALSE
	var/datum/faction/clockwork/faction = clockwork_faction || get_clockwork_faction()
	if(!faction)
		return FALSE
	var/turf/ark_turf = get_turf(ark)
	if(!ark_turf)
		return FALSE
	recalls_used++
	for(var/datum/role/clockwork/servant/R in faction.members)
		if(R.ascended)
			continue
		var/mob/living/M = R.antag ? R.antag.current : null
		if(!isliving(M) || M.stat == DEAD || !M.loc)
			continue
		if(M == body)
			continue
		var/turf/dest = ark_turf
		if(isAI(M))
			dest = get_step(get_step(ark_turf, NORTH), NORTH) || ark_turf
		if(!dest)
			continue
		M.forceMove(dest)
		M.overlay_fullscreen("flash", /obj/abstract/screen/fullscreen/flash)
		M.clear_fullscreen("flash", CLOCK_EMINENCE_RECALL_FLASH_TIME)
	playsound(ark_turf, 'sound/magic/clockwork/invoke_general.ogg', 50, FALSE)
	faction.announce_to_servants(src, "The Eminence has called every servant to the Ark!", 'sound/machines/clockcult/eminence_selected.ogg')
	log_game("[key_name(src)] initiated a mass recall to the Ark.")
	message_admins("[key_name(src)] initiated a mass recall to the Ark.")
	return TRUE

/mob/camera/eminence/proc/on_clockwork_area_claimed(area/A, claimed)
	if(holomap_active)
		holomap_image_z = 0
		update_eminence_holomap()

/mob/camera/eminence/proc/toggle_eminence_holomap()
	if(holomap_active)
		stop_eminence_holomap()
		return FALSE
	var/turf/T = get_turf(src)
	if(!T || !((HOLOMAP_EXTRA_STATIONMAP+"_[T.z]") in extraMiniMaps))
		to_chat(src, "<span class='warning'>You cannot see a map of this place.</span>")
		return FALSE
	holomap_active = TRUE
	update_eminence_holomap()
	if(holomap_image)
		to_chat(src, "<span class='notice'>A golden map of the station shimmers before you.</span>")
	return TRUE

/mob/camera/eminence/proc/stop_eminence_holomap()
	holomap_active = FALSE
	holomap_image_z = 0
	holomap_cursor = null
	if(holomap_image)
		if(client)
			client.images -= holomap_image
		holomap_image = null

/mob/camera/eminence/proc/update_eminence_holomap()
	if(!holomap_active)
		return
	if(QDELETED(src) || !client || !hud_used || !hud_used.holomap_obj)
		stop_eminence_holomap()
		return
	var/turf/T = get_turf(src)
	if(!T || !((HOLOMAP_EXTRA_STATIONMAP+"_[T.z]") in extraMiniMaps))
		return
	if(!holomap_image || holomap_image_z != T.z)
		if(holomap_image)
			client.images -= holomap_image
		holomap_image_z = T.z
		var/icon/claims = icon('icons/480x480.dmi', "blank")
		var/max_coord = CLOCK_EMINENCE_HOLOMAP_MAX_COORD
		for(var/area/A in areas)
			if(is_clockwork_claimed(A))
				for(var/turf/AT in A)
					if(AT.z != T.z)
						continue
					if(map.holomap_offset_x.len >= T.z)
						claims.DrawBox(CLOCK_EMINENCE_HOLOMAP_AREACOLOR_CLAIMED, min(AT.x + map.holomap_offset_x[T.z], max_coord), min(AT.y + map.holomap_offset_y[T.z], max_coord))
					else
						claims.DrawBox(CLOCK_EMINENCE_HOLOMAP_AREACOLOR_CLAIMED, AT.x, AT.y)
				continue
			var/brass = 0
			for(var/turf/AT in A)
				if(AT.z == T.z && AT.is_clockwork_brass())
					brass++
			if(brass >= CLOCK_HOLOMAP_TINT_THRESHOLD)
				for(var/turf/AT in A)
					if(AT.z != T.z || !AT.is_clockwork_brass())
						continue
					if(map.holomap_offset_x.len >= T.z)
						claims.DrawBox(CLOCK_EMINENCE_HOLOMAP_AREACOLOR_BRASS, min(AT.x + map.holomap_offset_x[T.z], max_coord), min(AT.y + map.holomap_offset_y[T.z], max_coord))
					else
						claims.DrawBox(CLOCK_EMINENCE_HOLOMAP_AREACOLOR_BRASS, AT.x, AT.y)
		var/image/new_image = image(extraMiniMaps[HOLOMAP_EXTRA_STATIONMAP+"_[T.z]"])
		new_image.overlays += image(claims)
		for(var/marker_key in holomap_markers)
			var/datum/holomap_marker/marker = holomap_markers[marker_key]
			if(marker.z != T.z || !(marker.filter & CLOCK_HOLOMAP_FILTER))
				continue
			var/image/marker_image = image(marker.icon, marker.id)
			marker_image.color = marker.color
			if(map.holomap_offset_x.len >= T.z)
				marker_image.pixel_x = marker.x - CLOCK_EMINENCE_HOLOMAP_OFFSET + map.holomap_offset_x[T.z]
				marker_image.pixel_y = marker.y - CLOCK_EMINENCE_HOLOMAP_OFFSET + map.holomap_offset_y[T.z]
			else
				marker_image.pixel_x = marker.x - CLOCK_EMINENCE_HOLOMAP_OFFSET
				marker_image.pixel_y = marker.y - CLOCK_EMINENCE_HOLOMAP_OFFSET
			marker_image.appearance_flags = RESET_COLOR
			new_image.overlays += marker_image
		holomap_image = new_image
		holomap_image.loc = hud_used.holomap_obj
		holomap_image.alpha = 0
		animate(holomap_image, alpha = 255, time = 5, easing = LINEAR_EASING)
		client.images |= holomap_image
		holomap_cursor = null
	if(!holomap_cursor)
		holomap_cursor = image(CLOCK_HOLOMAP_ICON, CLOCK_EMINENCE_HOLOMAP_CURSOR)
	var/image/cursor = holomap_cursor
	holomap_image.overlays -= cursor
	if(map.holomap_offset_x.len >= T.z)
		cursor.pixel_x = T.x - CLOCK_EMINENCE_HOLOMAP_OFFSET + map.holomap_offset_x[T.z]
		cursor.pixel_y = T.y - CLOCK_EMINENCE_HOLOMAP_OFFSET + map.holomap_offset_y[T.z]
	else
		cursor.pixel_x = T.x - CLOCK_EMINENCE_HOLOMAP_OFFSET
		cursor.pixel_y = T.y - CLOCK_EMINENCE_HOLOMAP_OFFSET
	holomap_image.overlays += cursor
