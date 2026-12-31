/obj/structure/clockwork/proc/relay_broadcast(mob/living/user)
	if(!user || !isclockworkservant(user))
		return
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return
	var/message = stripped_input(user, "Send a message to all servants.", "Hierophant Broadcast")
	if(!message)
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

/obj/structure/clockwork/chronometer/Destroy()
	clockwork_relays -= src
	return ..()

/obj/structure/clockwork/chronometer/proc/displayed_time()
	return worldtime2text(get_round_time() + CLOCK_CHRONOMETER_TIME_OFFSET)

/obj/structure/clockwork/chronometer/examine(mob/user)
	..()
	to_chat(user, "<span class='info'>The hands read [displayed_time()].</span>")

/obj/structure/clockwork/chronometer/attack_hand(mob/living/user)
	if(user && isliving(user) && isclockworkservant(user) && user.a_intent != I_HURT)
		relay_broadcast(user)
		return TRUE
	return ..()
