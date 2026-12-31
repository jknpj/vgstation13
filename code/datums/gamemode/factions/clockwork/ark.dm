var/global/obj/structure/clockwork/ark/clockwork_ark = null
var/global/clockwork_ark_attempts = 0
var/global/clockwork_ratvar_round_end_ready = FALSE
var/global/clockwork_ratvar_round_end_timer = null
var/global/clockwork_ark_stopped_moment_calls = 0
var/global/datum/clockwork_round_end/clockwork_round_end_manager = new /datum/clockwork_round_end

/datum/clockwork_round_end
/datum/clockwork_round_end/proc/finish()
	clockwork_ratvar_round_end_timer = null
	clockwork_ratvar_round_end_ready = TRUE

/proc/get_clockwork_ark() as /obj/structure/clockwork/ark
	if(clockwork_ark && !QDELETED(clockwork_ark))
		return clockwork_ark
	return null

/proc/play_clockwork_global_sound(sound_file, volume = 100)
	if(!sound_file)
		return
	world << sound(sound_file, volume = volume)

/proc/clockwork_ark_location_refusal(turf/T)
	if(!T)
		return "The Ark cannot form here."
	if(is_reebe(T))
		return "The Ark cannot form in the City of Cogs."
	if(map.is_centcomm(T.get_virtual_z()))
		return "The Ark cannot form on Central Command."
	if(is_on_shuttle(T))
		return "The Ark cannot form aboard a shuttle."
	var/brass_turfs = 0
	for(var/turf/around in range(CLOCK_ARK_BRASS_RANGE, T))
		if(istype(around, /turf/simulated/floor/mineral/clockwork) || istype(around, /turf/simulated/wall/mineral/clockwork) || istype(around, /turf/simulated/wall/r_wall/mineral/clockwork))
			brass_turfs++
	if(brass_turfs < CLOCK_ARK_MIN_BRASS)
		return "Too little brass surrounds this place for the Ark to take shape."
	return null

/obj/structure/clockwork/ark
	name = "ark of the clockwork justiciar"
	desc = "A massive, hulking amalgamation of brass and cogs, churning around a rift in reality."
	icon = 'icons/obj/clockwork/96x96.dmi'
	icon_state = "ark_charging"
	pixel_x = -WORLD_ICON_SIZE
	pixel_y = -WORLD_ICON_SIZE
	bound_x = -WORLD_ICON_SIZE
	bound_y = -WORLD_ICON_SIZE
	bound_width = 3 * WORLD_ICON_SIZE
	bound_height = 3 * WORLD_ICON_SIZE
	density = TRUE
	anchored = TRUE
	breakable_flags = BREAKABLE_HIT
	maxHealth = CLOCK_ARK_HEALTH
	health = CLOCK_ARK_HEALTH
	var/state = null
	var/fed = FALSE
	var/destroyed = FALSE
	var/ping_count = 0
	var/countdown_end_time = 0
	var/next_scream = 0
	var/last_cause = "unknown causes"
	var/countdown_timer = null
	var/ping_timer = null

/obj/structure/clockwork/ark/New()
	..()
	if(clockwork_ark && !QDELETED(clockwork_ark))
		destroyed = TRUE
		message_admins("Clockwork Cult: refused a duplicate Ark spawn at [x],[y],[z].")
		log_game("Clockwork Cult: refused a duplicate Ark spawn at [x],[y],[z].")
		qdel(src)
		return
	clockwork_ark = src
	var/datum/holomap_marker/holomarker = new()
	holomarker.id = CLOCK_HOLOMAP_MARKER_ARK
	holomarker.icon = CLOCK_HOLOMAP_ICON
	holomarker.filter = CLOCK_HOLOMAP_FILTER
	holomarker.x = x
	holomarker.y = y
	holomarker.z = z
	holomap_markers[CLOCK_HOLOMAP_MARKER_ARK + "_\ref[src]"] = holomarker
	set_state(CLOCK_ARK_STATE_FORMING)
	play_clockwork_global_sound('sound/effects/clockcult_gateway_charging.ogg', 80)
	playsound(src, 'sound/magic/clockwork/ark_activation_sequence.ogg', 75, FALSE)
	var/turf/T = get_turf(src)
	var/message
	if(T && T.z == map.zMainStation)
		message = "The Ark of the Clockwork Justiciar has formed in [get_area_name(T)]! All crew are directed to destroy it before it summons Ratvar."
	else
		message = "The Ark of the Clockwork Justiciar has formed outside the station, toward the [station_direction_text(T)]! All crew are directed to destroy it before it summons Ratvar."
	command_alert(message, "Anomalous Activity", FALSE, null, TRUE)
	set_state(CLOCK_ARK_STATE_CHARGING)
	countdown_end_time = world.time + CLOCK_ARK_COUNTDOWN
	countdown_timer = addtimer(new /callback(src, nameof(src::countdown_finished())), CLOCK_ARK_COUNTDOWN, TIMER_STOPPABLE)
	ping_timer = addtimer(new /callback(src, nameof(src::broadcast_ping())), CLOCK_ARK_BROADCAST_INTERVAL, TIMER_STOPPABLE | TIMER_LOOP)
	clockwork_ark_stopped_moment_calls++
	clockwork_stopped_moment(T)

