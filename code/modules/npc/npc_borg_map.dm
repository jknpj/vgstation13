/*
	NPC miner: map knowledge.

	Type-based lookups for the mining outpost: where the processing line is, which turf a
	box must reach, which ore box is free, where to stand beside a docking port. Nothing here
	moves a unit; it is read by the miner job (npc_borg_miner.dm) and by deploy checks.
*/

/// A free walkable turf in the first matching area type that has one on this z.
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

/// The switch that actually controls the conveyor at the unloading machine's output,
/// matched by id (one place for the job and the dispatcher cache).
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

/// Nearest non-recycling ore processor linked to an unloading machine on its mining line.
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

/// Ore processing console sharing `id_tag`/`smelter_tag` with `P` on the same z-level.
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

/// The map's ore processing line: an unloading machine next to a processing unit, on the
/// mining z-level, that loads boxes from a built floor. Candidates are de-duplicated,
/// ranked by straight-line distance from the outpost and only the nearest
/// NPC_ENDPOINT_CANDIDATES get a walking-route measurement. The chosen line is cached per
/// z (a deleted line is dropped by the cache).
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
			// The box goes on the side the machine loads from, and a player must be able to
			// drag a box onto that tile (the box-aware `npc_input_usable`).
			var/turf/input_turf = get_step(M, opposite_dirs[M.dir])
			if(!input_turf || istype(input_turf, /turf/space) || !npc_input_haulable(input_turf))
				continue
			var/dist = from ? get_dist(from, input_turf) : 0
			candidates.Add(list(list(M, input_turf, dist)))

	if(!length(candidates))
		return null

	// Straight-line distance first, coordinates as the stable tie-break.
	for(var/i = 1 to length(candidates) - 1)
		var/best_i = i
		for(var/j = i + 1 to length(candidates))
			if(npc_endpoint_candidate_better(candidates[j], candidates[best_i]))
				best_i = j
		if(best_i != i)
			var/list/tmp = candidates[i]
			candidates[i] = candidates[best_i]
			candidates[best_i] = tmp

	// Only the nearest few get the non-sleeping walking-route measurement.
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
	// If every near candidate is walled off, keep measuring until a reachable one is
	// found; a line with no route must not win over a farther line that works.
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

/// Candidate order: nearer straight-line distance first, then west/north coordinates.
/proc/npc_endpoint_candidate_better(var/list/a, var/list/b)
	if(a[3] != b[3])
		return a[3] < b[3]
	var/obj/machinery/mineral/unloading_machine/A = a[1]
	var/obj/machinery/mineral/unloading_machine/B = b[1]
	if(A.x != B.x)
		return A.x < B.x
	return A.y < B.y

/// Length of the walking route between two turfs, using the unit as mover when available
/// (falling back to a throwaway movable only for unit-less tests). Non-sleeping (local A*),
/// so it is safe inside the subsystem fire.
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

/// TRUE when a door occupies the turf (a borg starting on one cannot be routed from it).
/proc/npc_turf_has_door(var/turf/T)
	if(!T)
		return FALSE
	for(var/obj/machinery/door/D in T)
		return TRUE
	return FALSE

/// One reach test for every stash: a player walks to the box before unloading.
/proc/npc_in_reach(var/mob/body, var/atom/A)
	return body && A && body.Adjacent(A)

/// Static walkable turf: open floor or door (not space, wall, or anchored dense object).
/// Ignores mobs and loose movables (boxes), so static topology caches like line_approach_tiles()
/// never omit a tile just because an ore box sat on it when the cache was built.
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

/// Static free floor for geometry checks (processing-line inputs): open turf, not space, and
/// no pinned/anchored dense object. Mobs and loose movables (a unit standing by, a loose box)
/// move away and must never disqualify a valid processing line during resolution.
/proc/npc_turf_static_free(var/turf/T)
	if(!T || T.density || istype(T, /turf/space))
		return FALSE
	return !npc_turf_pinned(T)

/// TRUE when a box can legally be delivered to this input: there is a cardinal staging
/// tile S for the box, and a standing tile U (cardinal or diagonal, not S or the input)
/// that is Adjacent() to the input under the corner rule with S treated dense. Mirrors
/// /turf/Adjacent (adjacent.dm:36-72) without moving anything. Uses static geometry so a
/// unit or loose box beside the input never makes the line vanish during resolve().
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
				// The staging tile S is where the box sits: treat it as dense.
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

/// The turf an unloading machine pulls ore boxes from (see `process()`).
/proc/npc_unloader_input_turf(var/obj/machinery/mineral/unloading_machine/M)
	if(!M)
		return null
	return get_step(M, opposite_dirs[M.dir])

