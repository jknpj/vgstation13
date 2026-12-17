/*
	NPC miner job: a state machine over the NPC action API (npc_api.dm).

	The asteroid and the outpost share a z-level, so mining is a walk; the shuttle only
	connects the station (deploy, recharge) to the outpost. The delivery endpoint is the map's
	own ore processing line, an unloading machine fed into a processor on the mining z-level.

	  RESOLVE    find the ports, the outpost and a legal line once          -> GEAR | STANDBY
	  GEAR       activate drill and satchel, switch the auto-loader on      -> TO_OUTPOST
	  TO_OUTPOST board the shuttle, ride, disembark                         -> GET_BOX
	  GET_BOX    walk to an unclaimed ore box and pull it                   -> MINE
	  MINE       dig faces beside the unit, step onto cleared tiles so the
	             satchel collects and the box trails                        -> HAUL | STANDBY
	  HAUL       walk the box onto the unloader's input tile                -> DELIVER | MINE
	  DELIVER    let go, run the belt forward, wait for the box to empty    -> GET_BOX | MINE
	  RECHARGE   owned by the brain: ride to the station, enter the dock    -> GEAR
	  STANDBY    no line, area exhausted or no dock: tell an admin, retry or halt

	Every action goes through the API, so each one meets the gate a player's input meets.
	The unit refuses to deploy when the map has no mining shuttle, no outpost floor, no
	processing line a box can reach, or no ore box to load.
*/

/datum/npc_borg_job/miner
	job_id = "miner"
	job_name = "Shaft Miner"
	job_desc = "Mines asteroid ore, hauls boxes to the outpost processing line, and turns the smelter on."
	required_module_name = SUPPLY_MODULE
	/// Station-side and outpost-side destination ports, and the z-level of each end.
	var/obj/docking_port/destination/station_port = null
	var/obj/docking_port/destination/outpost_port = null
	var/station_z = 0
	var/outpost_z = 0
	/// A free turf in the outpost production wing, and free turfs beside each docking port.
	var/turf/outpost_turf = null
	var/turf/station_dock_turf = null
	var/turf/outpost_dock_turf = null
	/// The map's ore processing line: an unloading machine fed into a processor, and the
	/// turf that machine pulls boxes from.
	var/obj/machinery/mineral/unloading_machine/endpoint = null
	var/turf/endpoint_turf = null
	/// The conveyor switch that drives the line, once matched by id.
	var/obj/machinery/conveyor_switch/line_switch_cache = null
	/// Cached ore processor and its console on the mining line.
	var/obj/machinery/mineral/processing_unit/line_smelter_cache = null
	var/obj/machinery/computer/smelting/line_smelter_console_cache = null
	var/smelter_retry_at = 0
	/// Cached mining consoles (there are a handful, and they do not move).
	var/list/consoles = null
	/// The ore box this unit pulls.
	var/obj/structure/ore_box/ore_box = null
	/// Current state.
	var/state = MINER_STATE_RESOLVE
	/// Resolved once, then retried on a timer.
	var/resolved = FALSE
	var/next_resolve_time = 0
	/// Admin messages already sent, so a stuck unit says each thing once.
	var/list/warned = list()
	/// Line input claimed for this haul: one unit at a time uses a shared input.
	var/turf/input_claim = null
	/// First and next time the unit may re-check an input held by another unit (deciseconds).
	var/line_wait_since = 0
	var/line_wait_until = 0
	/// Cached approach tiles for the current input.
	var/turf/line_approach_input = null
	var/list/line_approach_cache = null
	/// Shuttle calls that did nothing, and when the next call is allowed.
	var/shuttle_failures = 0
	var/shuttle_backoff_until = 0
	var/turf/shuttle_board_turf = null
	var/shuttle_board_z = 0
	/// rock -> failed digs, and rock -> world.time before which another face is preferred.
	var/list/dig_fails = list()
	var/list/dig_skip = list()
	/// Cached bounded scans: the nearest ore (a tunnel aim) and the nearest face to walk to.
	var/turf/aim = null
	var/aim_time = null
	/// Veins (ore faces) the unit has had in view: turf -> world.time last seen. What a player remembers.
	var/list/ore_seen = list()
	var/turf/explore_face = null
	var/explore_time = 0
	/// The nearest rock faces from the last scan, when it was made, and how many scans were made.
	var/list/explore_faces = list()
	var/explore_scan_time = 0
	var/face_scans = 0
	/// Where the box stood at the last haul think: progress is the box moving.
	var/turf/haul_box_turf = null
	var/haul_stall = 0
	var/haul_failures = 0
	/// Failed attempts to take hold of the box.
	var/pull_failures = 0
	/// Waiting counters at the line: foreign box on the input, box not emptying.
	var/busy_waits = 0
	var/unload_wait = 0
	var/unload_timeouts = 0
	/// TRUE once no reachable rock is left around the unit.
	var/area_exhausted = FALSE
	/// Confirmation scans when rock still exists in range but none was currently selectable.
	var/exhausted_retries = 0
	var/exhausted_retry_at = 0
	/// The box was left on open ground while the unit mines a passage.
	var/box_parked = FALSE
	/// Where the unit was mining when it went to charge; it heads back there first.
	var/turf/resume_turf = null
	/// Where the unit last dug (the work the box should be near), the open ground the dump is towing the
	/// box to, thinks spent on that tow, and whether this dump already decided about the box.
	var/turf/work_turf = null
	var/turf/repark_spot = null
	var/repark_thinks = 0
	var/box_repark_done = FALSE
	/// Re-parks a haul has spent on a route that does not exist, and the one in progress.
	var/haul_reparks = 0
	var/haul_reparking = FALSE
	var/haul_repark_thinks = 0
	/// Releases a blocked recharge has spent on its own box.
	var/recharge_unblocks = 0
	/// Re-parks and give-ups since the unit started (the smoke report reads it).
	var/reparks = 0
	/// GET_BOX entries since the last count reset (a fetch loop is visible here).
	var/get_box_entries = 0
	/// The measured walk home (tiles), when it was measured and to which dock.
	var/return_route_len = 0
	var/return_route_time = 0
	var/obj/machinery/recharge_station/npc_dock/return_route_dock = null

/datum/npc_borg_job/miner/Destroy()
	drop_line_claim()
	npc_release_box(ore_box, brain)
	station_port = null
	outpost_port = null
	outpost_turf = null
	station_dock_turf = null
	outpost_dock_turf = null
	endpoint = null
	endpoint_turf = null
	line_switch_cache = null
	line_smelter_cache = null
	line_smelter_console_cache = null
	ore_box = null
	consoles = null
	warned = null
	line_approach_input = null
	line_approach_cache = null
	dig_fails = null
	dig_skip = null
	aim = null
	ore_seen = null
	explore_face = null
	explore_faces = null
	haul_box_turf = null
	resume_turf = null
	work_turf = null
	repark_spot = null
	shuttle_board_turf = null
	return_route_dock = null
	return ..()

/datum/npc_borg_job/miner/trace_job()
	return "miner"

/datum/npc_borg_job/miner/trace_phase()
	return state

/datum/npc_borg_job/miner/proc/set_state(var/new_state)
	state = new_state
	if(new_state == MINER_STATE_DUMP)
		box_repark_done = FALSE
		repark_spot = null
		repark_thinks = 0
	if(new_state == MINER_STATE_GET_BOX)
		get_box_entries++
	// A shared input claim belongs to the haul and the delivery that follows it. Anything else
	// (a recharge, a lost line, a new box) releases it at once.
	if(new_state != MINER_STATE_HAUL && new_state != MINER_STATE_DELIVER)
		drop_line_claim()
	if(brain && brain.actor)
		brain.actor.park_before_narrow = (new_state == MINER_STATE_MINE)

/// Tells admins something once per key.
/datum/npc_borg_job/miner/proc/warn_once(var/key, var/message)
	if(warned[key])
		return
	warned[key] = TRUE
	message_admins("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] [message]")

/// One think of work: one state, one step.
/datum/npc_borg_job/miner/work()
	if(stopped() || !brain.actor)
		return
	switch(state)
		if(MINER_STATE_RESOLVE)
			st_resolve()
		if(MINER_STATE_GEAR)
			st_gear()
		if(MINER_STATE_TO_OUTPOST)
			st_to_outpost()
		if(MINER_STATE_GET_BOX)
			st_get_box()
		if(MINER_STATE_MINE)
			st_mine()
		if(MINER_STATE_DUMP)
			st_dump()
		if(MINER_STATE_HAUL)
			st_haul()
		if(MINER_STATE_DELIVER)
			st_deliver()
		if(MINER_STATE_STANDBY)
			st_standby()

/*
	Resolution.
*/

/// The areas a mining outpost's floor can be in.
/proc/npc_outpost_areas()
	return list(/area/mine/production, /area/mine/living_quarters, /area/mine/eva)

/// Resolves the two mining destinations into station_port/outpost_port. Shared by the
/// deploy check and the running job so both agree on what "the station" and "the outpost"
/// mean.
/datum/npc_borg_job/miner/proc/find_ports()
	var/datum/shuttle/mining/S = mining_shuttle
	if(!S)
		return FALSE
	station_port = null
	outpost_port = null
	for(var/obj/docking_port/destination/D in S.docking_ports)
		if(findtext(D.areaname, "outpost"))
			outpost_port = D
		else
			station_port = D
	if(station_port)
		station_z = station_port.z
	if(outpost_port)
		outpost_z = outpost_port.z
	return station_port && outpost_port

