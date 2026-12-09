/*
	NPC miner job.

	Loop, as the map actually is: the asteroid and the outpost share a z-level, so mining
	is a walk. The shuttle only connects the station (deploy / recharge) to the outpost.

	  spawn on the station -> shuttle -> outpost
	  -> walk out of the outpost -> mine -> satchel full
	  -> back to the outpost -> ore box on the processing line -> box empties
	  -> (cell low) shuttle to the station -> dock -> recharge -> shuttle back

	The delivery endpoint is the map's own ore processing line: an unloading machine next
	to a processing unit on the mining z-level. No upstream map has one on the station, so
	"deliver where cargo processes ore" means the outpost line on every map checked.

	The unit refuses to deploy when the map has no mining shuttle, no outpost floor, no
	processing line, or no ore box to load.
*/

#define MINER_PHASE_TO_OUTPOST "to outpost"
#define MINER_PHASE_MINE "mining"
#define MINER_PHASE_UNLOAD "unloading"
#define MINER_PHASE_TO_STATION "to station"
#define MINER_PHASE_STATION "at station"

/datum/npc_borg_job/miner
	/// Station-side destination port.
	var/obj/docking_port/destination/station_port = null
	/// Outpost-side destination port.
	var/obj/docking_port/destination/outpost_port = null
	/// Z-level of each end.
	var/station_z = 0
	var/outpost_z = 0
	/// A free turf in the outpost production wing.
	var/turf/outpost_turf = null
	/// The map's ore processing line: an unloading machine fed into a processor.
	var/obj/machinery/mineral/unloading_machine/endpoint = null
	/// The turf that unloading machine pulls from.
	var/turf/endpoint_turf = null
	/// A free turf beside the station docking port.
	var/turf/station_dock_turf = null
	/// Cached mining consoles (there are a handful, and they do not move).
	var/list/consoles = null
	/// The ore box this unit uses at the line.
	var/obj/structure/ore_box/ore_box = null
	/// Last seen rock, for the trace.
	var/turf/last_rock = null
	/// Current phase.
	var/phase = MINER_PHASE_TO_OUTPOST
	/// Resolved at first think.
	var/resolved = FALSE
	/// world.time before which a failed resolve is not retried.
	var/next_resolve_time = 0
	/// Failure counters so a broken cycle does not loop silently.
	var/failures = 0
	/// Ticks spent waiting for the box to empty.
	var/unload_wait = 0
	/// Fires spent waiting for another unit's box to leave the input.
	var/line_busy_waits = 0
	/// Empty-waits that timed out on this line, before it is marked bad.
	var/unload_timeouts = 0
	/// Last reported setup problem, to avoid log spam.
	var/last_setup_error = null
	/// Cached conveyor switch that drives the line, once matched by id.
	var/obj/machinery/conveyor_switch/line_switch_cache = null
	/// Clicks spent trying to put the line switch in the forward position.
	var/switch_tries = 0
	/// TRUE once an admin was told the line has no usable switch.
	var/switch_warned = FALSE
	/// TRUE once an admin was told the endpoint failed and another line is tried.
	var/endpoint_fail_warned = FALSE
	/// Consecutive failures to move the ore box.
	var/pull_failures = 0
	/// TRUE once an admin was told a box could not be moved.
	var/pull_warned = FALSE
	/// Ticks until the shell may call the shuttle again after a call that did nothing.
	var/shuttle_backoff_until = 0
	/// Failed shuttle callbacks on this trip.
	var/shuttle_failures = 0
	/// Cached boarding turf and the z it was found on.
	var/turf/shuttle_board_turf = null
	var/shuttle_board_z = 0
	/// Cached outpost dock turf (beside the outpost port).
	var/turf/outpost_dock_turf = null
	/// Cached ore-aim rock and when the bounded scan produced it.
	var/turf/ore_target = null
	var/ore_target_time = 0
	/// Cached explore-edge rock and when the bounded scan produced it.
	var/turf/explore_target = null
	var/explore_target_time = 0
	/// Closest the box has been to the line during this haul.
	var/haul_last_dist = NPC_UNREACHABLE_DISTANCE
	/// Ticks the box has failed to get closer to the line.
	var/haul_stall_ticks = 0
	/// TRUE once the asteroid around the outpost had no reachable rock left.
	var/area_exhausted = FALSE

/datum/npc_borg_job/miner/Destroy()
	npc_release_box(ore_box, brain)
	station_port = null
	outpost_port = null
	endpoint = null
	endpoint_turf = null
	station_dock_turf = null
	consoles = null
	ore_box = null
	last_rock = null
	line_switch_cache = null
	shuttle_board_turf = null
	outpost_dock_turf = null
	ore_target = null
	explore_target = null
	return ..()

/datum/npc_borg_job/miner/trace_job()
	return "miner"

/datum/npc_borg_job/miner/trace_phase()
	return phase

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
	return station_port && outpost_port && outpost_turf && endpoint && station_dock_turf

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
	// A box reaches the line by being dragged: the input needs a free side for the box,
	// and room beside that side for the unit. A sealed input is refused here, not at the
	// line after a full dig.
	if(!npc_line_stage_turf(line))
		return "the processing line's input cannot be reached by a pulled ore box"
	if(!npc_find_ore_box_near(outpost_floor, outpost_z))
		return "no ore box on the outpost z-level"
	if(!npc_turf_near_port(station_port))
		return "no walkable turf beside the station mining dock"
	return null

