/*
	NPC units subsystem and shared dispatcher.

	One subsystem ticks every live unit brain with a time budget (MC_TICK_CHECK), so units
	scale to several jobs without one blocking `spawn()` loop per unit. Brains never sleep:
	movement is incremental (NPC_STEPS_PER_TICK tiles per fire) and long engine path
	searches are queued and served one per fire.

	The dispatcher owns what all units share:
	- claim/release of atoms (ore boxes, rock faces, docks, later patients/machines);
	- a per-map cache (the outpost line, docks, shuttle ports) invalidated on qdel;
	- a department-needs stub read from the job controller;
	- one latejoin notice when a player joins the unit's job after a deployment.
*/

/// Bumped when the map changes everywhere at once (a rebuilt fixture in a test): every remembered walkable
/// area older than it is stale. A dig retires only the areas it touches (dispatcher map_changed).
var/global/npc_map_version = 0
/// The slice limit the searches use (a variable so a unit test can open it, like CURRENT_TICKLIMIT).
var/global/npc_search_slice_pct = NPC_SEARCH_SLICE_TICK_PCT
/// Every live unit, so spawn/despawn and the lowpop policy have one registry.
var/global/list/npc_units = list()
/// Every recharge dock in the world, so a unit can be moved to a surviving one.
var/global/list/npc_docks = list()
/// Most recently deployed unit, for the spawn proc's callers and the unit tests.
var/global/mob/living/silicon/robot/npc_unit/npc_last_spawned = null

/// Claim helpers kept for the miner code, backed by the shared dispatcher (one claim table
/// for every atom: boxes, rock faces, docks, later patients and machines).
/proc/npc_box_taken(var/atom/A, var/datum/claimant)
	if(!SSnpc_units || !SSnpc_units.dispatcher)
		return FALSE
	return SSnpc_units.dispatcher.taken(A, claimant)

/proc/npc_claim_box(var/atom/A, var/datum/claimant)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.claim(A, claimant)

/proc/npc_release_box(var/atom/A, var/datum/claimant)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.release(A, claimant)

var/datum/subsystem/npc_units/SSnpc_units

/datum/subsystem/npc_units
	name = "NPC Units"
	wait = NPC_THINK_WAIT
	flags = SS_NO_INIT | SS_KEEP_TIMING
	priority = SS_PRIORITY_NPC_UNITS
	display_order = SS_DISPLAY_NPC_UNITS

	var/list/units = list()
	var/list/currentrun = list()
	/// Pending engine path requests: list(list(actor, goal_turf, access_key)).
	var/list/path_queue = list()
	var/datum/npc_dispatcher/dispatcher = null
	/// Wall time of the last fire, in milliseconds (status verb).
	var/last_fire_ms = 0
	/// Slowest unit tick in the last fire, for the status verb.
	var/top_unit_ms = 0
	/// Name of that unit.
	var/top_unit_name = "-"

/datum/subsystem/npc_units/New()
	NEW_SS_GLOBAL(SSnpc_units)
	dispatcher = new /datum/npc_dispatcher()

/datum/subsystem/npc_units/stat_entry()
	..("U:[units.len] Q:[path_queue.len] T:[last_fire_ms]ms Top:[top_unit_name] [top_unit_ms]ms")

/datum/subsystem/npc_units/fire(resumed = FALSE)
	var/t0 = REALTIMEOFDAY
	if(!dispatcher)
		dispatcher = new /datum/npc_dispatcher()
	if(!resumed)
		currentrun = units.Copy()
		top_unit_ms = 0
		top_unit_name = "-"
	while(currentrun.len)
		var/datum/npc_borg_brain/B = currentrun[currentrun.len]
		currentrun.len--
		if(!B || B.halted)
			units -= B
			continue
		B.tick()
		if(B.last_think_ms > top_unit_ms)
			top_unit_ms = B.last_think_ms
			top_unit_name = B.body ? B.body.name : "?"
		if(MC_TICK_CHECK)
			break
	serve_path_queue(NPC_PATHS_PER_FIRE)
	dispatcher.think()
	last_fire_ms = (REALTIMEOFDAY - t0) * NPC_TICK_TO_MS
	refresh_scheduling()

/// Only schedule the subsystem while a brain is registered.
/datum/subsystem/npc_units/proc/refresh_scheduling()
	can_fire = length(units) ? TRUE : FALSE

