/obj/structure/clockwork/mending_motor
	name = "mending motor"
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "mendingmotor"
	cv_value = CLOCK_CV_MOTOR
	health = CLOCK_MOTOR_HEALTH
	maxHealth = CLOCK_MOTOR_HEALTH
	needs_apc_power = TRUE
	var/next_convert_at = 0

/obj/structure/clockwork/mending_motor/New()
	..()
	var/area/A = get_area(src)
	var/growth_rate = clockwork_growth_allowed(A)
	next_convert_at = world.time + CLOCK_MENDING_CONVERT_TIME / (growth_rate > 0 ? growth_rate : 1)
	processing_objects += src

/obj/structure/clockwork/mending_motor/counts_for_claim()
	return TRUE

/obj/structure/clockwork/mending_motor/process()
	var/area/A = get_area(src)
	if(!anchored || !A || !A.powered(EQUIP))
		return
	A.use_power(CLOCK_MACHINE_POWER, EQUIP)
	var/heal = CLOCK_MENDING_HEAL
	if(is_reebe(src))
		heal *= CLOCK_REEBE_HEAL_MULT
	for(var/mob/living/L in A)
		if(istype(L, /mob/living/simple_animal/hostile/clockwork))
			if(L.health < L.maxHealth)
				L.adjustBruteLoss(-heal)
		else if(istype(L, /mob/living/silicon/robot) && isclockworkservant(L))
			var/mob/living/silicon/robot/R = L
			if(R.health < R.maxHealth)
				R.adjustBruteLoss(-heal)
				R.adjustFireLoss(-heal)
				R.updatehealth()
	if(world.time < next_convert_at)
		return
	var/growth_rate = clockwork_growth_allowed(A)
#if UNIT_TESTS_ENABLED
	if(!isnull(clockwork_w6_test_growth_allowed))
		growth_rate = clockwork_w6_test_growth_allowed
#endif
	next_convert_at = world.time + (growth_rate > 0 ? CLOCK_MENDING_CONVERT_TIME / growth_rate : CLOCK_MENDING_CONVERT_TIME)
	if(!growth_rate)
		return
	var/list/turfs = A.area_turfs
	if(!turfs || !turfs.len)
		return
	var/atom/target = null
	for(var/i in 1 to min(turfs.len, CLOCK_MENDING_TARGET_SAMPLES))
		var/turf/T = turfs[rand(1, turfs.len)]
		if(!T || get_area(T) != A || !clockwork_conversion_allowed(T))
			continue
		if(istype(T, /turf/simulated/floor) && !T.is_clockwork_brass())
			target = T
			break
		if(istype(T, /turf/simulated/wall) && !T.is_clockwork_brass())
			target = T
			break
		for(var/obj/machinery/door/airlock/O in T)
			if(!O.is_clockwork_brass())
				target = O
				break
		if(target)
			break
	if(!target)
		return
	var/recorded = FALSE
	if(isturf(target))
		var/turf/TC = target
		var/tx = TC.x
		var/ty = TC.y
		var/tz = TC.z
		TC.clockworkify()
		var/turf/after = locate(tx, ty, tz)
		recorded = after && after.is_clockwork_brass()
	else if(isobj(target))
		var/obj/OC = target
		var/old_type = OC.type
		var/convert_result = OC.clockwork_convert()
		recorded = convert_result || QDELETED(OC) || OC.type != old_type
	if(recorded)
		clockwork_growth_record(A)
