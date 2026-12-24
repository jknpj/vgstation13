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
				avoid.Add(A)
	var/turf/pad = npc_find_outpost_dock_spot(U2, base, avoid, base)
	if(!pad)
		fail("no dock pad was found")
	else if(pad == candidate)
		fail("the dock rule created a one-exit leaf pad")
	qdel(U2)
	npc_test_restore(record, OP)
	npc_test_clear(T, 5)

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
	// The fetch is the dump's: the box is towed to the open ground nearest the work and left there.
	var/turf/face_t = locate(T.x + 1, T.y, T.z)
	face_t.ChangeTurf(/turf/unsimulated/mineral)
	var/turf/unsimulated/mineral/face = face_t
	face.busy = FALSE
	face.mineral = null
	J.work_turf = face_t
	J.box_parked = TRUE
	J.brain.actor.api_release()
	J.set_state(MINER_STATE_DUMP)
	var/turf/box_before = get_turf(box)
	var/got_box_state = FALSE
	if(!npc_test_drive_dump(J))
		fail("the dump did not finish re-parking the far box (state [J.state], err=[J.brain.actor.last_error])")
	if(J.state == MINER_STATE_GET_BOX)
		got_box_state = TRUE
	if(got_box_state)
		fail("the re-park went through GET_BOX")
	if(J.walk_len_to_work(get_turf(box), face_t) > NPC_WORK_RADIUS_FROM_BOX || get_turf(box) == box_before)
		fail("the far box was not brought within [NPC_WORK_RADIUS_FROM_BOX] tiles of the work (from [box_before.x] to [box.x], work at [face_t.x])")
	qdel(box)
	qdel(J.body)
	face_t.ChangeTurf(/turf/simulated/floor)
	npc_test_clear(T, 9)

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

/// Everything is ringed by wall, so the rock row is the only way across, unless `loop`.
/proc/npc_test_rock_rig(var/turf/base, var/gap, var/half_height = 2, var/loop = FALSE, var/open = FALSE)
	var/bx = base.x
	var/by = base.y
	var/bz = base.z
	for(var/x = bx - 2 to bx + gap + 3)
		for(var/y = by - half_height - 1 to by + half_height + 1)
			var/turf/W = locate(x, y, bz)
			W.ChangeTurf(/turf/simulated/wall)
			for(var/atom/movable/AM in W)
				qdel(AM)
	for(var/x = bx - 1 to bx + gap + 2)
		for(var/y = by - half_height to by + half_height)
			var/turf/F = locate(x, y, bz)
			var/in_column = (x >= bx + 1 && x <= bx + gap)
			if(in_column && y == by && open)
				F.ChangeTurf(/turf/simulated/floor) // a one-wide floor corridor instead of the rock row
			else if(in_column && y == by)
				F.ChangeTurf(/turf/unsimulated/mineral)
				var/turf/unsimulated/mineral/M = F
				M.busy = FALSE
				M.mineral = null
			else if(in_column && !(loop && y == by + half_height))
				continue
			else
				F.ChangeTurf(/turf/simulated/floor)
	return locate(bx + gap + 1, by, bz)

/proc/npc_test_rock_count(var/list/route)
	var/n = 0
	for(var/turf/T in route)
		if(T.density && istype(T, /turf/unsimulated/mineral))
			n++
	return n

/datum/unit_test/npc_borg_trap_box_behind_rock/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, 3)
	var/obj/structure/ore_box/box = new(locate(goal.x + 1, goal.y, goal.z))
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	J.ore_box = box
	npc_claim_box(box, J.brain)
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	J.st_get_box()
	if(!A.walking)
		fail("the unit planned no route to a box sealed behind rock (err=[A.last_error])")
	else if(A.route_dug != 3)
		fail("the route to the box digs [A.route_dug] rock tiles, not the 3 in the way")
	else
		A.step_path(NPC_STEPS_PER_TICK)
		if(!A.digging)
			fail("the unit did not dig the rock in the way")
	A.dig_cancel = TRUE
	A.in_tick = FALSE
	A.stop_walk()
	qdel(box)
	qdel(J.body)
	npc_test_clear(T, 14)

/datum/unit_test/npc_borg_trap_dig_vs_detour/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, 1, 4, TRUE)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/list/route = J.brain.actor.plan_route(goal, NPC_ROUTE_WORK)
	if(!length(route))
		fail("no route across the detour rig")
	else if(npc_test_rock_count(route))
		fail("the unit dug [npc_test_rock_count(route)] rock for a target a [length(route)]-tile walk reaches")
	qdel(J.body)
	npc_test_clear(T, 14)

/datum/unit_test/npc_borg_trap_rock_field/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, NPC_DIG_ROUTE_CAP)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/list/at_cap = J.brain.actor.plan_route(goal, NPC_ROUTE_WORK)
	if(npc_test_rock_count(at_cap) != NPC_DIG_ROUTE_CAP)
		fail("a gap of exactly the cap was not dug ([length(at_cap)] tiles, [npc_test_rock_count(at_cap)] rock)")
	qdel(J.body)
	npc_test_clear(T, 14)
	goal = npc_test_rock_rig(T, NPC_DIG_ROUTE_CAP + 1)
	J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/list/past_cap = J.brain.actor.plan_route(goal, NPC_ROUTE_WORK)
	if(length(past_cap))
		fail("a rock field past the cap was crossed ([npc_test_rock_count(past_cap)] rock tiles)")
	qdel(J.body)
	npc_test_clear(T, 14)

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