/// One pass over the registered brains. Split from `fire()` so a test can tick the loop
/// without touching the MC pause/bookkeeping state.
/datum/subsystem/npc_units/proc/tick_units()
	for(var/datum/npc_borg_brain/B in units.Copy())
		if(!B || B.halted)
			units -= B
			continue
		B.tick()

/// Queues one engine path search for an actor. The queue serializes every unit's long
/// routes; one sliced search per entry, resumed across fires. Returns FALSE when the actor
/// has already given up on this goal.
/datum/subsystem/npc_units/proc/queue_path(var/datum/npc_actor/A, var/turf/goal, var/obj/item/weapon/card/id/key)
	if(!A || !goal || !key)
		return FALSE
	if(A.path_queue_given_up(goal))
		return FALSE
	// A goal outside the area an earlier exhaustive search showed this unit can walk has no route.
	if(dispatcher && A.body && dispatcher.known_unreachable(get_turf(A.body), goal))
		return FALSE
	for(var/list/entry in path_queue)
		if(entry[1] == A)
			if(entry[2] != goal)
				entry[2] = goal
				entry[4] = 0
				entry[5] = null
			return TRUE
	path_queue.Add(list(list(A, goal, key, 0, null)))
	return TRUE

/// Appends one well-formed queue entry: list(A, goal, key, tries, search). Never append scalars.
/datum/subsystem/npc_units/proc/requeue_path(var/datum/npc_actor/A, var/turf/goal, var/obj/item/weapon/card/id/key, var/tries = 0)
	if(!A || !goal || !key)
		return
	path_queue.Add(list(list(A, goal, key, tries, null)))

/// TRUE while this actor has a route waiting in the queue.
/datum/subsystem/npc_units/proc/has_pending_path(var/datum/npc_actor/A)
	for(var/list/entry in path_queue)
		if(entry[1] == A)
			return TRUE
	return FALSE

/// Serves up to `n` path requests this fire. Each entry carries its own sliced search, which
/// resumes on the next fire when the node or tick budget runs out; a halted/deleted actor is
/// dropped.
/datum/subsystem/npc_units/proc/serve_path_queue(var/n = 1)
	var/served = 0
	while(path_queue.len && served < n)
		var/list/entry = path_queue[1]
		var/datum/npc_actor/A = entry[1]
		// Drop entries whose owner stopped while they waited.
		if(!A || !A.body || A.body.gcDestroyed || (A.owner && A.owner.halted))
			path_queue.Cut(1, 2)
			continue
		if(MC_TICK_CHECK)
			break
		var/list/cached = dispatcher ? dispatcher.cached_route_from(A.body, entry[2], A.body) : null
		// A remembered route through the tile somebody is standing on is not handed out again.
		var/turf/avoid = A.standing_block(entry[2])
		if(avoid && (avoid in cached))
			cached = null
		if(length(cached))
			path_queue.Cut(1, 2)
			served++
			A.begin_path(cached)
			continue
		var/datum/npc_search/S = entry[5]
		if(!S && dispatcher && dispatcher.known_unreachable(get_turf(A.body), entry[2]))
		{
			// Another search proved the goal is outside the area this unit can walk: no second flood.
			path_queue.Cut(1, 2)
			served++
			A.path_queue_failed(entry[2])
			continue
		}
		if(!S)
			S = npc_new_long_search(A.body, entry[2], A.body, A.path_exclude_turf)
			entry[5] = S
		if(!S.advance(NPC_SEARCH_NODES_PER_FIRE, TRUE))
			break // stays at the head of the queue; the search resumes next fire
		path_queue.Cut(1, 2)
		served++
		var/turf/goal = entry[2]
		var/obj/item/weapon/card/id/key = entry[3]
		var/tries = entry[4]
		var/list/path = S.result
		log_game("[NPC_TRACE_PREFIX] long search: unit=[A.body.name] goal=([goal.x],[goal.y],[goal.z]) nodes=[S.expanded] slices=[S.slices] found=[path ? length(path) : "no"]")
		// The unit may have moved while the search ran: join its new tile to the start.
		if(length(path) && get_turf(A.body) != S.start)
			var/list/join = npc_find_path(A.body, S.start, NPC_PATH_NODE_LIMIT, A.body)
			path = join ? join + path : null
		// The unit may have stopped while the search ran.
		if(!A || !A.body || A.body.gcDestroyed || (A.owner && A.owner.halted))
			continue
		if(islist(path) && length(path))
			// A sliced search may cross tiles this body cannot: validate here, exactly as the
			// non-tick branch does, and re-search with the blocking turf excluded.
			var/turf/blocked = npc_path_blocked_turf(A.body, path)
			if(blocked)
				var/list/fixed = npc_repair_path(A.body, path, A.body)
				if(fixed)
					path = fixed
					blocked = null
			#if UNIT_TESTS_ENABLED
			if(!blocked && A.force_path_reject)
				blocked = goal
			#endif
			if(blocked)
				A.last_error = "engine route crosses [blocked]"
				A.path_exclude_turf = blocked
				A.path_exclude_goal = goal
				A.path_exclude_tries++
				tries++
				if(tries <= NPC_PATH_QUEUE_RETRIES && A.path_exclude_tries <= NPC_PATH_EXCLUDES)
					requeue_path(A, goal, key, tries)
				else
					A.path_exclude_turf = null
					A.path_exclude_tries = 0
					A.path_queue_failed(goal)
				continue
			if(dispatcher)
				dispatcher.remember_route(goal, path)
			A.begin_path(path)
		else
			// A search that ran out of tiles, not of budget, has seen every tile the unit can walk to,
			// unless a transient movable (such as an unpushable ore box) or the mover's own tow
			// pinning it on the start tile severed the corridor.
			var/mob/mover_mob = ismob(S.mover) ? S.mover : null
			var/pinned_on_start = (S.expanded <= 1 && mover_mob && mover_mob.pulling)
			if(dispatcher && isnull(S.result) && !S.exclude && !S.blocked_by_movable && !pinned_on_start && S.expanded < S.max_nodes)
				dispatcher.remember_component(S.closed)
				dispatcher.remember_pocket(goal, A.body)
			A.last_error = "no engine route to ([goal.x],[goal.y],[goal.z])"
			A.last_path_ms = 0
			A.path_queue_failed(goal, S.blocked_by_movable)