/// Finds the two mining ports, the outpost floor, the processing line and the station
/// dock turf. Returns TRUE when the job can run.
/datum/npc_borg_job/miner/proc/resolve()
	if(resolved && endpoint && !endpoint.gcDestroyed && endpoint_turf && station_port && outpost_port && outpost_turf && station_dock_turf)
		return TRUE
	if(resolved && world.time < next_resolve_time)
		return FALSE
	resolved = TRUE
	next_resolve_time = world.time + NPC_ENDPOINT_RETRY
	if(!find_ports())
		return FALSE
	if(outpost_z)
		outpost_turf = npc_find_walkable_turf_in_areas(npc_outpost_areas(), outpost_z)
		endpoint = npc_find_processing_endpoint(outpost_z, outpost_turf, brain)
		if(endpoint && !endpoint.gcDestroyed)
			endpoint_turf = npc_unloader_input_turf(endpoint)
		else
			endpoint = null
			endpoint_turf = null
	if(outpost_port)
		outpost_dock_turf = npc_turf_near_port(outpost_port)
	if(station_port)
		station_dock_turf = npc_turf_near_port(station_port)
	var/ok = station_port && outpost_port && outpost_turf && endpoint && station_dock_turf
	if(ok)
		ensure_outpost_dock()
	return ok

/// Gives this unit a recharge dock at the outpost, so charging no longer costs a shuttle
/// round trip. The station dock built at spawn stays as the fallback.
/datum/npc_borg_job/miner/proc/ensure_outpost_dock()
	if(!outpost_z || !outpost_turf || !body)
		return
	if(body.npc_dock && body.npc_dock.z == outpost_z)
		return
	var/turf/near = endpoint_turf || outpost_turf
	// Reuse a dock another unit does not own; two units never share one station.
	var/obj/machinery/recharge_station/npc_dock/reuse = null
	for(var/obj/machinery/recharge_station/npc_dock/D in npc_docks)
		if(D.gcDestroyed || D.z != outpost_z || get_dist(D, near) > NPC_OUTPOST_DOCK_RADIUS)
			continue
		var/owned = FALSE
		if(SSnpc_units)
			for(var/datum/npc_borg_brain/B in SSnpc_units.units)
				if(B.body && B.body != body && B.body.npc_dock == D)
					owned = TRUE
					break
		if(owned)
			continue
		reuse = D
		break
	if(!reuse)
		// The dock is built beside the line: start the reachability search at the line input, so
		// the route checked is the one the unit will actually walk from the floor.
		var/turf/reach_from = (endpoint_turf && npc_standable_near(endpoint_turf)) || outpost_turf
		var/list/avoid = list()
		if(outpost_dock_turf)
			avoid.Add(outpost_dock_turf)
		if(endpoint_turf)
			avoid.Add(endpoint_turf)
			for(var/turf/T in range(1, endpoint_turf))
				avoid.Add(T)
		var/turf/spot = reach_from ? npc_find_outpost_dock_spot(body, near, avoid, reach_from) : null
		if(spot)
			reuse = npc_build_dock(spot)
	if(!reuse)
		warn_once("no_outpost_dock", "found no free outpost tile for a recharge dock; keeping the station dock.")
		return
	body.npc_dock = reuse

/datum/npc_borg_job/miner/deploy_check(var/turf/T)
	if(!T)
		return "no spawn turf"
	var/datum/shuttle/mining/S = mining_shuttle
	if(!S)
		return "no mining shuttle on this map"
	if(!find_ports())
		return "no station-side mining docking port on this map"
	if(T.z != station_z)
		return "unit must deploy on the station z-level ([station_z]); this turf is z[T.z]"
	var/turf/outpost_floor = npc_find_walkable_turf_in_areas(npc_outpost_areas(), outpost_z)
	if(!outpost_floor)
		return "no walkable outpost floor on this map"
	var/obj/machinery/mineral/unloading_machine/line = npc_find_processing_endpoint(outpost_z, outpost_floor)
	if(!line)
		return "no ore processing line (unloading machine next to a processor) on this map"
	// A box reaches the line by being walked onto its input and out the other side: the
	// input needs two free sides. A sealed input is refused here, not after a full dig.
	if(!npc_line_stage_turf(line))
		return "the processing line's input cannot be reached by a pulled ore box"
	if(!npc_find_ore_box_near(outpost_floor, outpost_z))
		return "no ore box on the outpost z-level"
	if(!npc_turf_near_port(station_port))
		return "no walkable turf beside the station mining dock"
	return null

/*
	States.
*/

/datum/npc_borg_job/miner/proc/st_resolve()
	set_state(resolve() ? MINER_STATE_GEAR : MINER_STATE_STANDBY)

/datum/npc_borg_job/miner/proc/st_gear()
	if(!bag() || !drill())
		brain.actor.fail("the supply module is missing its drill or ore satchel")
		brain.halt("the supply module is missing its drill or ore satchel")
		return
	if(!ensure_gear())
		return // a module lock or too little charge: the modules cannot be held yet, so wait for it
	set_state(MINER_STATE_TO_OUTPOST)

/datum/npc_borg_job/miner/proc/st_to_outpost()
	if(!ride(TRUE))
		return
	brain.actor.api_release()
	set_state(MINER_STATE_GET_BOX)

