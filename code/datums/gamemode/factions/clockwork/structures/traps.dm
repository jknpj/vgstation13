/obj/structure/clockwork/trap
	health = CLOCK_TRAP_HEALTH
	maxHealth = CLOCK_TRAP_HEALTH
	density = FALSE
	cv_value = CLOCK_CV_TRAP
	var/list/wired_to = list()

/obj/structure/clockwork/trap/New()
	. = ..()
	clockwork_traps += src
	var/turf/T = get_turf(src)
	if(!T)
		return
	var/obj/structure/clockwork/trap/partner = null
	if(istype(src, /obj/structure/clockwork/trap/trigger/pressure_sensor))
		for(var/obj/structure/clockwork/trap/Other in T)
			if(Other != src && !istype(Other, /obj/structure/clockwork/trap/trigger))
				partner = Other
				break
	else if(!istype(src, /obj/structure/clockwork/trap/trigger))
		for(var/obj/structure/clockwork/trap/trigger/pressure_sensor/S in T)
			partner = S
			break
	if(partner)
		wired_to += partner
		partner.wired_to += src

/obj/structure/clockwork/trap/Destroy()
	if(wired_to)
		for(var/obj/structure/clockwork/trap/T in wired_to)
			if(!QDELETED(T) && T.wired_to)
				T.wired_to -= src
		wired_to = null
	clockwork_traps -= src
	for(var/obj/item/clockwork_slab/S in clockwork_trap_links.Copy())
		if(QDELETED(S) || clockwork_trap_links[S] == src)
			clockwork_trap_links -= S
	return ..()

/obj/structure/clockwork/trap/proc/activate(mob/triggerer = null)
	return

/obj/structure/clockwork/trap/attackby(obj/item/I, mob/living/user)
	if(istype(I, /obj/item/clockwork_slab) && isclockworkservant(user))
		for(var/obj/item/clockwork_slab/S in clockwork_trap_links.Copy())
			if(QDELETED(S))
				clockwork_trap_links -= S
		var/obj/structure/clockwork/trap/first = clockwork_trap_links[I]
		if(first && QDELETED(first))
			clockwork_trap_links -= I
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

/obj/structure/clockwork/trap/trigger/activate(mob/triggerer = null)
	if(!wired_to)
		return
	for(var/obj/structure/clockwork/trap/T in wired_to)
		if(istype(T, /obj/structure/clockwork/trap/trigger))
			continue
		if(!QDELETED(T))
			T.activate(triggerer)

/obj/structure/clockwork/trap/brass_skewer
	name = "brass skewer"
	desc = "A deadly brass spike, cleverly concealed in the floor."
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "brass_skewer"
	health = CLOCK_SKEWER_HEALTH
	maxHealth = CLOCK_SKEWER_HEALTH
	var/triggered = FALSE
	var/retract_timer = null

/obj/structure/clockwork/trap/brass_skewer/Destroy()
	if(retract_timer)
		deltimer(retract_timer)
		retract_timer = null
	return ..()

/obj/structure/clockwork/trap/brass_skewer/proc/retract()
	retract_timer = null
	triggered = FALSE
	icon_state = initial(icon_state)

/obj/structure/clockwork/trap/brass_skewer/activate(mob/triggerer = null)
	if(triggered)
		return
	triggered = TRUE
	icon_state = "[initial(icon_state)]_extended"
	retract_timer = addtimer(new /callback(src, nameof(src::retract())), CLOCK_SKEWER_HOLD_TICKS * SSmob.wait, TIMER_STOPPABLE)
	playsound(src, 'sound/machines/clockcult/brass_skewer.ogg', 75, FALSE)
	var/turf/T = get_turf(src)
	var/mob/living/victim = null
	if(T)
		for(var/mob/living/L in T)
			if(L.stat == DEAD || isclockworkservant(L))
				continue
			victim = L
			break
	if(!victim)
		visible_message("<span class='warning'>A massive brass spike erupts from the ground!</span>")
		return
	var/trigger_text = triggerer ? ", triggered by [triggerer.name] ([triggerer.ckey])" : ""
	victim.visible_message("<span class='boldwarning'>A massive brass spike erupts from the ground, impaling [victim]!</span>", "<span class='userdanger'>A massive brass spike rams through your chest!</span>")
	victim.emote("scream")
	victim.attack_log += text("\[[time_stamp()]\] <font color='orange'>Has been impaled by a [name][trigger_text].</font>")
	if(triggerer)
		triggerer.attack_log += text("\[[time_stamp()]\] <font color='red'>Triggered a [name], impaling [victim.name] ([victim.ckey]).</font>")
	log_attack("<font color='red'>[victim.name] ([victim.ckey]) was impaled by \a [src][trigger_text] at [get_coordinates_string(src)].</font>")
	victim.apply_damage(CLOCK_SKEWER_DAMAGE, BRUTE)
	victim.Stun(CLOCK_SKEWER_HOLD_TICKS)

/obj/structure/clockwork/trap/steam_vent
	name = "steam vent"
	desc = "Some wired slats embedded in the floor. They feel warm to the touch."
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "steam_vent_0"
	health = CLOCK_STEAM_VENT_HEALTH
	maxHealth = CLOCK_STEAM_VENT_HEALTH

/obj/structure/clockwork/trap/steam_vent/activate(mob/triggerer = null)
	set_opacity(!opacity)
	icon_state = "steam_vent_[opacity]"
	if(opacity)
		playsound(src, 'sound/machines/clockcult/steam_whoosh.ogg', 50, TRUE)
	else
		playsound(src, 'sound/machines/clockcult/integration_cog_install.ogg', 50, TRUE)

/obj/structure/clockwork/trap/steam_vent/Crossed(atom/movable/AM)
	..()
	if(isliving(AM) && opacity)
		var/mob/living/L = AM
		L.adjust_fire_stacks(-CLOCK_STEAM_VENT_FIRESTACKS)

/obj/structure/clockwork/trap/trigger/lever
	name = "lever"
	desc = "A fancy lever made of wood and capped with brass."
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "lever"
	health = CLOCK_LEVER_HEALTH
	maxHealth = CLOCK_LEVER_HEALTH

/obj/structure/clockwork/trap/trigger/lever/attack_hand(mob/living/user)
	if(!user)
		return
	if(user.a_intent == I_HURT)
		return ..()
	user.visible_message("<span class='notice'>[user] pulls [src].</span>", "<span class='notice'>You pull [src]. It clicks, then lifts back upwards.</span>")
	if(wired_to && wired_to.len)
		visible_message("<i>You hear gears clanking.</i>")
	playsound(src, 'sound/items/Deconstruct.ogg', 50, TRUE)
	activate(user)
	return TRUE

/obj/structure/clockwork/trap/trigger/pressure_sensor
	name = "pressure sensor"
	desc = "A thin plate of brass, barely visible but clearly distinct."
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "pressure_sensor"
	health = CLOCK_PRESSURE_SENSOR_HEALTH
	maxHealth = CLOCK_PRESSURE_SENSOR_HEALTH
	alpha = 50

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
