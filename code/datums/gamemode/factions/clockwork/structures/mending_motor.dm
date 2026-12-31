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
	if(!anchored || !has_apc_power())
		return
	var/area/A = get_area(src)
	if(!A)
		return
	for(var/turf/T in A.contents)
		for(var/mob/living/L in T)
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
	if(!clockwork_growth_allowed(A))
		return
	var/list/targets = list()
	for(var/turf/T in A.contents)
		if(istype(T, /turf/simulated/floor) && !istype(T, /turf/simulated/floor/mineral/clockwork))
			targets += T
		else if(istype(T, /turf/simulated/wall) && !istype(T, /turf/simulated/wall/mineral/clockwork) && !istype(T, /turf/simulated/wall/r_wall/mineral/clockwork))
			targets += T
		for(var/obj/O in T)
			if(istype(O, /obj/machinery/door/airlock) && !istype(O, /obj/machinery/door/airlock/clockwork))
				targets += O
	if(!targets.len)
		return
	var/atom/target = pick(targets)
	if(isturf(target))
		var/turf/T2 = target
		T2.clockworkify()
		clockwork_growth_record(A)
	else if(isobj(target))
		var/obj/O2 = target
		O2.clockworkify()
		clockwork_growth_record(A)