/datum/unit_test/npc_borg_route_purpose_walk_only/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, 3, 13, TRUE)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	for(var/purpose in list(NPC_ROUTE_HAUL, NPC_ROUTE_RECHARGE, NPC_ROUTE_SHUTTLE, NPC_ROUTE_LINE))
		var/list/route = A.plan_route(goal, purpose)
		if(!length(route))
			fail("[purpose]: no walk route although the rooms join by walking")
		else if(npc_test_rock_count(route))
			fail("[purpose]: the route holds [npc_test_rock_count(route)] rock tiles")
	var/list/work = A.plan_route(goal, NPC_ROUTE_WORK)
	if(npc_test_rock_count(work) != 3)
		fail("work: a 30-tile walk against 3 rock tiles should dig (route [length(work)] tiles, [npc_test_rock_count(work)] rock)")
	A.in_tick = TRUE
	A.api_walk_to(goal, FALSE, TRUE, NPC_ROUTE_RECHARGE)
	if(!A.walking || A.route_dug || A.route_violations)
		fail("the recharge walk was not a rock-free walk (walking=[A.walking] dug=[A.route_dug] violations=[A.route_violations])")
	A.stop_walk()
	A.in_tick = FALSE
	qdel(J.body)
	npc_test_clear(T, 14)
	// With no walk at all, only work may cross, and a recharge reports instead of tunnelling.
	goal = npc_test_rock_rig(T, 3)
	J = npc_test_miner(T, null, MINER_STATE_MINE)
	A = J.brain.actor
	for(var/purpose in list(NPC_ROUTE_HAUL, NPC_ROUTE_RECHARGE, NPC_ROUTE_SHUTTLE, NPC_ROUTE_LINE))
		if(length(A.plan_route(goal, purpose)))
			fail("[purpose]: a route was found across rock alone")
	if(npc_test_rock_count(A.plan_route(goal, NPC_ROUTE_WORK)) != 3)
		fail("work: the sealed rooms were not joined by digging")
	qdel(J.body)
	npc_test_clear(T, 14)

/datum/unit_test/npc_borg_long_search_never_digs/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, 3)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_search/S = npc_new_long_search(J.body, goal, J.body, null)
	if(S.dig_cap)
		fail("the long search carries a dig cap of [S.dig_cap]")
	while(!S.advance(NPC_SEARCH_NODES_PER_FIRE))
		continue
	if(length(S.result))
		fail("the long search crossed rock")
	qdel(J.body)
	npc_test_clear(T, 14)

/// Drives a miner in DUMP the way the subsystem does, without the MC or a sleep: step a live walk, otherwise work.
/proc/npc_test_drive_dump(var/datum/npc_borg_job/miner/J, var/fires = 60)
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	J.get_box_entries = 0
	for(var/fire = 1 to fires)
		A.paths_this_think = 0
		if(A.walking)
			A.step_path(NPC_STEPS_PER_TICK)
		else if(!A.digging)
			J.work()
		if(J.state == MINER_STATE_MINE)
			A.in_tick = FALSE
			return TRUE
	A.in_tick = FALSE
	return FALSE

/datum/unit_test/npc_borg_trap_deep_tunnel_no_fetch_loop/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 16)
	var/tunnel_depth = 2 * NPC_WORK_RADIUS_FROM_BOX - 2
	var/mouth_x = T.x + 3
	for(var/x = mouth_x + 1 to mouth_x + tunnel_depth + 1)
		for(var/y in list(T.y - 1, T.y + 1))
			locate(x, y, T.z).ChangeTurf(/turf/simulated/wall)
	var/turf/face_t = locate(mouth_x + tunnel_depth + 1, T.y, T.z)
	face_t.ChangeTurf(/turf/unsimulated/mineral)
	var/turf/unsimulated/mineral/face = face_t
	face.busy = FALSE
	face.mineral = null
	// Wall the far side of the face, so the only tile beside it is the tunnel's end.
	locate(face_t.x + 1, T.y, T.z).ChangeTurf(/turf/simulated/wall)
	var/turf/mouth = locate(mouth_x, T.y, T.z)
	var/obj/structure/ore_box/box = new(locate(T.x - 2, T.y, T.z))
	var/datum/npc_borg_job/miner/J = npc_test_miner(locate(T.x - 1, T.y, T.z), null, MINER_STATE_MINE)
	J.ore_box = box
	J.box_parked = TRUE
	J.work_turf = face_t
	// MINE never fetches the box.
	J.st_mine()
	if(J.state == MINER_STATE_GET_BOX)
		fail("mining fetched the box")
	J.set_state(MINER_STATE_DUMP)
	var/turf/box_start = get_turf(box)
	if(!npc_test_drive_dump(J))
		fail("the dump never finished (state [J.state], err=[J.brain.actor.last_error])")
	if(J.get_box_entries)
		fail("re-parking went through GET_BOX [J.get_box_entries] times")
	if(get_turf(box) == box_start)
		fail("the box was left far from a tunnel that is deeper than the work radius")
	else if(get_dist(box, mouth) > 1)
		fail("the box was not left at the tunnel mouth (box at [box.x],[box.y], mouth at [mouth.x],[mouth.y])")
	// The next dump finds the box at the mouth already: no second tow, no fetch loop.
	var/turf/parked = get_turf(box)
	J.set_state(MINER_STATE_DUMP)
	if(!npc_test_drive_dump(J))
		fail("the second dump never finished (state [J.state])")
	if(get_turf(box) != parked || J.get_box_entries)
		fail("the second dump moved the box again or fetched it (entries [J.get_box_entries])")
	qdel(box)
	qdel(J.body)
	npc_test_clear(T, 16)

