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

/obj/structure/clockwork/mania_motor/counts_for_claim()
	return TRUE

/obj/structure/clockwork/mania_motor/process()
	var/area/A = get_area(src)
	if(!anchored || !A || !A.powered(EQUIP))
		return
	A.use_power(CLOCK_MANIA_POWER, EQUIP)
	for(var/mob/living/L in range(CLOCK_MANIA_RANGE, src))
		if(L.stat == DEAD || isclockworkservant(L))
			continue
		var/brain_loss = L.getBrainLoss()
		if(brain_loss < CLOCK_MANIA_BRAIN_CAP)
			var/damage = min(CLOCK_MANIA_BRAIN_PER_TICK, CLOCK_MANIA_BRAIN_CAP - brain_loss)
			if(damage > 0)
				L.adjustBrainLoss(damage)
				L.attack_log += text("\[[time_stamp()]\] <font color='orange'>Has taken [damage] brain damage from a [name].</font>")
				log_attack("<font color='red'>[L.name] ([L.ckey]) took [damage] brain damage from a [name] at [get_coordinates_string(src)].</font>")
		L.hallucination = max(L.hallucination, CLOCK_MANIA_HALLUCINATION_PER_TICK)
