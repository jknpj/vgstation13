var/global/mob/camera/eminence/clockwork_eminence = null
var/global/list/clockwork_superheated_walls = list()
var/global/datum/faction/clockwork/clockwork_eminence_round_faction = null
var/global/clockwork_eminence_elections_used = 0

/datum/mind
	var/clockwork_descends_used = 0

/datum/role/clockwork/eminence
	name = "Eminence of Ratvar"
	id = CLOCKWORK_EMINENCE
	logo_state = "clockwork-logo"
	default_admin_voice = "Ratvar"
	admin_voice_style = "radio"

/datum/faction/clockwork/proc/announce_to_servants(mob/speaker, message, sound_file = null)
	if(message)
		hierophant_send(speaker, message)
	if(sound_file)
		for(var/datum/role/clockwork/servant/R in members)
			var/mob/M = R.antag ? R.antag.current : null
			if(M && M.client && (isliving(M) || istype(M, /mob/camera/eminence)))
				M.playsound_local(get_turf(M), sound_file, CLOCK_EMINENCE_SOUND_VOLUME, FALSE, 0, 0, FALSE)

/mob/camera/eminence
	name = "the Eminence"
	real_name = "the Eminence"
	desc = "The leader-elect of the servants of Ratvar."
	icon = 'icons/effects/clockwork_effects.dmi'
	icon_state = "eminence"
	mouse_opacity = 1
	see_in_dark = CLOCK_EMINENCE_SEE_IN_DARK
	invisibility = INVISIBILITY_OBSERVER
	layer = FLY_LAYER
	faction = "ratvar"

	var/mob/living/carbon/human/body = null
	var/obj/structure/clockwork/eminence_spire/spire = null
	var/datum/faction/clockwork/clockwork_faction = null
	var/turf/release_turf = null
	var/list/eminence_actions = list()
	var/ssd_timer = null
	var/welcomed = FALSE
	var/last_area_warning = 0
#ifndef CLOCKWORK_API_BODIES
	var/ark_state = null
	var/ratvar_awoken = FALSE
#endif
	var/recalls_used = 0
	var/recall_pending = FALSE
	var/recall_timer = null
	var/recall_delay = CLOCK_EMINENCE_RECALL_DELAY
	var/next_command_at = 0
	var/holomap_active = FALSE
	var/image/holomap_image = null
	var/image/holomap_cursor = null
	var/holomap_image_z = 0

/mob/camera/eminence/Process_Spacemove(movement_dir = 0)
	return TRUE

/mob/camera/eminence/Move(NewLoc, Dir = 0, step_x = 0, step_y = 0, glide_size_override = 0)
	var/turf/T = get_turf(NewLoc)
	if(!T)
		return FALSE
	if(istype(get_area(T), /area/chapel))
		if(world.time >= last_area_warning + CLOCK_EMINENCE_WARNING_COOLDOWN)
			last_area_warning = world.time
			to_chat(src, "<span class='warning'>A heretical power bars you from the chapel.</span>")
		return FALSE
	. = forceMove(T)
	if(. && holomap_active)
		update_eminence_holomap()

/mob/camera/eminence/Login()
	..()
	if(ssd_timer)
		deltimer(ssd_timer)
		ssd_timer = null
	mind_initialize()
	if(mind)
		mind.active = TRUE
	if(!welcomed)
		welcomed = TRUE
		to_chat(src, "<span class='bold large_brass'>You have been chosen as the Eminence!</span>")
		to_chat(src, "<span class='brass'>As the Eminence, you lead the servants. Anything you say is carried to them by the Hierophant.</span>")
		eminence_help()

/mob/camera/eminence/Logout()
	..()
	if(QDELETED(src) || client)
		return
	if(ssd_timer)
		deltimer(ssd_timer)
		ssd_timer = null
	start_ssd_timer()

/mob/camera/eminence/proc/start_ssd_timer()
	if(QDELETED(src) || client || ssd_timer)
		return
	ssd_timer = addtimer(new /callback(src, nameof(src::ssd_timeout())), CLOCK_EMINENCE_SSD_TIME, TIMER_STOPPABLE)