/obj/structure/clockwork/ark/proc/set_state(new_state)
	if(state == new_state)
		return
	state = new_state
	switch(state)
		if(CLOCK_ARK_STATE_FORMING, CLOCK_ARK_STATE_CHARGING)
			icon_state = "ark_charging"
		if(CLOCK_ARK_STATE_WAITING)
			icon_state = "ark_active"
		if(CLOCK_ARK_STATE_COMPLETE, CLOCK_ARK_STATE_DESTROYED)
			icon_state = "ark_closing"
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		INVOKE_EVENT(faction, /event/clockwork_ark_state, state, z)

/obj/structure/clockwork/ark/proc/station_direction_text(turf/T)
	if(!T)
		return "unknown direction"
	// Off-station vlevels keep their own coordinates, so measure from the station center on the target's z-level.
	var/turf/center = locate(map.center_x, map.center_y, T.z)
	if(!center)
		return "unknown direction"
	var/direction = get_dir(center, T)
	if(!direction)
		return "station's center"
	return dir2text(direction)

/obj/structure/clockwork/ark/proc/broadcast_ping()
	if(destroyed)
		return
	ping_count++
	var/turf/T = get_turf(src)
	if(!T)
		return
	for(var/mob/M in player_list)
		if(!M.client)
			continue
		if(T.z == map.zMainStation && M.z == T.z)
			var/turf/MT = get_turf(M)
			var/direction = MT ? get_dir(MT, T) : 0
			var/direction_text = direction ? ", to the [dir2text(direction)] of you" : ""
			to_chat(M, "<span class='boldwarning'>The Ark of the Clockwork Justiciar is in [get_area_name(T)][direction_text].</span>")
		else if(T.z == map.zMainStation)
			to_chat(M, "<span class='boldwarning'>The Ark of the Clockwork Justiciar is in [get_area_name(T)] on the station.</span>")
		else
			to_chat(M, "<span class='boldwarning'>The Ark of the Clockwork Justiciar is outside the station, toward the [station_direction_text(T)].</span>")

/obj/structure/clockwork/ark/proc/countdown_finished()
	countdown_timer = null
	if(destroyed || (state != CLOCK_ARK_STATE_CHARGING && state != CLOCK_ARK_STATE_WAITING))
		return
	if(!fed)
		if(state != CLOCK_ARK_STATE_WAITING)
			set_state(CLOCK_ARK_STATE_WAITING)
			playsound(src, 'sound/effects/clockcult_gateway_active.ogg', 75, FALSE)
		return
	complete_ark()

/obj/structure/clockwork/ark/proc/complete_ark()
	if(destroyed || state == CLOCK_ARK_STATE_COMPLETE)
		return
	stop_timers()
	set_state(CLOCK_ARK_STATE_COMPLETE)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.stage(FACTION_VICTORY)
		INVOKE_EVENT(faction, /event/clockwork_ratvar_awakens)
	command_alert("Ratvar has awoken! The Clockwork Justiciar walks the world once more.", "Ratvar has awoken", FALSE, null, TRUE)
	var/turf/T = get_turf(src)
	if(T)
		new /obj/structure/clockwork/ratvar(T)
	message_admins("Clockwork Cult: Ratvar has awakened at [T ? "[T.x],[T.y],[T.z]" : "unknown"] ([T ? get_area_name(T) : "unknown"]).")
	log_game("Clockwork Cult: Ratvar has awakened at [T ? "[T.x],[T.y],[T.z]" : "unknown"] ([T ? get_area_name(T) : "unknown"]).")
	if(clockwork_ratvar_round_end_timer)
		deltimer(clockwork_ratvar_round_end_timer)
	clockwork_ratvar_round_end_timer = addtimer(new /callback(clockwork_round_end_manager, TYPE_PROC_REF(/datum/clockwork_round_end, finish)), CLOCK_RATVAR_ROUNDEND_DELAY, TIMER_STOPPABLE)

/obj/structure/clockwork/ark/proc/stop_timers()
	if(countdown_timer)
		deltimer(countdown_timer)
		countdown_timer = null
	if(ping_timer)
		deltimer(ping_timer)
		ping_timer = null