/datum/unit_test/npc_borg_trap_corridor_yield/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, 5, 4, FALSE, TRUE)
	var/turf/mid = locate(T.x + 3, T.y, T.z)
	var/datum/npc_borg_job/miner/idle = npc_test_miner(mid, null, MINER_STATE_STANDBY)
	var/datum/npc_borg_job/miner/hauler = npc_test_miner(T, null, MINER_STATE_HAUL)
	if(!npc_turf_one_wide_passage(mid))
		fail("test setup: the corridor tile is not a one-wide passage")
	var/datum/npc_actor/IA = idle.brain.actor
	var/datum/npc_actor/HA = hauler.brain.actor
	// A live unit is registered with the subsystem, which is where a unit looks for the other units.
	if(!(idle.brain in SSnpc_units.units))
		SSnpc_units.units.Add(idle.brain)
	if(!(hauler.brain in SSnpc_units.units))
		SSnpc_units.units.Add(hauler.brain)
	IA.in_tick = TRUE
	HA.in_tick = TRUE
	HA.api_walk_to(goal, FALSE, FALSE, NPC_ROUTE_HAUL)
	var/fires = 0
	while(fires < 6 * NPC_YIELD_THINKS && get_turf(hauler.body) != goal)
		fires++
		IA.paths_this_think = 0
		HA.paths_this_think = 0
		if(HA.walking)
			HA.step_path(NPC_STEPS_PER_TICK)
		if(IA.walking)
			IA.step_path(NPC_STEPS_PER_TICK)
		else
			idle.brain.maybe_yield()
	if(get_turf(hauler.body) != goal)
		fail("the haul never got through the corridor the idle unit held (at [hauler.body.x],[hauler.body.y] after [fires] fires)")
	else if(fires > 6 * NPC_YIELD_THINKS)
		fail("the haul took [fires] fires")
	// The idle unit kept off the haul's way: it is neither in the corridor nor on the goal tile.
	if(get_turf(idle.body) == goal || npc_turf_one_wide_passage(get_turf(idle.body)))
		fail("the unit that yielded stopped on the passage or the haul's goal")
	IA.in_tick = FALSE
	HA.in_tick = FALSE
	SSnpc_units.units -= idle.brain
	SSnpc_units.units -= hauler.brain
	qdel(idle.body)
	qdel(hauler.body)
	npc_test_clear(T, 14)

/// The unit's room is closed, so a long search from it is exhaustive and cheap.
/proc/npc_test_pocket_rig(var/turf/base)
	var/bx = base.x
	var/by = base.y
	var/bz = base.z
	for(var/x = bx - 5 to bx + 5)
		for(var/y = by - 2 to by + 2)
			var/turf/W = locate(x, y, bz)
			W.ChangeTurf(/turf/simulated/wall)
			for(var/atom/movable/AM in W)
				qdel(AM)
	for(var/x in list(bx - 3, bx - 2, bx - 1, bx, bx + 2, bx + 3, bx + 4))
		for(var/y = by - 1 to by + 1)
			locate(x, y, bz).ChangeTurf(/turf/simulated/floor)
	for(var/turf/R in list(locate(bx - 4, by, bz), locate(bx + 3, by, bz)))
		R.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/M = R
		M.busy = FALSE
		M.mineral = null
	return locate(bx + 2, by, bz)

/datum/unit_test/npc_borg_explore_skips_unreachable_pocket/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/pocket = npc_test_pocket_rig(T)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	SSnpc_units.path_queue = list()
	A.in_tick = TRUE
	A.api_walk_to(pocket, TRUE, TRUE, NPC_ROUTE_WORK) // the local walk misses and the engine route is queued
	npc_test_serve_queue() // exhaustive miss: the unit's room is all it can walk
	A.paths_this_think = 0
	J.explore()
	var/turf/own_face = locate(T.x - 4, T.y, T.z)
	if(J.explore_face != own_face)
		fail("explore picked [J.explore_face] at ([J.explore_face ? J.explore_face.x : 0],[J.explore_face ? J.explore_face.y : 0]) instead of the face in its own room")
	if(length(SSnpc_units.path_queue))
		fail("explore queued a search into the pocket it cannot walk to")
	A.in_tick = FALSE
	qdel(J.body)
	npc_test_clear(T, 8)

/datum/unit_test/npc_borg_reach_cache_rejects_without_search/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/pocket = npc_test_pocket_rig(T)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	SSnpc_units.path_queue = list()
	A.in_tick = TRUE
	A.api_walk_to(pocket, TRUE, TRUE, NPC_ROUTE_WORK)
	npc_test_serve_queue()
	A.paths_this_think = 0
	var/turf/second = locate(pocket.x + 2, pocket.y, pocket.z)
	var/result = A.api_walk_to(second, TRUE, TRUE, NPC_ROUTE_WORK)
	if(result || A.last_walk_result != NPC_WALK_FAILED || A.last_error_code != NPC_FAIL_NO_ROUTE)
		fail("a goal outside the known walkable area was not refused (result=[A.last_walk_result] code=[A.last_error_code])")
	if(length(SSnpc_units.path_queue))
		fail("a goal outside the known walkable area was searched for")
	npc_map_version++
	A.paths_this_think = 0
	A.api_walk_to(locate(pocket.x + 1, pocket.y + 1, pocket.z), TRUE, TRUE, NPC_ROUTE_WORK)
	if(!length(SSnpc_units.path_queue))
		fail("the unit did not look again after the map changed")
	SSnpc_units.path_queue = list()
	A.in_tick = FALSE
	qdel(J.body)
	npc_test_clear(T, 8)

/datum/unit_test/npc_borg_mob_block_is_not_a_bad_line/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)
	var/turf/next_t = get_step(T, EAST)
	var/mob/living/silicon/robot/npc_unit/other = new(next_t)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_HAUL)
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	A.begin_path(list(next_t))
	for(var/i = 1 to NPC_STEP_RETRY_EXCLUDE * (NPC_STEP_REPATH_LIMIT + 2))
		if(A.walking)
			A.step_failed(next_t)
	if(A.goal_abandoned(next_t))
		fail("a step blocked by another unit abandoned the goal")
	if(A.last_error_code != NPC_FAIL_BLOCKED)
		fail("the block by another unit was not reported as a wait (code=[A.last_error_code])")
	J.haul_failures = 0
	J.haul_failed("the ore box stopped making progress")
	if(J.haul_failures)
		fail("a stall behind another unit counted against the line")
	A.in_tick = FALSE
	qdel(other)
	qdel(J.body)
	npc_test_clear(T, 4)

/datum/unit_test/npc_borg_single_line_bad_mark_expires/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(T, SOUTH))
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_HAUL)
	J.endpoint = M
	J.endpoint_turf = get_step(T, EAST)
	J.mark_line_bad("test")
	var/list/owned = SSnpc_units.dispatcher.bad_endpoints[J.brain]
	var/until = owned ? owned[M] : null
	if(!until)
		fail("the line was not marked bad")
	else if(until > world.time + NPC_LINE_CLAIM_TIMEOUT)
		fail("the only line stays bad for [(until - world.time) / 10] s, longer than the claim timeout")
	qdel(M)
	qdel(J.body)
	npc_test_clear(T, 4)