/// Nearest ore box within reach of the outpost floor that no other unit has claimed.
/// Boxes riding the mining shuttle are shuttle cargo: they leave with it, so they are
/// never the outpost's box.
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
		// A stand tile that was given up as unreachable is not re-picked either: otherwise the
		// same dead end comes back with the next box beside it.
		if(claimant_brain && claimant_brain.memory && claimant_brain.memory.is_blacklisted(stand))
			continue
		if(!best || get_dist(around, B) < get_dist(around, best))
			best = B
	return best

/// A walkable turf beside a docking port, outside the shuttle, never the asteroid surface
/// (which is vacuum for a crewmember, and where the port tile itself is a closed airlock).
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

/// TRUE when the turf is inside a mining outpost wing.
/proc/npc_turf_in_outpost(var/turf/T)
	if(!T)
		return FALSE
	var/area/A = get_area(T)
	return istype(A, /area/mine/production) || istype(A, /area/mine/living_quarters) || istype(A, /area/mine/eva)

/// The line's input turf when a box can be hauled onto it, or null when the input is sealed.
/proc/npc_line_stage_turf(var/obj/machinery/mineral/unloading_machine/M)
	if(!M)
		return null
	var/turf/input = npc_unloader_input_turf(M)
	if(!npc_input_haulable(input))
		return null
	return input

/// Cardinal neighbours a unit could actually stand on: no dense turf and no dense object.
/// `exclude` is left out, so a caller can ask what a neighbour keeps once that tile turns dense.
/proc/npc_free_sides(var/turf/T, var/turf/exclude = null)
	. = 0
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(N == exclude)
			continue
		if(N && !istype(N, /turf/unsimulated/mineral) && !istype(N, /turf/space) && npc_turf_free(N))
			.++

/// The turfs npc_free_sides counts, for the dock placement checks.
/proc/npc_free_side_turfs(var/turf/T)
	var/list/out = list()
	if(!T)
		return out
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(N && !istype(N, /turf/unsimulated/mineral) && !istype(N, /turf/space) && npc_turf_free(N))
			out.Add(N)
	return out

/// TRUE when a unit at `reach_from` can reach the free neighbour `N` of a turf `T` that is about
/// to become dense: the search never steps through `T`.
/proc/npc_dock_neighbour_reachable(var/mob/living/mover, var/turf/N, var/turf/T, var/turf/reach_from)
	if(!mover || !N || !T || !reach_from)
		return FALSE
	if(N == reach_from)
		return TRUE
	return length(npc_find_path(mover, N, NPC_PATH_NODE_LIMIT, mover, FALSE, T, reach_from)) > 0

/// Nearest free outpost tile for a recharge dock. A candidate must be inside the outpost, free,
/// doorless, not in `avoid`, open on its free sides, entered from `reach_from` without stepping
/// through the dock tile (so a sealed pocket is refused), and it must not wall off a dock already
/// standing near the line. Null when there is none.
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
			// A stand tile beside the dock must keep a way out once the dock is dense: a single
			// exit turns it into a dead end where a unit and its towed box stall.
			if(npc_free_sides(N, T) < NPC_MIN_FREE_EXITS)
				blocked = TRUE
				break
			if(!npc_dock_neighbour_reachable(mover, N, T, reach_from))
				blocked = TRUE
				break
		if(blocked)
			continue
		// A new dock must not wall off a dock already standing in the line.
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

/// Statically free cardinal neighbours of a line input. The unit walks in over one and
/// leaves over another, which drops the trailing box onto the input. Uses static geometry so
/// a unit or loose box temporarily beside the input never disqualifies the line.
/proc/npc_input_free_sides(var/turf/input)
	var/sides = 0
	for(var/dir in cardinal)
		if(npc_turf_static_free(get_step(input, dir)))
			sides++
	return sides

/// A box can be walked onto this input: a player could deliver to it (`npc_input_usable`)
/// and the unit has a way in and a different way out.
/proc/npc_input_haulable(var/turf/input)
	return npc_input_usable(input) && npc_input_free_sides(input) >= NPC_INPUT_MIN_SIDES

/// The tile the unit leaves a line input by: a free cardinal neighbour.
/proc/npc_input_exit_turf(var/turf/input)
	for(var/dir in cardinal)
		var/turf/N = get_step(input, dir)
		if(npc_turf_free(N))
			return N
	return null

