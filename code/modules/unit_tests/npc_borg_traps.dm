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

/*
	Case 8: a box left far behind is not fetched by MINE: the fetch belongs to the dump step.
*/
/datum/unit_test/npc_borg_trap_box_left_far_behind/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 9)
	var/turf/box_t = locate(T.x - (NPC_WORK_RADIUS_FROM_BOX + 2), T.y, T.z)
	if(!box_t)
		fail("no test turf")
		return
	var/obj/structure/ore_box/box = new(box_t)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	J.ore_box = box
	J.box_parked = TRUE
	J.st_mine()
	if(J.state == MINER_STATE_GET_BOX)
		fail("mining fetched a far box: the fetch belongs to the dump step, not to MINE")
	qdel(box)
	qdel(J.body)
	npc_test_clear(T, 9)

/*
	Case 9: a spare box with no route even by digging is not chosen twice.
*/
/datum/unit_test/npc_borg_trap_spare_box_no_route/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/turf/sealed_t = locate(T.x + 2, T.y, T.z)
	var/obj/structure/ore_box/sealed = new(sealed_t)
	// The box seals its only stand tile (east) from the unit, which is walled off on the west.
	for(var/turf/W in list(locate(T.x + 2, T.y - 1, T.z), locate(T.x + 2, T.y + 1, T.z), locate(T.x + 1, T.y, T.z), locate(T.x + 3, T.y - 1, T.z), locate(T.x + 3, T.y + 1, T.z), locate(T.x + 4, T.y, T.z)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/obj/structure/ore_box/spare = new(locate(T.x - 4, T.y, T.z))
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	var/turf/stand = npc_nearest_standable(sealed_t, T)
	if(!stand)
		fail("test setup: the sealed box has no stand tile to remember")
		return
	J.brain.memory.note_unreachable(stand)
	J.brain.memory.note_unreachable(sealed)
	if(npc_find_ore_box_near(T, T.z, J.brain) == sealed)
		fail("the spare box with no route was chosen again")
	qdel(sealed)
	qdel(spare)
	qdel(J.body)
	npc_test_clear(T, 6)

/*
	Case 10: a box behind rock: the unit digs to it.
*/
/datum/unit_test/npc_borg_trap_box_behind_rock/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/turf/rock1 = locate(T.x + 1, T.y, T.z)
	var/turf/rock2 = locate(T.x + 2, T.y, T.z)
	var/turf/rock3 = locate(T.x + 3, T.y, T.z)
	if(!rock1 || !rock2 || !rock3)
		fail("no test turfs")
		return
	for(var/turf/R in list(rock1, rock2, rock3))
		R.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/M = R
		M.busy = FALSE
		M.mineral = null
	for(var/x = T.x + 1 to T.x + 3)
		for(var/y in list(T.y - 1, T.y + 1))
			var/turf/W = locate(x, y, T.z)
			if(W)
				W.ChangeTurf(/turf/simulated/wall)
	var/obj/structure/ore_box/box = new(locate(T.x + 4, T.y, T.z))
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	var/datum/npc_actor/A = J.brain.actor
	if(!npc_turf_diggable(J.body, rock1))
		fail("the rock sealing the box was not diggable")
		return
	if(!length(npc_find_path(J.body, rock3, NPC_PATH_NODE_LIMIT, J.body)))
		fail("no route through the rock to the box")
	A.in_tick = TRUE
	A.begin_path(list(rock1))
	A.step_path(NPC_STEPS_PER_TICK)
	if(!A.digging)
		fail("the unit did not dig the rock in the way")
	A.dig_cancel = TRUE
	A.in_tick = FALSE
	A.stop_walk()
	qdel(box)
	qdel(J.body)
	for(var/x = T.x + 1 to T.x + 3)
		for(var/y in list(T.y - 1, T.y, T.y + 1))
			var/turf/W = locate(x, y, T.z)
			if(W)
				W.ChangeTurf(/turf/simulated/floor)
	npc_test_clear(T, 6)

/*
	Case 11: the walk crossing is walk-only. A step-aside or a parking BFS never treats asteroid
	rock as open; only the dig search's class may dig it.
*/
/datum/unit_test/npc_borg_trap_park_never_into_rock/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 4)
	var/turf/here = locate(bx, by, bz)
	var/turf/box_t = locate(bx - 1, by, bz)
	var/turf/rock = locate(bx + 1, by, bz)
	if(!here || !box_t || !rock)
		fail("no test turfs")
		return
	rock.ChangeTurf(/turf/unsimulated/mineral)
	var/turf/unsimulated/mineral/M = rock
	M.busy = FALSE
	M.mineral = null
	for(var/turf/W in list(locate(bx, by - 1, bz), locate(bx, by + 1, bz)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	if(npc_can_step(J.body, here, rock))
		fail("the walk crossing still passes asteroid rock")
	else if(npc_step_class(J.body, here, rock) != 2)
		fail("the dig class lost the rock the dig search must cross")
	var/turf/spot = npc_nearest_open_ground(J.body, here, box_t)
	if(spot && istype(spot, /turf/unsimulated/mineral))
		fail("the parking search returned a rock tile")
	qdel(J.ore_box)
	qdel(J.body)
	rock.ChangeTurf(/turf/simulated/floor)
	npc_test_clear(T, 4)