/datum/unit_test/npc_borg_trap_box_across_line_corridor/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	for(var/x = bx - 1 to bx + 11)
		for(var/y = by - 1 to by + 2)
			locate(x, y, T.z).ChangeTurf(/turf/simulated/wall)
	for(var/x = bx to bx + 10)
		locate(x, by, T.z).ChangeTurf(/turf/simulated/floor)
	locate(bx + 4, by + 1, T.z).ChangeTurf(/turf/simulated/floor) // the bay: the box's tile is not a one-wide passage
	var/turf/west = locate(bx + 3, by, T.z)
	var/turf/box_t = locate(bx + 4, by, T.z)
	var/datum/npc_borg_job/miner/J = npc_test_miner(west, null, MINER_STATE_MINE)
	J.endpoint_turf = locate(bx + 10, by, T.z)
	if(npc_can_release_box(J.body, west, box_t))
		fail("a box was released across the corridor that leads to the line input")
	// A box in the bay beside the corridor shuts nothing, so it is fine to leave there.
	if(!npc_can_release_box(J.body, box_t, locate(bx + 4, by + 1, T.z)))
		fail("a box in the bay beside the corridor was refused")
	qdel(J.body)
	npc_test_clear(T, 12)

/datum/unit_test/npc_borg_plan_route_caches_misses/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, NPC_DIG_ROUTE_CAP + 1)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	A.plan_route(goal, NPC_ROUTE_WORK)
	A.plan_route(goal, NPC_ROUTE_WORK)
	if(A.walk_searches != 1 || A.dig_searches != 1)
		fail("the same miss was searched again (walk [A.walk_searches], dig [A.dig_searches] searches for two plans)")
	npc_map_version++
	A.plan_route(goal, NPC_ROUTE_WORK)
	if(A.walk_searches != 2)
		fail("the cached miss survived a change of the map (walk [A.walk_searches])")
	qdel(J.body)
	npc_test_clear(T, 14)

/datum/unit_test/npc_borg_plan_route_skips_far_dig/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, NPC_DIG_ROUTE_CAP + 8)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	A.plan_route(goal, NPC_ROUTE_WORK)
	if(A.dig_searches)
		fail("a dig search ran for a goal beyond its padded box ([A.dig_searches])")
	qdel(J.body)
	npc_test_clear(T, 20)
/datum/unit_test/npc_borg_trap_park_never_seals_line_lane/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	for(var/x = bx - 1 to bx + 11)
		for(var/y = by - 1 to by + 2)
			locate(x, y, T.z).ChangeTurf(/turf/simulated/wall)
	for(var/x = bx to bx + 10)
		locate(x, by, T.z).ChangeTurf(/turf/simulated/floor)
	locate(bx + 4, by + 1, T.z).ChangeTurf(/turf/simulated/floor) // the bay: the box's tile is not a one-wide passage
	var/turf/box_t = locate(bx + 4, by, T.z)
	var/turf/east = locate(bx + 5, by, T.z)
	var/turf/bay = locate(bx + 4, by + 1, T.z)
	var/datum/npc_borg_job/miner/J = npc_test_miner(east, null, MINER_STATE_MINE)
	J.endpoint_turf = locate(bx + 10, by, T.z)
	if(npc_can_release_box(J.body, east, box_t))
		fail("a box was left in the corridor with the unit on the input's side: the far side lost the way to the line input")
	// A box in the bay beside the corridor shuts nothing.
	var/turf/lane = locate(bx + 4, by, T.z)
	if(!npc_can_release_box(J.body, lane, bay))
		fail("a box in the bay beside the corridor was refused")
	qdel(J.body)
	npc_test_clear(T, 12)
/datum/unit_test/npc_borg_haul_repark_when_box_cuts_lane/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, NPC_DIG_ROUTE_CAP + 1)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, get_step(T, WEST), MINER_STATE_HAUL)
	var/datum/npc_actor/A = J.brain.actor
	var/obj/structure/ore_box/box = J.ore_box
	J.endpoint_turf = goal
	SSnpc_units.path_queue = list()
	A.in_tick = TRUE
	J.haul_step() // the local walk misses and the engine route is queued
	npc_test_serve_queue()
	A.paths_this_think = 0
	J.haul_step() // no walking route to the line: the box is re-parked first
	if(J.haul_reparks != 1 || !J.haul_reparking)
		fail("the first definitive miss did not start a re-park (reparks=[J.haul_reparks] reparking=[J.haul_reparking])")
	var/steps = 0
	while(J.haul_reparking && steps < NPC_REPARK_THINKS)
		steps++
		A.paths_this_think = 0
		J.haul_repark_step()
	if(J.haul_reparking || J.state != MINER_STATE_GET_BOX || !J.box_parked)
		fail("the re-park did not leave the box and send the unit for it again (state [J.state], parked [J.box_parked])")
	J.set_state(MINER_STATE_HAUL)
	A.paths_this_think = 0
	J.haul_step() // retry: either proves unreachable immediately (sealed pocket) or queues a fresh search
	if(length(SSnpc_units.path_queue))
		npc_test_serve_queue()
		A.paths_this_think = 0
		J.haul_step()
	if(J.ore_box)
		fail("the box was kept after the retry found no route either")
	if(J.state != MINER_STATE_GET_BOX)
		fail("the unit did not go for another box (state [J.state])")
	A.in_tick = FALSE
	qdel(box)
	qdel(J.body)
	npc_test_clear(T, 14)

