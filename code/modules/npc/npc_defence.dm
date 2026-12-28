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

/// The tiles a bolt crosses towards the target and on past it. `bresenham_step` never moves diagonally, so this is not `getline`.
/proc/npc_bolt_path(var/turf/start, var/turf/end)
	var/list/path = list()
	var/dist_x = abs(end.x - start.x)
	var/dist_y = abs(end.y - start.y)
	var/dir_x = end.x > start.x ? EAST : WEST
	var/dir_y = end.y > start.y ? NORTH : SOUTH
	var/major = dist_x > dist_y ? dir_x : dir_y
	var/minor = dist_x > dist_y ? dir_y : dir_x
	var/dist_major = max(dist_x, dist_y)
	var/dist_minor = min(dist_x, dist_y)
	var/error = dist_major / 2 - dist_minor
	var/turf/T = start
	while(TRUE)
		if(error < 0)
			T = get_step(T, minor)
			error += dist_major
		else
			T = get_step(T, major)
			error -= dist_minor
		if(!T || get_dist(start, T) > NPC_VIEW_RANGE)
			return path
		path += T

/// A bolt stops at the first dense thing it meets, and one that misses a moving target flies on past it.
/proc/npc_line_of_fire_clear(var/mob/living/shooter, var/atom/target)
	var/turf/start = get_turf(shooter)
	var/turf/end = get_turf(target)
	if(!start || !end || start.z != end.z)
		return FALSE
	var/list/path = npc_bolt_path(start, end)
	if(!length(path))
		return FALSE
	var/leaving = get_dir(start, path[1])
	for(var/obj/O in start)
		if(O.density && (O.flow_flags & ON_BORDER) && (O.dir & leaving))
			return FALSE
	var/reached = FALSE
	for(var/turf/T in path)
		if(T.density)
			return reached
		for(var/atom/movable/A in T)
			// A bolt already in flight is dense too.
			if(A == target || istype(A, /obj/item/projectile))
				continue
			if(isliving(A))
				var/mob/living/L = A
				if(L.stat == DEAD)
					continue
				var/mob/living/simple_animal/hostile/other = L
				if(!istype(other) || npc_threat_class(other) != NPC_THREAT_ENGAGE)
					return FALSE
			else if(istype(A, /obj/mecha))
				return FALSE
			else if(A.density && !reached)
				return FALSE
		if(T == end)
			reached = TRUE
	return reached

/// One cardinal step that puts more distance between the unit and the mob, or null when it is cornered.
/proc/npc_step_away_turf(var/mob/living/silicon/robot/npc_unit/U, var/atom/from)
	var/turf/here = get_turf(U)
	for(var/dir in cardinal)
		var/turf/N = get_step(here, dir)
		if(N && get_dist(N, from) > get_dist(here, from) && npc_can_step(U, here, N, U, TRUE))
			return N
	return null
