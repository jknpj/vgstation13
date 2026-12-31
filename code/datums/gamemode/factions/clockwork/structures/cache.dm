var/global/list/clockwork_caches = list()
var/global/list/clockwork_wardens = list()
var/global/list/clockwork_daemons = list()
var/global/list/clockwork_traps = list()
var/global/list/clockwork_relays = list()
var/global/list/clockwork_trap_links = list()
var/global/list/clockwork_growth_counts = list()

/proc/clockwork_growth_allowed(area/A)
	if(!A)
		return FALSE
	return (clockwork_growth_counts[A] || 0) < CLOCK_GROWTH_MAX_PER_AREA

/proc/clockwork_growth_record(area/A)
	if(!A)
		return
	clockwork_growth_counts[A] = (clockwork_growth_counts[A] || 0) + 1

/atom/proc/is_clockwork_dormant()
	return FALSE

/atom/proc/clockwork_awaken()
	return FALSE

/atom/proc/refresh_clockwork_cv()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_structure(src)
		faction.register_structure(src)

/turf/simulated/wall/mineral/clockwork/is_clockwork_dormant()
	return dormant

/turf/simulated/wall/mineral/clockwork/clockwork_cv()
	return dormant ? 0 : CLOCK_CV_WALL

/turf/simulated/wall/mineral/clockwork/clockwork_awaken()
	if(!dormant)
		return FALSE
	dormant = FALSE
	refresh_clockwork_cv()
	return TRUE

/turf/simulated/wall/mineral/clockwork/ChangeTurf(var/turf/N, var/tell_universe=1, var/force_lighting_update=0, var/allow=1, var/defer_edges=FALSE)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_structure(src)
	return ..()

/turf/simulated/wall/r_wall/mineral/clockwork/New()
	. = ..()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.register_structure(src)

/turf/simulated/wall/r_wall/mineral/clockwork/clockwork_cv()
	return CLOCK_CV_WALL

/turf/simulated/wall/r_wall/mineral/clockwork/ChangeTurf(var/turf/N, var/tell_universe=1, var/force_lighting_update=0, var/allow=1, var/defer_edges=FALSE)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_structure(src)
	return ..()

/obj/structure/window/reinforced/clockwork/is_clockwork_dormant()
	return dormant

/obj/structure/window/reinforced/clockwork/clockwork_cv()
	return dormant ? 0 : CLOCK_CV_WINDOW

/obj/structure/window/reinforced/clockwork/clockwork_awaken()
	if(!dormant)
		return FALSE
	dormant = FALSE
	refresh_clockwork_cv()
	return TRUE

/obj/structure/window/full/reinforced/clockwork/clockwork_cv()
	return CLOCK_CV_WINDOW

/obj/structure/window/full/reinforced/clockwork/New(loc)
	. = ..(loc)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.register_structure(src)

/obj/structure/window/full/reinforced/clockwork/Destroy()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_structure(src)
	return ..()

/obj/structure/table/reinforced/clockwork/is_clockwork_dormant()
	return dormant

/obj/structure/table/reinforced/clockwork/clockwork_cv()
	return dormant ? 0 : CLOCK_CV_TABLE

/obj/structure/table/reinforced/clockwork/clockwork_awaken()
	if(!dormant)
		return FALSE
	dormant = FALSE
	refresh_clockwork_cv()
	return TRUE

/obj/machinery/door/airlock/clockwork/is_clockwork_dormant()
	return dormant

/obj/machinery/door/airlock/clockwork/clockwork_cv()
	return dormant ? 0 : CLOCK_CV_AIRLOCK

/obj/machinery/door/airlock/clockwork/clockwork_awaken()
	if(!dormant)
		return FALSE
	dormant = FALSE
	refresh_clockwork_cv()
	return TRUE

// Shared W6 structure base. W0 owns _structure.dm; these are the parts all W6 structures need.
/obj/structure/clockwork
	anchored = TRUE
	density = TRUE
	health = 100
	maxHealth = 100
	breakable_flags = BREAKABLE_HIT
	breaks_text = "falls apart"
	breaks_sound = 'sound/items/Deconstruct.ogg'

/obj/structure/clockwork/New()
	..()
	if(isnull(health))
		health = maxHealth
	if(isnull(maxHealth))
		maxHealth = health
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.register_structure(src)

/obj/structure/clockwork/Destroy()
	processing_objects -= src
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_structure(src)
	return ..()

/obj/structure/clockwork/ex_act(severity)
	var/damage_mult = CLOCK_EXPLOSION_LIGHT_DAMAGE_MULT
	switch(severity)
		if(1)
			damage_mult = CLOCK_EXPLOSION_SEVERE_DAMAGE_MULT
		if(2)
			damage_mult = CLOCK_EXPLOSION_MEDIUM_DAMAGE_MULT
	take_damage(maxHealth * damage_mult, "bomb")
	return

/obj/structure/clockwork/attack_hand(mob/user)
	if(user && isliving(user) && user.a_intent == I_HURT)
		var/mob/living/L = user
		L.do_attack_animation(src)
		visible_message("<span class='warning'>[L] strikes [src].</span>", "<span class='warning'>You strike [src].</span>")
		take_damage(L.get_unarmed_damage(src))
		return TRUE
	return FALSE

