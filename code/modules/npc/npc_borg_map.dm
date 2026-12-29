/proc/npc_find_walkable_turf_in_areas(var/list/area_types, var/z)
	for(var/area_type in area_types)
		for(var/area/A in areas)
			if(!istype(A, area_type))
				continue
			for(var/turf/T in A.contents)
				if(T.z != z || !npc_turf_free(T))
					continue
				return T
	return null

/proc/npc_find_line_switch(var/obj/machinery/mineral/unloading_machine/M)
	if(!M)
		return null
	var/obj/machinery/conveyor/C = locate() in get_step(M, M.dir)
	if(!C || !C.id_tag)
		return null
	for(var/obj/machinery/conveyor_switch/S in range(NPC_LINE_SWITCH_RADIUS, M))
		if(!S.gcDestroyed && S.id_tag == C.id_tag)
			return S
	return null

/proc/npc_find_line_smelter(var/obj/machinery/mineral/unloading_machine/M)
	if(!M || M.gcDestroyed)
		return null
	#if UNIT_TESTS_ENABLED
	var/any_area = SSnpc_units && SSnpc_units.dispatcher && SSnpc_units.dispatcher.allow_any_line_area
	#else
	var/any_area = FALSE
	#endif
	var/obj/machinery/mineral/processing_unit/best = null
	for(var/obj/machinery/mineral/processing_unit/P in range(NPC_LINE_RADIUS, M))
		if(P.gcDestroyed || P.z != M.z || istype(P, /obj/machinery/mineral/processing_unit/recycle))
			continue
		if(!any_area && !istype(get_area(P), /area/mine))
			continue
		if(!best || get_dist(M, P) < get_dist(M, best))
			best = P
	return best

/proc/npc_find_smelter_console(var/obj/machinery/mineral/processing_unit/P)
	if(!P || P.gcDestroyed || !P.id_tag)
		return null
	var/obj/machinery/computer/smelting/best = null
	for(var/obj/machinery/computer/smelting/C in machines)
		if(C.gcDestroyed || C.z != P.z || C.smelter_tag != P.id_tag)
			continue
		if(!best || get_dist(P, C) < get_dist(P, best))
			best = C
	return best

/// Only the nearest NPC_ENDPOINT_CANDIDATES by straight-line distance get a walking-route measurement.
/proc/npc_find_processing_endpoint(var/z, var/turf/from = null, var/datum/claimant = null)
	#if UNIT_TESTS_ENABLED
	var/any_area = SSnpc_units && SSnpc_units.dispatcher && SSnpc_units.dispatcher.allow_any_line_area
	#else
	var/any_area = FALSE
	#endif
	var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
	if(!any_area && D)
		var/obj/machinery/mineral/unloading_machine/cached = D.cache_get("line", z)
		if(cached && !cached.gcDestroyed && !D.endpoint_is_bad(cached, claimant))
			var/turf/cached_input = get_step(cached, opposite_dirs[cached.dir])
			if(cached_input && !istype(cached_input, /turf/space) && npc_input_haulable(cached_input))
				return cached

	var/list/candidates = list()
	var/list/seen = list()
	for(var/obj/machinery/mineral/processing_unit/P in machines)
		if(P.gcDestroyed || P.z != z || (!any_area && !istype(get_area(P), /area/mine)))
			continue
		for(var/obj/machinery/mineral/unloading_machine/M in range(NPC_LINE_RADIUS, P))
			if(seen[M])
				continue
			seen[M] = TRUE
			if(M.gcDestroyed || (!any_area && !istype(get_area(M), /area/mine)))
				continue
			if(D && D.endpoint_is_bad(M, claimant))
				continue
			// The box goes on the side the machine loads from.
			var/turf/input_turf = get_step(M, opposite_dirs[M.dir])
			if(!input_turf || istype(input_turf, /turf/space) || !npc_input_haulable(input_turf))
				continue
			var/dist = from ? get_dist(from, input_turf) : 0
			candidates.Add(list(list(M, input_turf, dist)))

	if(!length(candidates))
		return null

	for(var/i = 1 to length(candidates) - 1)
		var/best_i = i
		for(var/j = i + 1 to length(candidates))
			if(npc_endpoint_candidate_better(candidates[j], candidates[best_i]))
				best_i = j
		if(best_i != i)
			var/list/tmp = candidates[i]
			candidates[i] = candidates[best_i]
			candidates[best_i] = tmp

	var/datum/npc_borg_brain/claimant_brain = istype(claimant, /datum/npc_borg_brain) ? claimant : null
	var/atom/opener = claimant_brain ? claimant_brain.body : null
	var/obj/machinery/mineral/unloading_machine/best = null
	var/best_len = NPC_UNREACHABLE_DISTANCE
	var/limit = min(length(candidates), NPC_ENDPOINT_CANDIDATES)
	for(var/i = 1 to limit)
		var/list/cand = candidates[i]
		var/obj/machinery/mineral/unloading_machine/M = cand[1]
		var/len = npc_endpoint_path_length(from, cand[2], opener)
		if(!best || len < best_len || (len == best_len && (M.x < best.x || (M.x == best.x && M.y < best.y))))
			best = M
			best_len = len
	// If every near candidate is walled off, keep measuring until a reachable one is found.
	if(best_len == NPC_UNREACHABLE_DISTANCE)
		for(var/i = limit + 1 to min(length(candidates), limit + NPC_ENDPOINT_CANDIDATES))
			var/list/cand = candidates[i]
			var/obj/machinery/mineral/unloading_machine/M = cand[1]
			var/len = npc_endpoint_path_length(from, cand[2], opener)
			if(len < best_len || (len == best_len && best && (M.x < best.x || (M.x == best.x && M.y < best.y))))
				best = M
				best_len = len
			if(best_len != NPC_UNREACHABLE_DISTANCE)
				break
	if(best && !any_area && D)
		D.cache_set("line", z, best)
	return best

/proc/npc_endpoint_candidate_better(var/list/a, var/list/b)
	if(a[3] != b[3])
		return a[3] < b[3]
	var/obj/machinery/mineral/unloading_machine/A = a[1]
	var/obj/machinery/mineral/unloading_machine/B = b[1]
	if(A.x != B.x)
		return A.x < B.x
	return A.y < B.y

/proc/npc_endpoint_path_length(var/turf/from, var/turf/goal, var/atom/opener = null)
	if(!from || !goal)
		return NPC_UNREACHABLE_DISTANCE
	if(ismovable(opener))
		var/list/p = npc_find_path(opener, goal, NPC_ENDPOINT_NODES, opener, FALSE, null, from)
		return length(p) ? length(p) : NPC_UNREACHABLE_DISTANCE
	var/obj/item/probe = new /obj/item(from)
	var/list/p = npc_find_path(probe, goal, NPC_ENDPOINT_NODES, opener)
	var/len = length(p) ? length(p) : NPC_UNREACHABLE_DISTANCE
	qdel(probe)
	return len