/datum/unit_test/npc_borg_recharge_after_box_block/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	for(var/x = bx - 1 to bx + 8)
		for(var/y = by - 1 to by + 1)
			locate(x, y, T.z).ChangeTurf(/turf/simulated/wall)
	for(var/x = bx to bx + 6)
		locate(x, by, T.z).ChangeTurf(/turf/simulated/floor)
	var/obj/machinery/recharge_station/npc_dock/D = new(locate(bx + 7, by, T.z))
	D.prepare()
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, locate(bx + 1, by, T.z), MINER_STATE_MINE)
	var/datum/npc_borg_brain/B = J.brain
	var/datum/npc_actor/A = B.actor
	J.body.npc_dock = D
	var/obj/item/weapon/cell/C = J.body.get_cell()
	C.charge = C.maxcharge * NPC_RECHARGE_FRACTION / 2
	SSnpc_units.path_queue = list()
	A.in_tick = TRUE
	B.do_recharge() // the box on the next tile is the unit's own tow: no way past it
	npc_test_serve_queue()
	A.paths_this_think = 0
	B.do_recharge()
	if(J.body.pulling)
		fail("the unit kept towing the box that pins it")
	if(B.recharge_blocked)
		fail("the unit gave up on its dock with a box it could simply let go of ([B.recharge_blocked])")
	A.paths_this_think = 0
	B.do_recharge()
	if(!A.walking)
		fail("the unit did not head for its dock once the box was let go (err=[A.last_error])")
	A.stop_walk()
	A.in_tick = FALSE
	qdel(J.ore_box)
	qdel(D)
	qdel(J.body)
	npc_test_clear(T, 12)
/datum/unit_test/npc_reach_cache_survives_far_dig/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/pocket = npc_test_pocket_rig(T)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	SSnpc_units.path_queue = list()
	A.in_tick = TRUE
	A.api_walk_to(pocket, TRUE, TRUE, NPC_ROUTE_WORK)
	npc_test_serve_queue()
	A.in_tick = FALSE
	if(!SSnpc_units.dispatcher.component_of(T))
		fail("test setup: no walkable area was remembered")
	SSnpc_units.dispatcher.map_changed(locate(T.x + 40, T.y, T.z))
	if(!SSnpc_units.dispatcher.component_of(T))
		fail("a dig far from the walkable area made the unit forget it")
	SSnpc_units.dispatcher.map_changed(locate(T.x - 4, T.y, T.z))
	if(SSnpc_units.dispatcher.component_of(T))
		fail("a dig at the edge of the walkable area did not retire it")
	qdel(J.body)
	npc_test_clear(T, 8)
/// Tiles one search slice may expand in a fire: about 3 ms of search, and what the node cap alone can promise.
#define NPC_TEST_SLICE_MAX_NODES 500

/datum/unit_test/npc_long_search_slice_bounded/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	// A goal walled into a sealed cell: the search floods everything it can reach.
	var/turf/cell = locate(T.x + 12, T.y, T.z)
	for(var/turf/W in range(1, cell))
		W.ChangeTurf(/turf/simulated/wall)
	cell.ChangeTurf(/turf/simulated/floor)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	SSnpc_units.path_queue = list()
	SSnpc_units.queue_path(J.brain.actor, cell, J.brain.access_key)
	var/old_limit = CURRENT_TICKLIMIT
	var/old_state = SSnpc_units.state
	var/old_slice = npc_search_slice_pct
	SSnpc_units.state = SS_RUNNING
	CURRENT_TICKLIMIT = NPC_TEST_TICK_OPEN
	npc_search_slice_pct = NPC_TEST_TICK_OPEN
	SSnpc_units.serve_path_queue(1)
	CURRENT_TICKLIMIT = old_limit
	SSnpc_units.state = old_state
	npc_search_slice_pct = old_slice
	var/datum/npc_search/S = length(SSnpc_units.path_queue) ? SSnpc_units.path_queue[1][5] : null
	if(S && S.expanded > NPC_TEST_SLICE_MAX_NODES)
		fail("one fire expanded [S.expanded] nodes (more than [NPC_TEST_SLICE_MAX_NODES])")
	else if(!S)
		fail("test setup: the search finished in one fire, so the map is too small to show the bound")
	SSnpc_units.path_queue = list()
	qdel(J.body)
	npc_test_clear(T, 14)

/datum/unit_test/npc_explore_scan_bounded/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/pocket = npc_test_pocket_rig(T)
	for(var/turf/R in list(locate(T.x + 2, T.y + 1, T.z), locate(T.x + 4, T.y - 1, T.z), locate(T.x + 2, T.y - 1, T.z)))
		R.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/M = R
		M.busy = FALSE
		M.mineral = null
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	SSnpc_units.path_queue = list()
	A.in_tick = TRUE
	A.api_walk_to(pocket, TRUE, TRUE, NPC_ROUTE_WORK)
	npc_test_serve_queue()
	A.paths_this_think = 0
	J.face_scans = 0
	J.explore()
	if(J.face_scans > 1)
		fail("explore scanned the rock [J.face_scans] times in one think")
	if(J.explore_face != locate(T.x - 4, T.y, T.z))
		fail("explore did not end on the reachable face (picked [J.explore_face])")
	A.in_tick = FALSE
	qdel(J.body)
	npc_test_clear(T, 8)

/datum/unit_test/npc_borg_trap_line_input_yield/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/turf/input = locate(T.x + 3, T.y, T.z)
	var/datum/npc_borg_job/miner/idle = npc_test_miner(input, null, MINER_STATE_STANDBY)
	var/datum/npc_borg_job/miner/hauler = npc_test_miner(T, null, MINER_STATE_HAUL)
	idle.endpoint_turf = input
	hauler.endpoint_turf = input
	if(npc_turf_one_wide_passage(input))
		fail("test setup: the input is a one-wide passage")
	var/datum/npc_actor/IA = idle.brain.actor
	var/datum/npc_actor/HA = hauler.brain.actor
	if(!(idle.brain in SSnpc_units.units))
		SSnpc_units.units.Add(idle.brain)
	if(!(hauler.brain in SSnpc_units.units))
		SSnpc_units.units.Add(hauler.brain)
	IA.in_tick = TRUE
	HA.in_tick = TRUE
	var/fires = 0
	while(fires < 8 * NPC_YIELD_THINKS && get_turf(hauler.body) != input)
		fires++
		IA.paths_this_think = 0
		HA.paths_this_think = 0
		if(HA.walking)
			HA.step_path(NPC_STEPS_PER_TICK)
		else
			HA.api_walk_to(input, FALSE, FALSE, NPC_ROUTE_HAUL) // the haul asks again every think
		if(IA.walking)
			IA.step_path(NPC_STEPS_PER_TICK)
		else
			idle.brain.maybe_yield()
	if(get_turf(hauler.body) != input)
		fail("the haul never got onto the line input the idle unit holds (at [hauler.body.x],[hauler.body.y] after [fires] fires)")
	if(get_turf(idle.body) == input)
		fail("the unit that was asked to move is still on the input")
	IA.in_tick = FALSE
	HA.in_tick = FALSE
	SSnpc_units.units -= idle.brain
	SSnpc_units.units -= hauler.brain
	qdel(idle.body)
	qdel(hauler.body)
	npc_test_clear(T, 8)

