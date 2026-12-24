// One cardinal A* (`datum/npc_search`) for both layers: whole for local movement, sliced across subsystem fires for a long route.

/// First step of a route that the body cannot actually cross (its own Cross rules), or null when the whole path is walkable.
/proc/npc_path_blocked_turf(var/atom/movable/mover, var/list/path)
	if(!mover || !length(path))
		return null
	var/turf/prev = get_turf(mover)
	for(var/turf/step in path)
		if(!npc_can_step(mover, prev, step))
			return step
		prev = step
	return null

/proc/npc_find_path(var/atom/movable/mover, var/turf/goal, var/max_nodes = NPC_PATH_NODE_LIMIT, var/mob/opener = null, var/mobs_block = FALSE, var/turf/exclude = null, var/turf/from = null)
	if(!mover || !goal || (!from && !isturf(mover.loc)))
		return null
	var/datum/npc_search/S = new(mover, goal, max_nodes, opener, mobs_block, exclude, from)
	S.advance(max_nodes + 1)
#if NPC_TRACE_ENABLED
	if(!S.result)
		log_game("[NPC_TRACE_PREFIX] path: no route for [mover] to ([goal.x],[goal.y],[goal.z]) expanded=[S.expanded]")
#endif
	return S.result

/// Manhattan distance: cardinal steps only.
/proc/npc_heuristic(var/turf/a, var/turf/b)
	return abs(a.x - b.x) + abs(a.y - b.y)

/// A turf a unit could stand on: not dense, not space, no dense atom except a door it can open and other mobs.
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

/// Nearest standable turf to a goal that is itself blocked: the unit walks next to it instead of into it.
/proc/npc_standable_near(var/turf/goal)
	if(npc_turf_walkable(goal))
		return goal
	for(var/dir in cardinal)
		var/turf/T = get_step(goal, dir)
		if(npc_turf_walkable(T))
			return T
	return null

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

/proc/npc_can_dig(var/atom/movable/mover)
	if(!istype(mover, /mob/living/silicon/robot/npc_unit))
		return FALSE
	var/mob/living/silicon/robot/npc_unit/U = mover
	if(!U.module || !U.module.modules)
		return FALSE
	for(var/obj/item/weapon/pickaxe/P in U.module.modules)
		return TRUE
	return FALSE

/// Dangerous deposits, the space-like and jungle variants, and the rock that seals the outpost into space are never diggable.
/proc/npc_turf_diggable(var/atom/movable/mover, var/turf/T)
	return npc_rock_diggable(T) && npc_can_dig(mover)

/// The dig search checks the mover's drill once, up front, and asks this per tile.
/proc/npc_rock_diggable(var/turf/T)
	if(!T || !T.density || !istype(T, /turf/unsimulated/mineral))
		return FALSE
	if(istype(T, /turf/unsimulated/mineral/gibtonite) || istype(T, /turf/unsimulated/mineral/air) || istype(T, /turf/unsimulated/mineral/internal/air) || istype(T, /turf/unsimulated/mineral/jungle_underground) || istype(T, /turf/unsimulated/mineral/hive))
		return FALSE
	return !npc_rock_seals_outpost(T)

/// Only the dig search uses NPC_STEP_DIG; every BFS helper, validator, repair, dock and line-approach check stays walk-only through npc_can_step.
/proc/npc_step_class(var/atom/movable/mover, var/turf/from, var/turf/dest)
	if(!dest)
		return NPC_STEP_BLOCKED
	if(npc_turf_diggable(mover, dest))
		return NPC_STEP_DIG
	return npc_can_step(mover, from, dest, mover, FALSE) ? NPC_STEP_WALK : NPC_STEP_BLOCKED