/// Raw asteroid and rock are not a built line; other unsimulated floors (airless walkways) are.
/proc/npc_raw_asteroid(var/turf/T)
	return istype(T, /turf/unsimulated/floor/asteroid) || istype(T, /turf/unsimulated/mineral)

/// A borg starting on a door cannot be routed from it.
/proc/npc_turf_has_door(var/turf/T)
	if(!T)
		return FALSE
	for(var/obj/machinery/door/D in T)
		return TRUE
	return FALSE

/proc/npc_in_reach(var/mob/body, var/atom/A)
	return body && A && body.Adjacent(A)

/proc/npc_turf_static_walkable(var/turf/T)
	if(!T || T.density || istype(T, /turf/space) || istype(T, /turf/unsimulated/wall))
		return FALSE
	for(var/atom/A in T)
		if(!A.density || ismob(A) || istype(A, /obj/machinery/door))
			continue
		if(istype(A, /atom/movable))
			var/atom/movable/AM = A
			if(!AM.anchored)
				continue
		return FALSE
	return TRUE

/proc/npc_turf_static_free(var/turf/T)
	if(!T || T.density || istype(T, /turf/space))
		return FALSE
	return !npc_turf_pinned(T)

/proc/npc_input_usable(var/turf/input)
	if(!input || npc_raw_asteroid(input))
		return FALSE
	for(var/sdir in cardinal)
		var/turf/S = get_step(input, sdir)
		if(!S || npc_raw_asteroid(S) || !npc_turf_static_free(S))
			continue
		for(var/udir in alldirs)
			var/turf/U = get_step(input, udir)
			if(!U || U == S || U == input || !npc_turf_static_free(U))
				continue
			if(udir & (udir - 1))
				// Diagonal U: at least one of the two orthogonal tiles must be passable.
				var/passable = FALSE
				for(var/d in NPC_ORTHOGONALS_OF(udir))
					var/turf/T = get_step(input, d)
					if(!T || T == S || T.density || !npc_turf_static_free(T))
						continue
					passable = TRUE
					break
				if(!passable)
					continue
			return TRUE
	return FALSE

/proc/npc_unloader_input_turf(var/obj/machinery/mineral/unloading_machine/M)
	if(!M)
		return null
	return get_step(M, opposite_dirs[M.dir])

/proc/npc_find_ore_box_near(var/turf/around, var/z, var/datum/claimant = null)
	if(!around)
		return null
	var/obj/structure/ore_box/best = null
	var/datum/npc_borg_brain/claimant_brain = istype(claimant, /datum/npc_borg_brain) ? claimant : null
	for(var/obj/structure/ore_box/B in range(NPC_ORE_BOX_RADIUS, around))
		if(B.z != z)
			continue
		if(istype(get_area(B), /area/shuttle))
			continue
		if(npc_box_taken(B, claimant))
			continue
		if(claimant_brain && claimant_brain.memory && claimant_brain.memory.is_blacklisted(B))
			continue
		// A box nobody can stand beside can never be picked up: skip it for a reachable one.
		var/turf/stand = npc_nearest_standable(get_turf(B), around)
		if(!stand)
			continue
		// A stand tile that was given up as unreachable is not re-picked either.
		if(claimant_brain && claimant_brain.memory && claimant_brain.memory.is_blacklisted(stand))
			continue
		if(!best || get_dist(around, B) < get_dist(around, best))
			best = B
	return best

/// Outside the shuttle, never the asteroid surface.
/proc/npc_turf_near_port(var/obj/docking_port/destination/D, var/skip_mobs = FALSE)
	if(!D)
		return null
	var/turf/base = get_turf(D)
	if(!base)
		return null
	var/turf/best_open = null
	var/turf/best = null
	for(var/turf/T in range(NPC_PORT_SEARCH_RADIUS, base))
		if(T.z != base.z || T == base)
			continue
		if(istype(get_area(T), /area/shuttle))
			continue
		if(istype(get_area(T), /area/mine/explored) || istype(get_area(T), /area/mine/unexplored))
			continue
		if(istype(T, /turf/space))
			continue
		if(locate(/obj/machinery/conveyor) in T)
			continue
		if(skip_mobs)
			var/busy = FALSE
			for(var/mob/living/M in T)
				if(M.density)
					busy = TRUE
					break
			if(busy)
				continue
		if(!npc_turf_walkable(T) || npc_turf_has_door(T))
			continue
		if(npc_free_sides(T) >= NPC_MIN_FREE_EXITS)
			if(!best_open || get_dist(base, T) < get_dist(base, best_open))
				best_open = T
		else if(!best || get_dist(base, T) < get_dist(base, best))
			best = T
	if(best_open && (!best || get_dist(base, best_open) <= get_dist(base, best) + NPC_PORT_OPEN_DETOUR))
		return best_open
	if(best)
		return best
	var/turf/fallback = npc_standable_near(base)
	return (fallback && !npc_turf_has_door(fallback)) ? fallback : null

/proc/npc_turf_in_outpost(var/turf/T)
	if(!T)
		return FALSE
	var/area/A = get_area(T)
	return istype(A, /area/mine/production) || istype(A, /area/mine/living_quarters) || istype(A, /area/mine/eva)

/proc/npc_line_stage_turf(var/obj/machinery/mineral/unloading_machine/M)
	if(!M)
		return null
	var/turf/input = npc_unloader_input_turf(M)
	if(!npc_input_haulable(input))
		return null
	return input

/proc/npc_free_sides(var/turf/T, var/turf/exclude = null)
	. = 0
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(N == exclude)
			continue
		if(N && !istype(N, /turf/unsimulated/mineral) && !istype(N, /turf/space) && npc_turf_free(N))
			.++

/proc/npc_free_side_turfs(var/turf/T)
	var/list/out = list()
	if(!T)
		return out
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(N && !istype(N, /turf/unsimulated/mineral) && !istype(N, /turf/space) && npc_turf_free(N))
			out.Add(N)
	return out

/proc/npc_dock_neighbour_reachable(var/mob/living/mover, var/turf/N, var/turf/T, var/turf/reach_from)
	if(!mover || !N || !T || !reach_from)
		return FALSE
	if(N == reach_from)
		return TRUE
	return length(npc_find_path(mover, N, NPC_PATH_NODE_LIMIT, mover, FALSE, T, reach_from)) > 0