/obj/structure/clockwork/proc/has_apc_power()
	if(!needs_apc_power)
		return TRUE
	var/turf/T = get_turf(src)
	if(!T)
		return FALSE
	var/area/A = get_area(T)
	if(!A || !A.powered(EQUIP))
		return FALSE
	var/obj/machinery/power/apc/APC = A.areaapc
	return APC && APC.operating && APC.cell && APC.cell.charge > 0

/obj/structure/clockwork/proc/use_apc_power(amount)
	if(!amount)
		return
	var/area/A = get_area(src)
	if(A)
		A.use_power(amount, EQUIP)

/obj/structure/clockwork/cache
	name = "tinkerer's cache"
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "tinkerscache"
	cv_value = CLOCK_CV_CACHE
	health = CLOCK_CACHE_HEALTH
	maxHealth = CLOCK_CACHE_HEALTH
	var/component_type = CLOCK_BELLIGERENT
	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = null
	var/next_production_at = 0
	var/next_seed_at = 0
	var/stored = 0

/obj/structure/clockwork/cache/New()
	..()
	clockwork_caches += src
	processing_objects += src
	next_seed_at = world.time + CLOCK_CACHE_SEED_TIME

/obj/structure/clockwork/cache/Destroy()
	clockwork_caches -= src
	if(vessel)
		if(!QDELETED(vessel))
			var/turf/T = get_turf(src)
			if(T)
				vessel.forceMove(T)
		vessel = null
	return ..()

/obj/structure/clockwork/cache/proc/production_interval()
	if(vessel)
		return CLOCK_CACHE_PRODUCTION_TIME / CLOCK_CACHE_VESSEL_MULT
	return CLOCK_CACHE_PRODUCTION_TIME

/obj/structure/clockwork/cache/proc/brass_wall_adjacent()
	for(var/turf/T in range(1, src))
		if((istype(T, /turf/simulated/wall/mineral/clockwork) || istype(T, /turf/simulated/wall/r_wall/mineral/clockwork)) && !T.is_clockwork_dormant())
			return TRUE
	return FALSE

/obj/structure/clockwork/cache/proc/can_produce()
	return counts_for_cv() && brass_wall_adjacent()

/obj/structure/clockwork/cache/process()
	if(world.time >= next_seed_at)
		next_seed_at = world.time + CLOCK_CACHE_SEED_TIME
		var/turf/ST = get_turf(src)
		var/area/A = get_area(src)
		if(ST && clockwork_cv_location_valid(src) && clockwork_growth_allowed(A))
			for(var/turf/T in range(1, src))
				if(istype(T, /turf/simulated/wall) && !istype(T, /turf/simulated/wall/mineral/clockwork) && !istype(T, /turf/simulated/wall/r_wall/mineral/clockwork))
					var/direction = get_dir(ST, T)
					T.clockworkify()
					var/turf/NewT = get_step(ST, direction)
					if(NewT && istype(NewT, /turf/simulated/wall/mineral/clockwork))
						clockwork_growth_record(A)
					break
	if(!can_produce())
		next_production_at = 0
		return
	if(!next_production_at)
		next_production_at = world.time + production_interval()
	if(world.time < next_production_at)
		return
	next_production_at = world.time + production_interval()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction && faction.add_components(component_type, 1) > 0)
		stored = min(stored + 1, CLOCK_CACHE_STORAGE)

/obj/structure/clockwork/cache/attackby(obj/item/I, mob/living/user)
	if(istype(I, /obj/item/device/mmi/posibrain/soul_vessel))
		if(!isclockworkservant(user))
			return ..()
		if(vessel)
			to_chat(user, "<span class='warning'>[src] already holds a vessel.</span>")
			return TRUE
		if(user.drop_item(I, src))
			vessel = I
			to_chat(user, "<span class='notice'>You seat the vessel inside [src].</span>")
		return TRUE
	return ..()

/obj/structure/clockwork/cache/attack_hand(mob/user)
	if(vessel && isliving(user) && isclockworkservant(user) && user.a_intent != I_HURT)
		var/obj/item/device/mmi/posibrain/soul_vessel/V = vessel
		vessel = null
		if(!user.put_in_hands(V))
			V.forceMove(get_turf(src))
		to_chat(user, "<span class='notice'>You remove the vessel from [src].</span>")
		return TRUE
	return ..()

// Brass floors: servants recover from stuns, others are slowed.
/turf/simulated/floor/mineral/clockwork/adjust_slowdown(mob/living/L, current_slowdown)
	if(isliving(L) && !isclockworkservant(L))
		return ..() * CLOCK_BRASS_FLOOR_SLOW
	return ..()

/turf/simulated/floor/mineral/clockwork/Crossed(atom/movable/AM)
	. = ..()
	if(isliving(AM))
		var/mob/living/L = AM
		if(isclockworkservant(L) && L.stunned)
			L.AdjustStunned(-CLOCK_BRASS_FLOOR_REGEN)