/proc/npc_can_step(var/atom/movable/mover, var/turf/origin, var/turf/dest, var/mob/opener = null, var/mobs_block = FALSE, var/turf/exclude = null)
	if(!dest || dest == exclude)
		return FALSE
	if(istype(dest, /turf/space))
		return FALSE
	if(istype(dest, /turf/unsimulated/wall))
		return FALSE
	if(dest.z != origin.z)
		return FALSE
	if(dest.density)
		return FALSE
	if(istype(mover, /mob/living/silicon/robot/npc_unit))
		var/mob/living/silicon/robot/npc_unit/U = mover
		if(U.area_is_forbidden(dest))
			return FALSE
	// A diagonal step needs one of its two corner tiles open.
	var/sdir = get_dir(origin, dest)
	if(sdir & (sdir - 1))
		var/turf/c1 = get_step(origin, sdir & (NORTH|SOUTH))
		var/turf/c2 = get_step(origin, sdir & (EAST|WEST))
		if(!npc_corner_open(c1) && !npc_corner_open(c2))
			return FALSE

	for(var/atom/A in dest)
		if(!A.density)
			// A non-dense atom can still refuse the crossing through its own Cross() (plastic flaps.
			if(!ismob(A) && !A.Cross(mover, dest))
				return FALSE
			continue
		if(ismob(A)) // people are not walls, unless the caller routes around them
			if(mobs_block)
				return FALSE
			continue
		if(npc_pushable(A, origin, dest, mover))
			continue
		if(istype(A, /obj/machinery/door))
			var/obj/machinery/door/D = A
			// A door with no access requirement opens for anyone; one that asks for an ID has to accept this unit before it can be part of a route.
			if(!D.requiresID() || D.allowed(mover) || (opener && D.allowed(opener)))
				continue
			return FALSE
		return FALSE

	return TRUE

/proc/npc_corner_open(var/turf/T)
	return T && !T.density && npc_turf_free(T)

/// An ore box a step from `origin` into `dest` would push one tile further: unanchored, and the tile beyond it is free.
/proc/npc_pushable(var/atom/movable/A, var/turf/origin, var/turf/dest, var/atom/movable/mover = null)
	if(!istype(A, /obj/structure/ore_box) || A.anchored || !origin || !dest)
		return FALSE
	// Walking into your own towed box breaks the pull and jams it ahead of you.
	if(ismob(mover))
		var/mob/M = mover
		if(M.pulling == A)
			return FALSE
	var/sdir = get_dir(origin, dest)
	if(sdir & (sdir - 1))
		return FALSE
	var/turf/beyond = get_step(dest, sdir)
	if(!beyond || istype(beyond, /turf/space) || !npc_turf_free(beyond))
		return FALSE
	// Never shove an ore box onto or off the processing line input: a box placed there is unloading.
	var/turf/line_input = npc_line_input_of(mover)
	if(line_input && (dest == line_input || beyond == line_input))
		return FALSE
	return TRUE

/// Repairs an engine route around tiles the body cannot cross (plastic flaps and other Cross() refusals the engine ignores).
/proc/npc_repair_path(var/mob/living/mover, var/list/path, var/mob/opener = null)
	if(!mover || !length(path))
		return null
	var/list/out = list()
	var/turf/prev = get_turf(mover)
	var/nodes_left = NPC_PATH_REPAIR_NODES
	var/usage_at_start = world.tick_usage
	var/i = 1
	while(i <= length(path))
		var/turf/T = path[i]
		if(npc_can_step(mover, prev, T, opener))
			out.Add(T)
			prev = T
			i++
			continue
		var/list/detour = null
		var/j
		var/max_j = min(length(path), i + NPC_PATH_REPAIR_LOOKAHEAD)
		for(j = i + 1 to max_j)
			if(nodes_left <= 0)
				return null
			var/turf/rejoin = path[j]
			if(!npc_turf_walkable(rejoin))
				continue
			var/datum/npc_search/S = new(mover, rejoin, nodes_left, opener, FALSE, null, prev)
			S.advance(nodes_left + 1)
			var/budget_before = nodes_left
			nodes_left -= S.expanded
			if(length(S.result))
				detour = S.result
				break
			// Exhausting the open set without hitting the node cap proves `prev` is sealed off from this stretch.
			if(S.expanded < budget_before)
				return null
			if(TICK_CHECK || world.tick_usage < usage_at_start || world.tick_usage - usage_at_start > npc_search_slice_pct)
				return null
		if(!length(detour))
			return null
		out += detour
		prev = out[length(out)]
		i = j + 1
	return out