/// A candidate must not wall off a dock already standing near the line, and is entered without stepping through the dock tile.
/proc/npc_find_outpost_dock_spot(var/mob/living/mover, var/turf/near, var/list/avoid, var/turf/reach_from)
	if(!mover || !near || !reach_from)
		return null
	var/turf/best
	for(var/turf/T in range(NPC_OUTPOST_DOCK_RADIUS, near))
		if(avoid && (T in avoid))
			continue
		if(!npc_turf_in_outpost(T) || !npc_turf_free(T) || npc_turf_has_door(T))
			continue
		// The dock itself will be dense: every free neighbour must stay reachable without it.
		var/list/sides = npc_free_side_turfs(T)
		if(length(sides) < NPC_OPEN_GROUND_SIDES)
			continue
		var/blocked = FALSE
		for(var/turf/N in sides)
			// A stand tile beside the dock must keep a way out once the dock is dense.
			if(npc_free_sides(N, T) < NPC_MIN_FREE_EXITS)
				blocked = TRUE
				break
			if(!npc_dock_neighbour_reachable(mover, N, T, reach_from))
				blocked = TRUE
				break
		if(blocked)
			continue
		for(var/obj/machinery/recharge_station/npc_dock/D in range(NPC_OUTPOST_DOCK_RADIUS, near))
			if(D.z != near.z)
				continue
			var/kept = FALSE
			for(var/turf/N in npc_free_side_turfs(D))
				if(N == T)
					continue
				if(npc_dock_neighbour_reachable(mover, N, T, reach_from))
					kept = TRUE
					break
			if(!kept)
				blocked = TRUE
				break
		if(blocked)
			continue
		if(!best || get_dist(near, T) < get_dist(near, best))
			best = T
	return best

/// Uses static geometry so a unit or loose box temporarily beside the input never disqualifies the line.
/proc/npc_input_free_sides(var/turf/input)
	var/sides = 0
	for(var/dir in cardinal)
		if(npc_turf_static_free(get_step(input, dir)))
			sides++
	return sides

/proc/npc_input_haulable(var/turf/input)
	return npc_input_usable(input) && npc_input_free_sides(input) >= NPC_INPUT_MIN_SIDES

/proc/npc_input_exit_turf(var/turf/input)
	for(var/dir in cardinal)
		var/turf/N = get_step(input, dir)
		if(npc_turf_free(N))
			return N
	return null

/proc/npc_find_rock_faces_near(var/turf/around, var/radius, var/datum/npc_memory/memory = null, var/limit = NPC_EXPLORE_FACE_LIST)
	var/list/faces = list()
	if(!around)
		return faces
	for(var/turf/unsimulated/mineral/M in range(radius, around))
		if(M.busy || istype(M, /turf/unsimulated/mineral/gibtonite) || npc_rock_seals_outpost(M))
			continue
		if(memory && memory.is_blacklisted(M))
			continue
		if(!npc_standable_near(M))
			continue
		var/d = get_dist(around, M)
		var/i = length(faces) + 1
		while(i > 1 && get_dist(around, faces[i - 1]) > d)
			i--
		if(i > limit)
			continue
		faces.Insert(i, M)
		if(length(faces) > limit)
			faces.len = limit
	return faces

/proc/npc_rock_seals_outpost(var/turf/unsimulated/mineral/M)
	if(!M)
		return FALSE
	var/space_side = FALSE
	var/floor_side = FALSE
	for(var/dir in cardinal)
		var/turf/N = get_step(M, dir)
		if(!N)
			continue
		if(istype(N, /turf/space))
			space_side = TRUE
		else if(istype(N, /turf/simulated/floor))
			floor_side = TRUE
	return space_side && floor_side

/// This is a real exit, unlike "nearest explored turf", which can sit across the outpost's hull with no route to it.
/proc/npc_find_asteroid_exit(var/turf/around, var/radius)
	if(!around)
		return null
	for(var/turf/T in range(radius, around))
		var/area/A = get_area(T)
		if(!istype(A, /area/mine/production) && !istype(A, /area/mine/living_quarters) && !istype(A, /area/mine/eva))
			continue
		for(var/dir in cardinal)
			var/turf/N = get_step(T, dir)
			if(!N || N.density || npc_turf_has_door(N))
				continue
			var/area/NA = get_area(N)
			if(istype(NA, /area/mine/explored) || istype(NA, /area/mine/unexplored))
				return N
	return null

/// A free tile next to the body, two tiles from `from`, so a box pulled off `from` follows.
/proc/npc_step_away_from(var/mob/body, var/turf/from)
	var/turf/here = get_turf(body)
	var/turf/fallback
	var/turf/straight = get_step(here, get_dir(from, here))
	if(straight && npc_turf_free(straight) && get_dist(straight, from) >= NPC_STEP_AWAY_DIST)
		fallback = straight
		if(npc_free_sides(straight, here) >= NPC_MIN_FREE_EXITS)
			return straight
	for(var/dir in cardinal)
		var/turf/T = get_step(here, dir)
		if(!T || !npc_turf_free(T) || get_dist(T, from) < NPC_STEP_AWAY_DIST)
			continue
		if(!fallback)
			fallback = T
		if(npc_free_sides(T, here) >= NPC_MIN_FREE_EXITS)
			return T
	for(var/dir in list(NORTHEAST, NORTHWEST, SOUTHEAST, SOUTHWEST))
		var/turf/T = get_step(here, dir)
		if(!T || !npc_turf_free(T) || get_dist(T, from) < NPC_STEP_AWAY_DIST)
			continue
		if(!(npc_corner_open(get_step(here, dir & (NORTH|SOUTH))) || npc_corner_open(get_step(here, dir & (EAST|WEST)))))
			continue
		if(!fallback)
			fallback = T
		if(npc_free_sides(T, here) >= NPC_MIN_FREE_EXITS)
			return T
	if(fallback)
		if(istype(body, /mob/living/silicon/robot/npc_unit))
			var/mob/living/silicon/robot/npc_unit/U = body
			if(U.npc_brain)
				U.npc_brain.actor_failed(U.npc_brain.actor, "no tile beside the line keeps two exits; stepping to ([fallback.x],[fallback.y]) anyway")
		return fallback
	return null

/// Walls are turfs, so this catches windows, machines, doors and anchored structures.
/proc/npc_turf_pinned(var/turf/T)
	if(!T)
		return FALSE
	for(var/atom/A in T)
		if(!A.density)
			continue
		if(ismob(A))
			continue
		if(istype(A, /atom/movable))
			var/atom/movable/AM = A
			if(!AM.anchored)
				continue
		return TRUE
	return FALSE

/proc/npc_open_ground(var/turf/T)
	if(!T)
		return FALSE
	var/n = 0
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(!N || N.density || istype(N, /turf/unsimulated/mineral) || istype(N, /turf/space))
			continue
		if(npc_turf_pinned(N))
			continue
		n++
	return n >= NPC_OPEN_GROUND_SIDES

/proc/npc_turf_moves_objects(var/turf/T)
	if(!T)
		return FALSE
	for(var/obj/machinery/conveyor/C in T)
		if(C.operating && !(C.stat & (BROKEN | NOPOWER | FORCEDISABLE)))
			return TRUE
	return FALSE

/proc/npc_open_exits(var/turf/T, var/turf/exclude = null)
	. = 0
	if(!T)
		return 0
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(N == exclude || !npc_turf_walkable(N))
			continue
		.++