/proc/npc_test_ore_rock(var/turf/R)
	R.ChangeTurf(/turf/unsimulated/mineral)
	var/turf/unsimulated/mineral/M = R
	M.busy = FALSE
	M.mineral = new /mineral/iron
	return M

/datum/unit_test/npc_borg_prefers_near_ore_face/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	for(var/y = T.y - 3 to T.y + 3)
		for(var/x in list(T.x - 1, T.x - 2))
			var/turf/R = locate(x, y, T.z)
			R.ChangeTurf(/turf/unsimulated/mineral)
			var/turf/unsimulated/mineral/M = R
			M.busy = FALSE
			M.mineral = null
	var/turf/unsimulated/mineral/ore = npc_test_ore_rock(locate(T.x + 5, T.y, T.z))
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/turf/picked = J.pick_face()
	if(picked != ore)
		fail("the unit picked [picked] at ([picked ? picked.x : 0],[picked ? picked.y : 0]) over the iron face in view")
	qdel(J.body)
	npc_test_clear(T, 8)

/datum/unit_test/npc_borg_aim_is_only_ore_seen/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 22)
	npc_test_ore_rock(locate(T.x + 20, T.y, T.z))
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	if(J.scan_aim())
		fail("the unit aims at ore twenty tiles away that it has never seen")
	// Walk it into view of the vein, then away again: it remembers.
	J.body.forceMove(locate(T.x + 15, T.y, T.z))
	J.pick_face()
	J.body.forceMove(T)
	J.aim = null
	J.aim_time = null
	var/turf/aim = J.scan_aim()
	if(!aim || aim.x != T.x + 20)
		fail("the unit forgot a vein it had in view ([aim])")
	qdel(J.body)
	npc_test_clear(T, 22)

/datum/unit_test/npc_borg_face_list_refreshes/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/list/faces = list()
	for(var/dx in list(3, 5))
		var/turf/R = locate(T.x + dx, T.y, T.z)
		R.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/M = R
		M.busy = FALSE
		M.mineral = null
		faces.Add(M)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_borg_job/miner/other = npc_test_miner(locate(T.x, T.y + 4, T.z), null, MINER_STATE_MINE)
	npc_claim_box(faces[1], other.brain)
	J.explore_faces = faces.Copy()
	J.explore_scan_time = world.time
	J.explore_face = null
	J.explore()
	if(J.explore_face == faces[1])
		fail("explore took a face another unit has claimed")
	else if(J.explore_face != faces[2])
		fail("explore did not take the next face on its list ([J.explore_face])")
	npc_release_box(faces[1], other.brain)
	qdel(J.body)
	qdel(other.body)
	npc_test_clear(T, 8)
/datum/unit_test/npc_borg_harmless_mob_is_no_threat/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/mob/living/simple_animal/hostile/asteroid/goldgrub/G = new(locate(T.x + 3, T.y, T.z))
	if(J.brain.should_retreat())
		fail("the unit retreated from a goldgrub")
	qdel(G)
	J.brain.retreating = FALSE
	J.brain.threat_last_seen = 0
	var/mob/living/simple_animal/hostile/G2 = new /mob/living/simple_animal/hostile/asteroid/goliath(locate(T.x + 3, T.y, T.z))
	if(!J.brain.should_retreat())
		fail("the unit did not retreat from a goliath")
	qdel(G2)
	qdel(J.body)
	npc_test_clear(T, 8)
/datum/unit_test/npc_borg_retreat_spreads_when_turf_taken/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/turf/retreat = locate(T.x + 5, T.y, T.z)
	var/datum/npc_borg_job/miner/first = npc_test_miner(retreat, null, MINER_STATE_MINE)
	var/datum/npc_borg_job/miner/second = npc_test_miner(T, null, MINER_STATE_MINE)
	first.outpost_dock_turf = retreat
	second.outpost_dock_turf = retreat
	var/datum/npc_actor/A = second.brain.actor
	A.in_tick = TRUE
	second.brain.do_retreat()
	if(second.brain.retreat_warned)
		fail("the unit stood by in place instead of taking a free tile beside the retreat turf")
	else if(!A.walking)
		fail("the unit did not start walking to a free tile near the retreat turf (err=[A.last_error])")
	else if(A.path_goal == retreat)
		fail("the unit walked to the tile the other unit stands on")
	A.in_tick = FALSE
	A.stop_walk()
	qdel(first.body)
	qdel(second.body)
	npc_test_clear(T, 8)

/datum/unit_test/npc_borg_trap_two_side_input_stays_valid_with_unit/start()
	var/turf/input = npc_test_spot(0, 0)
	if(!input)
		fail("no test turf")
		return
	npc_test_clear(input, 3)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, NORTH))
	M.dir = NORTH
	get_step(input, EAST).ChangeTurf(/turf/simulated/wall)
	var/mob/living/silicon/robot/npc_unit/U = new(get_step(input, SOUTH))
	var/obj/structure/ore_box/box = new(get_step(input, WEST))
	if(!npc_input_usable(input))
		fail("a valid two-side input was rejected because a unit and loose box occupied its sides")
	if(!npc_input_haulable(input))
		fail("a valid two-side input was not haulable because a unit and loose box occupied its sides")
	qdel(box)
	qdel(U)
	qdel(M)
	npc_test_clear(input, 3)

