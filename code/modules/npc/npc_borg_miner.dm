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
	/// Failure counters so a broken cycle does not loop silently.
	var/failures = 0
	/// Ticks spent waiting for the box to empty.
	var/unload_wait = 0
	/// Last reported setup problem, to avoid log spam.
	var/last_setup_error = null

/datum/npc_borg_job/miner/Destroy()
	station_port = null
	outpost_port = null
	endpoint = null
	endpoint_turf = null
	station_dock_turf = null
	consoles = null
	ore_box = null
	last_rock = null
	return ..()

/datum/npc_borg_job/miner/trace_job()
	return "miner"

/datum/npc_borg_job/miner/trace_phase()
	return phase

/*
	Resolution.
*/

/// Finds the two mining ports, the outpost floor, the processing line and the station
/// dock turf. Returns TRUE when the job can run.
/datum/npc_borg_job/miner/proc/resolve()
	if(resolved)
		return station_port && outpost_port && outpost_turf && endpoint && station_dock_turf
	resolved = TRUE
	var/datum/shuttle/mining/S = mining_shuttle
	if(!S)
		return FALSE
	for(var/obj/docking_port/destination/D in S.docking_ports)
		if(findtext(D.areaname, "outpost"))
			outpost_port = D
		else
			station_port = D
	if(station_port)
		station_z = station_port.z
	if(outpost_port)
		outpost_z = outpost_port.z
	if(outpost_z)
		outpost_turf = npc_find_walkable_turf_in_areas(list(/area/mine/production, /area/mine/living_quarters, /area/mine/eva), outpost_z)
		endpoint = npc_find_processing_endpoint(outpost_z)
		if(endpoint)
			endpoint_turf = npc_unloader_input_turf(endpoint)
	if(station_port)
		station_dock_turf = npc_turf_near_port(station_port)
	return station_port && outpost_port && outpost_turf && endpoint && station_dock_turf

/datum/npc_borg_job/miner/deploy_check(var/turf/T)
	if(!T)
		return "no spawn turf"
	var/datum/shuttle/mining/S = mining_shuttle
	if(!S)
		return "no mining shuttle on this map"
	var/obj/docking_port/destination/station = null
	var/obj/docking_port/destination/outpost = null
	for(var/obj/docking_port/destination/D in S.docking_ports)
		if(findtext(D.areaname, "outpost"))
			outpost = D
		else
			station = D
	if(!station)
		return "no station-side mining docking port on this map"
	if(!outpost)
		return "no outpost-side mining docking port on this map"
	if(T.z != station.z)
		return "unit must deploy on the station z-level ([station.z]); this turf is z[T.z]"
	if(!npc_find_walkable_turf_in_areas(list(/area/mine/production, /area/mine/living_quarters, /area/mine/eva), outpost.z))
		return "no walkable outpost floor on this map"
	if(!npc_find_processing_endpoint(outpost.z))
		return "no ore processing line (unloading machine next to a processor) on this map"
	if(!npc_find_ore_box_near(npc_find_walkable_turf_in_areas(list(/area/mine/production, /area/mine/living_quarters, /area/mine/eva), outpost.z), outpost.z))
		return "no ore box on the outpost z-level"
	if(!npc_turf_near_port(station))
		return "no walkable turf beside the station mining dock"
	return null

/datum/npc_borg_job/miner/work()
	if(!resolve())
		if(last_setup_error != "unresolved")
			last_setup_error = "unresolved"
			brain.actor.fail("the mining loop cannot be resolved on this map")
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

/// A free walkable turf of the shuttle on the body's z-level.
/datum/npc_borg_job/miner/proc/shuttle_turf()
	if(!mining_shuttle)
		return null
	var/turf/best
	for(var/area/A in mining_shuttle.linked_areas)
		for(var/turf/T in A.contents)
			if(T.z != body.z || !npc_turf_free(T))
				continue
			if(!best || get_dist(body, T) < get_dist(body, best))
				best = T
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

/// The same calls the console UI makes: pick a port, call try_move.
/datum/npc_borg_job/miner/proc/call_shuttle(var/obj/docking_port/destination/target)
	if(!mining_shuttle || !target)
		return FALSE
	if(mining_shuttle.destination_port)
		return FALSE // already moving
	if(mining_shuttle.current_port == target)
		return TRUE
	var/obj/machinery/computer/shuttle_control/mining/C = shuttle_console()
	if(!C)
		brain.actor.fail("no shuttle console in reach on this side")
		return FALSE
	if(get_dist(body, C) > NPC_REACH)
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
	return TRUE