/// Leaving the box there blocks the way through for everyone, so it is never a release spot (the outpost mouth, a 1-wide corridor).
/proc/npc_turf_one_wide_passage(var/turf/T)
	if(!T)
		return FALSE
	var/list/sides = list()
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(N && npc_turf_walkable(N))
			sides.Add(N)
	if(length(sides) != NPC_PASSAGE_OPPOSITE_SIDES)
		return FALSE
	var/turf/A = sides[1]
	var/turf/B = sides[2]
	var/dx = abs(A.x - B.x)
	var/dy = abs(A.y - B.y)
	return (dx == NPC_PASSAGE_OPPOSITE_SIDES && dy == 0) || (dx == 0 && dy == NPC_PASSAGE_OPPOSITE_SIDES)

/proc/npc_in_line_approach(var/atom/movable/mover, var/turf/T)
	if(!mover || !T)
		return FALSE
	var/mob/living/silicon/robot/npc_unit/U = mover
	if(!istype(U) || !U.npc_brain || !U.npc_brain.job)
		return FALSE
	return U.npc_brain.job.in_delivery_approach(T)

/proc/npc_free_sides_ignoring(var/turf/T, var/turf/exclude = null, var/atom/ignore_atom = null)
	. = 0
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(!N || N == exclude || N.density || istype(N, /turf/unsimulated/mineral) || istype(N, /turf/space))
			continue
		var/blocked = FALSE
		for(var/atom/A in N)
			if(A.density && A != ignore_atom)
				blocked = TRUE
				break
		if(!blocked)
			.++

/proc/npc_box_pinches_other(var/atom/movable/mover, var/turf/box_turf)
	if(!box_turf)
		return FALSE
	var/mob/mover_mob = ismob(mover) ? mover : null
	var/atom/movable/own = mover_mob ? mover_mob.pulling : null
	for(var/dir in cardinal)
		var/turf/N = get_step(box_turf, dir)
		if(!N)
			continue
		var/obj/structure/ore_box/other = locate(/obj/structure/ore_box) in N
		if(!other || other == own)
			continue
		if(npc_free_sides_ignoring(box_turf, N, mover) < NPC_OPEN_GROUND_SIDES || npc_free_sides_ignoring(N, box_turf, mover) < NPC_OPEN_GROUND_SIDES)
			return TRUE
	return FALSE

/proc/npc_can_release_box(var/mob/living/mover, var/turf/here, var/turf/box_turf)
	if(!mover || !here || !box_turf)
		return FALSE
	if(npc_turf_moves_objects(box_turf))
		return FALSE
	if(npc_in_line_approach(mover, box_turf))
		return FALSE
	if(npc_box_pinches_other(mover, box_turf))
		return FALSE
	// Scoped to the line input and the dock; the general passage check is later.
	if(npc_box_cuts_lane(mover, here, box_turf))
		return FALSE
	if(npc_open_exits(here, box_turf) < NPC_MIN_RELEASE_EXITS)
		return FALSE
	return !npc_turf_one_wide_passage(box_turf)

/proc/npc_line_input_of(var/atom/movable/mover)
	var/mob/living/silicon/robot/npc_unit/U = mover
	if(!istype(U) || !U.npc_brain || !U.npc_brain.job)
		return null
	return U.npc_brain.job.delivery_input_turf()

/proc/npc_lane_reaches(var/atom/movable/mover, var/turf/from, var/turf/input, var/turf/blocked)
	var/list/queue = list(from)
	var/list/seen = list()
	seen[from] = TRUE
	var/i = 1
	while(i <= length(queue))
		if(i > NPC_LANE_SEARCH_NODES)
			return NPC_LANE_EXHAUSTED
		var/turf/T = queue[i++]
		if(T == input)
			return NPC_LANE_REACHABLE
		for(var/dir in cardinal)
			var/turf/N = get_step(T, dir)
			if(!N || seen[N] || N == blocked || !npc_can_step(mover, T, N, mover))
				continue
			seen[N] = TRUE
			queue.Add(N)
	return NPC_LANE_BLOCKED

/proc/npc_dock_stand_of(var/atom/movable/mover)
	var/mob/living/silicon/robot/npc_unit/U = mover
	if(!istype(U) || !U.npc_dock || U.npc_dock.gcDestroyed)
		return null
	return npc_standable_near(get_turf(U.npc_dock))

/proc/npc_box_cuts_lane(var/atom/movable/mover, var/turf/here, var/turf/box_turf)
	var/list/targets = list()
	var/turf/input = npc_line_input_of(mover)
	if(input)
		targets.Add(input)
	var/turf/dock_stand = npc_dock_stand_of(mover)
	if(dock_stand)
		targets.Add(dock_stand)
	if(!length(targets))
		return FALSE
	var/list/sides = list(here)
	for(var/dir in cardinal)
		var/turf/N = get_step(box_turf, dir)
		if(!N)
			continue
		if(npc_turf_walkable(N))
			if(!(N in sides))
				sides.Add(N)
		else if(locate(/obj/structure/ore_box) in N)
			var/turf/past = get_step(N, dir)
			if(past && npc_turf_walkable(past))
				if(!(past in sides))
					sides.Add(past)
	for(var/turf/target in targets)
		if(get_dist(box_turf, target) > NPC_LANE_CHECK_RADIUS || here.z != target.z)
			continue
		for(var/turf/side in sides)
			if(!side || !npc_turf_walkable(side))
				continue
			if(npc_lane_reaches(mover, side, target, box_turf) == NPC_LANE_BLOCKED && npc_lane_reaches(mover, side, target, null) == NPC_LANE_REACHABLE)
				return TRUE
	return FALSE

/proc/npc_satchel_full(var/obj/item/weapon/storage/bag/ore/B)
	return B && length(B.contents) >= B.storage_slots

/proc/npc_nearest_open_ground(var/atom/movable/mover, var/turf/from, var/turf/avoid, var/max_nodes = NPC_PARK_SEARCH_NODES)
	if(!mover || !from)
		return null
	var/list/queue = list(from)
	var/list/seen = list()
	seen[from] = TRUE
	var/i = 1
	while(i <= length(queue) && i <= max_nodes)
		var/turf/T = queue[i++]
		if(T != avoid && npc_open_ground(T) && !npc_turf_moves_objects(T) && !npc_in_line_approach(mover, T) && !npc_box_pinches_other(mover, T))
			return T
		for(var/dir in cardinal)
			var/turf/N = get_step(T, dir)
			if(!N || seen[N] || !npc_can_step(mover, T, N, mover))
				continue
			seen[N] = TRUE
			queue.Add(N)
	return null

