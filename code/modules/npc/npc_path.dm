/*
	NPC pathfinding.

	Two layers:

	- `npc_find_path` is our own cardinal A* over turfs, bounded by a node budget and paid
	  by us. It never touches the engine's shared pathfinder pool, so local movement can
	  never stall the tick.
	- `npc_get_long_path` uses the engine's pathfinder for the one long route a unit needs
	  at deploy time (robotics to the mining dock). The subsystem serves at most one engine
	  search per fire, so the engine pool wait is bounded.

	Doors count as passable when the unit may open them, because walking opens them. The
	engine's A* refuses closed doors unless an ID proves access, which is why the long path
	gets the unit's synthetic access key.
*/

/// One engine path search for a long route. Returns a list of turfs, or null when the
/// engine found no route. The subsystem serves this one search per fire, so the engine
/// pool wait is bounded to the searches it already serialized.
/proc/npc_get_long_path(var/mob/living/mover, var/turf/goal, var/obj/item/weapon/card/id/access_key, var/turf/exclude = null)
	if(!mover || !goal || !access_key || !isturf(mover.loc))
		return null
	return get_walkable_path_to(mover, goal, max_distance = NPC_LONG_PATH_BUDGET, id = access_key, simulated_only = TRUE, exclude = exclude)

/// First step of an engine path that the body cannot actually cross (its own Cross rules),
/// or null when the whole path is walkable. The engine search ignores `Cross`, so a route
/// through plastic flaps has to be rejected and re-searched with the tile excluded.
/proc/npc_path_blocked_turf(var/atom/movable/mover, var/list/path)
	if(!mover || !length(path))
		return null
	var/turf/prev = get_turf(mover)
	for(var/turf/step in path)
		if(!npc_can_step(mover, prev, step))
			return step
		prev = step
	return null

#define NPC_NEIGHBOUR(c) list(get_step(c, NORTH), get_step(c, SOUTH), get_step(c, EAST), get_step(c, WEST))

/// Cardinal A* from the mover's turf to the goal turf. Returns a list of turfs (excluding
/// the start) or null.
/proc/npc_find_path(var/atom/movable/mover, var/turf/goal, var/max_nodes = NPC_PATH_NODE_LIMIT, var/mob/opener = null, var/mobs_block = FALSE, var/turf/exclude = null, var/turf/from = null)
	if(!mover || !goal || (!from && !isturf(mover.loc)))
		return null

	var/turf/start = from ? from : get_turf(mover)
	if(!start || start.z != goal.z)
		return null
	if(start == goal)
		return list()

	var/list/open = list(start)
	var/list/came_from = list()
	var/list/cost = list()
	var/list/guess = list()
	cost[start] = 0
	guess[start] = npc_heuristic(start, goal)

	var/expanded = 0
	while(length(open))
		expanded++
		if(expanded > max_nodes)
			return null

		var/turf/current = open[1]
		for(var/turf/candidate in open)
			if(guess[candidate] < guess[current])
				current = candidate

		if(current == goal)
			return npc_rebuild_path(came_from, current)

		open -= current

		for(var/turf/next in NPC_NEIGHBOUR(current))
			if(!npc_can_step(mover, current, next, opener, mobs_block, exclude))
				continue
			var/tentative = cost[current] + 1
			if(!isnull(cost[next]) && tentative >= cost[next])
				continue
			came_from[next] = current
			cost[next] = tentative
			guess[next] = tentative + npc_heuristic(next, goal)
			if(!(next in open))
				open += next

#if NPC_TRACE_ENABLED
	log_game("[NPC_TRACE_PREFIX] path: no route for [mover] from ([start.x],[start.y],[start.z]) to ([goal.x],[goal.y],[goal.z]) expanded=[expanded]")
#endif
	return null

/// Manhattan distance: cardinal steps only.
/proc/npc_heuristic(var/turf/a, var/turf/b)
	return abs(a.x - b.x) + abs(a.y - b.y)

/proc/npc_rebuild_path(var/list/came_from, var/turf/end)
	var/list/path = list(end)
	var/turf/walker = end
	while(came_from[walker])
		walker = came_from[walker]
		path.Insert(1, walker)
	if(length(path))
		path.Cut(1, 2) // drop the start turf: the caller is already there
	return path

/// A turf a unit could stand on: not dense, not space, no dense atom except a door it can
/// open and other mobs.
/proc/npc_turf_walkable(var/turf/T)
	if(!T || T.density)
		return FALSE
	if(istype(T, /turf/space) || istype(T, /turf/unsimulated/wall))
		return FALSE
	for(var/atom/A in T)
		if(!A.density)
			continue
		if(ismob(A)) // people are not walls
			continue
		if(istype(A, /obj/machinery/door))
			continue
		return FALSE
	return TRUE

