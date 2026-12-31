/obj/structure/clockwork/obelisk
	name = "clockwork obelisk"
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "obelisk"
	cv_value = CLOCK_CV_OBELISK
	health = CLOCK_OBELISK_HEALTH
	maxHealth = CLOCK_OBELISK_HEALTH
	needs_apc_power = TRUE

/obj/structure/clockwork/obelisk/New()
	. = ..()
	var/area/A = get_area(src)
	if(A && A.name)
		name = "[initial(name)] ([A.name])"
	clockwork_relays += src

/obj/structure/clockwork/obelisk/Destroy()
	clockwork_relays -= src
	return ..()

/obj/structure/clockwork/obelisk/attack_hand(mob/living/user)
	if(user && isliving(user) && isclockworkservant(user) && user.a_intent != I_HURT)
		relay_broadcast(user)
		return TRUE
	return ..()

/obj/structure/clockwork/obelisk/invoker_weight()
	if(!anchored || !has_apc_power())
		return 0
	return CLOCK_MACHINE_INVOKER_WEIGHT