/// Rides toward the outpost. Returns TRUE once the body stands at the outpost side.
/datum/npc_borg_job/miner/proc/ride_to_outpost()
	if(crew_on_shuttle())
		if(mining_shuttle.destination_port)
			return FALSE // in transit
		if(mining_shuttle.current_port == outpost_port)
			var/turf/off = npc_turf_near_port(outpost_port)
			return off && brain.actor.walk_to_turf(off)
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
			return brain.actor.travel_to(station_dock_turf, brain.access_key) && body.z == station_z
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
		var/turf/prep = npc_turf_near_port(outpost_port)
		if(prep)
			brain.actor.walk_to_turf(prep)
		return FALSE
	var/turf/board = shuttle_turf()
	if(!board)
		brain.actor.fail("no free turf inside the shuttle")
		return FALSE
	brain.actor.walk_to_turf(board)
	return FALSE

/datum/npc_borg_job/miner/proc/at_station_dock()
	return station_dock_turf && get_dist(body, station_dock_turf) <= NPC_REACH

/datum/npc_borg_job/miner/proc/at_outpost_dock()
	var/turf/prep = npc_turf_near_port(outpost_port)
	return prep && get_dist(body, prep) <= NPC_REACH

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
		B.attack_self(body)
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

/// Full load: enough ore that a trip to the line pays for itself.
/datum/npc_borg_job/miner/proc/satchel_full()
	return satchel_amount() >= NPC_SATCHEL_FULL_AMOUNT

/// Nearest visible rock the unit can reach. An ore face wins; plain rock is the fallback,
/// and among plain faces it takes the one that moves the unit toward the nearest ore turf
/// in a bounded scan: a miner tunnels at the vein, not at random.
/datum/npc_borg_job/miner/proc/find_rock()
	var/turf/unsimulated/mineral/ore
	var/list/faces = list()
	for(var/turf/unsimulated/mineral/M in view(NPC_VIEW_RANGE, body))
		if(M.busy || brain.memory.is_blacklisted(M))
			continue
		// Gibtonite reads as an ore deposit on the scanner and refuses the drill: never a
		// dig target, and never an aim point for a tunnel.
		if(istype(M, /turf/unsimulated/mineral/gibtonite))
			brain.memory.note_unreachable(M)
			continue
		if(!npc_standable_near(M))
			continue
		faces += M
		if(!M.GetScanState())
			continue
		if(!ore || get_dist(body, M) < get_dist(body, ore))
			ore = M
	if(ore || !length(faces))
		return ore
	var/turf/unsimulated/mineral/target = npc_find_ore_rock_near(get_turf(body), NPC_ROCK_SCAN_RADIUS)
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
	if(satchel_full())
		phase = MINER_PHASE_UNLOAD
		return

	var/turf/rock = find_rock()
	if(!rock)
		explore_asteroid()
		return

	last_rock = rock
	brain.set_intent(new /datum/npc_intent("mine", rock, "mine rock at ([rock.x],[rock.y])"))
	var/rock_x = rock.x
	var/rock_y = rock.y
	var/rock_z = rock.z
	if(brain.actor.bump_mine(rock))
		// The satchel collects on movement, but the unit may not be able to step onto the
		// newly dug tile (a crowd, a wall of ore). Ask the loader to collect from the
		// tile directly: it is the same proc the move event uses.
		var/obj/item/weapon/storage/bag/ore/auto/B = bag()
		var/turf/mined = locate(rock_x, rock_y, rock_z)
		if(B && mined)
			B.auto_collect(mined)
		brain.memory.note_visited(get_turf(body))
		brain.clear_intent()