/datum/npc_borg_job/miner/proc/st_get_box()
	if(body.z != outpost_z)
		set_state(MINER_STATE_TO_OUTPOST)
		return
	if(!ore_box || ore_box.gcDestroyed)
		ore_box = npc_find_ore_box_near(outpost_turf, outpost_z, brain)
		if(!ore_box)
			warn_once("nobox", "found no free ore box on the outpost z-level; standing by.")
			set_state(MINER_STATE_STANDBY)
			return
		npc_claim_box(ore_box, brain)
	if(body.pulling == ore_box)
		// A box on the unit's own tile is not beside it: step off and take hold again.
		if(get_turf(ore_box) == get_turf(body))
			brain.actor.api_release()
			step_aside()
			return
		box_parked = FALSE
		brain.actor.tow_released_on_walk = FALSE
		if(load_amount() >= NPC_BOX_FULL_AMOUNT)
			haul_box_turf = null
			haul_stall = 0
			set_state(MINER_STATE_HAUL)
		else
			set_state(MINER_STATE_MINE)
		return
	// The box is diagonal across two rock corners (a dug tunnel): dig one corner open,
	// the way a player clears it, instead of walking off and leaving the box.
	if(!npc_in_reach(body, ore_box) && get_dist(body, ore_box) == 1)
		var/bdir = get_dir(body, ore_box)
		if(bdir & (bdir - 1))
			for(var/turf/unsimulated/mineral/M in list(get_step(body, bdir & (NORTH|SOUTH)), get_step(body, bdir & (EAST|WEST))))
				if(face_ok(M))
					brain.actor.api_dig(M)
					return
	if(!npc_in_reach(body, ore_box))
		// A stand tile at the box is what the walk needs; if the box's stand goal was abandoned
		// or the walk to it has no route, the box is unreachable: give it up exactly like a
		// failed pull (a movable blocker, NPC_FAIL_BLOCKED, is only a wait).
		var/turf/stand = npc_nearest_standable(get_turf(ore_box), body)
		if(stand && brain.actor.goal_abandoned(stand))
			give_up_box("noreach")
			return
		if(!brain.actor.api_walk_beside(ore_box, NPC_ROUTE_WORK) && brain.actor.last_walk_result == NPC_WALK_FAILED && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
			give_up_box("noreach")
		return
	if(brain.actor.api_pull(ore_box))
		pull_failures = 0
		box_parked = FALSE
		brain.actor.tow_released_on_walk = FALSE
		if(load_amount() >= NPC_BOX_FULL_AMOUNT)
			haul_box_turf = null
			haul_stall = 0
			set_state(MINER_STATE_HAUL)
		else
			set_state(MINER_STATE_MINE)
		return
	// A box that cannot be taken hold of (anchored, say) is given up for another.
	if(++pull_failures >= NPC_PULL_FAIL_LIMIT)
		give_up_box("nopull")

/// Gives up the claimed box for another: release the claim, remember the box and its stand tile as
/// dead ends, and let the next think pick a different box.
/datum/npc_borg_job/miner/proc/give_up_box(var/reason_key)
	if(!ore_box)
		return
	pull_failures = 0
	haul_reparks = 0
	haul_reparking = FALSE
	warn_once(reason_key, "cannot reach or take hold of the ore box at ([ore_box.x],[ore_box.y]); trying another.")
	var/turf/stand = npc_nearest_standable(get_turf(ore_box), body)
	if(stand)
		brain.memory.note_unreachable(stand)
	brain.memory.note_unreachable(ore_box)
	npc_release_box(ore_box, brain)
	ore_box = null
	box_parked = FALSE

/// A free neighbouring tile, so a box that ended up on the unit's tile is left behind.
/datum/npc_borg_job/miner/proc/step_aside()
	for(var/dir in cardinal)
		var/turf/N = get_step(body, dir)
		if(npc_turf_free(N) && brain.actor.api_step(N))
			return TRUE
	return FALSE

/// Leaves the towed box on open ground, never on a chokepoint such as a one-tile passage or the
/// outpost mouth. TRUE once released. Otherwise the unit is moving the box toward open ground: a
/// towed box lands on the tile the unit leaves (living.dm:710-745), so from an open tile the unit
/// steps aside to drop it there.
/datum/npc_borg_job/miner/proc/park_box()
	if(!ore_box || body.pulling != ore_box)
		return FALSE
	var/turf/box_turf = get_turf(ore_box)
	var/turf/here = get_turf(body)
	// Release rule (npc_can_release_box): a belt never holds the box, the unit must keep a way out
	// that is not the box's tile, and the box must not seal a passage. Deliberately looser than
	// the entry rule (npc_open_ground): a box already beside a machine and a window stays put.
	if(npc_can_release_box(body, here, box_turf))
		brain.actor.api_release()
		box_parked = TRUE
		return TRUE
	// The box follows onto `here`: step aside where the same release rule holds for the new tile.
	for(var/dir in cardinal)
		var/turf/N = get_step(here, dir)
		if(!N || N == box_turf || !npc_can_step(body, here, N, body))
			continue
		if(!npc_can_release_box(body, N, here))
			continue
		brain.actor.api_step(N)
		return FALSE
	var/turf/spot = npc_nearest_open_ground(body, here, box_turf)
	if(!spot)
		warn_once("no_open_ground", "found no open ground to leave its box on; keeps towing it.")
		brain.actor.tow_needs_parking = FALSE
		brain.actor.park_before_narrow = FALSE
		return FALSE
	brain.set_intent(new /datum/npc_intent("park", spot, "take the box back to open ground"))
	brain.actor.api_walk_to(spot, TRUE, TRUE, NPC_ROUTE_HAUL)
	return FALSE

/datum/npc_borg_job/miner/proc/st_mine()
	if(brain.actor.tow_released_on_walk)
		brain.actor.tow_released_on_walk = FALSE
		box_parked = TRUE
	if(brain.actor.tow_needs_parking)
		if(park_box() || body.pulling != ore_box)
			brain.actor.tow_needs_parking = FALSE
		return
	if(body.z != outpost_z)
		set_state(MINER_STATE_TO_OUTPOST)
		return
	if(!drill() || !bag())
		set_state(MINER_STATE_GEAR)
		return
	// The game strips the modules at low charge or on a tip, and an empty-hand click at the line
	// deselects the drill: hold both again (the module key), and wait when that is refused.
	if(!ensure_gear())
		return
	if(!box_parked && !box_in_tow())
		set_state(MINER_STATE_GET_BOX)
		return
	if(box_parked)
		if(npc_satchel_full(bag()) || load_amount() >= NPC_BOX_FULL_AMOUNT)
			set_state(MINER_STATE_DUMP)
			return
	else if(load_amount() >= NPC_BOX_FULL_AMOUNT)
		haul_box_turf = null
		haul_stall = 0
		set_state(MINER_STATE_HAUL)
		return
	if(resume_turf)
		if(resume_turf.z != body.z || get_dist(body, resume_turf) <= NPC_RESUME_RADIUS)
			resume_turf = null
		else
			brain.set_intent(new /datum/npc_intent("resume", resume_turf, "back to where it was mining"))
			var/turf/stand = npc_standable_near(resume_turf) || resume_turf
			if(!brain.actor.api_walk_to(stand, TRUE, TRUE, NPC_ROUTE_WORK) && brain.actor.last_walk_result == NPC_WALK_FAILED && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
				resume_turf = null
			return
	var/turf/unsimulated/mineral/face = pick_face()
	if(!face)
		explore()
		return
	if(!npc_in_reach(body, face))
		brain.actor.api_walk_beside(face, NPC_ROUTE_WORK)
		return
	// Entering a one-tile passage: park the box on open ground (a player leaves it at the
	// tunnel mouth, never on the mouth itself); the satchel carries the ore until the dump.
	if(!box_parked && body.pulling == ore_box && !npc_open_ground(face))
		if(!park_box())
			return
	npc_claim_box(face, brain)
	work_turf = face
	brain.set_intent(new /datum/npc_intent("mine", face, "mine rock at ([face.x],[face.y])"))
	brain.actor.api_dig(face)

/// Walks back to the parked box, empties the satchel into it the way a player clicks the box
/// with the satchel, and hauls once the box holds a full load.
/datum/npc_borg_job/miner/proc/st_dump()
	if(body.z != outpost_z)
		set_state(MINER_STATE_TO_OUTPOST)
		return
	if(!ore_box || ore_box.gcDestroyed)
		box_parked = FALSE
		set_state(MINER_STATE_GET_BOX)
		return
	if(!npc_in_reach(body, ore_box))
		// A box that cannot be reached, even by digging through rock, is given up once: retrying
		// the same dead end forever is what starved the dump loop.
		if(!brain.actor.api_walk_beside(ore_box, NPC_ROUTE_WORK) && brain.actor.last_walk_result == NPC_WALK_FAILED && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
		{
			give_up_box("noreach")
			set_state(MINER_STATE_GET_BOX)
		}
		return
	// A box on a running conveyor is not steady: it slides off mid-dump. Take it off the belt
	// first, then dump into it where it stops.
	if(npc_turf_moves_objects(get_turf(ore_box)))
		if(body.pulling != ore_box)
			if(!brain.actor.api_pull(ore_box))
				brain.actor.api_walk_beside(ore_box, NPC_ROUTE_WORK)
			return
		park_box()
		return
	if(satchel_amount() > 0)
		brain.actor.api_use_with(bag(), ore_box)
		return
	if(box_amount() >= NPC_BOX_FULL_AMOUNT)
		set_state(MINER_STATE_GET_BOX)
		return
	if(!box_near_work())
		return
	set_state(MINER_STATE_MINE)

/// Where the unit works: the point it resumes to after a charge, else the face it dug last.
/datum/npc_borg_job/miner/proc/work_point()
	return resume_turf ? resume_turf : work_turf

/// Walking tiles from `from` to the tile beside the work point, null when the walk cannot get there.
/datum/npc_borg_job/miner/proc/walk_len_to_work(var/turf/from, var/turf/work)
	var/turf/stand = npc_standable_near(work)
	if(!stand || !from)
		return null
	var/list/route = npc_find_path(body, stand, NPC_PATH_NODE_LIMIT, null, FALSE, null, from)
	return isnull(route) ? null : length(route)

/// DUMP, once the satchel is emptied: the box belongs near the work (RC2, I9). When the work is farther
/// than NPC_WORK_RADIUS_FROM_BOX of walking from the box, the box is towed to the open ground nearest the
/// work (the tunnel mouth) and left there, once per dump. MINE never fetches it, so a tunnel deeper than
/// the radius is one re-park and not a fetch loop. TRUE when the box is where it should stay.
/datum/npc_borg_job/miner/proc/box_near_work()
	var/turf/work = work_point()
	if(box_repark_done || !work || work.z != body.z || !ore_box || ore_box.gcDestroyed)
		return TRUE
	var/turf/box_turf = get_turf(ore_box)
	if(!repark_spot)
		var/box_len = walk_len_to_work(box_turf, work)
		var/turf/stand = npc_standable_near(work)
		if(!stand || (!isnull(box_len) && box_len <= NPC_WORK_RADIUS_FROM_BOX))
			box_repark_done = TRUE
			return TRUE
		var/turf/spot = npc_nearest_open_ground(body, stand, box_turf)
		var/spot_len = spot ? walk_len_to_work(spot, work) : null
		// Moving the box must bring it nearer the work and be more than a step, or it stays: no tow for nothing.
		if(isnull(spot_len) || get_dist(spot, box_turf) <= 1 || (!isnull(box_len) && spot_len >= box_len))
			box_repark_done = TRUE
			return TRUE
		repark_spot = spot
	if(++repark_thinks > NPC_REPARK_THINKS)
		warn_once("repark", "could not tow its ore box to the open ground nearest the work; leaves it where it is.")
		box_repark_done = TRUE
		return TRUE
	if(body.pulling != ore_box)
		if(!brain.actor.api_pull(ore_box))
			brain.actor.api_walk_beside(ore_box, NPC_ROUTE_WORK)
		return FALSE
	if(get_turf(body) != repark_spot)
		brain.set_intent(new /datum/npc_intent("park", repark_spot, "take the box to the open ground nearest the work"))
		brain.actor.api_walk_to(repark_spot, TRUE, TRUE, NPC_ROUTE_HAUL)
		return FALSE
	if(park_box())
		box_repark_done = TRUE
		return TRUE
	return FALSE

/// The box stands on the line's input tile.
/datum/npc_borg_job/miner/proc/box_on_input()
	return ore_box && endpoint_turf && get_turf(ore_box) == endpoint_turf

/// The box is held, beside the unit and not on its tile.
/datum/npc_borg_job/miner/proc/box_in_tow()
	if(!ore_box || ore_box.gcDestroyed || body.pulling != ore_box)
		return FALSE
	return get_turf(ore_box) != get_turf(body) && npc_in_reach(body, ore_box)

/// Called by the dig coroutine the moment a dig ends. A finished dig is followed at once
/// by the move that collects its ore, so no think is wasted between faces.
/datum/npc_borg_job/miner/dig_ended(var/turf/rock, var/ok, var/turf/now, var/travel = FALSE)
	if(stopped())
		return
	if(!ok)
		var/turf/unsimulated/mineral/M = now
		if(istype(M) && M.busy)
			return // someone else is digging it
		// A stun or a drill cooldown: try another face first (mine_turfs.dm:394 clears busy).
		dig_fails[rock] = (dig_fails[rock] || 0) + 1
		dig_skip[rock] = world.time + NPC_DIG_SKIP_TIME
		if(dig_fails[rock] >= NPC_DIG_RETRIES)
			brain.memory.note_unreachable(rock)
		return
	dig_fails -= rock
	dig_skip -= rock
	// A travel dig opens the way and nothing else: the ore it frees is not collected (mining digs are).
	if(travel)
		return
	brain.clear_intent()
	collect_from(now)

/// Gets the ore of a cleared tile. A tile that is on the way is stepped onto: the walk-over
/// collects the ore and the box trails into the unit's old tile. Ore on a flank the unit
/// will not step onto is gathered with the satchel instead.
/datum/npc_borg_job/miner/proc/collect_from(var/turf/cleared)
	if(!cleared || !npc_in_reach(body, cleared))
		return
	var/obj/item/weapon/storage/bag/ore/auto/B = bag()
	var/has_ore = (locate(/obj/item/stack/ore) in cleared) ? TRUE : FALSE
	if(has_ore && B && adjacent_ore_face())
		brain.actor.api_use_with(B, cleared)
		return
	var/turf/target = scan_aim()
	if(has_ore || !target || get_dist(cleared, target) < get_dist(body, target))
		brain.actor.api_step(cleared)

/// Ore units waiting in the satchel and in the box.
/datum/npc_borg_job/miner/proc/load_amount()
	return satchel_amount() + box_amount()

/// A rock face the unit may dig: not busy, not remembered as a dead end, not another unit's,
/// not gibtonite (it refuses the drill), not the rock that seals the outpost, reachable.
/datum/npc_borg_job/miner/proc/face_ok(var/turf/unsimulated/mineral/M)
	if(M.busy || brain.memory.is_blacklisted(M) || dig_skip[M] > world.time)
		return FALSE
	if(SSnpc_units && SSnpc_units.dispatcher && SSnpc_units.dispatcher.taken(M, brain))
		return FALSE
	if(istype(M, /turf/unsimulated/mineral/gibtonite))
		brain.memory.note_unreachable(M)
		return FALSE
	if(npc_rock_seals_outpost(M))
		return FALSE
	return npc_standable_near(M) ? TRUE : FALSE

/// An ore-bearing face next to the unit, if any.
/datum/npc_borg_job/miner/proc/adjacent_ore_face()
	for(var/turf/unsimulated/mineral/M in range(1, body))
		if(M.GetScanState() && npc_in_reach(body, M) && face_ok(M))
			return M
	return null

/// The nearest vein the unit has seen, kept for a while: the tunnel aim. Only ore that was in view counts, the
/// way a player knows of a vein: the ore overlay is drawn on the face, and rock hides what is behind it.
/datum/npc_borg_job/miner/proc/scan_aim()
	var/stale = isnull(aim_time) || world.time - aim_time > NPC_ROCK_CACHE_TICKS
	var/turf/unsimulated/mineral/aim_rock = istype(aim, /turf/unsimulated/mineral) ? aim : null
	if(stale || (aim && (!aim_rock || aim_rock.gcDestroyed || !aim_rock.GetScanState())))
		aim = null
		aim_time = world.time // an empty result is cached too: no ore seen means no rescan every think
		var/best = 0
		for(var/turf/unsimulated/mineral/M in ore_seen.Copy())
			if(M.gcDestroyed || !M.GetScanState() || world.time - ore_seen[M] > NPC_ORE_MEMORY_DS)
				ore_seen -= M
				continue
			var/d = get_dist(body, M)
			if(!aim || d < best)
				aim = M
				best = d
	return aim

/// Remembers a vein that is in view.
/datum/npc_borg_job/miner/proc/note_ore_seen(var/turf/unsimulated/mineral/M)
	ore_seen -= M
	ore_seen[M] = world.time
	if(length(ore_seen) > NPC_ORE_MEMORY_MAX)
		ore_seen.Cut(1, 2)

/// Cardinal unmined mineral neighbours of a rock face: digging a solid face exposes more new rock
/// (and veins) than shaving an isolated pillar.
/datum/npc_borg_job/miner/proc/mineral_neighbours(var/turf/T)
	. = 0
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(istype(N, /turf/unsimulated/mineral) && N.density)
			.++

/// The face to dig next. An ore face beside the unit wins; then the nearest visible ore
/// face; with ore only far away, the visible face that leads toward it (a tunnel); with no
/// ore known, the nearest solid face into unmined rock. Plain faces are ranked across the
/// whole viewport before calling `face_ok()`, so viewport scan order never biases the unit
/// toward one corner.
/datum/npc_borg_job/miner/proc/pick_face()
	var/list/veins = list()
	var/list/plain = list()
	var/list/plain_scores = list()
	var/turf/target = scan_aim()
	// One pass over what is in view: every vein is seen and remembered (the overlay is on the face),
	// and plain faces keep the best NPC_ROCK_FACES_PER_THINK candidates by distance / rock depth.
	for(var/turf/unsimulated/mineral/M in view(NPC_VIEW_RANGE, body))
		if(M.GetScanState())
			if(!istype(M, /turf/unsimulated/mineral/gibtonite))
				note_ore_seen(M)
				veins.Add(M)
		else
			var/d = get_dist(body, M)
			var/score = target ? (get_dist(M, target) * NPC_PLAIN_FACE_DIST_WEIGHT + d) : (d * NPC_PLAIN_FACE_DIST_WEIGHT - mineral_neighbours(M))
			var/pos = length(plain) + 1
			while(pos > 1 && plain_scores[pos - 1] > score)
				pos--
			if(pos > NPC_ROCK_FACES_PER_THINK)
				continue
			plain.Insert(pos, M)
			plain_scores.Insert(pos, score)
			if(length(plain) > NPC_ROCK_FACES_PER_THINK)
				plain.len = NPC_ROCK_FACES_PER_THINK
				plain_scores.len = NPC_ROCK_FACES_PER_THINK
	// The nearest vein that can be reached is taken, nearest first.
	var/looked = 0
	while(length(veins) && ++looked <= NPC_ROCK_FACES_PER_THINK)
		var/turf/unsimulated/mineral/closest = veins[1]
		for(var/turf/unsimulated/mineral/V in veins)
			if(get_dist(body, V) < get_dist(body, closest))
				closest = V
		veins -= closest
		if(face_ok(closest))
			exhausted_retries = 0
			return closest
	for(var/turf/unsimulated/mineral/M in plain)
		if(face_ok(M))
			exhausted_retries = 0
			return M
	return null

/// No face in view: leave the outpost, or walk to the nearest reachable rock; with none
/// left, the area is mined out.
/datum/npc_borg_job/miner/proc/explore()
	if(npc_turf_in_outpost(get_turf(body)))
		var/turf/outside = npc_find_asteroid_exit(outpost_turf, NPC_ASTEROID_RADIUS)
		if(!outside)
			brain.actor.fail("no asteroid exit reachable from the outpost")
			return
		brain.set_intent(new /datum/npc_intent("explore", outside, "walk out to the asteroid"))
		brain.actor.api_walk_to(outside, TRUE, TRUE, NPC_ROUTE_WALK)
		return
	if(exhausted_retry_at && world.time < exhausted_retry_at)
		return
	exhausted_retry_at = 0
	var/had_candidates = FALSE
	if(!istype(explore_face, /turf/unsimulated/mineral) || explore_face.gcDestroyed || world.time - explore_time > NPC_ROCK_CACHE_TICKS)
		// The nearest faces are scanned once and kept for a while: a face that cannot be reached is dropped from
		// that list, not answered by another scan of the whole radius.
		if(!length(explore_faces) || world.time - explore_scan_time > NPC_ROCK_CACHE_TICKS)
			face_scans++
			explore_faces = npc_find_rock_faces_near(get_turf(body), NPC_ROCK_SCAN_RADIUS, brain.memory, NPC_EXPLORE_FACE_LIST)
			explore_scan_time = world.time
		had_candidates = length(explore_faces) > 0
		explore_face = null
		explore_time = world.time
		while(length(explore_faces) && !explore_face)
			var/turf/unsimulated/mineral/candidate = explore_faces[1]
			explore_faces.Cut(1, 2)
			if(!istype(candidate) || candidate.gcDestroyed || candidate.busy || brain.memory.is_blacklisted(candidate))
				continue
			// Another unit may have claimed it since the scan.
			if(SSnpc_units && SSnpc_units.dispatcher && SSnpc_units.dispatcher.taken(candidate, brain))
				continue
			// A face whose stand tile lies outside the area the unit has seen it can walk (and beyond a short dig
			// of it) is a dead end already: remember it and take the next, not a search per face.
			var/turf/reach_stand = npc_standable_near(candidate)
			if(!reach_stand || brain.actor.goal_abandoned(reach_stand) || !brain.actor.goal_reachable(reach_stand, TRUE))
			{
				brain.memory.note_unreachable(candidate)
				continue
			}
			explore_face = candidate
	if(!explore_face)
		// If rock still existed in range and every candidate was filtered out (claimed, temporarily
		// abandoned, or behind a transient blocker), confirm with a fresh scan before permanently halting.
		if(had_candidates && exhausted_retries < NPC_EXHAUSTED_RETRIES)
			exhausted_retries++
			exhausted_retry_at = world.time + NPC_EXHAUSTED_RETRY_DS
			explore_faces = list()
			explore_scan_time = 0
			if(SSnpc_units && SSnpc_units.dispatcher)
				SSnpc_units.dispatcher.forget_component_at(get_turf(body))
			return
		exhausted()
		return
	exhausted_retries = 0
	var/turf/stand = npc_standable_near(explore_face)
	brain.set_intent(new /datum/npc_intent("explore", explore_face, "head for rock"))
	if(!stand || (!brain.actor.api_walk_to(stand, TRUE, TRUE, NPC_ROUTE_WORK) && brain.actor.last_walk_result == NPC_WALK_FAILED && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE))
		brain.memory.note_unreachable(explore_face) // a face that cannot be walked to is a dead end
		explore_face = null

/// Nothing reachable to dig: deliver what is loaded, then stand by at the station.
/datum/npc_borg_job/miner/proc/exhausted()
	if(!area_exhausted)
		area_exhausted = TRUE
		warn_once("exhausted", "found no reachable rock near the outpost; returning to stand by.")
	if(load_amount() > 0)
		haul_box_turf = null
		haul_stall = 0
		set_state(MINER_STATE_HAUL)
		return
	set_state(MINER_STATE_STANDBY)

/// TRUE when this unit holds the shared line input claim.
/datum/npc_borg_job/miner/proc/holds_line_claim()
	return input_claim && input_claim == endpoint_turf

/// Takes (or renews) the claim on the line input. FALSE while another unit holds it.
/datum/npc_borg_job/miner/proc/take_line_claim()
	var/turf/input = endpoint_turf
	if(!input || !SSnpc_units || !SSnpc_units.dispatcher)
		return FALSE
	if(!SSnpc_units.dispatcher.claim(input, brain, NPC_LINE_CLAIM_STALE))
		return FALSE
	input_claim = input
	return TRUE

/// Releases the line input claim, if any. Idempotent.
/datum/npc_borg_job/miner/proc/drop_line_claim()
	if(input_claim && SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.release(input_claim, brain)
	input_claim = null
	line_wait_since = 0
	line_wait_until = 0

/// The tiles from which the input is entered: the input plus its nearest NPC_LINE_APPROACH_TILES
/// walkable tiles, by a breadth-first walk over the unit's own crossing rules. Cached per input.
/datum/npc_borg_job/miner/proc/line_approach_tiles()
	var/turf/input = endpoint_turf
	if(!input || !body)
		return list()
	if(line_approach_input == input && line_approach_cache)
		return line_approach_cache
	var/list/out = list(input)
	var/list/queue = list(input)
	var/list/seen = list(input)
	seen[input] = TRUE
	var/i = 1
	while(i <= length(queue) && length(out) <= NPC_LINE_APPROACH_TILES)
		var/turf/cur = queue[i++]
		for(var/dir in cardinal)
			var/turf/N = get_step(cur, dir)
			if(!N || seen[N])
				continue
			if(!npc_can_step(body, cur, N, body) && !((locate(/obj/structure/ore_box) in N) && npc_turf_static_walkable(N)))
				continue
			seen[N] = TRUE
			queue.Add(N)
			out.Add(N)
			if(length(out) > NPC_LINE_APPROACH_TILES)
				break
	line_approach_input = input
	line_approach_cache = out
	return out

/// Walks the unit out of the input approach, preferring a tile the release rule accepts so its box
/// does not end up blocking the corridor.
/datum/npc_borg_job/miner/proc/leave_line_approach()
	var/turf/here = get_turf(body)
	if(!here)
		return
	var/list/approach = endpoint_turf ? line_approach_tiles() : line_approach_cache
	if(!length(approach))
		return
	var/turf/fallback = null
	var/list/seen = list(here)
	seen[here] = TRUE
	var/list/queue = list(here)
	var/i = 1
	while(i <= length(queue) && i <= NPC_LINE_LEAVE_NODES)
		var/turf/cur = queue[i++]
		for(var/dir in cardinal)
			var/turf/N = get_step(cur, dir)
			if(!N || seen[N] || !npc_can_step(body, cur, N, body))
				continue
			seen[N] = TRUE
			if(N in approach)
				queue.Add(N)
				continue
			if(!ore_box || npc_can_release_box(body, N, get_turf(ore_box)))
				brain.actor.api_walk_to(N, TRUE, TRUE, NPC_ROUTE_LINE)
				return
			if(!fallback)
				fallback = N
	if(fallback)
		brain.actor.api_walk_to(fallback, TRUE, TRUE, NPC_ROUTE_LINE)

/// Sets the diagnostic intent and the retry/timeout clocks while another unit holds the input.
/datum/npc_borg_job/miner/proc/line_wait(var/turf/input)
	if(!line_wait_since)
		line_wait_since = world.time
	if(world.time >= line_wait_since + NPC_LINE_CLAIM_TIMEOUT)
		line_wait_since = 0
		line_wait_until = 0
		mark_line_bad("the line input stayed claimed")
		return
	if(world.time < line_wait_until)
		return
	line_wait_until = world.time + NPC_LINE_CLAIM_RETRY
	var/datum/holder = SSnpc_units && SSnpc_units.dispatcher ? SSnpc_units.dispatcher.claim_holder(input) : null
	var/mob/holder_body = holder ? holder:body : null
	var/holder_name = holder_body ? holder_body.name : "another unit"
	brain.set_intent(new /datum/npc_intent("line", input, "waiting for the line input (held by [holder_name])"))

/// TRUE when this unit may use the line input now: it holds the claim or takes it. A unit that
/// loses the race waits outside the approach (backing out if it is already inside) without
/// abandoning the goal.
/datum/npc_borg_job/miner/proc/line_claim_allows()
	var/turf/input = endpoint_turf
	if(!input)
		return TRUE
	if(holds_line_claim())
		take_line_claim() // renew the lease
		return TRUE
	// Free: take it wherever we are (a lone unit may already stand at the input).
	if(take_line_claim())
	{
		line_wait_since = 0
		return TRUE
	}
	// Held by another unit: keep the box out of the approach, at the nearest tile outside it.
	var/turf/here = get_turf(body)
	if(here && (here in line_approach_tiles()))
		leave_line_approach()
	line_wait(input)
	return FALSE

/datum/npc_borg_job/miner/proc/st_haul()
	if(body.z != outpost_z)
		set_state(MINER_STATE_TO_OUTPOST)
		return
	if(!endpoint || endpoint.gcDestroyed || !endpoint_turf)
		resolved = FALSE // the line is gone: look for another
		set_state(MINER_STATE_RESOLVE)
		return
	// One unit at a time at a shared input: claim it before the box enters the approach.
	if(!line_claim_allows())
		return
	// Another unit's box on the input blocks ours: wait outside the approach for it to leave.
	var/obj/structure/ore_box/line_box = locate(/obj/structure/ore_box) in endpoint_turf
	if(line_box && line_box != ore_box)
		var/turf/wait_here = get_turf(body)
		if(wait_here && (wait_here in line_approach_tiles()))
			leave_line_approach()
		if(++busy_waits >= NPC_LINE_BUSY_WAITS)
			mark_line_bad("the line input stayed occupied")
		return
	busy_waits = 0
	if(!ore_box || ore_box.gcDestroyed)
		set_state(MINER_STATE_GET_BOX)
		return
	// A box that ended up under the unit (e.g. pushed in an airlock) must be stepped off first.
	if(get_turf(ore_box) == get_turf(body))
		brain.actor.api_release()
		step_aside()
		return
	if(haul_reparking)
	{
		haul_repark_step()
		return
	}
	if(box_on_input())
		set_state(MINER_STATE_DELIVER)
		return
	if(!box_in_tow() && get_dist(ore_box, endpoint_turf) > 1)
		set_state(MINER_STATE_GET_BOX)
		return
	// Progress is the box moving: the route can bend away from the input (around the
	// outpost hull), so the straight-line distance is no measure of it.
	var/turf/box_turf = get_turf(ore_box)
	if(box_turf != haul_box_turf)
		haul_box_turf = box_turf
		haul_stall = 0
	// A route still waiting in the path queue is not a stall: the box cannot move yet.
	else if(!(SSnpc_units && SSnpc_units.has_pending_path(brain.actor)) && ++haul_stall > NPC_HAUL_STALL_TICKS)
		haul_failed("the ore box stopped making progress")
		return
	haul_step()

/// One move of the haul. The unit walks onto the input and out the other side; the box
/// trails one tile behind and ends on the input (`living.dm:710-745`). A box left beside the
/// input is dragged on, which needs the destination `Adjacent` (`drag_drop.dm:80`).
/datum/npc_borg_job/miner/proc/haul_step()
	var/turf/here = get_turf(body)
	if(here == endpoint_turf)
		var/turf/exit = npc_input_exit_turf(endpoint_turf)
		if(!exit)
			// Check whether a movable (another unit or a loose box) blocks the only exit so
			// maybe_yield() receives the block signal instead of condemning the line.
			var/turf/blocked_tile = null
			var/atom/blocker = null
			for(var/dir in cardinal)
				var/turf/N = get_step(endpoint_turf, dir)
				if(!npc_turf_static_free(N))
					continue
				for(var/mob/living/M in N)
					if(M != body && M.density)
						blocked_tile = N
						blocker = M
						break
				if(blocker)
					break
				for(var/atom/movable/AM in N)
					if(AM != ore_box && AM.density && !AM.anchored)
						blocked_tile = N
						blocker = AM
						break
				if(blocker)
					break
			if(blocker)
				brain.actor.mover_block_time = world.time
				brain.actor.mover_block_turf = blocked_tile
				brain.actor.fail("waiting for \the [blocker] at ([blocked_tile.x],[blocked_tile.y],[blocked_tile.z]) to move", NPC_FAIL_BLOCKED)
				return
			haul_failed("the unit cannot leave the line input")
			return
		if(!brain.actor.api_step(exit))
			haul_failed("the unit cannot leave the line input")
		return
	if(get_dist(ore_box, endpoint_turf) == 1 && (get_dir(ore_box, endpoint_turf) in cardinal) && npc_in_reach(body, ore_box) && body.Adjacent(endpoint_turf))
		// The box lands on the input, never on the unit's own tile: a unit standing on the input
		// stepped off above, so the drag cannot pull the box under it.
		if(!brain.actor.api_pull(ore_box) || brain.actor.api_drag(ore_box, endpoint_turf))
			return
	if(!brain.actor.api_walk_to(endpoint_turf, TRUE, TRUE, NPC_ROUTE_HAUL) && brain.actor.last_walk_result == NPC_WALK_FAILED && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
		haul_no_route()

/// The haul has no walking route to the line, definitively. A transient movable blocker (another
/// unit or loose box in a doorway) is a wait, never a reason to abandon a full box in the hallway.
/// Otherwise the box is taken to open ground on the unit's side and the haul retried once with a
/// fresh search; if that finds no route either, the box is given up.
/datum/npc_borg_job/miner/proc/haul_no_route()
	if(!ore_box || ore_box.gcDestroyed)
		return
	if(brain.actor.last_queue_blocked_by_movable || world.time - brain.actor.mover_block_time <= NPC_MOVER_BLOCK_MEMORY)
		return
	reparks++
	if(haul_reparks >= NPC_HAUL_REPARK_LIMIT)
		log_game("[NPC_TRACE_PREFIX] repark: unit=[body.name] gives up the box at ([ore_box ? ore_box.x : 0],[ore_box ? ore_box.y : 0]): still no route to the line")
		warn_once("haul_blocked", "cannot get its ore box to the line even after leaving it on open ground; gives that box up.")
		haul_reparks = 0
		haul_reparking = FALSE
		brain.actor.api_release()
		give_up_box("haulblock")
		set_state(MINER_STATE_GET_BOX)
		return
	haul_reparks++
	haul_reparking = TRUE
	haul_repark_thinks = 0
	log_game("[NPC_TRACE_PREFIX] repark: unit=[body.name] re-parks the box at ([ore_box.x],[ore_box.y]): no route to the line")

/// One think of the haul's re-park: take hold of the box, leave it on open ground (park_box),
/// clear stale queue backoffs so the retry actually searches again, then fetch it again.
/datum/npc_borg_job/miner/proc/haul_repark_step()
	if(++haul_repark_thinks > NPC_REPARK_THINKS)
		haul_reparking = FALSE // the next haul finds no route again and gives the box up
		brain.actor.forget_abandoned(endpoint_turf)
		brain.actor.forget_plans()
		return
	if(body.pulling != ore_box)
		if(!brain.actor.api_pull(ore_box))
			brain.actor.api_walk_beside(ore_box, NPC_ROUTE_WORK)
		return
	if(park_box())
		haul_reparking = FALSE
		brain.actor.forget_abandoned(endpoint_turf)
		brain.actor.forget_plans()
		set_state(MINER_STATE_GET_BOX)

/// A failed haul. At the cap the line is marked bad for this unit and mining resumes with
/// the box kept.
/datum/npc_borg_job/miner/proc/haul_failed(var/message)
	haul_stall = 0
	haul_box_turf = null
	brain.actor.fail(message)
	// A unit or a loose box in the way is a wait: the line is no worse for it.
	if(world.time - brain.actor.mover_block_time <= NPC_MOVER_BLOCK_MEMORY)
		return
	if(++haul_failures >= NPC_PULL_FAIL_LIMIT)
		mark_line_bad(message)

/// Marks the line bad for this unit, tells admins once, and resumes mining while `resolve()`
/// looks for another.
/datum/npc_borg_job/miner/proc/mark_line_bad(var/reason)
	if(endpoint && SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.mark_endpoint_bad(endpoint, brain)
		// With no other line the mark is only a pause: the same line is tried again after the claim timeout.
		if(!npc_find_processing_endpoint(outpost_z, outpost_turf, brain))
			SSnpc_units.dispatcher.mark_endpoint_bad(endpoint, brain, world.time + NPC_LINE_CLAIM_TIMEOUT)
	warn_once("badline", "[reason] at ([endpoint_turf ? "[endpoint_turf.x],[endpoint_turf.y]" : "?"]); trying another line.")
	resolved = FALSE
	endpoint = null
	endpoint_turf = null
	line_switch_cache = null
	line_smelter_cache = null
	line_smelter_console_cache = null
	smelter_retry_at = 0
	haul_failures = 0
	busy_waits = 0
	unload_wait = 0
	unload_timeouts = 0
	set_state(MINER_STATE_MINE)

/datum/npc_borg_job/miner/proc/st_deliver()
	if(body.z != outpost_z)
		set_state(MINER_STATE_TO_OUTPOST)
		return
	if(!endpoint || !ore_box || ore_box.gcDestroyed)
		set_state(MINER_STATE_GET_BOX)
		return
	// The input is shared: only its holder delivers onto it.
	if(!line_claim_allows())
		return
	// Never stand on the input alone: the box belongs there, the unit on a free side.
	if(get_turf(body) == endpoint_turf && get_turf(ore_box) != endpoint_turf)
	{
		var/turf/off = npc_input_exit_turf(endpoint_turf)
		if(off)
			brain.actor.api_step(off)
		return
	}
	// Let go first: walking to the switch while pulling would drag the box off the input.
	brain.actor.api_release()
	if(!box_on_input())
		set_state(MINER_STATE_HAUL)
		return
	if(!ensure_line_on())
		return
	if(!ensure_smelter_on())
		return
	if(satchel_amount() > 0)
		// What the last move left in the satchel goes into the box, the way a player clicks the box with it.
		if(!npc_in_reach(body, ore_box))
			brain.actor.api_walk_beside(ore_box, NPC_ROUTE_LINE)
			return
		brain.actor.api_use_with(bag(), ore_box)
		return
	if(length(ore_box.stored_ores))
		if(++unload_wait >= NPC_UNLOAD_WAIT)
			unload_wait = 0
			brain.actor.fail("the ore box did not empty at the line")
			if(++unload_timeouts >= NPC_UNLOAD_TIMEOUTS)
				mark_line_bad("the line did not empty the box")
		return
	unload_wait = 0
	unload_timeouts = 0
	haul_failures = 0
	// Free the input for other units: pull the empty box off it the way a player walks it
	// out (the box trails onto the tile the unit leaves, living.dm:710-745), then take it on.
	if(box_on_input())
		if(!npc_in_reach(body, ore_box))
			brain.actor.api_walk_beside(ore_box, NPC_ROUTE_LINE)
			return
		if(body.pulling == ore_box || brain.actor.api_pull(ore_box))
			var/turf/away = npc_step_away_from(body, endpoint_turf)
			if(away)
				brain.actor.api_step(away)
	// A box that could not be walked off still goes with the unit: GET_BOX takes it in tow.
	box_parked = FALSE
	set_state(MINER_STATE_GET_BOX)

/// The switch that actually controls the conveyor at the unloading machine's output.
/// Matching by id, not by "nearest switch": a map can carry several in one wing.
/datum/npc_borg_job/miner/proc/line_switch()
	if(line_switch_cache && !line_switch_cache.gcDestroyed)
		return line_switch_cache
	line_switch_cache = npc_find_line_switch(endpoint)
	return line_switch_cache

/// Makes the belt run forward with the empty-hand click a player gives the switch
/// (`conveyor2.dm:519-545`: a fresh switch needs up to three clicks; a one-way reverse switch,
/// `convdir == -1`, never reaches forward, so that line is dropped). TRUE when it is running.
/datum/npc_borg_job/miner/proc/ensure_line_on()
	var/obj/machinery/conveyor_switch/S = line_switch()
	if(!S)
		warn_once("noswitch", "found no conveyor switch for the processing line.")
		return TRUE
	if(S.position == NPC_CONVEYOR_FORWARD)
		return TRUE
	if(S.convdir == NPC_CONVEYOR_REVERSE)
		mark_line_bad("the line's conveyor switch only runs backwards")
		return FALSE
	if(!npc_in_reach(body, S))
		brain.actor.api_walk_beside(S, NPC_ROUTE_LINE)
		return FALSE
	// One `npc_act` is one click; the loop is the unit's decision, with a named cap.
	for(var/click = 1 to NPC_LINE_SWITCH_TRIES)
		if(brain.actor.api_flip_switch(S) != NPC_ACT_DONE)
			return FALSE // a stun or a lockdown: ask again next think
		if(S.position == NPC_CONVEYOR_FORWARD)
			return TRUE
	mark_line_bad("the line's conveyor switch will not stay forward")
	return FALSE

/// Cached non-recycling ore processor linked to the current line.
/datum/npc_borg_job/miner/proc/line_smelter()
	if(line_smelter_cache && !line_smelter_cache.gcDestroyed)
		return line_smelter_cache
	line_smelter_cache = npc_find_line_smelter(endpoint)
	return line_smelter_cache

/// Cached ore processing console matching the current ore processor's tag.
/datum/npc_borg_job/miner/proc/line_smelter_console()
	var/obj/machinery/mineral/processing_unit/P = line_smelter()
	if(line_smelter_console_cache && !line_smelter_console_cache.gcDestroyed && P && line_smelter_console_cache.smelter_tag == P.id_tag)
		return line_smelter_console_cache
	line_smelter_console_cache = npc_find_smelter_console(P)
	return line_smelter_console_cache

/// Ensures the outpost ore processor is switched ON via its processing console so unloaded
/// ore is smelted instead of sitting in the buffer. Faulty, unlinked, or unreachable gear warns
/// once and backs off instead of stalling ore delivery.
/datum/npc_borg_job/miner/proc/ensure_smelter_on()
	if(world.time < smelter_retry_at)
		return TRUE
	var/obj/machinery/mineral/processing_unit/P = line_smelter()
	if(!P || P.on)
		return TRUE
	if(P.stat & (NOPOWER|BROKEN|FORCEDISABLE))
		warn_once("smelter_down", "found the ore processor unpowered or broken; continuing to unload.")
		smelter_retry_at = world.time + NPC_SMELTER_CONSOLE_RETRY
		return TRUE
	var/obj/machinery/computer/smelting/C = line_smelter_console()
	if(!C || (C.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		warn_once("nosmelterconsole", "found no powered ore processing console for the line; continuing to unload.")
		smelter_retry_at = world.time + NPC_SMELTER_CONSOLE_RETRY
		return TRUE
	if(!npc_in_reach(body, C))
		brain.actor.api_walk_beside(C, NPC_ROUTE_LINE)
		if(!brain.actor.walking && brain.actor.last_walk_result == NPC_WALK_FAILED && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
			warn_once("smelter_unreachable", "cannot reach the ore processing console; continuing to unload.")
			smelter_retry_at = world.time + NPC_SMELTER_CONSOLE_RETRY
			return TRUE
		return FALSE
	var/res = brain.actor.api_toggle_smelter(C)
	if(res != NPC_ACT_DONE)
		if(brain.actor.api_can_act())
			warn_once("smelter_refused", "could not use the ore processing console ([brain.actor.last_error]); continuing to unload.")
			smelter_retry_at = world.time + NPC_SMELTER_CONSOLE_RETRY
			return TRUE
		return FALSE
	if(!P.on)
		warn_once("smelter_no_start", "could not turn on the ore processor; continuing to unload.")
		smelter_retry_at = world.time + NPC_SMELTER_CONSOLE_RETRY
	return TRUE

/datum/npc_borg_job/miner/proc/st_standby()
	if(area_exhausted)
		if(ride(FALSE) && at_station_dock())
			brain.halt("mining area exhausted")
		else if(body.z == station_z && station_dock_turf && !brain.actor.walking)
			brain.actor.api_walk_to(station_dock_turf, TRUE, TRUE, NPC_ROUTE_SHUTTLE)
		return
	warn_once("standby", "has no usable ore line or box; standing by.")
	var/turf/stand_here = get_turf(body)
	var/list/approach = endpoint_turf ? line_approach_tiles() : line_approach_cache
	if(stand_here && length(approach) && (stand_here in approach))
		leave_line_approach()
		return
	if(world.time >= next_resolve_time)
		set_state(MINER_STATE_RESOLVE)

/*
	Gear.
*/

/datum/npc_borg_job/miner/proc/bag()
	var/obj/item/weapon/storage/bag/ore/auto/B = brain.actor.module_item(/obj/item/weapon/storage/bag/ore/auto)
	return B

/datum/npc_borg_job/miner/proc/drill()
	var/obj/item/weapon/pickaxe/P = brain.actor.module_item(/obj/item/weapon/pickaxe)
	return P

/// Holds the ore satchel and the drill without touching the HUD, turns the satchel's auto-loader on
/// (so ore is collected and the pulled box filled on the move) and ends with the drill selected. The
/// game strips both with the other modules (`uneq_all`), so this puts each back the way the module
/// key does. FALSE when an item is missing or the key is refused (a lock, too little charge).
/datum/npc_borg_job/miner/proc/ensure_gear()
	var/obj/item/weapon/storage/bag/ore/auto/B = bag()
	var/obj/item/weapon/pickaxe/P = drill()
	if(!B || !P)
		brain.actor.fail("the supply module is missing its drill or ore satchel")
		return FALSE
	if(!brain.actor.hold_module(B))
		return FALSE
	if(!B.handling)
		brain.actor.api_use_in_hand(B)
	return brain.actor.hold_module(P)

/// Ore units in the satchel. Ore stacks merge by type inside the bag, so the number of
/// entries stops growing long before the load is worth unloading.
/datum/npc_borg_job/miner/proc/satchel_amount()
	var/obj/item/weapon/storage/bag/ore/auto/B = bag()
	if(!B)
		return 0
	var/total = 0
	for(var/obj/item/stack/ore/O in B.contents)
		total += O.amount
	return total

/// Ore units in the pulled box.
/datum/npc_borg_job/miner/proc/box_amount()
	if(!ore_box || ore_box.gcDestroyed)
		return 0
	var/total = 0
	for(var/ore_id in ore_box.stored_ores)
		total += ore_box.stored_ores[ore_id]
	return total

/*
	Station <-> outpost.
*/

/// TRUE when the body stands on a shuttle turfs.
/datum/npc_borg_job/miner/proc/crew_on_shuttle()
	return mining_shuttle && mining_shuttle.has_area(get_area(body))

/// A free walkable turf of the shuttle on the body's z-level. Cached per z until the body
/// leaves that z (the shuttle does not move between two thinks of the same boarding step).
/datum/npc_borg_job/miner/proc/shuttle_turf()
	if(!mining_shuttle)
		return null
	if(shuttle_board_turf && shuttle_board_z == body.z && !shuttle_board_turf.gcDestroyed && npc_turf_free(shuttle_board_turf) && !brain.memory.is_blacklisted(shuttle_board_turf))
		return shuttle_board_turf
	var/turf/best
	for(var/area/A in mining_shuttle.linked_areas)
		for(var/turf/T in A.contents)
			if(T.z != body.z || !npc_turf_free(T) || brain.memory.is_blacklisted(T))
				continue
			if(!best || get_dist(body, T) < get_dist(body, best))
				best = T
	shuttle_board_turf = best
	shuttle_board_z = body.z
	return best

/// The mining console the unit would use now: aboard the shuttle that is the one inside
/// it, on foot that is the one at the dock.
/datum/npc_borg_job/miner/proc/shuttle_console()
	if(!consoles)
		consoles = list()
		for(var/obj/machinery/computer/shuttle_control/mining/C in machines)
			consoles.Add(C)
	var/aboard = crew_on_shuttle()
	var/obj/machinery/computer/shuttle_control/mining/best = null
	for(var/obj/machinery/computer/shuttle_control/mining/C in consoles)
		if(C.gcDestroyed || C.z != body.z)
			continue
		if(istype(get_area(C), /area/shuttle) != aboard)
			continue
		if(!best || get_dist(body, C) < get_dist(body, best))
			best = C
	return best

/// Sends the shuttle to a port through the console API. `try_move` returns nothing, so
/// success is "the shuttle is now travelling"; a call that leaves it docked is backed off
/// instead of retried every think.
/datum/npc_borg_job/miner/proc/call_shuttle(var/obj/docking_port/destination/target)
	if(!mining_shuttle || !target)
		return FALSE
	if(mining_shuttle.destination_port)
		return FALSE // already moving
	if(mining_shuttle.current_port == target)
		return TRUE
	if(world.time < shuttle_backoff_until)
		return FALSE
	var/obj/machinery/computer/shuttle_control/mining/C = shuttle_console()
	if(!C)
		brain.actor.fail("no shuttle console in reach on this side")
		return FALSE
	if(!npc_in_reach(body, C))
		brain.actor.api_walk_beside(C, NPC_ROUTE_SHUTTLE)
		return FALSE
	if(brain.actor.api_send_shuttle(C, target) != NPC_ACT_DONE)
		return FALSE
	if(!mining_shuttle.destination_port)
		shuttle_failures++
		shuttle_backoff_until = world.time + NPC_SHUTTLE_WAIT
		if(shuttle_failures >= NPC_SHUTTLE_FAIL_LIMIT)
			shuttle_failures = 0
			brain.actor.fail("the shuttle console did not dispatch the shuttle")
		return FALSE
	shuttle_failures = 0
	return TRUE

/// Rides the shuttle to one end of the route: `to_outpost` picks the direction. Returns TRUE
/// once the body stands on that end's z-level, off the shuttle. The box never boards (it
/// would fly with the shuttle), so it is let go before the unit boards.
/datum/npc_borg_job/miner/proc/ride(var/to_outpost)
	var/obj/docking_port/destination/goal_port = to_outpost ? outpost_port : station_port
	var/obj/docking_port/destination/start_port = to_outpost ? station_port : outpost_port
	var/goal_z = to_outpost ? outpost_z : station_z
	var/start_z = to_outpost ? station_z : outpost_z
	var/turf/goal_dock = to_outpost ? outpost_dock_turf : station_dock_turf
	var/turf/start_dock = to_outpost ? station_dock_turf : outpost_dock_turf
	if(crew_on_shuttle())
		if(mining_shuttle.destination_port)
			return FALSE // in transit
		if(mining_shuttle.current_port == goal_port)
			// Step off before any long path: the shuttle interior is a virtual z, and the
			// engine path from it finds no route.
			// Each unit picks a free tile beside the port when it steps off: a unit already
			// standing on the usual dock tile must not trap the next one on the shuttle.
			var/turf/disembark = npc_turf_near_port(goal_port, TRUE) || goal_dock
			if(disembark)
				brain.actor.api_walk_to(disembark, FALSE, FALSE, NPC_ROUTE_SHUTTLE)
			return !crew_on_shuttle() && body.z == goal_z
		call_shuttle(goal_port)
		return FALSE
	if(body.z == goal_z)
		return TRUE
	if(body.z != start_z)
		brain.actor.fail("unit is on z[body.z], not the station ([station_z]) or outpost ([outpost_z])")
		return FALSE
	if(mining_shuttle.current_port != start_port)
		call_shuttle(start_port)
		return FALSE
	if(!start_dock || !npc_in_reach(body, start_dock))
		if(start_dock)
			brain.actor.api_walk_to(start_dock, TRUE, TRUE, NPC_ROUTE_SHUTTLE)
		return FALSE
	var/turf/board = shuttle_turf()
	if(!board)
		brain.actor.fail("no free turf inside the shuttle")
		return FALSE
	brain.actor.api_release()
	// mobs_block=FALSE (matching disembark above): another unit walking through the shuttle
	// airlock is a brief wait in step_path(), not a dead end.
	if(!brain.actor.api_walk_to(board, FALSE, FALSE, NPC_ROUTE_SHUTTLE) && brain.actor.last_walk_result == NPC_WALK_FAILED && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
		shuttle_board_turf = null
	return FALSE

/datum/npc_borg_job/miner/proc/at_station_dock()
	return station_dock_turf && npc_in_reach(body, station_dock_turf)

/*
	Recharge routing (called by the brain while the cell is low).
*/

/datum/npc_borg_job/miner/at_recharge_area()
	// A dock at the outpost is on this unit's working z: stand on it and the walk is done.
	if(body && body.npc_dock && body.npc_dock.z == outpost_z)
		return body.z == outpost_z && !crew_on_shuttle()
	// Aboard the docked shuttle the unit is not "at the station" for pathing purposes.
	return body && station_z && body.z == station_z && !crew_on_shuttle()

/// The z-level to look for a replacement dock on: the unit's dock z, else its station z.
/datum/npc_borg_job/miner/home_z()
	if(body && body.npc_dock && !body.npc_dock.gcDestroyed)
		return body.npc_dock.z
	return station_z ? station_z : (body ? body.z : 0)

/// A retreat turf on the unit's own z-level: walking toward another level is impossible.
/datum/npc_borg_job/miner/retreat_turf()
	if(body && body.z == outpost_z)
		return outpost_dock_turf || outpost_turf
	if(body && body.z == station_z)
		return station_dock_turf
	return null

/// Deciseconds to walk to a dock on the unit's own z-level: the length of the walking route (a recharge
/// never digs), measured at most every NPC_RETURN_ROUTE_REFRESH. Before a route is found, or when the
/// local search cannot reach that far, the straight line times the detour factor stands in.
/datum/npc_borg_job/miner/proc/walk_home_ds()
	var/obj/machinery/recharge_station/npc_dock/dock = body.npc_dock
	if(return_route_dock != dock || world.time >= return_route_time + NPC_RETURN_ROUTE_REFRESH)
		return_route_dock = dock
		return_route_time = world.time
		var/turf/stand = npc_standable_near(get_turf(dock))
		var/list/route = (stand && isturf(body.loc)) ? npc_find_path(body, stand, NPC_PATH_NODE_LIMIT, body) : null
		return_route_len = length(route)
	var/tiles = return_route_len ? return_route_len : get_dist(body, dock) * NPC_DIG_DETOUR_FACTOR
	return tiles * NPC_RETURN_DS_PER_TILE

/// Rough time to walk (and ride) back to the dock from here.
/datum/npc_borg_job/miner/return_time_ds()
	if(!body || !body.npc_dock)
		return 0
	// A dock on the unit's own z-level: the walking route only, no shuttle hop.
	if(body.z == body.npc_dock.z)
		return walk_home_ds()
	if(body.z == station_z)
		return get_dist(body, body.npc_dock) * NPC_RETURN_DS_PER_TILE
	var/ds = NPC_SHUTTLE_TRIP_DS
	if(outpost_dock_turf && body.z == outpost_dock_turf.z)
		ds += get_dist(body, outpost_dock_turf) * NPC_RETURN_DS_PER_TILE
	if(station_dock_turf)
		ds += get_dist(station_dock_turf, body.npc_dock) * NPC_RETURN_DS_PER_TILE
	return ds

/datum/npc_borg_job/miner/route_to_recharge()
	if(!resume_turf && body && body.z == outpost_z && !npc_turf_in_outpost(get_turf(body)))
		resume_turf = get_turf(body)
	set_state(MINER_STATE_RECHARGE)
	// A dock on the outpost z needs no ride: from the outpost do_recharge walks there; from the
	// station it is the outpost ride.
	if(body && body.npc_dock && body.npc_dock.z == outpost_z)
		if(body.z == outpost_z)
			return
		if(body.z == station_z)
			ride(TRUE)
			return
	// A low cell beats an unresolved line: navigate to the dock regardless.
	if(!station_port)
		find_ports()
	if(station_port && !station_dock_turf)
		station_dock_turf = npc_turf_near_port(station_port)
	if(outpost_port && !outpost_dock_turf)
		outpost_dock_turf = npc_turf_near_port(outpost_port)
	ride(FALSE)

/// A walk to the dock with no route while the unit tows its box: the box can be what pins it in a dead end,
/// so it is let go once, and the walk looked at again.
/// The line approach is a choke too (design I7): the input and the tiles a box is walked in over.
/// Keeps the last known approach even while the line is temporarily cleared, so a unit in standby
/// still yields the line approach to a hauler.
/datum/npc_borg_job/miner/is_choke(var/turf/T)
	var/list/approach = endpoint_turf ? line_approach_tiles() : line_approach_cache
	return ..() || (length(approach) && (T in approach))

/datum/npc_borg_job/miner/on_recharge_blocked()
	if(!ore_box || ore_box.gcDestroyed || body.pulling != ore_box || recharge_unblocks >= NPC_RECHARGE_UNBLOCK_LIMIT)
		return FALSE
	recharge_unblocks++
	reparks++
	log_game("[NPC_TRACE_PREFIX] repark: unit=[body.name] lets go of its box at ([ore_box.x],[ore_box.y]): no route to the dock")
	brain.actor.api_release()
	box_parked = TRUE
	return TRUE

/datum/npc_borg_job/miner/on_recharged()
	recharge_unblocks = 0
	set_state(MINER_STATE_GEAR)

/datum/npc_borg_job/miner/station_job_type()
	return /datum/job/mining

/datum/npc_borg_job/miner/home_zs()
	var/list/zs = list()
	var/hz = home_z()
	if(hz)
		zs.Add(hz)
	if(station_z && !(station_z in zs))
		zs.Add(station_z)
	return zs

/datum/npc_borg_job/miner/delivery_input_turf()
	return endpoint_turf

/datum/npc_borg_job/miner/in_delivery_approach(var/turf/T)
	if(!T)
		return FALSE
	var/list/approach = endpoint_turf ? line_approach_tiles() : line_approach_cache
	return approach && (T in approach)

/datum/npc_borg_job/miner/on_deployed()
	if(!SSnpc_units || !SSnpc_units.dispatcher)
		return
	// Prime the long route to the station dock once per map: the first spawn pays the
	// engine search, every unit and trip after it joins the cached route locally.
	// A blocking search sleeps (stoplag) and the admin spawn can be driven by an eval,
	// so the priming runs on the next tick instead of inside this call.
	var/mob/living/silicon/robot/npc_unit/U = body
	spawn(0)
		if(gcDestroyed || !U || U.gcDestroyed)
			return
		if(!resolved)
			resolve()
		var/turf/goal = station_dock_turf
		if(goal && SSnpc_units && SSnpc_units.dispatcher && !length(SSnpc_units.dispatcher.route_cache[goal]))
			var/list/path = npc_search_path_blocking(U, goal, U)
			if(gcDestroyed || !U || U.gcDestroyed || !SSnpc_units || !SSnpc_units.dispatcher)
				return
			if(islist(path) && length(path))
				var/turf/blocked = npc_path_blocked_turf(U, path)
				if(blocked)
					var/list/fixed = npc_repair_path(U, path, U)
					if(fixed)
						path = fixed
						blocked = null
				if(!blocked)
					SSnpc_units.dispatcher.remember_route(goal, path)
