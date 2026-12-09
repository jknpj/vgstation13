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
	- one latejoin notice when a player takes the unit's job.
*/

var/datum/subsystem/npc_units/SSnpc_units

/datum/subsystem/npc_units
	name = "NPC Units"
	wait = NPC_THINK_TICKS
	flags = SS_NO_INIT | SS_KEEP_TIMING
	priority = SS_PRIORITY_MOB
	display_order = SS_DISPLAY_MOB

	var/list/units = list()
	var/list/currentrun = list()
	/// Pending engine path requests: list(list(actor, goal_turf, access_key)).
	var/list/path_queue = list()
	var/datum/npc_dispatcher/dispatcher = null
	/// Wall time of the last fire, in milliseconds (status verb).
	var/last_fire_ms = 0

/datum/subsystem/npc_units/New()
	NEW_SS_GLOBAL(SSnpc_units)
	dispatcher = new /datum/npc_dispatcher()

/datum/subsystem/npc_units/stat_entry()
	..("U:[units.len] Q:[path_queue.len] T:[last_fire_ms]ms")

/datum/subsystem/npc_units/fire(resumed = FALSE)
	var/t0 = REALTIMEOFDAY
	if(!dispatcher)
		dispatcher = new /datum/npc_dispatcher()
	if(!resumed)
		currentrun = units.Copy()
	while(currentrun.len)
		var/datum/npc_borg_brain/B = currentrun[currentrun.len]
		currentrun.len--
		if(!B || B.halted)
			units -= B
			continue
		B.tick()
		if(MC_TICK_CHECK)
			break
	serve_path_queue(NPC_PATHS_PER_FIRE)
	dispatcher.think()
	last_fire_ms = (REALTIMEOFDAY - t0) * NPC_TICK_TO_MS

/// Queues one engine path search for an actor. The queue serializes every unit's long
/// routes, replacing the old global time gate.
/datum/subsystem/npc_units/proc/queue_path(var/datum/npc_actor/A, var/turf/goal, var/obj/item/weapon/card/id/key)
	if(!A || !goal || !key)
		return FALSE
	for(var/list/entry in path_queue)
		if(entry[1] == A)
			entry[2] = goal
			return TRUE
	path_queue += list(list(A, goal, key))
	return TRUE

/// Appends one well-formed queue entry: list(A, goal, key). Never append the scalars.
/datum/subsystem/npc_units/proc/requeue_path(var/datum/npc_actor/A, var/turf/goal, var/obj/item/weapon/card/id/key)
	if(!A || !goal || !key)
		return
	path_queue += list(list(A, goal, key))

/// Serves up to `n` path requests this fire. The engine search itself is bounded by the
/// subsystem budget; the actor starts walking when its path is ready.
/datum/subsystem/npc_units/proc/serve_path_queue(var/n = 1)
	var/served = 0
	while(path_queue.len && served < n)
		var/list/entry = path_queue[1]
		path_queue.Cut(1, 2)
		served++
		var/datum/npc_actor/A = entry[1]
		var/turf/goal = entry[2]
		var/obj/item/weapon/card/id/key = entry[3]
		if(!A || !A.body || A.body.gcDestroyed)
			continue
		var/list/path = npc_get_long_path(A.body, goal, key, A.path_exclude_turf)
		if(islist(path) && length(path))
			// The engine search ignores Cross() rules: validate here, exactly as the
			// non-tick branch does, and re-search with the blocking turf excluded.
			var/turf/blocked = npc_path_blocked_turf(A.body, path)
			if(blocked)
				A.last_error = "engine route crosses [blocked]"
				A.path_exclude_turf = blocked
				A.path_exclude_goal = goal
				A.path_exclude_tries++
				if(A.path_exclude_tries <= NPC_PATH_EXCLUDES)
					requeue_path(A, goal, key)
				else
					A.path_exclude_turf = null
					A.path_exclude_tries = 0
					A.last_error = "no crossable engine route to ([goal.x],[goal.y],[goal.z])"
				continue
			A.begin_path(path)
		else
			A.last_error = "no engine route to ([goal.x],[goal.y],[goal.z])"
			A.last_path_ms = 0
		if(MC_TICK_CHECK)
			break

/*
	Dispatcher.
*/

/datum/npc_dispatcher
	/// atom -> owner datum
	var/list/claims = list()
	/// key (string, includes z) -> list(value, world.time)
	var/list/map_cache = list()
	/// world.time before which the job/needs scan is not repeated.
	var/next_needs_time = 0
	/// world.time before which the latejoin scan is not repeated.
	var/next_latejoin_time = 0
	/// Endpoints this round that failed to deliver and must not be chosen again.
	var/list/bad_endpoints = list()
	/// Test/debug seam: let a fixture line be considered without building map areas.
	var/allow_any_line_area = FALSE
	/// TRUE once a latejoin was reported this round.
	var/latejoin_reported = FALSE

/datum/npc_dispatcher/proc/claim(var/atom/A, var/datum/owner)
	if(!A || !owner)
		return FALSE
	prune()
	var/datum/current = claims[A]
	if(current && current != owner)
		return FALSE
	claims[A] = owner
	return TRUE

/datum/npc_dispatcher/proc/release(var/atom/A, var/datum/owner)
	if(!A)
		return
	if(claims[A] == owner)
		claims -= A

/datum/npc_dispatcher/proc/claimed_by(var/atom/A)
	return claims[A]

/datum/npc_dispatcher/proc/claimant_of(var/atom/A)
	return claims[A]

/// Drops claims on deleted atoms or by deleted owners.
/datum/npc_dispatcher/proc/prune()
	for(var/atom/A in claims)
		var/datum/owner = claims[A]
		if(!A || A.gcDestroyed || !owner || owner.gcDestroyed)
			claims -= A

/datum/npc_dispatcher/proc/release_all(var/datum/owner)
	if(!owner)
		return
	for(var/atom/A in claims)
		if(claims[A] == owner)
			claims -= A

/// TRUE when another live owner holds the atom.
/datum/npc_dispatcher/proc/taken(var/atom/A, var/datum/owner)
	prune()
	var/datum/current = claims[A]
	return current && current != owner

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

/// The map's outpost line for a z: list(endpoint, input_turf, switch), cached.
/datum/npc_dispatcher/proc/line_info(var/z)
	var/obj/machinery/mineral/unloading_machine/M = cache_get("line", z)
	if(M)
		return list(M, npc_unloader_input_turf(M), cache_get("line_switch", z))
	M = npc_find_processing_endpoint(z)
	if(!M)
		return null
	cache_set("line", z, M)
	var/obj/machinery/conveyor_switch/S = npc_find_line_switch(M)
	if(S)
		cache_set("line_switch", z, S)
	return list(M, npc_unloader_input_turf(M), S)

/datum/npc_dispatcher/proc/docks()
	return npc_docks

/datum/npc_dispatcher/proc/ports()
	if(!mining_shuttle)
		return null
	return mining_shuttle.docking_ports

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

/// Player takeover notice: a real player filled the unit's job after it deployed.
/datum/npc_dispatcher/proc/think()
	prune()
	if(world.time < next_latejoin_time)
		return
	next_latejoin_time = world.time + NPC_LATEJOIN_CHECK
	if(latejoin_reported || !job_master)
		return
	for(var/datum/job/J in job_master.occupations)
		if(!istype(J, /datum/job/mining))
			continue
		if(J.current_positions > 0 && length(npc_units))
			latejoin_reported = TRUE
			message_admins("[NPC_TRACE_PREFIX] a player joined as [J.title]; NPC units keep working until an admin despawns them.")