/// The nearest ore-bearing rock in a bounded scan. Used to aim a tunnel; it is not a
/// walk target (the rock field is solid, so the way to it is dug, not walked).
/proc/npc_find_ore_rock_near(var/turf/around, var/radius)
	if(!around)
		return null
	var/turf/unsimulated/mineral/best
	for(var/turf/unsimulated/mineral/M in range(radius, around))
		if(M.busy || !M.GetScanState())
			continue
		if(istype(M, /turf/unsimulated/mineral/gibtonite))
			continue
		if(!best || get_dist(around, M) < get_dist(around, best))
			best = M
	return best

/// The nearest rock face a unit can walk up to, in one bounded scan: the place to head for
/// when no rock is in view.
/proc/npc_find_rock_face_near(var/turf/around, var/radius, var/datum/npc_memory/memory = null)
	if(!around)
		return null
	var/turf/unsimulated/mineral/best
	for(var/turf/unsimulated/mineral/M in range(radius, around))
		if(M.busy || istype(M, /turf/unsimulated/mineral/gibtonite) || npc_rock_seals_outpost(M))
			continue
		if(memory && memory.is_blacklisted(M))
			continue
		if(!npc_standable_near(M))
			continue
		if(!best || get_dist(around, M) < get_dist(around, best))
			best = M
	return best

/// The nearest `limit` rock faces a drill may open around a turf, nearest first, in one pass over the range.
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

/// TRUE when removing this rock would open the outpost's pressurised floor to space: the
/// rock touches space on one side and a simulated floor (the outpost interior) on another.
/// Simple, named, and never map-specific.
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

/// The first walkable asteroid turf that shares an edge with the outpost interior: the
/// far side of an exterior door. This is a real exit, unlike "nearest explored turf",
/// which can sit across the outpost's hull with no route to it.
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

/// A free tile next to the body, two tiles from `from`, so a box pulled off `from` follows. The
/// tile must keep a way out once the towed box lands on the tile the body leaves: stepping into a
/// one-exit pocket strands the unit with the box in the mouth. When nothing qualifies, the old
/// preference is kept and the tile is reported so the stall shows in the round log.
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

/// A dense object that pins a tile for towing: walls are turfs, so this catches windows, machines,
/// doors and anchored structures. Mobs and loose movables (the unit, its ore box, a crate) can move
/// away, so they never close a side: counting them made every mined tunnel look like a dead end.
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

/// Open ground: enough cardinal neighbours a unit can actually walk its towed box past. A side is
/// closed by a wall or by a dense fixed object (window, machine, door); the unit and its box are
/// not fixed, so a tunnel tile beside the tow still counts. A one-tile passage is not open ground.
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

/// TRUE when a conveyor on the turf can carry an ore box away right now: running, not broken and
/// not unpowered (conveyor2.dm: operating is 1 forward, -1 backward, 0 off; process() returns on
/// BROKEN/NOPOWER/FORCEDISABLE and moves every unanchored atom on the tile).
/proc/npc_turf_moves_objects(var/turf/T)
	if(!T)
		return FALSE
	for(var/obj/machinery/conveyor/C in T)
		if(C.operating && !(C.stat & (BROKEN | NOPOWER | FORCEDISABLE)))
			return TRUE
	return FALSE

/// Cardinal neighbours of `T` a unit could actually take: doors pass, mobs are ignored, other
/// dense atoms block (npc_turf_walkable), other than `exclude`.
/proc/npc_open_exits(var/turf/T, var/turf/exclude = null)
	. = 0
	if(!T)
		return 0
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(N == exclude || !npc_turf_walkable(N))
			continue
		.++

/// TRUE when a dense object on `T` would sit in a one-tile passage: exactly two walkable cardinal
/// neighbours, opposite each other. Leaving the box there blocks the way through for everyone, so
/// it is never a release spot (the outpost mouth, a 1-wide corridor).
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

/// TRUE when `T` lies in this mover's delivery approach (the input and its entry tiles).
/proc/npc_in_line_approach(var/atom/movable/mover, var/turf/T)
	if(!mover || !T)
		return FALSE
	var/mob/living/silicon/robot/npc_unit/U = mover
	if(!istype(U) || !U.npc_brain || !U.npc_brain.job)
		return FALSE
	return U.npc_brain.job.in_delivery_approach(T)

/// Cardinal neighbours of `T` (other than `exclude`) that have no dense turf and no dense atom
/// other than `ignore_mob`. Used by `npc_box_pinches_other` so the releasing unit standing beside
/// its box does not count as a wall, while walls, machines, doors, and other boxes do.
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

