/obj/structure/clockwork/mania_motor
	name = "mania motor"
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "maniamotor"
	cv_value = CLOCK_CV_MOTOR
	health = CLOCK_MOTOR_HEALTH
	maxHealth = CLOCK_MOTOR_HEALTH
	needs_apc_power = TRUE

/obj/structure/clockwork/mania_motor/New()
	..()
	processing_objects += src

/obj/structure/clockwork/mania_motor/process()
	if(!anchored || !has_apc_power())
		return
	use_apc_power(CLOCK_MANIA_POWER)
	for(var/mob/living/L in range(CLOCK_MANIA_RANGE, src))
		if(L.stat == DEAD || isclockworkservant(L))
			continue
		if(L.brainloss < CLOCK_MANIA_BRAIN_CAP)
			L.adjustBrainLoss(min(CLOCK_MANIA_BRAIN_PER_TICK, CLOCK_MANIA_BRAIN_CAP - L.brainloss))
		L.hallucination = max(L.hallucination, CLOCK_MANIA_HALLUCINATION_PER_TICK)
