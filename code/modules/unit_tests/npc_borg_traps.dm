/*
	NPC towing traps: every trap the acceptance gates found, rebuilt as a small synthetic layout
	so the decision that keeps units out of it stays pinned. One datum per trap.
*/

/// Trap 1: the Bagel line leaf. A dock beside the console left a tile with one exit; neither the
/// deliver step-away nor the dock rule may enter or create it.
/datum/unit_test/npc_borg_trap_line_leaf/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 5)
	var/turf/base = locate(bx, by, bz)
	var/turf/leaf = locate(bx + 1, by, bz)
	var/turf/from = locate(bx - 1, by, bz)
	if(!base || !leaf || !from)
		fail("no test turfs")
		return
	// The straight step-away tile keeps one way out: walls north and east, open only south.
	for(var/turf/W in list(locate(bx + 2, by, bz), locate(bx + 1, by + 1, bz)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/mob/living/silicon/robot/npc_unit/U = new(base)
	var/turf/step = npc_step_away_from(U, from)
	if(!step)
		fail("no step-away tile was found")
	else if(step == leaf)
		fail("the deliver step-away entered the one-exit leaf")
	qdel(U)
	// The dock rule refuses a pad whose stand tile would keep one exit once the dock is dense.
	var/area/mine/production/OP = new()
	var/list/record = list()
	for(var/dx = -5 to 5)
		for(var/dy = -5 to 5)
			npc_test_make(locate(bx + dx, by + dy, bz), /turf/simulated/floor, OP, record)
	var/turf/candidate = locate(bx + 2, by, bz)
	for(var/turf/W in list(locate(bx + 1, by + 1, bz), locate(bx + 3, by + 1, bz)))
		if(W)
			npc_test_make(W, /turf/simulated/wall, OP, record)
	var/mob/living/silicon/robot/npc_unit/U2 = new(base)
	var/list/avoid = list()
	for(var/dx = -2 to 2)
		for(var/dy = -2 to 2)
			var/turf/A = locate(bx + dx, by + dy, bz)
			if(A && A != candidate)
				avoid += A
	var/turf/pad = npc_find_outpost_dock_spot(U2, base, avoid, base)
	if(!pad)
		fail("no dock pad was found")
	else if(pad == candidate)
		fail("the dock rule created a one-exit leaf pad")
	qdel(U2)
	npc_test_restore(record, OP)
	npc_test_clear(T, 5)

/// Trap 2: a 1-wide tunnel with the box behind the unit is still a valid release spot.
/datum/unit_test/npc_borg_trap_tunnel_tow/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 4)
	var/turf/box_t = locate(bx, by, bz)
	var/turf/here = locate(bx + 1, by, bz)
	if(!box_t || !here)
		fail("no test turfs")
		return
	// The tunnel: walls north and south, a wall closing the end behind the box.
	for(var/turf/W in list(locate(bx, by - 1, bz), locate(bx + 1, by - 1, bz), locate(bx, by + 1, bz), locate(bx + 1, by + 1, bz), locate(bx - 1, by, bz)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	if(!J.ore_box || J.body.pulling != J.ore_box)
		fail("test setup: the box is not being towed")
		return
	if(!npc_can_release_box(J.body, here, box_t))
		fail("the 1-wide tunnel behind the unit was not a release spot")
	else if(!J.park_box() || !J.box_parked)
		fail("the box was not released in the 1-wide tunnel")
	qdel(J.ore_box)
	qdel(J.body)
	npc_test_clear(T, 4)

/// Trap 3: the Metaclub port pocket (windows north and south, an airlock east) is narrow, so the
/// box is parked before the unit enters.
/datum/unit_test/npc_borg_trap_port_pocket/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 4)
	var/turf/box_t = locate(bx, by, bz)
	var/turf/here = locate(bx + 1, by, bz)
	var/turf/pocket = locate(bx + 2, by, bz)
	if(!box_t || !here || !pocket)
		fail("no test turfs")
		return
	new /obj/structure/window/reinforced(locate(bx + 2, by + 1, bz))
	new /obj/structure/window/reinforced(locate(bx + 2, by - 1, bz))
	new /obj/machinery/door/airlock(locate(bx + 3, by, bz))
	if(npc_open_ground(pocket))
		fail("the port pocket counted as open ground")
		return
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	if(J.body.pulling != J.ore_box)
		fail("test setup: the box is not being towed")
		return
	A.park_before_narrow = TRUE
	A.in_tick = TRUE
	A.begin_path(list(pocket))
	A.step_path(NPC_STEPS_PER_TICK)
	A.in_tick = FALSE
	if(get_turf(J.body) != pocket)
		fail("the unit did not enter the pocket ([get_turf(J.body)])")
	else if(J.body.pulling)
		fail("the unit entered the port pocket still towing its box")
	qdel(J.ore_box)
	qdel(J.body)
	npc_test_clear(T, 4)

/// Trap 4: a box beside a machine and a window, with a door as the unit's exit, is releasable.
/datum/unit_test/npc_borg_trap_machine_window_tile/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 4)
	var/turf/box_t = locate(bx, by, bz)
	var/turf/here = locate(bx + 1, by, bz)
	if(!box_t || !here)
		fail("no test turfs")
		return
	new /obj/machinery/mineral/processing_unit(locate(bx, by + 1, bz))
	new /obj/structure/window/reinforced(locate(bx - 1, by, bz))
	new /obj/machinery/door/airlock(locate(bx + 1, by + 1, bz))
	for(var/turf/W in list(locate(bx, by - 1, bz), locate(bx + 2, by, bz), locate(bx + 1, by - 1, bz)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	if(!J.ore_box || J.body.pulling != J.ore_box)
		fail("test setup: the box is not being towed")
		return
	if(!npc_can_release_box(J.body, here, box_t))
		fail("the machine and window tile beside a door exit was not releasable")
	else if(!J.park_box() || !J.box_parked)
		fail("the box was not released beside the machine and window")
	qdel(J.ore_box)
	qdel(J.body)
	npc_test_clear(T, 4)

/// Trap 5: a running conveyor is never a release spot.
/datum/unit_test/npc_borg_trap_running_belt/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/here = get_step(T, EAST)
	var/turf/box_t = T
	var/obj/machinery/conveyor/C = new(box_t)
	C.operating = 1
	C.stat = 0
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	if(!J.ore_box || J.body.pulling != J.ore_box)
		fail("test setup: the box is not being towed")
		return
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	if(npc_can_release_box(J.body, here, box_t))
		fail("a running conveyor counted as a release spot")
	else if(J.park_box())
		fail("the box was released on a running conveyor")
	A.in_tick = FALSE
	qdel(J.ore_box)
	qdel(J.body)
	qdel(C)
	npc_test_clear(T, 3)

/// Trap 6: a unit whose own tile has no exit but the box's tile is never released there.
/datum/unit_test/npc_borg_trap_no_unit_exit/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 3)
	var/turf/here = locate(bx, by, bz)
	var/turf/box_t = locate(bx, by - 1, bz)
	if(!here || !box_t)
		fail("no test turfs")
		return
	for(var/turf/W in list(locate(bx, by + 1, bz), locate(bx + 1, by, bz), locate(bx - 1, by, bz)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	if(!J.ore_box || J.body.pulling != J.ore_box)
		fail("test setup: the box is not being towed")
		return
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	if(npc_can_release_box(J.body, here, box_t))
		fail("a unit with no exit but the box's tile counted as releasable")
	else if(J.park_box())
		fail("the box was released where the unit had no exit")
	A.in_tick = FALSE
	qdel(J.ore_box)
	qdel(J.body)
	npc_test_clear(T, 3)

/*
	Case 7: shared line input contention. Two full boxes reach one input; the second unit holds
	off outside the approach and takes its turn, with no blocked-input failure and no abandon.
*/
/datum/unit_test/npc_borg_trap_shared_input/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 7)
	var/turf/input = locate(T.x + 3, T.y, T.z)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/datum/npc_borg_job/miner/A = npc_test_miner(locate(T.x - 2, T.y, T.z), locate(T.x - 3, T.y, T.z), MINER_STATE_HAUL)
	var/datum/npc_borg_job/miner/B = npc_test_miner(locate(T.x - 2, T.y + 1, T.z), locate(T.x - 3, T.y + 1, T.z), MINER_STATE_HAUL)
	for(var/datum/npc_borg_job/miner/J in list(A, B))
		J.endpoint = M
		J.endpoint_turf = input
		J.ore_box.stored_ores[/obj/item/stack/ore/iron] = NPC_BOX_FULL_AMOUNT
		J.brain.actor.in_tick = TRUE
	A.st_haul()
	if(!A.holds_line_claim())
		fail("the first unit did not claim the shared input")
		return
	B.st_haul()
	if(B.holds_line_claim())
		fail("the second unit took the shared input while it was held")
	if(findtext(B.brain.actor.last_error, "cannot leave the line input") != 0)
		fail("the waiting unit reported a blocked input ([B.brain.actor.last_error])")
	if(B.brain.actor.goal_abandoned(input))
		fail("the waiting unit abandoned the shared input")
	A.ore_box.forceMove(input)
	A.set_state(MINER_STATE_GET_BOX)
	B.st_haul()
	if(!B.holds_line_claim())
		fail("the second unit did not claim the input after the first left")
	for(var/datum/npc_borg_job/miner/J in list(A, B))
		J.brain.actor.in_tick = FALSE
		qdel(J.ore_box)
		qdel(J.body)
	qdel(M)
	npc_test_clear(T, 7)