/datum/npc_borg_job/miner/work()
	if(brain.halted || !brain.actor || !body || body.gcDestroyed)
		return
	if(!resolve())
		// No line this attempt: mine anyway until the satchel is full, then stand by at the
		// outpost dock (one admin message) and retry resolve on the retry timer.
		if(box_full() || satchel_full())
			if(outpost_dock_turf)
				brain.actor.travel_to(outpost_dock_turf, brain.access_key)
			if(last_setup_error != "standby")
				last_setup_error = "standby"
				message_admins("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] has a full satchel and no working line; standing by at the outpost dock.")
			return
		// Keep working: go out and mine with the phases that do not need the line.
		if(phase != MINER_PHASE_MINE && phase != MINER_PHASE_TO_OUTPOST)
			phase = MINER_PHASE_MINE
		if(phase == MINER_PHASE_TO_OUTPOST)
			step_to_outpost()
		else
			step_mine()
		return
	switch(phase)
		if(MINER_PHASE_TO_OUTPOST)
			step_to_outpost()
		if(MINER_PHASE_MINE)
			step_mine()
		if(MINER_PHASE_UNLOAD)
			step_unload()
		if(MINER_PHASE_TO_STATION)
			step_to_station()
		if(MINER_PHASE_STATION)
			step_at_station()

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
	if(shuttle_board_turf && shuttle_board_z == body.z && !shuttle_board_turf.gcDestroyed && npc_turf_free(shuttle_board_turf))
		return shuttle_board_turf
	var/turf/best
	for(var/area/A in mining_shuttle.linked_areas)
		for(var/turf/T in A.contents)
			if(T.z != body.z || !npc_turf_free(T))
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
			consoles += C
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

/// The same calls the console UI makes: pick a port, call try_move. `try_move` returns
/// nothing, so success is "the shuttle is now travelling"; a call that leaves it docked is
/// reported and backed off instead of retried every think.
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
		brain.actor.approach(C)
		return FALSE
	if(!C.allow_silicons)
		brain.actor.fail("this console refuses silicons")
		return FALSE
	if(!C.allowed(body))
		brain.actor.fail("no access to the shuttle console")
		return FALSE
	C.selected_port = target
	C.try_move(body)
	if(!mining_shuttle.destination_port)
		shuttle_failures++
		shuttle_backoff_until = world.time + NPC_SHUTTLE_WAIT
		if(shuttle_failures >= NPC_SHUTTLE_FAIL_LIMIT)
			shuttle_failures = 0
			brain.actor.fail("the shuttle console did not dispatch the shuttle")
		return FALSE
	shuttle_failures = 0
	return TRUE

/// Rides toward the outpost. Returns TRUE once the body stands at the outpost side.
/datum/npc_borg_job/miner/proc/ride_to_outpost()
	if(crew_on_shuttle())
		if(mining_shuttle.destination_port)
			return FALSE // in transit
		if(mining_shuttle.current_port == outpost_port)
			if(body.pulling)
				body.stop_pulling()
			return outpost_dock_turf && brain.actor.walk_to_turf(outpost_dock_turf) && body.z == outpost_z
		call_shuttle(outpost_port)
		return FALSE
	if(body.z == outpost_z)
		return TRUE
	if(body.z != station_z)
		brain.actor.fail("unit is on z[body.z], not the station ([station_z]) or outpost ([outpost_z])")
		return FALSE
	if(mining_shuttle.current_port != station_port)
		call_shuttle(station_port)
		return FALSE
	if(!at_station_dock())
		brain.actor.travel_to(station_dock_turf, brain.access_key)
		return FALSE
	var/turf/board = shuttle_turf()
	if(!board)
		brain.actor.fail("no free turf inside the shuttle")
		return FALSE
	brain.actor.walk_to_turf(board)
	return FALSE

/// Rides toward the station dock. Returns TRUE once the body is on the station z.
/datum/npc_borg_job/miner/proc/ride_to_station()
	if(crew_on_shuttle())
		if(mining_shuttle.destination_port)
			return FALSE
		if(mining_shuttle.current_port == station_port)
			// Still aboard at the station: step off before any station-length path (the
			// shuttle interior is a virtual z; the engine path from it finds no route).
			// The box stays aboard: a recharge trip does not carry it to the dock.
			if(body.pulling)
				body.stop_pulling()
			if(station_dock_turf)
				brain.actor.walk_to_turf(station_dock_turf)
			return !crew_on_shuttle() && body.z == station_z
		call_shuttle(station_port)
		return FALSE
	if(body.z == station_z)
		return TRUE
	if(body.z != outpost_z)
		brain.actor.fail("unit is on z[body.z], not the outpost ([outpost_z]) or station ([station_z])")
		return FALSE
	if(mining_shuttle.current_port != outpost_port)
		call_shuttle(outpost_port)
		return FALSE
	if(!at_outpost_dock())
		if(outpost_dock_turf)
			brain.actor.travel_to(outpost_dock_turf, brain.access_key)
		return FALSE
	var/turf/board = shuttle_turf()
	if(!board)
		brain.actor.fail("no free turf inside the shuttle")
		return FALSE
	brain.actor.walk_to_turf(board)
	return FALSE

