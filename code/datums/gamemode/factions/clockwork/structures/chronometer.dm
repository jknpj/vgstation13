/obj/structure/clockwork/proc/relay_broadcast(mob/living/user)
	if(!user || !isclockworkservant(user))
		return
	var/message = stripped_input(user, "Send a message to all servants.", "Hierophant Broadcast")
	if(!message)
		return
	if(QDELETED(user) || !isliving(user) || !isclockworkservant(user))
		return
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return
	faction.hierophant_send(user, message)

/obj/structure/clockwork/chronometer
	name = "chronometer"
	desc = "A tall brass grandfather clock. Its hands move to a rhythm that feels wrong."
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "chronometer"
	cv_value = CLOCK_CV_CHRONOMETER
	health = CLOCK_CHRONOMETER_HEALTH
	maxHealth = CLOCK_CHRONOMETER_HEALTH

/obj/structure/clockwork/chronometer/New()
	. = ..()
	clockwork_relays += src
	set_clockwork_holomap_marker(CLOCK_HOLOMAP_MARKER_CHRONOMETER)

/obj/structure/clockwork/chronometer/Destroy()
	clear_clockwork_holomap_marker(CLOCK_HOLOMAP_MARKER_CHRONOMETER)
	clockwork_relays -= src
	return ..()

/proc/clockwork_hour_active(area/A)
	if(!A)
		return FALSE
#if UNIT_TESTS_ENABLED
	var/claimed = !isnull(clockwork_w6_test_claimed) ? clockwork_w6_test_claimed : is_clockwork_claimed(A)
#else
	var/claimed = is_clockwork_claimed(A)
#endif
	if(!claimed)
		return FALSE
	for(var/obj/structure/clockwork/chronometer/C in clockwork_relays)
		if(!QDELETED(C) && get_area(C) == A)
			return TRUE
	return FALSE

/obj/structure/clockwork/chronometer/examine(mob/user)
	..()
	to_chat(user, "<span class='info'>The hands read [worldtime2text(get_round_time() + CLOCK_CHRONOMETER_TIME_OFFSET)].</span>")
	if(clockwork_hour_active(get_area(src)))
		to_chat(user, "<span class='info'>The hands tick backwards.</span>")
		playsound(src, 'sound/machines/clockcult/hour_tick_reverse.ogg', 30, TRUE)

/obj/structure/clockwork/chronometer/attack_hand(mob/living/user)
	if(user && isliving(user) && isclockworkservant(user) && user.a_intent != I_HURT)
		relay_broadcast(user)
		return TRUE
	return ..()

/obj/structure/clockwork/chronometer/invoker_weight()
	return CLOCK_MACHINE_INVOKER_WEIGHT