/proc/npc_find_line_stacker(var/obj/machinery/mineral/processing_unit/P, var/turf/fallback_near = null, var/z = 0)
	#if UNIT_TESTS_ENABLED
	var/any_area = SSnpc_units && SSnpc_units.dispatcher && SSnpc_units.dispatcher.allow_any_line_area
	#else
	var/any_area = FALSE
	#endif
	var/obj/machinery/mineral/stacking_machine/best = null
	if(P && !P.gcDestroyed)
		for(var/obj/machinery/mineral/stacking_machine/S in range(NPC_LINE_RADIUS, P))
			if(S.gcDestroyed || S.z != P.z)
				continue
			if(!any_area && !istype(get_area(S), /area/mine))
				continue
			if(!best || get_dist(P, S) < get_dist(P, best))
				best = S
		if(best)
			return best
	var/target_z = z || (P && !P.gcDestroyed ? P.z : (fallback_near ? fallback_near.z : 0))
	if(!target_z)
		return null
	for(var/obj/machinery/mineral/stacking_machine/S in machines)
		if(S.gcDestroyed || S.z != target_z)
			continue
		if(!any_area && !npc_turf_in_outpost(get_turf(S)))
			continue
		if(fallback_near && get_dist(fallback_near, S) > NPC_LINE_RADIUS)
			continue
		if(!best || (fallback_near && get_dist(fallback_near, S) < get_dist(fallback_near, best)))
			best = S
	return best

/proc/npc_find_stacker_console(var/obj/machinery/mineral/stacking_machine/S)
	if(!S || S.gcDestroyed || !S.id_tag)
		return null
	var/obj/machinery/computer/stacking_unit/best = null
	for(var/obj/machinery/computer/stacking_unit/C in machines)
		if(C.gcDestroyed || C.z != S.z || C.stacker_tag != S.id_tag)
			continue
		if(!best || get_dist(S, C) < get_dist(S, best))
			best = C
	return best

/proc/npc_stacker_output_turfs(var/obj/machinery/mineral/stacking_machine/S)
	var/list/turfs = list()
	if(!S || S.gcDestroyed)
		return turfs
	var/turf/cur = get_step(S, S.out_dir)
	var/list/seen = list()
	var/steps = 0
	while(cur && steps < NPC_STACKER_BELT_MAX_STEPS && !seen[cur])
		seen[cur] = TRUE
		var/obj/machinery/conveyor/C = locate(/obj/machinery/conveyor) in cur
		if(!C)
			if(!cur.density)
				turfs.Add(cur)
			break
		turfs.Add(cur)
		var/move_dir = C.movedir ? C.movedir : (C.forwards ? C.forwards : C.dir)
		if(!move_dir)
			break
		cur = get_step(cur, move_dir)
		steps++
	return turfs

/proc/npc_stacker_output_turf(var/obj/machinery/mineral/stacking_machine/S)
	var/list/turfs = npc_stacker_output_turfs(S)
	if(!length(turfs))
		return null
	return turfs[length(turfs)]

/proc/npc_find_stacker_switch(var/obj/machinery/mineral/stacking_machine/S)
	if(!S || S.gcDestroyed)
		return null
	var/turf/out_T = get_step(S, S.out_dir)
	if(!out_T)
		return null
	var/obj/machinery/conveyor/C = locate(/obj/machinery/conveyor) in out_T
	if(!C || !C.id_tag)
		return null
	for(var/obj/machinery/conveyor_switch/SW in range(NPC_LINE_SWITCH_RADIUS, S))
		if(!SW.gcDestroyed && SW.id_tag == C.id_tag)
			return SW
	return null

/proc/npc_station_delivery_areas()
	return list(/area/supply/storage, /area/supply/miningdock, /area/supply/miningdelivery, /area/supply/office)

/proc/npc_find_station_delivery_turf(var/z, var/turf/near = null)
	if(!z)
		return null
	var/turf/best_open = null
	var/turf/best_free = null
	for(var/area_type in npc_station_delivery_areas())
		for(var/area/A in areas)
			if(!istype(A, area_type))
				continue
			for(var/turf/T in A.contents)
				if(T.z != z || npc_turf_has_door(T) || npc_turf_moves_objects(T) || !npc_turf_free(T))
					continue
				if((locate(/obj/machinery/conveyor) in T) || (locate(/obj/structure/plasticflaps) in T) || npc_blocking_atom(T, null))
					continue
				if(npc_open_ground(T))
					if(!best_open || (near && get_dist(near, T) < get_dist(near, best_open)))
						best_open = T
				else if(!best_free || (near && get_dist(near, T) < get_dist(near, best_free)))
					best_free = T
		if(best_open)
			return best_open
	return best_free

/proc/npc_turf_has_sheets(var/turf/T)
	if(!T)
		return FALSE
	for(var/obj/item/stack/sheet/S in T)
		return TRUE
	return FALSE

/proc/npc_crate_has_only_sheets(var/obj/structure/closet/crate/C)
	if(!C || C.gcDestroyed)
		return FALSE
	for(var/atom/A in C.contents)
		if(istype(A, /mob/virtualhearer))
			continue
		if(!istype(A, /obj/item/stack/sheet))
			return FALSE
	return TRUE

/proc/npc_crate_usable(var/obj/structure/closet/crate/C)
	if(!C || C.gcDestroyed || !isturf(C.loc))
		return FALSE
	if(C.anchored || C.welded || C.broken || C.locked || C.rigged || C.locked_to)
		return FALSE
	var/turf/crate_turf = get_turf(C)
	if(!crate_turf || crate_turf.density)
		return FALSE
	// Only open crates check for dense turf mates here so an already-claimed closed crate unloaded onto a MULEbot or crossing a doorway stays claimed.
	if(C.opened)
		for(var/atom/A in crate_turf)
			if(A != C && !ismob(A) && A.density)
				return FALSE
	if(istype(C, /obj/structure/closet/crate/secure) || istype(C, /obj/structure/closet/crate/freezer) || istype(C, /obj/structure/closet/crate/chest) || istype(C, /obj/structure/closet/crate/radiation) || istype(C, /obj/structure/closet/crate/large) || istype(C, /obj/structure/closet/crate/bin) || istype(C, /obj/structure/closet/crate/trashcart))
		return FALSE
	return npc_crate_has_only_sheets(C)

