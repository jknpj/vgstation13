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

/obj/structure/clockwork/cache/New()
	..()
	clockwork_caches += src
	processing_objects += src
	next_seed_at = world.time + CLOCK_CACHE_SEED_TIME
	set_clockwork_holomap_marker(CLOCK_HOLOMAP_MARKER_CACHE)

/obj/structure/clockwork/cache/Destroy()
	clear_clockwork_holomap_marker(CLOCK_HOLOMAP_MARKER_CACHE)
	clockwork_caches -= src
	if(vessel)
		if(!QDELETED(vessel))
			var/turf/T = get_turf(src)
			if(T)
				vessel.forceMove(T)
		vessel = null
	return ..()

/obj/structure/clockwork/cache/process()
	if(world.time >= next_seed_at)
		var/area/A = get_area(src)
		var/growth_rate = clockwork_growth_allowed(A)
#if UNIT_TESTS_ENABLED
		if(!isnull(clockwork_w6_test_growth_allowed))
			growth_rate = clockwork_w6_test_growth_allowed
#endif
		next_seed_at = world.time + (growth_rate > 0 ? CLOCK_CACHE_SEED_TIME / growth_rate : CLOCK_CACHE_SEED_TIME)
		if(A && counts_for_cv() && growth_rate > 0)
			for(var/turf/T in range(CLOCK_ADJACENT_RANGE, src))
				if(istype(T, /turf/simulated/wall) && !T.is_clockwork_brass() && clockwork_conversion_allowed(T))
					var/tx = T.x
					var/ty = T.y
					var/tz = T.z
					T.clockworkify()
					var/turf/after = locate(tx, ty, tz)
					if(after && after.is_clockwork_brass())
						clockwork_growth_record(A)
						break
	if(!counts_for_cv())
		next_production_at = 0
		return
	var/brass_wall = FALSE
	for(var/turf/T in range(CLOCK_ADJACENT_RANGE, src))
		if(istype(T, /turf/simulated/wall) && T.is_clockwork_brass() && !T.is_clockwork_dormant())
			brass_wall = TRUE
			break
	if(!brass_wall)
		next_production_at = 0
		return
	var/interval = vessel ? CLOCK_CACHE_PRODUCTION_TIME / CLOCK_CACHE_VESSEL_MULT : CLOCK_CACHE_PRODUCTION_TIME
	if(!next_production_at)
		next_production_at = world.time + interval
	if(world.time < next_production_at)
		return
	next_production_at = world.time + interval
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.add_components(component_type, 1)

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