/datum/npc_borg_job/miner/proc/at_station_dock()
	return station_dock_turf && npc_in_reach(body, station_dock_turf)

/datum/npc_borg_job/miner/proc/at_outpost_dock()
	return outpost_dock_turf && npc_in_reach(body, outpost_dock_turf)

/datum/npc_borg_job/miner/proc/step_to_outpost()
	if(ride_to_outpost())
		release_ore_box()
		phase = MINER_PHASE_MINE

/datum/npc_borg_job/miner/proc/step_to_station()
	if(ride_to_station())
		phase = MINER_PHASE_STATION

/// At the station: walk to the dock area and let the brain's recharge interrupt take
/// over when the cell is still low.
/datum/npc_borg_job/miner/proc/step_at_station()
	if(at_station_dock())
		// The asteroid around the outpost is mined out: stand by at the dock, do not wander.
		if(area_exhausted)
			brain.halt("mining area exhausted")
		return
	if(station_dock_turf)
		brain.actor.travel_to(station_dock_turf, brain.access_key)

/*
	Mining.
*/

/datum/npc_borg_job/miner/proc/bag()
	var/obj/item/weapon/storage/bag/ore/auto/B = brain.actor.module_item(/obj/item/weapon/storage/bag/ore/auto)
	return B

/datum/npc_borg_job/miner/proc/drill()
	var/obj/item/weapon/pickaxe/P = brain.actor.module_item(/obj/item/weapon/pickaxe)
	return P

/// Activates the drill and the ore satchel without touching the HUD, and turns the
/// automatic loader on so ore is collected on the move.
/datum/npc_borg_job/miner/proc/ensure_gear()
	var/obj/item/weapon/storage/bag/ore/auto/B = bag()
	var/obj/item/weapon/pickaxe/P = drill()
	if(!B || !P)
		brain.actor.fail("the supply module is missing its drill or ore satchel")
		return FALSE
	if(!brain.actor.module_active(P))
		brain.actor.activate_module(P)
	if(!brain.actor.module_active(B))
		brain.actor.activate_module(B)
	if(!B.handling)
		B.toggle_hold(body) // register /event/moved so auto-collect and auto-fill run
	if(body.module_active != P)
		brain.actor.select_module(P)
	return body.module_active == P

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

/// A pulled box that holds enough ore to pay for the haul.
/datum/npc_borg_job/miner/proc/box_full()
	return box_amount() >= NPC_BOX_FULL_AMOUNT

/// Gets the unit's claimed box and keeps it in hand, so the satchel's auto-fill has a
/// target while tunnelling. The box follows the walk (living.dm:735).
/datum/npc_borg_job/miner/proc/ensure_mining_box()
	if(!ore_box || ore_box.gcDestroyed)
		ore_box = npc_find_ore_box_near(outpost_turf, outpost_z, brain)
		if(!ore_box)
			brain.actor.fail("no ore box on the outpost z-level")
			return FALSE
		npc_claim_box(ore_box, brain)
		haul_last_dist = NPC_UNREACHABLE_DISTANCE
		haul_stall_ticks = 0
	if(body.pulling == ore_box)
		return TRUE
	if(!npc_in_reach(body, ore_box))
		brain.actor.travel_to(ore_box, brain.access_key)
		return FALSE
	body.start_pulling(ore_box)
	return body.pulling == ore_box

/// Full load: enough ore that a trip to the line pays for itself.
/datum/npc_borg_job/miner/proc/satchel_full()
	return satchel_amount() >= NPC_SATCHEL_FULL_AMOUNT

/// Nearest visible rock the unit can reach. An adjacent face wins unless another adjacent
/// face is ore: from one standing tile the unit digs the faces around it before moving.
/// Far ore is the fallback, aimed at the nearest ore turf in a bounded scan.
/datum/npc_borg_job/miner/proc/find_rock()
	var/turf/unsimulated/mineral/ore
	var/turf/unsimulated/mineral/adjacent_ore
	var/turf/unsimulated/mineral/adjacent_plain
	var/list/faces = list()
	var/faces_checked = 0
	for(var/turf/unsimulated/mineral/M in view(NPC_VIEW_RANGE, body))
		if(++faces_checked > NPC_ROCK_FACES_PER_THINK)
			break
		if(M.busy || brain.memory.is_blacklisted(M))
			continue
		// Two units never dig the same face: the dispatcher's claim table is shared.
		if(SSnpc_units && SSnpc_units.dispatcher && SSnpc_units.dispatcher.taken(M, brain))
			continue
		// Gibtonite reads as an ore deposit on the scanner and refuses the drill: never a
		// dig target, and never an aim point for a tunnel.
		if(istype(M, /turf/unsimulated/mineral/gibtonite))
			brain.memory.note_unreachable(M)
			continue
		// Never dig the rock that seals the outpost's pressurised floor from space.
		if(npc_rock_seals_outpost(M))
			continue
		if(!npc_standable_near(M))
			continue
		faces += M
		var/scanned = M.GetScanState()
		if(npc_in_reach(body, M))
			if(scanned && !adjacent_ore)
				adjacent_ore = M
			else if(!scanned && !adjacent_plain)
				adjacent_plain = M
		if(!scanned)
			continue
		if(!ore || get_dist(body, M) < get_dist(body, ore))
			ore = M
	// From here, keep chaining the faces in reach without an approach walk.
	if(adjacent_ore)
		return adjacent_ore
	if(adjacent_plain)
		return adjacent_plain
	if(ore || !length(faces))
		return ore
	if(!istype(ore_target, /turf/unsimulated/mineral) || ore_target.gcDestroyed || world.time - ore_target_time > NPC_ROCK_CACHE_TICKS)
		ore_target = npc_find_ore_rock_near(get_turf(body), NPC_ROCK_SCAN_RADIUS)
		ore_target_time = world.time
	var/turf/unsimulated/mineral/target = ore_target
	if(!target)
		return faces[1]
	var/turf/unsimulated/mineral/toward = faces[1]
	for(var/turf/unsimulated/mineral/M in faces)
		if(get_dist(M, target) < get_dist(toward, target))
			toward = M
	return toward