/*
	Dispatcher.
*/

/datum/npc_dispatcher
	/// atom -> owner datum
	var/list/claims = list()
	/// atom -> world.time after which a claim that was not renewed is dropped (line inputs).
	var/list/claim_deadline = list()
	/// key (string, includes z) -> list(value, world.time)
	var/list/map_cache = list()
	/// Walkable areas seen whole by exhaustive long searches: list(turfs reached, npc_map_version, world.time).
	var/list/components = list()
	/// Small sealed pockets found by reverse BFS from a missed goal: list(turfs, npc_map_version, world.time, min_x, max_x, min_y, max_y, z).
	/// Retired only by digs touching the pocket itself, not by mining elsewhere on the main asteroid.
	var/list/sealed_pockets = list()
	/// goal turf -> validated route ending at it, shared by all units.
	var/list/route_cache = list()
	/// world.time before which the latejoin scan is not repeated.
	var/next_latejoin_time = 0
	/// world.time before which the claim table is not re-pruned.
	var/next_prune_time = 0
	/// owner -> list(endpoint -> world.time the mark expires). A transient failure is one
	/// unit's, never the whole line's.
	var/list/bad_endpoints = list()
	/// TRUE once a latejoin was reported this round.
	var/latejoin_reported = FALSE
	/// Job title -> current_positions at the time the first unit deployed.
	var/list/deployed_positions = null
	/// Station `/datum/job` types currently covered by deployed units.
	var/list/deployed_job_types = list()
	#if UNIT_TESTS_ENABLED
	/// Test seam: let a fixture line be considered without building map areas.
	var/allow_any_line_area = FALSE
	#endif

/datum/npc_dispatcher/Destroy()
	claims = null
	claim_deadline = null
	map_cache = null
	components = null
	sealed_pockets = null
	route_cache = null
	bad_endpoints = null
	deployed_positions = null
	deployed_job_types = null
	return ..()