/mob/camera/eminence/proc/ssd_timeout()
	ssd_timer = null
	if(QDELETED(src) || client || clockwork_eminence != src)
		return
	log_game("[key_name(src)] timed out as the Eminence.")
	if(body)
		if(!QDELETED(body))
			descend(TRUE)
	else
		end_ghost_eminence("timed out")

/mob/camera/eminence/say(message)
	if(QDELETED(src) || !message)
		return
	if(client)
		if(client.prefs.muted & MUTE_IC)
			to_chat(src, "You cannot send IC messages (muted).")
			return
		if(client.handle_spam_prevention(message, MUTE_IC))
			return
	message = trim(copytext(sanitize(message), 1, MAX_MESSAGE_LEN))
	if(!message)
		return
	log_say("[key_name(src)] (Eminence): [message]")
	var/datum/faction/clockwork/faction = clockwork_faction || get_clockwork_faction()
	if(faction)
		faction.hierophant_send(src, message)

/mob/camera/eminence/ClickOn(atom/A, params)
	if(QDELETED(src))
		return
	var/list/modifiers = params2list(params)
	if(modifiers["shift"])
		A.examine(src)
		return
	if(modifiers["alt"])
		if(istype(A, /turf/simulated/wall/mineral/clockwork) || istype(A, /turf/simulated/wall/r_wall/mineral/clockwork))
			toggle_superheated_wall(A)
		return
	if(modifiers["middle"] || modifiers["ctrl"])
		issue_command(A)
		return
	if(A == get_clockwork_ark())
		request_mass_recall()

/mob/camera/eminence/proc/eminence_help()
	to_chat(src, "<span class='alloy'><b>Alt-Click a clockwork wall</b> to superheat or cool it. Superheated walls stand against hulks and mechs.</span>")
	to_chat(src, "<span class='alloy'><b>Middle or Ctrl-Click</b> to send the servants a visual command.</span>")
	to_chat(src, "<span class='alloy'><b>Click the Ark</b> to recall every servant to it, once.</span>")

/mob/camera/eminence/proc/setup_eminence()
	if(clockwork_faction)
		clockwork_faction.register_event(/event/clockwork_area_claimed, src, nameof(src::on_clockwork_area_claimed()))
		clockwork_faction.register_event(/event/clockwork_brass_changed, src, nameof(src::on_clockwork_brass_changed()))
#ifndef CLOCKWORK_API_BODIES
		clockwork_faction.register_event(/event/clockwork_ark_state, src, nameof(src::on_ark_state()))
		clockwork_faction.register_event(/event/clockwork_ratvar_awakens, src, nameof(src::on_ratvar_awakens()))
#endif
	var/datum/action/A = new /datum/action/eminence/descend
	A.Grant(src)
	eminence_actions += A
	A = new /datum/action/eminence/command
	A.Grant(src)
	eminence_actions += A
	A = new /datum/action/eminence/holomap
	A.Grant(src)
	eminence_actions += A
	A = new /datum/action/eminence/recall
	A.Grant(src)
	eminence_actions += A
	start_ssd_timer()

#ifndef CLOCKWORK_API_BODIES
/mob/camera/eminence/proc/on_ark_state(state)
	ark_state = state

/mob/camera/eminence/proc/on_ratvar_awakens()
	ratvar_awoken = TRUE
#endif

/mob/camera/eminence/proc/get_faction_ark_state()
#ifdef CLOCKWORK_API_BODIES
	var/datum/faction/clockwork/faction = clockwork_faction || get_clockwork_faction()
	return faction ? faction.ark_state : null
#else
	return ark_state
#endif

/mob/camera/eminence/proc/register_body_hooks(mob/living/carbon/human/H)
	if(!H)
		return
	H.register_event(/event/destroyed, src, nameof(src::on_body_destroyed()))
	H.register_event(/event/moved, src, nameof(src::on_body_moved()))

