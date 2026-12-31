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
	return send_command(choice, A)

/mob/camera/eminence/proc/send_command(choice, atom/A)
	if(QDELETED(src) || clockwork_eminence != src || !choice)
		return FALSE
	if(world.time < next_command_at)
		to_chat(src, "<span class='warning'>You must wait before issuing another command.</span>")
		return FALSE
	var/marker_icon
	switch(choice)
		if("Defend the Ark", "Build Defenses", "Defend Here", "Build Here")
			marker_icon = CLOCK_EMINENCE_REINFORCE_ICON
		if("Advance", "Rally Here")
			marker_icon = CLOCK_EMINENCE_RALLY_ICON
		if("Retreat", "Avoid This Area")
			marker_icon = CLOCK_EMINENCE_AVOID_ICON
		if("Repair Defenses", "Repair Here")
			marker_icon = CLOCK_EMINENCE_REPAIR_ICON
	if(!marker_icon)
		return FALSE
	var/atom/command_location = (A && A != src && !QDELETED(A)) ? A : src
	var/turf/marker_turf = get_turf(command_location) || get_turf(src)
	if(!marker_turf)
		return FALSE
	var/list/recipients = list()
	if(client)
		recipients += src
	var/datum/faction/clockwork/faction = clockwork_faction || get_clockwork_faction()
	if(faction)
		for(var/datum/role/clockwork/servant/R in faction.members)
			var/mob/M = R.antag ? R.antag.current : null
			if(!M || M == src || !M.client || !(isliving(M) || istype(M, /mob/camera/eminence)))
				continue
			recipients |= M
	var/image/marker = image(CLOCK_EMINENCE_ACTION_ICON, marker_turf, marker_icon)
	marker.layer = FLY_LAYER
	var/list/recipient_clients = list()
	for(var/mob/M in recipients)
		if(M.client)
			recipient_clients |= M.client
		M.playsound_local(get_turf(M), 'sound/machines/clockcult/eminence_command.ogg', CLOCK_EMINENCE_SOUND_VOLUME, FALSE, 0, 0, FALSE)
	if(recipient_clients.len)
		flick_overlay(marker, recipient_clients, CLOCK_EMINENCE_COMMAND_MARKER_TIME)
	next_command_at = world.time + CLOCK_EMINENCE_COMMAND_COOLDOWN
	log_game("[key_name(src)] issued the command [choice] at [marker_turf.x],[marker_turf.y],[marker_turf.z].")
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
		log_game("[key_name(src)] cooled [W] at [W.x],[W.y],[W.z].")
		to_chat(src, "<span class='neovgre_small'>You cool [W].</span>")
		return TRUE
	if(clockwork_superheated_walls.len >= CLOCK_EMINENCE_SUPERHEAT_MAX)
		to_chat(src, "<span class='warning'>You are already holding as many walls hot as you can!</span>")
		return FALSE
	clockwork_superheated_walls += W
	W.set_light(CLOCK_EMINENCE_SUPERHEAT_LIGHT_RANGE, CLOCK_EMINENCE_SUPERHEAT_LIGHT_POWER, CLOCK_EMINENCE_SUPERHEAT_COLOR)
	log_game("[key_name(src)] superheated [W] at [W.x],[W.y],[W.z].")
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

/turf/simulated/wall/mineral/clockwork/ChangeTurf(var/turf/N, var/tell_universe = 1, var/force_lighting_update = 0, var/allow = 1, var/defer_edges = FALSE)
	clockwork_superheated_walls -= src
	return ..()