/// A walkable area from an exhaustive long-search miss: the turfs the search could reach.
/datum/npc_dispatcher/proc/remember_component(var/list/reached)
	if(!length(reached))
		return
	var/min_x = world.maxx
	var/max_x = 0
	var/min_y = world.maxy
	var/max_y = 0
	var/zed = 0
	for(var/turf/T in reached)
		min_x = min(min_x, T.x)
		max_x = max(max_x, T.x)
		min_y = min(min_y, T.y)
		max_y = max(max_y, T.y)
		zed = T.z
	components.Add(list(list(reached, npc_map_version, world.time, min_x, max_x, min_y, max_y, zed)))
	while(length(components) > NPC_REACH_CACHE_MAX)
		components.Cut(1, 2)

/// The remembered walkable area holding this turf, or null. Stale ones (a dig since, or too old) are dropped.
/datum/npc_dispatcher/proc/component_of(var/turf/T)
	if(!T)
		return null
	for(var/i = length(components) to 1 step -1)
		var/list/entry = components[i]
		if(entry[2] != npc_map_version || world.time > entry[3] + NPC_REACH_CACHE_TTL)
			components.Cut(i, i + 1)
			continue
		var/list/turfs = entry[1]
		if(turfs[T])
			return turfs
	return null

/// Floods outward from an unreachable `goal` up to NPC_POCKET_FLOOD_NODES. If the pocket is
/// bounded (sealed off from the main area), caches its turfs and tight bounding box so digging
/// elsewhere on the asteroid does not force repeated full-map floods for every tile in the pocket.
/datum/npc_dispatcher/proc/remember_pocket(var/turf/goal, var/atom/movable/mover)
	if(!goal || !mover)
		return
	var/list/queue = list(goal)
	var/list/seen = list()
	seen[goal] = TRUE
	var/i = 1
	while(i <= length(queue))
		if(length(seen) > NPC_POCKET_FLOOD_NODES)
			return // not a small pocket; rely on the main component cache instead
		var/turf/cur = queue[i++]
		for(var/dir in cardinal)
			var/turf/N = get_step(cur, dir)
			if(!N || seen[N] || !npc_can_step(mover, cur, N, mover))
				continue
			seen[N] = TRUE
			queue.Add(N)
	var/min_x = world.maxx
	var/max_x = 0
	var/min_y = world.maxy
	var/max_y = 0
	var/zed = goal.z
	for(var/turf/T in seen)
		min_x = min(min_x, T.x)
		max_x = max(max_x, T.x)
		min_y = min(min_y, T.y)
		max_y = max(max_y, T.y)
	sealed_pockets.Add(list(list(seen, npc_map_version, world.time, min_x, max_x, min_y, max_y, zed)))
	while(length(sealed_pockets) > NPC_POCKET_CACHE_MAX)
		sealed_pockets.Cut(1, 2)

/// The remembered sealed pocket holding `goal`, or null.
/datum/npc_dispatcher/proc/pocket_of(var/turf/goal)
	if(!goal)
		return null
	for(var/i = length(sealed_pockets) to 1 step -1)
		var/list/entry = sealed_pockets[i]
		if(entry[2] != npc_map_version || world.time > entry[3] + NPC_REACH_CACHE_TTL)
			sealed_pockets.Cut(i, i + 1)
			continue
		var/list/turfs = entry[1]
		if(turfs[goal])
			return turfs
	return null

/// A dig opened a rock here: a remembered walkable area or sealed pocket whose box (one tile wider)
/// holds the turf is stale. Areas elsewhere are untouched, so one unit's digging does not blind the other.
/datum/npc_dispatcher/proc/map_changed(var/turf/T)
	if(!T)
		return
	for(var/i = length(components) to 1 step -1)
		var/list/entry = components[i]
		if(T.z == entry[8] && T.x >= entry[4] - 1 && T.x <= entry[5] + 1 && T.y >= entry[6] - 1 && T.y <= entry[7] + 1)
			components.Cut(i, i + 1)
	for(var/i = length(sealed_pockets) to 1 step -1)
		var/list/entry = sealed_pockets[i]
		if(T.z == entry[8] && T.x >= entry[4] - 1 && T.x <= entry[5] + 1 && T.y >= entry[6] - 1 && T.y <= entry[7] + 1)
			sealed_pockets.Cut(i, i + 1)

/// Forgets the remembered walkable area holding this turf (a box was moved on it).
/datum/npc_dispatcher/proc/forget_component_at(var/turf/T)
	for(var/i = length(components) to 1 step -1)
		var/list/entry = components[i]
		var/list/turfs = entry[1]
		if(turfs[T])
			components.Cut(i, i + 1)