/obj/structure/clockwork/ark/take_damage(incoming_damage, damage_type = "melee", skip_break = FALSE, mute = TRUE)
	if(destroyed || state == CLOCK_ARK_STATE_COMPLETE)
		return 0
	if(last_cause == "unknown causes")
		last_cause = "damage ([damage_type])"
	var/before_health = health
	. = ..()
	if(destroyed || QDELETED(src))
		return .
	if(health < before_health && world.time >= next_scream)
		next_scream = world.time + CLOCK_ARK_SCREAM_COOLDOWN
		playsound(src, 'sound/machines/clockcult/ark_damage.ogg', 75, FALSE)
		playsound(src, 'sound/machines/clockcult/ark_scream.ogg', 100, FALSE)
		visible_message("<span class='boldwarning'>[src] groans as its frame buckles!</span>")
	return .

/obj/structure/clockwork/ark/try_break(datum/throwparams/propelparams, atom/hit_atom)
	if(health > 0)
		return ..()
	if(!destroyed)
		if(hit_atom && last_cause == "unknown causes")
			last_cause = "collision with [hit_atom]"
		qdel(src)
	return TRUE

/obj/structure/clockwork/ark/ex_act(severity)
	if(destroyed || state == CLOCK_ARK_STATE_COMPLETE)
		return
	last_cause = "an explosion"
	take_damage(CLOCK_ARK_EXPLOSION_DAMAGE / max(1, severity), "bomb", FALSE, FALSE)

/obj/structure/clockwork/ark/attackby(obj/item/weapon/W, mob/user)
	if(W && user)
		last_cause = "an attack by [key_name(user, FALSE)] with [W.name]"
	return ..()

/obj/structure/clockwork/ark/attack_animal(mob/living/L)
	if(L)
		last_cause = "an attack by [L]"
	return ..()

/obj/structure/clockwork/ark/cultify()
	last_cause = "Nar-Sie"
	return ..()

/obj/structure/clockwork/ark/attack_hand(mob/user as mob, params, var/proximity)
	if(!isliving(user) || !isclockworkservant(user))
		return
	if(fed)
		to_chat(user, "<span class='notice'>The Ark is already sated.</span>")
		return
	if(state != CLOCK_ARK_STATE_CHARGING && state != CLOCK_ARK_STATE_WAITING)
		return
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	var/datum/role/clockwork/servant/servant_role = user.mind ? user.mind.GetRole(CLOCKWORK_SERVANT) : null
	var/obj/item/clockwork_slab/S = servant_role ? servant_role.slab : null
	if(!faction || !S)
		to_chat(user, "<span class='warning'>You need your slab to make an offering.</span>")
		return
	if(!faction.has_components(CLOCK_ARK_FEED_COST, S))
		to_chat(user, "<span class='warning'>The Ark demands a great offering of every component.</span>")
		return
	if(!faction.spend_components(CLOCK_ARK_FEED_COST, S))
		to_chat(user, "<span class='warning'>The offering is refused.</span>")
		return
	fed = TRUE
	playsound(src, 'sound/effects/clockcult_gateway_active.ogg', 75, FALSE)
	visible_message("<span class='warning'>[src] drinks in the offering, and its parts begin to turn faster!</span>")
	to_chat(user, "<span class='notice'>The Ark accepts your offering.</span>")
	message_admins("Clockwork Cult: [key_name(user)] fed the Ark at [x],[y],[z] ([get_area_name(src)]).")
	log_game("Clockwork Cult: [key_name(user, FALSE)] fed the Ark at [x],[y],[z] ([get_area_name(src)]).")
	if(state == CLOCK_ARK_STATE_WAITING)
		complete_ark()

/obj/structure/clockwork/ark/Destroy()
	stop_timers()
	holomap_markers -= CLOCK_HOLOMAP_MARKER_ARK + "_\ref[src]"
	if(clockwork_ark == src)
		clockwork_ark = null
	if(!destroyed && state && state != CLOCK_ARK_STATE_COMPLETE && state != CLOCK_ARK_STATE_DESTROYED)
		destroyed = TRUE
		set_state(CLOCK_ARK_STATE_DESTROYED)
		playsound(src, 'sound/machines/clockcult/ark_deathrattle.ogg', 100, FALSE)
		command_alert("The Ark of the Clockwork Justiciar has been destroyed! Its summoning has failed.", "Anomalous Activity", FALSE, null, TRUE)
		message_admins("Clockwork Cult: Ark destroyed before completion at [x],[y],[z] ([get_area_name(src)]), by [last_cause].")
		log_game("Clockwork Cult: Ark destroyed before completion at [x],[y],[z] ([get_area_name(src)]), by [last_cause].")
		var/datum/faction/clockwork/faction = get_clockwork_faction()
		if(faction)
			spawn(-1)
				faction.stage(FACTION_DEFEATED)
	..()