/mob/camera/eminence/proc/unregister_body_hooks(mob/living/carbon/human/H)
	if(!H || QDELETED(H))
		return
	H.unregister_event(/event/destroyed, src, nameof(src::on_body_destroyed()))
	H.unregister_event(/event/moved, src, nameof(src::on_body_moved()))

/mob/camera/eminence/proc/on_body_destroyed(datum/thing)
	if(spire && !QDELETED(spire))
		spire.handle_body_destroyed()

/mob/camera/eminence/proc/on_body_moved(atom/movable/mover)
	if(QDELETED(src) || !body || QDELETED(body))
		return
	if(body.loc != null)
		descend(TRUE)

/mob/camera/eminence/proc/clear_superheated_walls()
	for(var/turf/simulated/wall/W in clockwork_superheated_walls)
		if(!QDELETED(W))
			W.set_light(0)
	clockwork_superheated_walls = list()

/mob/camera/eminence/proc/end_ghost_eminence(reason)
	if(QDELETED(src) || body)
		return FALSE
	var/datum/faction/clockwork/faction = clockwork_faction || get_clockwork_faction()
	var/datum/mind/M = mind
	var/ghost_key = key_name(src)
	if(ssd_timer)
		deltimer(ssd_timer)
		ssd_timer = null
	if(recall_timer)
		deltimer(recall_timer)
		recall_timer = null
	recall_pending = FALSE
	clear_superheated_walls()
	stop_eminence_holomap()
	if(clockwork_eminence == src)
		clockwork_eminence = null
	spire = null
	var/turf/T = get_turf(src)
	var/mob/dead/observer/new_ghost = new /mob/dead/observer(T)
	if(M)
		M.transfer_to(new_ghost)
		var/datum/role/clockwork/eminence/R = M.GetRole(CLOCKWORK_EMINENCE)
		if(R)
			R.Drop()
	key = null
	if(faction)
		INVOKE_EVENT(faction, /event/clockwork_eminence_changed, null, FALSE)
	log_game("[ghost_key] ceased to be the Eminence ([reason]).")
	message_admins("[ghost_key] ceased to be the Eminence ([reason]).")
	qdel(src)
	return TRUE

/mob/camera/eminence/Destroy()
	if(ssd_timer)
		deltimer(ssd_timer)
		ssd_timer = null
	if(recall_timer)
		deltimer(recall_timer)
		recall_timer = null
	recall_pending = FALSE
	clear_superheated_walls()
	stop_eminence_holomap()
	if(clockwork_faction)
		clockwork_faction.unregister_event(/event/clockwork_area_claimed, src, nameof(src::on_clockwork_area_claimed()))
		clockwork_faction.unregister_event(/event/clockwork_brass_changed, src, nameof(src::on_clockwork_brass_changed()))
#ifndef CLOCKWORK_API_BODIES
		clockwork_faction.unregister_event(/event/clockwork_ark_state, src, nameof(src::on_ark_state()))
		clockwork_faction.unregister_event(/event/clockwork_ratvar_awakens, src, nameof(src::on_ratvar_awakens()))
#endif
	if(eminence_actions)
		for(var/datum/action/A in eminence_actions)
			if(!QDELETED(A))
				qdel(A)
		eminence_actions = null
	if(clockwork_eminence == src)
		clockwork_eminence = null
	if(body && !QDELETED(body))
		var/mob/living/carbon/human/H = body
		unregister_body_hooks(H)
		var/datum/mind/M = mind
		if(spire && !QDELETED(spire) && spire.sealed_body == H)
			spire.sealed_body = null
			spire.sealed_body_turf = null
			spire.icon_state = initial(spire.icon_state)
		if(M && M.current == src && H.mind == M)
			M.transfer_to(H)
			var/datum/role/clockwork/servant/R = M.GetRole(CLOCKWORK_SERVANT)
			if(R)
				R.ascended = FALSE
			if(H.loc == null)
				var/turf/T = release_turf
				if(!T && spire && !QDELETED(spire))
					T = get_turf(spire)
				H.forceMove(T)
	body = null
	spire = null
	clockwork_faction = null
	release_turf = null
	return ..()