/// TRUE when the start lies in a remembered walkable area that does not hold the goal, OR when
/// the goal lies in a remembered sealed pocket that does not hold the start.
/datum/npc_dispatcher/proc/known_unreachable(var/turf/start, var/turf/goal)
	if(!start || !goal)
		return FALSE
	var/list/area_walkable = component_of(start)
	if(area_walkable && !area_walkable[goal])
		return TRUE
	var/list/pocket = pocket_of(goal)
	return pocket && !pocket[start]

/datum/npc_dispatcher/proc/claim(var/atom/A, var/datum/owner, var/stale = null)
	if(!A || !owner)
		return FALSE
	prune()
	var/datum/current = claims[A]
	if(current && current != owner)
		return FALSE
	claims[A] = owner
	// A stale window makes the claim a lease: the holder renews it every think, so a stalled or
	// dead holder is swept and cannot lock a shared line input forever.
	if(stale)
		claim_deadline[A] = world.time + stale
	else
		claim_deadline -= A
	return TRUE

/datum/npc_dispatcher/proc/release(var/atom/A, var/datum/owner)
	if(!A)
		return
	if(claims[A] == owner)
		claims -= A
		claim_deadline -= A

/// Drops claims on deleted atoms or by deleted owners. Timed: claims are released
/// explicitly when a dig or a halt ends, so a per-face sweep is wasted work.
/datum/npc_dispatcher/proc/prune()
	if(world.time < next_prune_time)
		return
	next_prune_time = world.time + NPC_CLAIM_PRUNE_TICKS
	for(var/atom/A in claims)
		var/datum/owner = claims[A]
		if(!A || A.gcDestroyed || !owner || owner.gcDestroyed)
			claims -= A
			claim_deadline -= A
			continue
		var/deadline = claim_deadline[A]
		if(deadline && world.time > deadline)
			claims -= A
			claim_deadline -= A

/datum/npc_dispatcher/proc/release_all(var/datum/owner)
	if(!owner)
		return
	for(var/atom/A in claims)
		if(claims[A] == owner)
			claims -= A
			claim_deadline -= A

/// The owner currently holding the atom, or null.
/datum/npc_dispatcher/proc/claim_holder(var/atom/A)
	prune()
	return A ? claims[A] : null

/// TRUE when another live owner holds the atom.
/datum/npc_dispatcher/proc/taken(var/atom/A, var/datum/owner)
	prune()
	var/datum/current = claims[A]
	return (current && current != owner) ? TRUE : FALSE

/*
	Shared map knowledge. One entry per z-level, invalidated when the cached atom is gone.
*/

/datum/npc_dispatcher/proc/cache_get(var/key, var/z)
	var/list/entry = map_cache[key]
	if(!entry || entry[2] != z)
		return null
	var/atom/value = entry[1]
	if(!value || value.gcDestroyed)
		map_cache -= key
		return null
	return value

/datum/npc_dispatcher/proc/cache_set(var/key, var/z, var/atom/value)
	if(value)
		map_cache[key] = list(value, z)
	else
		map_cache -= key

/*
	Long route cache: the first long search per goal pays once, every unit and trip after it
	reuses the validated route and joins it with a short local walk.
*/

/// A route to `goal` built from the cached one: a local walk to the nearest cached tile, then the
/// cached tail. Re-validated with the mover's own crossing; repaired or dropped when it fails.
/datum/npc_dispatcher/proc/cached_route_from(var/mob/living/mover, var/turf/goal, var/mob/opener = null)
	var/list/route = route_cache[goal]
	if(!length(route))
		return null
	var/turf/start = get_turf(mover)
	if(!start || start.z != goal.z)
		return null
	var/best = 0
	var/best_d = NPC_ROUTE_JOIN_RADIUS + 1
	for(var/i = 1 to length(route))
		var/d = get_dist(start, route[i])
		if(d < best_d)
			best = i
			best_d = d
	if(!best)
		return null
	var/list/out
	if(route[best] == start)
		out = list()
	else
		out = npc_find_path(mover, route[best], NPC_PATH_NODE_LIMIT, opener)
		if(!length(out))
			return null
	out += route.Copy(best + 1)
	if(npc_path_blocked_turf(mover, out))
		var/list/fixed = npc_repair_path(mover, out, opener)
		if(!fixed)
			route_cache -= goal
			return null
		out = fixed
	return out