/proc/npc_find_crate_near(var/turf/around, var/z, var/radius = NPC_HAULER_CRATE_RADIUS, var/datum/claimant = null, var/allow_shuttle = FALSE, var/empty_only = FALSE)
	if(!around || !z)
		return null
	var/obj/structure/closet/crate/best = null
	var/datum/npc_borg_brain/claimant_brain = istype(claimant, /datum/npc_borg_brain) ? claimant : null
	for(var/obj/structure/closet/crate/C in range(radius, around))
		if(C.z != z || !npc_crate_usable(C))
			continue
		var/turf/CT = get_turf(C)
		var/blocked = FALSE
		for(var/atom/A in CT)
			if(A != C && !ismob(A) && A.density)
				blocked = TRUE
				break
		if(blocked)
			continue
		if(empty_only && ((locate(/obj/item/stack/sheet) in C.contents) || (C.opened && npc_turf_has_sheets(CT))))
			continue
		if(!allow_shuttle && istype(get_area(C), /area/shuttle))
			continue
		if(npc_box_taken(C, claimant))
			continue
		if(claimant_brain && claimant_brain.memory && claimant_brain.memory.is_blacklisted(C))
			continue
		var/turf/stand = npc_nearest_standable(get_turf(C), around)
		if(!stand)
			continue
		if(claimant_brain && claimant_brain.memory && claimant_brain.memory.is_blacklisted(stand))
			continue
		if(!best || get_dist(around, C) < get_dist(around, best))
			best = C
	return best

/proc/npc_find_available_mulebot(var/turf/near, var/z, var/datum/claimant = null)
	if(!near || !z)
		return null
	var/obj/machinery/bot/mulebot/best = null
	var/datum/npc_borg_brain/claimant_brain = istype(claimant, /datum/npc_borg_brain) ? claimant : null
	for(var/obj/machinery/bot/mulebot/M in bots_list)
		if(M.gcDestroyed || !isturf(M.loc) || M.z != z)
			continue
		if(get_dist(near, M) > NPC_HAULER_MULE_RADIUS)
			continue
		if(M.open || !M.has_power() || !M.wires || !(M.wires.Motor1() || M.wires.Motor2()) || !M.wires.BeaconRX())
			continue
		if(M.is_locking(/datum/locking_category/mulebot) || M.mode != MODE_IDLE || M.current_order || length(M.destinations_queue))
			continue
		if(npc_box_taken(M, claimant))
			continue
		if(claimant_brain && claimant_brain.memory && claimant_brain.memory.is_blacklisted(M))
			continue
		var/turf/stand = npc_nearest_standable(get_turf(M), near)
		if(!stand)
			continue
		if(claimant_brain && claimant_brain.memory && claimant_brain.memory.is_blacklisted(stand))
			continue
		if(!best || get_dist(near, M) < get_dist(near, best))
			best = M
	return best

/proc/npc_mule_beacon_dept(var/obj/machinery/navbeacon/N)
	if(!N || N.gcDestroyed || !isturf(N.loc) || !istext(N.location) || !length(N.location))
		return null
	var/area/A = get_area(N)
	if(npc_med_is_forbidden_area(A))
		return null
	if(istype(A, /area/engineering/mechanics) || findtext(N.location, "mechanic"))
		return NPC_HAULER_DEPT_MECHANICS
	if(istype(A, /area/science) || (!istype(A, /area/supply) && (findtext(N.location, "research") || findtext(N.location, "science") || findtext(N.location, "r&d") || findtext(N.location, "robotics"))))
		return NPC_HAULER_DEPT_SCIENCE
	if(!istype(A, /area/security) && (npc_med_is_medbay_area(A) || findtext(N.location, "medbay") || findtext(N.location, "medical") || findtext(N.location, "chem") || findtext(N.location, "cryo")))
		return NPC_HAULER_DEPT_MEDICAL
	if(istype(A, /area/supply/storage) || istype(A, /area/supply/office) || findtext(N.location, "qm") || findtext(N.location, "cargo"))
		return NPC_HAULER_DEPT_CARGO
	if(istype(A, /area/engineering) || istype(A, /area/storage/primary) || findtext(N.location, "engineering") || findtext(N.location, "atmos") || findtext(N.location, "tool storage"))
		return NPC_HAULER_DEPT_ENGINEERING
	return null

/proc/npc_hauler_material_options()
	var/list/options = list()
	options[NPC_HAULER_MAT_OTHER] = "All Other Materials"
	for(var/R in subtypesof(/datum/smelting_recipe))
		var/datum/smelting_recipe/recipe = R
		var/yield_type = initial(recipe.yieldtype)
		var/recipe_name = initial(recipe.name)
		if(!ispath(yield_type, /obj/item/stack/sheet) || !istext(recipe_name) || !length(recipe_name))
			continue
		var/key = "[yield_type]"
		if(!(key in options))
			options[key] = capitalize(recipe_name)
	return options

/proc/npc_hauler_disposal_tags()
	if(!length(tagger_locations))
		setup_tagger_locations()
	var/list/tags = list()
	var/disp_upper = uppertext(DISP_DISPOSALS)
	for(var/t in tagger_locations)
		if(!istext(t) || !length(t))
			continue
		var/tu = uppertext(t)
		if(tu == disp_upper || findtext(tu, "virology"))
			continue
		if(!(t in tags))
			tags.Add(t)
	return sortList(tags)

/proc/npc_hauler_disposal_tag(var/location_id)
	if(!istext(location_id) || !length(location_id))
		return null
	var/wanted = location_id
	switch(location_id)
		if(NPC_HAULER_LOC_MEDICAL)
			wanted = DISP_MEDBAY
		if(NPC_HAULER_LOC_SCIENCE)
			wanted = DISP_RESEARCH
		if(NPC_HAULER_LOC_MECHANICS)
			wanted = DISP_MECHANICS
		if(NPC_HAULER_LOC_ENGINEERING)
			wanted = DISP_ENGINEERING
		if(NPC_HAULER_LOC_CARGO)
			wanted = DISP_CARGO_BAY
	var/wanted_upper = uppertext(wanted)
	for(var/t in npc_hauler_disposal_tags())
		if(uppertext(t) == wanted_upper)
			return t
	return null

/proc/npc_find_cargo_delivery_chute(var/turf/near, var/z, var/datum/npc_borg_brain/B = null)
	if(!z)
		return null
	var/obj/machinery/disposal/deliveryChute/best = null
	var/best_dist = INFINITY
	for(var/obj/machinery/disposal/deliveryChute/DC in all_machines)
		if(DC.gcDestroyed || !isturf(DC.loc) || DC.z != z)
			continue
		if(DC.stat & (BROKEN|NOPOWER|FORCEDISABLE))
			continue
		if(B && B.memory && B.memory.is_blacklisted(DC))
			continue
		var/area/AR = get_area(DC)
		if(!istype(AR, /area/supply))
			continue
		var/turf/intake = get_step(DC, DC.dir)
		if(!intake || intake.density)
			continue
		if(!npc_nearest_standable(intake, near))
			continue
		var/d = near ? get_dist(near, DC) : 0
		if(!best || d < best_dist)
			best = DC
			best_dist = d
	return best