/// No rock in view: step outside the outpost, or wander the surface once out there.
/datum/npc_borg_job/miner/proc/explore_asteroid()
	if(istype(get_area(body), /area/mine/production) || istype(get_area(body), /area/mine/living_quarters) || istype(get_area(body), /area/mine/eva))
		var/turf/outside = npc_find_asteroid_exit(outpost_turf, NPC_ASTEROID_RADIUS)
		if(!outside)
			brain.actor.fail("no asteroid exit reachable from the outpost")
			return
		brain.set_intent(new /datum/npc_intent("explore", outside, "walk out to the asteroid"))
		brain.actor.walk_to_turf(outside)
		brain.clear_intent()
		return

	// Outside, but nothing in sight: head for the edge of the unmined field (rock turfs)
	// and dig in. A cleared asteroid is large; random hops never leave it.
	var/turf/edge = npc_find_rock_edge(get_turf(body), NPC_ROCK_SCAN_RADIUS)
	if(edge)
		brain.set_intent(new /datum/npc_intent("explore", edge, "head for the rock field"))
		brain.actor.walk_to_turf(edge)
		brain.clear_intent()
		return

	// No rock anywhere in range: hop around the surface without a world sweep.
	var/list/candidates = list()
	for(var/turf/T in view(NPC_VIEW_RANGE, body))
		if(!istype(get_area(T), /area/mine/explored) && !istype(get_area(T), /area/mine/unexplored))
			continue
		if(!npc_turf_free(T) || brain.memory.is_blacklisted(T))
			continue
		candidates += T
	if(!length(candidates))
		return
	var/turf/next = pick(candidates)
	brain.actor.walk_to_turf(next)

/*
	Unloading at the map's processing line.
*/

/// The line's control switch, if the map put one beside the unloading machine.
/datum/npc_borg_job/miner/proc/line_switch()
	for(var/obj/machinery/conveyor_switch/S in range(NPC_LINE_SWITCH_RADIUS, endpoint))
		if(!S.gcDestroyed)
			return S
	return null

/// A belt left switched off at roundstart never reaches the processor: flip the switch the
/// same way a hand does (`attack_hand` does not need a client and is the whole UI here).
/// Returns TRUE when the line is already running.
/datum/npc_borg_job/miner/proc/ensure_line_on()
	var/obj/machinery/conveyor_switch/S = line_switch()
	if(!S || S.position != 0)
		return TRUE
	if(get_dist(body, S) > NPC_REACH)
		brain.actor.approach(S)
		return FALSE
	S.attack_hand(body)
	return S.position != 0

/datum/npc_borg_job/miner/proc/step_unload()
	if(body.z != outpost_z)
		phase = MINER_PHASE_TO_OUTPOST
		return
	if(!ensure_line_on())
		return
	if(!ore_box || ore_box.gcDestroyed)
		ore_box = npc_find_ore_box_near(outpost_turf, outpost_z)
		if(!ore_box)
			brain.actor.fail("no ore box on the outpost z-level")
			return

	// Get the box onto the line's input turf. It stays there between loads. The unit must
	// never stand on the input turf: on Box it is a one-tile alcove, and a mob parked
	// there blocks both the box and itself.
	var/turf/box_turf = get_turf(ore_box)
	if(box_turf != endpoint_turf)
		if(get_turf(body) == endpoint_turf)
			var/turf/away = npc_find_free_step(endpoint_turf, box_turf)
			if(away)
				brain.actor.walk_to_turf(away)
			else
				brain.actor.fail("the line input is a dead end; cannot step off it")
			return
		if(get_dist(body, ore_box) > NPC_REACH)
			var/turf/beside = npc_find_side_turf(box_turf, endpoint_turf)
			if(beside)
				brain.actor.walk_to_turf(beside)
			else
				brain.actor.approach(ore_box)
			return
		if(get_dist(box_turf, endpoint_turf) <= 1)
			if(body.pulling)
				body.stop_pulling()
				return
			step(ore_box, get_dir(box_turf, endpoint_turf))
			return
		if(get_dist(box_turf, endpoint_turf) <= NPC_BOX_PUSH_DISTANCE)
			// Last couple of tiles: stand behind the box and step it in. Pulling cannot
			// place it here (the unit would have to stand on the input turf).
			if(body.pulling)
				body.stop_pulling()
				return
			var/turf/behind = get_step(box_turf, opposite_dirs[get_dir(box_turf, endpoint_turf)])
			if(!behind || behind == endpoint_turf)
				brain.actor.fail("no turf behind the box to push from")
				return
			if(get_turf(body) != behind)
				if(!npc_turf_free(behind))
					brain.actor.fail("no free turf behind the box to push from")
					return
				brain.actor.walk_to_turf(behind)
				return
			step(ore_box, get_dir(box_turf, endpoint_turf))
			return
		// Further out: pull it to the free side of the line and let the last drag put the
		// box on the input turf. Never walk onto the input itself: on Box it is a one-tile
		// alcove and a unit parked there seals both the box and itself.
		if(body.pulling != ore_box)
			body.start_pulling(ore_box)
			return
		var/turf/pull_to = npc_find_side_turf(endpoint_turf, box_turf)
		if(!pull_to)
			brain.actor.fail("the processing line has no free side to pull a box to")
			return
		if(get_turf(body) != pull_to)
			brain.actor.walk_to_turf(pull_to)
			return
		if(get_dist(box_turf, endpoint_turf) <= 1)
			step(ore_box, get_dir(box_turf, endpoint_turf))
		return

	// Box at the line: empty the satchel into it.
	if(body.pulling)
		body.stop_pulling()
	var/obj/item/weapon/storage/bag/ore/auto/B = bag()
	if(B && length(B.contents))
		stash_into_box(ore_box)
		return

	// Wait for the unloading machine to empty the box.
	if(length(ore_box.stored_ores))
		unload_wait++
		if(unload_wait >= NPC_UNLOAD_WAIT)
			unload_wait = 0
			brain.actor.fail("the ore box did not empty at the line")
		return
	unload_wait = 0
	failures = 0
	phase = pick_next_phase()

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
	return body && station_z && body.z == station_z