/// Nearest standable turf to a goal that is itself blocked (a wall sign, a poster, a
/// machine): the unit walks next to it instead of into it.
/proc/npc_standable_near(var/turf/goal)
	if(npc_turf_walkable(goal))
		return goal
	for(var/dir in cardinal)
		var/turf/T = get_step(goal, dir)
		if(npc_turf_walkable(T))
			return T
	return null

/// Nearest walkable cardinal neighbour of a goal, by distance to `from`.
/proc/npc_nearest_standable(var/turf/goal, var/atom/from)
	if(!goal)
		return null
	if(npc_turf_walkable(goal))
		return goal
	var/turf/best
	for(var/dir in cardinal)
		var/turf/N = get_step(goal, dir)
		if(!N || !npc_turf_walkable(N))
			continue
		if(!best || (from && get_dist(from, N) < get_dist(from, best)))
			best = N
	return best
/proc/npc_turf_free(var/turf/T)
	if(!T || T.density)
		return FALSE
	if(istype(T, /turf/space))
		return FALSE
	for(var/atom/A in T)
		if(A.density)
			return FALSE
	return TRUE

/// Can the mover walk from one turf to the adjacent one?
/proc/npc_can_step(var/atom/movable/mover, var/turf/origin, var/turf/dest, var/mob/opener = null, var/mobs_block = FALSE, var/turf/exclude = null)
	if(!dest || dest.density || dest == exclude)
		return FALSE
	if(istype(dest, /turf/space))
		return FALSE
	if(istype(dest, /turf/unsimulated/wall))
		return FALSE
	if(dest.z != origin.z)
		return FALSE
	// A diagonal step needs one of its two corner tiles open: the same corner rule that lets
	// a pulled object follow (`/turf/Adjacent`, adjacent.dm:36-72; living.dm:691).
	var/sdir = get_dir(origin, dest)
	if(sdir & (sdir - 1))
		var/turf/c1 = get_step(origin, sdir & (NORTH|SOUTH))
		var/turf/c2 = get_step(origin, sdir & (EAST|WEST))
		if(!npc_corner_open(c1) && !npc_corner_open(c2))
			return FALSE

	for(var/atom/A in dest)
		if(!A.density)
			// A non-dense atom can still refuse the crossing through its own Cross()
			// (plastic flaps: `flaps.dm:69` refuses any standing living mob, players
			// included; windows and shields use the same hook).
			if(!ismob(A) && !A.Cross(mover, dest))
				return FALSE
			continue
		if(ismob(A)) // people are not walls, unless the caller routes around them
			if(mobs_block)
				return FALSE
			continue
		if(npc_pushable(A, origin, dest))
			continue
		if(istype(A, /obj/machinery/door))
			var/obj/machinery/door/D = A
			// A door with no access requirement opens for anyone; one that asks for an ID
			// has to accept this unit before it can be part of a route.
			if(!D.requiresID() || D.allowed(mover) || (opener && D.allowed(opener)))
				continue
			return FALSE
		return FALSE

	return TRUE

/// A corner tile a diagonal move or a trailing pull can cut through.
/proc/npc_corner_open(var/turf/T)
	return T && !T.density && npc_turf_free(T)

/// An ore box a step from `origin` into `dest` would push one tile further (living.dm:1429-1446):
/// unanchored, and the tile beyond it is free.
/proc/npc_pushable(var/atom/movable/A, var/turf/origin, var/turf/dest)
	if(!istype(A, /obj/structure/ore_box) || A.anchored || !origin || !dest)
		return FALSE
	var/sdir = get_dir(origin, dest)
	if(sdir & (sdir - 1))
		return FALSE
	var/turf/beyond = get_step(dest, sdir)
	return beyond && !istype(beyond, /turf/space) && npc_turf_free(beyond)

/// Repairs an engine route around tiles the body cannot cross (plastic flaps and other
/// Cross() refusals the engine ignores): each blocked stretch becomes a short local detour
/// that honours the body's own crossing, rejoining the route further on. Null if a stretch
/// cannot be bypassed.
/proc/npc_repair_path(var/mob/living/mover, var/list/path, var/mob/opener = null)
	if(!mover || !length(path))
		return null
	var/list/out = list()
	var/turf/prev = get_turf(mover)
	var/i = 1
	while(i <= length(path))
		var/turf/T = path[i]
		if(npc_can_step(mover, prev, T, opener))
			out += T
			prev = T
			i++
			continue
		var/list/detour = null
		var/j
		for(j = i + 1 to min(length(path), i + NPC_PATH_REPAIR_LOOKAHEAD))
			var/turf/rejoin = path[j]
			if(!npc_turf_walkable(rejoin))
				continue
			detour = npc_find_path(mover, rejoin, NPC_PATH_REPAIR_NODES, opener, FALSE, null, prev)
			if(length(detour))
				break
		if(!length(detour))
			return null
		out += detour
		prev = out[length(out)]
		i = j + 1
	return out

#undef NPC_NEIGHBOUR
