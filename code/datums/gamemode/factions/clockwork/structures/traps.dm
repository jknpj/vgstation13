/obj/structure/clockwork/trap
	health = CLOCK_TRAP_HEALTH
	maxHealth = CLOCK_TRAP_HEALTH
	density = FALSE
	cv_value = CLOCK_CV_TRAP
	var/list/wired_to = list()

/obj/structure/clockwork/trap/New()
	. = ..()
	if(QDELETED(src))
		return
	if(!clockwork_trap_placement_valid())
		qdel(src)
		return
	clockwork_traps += src

/obj/structure/clockwork/trap/Destroy()
	if(wired_to)
		for(var/obj/structure/clockwork/trap/T in wired_to)
			if(!QDELETED(T) && T.wired_to)
				T.wired_to -= src
		wired_to = null
	clockwork_traps -= src
	return ..()

/obj/structure/clockwork/trap/proc/clockwork_trap_placement_valid()
	if(!clockwork_cv_location_valid(src))
		return FALSE
	if(clockwork_traps.len >= length(clockwork_caches) * CLOCK_TRAPS_PER_CACHE)
		return FALSE
	return TRUE

/obj/structure/clockwork/trap/proc/activate()
	return

/obj/structure/clockwork/trap/attackby(obj/item/I, mob/living/user)
	if(istype(I, /obj/item/clockwork_slab) && isclockworkservant(user))
		var/obj/structure/clockwork/trap/first = clockwork_trap_links[I]
		if(QDELETED(first))
			first = null
		if(!first)
			clockwork_trap_links[I] = src
			to_chat(user, "<span class='notice'>You ready [src] to be linked. Use the slab on another trap or trigger.</span>")
		else if(first == src)
			clockwork_trap_links -= I
			to_chat(user, "<span class='notice'>You clear the link.</span>")
		else if(first.z != z)
			to_chat(user, "<span class='warning'>Both ends must be in the same sector.</span>")
		else
			if(!(first in wired_to))
				wired_to += first
				first.wired_to += src
			clockwork_trap_links -= I
			to_chat(user, "<span class='notice'>You link [first] with [src].</span>")
		return TRUE
	return ..()

/obj/structure/clockwork/trap/trigger
	health = CLOCK_TRIGGER_HEALTH
	maxHealth = CLOCK_TRIGGER_HEALTH

/obj/structure/clockwork/trap/trigger/activate()
	if(!wired_to)
		return
	for(var/obj/structure/clockwork/trap/T in wired_to)
		if(istype(T, /obj/structure/clockwork/trap/trigger))
			continue
		if(!QDELETED(T))
			T.activate()

/obj/structure/clockwork/trap/brass_skewer
	name = "brass skewer"
	desc = "A deadly brass spike, cleverly concealed in the floor."
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "brass_skewer"
	health = CLOCK_SKEWER_HEALTH
	maxHealth = CLOCK_SKEWER_HEALTH
	var/triggered = FALSE

/obj/structure/clockwork/trap/brass_skewer/activate()
	if(triggered)
		return
	triggered = TRUE
	icon_state = "[initial(icon_state)]_extended"
	playsound(src, 'sound/machines/clockcult/brass_skewer.ogg', 75, FALSE)
	var/turf/T = get_turf(src)
	var/mob/living/victim = null
	if(T)
		for(var/mob/living/L in T)
			victim = L
			break
	if(!victim || isclockworkservant(victim) || victim.stat == DEAD)
		visible_message("<span class='warning'>A massive brass spike erupts from the ground!</span>")
		return
	victim.visible_message("<span class='boldwarning'>A massive brass spike erupts from the ground, impaling [victim]!</span>", "<span class='userdanger'>A massive brass spike rams through your chest!</span>")
	victim.emote("scream")
	victim.attack_log += text("\[[time_stamp()]\] <font color='orange'>Has been impaled by a [name].</font>")
	log_attack("<font color='red'>[victim.name] ([victim.ckey]) was impaled by \a [src] at [get_coordinates_string(src)].</font>")
	victim.apply_damage(CLOCK_SKEWER_DAMAGE, BRUTE)
	victim.Stun(CLOCK_SKEWER_HOLD_TICKS)
	addtimer(new /callback(victim, nameof(victim::SetStunned()), 0), CLOCK_SKEWER_HOLD_TICKS * SSmob.wait)

/obj/structure/clockwork/trap/steam_vent
	name = "steam vent"
	desc = "Some wired slats embedded in the floor. They feel warm to the touch."
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "steam_vent_0"
	health = CLOCK_STEAM_VENT_HEALTH
	maxHealth = CLOCK_STEAM_VENT_HEALTH

/obj/structure/clockwork/trap/steam_vent/activate()
	opacity = !opacity
	icon_state = "steam_vent_[opacity]"
	if(opacity)
		playsound(src, 'sound/machines/clockcult/steam_whoosh.ogg', 50, TRUE)
	else
		playsound(src, 'sound/machines/clockcult/integration_cog_install.ogg', 50, TRUE)

/obj/structure/clockwork/trap/steam_vent/Crossed(atom/movable/AM)
	..()
	if(isliving(AM) && opacity)
		var/mob/living/L = AM
		L.adjust_fire_stacks(-1)

/obj/structure/clockwork/trap/trigger/lever
	name = "lever"
	desc = "A fancy lever made of wood and capped with brass."
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "lever"
	health = CLOCK_LEVER_HEALTH
	maxHealth = CLOCK_LEVER_HEALTH

/obj/structure/clockwork/trap/trigger/lever/attack_hand(mob/living/user)
	if(user && user.a_intent == I_HURT)
		return ..()
	if(!user)
		return
	user.visible_message("<span class='notice'>[user] pulls [src].</span>", "<span class='notice'>You pull [src]. It clicks, then lifts back upwards.</span>")
	if(wired_to && wired_to.len)
		visible_message("<i>You hear gears clanking.</i>")
	playsound(src, 'sound/items/Deconstruct.ogg', 50, TRUE)
	activate()
	return TRUE

/obj/structure/clockwork/trap/trigger/pressure_sensor
	name = "pressure sensor"
	desc = "A thin plate of brass, barely visible but clearly distinct."
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "pressure_sensor"
	health = CLOCK_PRESSURE_SENSOR_HEALTH
	maxHealth = CLOCK_PRESSURE_SENSOR_HEALTH
	alpha = 50

/obj/structure/clockwork/trap/trigger/pressure_sensor/New()
	. = ..()
	if(QDELETED(src))
		return
	var/turf/T = get_turf(src)
	if(!T)
		return
	for(var/obj/structure/clockwork/trap/Other in T)
		if(Other != src && !istype(Other, /obj/structure/clockwork/trap/trigger))
			wired_to += Other
			Other.wired_to += src

/obj/structure/clockwork/trap/trigger/pressure_sensor/Crossed(atom/movable/AM)
	..()
	if(!isliving(AM))
		return
	var/mob/living/L = AM
	if(L.stat == DEAD || isclockworkservant(L))
		return
	visible_message("<i>*click*</i>")
	playsound(src, 'sound/items/screwdriver2.ogg', 50, TRUE)
	activate()