/turf/simulated/wall/r_wall/mineral/clockwork/ChangeTurf(var/turf/N, var/tell_universe = 1, var/force_lighting_update = 0, var/allow = 1, var/defer_edges = FALSE)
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
	var/datum/faction/clockwork/faction = clockwork_faction || get_clockwork_faction()
	if(faction && (faction.ark_state == CLOCK_ARK_STATE_COMPLETE || faction.ark_state == CLOCK_ARK_STATE_DESTROYED))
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
	var/datum/faction/clockwork/faction = clockwork_faction || get_clockwork_faction()
	if(!faction)
		return FALSE
	if(faction.ark_state == CLOCK_ARK_STATE_COMPLETE || faction.ark_state == CLOCK_ARK_STATE_DESTROYED)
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
		if(isAI(M))
			continue
		if(istype(M.loc, /obj/mecha))
			var/obj/mecha/mech = M.loc
			if(mech.occupant == M)
				mech.go_out()
			if(istype(M.loc, /obj/mecha))
				continue
		if(M.locked_to)
			M.unlock_from()
		if(M.locked_atoms && M.locked_atoms.len)
			M.unlock_atoms()
		M.stop_pulling()
		if(M.pulledby)
			M.pulledby.stop_pulling()
		if(!do_teleport(M, ark_turf, FALSE, TRUE))
			continue
		if(M.client)
			M.overlay_fullscreen("flash", /obj/abstract/screen/fullscreen/flash)
			M.clear_fullscreen("flash", CLOCK_EMINENCE_RECALL_FLASH_TIME)
	playsound(ark_turf, 'sound/magic/clockwork/invoke_general.ogg', CLOCK_EMINENCE_RECALL_SOUND_VOLUME, FALSE)
	faction.announce_to_servants(src, "The Eminence has called every servant to the Ark!", 'sound/machines/clockcult/eminence_selected.ogg')
	log_game("[key_name(src)] initiated a mass recall to the Ark.")
	message_admins("[key_name(src)] initiated a mass recall to the Ark.")
	return TRUE

/mob/camera/eminence/proc/on_clockwork_area_claimed(area/A, claimed)
	if(!holomap_active)
		return
#ifdef CLOCKWORK_W2_BODIES
	clockwork_holomap_changed()
#endif
	holomap_image_z = 0
	update_eminence_holomap()

/mob/camera/eminence/proc/on_clockwork_brass_changed(area/A)
	if(!holomap_active)
		return
#ifdef CLOCKWORK_W2_BODIES
	clockwork_holomap_changed()
#endif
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
		var/image/new_image = image(extraMiniMaps[HOLOMAP_EXTRA_STATIONMAP+"_[T.z]"])
#ifdef CLOCKWORK_W2_BODIES
		var/icon/claims = get_clockwork_claim_overlay(T.z)
		if(claims)
			new_image.overlays += image(claims)
#endif
		for(var/marker_key in holomap_markers)
			var/datum/holomap_marker/marker = holomap_markers[marker_key]
			if(marker.z != T.z || !(marker.filter & CLOCK_HOLOMAP_FILTER))
				continue
			var/image/marker_image = image(marker.icon, marker.id)
			marker_image.color = marker.color
			marker_image.pixel_x = marker.x + marker.offset_x
			marker_image.pixel_y = marker.y + marker.offset_y
			if(map.holomap_offset_x.len >= T.z)
				marker_image.pixel_x += map.holomap_offset_x[T.z]
				marker_image.pixel_y += map.holomap_offset_y[T.z]
			marker_image.appearance_flags = RESET_COLOR
			new_image.overlays += marker_image
		holomap_image = new_image
		holomap_image.loc = hud_used.holomap_obj
		holomap_image.alpha = 0
		animate(holomap_image, alpha = 255, time = CLOCK_EMINENCE_HOLOMAP_FADE_TIME, easing = LINEAR_EASING)
		client.images |= holomap_image
		holomap_cursor = null
	if(!holomap_cursor)
		holomap_cursor = image(CLOCK_HOLOMAP_ICON, CLOCK_EMINENCE_HOLOMAP_CURSOR)
	var/image/cursor = holomap_cursor
	holomap_image.overlays -= cursor
	if(map.holomap_offset_x.len >= T.z)
		cursor.pixel_x = (T.x - CLOCK_EMINENCE_HOLOMAP_OFFSET + map.holomap_offset_x[T.z]) * PIXEL_MULTIPLIER
		cursor.pixel_y = (T.y - CLOCK_EMINENCE_HOLOMAP_OFFSET + map.holomap_offset_y[T.z]) * PIXEL_MULTIPLIER
	else
		cursor.pixel_x = (T.x - CLOCK_EMINENCE_HOLOMAP_OFFSET) * PIXEL_MULTIPLIER
		cursor.pixel_y = (T.y - CLOCK_EMINENCE_HOLOMAP_OFFSET) * PIXEL_MULTIPLIER
	holomap_image.overlays += cursor