/datum/npc_borg_job/miner/route_to_recharge()
	if(!resolve())
		return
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

/// The map's ore processing line: an unloading machine next to a processing unit, on the
/// mining z-level, that loads boxes from a built floor. Nearest pair wins when a map has
/// more than one line.
/proc/npc_find_processing_endpoint(var/z)
	var/obj/machinery/mineral/unloading_machine/best = null
	var/best_dist = NPC_LINE_RADIUS + 1
	for(var/obj/machinery/mineral/processing_unit/P in machines)
		if(P.gcDestroyed || P.z != z)
			continue
		for(var/obj/machinery/mineral/unloading_machine/M in range(NPC_LINE_RADIUS, P))
			if(M.gcDestroyed)
				continue
			// The box goes on the side the machine loads from. Maps also carry unloaders
			// that face the asteroid surface (scenery or a chute); a box line sits on a
			// built floor, so an input turf of space or raw asteroid is not a line.
			var/turf/input_turf = get_step(M, opposite_dirs[M.dir])
			if(!input_turf || istype(input_turf, /turf/space) || istype(input_turf, /turf/unsimulated))
				continue
			var/d = get_dist(M, P)
			if(d < best_dist)
				best_dist = d
				best = M
	return best

/// The turf an unloading machine pulls ore boxes from (see `process()`).
/proc/npc_unloader_input_turf(var/obj/machinery/mineral/unloading_machine/M)
	if(!M)
		return null
	return get_step(M, opposite_dirs[M.dir])

/// Nearest ore box within reach of the outpost floor. Boxes riding the mining shuttle are
/// shuttle cargo: they leave with it, so they are never the outpost's box.
/proc/npc_find_ore_box_near(var/turf/around, var/z)
	if(!around)
		return null
	var/obj/structure/ore_box/best = null
	for(var/obj/structure/ore_box/B in range(NPC_ORE_BOX_RADIUS, around))
		if(B.z != z)
			continue
		if(istype(get_area(B), /area/shuttle))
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
	for(var/turf/T in range(8, base))
		if(T.z != base.z || T == base)
			continue
		if(istype(get_area(T), /area/shuttle))
			continue
		if(istype(get_area(T), /area/mine/explored) || istype(get_area(T), /area/mine/unexplored))
			continue
		if(istype(T, /turf/space))
			continue
		if(!npc_turf_free(T))
			continue
		if(!best || get_dist(base, T) < get_dist(base, best))
			best = T
	return best || npc_standable_near(base)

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

/// A free cardinal step from T that is not `avoid`; a tile next to the box is preferred.
/proc/npc_find_free_step(var/turf/T, var/turf/avoid)
	if(!T)
		return null
	var/turf/fallback
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(!N || N == avoid || !npc_turf_free(N))
			continue
		if(avoid && get_dist(N, avoid) <= 1)
			return N
		if(!fallback)
			fallback = N
	return fallback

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

/// The first walkable non-rock turf that touches rock, nearest first. The map marks the
/// unmined field as rock turfs; the unit walks to the edge of that field and digs in.
/proc/npc_find_rock_edge(var/turf/around, var/radius)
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
			if(!N || N.density)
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