/// TRUE when releasing a box on `box_turf` puts it cardinally beside another ore box in a
/// tight space (fewer than NPC_OPEN_GROUND_SIDES free cardinal sides excluding each other):
/// two adjacent boxes cannot be pushed through each other and turn a two-wide corridor into a wall.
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

/// TRUE when the unit standing on `here` may let go of the box on `box_turf`: not on a running
/// belt, not on the line input or its approach tiles, not pinching beside another box in a
/// narrow corridor, the unit keeps a way out that is not the box's tile, and the box does not
/// sit in a one-tile passage. This is the release rule, deliberately looser than npc_open_ground
/// (the entry rule): a box already beside a machine and a window can be left there as long as
/// nobody is trapped and the way through stays open.
/proc/npc_can_release_box(var/mob/living/mover, var/turf/here, var/turf/box_turf)
	if(!mover || !here || !box_turf)
		return FALSE
	if(npc_turf_moves_objects(box_turf))
		return FALSE
	// Never park a box on the processing line input or its approach tiles.
	if(npc_in_line_approach(mover, box_turf))
		return FALSE
	// Never park a second box right beside an existing box where it turns a corridor into a wall.
	if(npc_box_pinches_other(mover, box_turf))
		return FALSE
	// Never park across the corridor to the line input or the unit's dock (scoped to those two; the general
	// passage check is later).
	if(npc_box_cuts_lane(mover, here, box_turf))
		return FALSE
	if(npc_open_exits(here, box_turf) < NPC_MIN_RELEASE_EXITS)
		return FALSE
	return !npc_turf_one_wide_passage(box_turf)

/// The delivery input this unit hauls to, or null.
/proc/npc_line_input_of(var/atom/movable/mover)
	var/mob/living/silicon/robot/npc_unit/U = mover
	if(!istype(U) || !U.npc_brain || !U.npc_brain.job)
		return null
	return U.npc_brain.job.delivery_input_turf()

/// NPC_LANE_REACHABLE when a walk over the unit's own crossing rules leads from `from` to `input`
/// with `blocked` taken out, NPC_LANE_BLOCKED when the search ran out of tiles first,
/// NPC_LANE_EXHAUSTED when it ran out of nodes (nothing is proved).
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

/// The walkable tile beside the unit's dock, or null.
/proc/npc_dock_stand_of(var/atom/movable/mover)
	var/mob/living/silicon/robot/npc_unit/U = mover
	if(!istype(U) || !U.npc_dock || U.npc_dock.gcDestroyed)
		return null
	return npc_standable_near(get_turf(U.npc_dock))

/// TRUE when a box left on `box_turf` shuts a side off from the line input or the unit's dock: a target is
/// reachable from that side with the box tile open and provably not with it closed. Both sides are judged:
/// the tile the unit stands on and the tile beyond the box.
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

/// TRUE when the ore satchel has no free slot left (`storage_slots`, bags.dm:132).
/proc/npc_satchel_full(var/obj/item/weapon/storage/bag/ore/B)
	return B && length(B.contents) >= B.storage_slots

/// Nearest tile the unit can walk to that is open ground (npc_open_ground), other than `avoid`;
/// a breadth-first walk over the unit's own crossing rules. Null when none is in budget.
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

/// Nearest non-destroyed material stacking machine linked to `P` (or inside outpost areas on `z`).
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

/// Nearest stacking machine console matching `S.id_tag` on the same z-level.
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

/// Ordered turfs along the stacking machine's output conveyor up to and including its landing tile.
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

/// Final sheet landing turf at the end of the stacking machine's output path.
/proc/npc_stacker_output_turf(var/obj/machinery/mineral/stacking_machine/S)
	var/list/turfs = npc_stacker_output_turfs(S)
	if(!length(turfs))
		return null
	return turfs[length(turfs)]

/// Conveyor switch controlling the belt directly at `S`'s output step.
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

/// Station cargo/mining drop-off area types searched by the hauler when delivering directly.
/proc/npc_station_delivery_areas()
	return list(/area/supply/storage, /area/supply/miningdock, /area/supply/miningdelivery, /area/supply/office)

/// Nearest doorless, non-conveyor free floor tile in station Cargo/Mining delivery areas.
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

/// TRUE when at least one material sheet stack sits directly on `T`.
/proc/npc_turf_has_sheets(var/turf/T)
	if(!T)
		return FALSE
	for(var/obj/item/stack/sheet/S in T)
		return TRUE
	return FALSE

/// TRUE when a crate is empty or holds only `/obj/item/stack/sheet` stacks.
/proc/npc_crate_has_only_sheets(var/obj/structure/closet/crate/C)
	if(!C || C.gcDestroyed)
		return FALSE
	for(var/atom/A in C.contents)
		if(!istype(A, /obj/item/stack/sheet))
			return FALSE
	return TRUE