/// Keeps a validated route for reuse when it really ends at its goal.
/datum/npc_dispatcher/proc/remember_route(var/turf/goal, var/list/route)
	if(goal && length(route) && route[length(route)] == goal)
		route_cache[goal] = route.Copy()

/// Forgets the cached route to a goal (it stopped working).
/datum/npc_dispatcher/proc/forget_route(var/turf/goal)
	route_cache -= goal

/*
	Per-unit endpoint failures.
*/

/// Marks an endpoint bad for one owner until `until` (or the named endpoint window).
/datum/npc_dispatcher/proc/mark_endpoint_bad(var/atom/M, var/datum/owner, var/until = 0)
	if(!M)
		return
	if(!owner)
		// Test seam: a claimant-less caller keeps the old flat table.
		bad_endpoints[M] = until || (world.time + NPC_ENDPOINT_BAD_TIME)
		return
	var/list/owned = bad_endpoints[owner]
	if(!owned)
		owned = list()
		bad_endpoints[owner] = owned
	owned[M] = until || (world.time + NPC_ENDPOINT_BAD_TIME)

/// TRUE when this endpoint is still excluded for this owner.
/datum/npc_dispatcher/proc/endpoint_is_bad(var/atom/M, var/datum/owner)
	if(!M)
		return FALSE
	if(!owner)
		var/until_flat = bad_endpoints[M]
		if(isnum(until_flat))
			if(world.time >= until_flat)
				bad_endpoints -= M
				return FALSE
			return TRUE
		return FALSE
	var/list/owned = bad_endpoints[owner]
	if(!owned)
		return FALSE
	var/until = owned[M]
	if(!until)
		return FALSE
	if(world.time >= until)
		owned -= M
		return FALSE
	return TRUE

/// Forgets every endpoint mark for an owner (a fresh resolve).
/datum/npc_dispatcher/proc/clear_endpoints(var/datum/owner)
	if(!owner)
		bad_endpoints = list()
	else
		bad_endpoints -= owner

/*
	Needs stub: unfilled jobs, from the job controller.
	job_controller.dm:22 (job_master), :129 (current_positions vs get_total_positions()).
*/

/datum/npc_dispatcher/proc/department_needs()
	var/list/out = list()
	if(!job_master)
		return out
	for(var/datum/job/J in job_master.occupations)
		var/total = J.get_total_positions()
		if(total < 0)
			continue
		if(J.current_positions < total)
			out[J.title] = total - J.current_positions
	return out

/// Records the staffing snapshot at deployment. A player who was already in the job when
/// the unit deployed is not a "latejoin"; only a later increase is.
/datum/npc_dispatcher/proc/note_deployment(var/datum/npc_borg_job/npc_job = null)
	if(!job_master)
		return
	var/job_type = npc_job ? npc_job.station_job_type() : /datum/job/mining
	if(!job_type)
		return
	if(!(job_type in deployed_job_types))
		deployed_job_types.Add(job_type)
	if(!deployed_positions)
		deployed_positions = list()
	for(var/datum/job/J in job_master.occupations)
		if(!istype(J, job_type))
			continue
		if(!isnull(deployed_positions[J.title]))
			continue
		deployed_positions[J.title] = J.current_positions

/// Player takeover notice: a real player joined a deployed unit's job after deployment.
/datum/npc_dispatcher/proc/think()
	prune()
	if(world.time < next_latejoin_time)
		return
	next_latejoin_time = world.time + NPC_LATEJOIN_CHECK
	if(latejoin_reported || !job_master || !deployed_positions || !length(deployed_job_types))
		return
	for(var/datum/job/J in job_master.occupations)
		var/matched = FALSE
		for(var/job_type in deployed_job_types)
			if(istype(J, job_type))
				matched = TRUE
				break
		if(!matched)
			continue
		var/baseline = deployed_positions[J.title]
		if(isnull(baseline) || J.current_positions <= baseline)
			continue
		if(length(npc_units))
			latejoin_reported = TRUE
			message_admins("[NPC_TRACE_PREFIX] a player joined as [J.title]; NPC units keep working until an admin despawns them.")
