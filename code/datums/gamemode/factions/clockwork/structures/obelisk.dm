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
	processing_objects += src
	set_clockwork_holomap_marker(CLOCK_HOLOMAP_MARKER_OBELISK)

/obj/structure/clockwork/obelisk/Destroy()
	clear_clockwork_holomap_marker(CLOCK_HOLOMAP_MARKER_OBELISK)
	clockwork_relays -= src
	return ..()

/obj/structure/clockwork/obelisk/process()
	if(!anchored)
		return
	var/area/A = get_area(src)
	if(A && A.powered(EQUIP))
		A.use_power(CLOCK_MACHINE_POWER, EQUIP)

/obj/structure/clockwork/obelisk/attack_hand(mob/living/user)
	if(user && isliving(user) && isclockworkservant(user) && user.a_intent != I_HURT)
		relay_broadcast(user)
		return TRUE
	return ..()

/obj/structure/clockwork/obelisk/counts_for_claim()
	return TRUE

/obj/structure/clockwork/obelisk/invoker_weight()
	if(!anchored)
		return 0
	var/area/A = get_area(src)
	if(!A || !A.powered(EQUIP))
		return 0
	return CLOCK_MACHINE_INVOKER_WEIGHT