/proc/npc_cargo_deliverable_targets(var/z, var/datum/npc_borg_brain/B = null, var/tagged_only = FALSE)
	var/list/found = list()
	var/disp_upper = uppertext(DISP_DISPOSALS)
	var/cargo_upper = uppertext(DISP_CARGO_BAY)
	for(var/area/supply/A in areas)
		if(!istype(A, /area/supply/storage) && !istype(A, /area/supply/sorting))
			continue
		if(npc_med_is_forbidden_area(A))
			continue
		for(var/obj/item/delivery/P in A)
			if(P.gcDestroyed || !isturf(P.loc) || (z && P.z != z) || P.anchored)
				continue
			if((P.pulledby && (!B || P.pulledby != B.body)) || npc_box_taken(P, B))
				continue
			if(B && B.memory && B.memory.is_blacklisted(P))
				continue
			if(tagged_only)
				if(!istext(P.sortTag) || !length(P.sortTag))
					continue
				var/tu = uppertext(P.sortTag)
				if(tu == disp_upper || tu == cargo_upper)
					continue
			found.Add(P)
		if(tagged_only)
			continue
		for(var/obj/structure/closet/C in A)
			if(C.gcDestroyed || !isturf(C.loc) || (z && C.z != z) || C.anchored || C.opened || C.welded)
				continue
			if((C.pulledby && (!B || C.pulledby != B.body)) || npc_box_taken(C, B))
				continue
			if(B && B.memory && B.memory.is_blacklisted(C))
				continue
			found.Add(C)
		for(var/atom/movable/PK in A)
			if(!istype(PK, /obj/structure/vendomatpack) && !istype(PK, /obj/structure/stackopacks))
				continue
			if(PK.gcDestroyed || !isturf(PK.loc) || (z && PK.z != z) || PK.anchored)
				continue
			if((PK.pulledby && (!B || PK.pulledby != B.body)) || npc_box_taken(PK, B))
				continue
			if(B && B.memory && B.memory.is_blacklisted(PK))
				continue
			found.Add(PK)
	return found

/proc/npc_find_shuttle_unload_crate(var/z, var/datum/npc_borg_brain/B = null)
	if(!SSsupply_shuttle || !SSsupply_shuttle.at_station || SSsupply_shuttle.moving || !cargo_shuttle || !cargo_shuttle.linked_area)
		return null
	var/list/exports = list()
	for(var/datum/cargo_forwarding/CF in SSsupply_shuttle.cargo_forwards)
		if(CF && CF.associated_crate)
			exports[CF.associated_crate] = TRUE
	var/atom/movable/best = null
	var/best_dist = INFINITY
	for(var/turf/ST in cargo_shuttle.shuttle_contents())
		for(var/atom/movable/M in ST)
			if(M.gcDestroyed || !isturf(M.loc) || (z && M.z != z) || M.anchored)
				continue
			if(exports[M])
				continue
			if((M.pulledby && (!B || M.pulledby != B.body)) || npc_box_taken(M, B))
				continue
			if(B && B.memory && B.memory.is_blacklisted(M))
				continue
			var/eligible = FALSE
			if(istype(M, /obj/structure/closet))
				var/obj/structure/closet/C = M
				if(!C.opened && !C.welded)
					eligible = TRUE
			else if(istype(M, /obj/structure/vendomatpack) || istype(M, /obj/structure/stackopacks))
				eligible = TRUE
			if(!eligible)
				continue
			var/has_unstamped = FALSE
			for(var/obj/item/weapon/paper/manifest/slip in M.contents)
				if(!length(slip.stamped))
					has_unstamped = TRUE
					break
			if(!has_unstamped)
				continue
			var/d = (B && B.body) ? get_dist(B.body, M) : 0
			if(!best || d < best_dist)
				best = M
				best_dist = d
	return best

/proc/npc_find_cargo_unload_turf(var/z, var/turf/near = null)
	var/turf/best = null
	var/best_dist = INFINITY
	var/turf/edge = null
	var/edge_dist = INFINITY
	var/turf/fallback = null
	var/fallback_dist = INFINITY
	for(var/area/supply/storage/A in areas)
		for(var/turf/T in A.contents)
			if((z && T.z != z) || !npc_turf_free(T) || npc_turf_has_door(T) || npc_turf_moves_objects(T))
				continue
			var/d = near ? get_dist(near, T) : 0
			var/has_crate = (locate(/obj/structure/closet) in T) || (locate(/obj/item/delivery/large) in T)
			if(has_crate)
				if(!fallback || d < fallback_dist)
					fallback = T
					fallback_dist = d
				continue
			var/touches_shuttle = FALSE
			for(var/dir in cardinal)
				var/turf/N = get_step(T, dir)
				if(N && istype(get_area(N), /area/shuttle/supply))
					touches_shuttle = TRUE
					break
			if(!touches_shuttle && npc_open_ground(T))
				if(!best || d < best_dist)
					best = T
					best_dist = d
			else if(!touches_shuttle)
				if(!edge || d < edge_dist)
					edge = T
					edge_dist = d
	return best || edge || fallback

/proc/npc_hauler_location_options(var/z)
	var/list/options = list(
		NPC_HAULER_LOC_MEDICAL = "Medical (Auto)",
		NPC_HAULER_LOC_SCIENCE = "Science (Auto)",
		NPC_HAULER_LOC_MECHANICS = "Mechanics (Auto)",
		NPC_HAULER_LOC_ENGINEERING = "Engineering (Auto)",
		NPC_HAULER_LOC_CARGO = "Cargo (Auto)",
	)
	var/list/names = list()
	var/list/seen_upper = list()
	for(var/obj/machinery/navbeacon/N in navbeacons)
		if(N.gcDestroyed || !isturf(N.loc) || (z && N.z != z))
			continue
		if(!N.codes || !N.codes["delivery"] || !istext(N.location) || !length(N.location))
			continue
		if(npc_med_is_forbidden_area(get_area(N)))
			continue
		var/lu = uppertext(N.location)
		if(!(lu in seen_upper))
			seen_upper[lu] = TRUE
			names.Add(N.location)
	for(var/tag in npc_hauler_disposal_tags())
		var/tu = uppertext(tag)
		if(!(tu in seen_upper))
			seen_upper[tu] = TRUE
			names.Add(tag)
	names = sortList(names)
	for(var/loc_name in names)
		options[loc_name] = loc_name
	return options