/// TRUE when `C` is a normal unlocked, unrigged, unanchored shipping crate safe for hauler packing.
/proc/npc_crate_usable(var/obj/structure/closet/crate/C)
	if(!C || C.gcDestroyed || !isturf(C.loc))
		return FALSE
	if(C.anchored || C.welded || C.broken || C.locked || C.rigged || C.locked_to)
		return FALSE
	// An open crate sharing its tile with a dense blocker could never be stepped onto (mobs move away).
	if(C.opened)
		var/turf/open_turf = get_turf(C)
		if(!open_turf || open_turf.density)
			return FALSE
		for(var/atom/A in open_turf)
			if(A != C && !ismob(A) && A.density)
				return FALSE
	if(istype(C, /obj/structure/closet/crate/secure) || istype(C, /obj/structure/closet/crate/freezer) || istype(C, /obj/structure/closet/crate/chest) || istype(C, /obj/structure/closet/crate/radiation) || istype(C, /obj/structure/closet/crate/large) || istype(C, /obj/structure/closet/crate/bin) || istype(C, /obj/structure/closet/crate/trashcart))
		return FALSE
	return npc_crate_has_only_sheets(C)

/// Nearest unclaimed, reachable, usable shipping crate near `around` on `z`.
/proc/npc_find_crate_near(var/turf/around, var/z, var/radius = NPC_HAULER_CRATE_RADIUS, var/datum/claimant = null, var/allow_shuttle = FALSE, var/empty_only = FALSE)
	if(!around || !z)
		return null
	var/obj/structure/closet/crate/best = null
	var/datum/npc_borg_brain/claimant_brain = istype(claimant, /datum/npc_borg_brain) ? claimant : null
	for(var/obj/structure/closet/crate/C in range(radius, around))
		if(C.z != z || !npc_crate_usable(C))
			continue
		if(empty_only && (length(C.contents) || (C.opened && npc_turf_has_sheets(get_turf(C)))))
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

/// Nearest powered, idle, unlocked, unclaimed MULEbot within `NPC_HAULER_MULE_RADIUS` of `near` on `z`.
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

/// Chooses the highest-priority delivery navbeacon reachable for `M`, rotating across peers.
/proc/npc_pick_mulebot_beacon(var/obj/machinery/bot/mulebot/M, var/rotation_index = 1, var/datum/npc_memory/memory = null)
	if(!M || M.gcDestroyed || !isturf(M.loc))
		return null
	var/area/mule_area = get_area(M)
	var/in_cargo = istype(mule_area, /area/supply/storage) || istype(mule_area, /area/supply/office)
	var/list/buckets = list(list(), list(), list(), list())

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
		var/area/A = get_area(N)
		var/tier = NPC_MULE_BEACON_PRIORITY_OTHER
		if(istype(A, /area/science))
			tier = NPC_MULE_BEACON_PRIORITY_SCIENCE
		else if(istype(A, /area/supply/storage) || istype(A, /area/supply/office))
			tier = NPC_MULE_BEACON_PRIORITY_CARGO
		else if(istype(A, /area/engineering) || istype(A, /area/storage/primary))
			tier = NPC_MULE_BEACON_PRIORITY_ENGINEERING
		buckets[tier].Add(N)

	var/list/order = in_cargo ? list(NPC_MULE_BEACON_PRIORITY_SCIENCE, NPC_MULE_BEACON_PRIORITY_ENGINEERING, NPC_MULE_BEACON_PRIORITY_CARGO, NPC_MULE_BEACON_PRIORITY_OTHER) : list(NPC_MULE_BEACON_PRIORITY_CARGO, NPC_MULE_BEACON_PRIORITY_SCIENCE, NPC_MULE_BEACON_PRIORITY_ENGINEERING, NPC_MULE_BEACON_PRIORITY_OTHER)
	var/list/pool = null
	for(var/tier in order)
		if(length(buckets[tier]))
			pool = buckets[tier]
			break
	if(!length(pool))
		return null
	var/idx = ((max(rotation_index, 1) - 1) % length(pool)) + 1
	return pool[idx]

/// Chooses the destination tag string for `M` from matching station delivery navbeacons.
/proc/npc_pick_mulebot_destination(var/obj/machinery/bot/mulebot/M, var/rotation_index = 1, var/datum/npc_memory/memory = null)
	var/obj/machinery/navbeacon/B = npc_pick_mulebot_beacon(M, rotation_index, memory)
	return B ? B.location : null