/datum/npc_borg_job/miner/proc/step_mine()
	if(body.z != outpost_z)
		phase = MINER_PHASE_TO_OUTPOST
		return
	if(!ensure_gear())
		return
	if(!ensure_mining_box())
		return
	if(box_full())
		phase = MINER_PHASE_UNLOAD
		return

	var/turf/rock = find_rock()
	if(!rock)
		explore_asteroid()
		return

	last_rock = rock
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.claim(rock, brain)
	brain.set_intent(new /datum/npc_intent("mine", rock, "mine rock at ([rock.x],[rock.y])"))
	var/mined_ok = brain.actor.start_dig(rock)
	if(stopped())
		return
	if(mined_ok)
		brain.clear_intent()

/// No rock in view: step outside the outpost, or wander the surface once out there.
/datum/npc_borg_job/miner/proc/explore_asteroid()
	if(npc_turf_in_outpost(get_turf(body)))
		var/turf/outside = npc_find_asteroid_exit(outpost_turf, NPC_ASTEROID_RADIUS)
		if(!outside)
			brain.actor.fail("no asteroid exit reachable from the outpost")
			return
		brain.set_intent(new /datum/npc_intent("explore", outside, "walk out to the asteroid"))
		brain.actor.walk_to_turf(outside)
		if(stopped())
			return
		brain.clear_intent()
		return

	// Outside, but nothing in sight: head for the edge of the unmined field (rock turfs)
	// and dig in. A cleared asteroid is large; random hops never leave it. The bounded
	// scan is reused for a while: the field edge does not move between two thinks.
	var/turf/edge
	if(istype(explore_target, /turf/unsimulated/mineral) && !explore_target.gcDestroyed && world.time - explore_target_time <= NPC_ROCK_CACHE_TICKS)
		edge = explore_target
	else
		edge = npc_find_rock_edge(get_turf(body), NPC_ROCK_SCAN_RADIUS, brain.memory)
		if(istype(edge, /turf/unsimulated/mineral))
			explore_target = edge
			explore_target_time = world.time
	if(edge)
		if(brain.memory.is_blacklisted(edge))
			edge = null
		else
			brain.set_intent(new /datum/npc_intent("explore", edge, "head for the rock field"))
			var/walked = brain.actor.walk_to_turf(edge)
			if(!walked && !stopped())
				// A face that cannot be walked to (across space, behind the hull) is a dead
				// end: drop the cache and remember it so the next think re-scans/escalates.
				brain.memory.note_unreachable(edge)
				explore_target = null
			if(stopped())
				return
			brain.clear_intent()
			return

	// No rock anywhere in range. Do not hop around the surface (that walked the unit into
	// an empty asteroid pocket and stalled it): widen the search for a real rock face, then
	// go home and stand by if the asteroid around the outpost is exhausted.
	var/turf/face = npc_find_rock_face_in_areas(outpost_z, get_turf(body), NPC_EXPLORE_WIDE_RADIUS, brain.memory)
	if(face && !brain.memory.is_blacklisted(face))
		brain.set_intent(new /datum/npc_intent("explore", face, "head for rock elsewhere on the asteroid"))
		var/arrived = brain.actor.travel_to(face, brain.access_key)
		if(!arrived && !stopped() && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
			brain.memory.note_unreachable(face)
		if(stopped())
			return
		brain.clear_intent()
		return

	if(!area_exhausted)
		area_exhausted = TRUE
		message_admins("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] found no reachable rock near the outpost; returning to stand by.")
	// Unload what the satchel carries, then go home; step_at_station halts at the dock.
	if(box_amount() > 0 || satchel_amount() > 0)
		phase = MINER_PHASE_UNLOAD
		return
	phase = MINER_PHASE_TO_STATION

/*
	Unloading at the map's processing line.
*/

/// The switch that actually controls the conveyor at the unloading machine's output.
///
/// Matching by id, not by "nearest switch": a map can carry several conveyor switches in
/// the same wing, and flipping the wrong one leaves the line dead while the unit believes
/// it is running. Cached once matched.
/datum/npc_borg_job/miner/proc/line_switch()
	if(line_switch_cache && !line_switch_cache.gcDestroyed)
		return line_switch_cache
	line_switch_cache = npc_find_line_switch(endpoint)
	return line_switch_cache

/// A belt left switched off at roundstart never reaches the processor. Upstream's
/// attack_hand cycles 0 -> +1 -> 0 (or -1 first when last_pos is negative), so only
/// position 1 is the forward line; click until it is, with a named cap.
/// Returns TRUE when the line is running forward (or the map has no switch to operate).
/datum/npc_borg_job/miner/proc/ensure_line_on()
	var/obj/machinery/conveyor_switch/S = line_switch()
	if(!S)
		if(!switch_warned)
			switch_warned = TRUE
			brain.actor.fail("no conveyor switch controls the processing line")
			message_admins("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] found no conveyor switch for the processing line.")
		return TRUE
	if(S.position == 1)
		switch_tries = 0
		return TRUE
	if(!npc_in_reach(body, S))
		brain.actor.approach(S)
		return FALSE
	if(switch_tries >= NPC_LINE_SWITCH_TRIES)
		switch_tries = 0
		brain.actor.fail("the line's conveyor switch will not stay forward (position [S.position])")
		return TRUE
	// A player borg clicking with an active drill goes to `attackby`, and the switch's
	// attackby only reacts to a wrench (conveyor2.dm:559); `attack_hand` (conveyor2.dm:519)
	// is the empty-hand click. Deactivate the module first, the state a player gets by
	// pressing the module hotkey, then click the switch.
	body.module_active = null
	S.attack_hand(body)
	switch_tries++
	return S.position == 1

/// Drags the box one step along a real route toward `dest`. This is the player action:
/// `Move_Pulled` is what `/client/MouseDrop` calls, and it steps an unanchored movable with
/// the game's own checks (`mob_movement.dm:571`). A bare `step()` could move anchored or
/// locked boxes. The route comes from the unit's own A* so the box goes around walls
/// instead of into them.
/datum/npc_borg_job/miner/proc/move_box(var/turf/dest)
	if(!ore_box || ore_box.gcDestroyed || !dest)
		brain.actor.last_error = "no ore box to drag"
		return FALSE
	if(body.pulling != ore_box)
		body.start_pulling(ore_box)
		if(body.pulling != ore_box)
			return box_pull_failed("the unit cannot get a grip on the ore box")
		brain.actor.last_error = "taking hold of the ore box"
		return FALSE
	if(!npc_in_reach(body, ore_box))
		brain.actor.last_error = "the unit is not beside the ore box"
		return FALSE
	var/turf/box_turf = get_turf(ore_box)
	if(!box_turf || box_turf == dest)
		return TRUE
	var/list/box_path = npc_find_path(ore_box, dest, NPC_PATH_NODE_LIMIT, body)
	if(!length(box_path))
		return box_pull_failed("no route for the ore box to the line")
	var/turf/next_turf = box_path[1]
	var/dir = get_dir(box_turf, next_turf)
	if(!dir || (dir & (dir - 1)))
		brain.actor.last_error = "the box route needs a diagonal drag"
		return FALSE
	// The player drag (`CtrlMouseDropFrom`, drag_drop.dm:54-83) refuses unless the user is
	// conscious and adjacent to the destination turf. Reposition first, then drag.
	if(body.incapacitated() || !body.Adjacent(next_turf))
		if(body.pulling)
			body.stop_pulling()
		var/turf/spot = npc_find_side_turf(next_turf, box_turf)
		if(spot == dest)
			spot = null
		if(!spot)
			spot = npc_find_adjacent_turf(next_turf, box_turf, dest, body)
		if(spot && get_turf(body) != spot)
			brain.actor.walk_to_turf(spot)
		brain.actor.last_error = "repositioning beside the box's next tile"
		return FALSE
	if(next_turf == get_turf(body))
		// The path treats mobs as passable, but a box cannot be dragged into the unit's
		// own square: step aside first (the drag may follow, and the next think re-paths).
		var/turf/aside = npc_find_side_turf(get_turf(body), next_turf)
		if(aside)
			brain.actor.walk_to_turf(aside)
		brain.actor.last_error = "stepping out of the box's next tile"
		return FALSE
	// A closed airlock blocks the box. The player path for a borg is walking into it
	// (`door.dm:115 Bumped -> bump_open -> allowed(user) -> open()`); no UI click, no open().
	var/atom/blocker = npc_dense_atom(next_turf)
	if(blocker && istype(blocker, /obj/machinery/door))
		var/obj/machinery/door/D = blocker
		if(D.density)
			body.Move(next_turf) // the real bump into the door, adjacent
		brain.actor.last_error = "waiting for the door in front of the box"
		return FALSE
	body.Move_Pulled(next_turf, ore_box)
	if(get_turf(ore_box) == box_turf)
		return box_pull_failed("the ore box will not move")
	pull_failures = 0
	brain.actor.last_error = "-"
	return TRUE

/// Counts consecutive failures to move a box. At the cap the unit tells an admin once and
/// gives the load up instead of grinding against an immovable box forever. The line is
/// marked bad only for this unit, so another unit's box is not taken offline.
/datum/npc_borg_job/miner/proc/box_pull_failed(var/message)
	pull_failures++
	if(pull_failures < NPC_PULL_FAIL_LIMIT)
		return brain.actor.fail(message)
	pull_failures = 0
	if(endpoint && SSnpc_units && SSnpc_units.dispatcher)
		mark_endpoint_bad("could not deliver to the line")
		return FALSE
	if(!pull_warned)
		pull_warned = TRUE
		message_admins("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] cannot move an ore box onto the line at ([endpoint_turf ? "[endpoint_turf.x],[endpoint_turf.y],[endpoint_turf.z]" : "?"]); resuming mining.")
	brain.actor.fail("[message]; giving this load up")
	phase = MINER_PHASE_MINE
	return FALSE

/// Marks the current line bad for this unit, tells admins once, and resumes mining while
/// `resolve()` retries later.
/datum/npc_borg_job/miner/proc/mark_endpoint_bad(var/reason)
	if(!endpoint || !SSnpc_units || !SSnpc_units.dispatcher)
		return
	SSnpc_units.dispatcher.mark_endpoint_bad(endpoint, brain)
	if(!endpoint_fail_warned)
		endpoint_fail_warned = TRUE
		message_admins("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] [reason] at ([endpoint_turf ? "[endpoint_turf.x],[endpoint_turf.y]" : "?"]); trying another line.")
	resolved = FALSE
	endpoint = null
	endpoint_turf = null
	line_switch_cache = null
	unload_wait = 0
	unload_timeouts = 0
	phase = MINER_PHASE_MINE

/datum/npc_borg_job/miner/proc/step_unload()
	if(body.z != outpost_z)
		phase = MINER_PHASE_TO_OUTPOST
		return
	// Another unit's box on the input blocks ours: wait for it to leave, then haul. No
	// shared stash: each unit fills only its own pulled box through auto-fill.
	var/obj/structure/ore_box/line_box = endpoint_turf ? (locate(/obj/structure/ore_box) in endpoint_turf) : null
	if(line_box && line_box != ore_box)
		line_busy_waits++
		if(line_busy_waits >= NPC_LINE_BUSY_WAITS)
			line_busy_waits = 0
			mark_endpoint_bad("the line input stayed occupied")
		return
	line_busy_waits = 0
	if(!ore_box || ore_box.gcDestroyed)
		ore_box = npc_find_ore_box_near(outpost_turf, outpost_z, brain)
		if(!ore_box)
			brain.actor.fail("no ore box on the outpost z-level")
			return
		haul_last_dist = NPC_UNREACHABLE_DISTANCE
		haul_stall_ticks = 0
		npc_claim_box(ore_box, brain)

	// Get the box onto the line's input turf. It stays there between loads. Boxes move the
	// way a player moves one: pull it and walk the drag (Move_Pulled is the proc the mouse
	// drag uses), never a bare step().
	var/turf/box_turf = get_turf(ore_box)
	if(box_turf != endpoint_turf)
		// Progress watchdog: a box that does not get closer within NPC_HAUL_STALL_TICKS
		// goes through the same failure cap as a refused drag, so a blocked haul ends in
		// an admin message instead of an endless orbit.
		var/box_dist = get_dist(box_turf, endpoint_turf)
		if(box_dist < haul_last_dist)
			haul_last_dist = box_dist
			haul_stall_ticks = 0
		else
			haul_stall_ticks++
		if(haul_stall_ticks > NPC_HAUL_STALL_TICKS)
			haul_stall_ticks = 0
			haul_last_dist = NPC_UNREACHABLE_DISTANCE
			box_pull_failed("the ore box stopped making progress")
			return
		if(!npc_in_reach(body, ore_box))
			var/turf/beside = npc_find_side_turf(box_turf, endpoint_turf)
			if(beside)
				brain.actor.walk_to_turf(beside)
			else
				brain.actor.approach(ore_box)
			return
		if(get_dist(box_turf, endpoint_turf) <= NPC_BOX_PUSH_DISTANCE)
			// Last couple of tiles: the mouse-drag the client uses, so the box can enter a
			// dead-end input the unit cannot stand on.
			move_box(endpoint_turf)
			if(stopped())
				return
			return
		// Long haul: pull it by walking to the free side of the line. The walk opens the
		// outpost airlocks and the engine drags the box along behind (living.dm:735).
		if(body.pulling != ore_box)
			body.start_pulling(ore_box)
			return
		var/turf/pull_to = npc_find_side_turf(endpoint_turf, box_turf)
		if(!pull_to)
			pull_to = npc_standable_near(endpoint_turf)
		if(pull_to && get_turf(body) != pull_to)
			brain.actor.travel_to(pull_to, brain.access_key)
		return

	// Once the box is on the input, let go FIRST: walking to the switch while pulling would
	// drag the box off the line (Metaclub's switch is 5 tiles away).
	if(body.pulling)
		body.stop_pulling()
	if(!ensure_line_on())
		return
	var/obj/item/weapon/storage/bag/ore/auto/B = bag()
	if(B && length(B.contents))
		// Adjacent fallback only: with auto-fill this is what the last move left behind.
		if(!stash_at(ore_box))
			return

	// Wait for the unloading machine to empty the box.
	if(length(ore_box.stored_ores))
		unload_wait++
		if(unload_wait >= NPC_UNLOAD_WAIT)
			unload_wait = 0
			unload_timeouts++
			brain.actor.fail("the ore box did not empty at the line")
			if(unload_timeouts >= NPC_UNLOAD_TIMEOUTS)
				mark_endpoint_bad("the line did not empty the box")
		return
	unload_wait = 0
	unload_timeouts = 0
	failures = 0
	phase = pick_next_phase()

/// Adjacent fallback: empties the satchel into a box the unit is already touching. The
/// walk-over auto-fill is the main path; this never walks to a distant box (no remote
/// stash). TRUE when the stash happened (or there was nothing to stash).
/datum/npc_borg_job/miner/proc/stash_at(var/obj/structure/ore_box/box)
	if(!box || box.gcDestroyed)
		return FALSE
	var/obj/item/weapon/storage/bag/ore/auto/B = bag()
	if(!B || !length(B.contents))
		return TRUE
	if(!npc_in_reach(body, box))
		return FALSE
	stash_into_box(box)
	return TRUE

/datum/npc_borg_job/miner/proc/pick_next_phase()
	if(brain.should_recharge())
		return MINER_PHASE_TO_STATION
	return MINER_PHASE_MINE

/datum/npc_borg_job/miner/proc/release_ore_box()
	if(body.pulling)
		body.stop_pulling()

/*
	Recharge routing (called by the brain while the cell is low).
*/

/datum/npc_borg_job/miner/at_recharge_area()
	// Aboard the docked shuttle the unit is not "at the station" for pathing purposes.
	return body && station_z && body.z == station_z && !crew_on_shuttle()

/// The station is the home z-level for dock replacement.
/datum/npc_borg_job/miner/home_z()
	return station_z ? station_z : (body ? body.z : 0)

/// A threatened unit falls back to the outpost dock (the same place it boards from).
/datum/npc_borg_job/miner/retreat_turf()
	return outpost_dock_turf || outpost_turf || station_dock_turf

/datum/npc_borg_job/miner/route_to_recharge()
	// A low cell beats an unresolved line: navigate to the dock regardless.
	if(!station_port)
		find_ports()
	if(station_port && !station_dock_turf)
		station_dock_turf = npc_turf_near_port(station_port)
	if(outpost_port && !outpost_dock_turf)
		outpost_dock_turf = npc_turf_near_port(outpost_port)
	ride_to_station()

/datum/npc_borg_job/miner/on_recharged()
	failures = 0
	phase = MINER_PHASE_TO_OUTPOST

/*
	Map helpers. Type-based, never coordinate-based.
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
			if(cached_input && !istype(cached_input, /turf/space) && npc_input_usable(cached_input))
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
			if(!input_turf || istype(input_turf, /turf/space) || !npc_input_usable(input_turf))
				continue
			var/dist = from ? get_dist(from, input_turf) : 0
			candidates += list(list(M, input_turf, dist))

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
	var/atom/opener = claimant ? claimant:body : null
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
		for(var/i = limit + 1 to length(candidates))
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

/// Length of the walking route between two turfs, using a throwaway movable and the unit
/// as the door opener. Non-sleeping (local A*), so it is safe inside the subsystem fire.
/proc/npc_endpoint_path_length(var/turf/from, var/turf/goal, var/atom/opener = null)
	if(!from || !goal)
		return NPC_UNREACHABLE_DISTANCE
	var/obj/item/probe = new /obj/item(from)
	// A local A* only: get_walkable_path_to() stoplags, and this runs inside the subsystem
	// fire. The bounded local search is enough to rank line candidates.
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

/// TRUE when a box can legally be delivered to this input: there is a cardinal staging
/// tile S for the box, and a standing tile U (cardinal or diagonal, not S or the input)
/// that is Adjacent() to the input under the corner rule with S treated dense. Mirrors
/// /turf/Adjacent (adjacent.dm:36-72) without moving anything.
/proc/npc_input_usable(var/turf/input)
	if(!input || npc_raw_asteroid(input))
		return FALSE
	for(var/sdir in cardinal)
		var/turf/S = get_step(input, sdir)
		if(!S || npc_raw_asteroid(S) || !npc_turf_free(S))
			continue
		for(var/udir in alldirs)
			var/turf/U = get_step(input, udir)
			if(!U || U == S || U == input || !npc_turf_free(U))
				continue
			if(udir & (udir - 1))
				// Diagonal U: at least one of the two orthogonal tiles must be passable.
				// The staging tile S is where the box sits: treat it as dense.
				var/passable = FALSE
				for(var/d in NPC_ORTHOGONALS_OF(udir))
					var/turf/T = get_step(input, d)
					if(!T || T == S || T.density || !npc_turf_free(T))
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
	for(var/obj/structure/ore_box/B in range(NPC_ORE_BOX_RADIUS, around))
		if(B.z != z)
			continue
		if(istype(get_area(B), /area/shuttle))
			continue
		if(npc_box_taken(B, claimant))
			continue
		if(!best || get_dist(around, B) < get_dist(around, best))
			best = B
	return best

/// A walkable turf beside a docking port, outside the shuttle, never the asteroid surface
/// (which is vacuum for a crewmember, and where the port tile itself is a closed airlock).
/proc/npc_turf_near_port(var/obj/docking_port/destination/D)
	if(!D)
		return null
	var/turf/base = get_turf(D)
	if(!base)
		return null
	var/turf/best
	for(var/turf/T in range(NPC_PORT_SEARCH_RADIUS, base))
		if(T.z != base.z || T == base)
			continue
		if(istype(get_area(T), /area/shuttle))
			continue
		if(istype(get_area(T), /area/mine/explored) || istype(get_area(T), /area/mine/unexplored))
			continue
		if(istype(T, /turf/space))
			continue
		if(!npc_turf_walkable(T) || npc_turf_has_door(T))
			continue
		if(!best || get_dist(base, T) < get_dist(base, best))
			best = T
	if(best)
		return best
	var/turf/fallback = npc_standable_near(base)
	return (fallback && !npc_turf_has_door(fallback)) ? fallback : null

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

/// TRUE when the turf is inside a mining outpost wing.
/proc/npc_turf_in_outpost(var/turf/T)
	if(!T)
		return FALSE
	var/area/A = get_area(T)
	return istype(A, /area/mine/production) || istype(A, /area/mine/living_quarters) || istype(A, /area/mine/eva)

/// The line's input turf when a box can be staged there, or null when the input is sealed.
/proc/npc_line_stage_turf(var/obj/machinery/mineral/unloading_machine/M)
	if(!M)
		return null
	var/turf/input = npc_unloader_input_turf(M)
	if(!npc_input_usable(input))
		return null
	return input

/// A free cardinal tile beside `around`, never `avoid`. Used to stand next to a box without
/// occupying the tile the box is destined for.
/proc/npc_find_side_turf(var/turf/around, var/turf/avoid)
	if(!around)
		return null
	for(var/dir in cardinal)
		var/turf/N = get_step(around, dir)
		if(!N || N == avoid || !npc_turf_free(N))
			continue
		return N
	return null

/// A free tile adjacent (cardinal or diagonal) to `around`, not `avoid` or `avoid2`.
/// Diagonal standing tiles are allowed because the player drag only needs `Adjacent()`.
/proc/npc_find_adjacent_turf(var/turf/around, var/turf/avoid = null, var/turf/avoid2 = null, var/atom/movable/mover = null)
	if(!around)
		return null
	for(var/turf/N in range(1, around))
		if(!N || N == around || N == avoid || N == avoid2)
			continue
		// The player drag requires usr.Adjacent(destination): corners count (adjacent.dm).
		if(!N.Adjacent(around))
			continue
		if(mover && N == get_turf(mover))
			return N // the unit's own tile is a valid standing tile
		if(!npc_turf_free(N))
			continue
		return N
	return null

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

/// A walkable tile beside a mineral face in the mine areas, nearest to `from` within
/// `radius`. Used when the local view has no rock left; the empty asteroid floor is not a
/// target, only an actual rock face is.
/proc/npc_find_rock_face_in_areas(var/z, var/turf/from, var/radius, var/datum/npc_memory/memory = null)
	if(!from)
		return null
	var/turf/best
	for(var/area/mine/A in areas)
		for(var/turf/T in A.contents)
			if(T.z != z || !istype(T, /turf/unsimulated/mineral))
				continue
			var/turf/N = npc_standable_near(T)
			if(!N || istype(N, /turf/space))
				continue
			if(memory && memory.is_blacklisted(N))
				continue
			var/d = get_dist(from, N)
			if(d > radius)
				continue
			if(!best || d < get_dist(from, best))
				best = N
	return best

/// The first walkable non-rock turf that touches rock, nearest first. The map marks the
/// unmined field as rock turfs; the unit walks to the edge of that field and digs in.
/proc/npc_find_rock_edge(var/turf/around, var/radius, var/datum/npc_memory/memory = null)
	if(!around)
		return null
	var/turf/best
	for(var/turf/T in range(radius, around))
		if(!istype(T, /turf/unsimulated/mineral))
			continue
		for(var/dir in cardinal)
			var/turf/N = get_step(T, dir)
			if(!N || N.density || istype(N, /turf/space) || !npc_turf_free(N))
				continue
			if(memory && memory.is_blacklisted(N))
				continue
			if(!best || get_dist(around, N) < get_dist(around, best))
				best = N
			break
	return best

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

/// Empties the satchel into an ore box with the same two operations the box's own
/// attackby() uses. It is written here because that proc dereferences `usr` (the client
/// global), which is null on a server-side call.
/datum/npc_borg_job/miner/proc/stash_into_box(var/obj/structure/ore_box/box)
	var/obj/item/weapon/storage/bag/ore/auto/B = bag()
	if(!box || !B)
		return FALSE
	var/moved = FALSE
	for(var/obj/item/stack/ore/O in B.contents.Copy())
		if(!box.try_add_ore(O))
			continue
		B.remove_from_storage(O, get_turf(box))
		qdel(O)
		moved = TRUE
	return moved