/datum/unit_test/npc_borg_trap_walk_park_never_drops_in_line_approach/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/turf/input = locate(T.x, T.y + 1, T.z)
	var/turf/box_t = locate(T.x, T.y, T.z)
	var/turf/here = locate(T.x + 1, T.y, T.z)
	var/turf/narrow = locate(T.x + 2, T.y, T.z)
	// Narrow tile east: walls north and south.
	locate(narrow.x, narrow.y + 1, T.z).ChangeTurf(/turf/simulated/wall)
	locate(narrow.x, narrow.y - 1, T.z).ChangeTurf(/turf/simulated/wall)
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	J.endpoint_turf = input
	var/datum/npc_actor/A = J.brain.actor
	A.park_before_narrow = TRUE
	A.in_tick = TRUE
	A.begin_path(list(narrow))
	A.step_path(NPC_STEPS_PER_TICK)
	A.in_tick = FALSE
	if(J.body.pulling != J.ore_box || !A.tow_needs_parking)
		fail("walk-time auto-park dropped the box inside the line approach (pulling=[J.body.pulling] needs_park=[A.tow_needs_parking])")
	// Pushing a loose box north from `box_t` toward `input` must be refused.
	var/obj/structure/ore_box/loose = new(box_t)
	var/turf/south = get_step(box_t, SOUTH)
	if(npc_pushable(loose, south, box_t, J.body))
		fail("npc_pushable allowed shoving a loose ore box onto the line input")
	qdel(loose)
	qdel(J.ore_box)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_borg_trap_input_exit_blocked_by_mob_yields/start()
	var/turf/input = npc_test_spot(0, 0)
	if(!input)
		fail("no test turf")
		return
	npc_test_clear(input, 4)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, NORTH))
	M.dir = NORTH
	get_step(input, EAST).ChangeTurf(/turf/simulated/wall)
	var/turf/south = get_step(input, SOUTH)
	var/turf/west = get_step(input, WEST)
	var/datum/npc_borg_job/miner/hauler = npc_test_miner(input, west, MINER_STATE_HAUL)
	var/datum/npc_borg_job/miner/idle = npc_test_miner(south, null, MINER_STATE_STANDBY)
	hauler.endpoint = M
	hauler.endpoint_turf = input
	idle.endpoint = M
	idle.endpoint_turf = input
	idle.line_approach_tiles() // populates cache, then simulate mark_line_bad clearing endpoint_turf
	idle.endpoint_turf = null
	if(!idle.is_choke(south))
		fail("standby unit with cleared endpoint_turf did not recognise its cached line approach as a choke")
	hauler.haul_step()
	if(hauler.brain.actor.last_error_code != NPC_FAIL_BLOCKED)
		fail("mob blocking line input exit did not report NPC_FAIL_BLOCKED (code=[hauler.brain.actor.last_error_code] err=[hauler.brain.actor.last_error])")
	if(hauler.brain.actor.mover_block_turf != south)
		fail("mob blocking line input exit did not record mover_block_turf")
	if(hauler.haul_failures)
		fail("mob blocking line input exit incremented haul_failures ([hauler.haul_failures])")
	qdel(hauler.ore_box)
	qdel(hauler.body)
	qdel(idle.body)
	qdel(M)
	npc_test_clear(input, 4)

/datum/unit_test/npc_borg_trap_movable_block_no_component_cache/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, 3, 2, FALSE, TRUE)
	var/turf/choke1 = locate(T.x + 1, T.y, T.z)
	var/turf/choke2 = locate(T.x + 2, T.y, T.z)
	// Two boxes back-to-back in a 1-wide corridor cannot be pushed.
	var/obj/structure/ore_box/b1 = new(choke1)
	var/obj/structure/ore_box/b2 = new(choke2)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	SSnpc_units.path_queue = list()
	SSnpc_units.dispatcher.forget_component_at(T)
	A.in_tick = TRUE
	A.api_walk_to(goal, TRUE, TRUE, NPC_ROUTE_WORK)
	npc_test_serve_queue()
	A.in_tick = FALSE
	if(SSnpc_units.dispatcher.component_of(T))
		fail("a long search blocked by loose ore boxes cached a disconnected component")
	qdel(b1)
	qdel(b2)
	qdel(J.body)
	npc_test_clear(T, 12)

/datum/unit_test/npc_borg_trap_plain_face_prefers_solid_wall/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	// Isolated plain pillar adjacent west (0 mineral neighbours).
	var/turf/pillar_t = get_step(T, WEST)
	pillar_t.ChangeTurf(/turf/unsimulated/mineral)
	var/turf/unsimulated/mineral/pillar = pillar_t
	pillar.busy = FALSE
	pillar.mineral = null
	// Solid plain rock wall adjacent east (3 mineral neighbours).
	var/turf/wall_face_t = get_step(T, EAST)
	for(var/turf/R in list(wall_face_t, get_step(wall_face_t, NORTH), get_step(wall_face_t, SOUTH), get_step(wall_face_t, EAST)))
		R.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/M = R
		M.busy = FALSE
		M.mineral = null
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/turf/picked = J.pick_face()
	if(picked != wall_face_t)
		fail("pick_face chose [picked] at ([picked ? picked.x : 0],[picked ? picked.y : 0]) instead of the solid rock wall at ([wall_face_t.x],[wall_face_t.y])")
	// give_up_box resets box_parked.
	var/obj/structure/ore_box/box = new(get_step(T, NORTH))
	J.ore_box = box
	J.box_parked = TRUE
	J.give_up_box("test_reset")
	if(J.box_parked)
		fail("give_up_box left box_parked TRUE")
	qdel(box)
	qdel(J.body)
	npc_test_clear(T, 6)

