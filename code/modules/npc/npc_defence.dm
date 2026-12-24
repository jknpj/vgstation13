/// What a unit with a kinetic accelerator may fight. A hostile that is not listed is avoided.
var/global/list/npc_threat_table = list(
	/mob/living/simple_animal/hostile/asteroid = NPC_THREAT_AVOID,
	/mob/living/simple_animal/hostile/asteroid/basilisk = NPC_THREAT_AVOID,
	/mob/living/simple_animal/hostile/asteroid/basilisk/gorgon = NPC_THREAT_ENGAGE,
	/mob/living/simple_animal/hostile/asteroid/basilisk/skullbot = NPC_THREAT_AVOID,
	/mob/living/simple_animal/hostile/asteroid/goldgrub = NPC_THREAT_IGNORE,
	/mob/living/simple_animal/hostile/asteroid/hivelord = NPC_THREAT_ENGAGE,
	/mob/living/simple_animal/hostile/asteroid/hivelord/guardian = NPC_THREAT_ENGAGE,
	/mob/living/simple_animal/hostile/asteroid/hivelord/boss = NPC_THREAT_AVOID,
	/mob/living/simple_animal/hostile/asteroid/hivelordbrood = NPC_THREAT_ENGAGE,
	/mob/living/simple_animal/hostile/asteroid/hivelordbrood/guardian = NPC_THREAT_ENGAGE,
	// Its tentacles stun and knock down a cyborg.
	/mob/living/simple_animal/hostile/asteroid/goliath = NPC_THREAT_AVOID,
	/mob/living/simple_animal/hostile/asteroid/goliath/snow = NPC_THREAT_AVOID,
	/mob/living/simple_animal/hostile/asteroid/goliath/snow/great = NPC_THREAT_AVOID,
	/mob/living/simple_animal/hostile/asteroid/goliath/david = NPC_THREAT_AVOID,
	/mob/living/simple_animal/hostile/asteroid/goliath/david/dave = NPC_THREAT_AVOID,
	// Breathes fire once fed plasma, and fire brings it back from the dead.
	/mob/living/simple_animal/hostile/asteroid/magmaw = NPC_THREAT_AVOID,
	/mob/living/simple_animal/hostile/asteroid/rockernaut = NPC_THREAT_AVOID,
	/mob/living/simple_animal/hostile/asteroid/rockernaut/boss = NPC_THREAT_AVOID,
	/mob/living/simple_animal/hostile/asteroid/pillow = NPC_THREAT_IGNORE,
	/mob/living/simple_animal/hostile/asteroid/pillow/no_pacify = NPC_THREAT_IGNORE
)

/proc/npc_threat_class(var/mob/living/simple_animal/hostile/H)
	var/class = npc_threat_table[H.type]
	return isnull(class) ? NPC_THREAT_AVOID : class

/// A bolt stops at the first dense thing it meets, so anybody or anything on the way takes it instead of the target.
/proc/npc_line_of_fire_clear(var/mob/living/shooter, var/atom/target)
	var/turf/start = get_turf(shooter)
	var/turf/end = get_turf(target)
	if(!start || !end || start.z != end.z)
		return FALSE
	for(var/turf/T in getline(start, end))
		if(T == start)
			continue
		if(T != end && T.density)
			return FALSE
		for(var/atom/movable/A in T)
			if(A == target)
				continue
			if(isliving(A))
				var/mob/living/L = A
				if(L.stat == DEAD)
					continue
				var/mob/living/simple_animal/hostile/other = L
				if(!istype(other) || npc_threat_class(other) != NPC_THREAT_ENGAGE)
					return FALSE
			else if(A.density && T != end)
				return FALSE
	return TRUE

/// One cardinal step that puts more distance between the unit and the mob, or null when it is cornered.
/proc/npc_step_away_turf(var/mob/living/silicon/robot/npc_unit/U, var/atom/from)
	var/turf/here = get_turf(U)
	for(var/dir in cardinal)
		var/turf/N = get_step(here, dir)
		if(N && get_dist(N, from) > get_dist(here, from) && npc_can_step(U, here, N, U, TRUE))
			return N
	return null