/proc/npc_pick_mulebot_beacon(var/obj/machinery/bot/mulebot/M, var/rotation_index = 1, var/datum/npc_memory/memory = null, var/mat_group = NPC_HAULER_MAT_OTHER, var/datum/npc_hauler_rule/forced_rule = null, var/list/out_rule = null)
	if(!M || M.gcDestroyed || !isturf(M.loc))
		return null
	var/area/mule_area = get_area(M)
	var/in_cargo = istype(mule_area, /area/supply/storage) || istype(mule_area, /area/supply/office)
	if(!in_cargo)
		for(var/obj/machinery/navbeacon/H in navbeacons)
			if(H.gcDestroyed || !isturf(H.loc) || H.z != M.z || H.freq != M.beacon_freq)
				continue
			if(!H.codes || !H.codes["delivery"])
				continue
			if(get_dist(M, H) <= NPC_MULE_MIN_DIST && npc_mule_beacon_dept(H) == NPC_HAULER_DEPT_CARGO)
				in_cargo = TRUE
				break

	var/list/by_dept = list(
		NPC_HAULER_DEPT_MEDICAL = list(),
		NPC_HAULER_DEPT_SCIENCE = list(),
		NPC_HAULER_DEPT_MECHANICS = list(),
		NPC_HAULER_DEPT_ENGINEERING = list(),
		NPC_HAULER_DEPT_CARGO = list(),
	)
	var/list/by_name = list()

	for(var/obj/machinery/navbeacon/N in navbeacons)
		if(N.gcDestroyed || !isturf(N.loc) || N.z != M.z || N.freq != M.beacon_freq)
			continue
		if(!istext(N.location) || !length(N.location))
			continue
		if(!N.codes || !N.codes["delivery"])
			continue
		if(get_dist(M, N) <= NPC_MULE_MIN_DIST)
			continue
		if(memory && memory.is_blacklisted(N))
			continue
		if(npc_med_is_forbidden_area(get_area(N)))
			continue
		var/dept = npc_mule_beacon_dept(N)
		if(dept && (dept in by_dept))
			var/list/bucket = by_dept[dept]
			bucket.Add(N)
		if(!(N.location in by_name))
			by_name[N.location] = list()
		var/list/named_bucket = by_name[N.location]
		named_bucket.Add(N)

	if(forced_rule)
		var/list/f_beacons = list()
		switch(forced_rule.location)
			if(NPC_HAULER_LOC_MEDICAL)
				f_beacons = by_dept[NPC_HAULER_DEPT_MEDICAL]
			if(NPC_HAULER_LOC_SCIENCE)
				f_beacons = by_dept[NPC_HAULER_DEPT_SCIENCE]
			if(NPC_HAULER_LOC_MECHANICS)
				f_beacons = by_dept[NPC_HAULER_DEPT_MECHANICS]
			if(NPC_HAULER_LOC_ENGINEERING)
				f_beacons = by_dept[NPC_HAULER_DEPT_ENGINEERING]
			if(NPC_HAULER_LOC_CARGO)
				f_beacons = in_cargo ? list() : by_dept[NPC_HAULER_DEPT_CARGO]
			else
				var/list/raw_f = by_name[forced_rule.location]
				if(length(raw_f))
					for(var/obj/machinery/navbeacon/FN in raw_f)
						if(in_cargo && npc_mule_beacon_dept(FN) == NPC_HAULER_DEPT_CARGO)
							continue
						f_beacons.Add(FN)
		if(!length(f_beacons))
			return null
		if(islist(out_rule))
			out_rule["rule"] = forced_rule
		return f_beacons[((max(rotation_index, 1) - 1) % length(f_beacons)) + 1]

	var/list/cargo_pool = by_dept[NPC_HAULER_DEPT_CARGO]
	if(!in_cargo && mat_group == NPC_HAULER_MAT_OTHER && length(cargo_pool))
		return cargo_pool[((max(rotation_index, 1) - 1) % length(cargo_pool)) + 1]

	var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
	if(D)
		var/list/unlimited_entries = list()
		var/max_len = 0
		for(var/datum/npc_hauler_rule/R in D.hauler_rules)
			var/matches = (mat_group == NPC_HAULER_MAT_OTHER) ? isnull(R.material_type) : (R.material_type == mat_group)
			if(!matches)
				continue
			var/rem = D.hauler_rule_remaining(R)
			if(rem == 0)
				continue
			var/list/r_beacons = list()
			switch(R.location)
				if(NPC_HAULER_LOC_MEDICAL)
					r_beacons = by_dept[NPC_HAULER_DEPT_MEDICAL]
				if(NPC_HAULER_LOC_SCIENCE)
					r_beacons = by_dept[NPC_HAULER_DEPT_SCIENCE]
				if(NPC_HAULER_LOC_MECHANICS)
					r_beacons = by_dept[NPC_HAULER_DEPT_MECHANICS]
				if(NPC_HAULER_LOC_ENGINEERING)
					r_beacons = by_dept[NPC_HAULER_DEPT_ENGINEERING]
				if(NPC_HAULER_LOC_CARGO)
					r_beacons = in_cargo ? list() : by_dept[NPC_HAULER_DEPT_CARGO]
				else
					var/list/raw_r = by_name[R.location]
					if(length(raw_r))
						for(var/obj/machinery/navbeacon/RN in raw_r)
							if(in_cargo && npc_mule_beacon_dept(RN) == NPC_HAULER_DEPT_CARGO)
								continue
							r_beacons.Add(RN)
			if(!length(r_beacons))
				continue
			if(rem > 0)
				if(islist(out_rule))
					out_rule["rule"] = R
				return r_beacons[((max(rotation_index, 1) - 1) % length(r_beacons)) + 1]
			unlimited_entries.Add(list(list(R, r_beacons)))
			if(length(r_beacons) > max_len)
				max_len = length(r_beacons)

		if(length(unlimited_entries))
			var/list/combined_beacons = list()
			var/list/combined_rules = list()
			// Interleave pairwise across matching Unlimited rules so none starves when another has more beacons.
			for(var/i = 1 to max_len)
				for(var/list/entry in unlimited_entries)
					var/list/eb = entry[2]
					combined_beacons.Add(eb[((i - 1) % length(eb)) + 1])
					combined_rules.Add(entry[1])
			var/idx = ((max(rotation_index, 1) - 1) % length(combined_beacons)) + 1
			if(islist(out_rule))
				out_rule["rule"] = combined_rules[idx]
			return combined_beacons[idx]

	if(!in_cargo && length(cargo_pool))
		return cargo_pool[((max(rotation_index, 1) - 1) % length(cargo_pool)) + 1]
	return null

/proc/npc_hauler_outpost_sheet_count(var/obj/machinery/mineral/stacking_machine/stacker, var/turf/output_turf)
	var/total = 0
	var/list/seen_turfs = list()
	for(var/turf/BT in npc_stacker_output_turfs(stacker))
		if(!BT || seen_turfs[BT])
			continue
		seen_turfs[BT] = TRUE
		for(var/obj/item/stack/sheet/S in BT)
			if(!S.gcDestroyed)
				total += S.amount
	if(output_turf)
		for(var/obj/item/stack/sheet/S in range(NPC_HAULER_SHEET_RADIUS, output_turf))
			if(S.gcDestroyed)
				continue
			var/turf/ST = get_turf(S)
			if(ST && seen_turfs[ST])
				continue
			total += S.amount
	if(stacker && !stacker.gcDestroyed && length(stacker.stacks))
		for(var/typepath in stacker.stacks)
			var/obj/item/stack/ST_buf = stacker.stacks[typepath]
			if(ST_buf && !ST_buf.gcDestroyed && ST_buf.amount > 0)
				total += ST_buf.amount
	return total
