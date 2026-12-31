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
	next_convert_at = world.time + CLOCK_MENDING_CONVERT_TIME
	processing_objects += src

/obj/structure/clockwork/mending_motor/process()
	var/area/A = get_area(src)
	if(!anchored || !A || !A.powered(EQUIP))
		return
	A.use_power(CLOCK_MACHINE_POWER, EQUIP)
	for(var/mob/living/L in A)
		if(istype(L, /mob/living/simple_animal/hostile/clockwork))
			if(L.health < L.maxHealth)
				L.adjustBruteLoss(-CLOCK_MENDING_HEAL)
		else if(istype(L, /mob/living/silicon/robot) && isclockworkservant(L))
			var/mob/living/silicon/robot/R = L
			if(R.health < R.maxHealth)
				R.adjustBruteLoss(-CLOCK_MENDING_HEAL)
				R.adjustFireLoss(-CLOCK_MENDING_HEAL)
				R.updatehealth()
	if(world.time < next_convert_at)
		return
	next_convert_at = world.time + CLOCK_MENDING_CONVERT_TIME
	if(!clockwork_growth_permitted(A))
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
	if(isturf(target))
		var/turf/TC = target
		TC.clockworkify()
	else if(isobj(target))
		var/obj/OC = target
		OC.clockworkify()