/datum/unit_test/npc_borg_trap_doorway_headon_yield/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	// Doorway at T (walls east and west); open room south (T.y - 1).
	var/turf/door_t = T
	var/turf/outside = get_step(door_t, SOUTH)
	var/turf/box_t = get_step(door_t, NORTH)
	get_step(door_t, EAST).ChangeTurf(/turf/simulated/wall)
	get_step(door_t, WEST).ChangeTurf(/turf/simulated/wall)
	var/datum/npc_borg_job/miner/hauler = npc_test_miner(door_t, box_t, MINER_STATE_HAUL)
	var/datum/npc_borg_job/miner/walker = npc_test_miner(outside, null, MINER_STATE_MINE)
	if(!(hauler.brain in SSnpc_units.units))
		SSnpc_units.units.Add(hauler.brain)
	if(!(walker.brain in SSnpc_units.units))
		SSnpc_units.units.Add(walker.brain)
	// Simulate mutual head-on block at the doorway.
	hauler.brain.actor.mover_block_turf = outside
	hauler.brain.actor.mover_block_time = world.time
	walker.brain.actor.mover_block_turf = door_t
	walker.brain.actor.mover_block_time = world.time
	hauler.brain.still_turf = door_t
	walker.brain.still_turf = outside
	hauler.brain.actor.in_tick = TRUE
	walker.brain.actor.in_tick = TRUE
	if(hauler.brain.maybe_yield())
		fail("the towing hauler yielded to an unencumbered unit")
	if(!walker.brain.maybe_yield())
		fail("the unencumbered unit outside the doorway did not yield to the blocked hauler")
	if(walker.brain.actor.walking)
		walker.brain.actor.step_path(NPC_STEPS_PER_TICK)
	var/turf/stepped = get_turf(walker.body)
	if(stepped == outside)
		fail("the yielding unit did not leave the tile in front of the doorway")
	else if(get_dir(outside, stepped) == SOUTH)
		fail("the yielding unit backed straight down the doorway exit axis instead of stepping sideways")
	// Once arrived at the yield spot, maybe_yield must hold until yield_until passes.
	if(!walker.brain.maybe_yield())
		fail("the yielding unit did not hold off the doorway after stepping onto the yield spot")
	hauler.brain.actor.in_tick = FALSE
	walker.brain.actor.in_tick = FALSE
	SSnpc_units.units -= hauler.brain
	SSnpc_units.units -= walker.brain
	qdel(hauler.ore_box)
	qdel(hauler.body)
	qdel(walker.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_borg_trap_haul_keeps_box_on_movable_block/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, get_step(T, WEST), MINER_STATE_HAUL)
	J.endpoint_turf = locate(T.x + 3, T.y, T.z)
	J.brain.actor.last_queue_blocked_by_movable = TRUE
	J.haul_reparks = NPC_HAUL_REPARK_LIMIT
	J.haul_no_route()
	if(!J.ore_box)
		fail("haul_no_route gave up a box on a transient movable block")
	// Box under unit during haul_reparking: st_haul must release and step aside.
	J.ore_box.forceMove(T)
	J.haul_reparking = TRUE
	var/obj/machinery/mineral/unloading_machine/M = new(locate(T.x + 4, T.y, T.z))
	M.dir = EAST
	J.endpoint = M
	J.st_haul()
	if(get_turf(J.ore_box) == get_turf(J.body))
		fail("st_haul left the ore box under the unit while haul_reparking was set")
	qdel(J.ore_box)
	qdel(J.body)
	qdel(M)
	npc_test_clear(T, 4)

/datum/unit_test/npc_borg_trap_sealed_pocket_survives_main_dig/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/pocket = npc_test_pocket_rig(T)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	SSnpc_units.path_queue = list()
	A.in_tick = TRUE
	A.api_walk_to(pocket, TRUE, TRUE, NPC_ROUTE_WORK)
	npc_test_serve_queue()
	// Digging on the unit's own side retires the main component cache, but the sealed pocket stays cached.
	SSnpc_units.dispatcher.map_changed(locate(T.x - 4, T.y, T.z))
	if(SSnpc_units.dispatcher.component_of(T))
		fail("test setup: main component was not retired by the dig")
	if(!SSnpc_units.dispatcher.pocket_of(pocket))
		fail("sealed pocket cache was wiped by a dig on the main asteroid")
	var/turf/other_pocket_tile = locate(pocket.x + 2, pocket.y, pocket.z)
	if(A.goal_reachable(other_pocket_tile, TRUE))
		fail("another tile inside the sealed pocket was still considered reachable after main dig")
	// Digging at the pocket's own wall retires the pocket cache.
	SSnpc_units.dispatcher.map_changed(locate(pocket.x - 1, pocket.y, pocket.z))
	if(SSnpc_units.dispatcher.pocket_of(pocket))
		fail("a dig touching the sealed pocket did not retire its cache")
	// api_step must refuse stepping onto the unit's own towed box.
	var/turf/box_t = get_step(T, WEST)
	var/obj/structure/ore_box/box = new(box_t)
	J.body.start_pulling(box)
	if(A.api_step(box_t))
		fail("api_step allowed stepping onto the unit's own towed box")
	A.in_tick = FALSE
	qdel(box)
	qdel(J.body)
	npc_test_clear(T, 8)

/datum/unit_test/npc_borg_trap_adjacent_boxes_never_seal_corridor/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 6)
	// Two-wide east-west corridor: walls at y - 1 and y + 2, floor on y and y + 1.
	for(var/x = bx - 3 to bx + 4)
		locate(x, by - 1, bz).ChangeTurf(/turf/simulated/wall)
		locate(x, by + 2, bz).ChangeTurf(/turf/simulated/wall)
	var/turf/first_t = locate(bx, by + 1, bz)
	var/turf/second_t = locate(bx + 1, by + 1, bz)
	var/turf/here = locate(bx + 2, by + 1, bz)
	var/obj/structure/ore_box/first_box = new(first_t)
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, second_t, MINER_STATE_MINE)
	if(npc_can_release_box(J.body, here, second_t))
		fail("npc_can_release_box allowed parking a second box side-by-side in a two-wide corridor")
	qdel(first_box)
	qdel(J.ore_box)
	qdel(J.body)
	// In wide open ground (no walls), parking beside another box still keeps >= NPC_OPEN_GROUND_SIDES free sides.
	npc_test_clear(T, 6)
	var/obj/structure/ore_box/open_first = new(first_t)
	var/datum/npc_borg_job/miner/J2 = npc_test_miner(here, second_t, MINER_STATE_MINE)
	if(!npc_can_release_box(J2.body, here, second_t))
		fail("npc_can_release_box refused parking beside another box in wide open floor")
	qdel(open_first)
	qdel(J2.ore_box)
	qdel(J2.body)
	npc_test_clear(T, 6)
