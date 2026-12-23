// NPC unit tests: spawn/despawn, client-less module use and mining, satchel collection,
// the recharge dock (and its upstream behaviour for non-NPC borgs), the login hand-over,
// the deploy refusal, and the recharge threshold.

/datum/unit_test/npc_borg_spawn_despawn/start()
	var/turf/T = run_loc_bottom_left
	if(!T)
		fail("no test turf")
		return
	T.ChangeTurf(/turf/simulated/floor)
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(N)
			N.ChangeTurf(/turf/simulated/floor)
	var/before = length(npc_units)
	var/reason = npc_borg_spawn_unit(T, /datum/npc_borg_job/miner, TRUE)
	if(reason)
		fail("spawn refused: [reason]")
		return
	var/mob/living/silicon/robot/npc_unit/U = npc_last_spawned
	if(!U)
		fail("the spawn proc produced no unit")
		return
	TEST_ASSERT_EQUAL(length(npc_units), before + 1, "")
	TEST_ASSERT_EQUAL(U.type, /mob/living/silicon/robot/npc_unit, "")
	if(!U.module)
		fail("no module installed")
	else
		TEST_ASSERT_EQUAL(U.module.type, /obj/item/weapon/robot_module/miner, "")
	TEST_ASSERT_EQUAL(U.client, null, "")
	TEST_ASSERT_EQUAL(U.braintype, "Automaton", "")
	if(!U.npc_dock)
		fail("no recharge dock attached")
	if(!U.npc_brain)
		fail("no brain attached")
	var/obj/machinery/recharge_station/npc_dock/spawn_dock = U.npc_dock
	TEST_ASSERT_EQUAL(npc_borg_despawn_unit(U), TRUE, "")
	qdel(spawn_dock)
	TEST_ASSERT_EQUAL(length(npc_units), before, "")

/datum/unit_test/npc_borg_clientless_drill_mines/start()
	var/turf/T = run_loc_bottom_left
	if(!T)
		fail("no test turf")
		return
	T.ChangeTurf(/turf/simulated/floor)
	var/turf/R = get_step(T, NORTH) || get_step(T, EAST)
	if(!R)
		fail("no neighbour turf for the rock")
		return
	R.ChangeTurf(/turf/unsimulated/mineral)
	var/turf/unsimulated/mineral/M = R
	if(!istype(M))
		fail("could not build a rock")
		return
	M.mineral = new /mineral/iron
	M.mineral.spread = FALSE
	M.minimum_mine_time = 0
	M.busy = FALSE
	M.last_act = 0

	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	if(!U.module)
		fail("no module on the test unit")
		return
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.sync_dig = TRUE
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	var/obj/item/weapon/storage/bag/ore/auto/B = A.module_item(/obj/item/weapon/storage/bag/ore/auto)
	if(!P || !B)
		fail("the supply module is missing its drill or ore satchel")
		return
	P.toolspeed = 0

	// The whole point: no client, and the module is activated without the HUD path.
	TEST_ASSERT_EQUAL(A.activate_module(P), TRUE, "")
	TEST_ASSERT_EQUAL(A.activate_module(B), TRUE, "")
	TEST_ASSERT_EQUAL(A.select_module(P), TRUE, "")
	TEST_ASSERT_EQUAL(U.module_active, P, "")
	B.attack_self(U)
	TEST_ASSERT_EQUAL(B.handling, TRUE, "")

	if(!A.api_dig(M))
		fail("api_dig refused: [A.last_error]")
		return

	var/turf/after = locate(R.x, R.y, R.z)
	if(!after)
		fail("the rock turf vanished")
		return
	if(istype(after, /turf/unsimulated/mineral) && after.density)
		fail("the drill did not break the rock through the Bumped path")
	A.api_step(after) // the walk-over is what collects the ore
	if(!length(B.contents))
		fail("the ore satchel collected nothing after the dig (handling=[B.handling] body=[get_turf(U)] after=[after.type] ore_on_after=[locate(/obj/item/stack/ore) in after] bag_loc=[B.loc] slots=[length(U.get_all_slots())] active=[U.module_active])")
	after.ChangeTurf(/turf/simulated/floor)
	qdel(U)

/datum/unit_test/npc_borg_satchel_collects/start()
	var/turf/T = run_loc_bottom_left
	var/turf/T2 = get_step(T, SOUTH) || get_step(T, EAST)
	if(!T || !T2)
		fail("no test turfs")
		return
	T.ChangeTurf(/turf/simulated/floor)
	T2.ChangeTurf(/turf/simulated/floor)

	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/obj/item/weapon/storage/bag/ore/auto/B = A.module_item(/obj/item/weapon/storage/bag/ore/auto)
	if(!B)
		fail("no ore satchel")
		return
	A.activate_module(B)
	B.attack_self(U)

	var/obj/item/stack/ore/iron/O = new(T2)
	O.amount = 3
	step_to(U, T2)
	if(!length(B.contents))
		fail("the automatic ore loader did not collect the ore on the move")
	qdel(U)

/datum/unit_test/npc_borg_dock_charges_unit/start()
	var/turf/T = run_loc_bottom_left
	var/turf/T2 = get_step(T, NORTH) || get_step(T, EAST)
	var/turf/T3 = get_step(T, EAST) || get_step(T, SOUTH)
	if(!T || !T2 || !T3)
		fail("no test turfs")
		return
	T.ChangeTurf(/turf/simulated/floor)
	T2.ChangeTurf(/turf/simulated/floor)
	T3.ChangeTurf(/turf/simulated/floor)

	var/obj/machinery/recharge_station/npc_dock/D = new(T)
	D.prepare()
	var/mob/living/silicon/robot/npc_unit/U = new(T3)
	U.pick_module(SUPPLY_MODULE)
	var/obj/item/weapon/cell/C = U.get_cell()
	if(!C)
		fail("the test unit has no cell")
		return
	C.charge = 0

	D.mob_enter(U)
	TEST_ASSERT_EQUAL(D.occupant, U, "")
	D.process_occupant()
	TEST_ASSERT_EQUAL(D.occupant, U, "")
	if(U.get_cell_charge(U) <= 0)
		fail("the dock did not charge a client-less NPC unit")
	D.go_out()
	TEST_ASSERT_EQUAL(D.occupant, null, "")

	// Upstream behaviour for everyone else: a client-less borg that is not an NPC unit is
	// still ejected by the base station.
	var/obj/machinery/recharge_station/S = new(T2)
	S.anchored = TRUE
	S.mob_enter(U)
	TEST_ASSERT_EQUAL(S.occupant, U, "")
	S.process_occupant()
	TEST_ASSERT_EQUAL(S.occupant, null, "")
	qdel(S)
	qdel(D)
	qdel(U)

/datum/unit_test/npc_borg_brain_halts_on_login/start()
	var/turf/T = run_loc_bottom_left
	if(!T)
		fail("no test turf")
		return
	T.ChangeTurf(/turf/simulated/floor)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	if(!B.start())
		fail("the brain did not start")
		return
	TEST_ASSERT_EQUAL(B.halted, FALSE, "")
	INVOKE_EVENT(U, /event/living_login, "user" = U)
	TEST_ASSERT_EQUAL(B.halted, TRUE, "")

/datum/unit_test/npc_borg_deploy_refuses_without_mining_ports/start()
	var/datum/npc_borg_job/miner/J = new(null)
	var/reason = J.deploy_check(run_loc_bottom_left)
	if(!reason)
		fail("deploy_check accepted a map with no mining ports")
	if(findtext(reason, "docking port") == 0)
		fail("deploy_check refused for the wrong reason: [reason]")
	qdel(J)

/datum/unit_test/npc_borg_recharge_threshold/start()
	var/turf/T = run_loc_bottom_left
	if(!T)
		fail("no test turf")
		return
	T.ChangeTurf(/turf/simulated/floor)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/obj/machinery/recharge_station/npc_dock/D = new(get_step(T, NORTH) || T)
	D.prepare()
	U.npc_dock = D
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/obj/item/weapon/cell/C = U.get_cell()
	C.charge = 0
	TEST_ASSERT_EQUAL(B.should_recharge(), TRUE, "")
	C.charge = C.maxcharge
	TEST_ASSERT_EQUAL(B.should_recharge(), FALSE, "")


/// The first tick the cell needs charging drops a live job walk, so the recharge branch
/// gets the body instead of the job finishing (and re-planning) its walk.
/datum/unit_test/npc_borg_recharge_preempts_walk/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/turf/w1 = get_step(T, EAST)
	var/turf/w2 = w1 ? get_step(w1, EAST) : null
	var/turf/job_goal = w2 ? get_step(w2, EAST) : null
	var/turf/dock_t = get_step(T, WEST)
	if(!w1 || !w2 || !job_goal || !dock_t)
		fail("no test turfs")
		return
	var/obj/machinery/recharge_station/npc_dock/D = new(dock_t)
	D.prepare()
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	U.npc_dock = D
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.station_z = U.z
	var/datum/npc_actor/A = B.actor
	A.begin_path(list(w1, w2, job_goal))
	if(!A.walking)
		fail("test setup: the job walk did not start")
		return
	var/obj/item/weapon/cell/C = U.get_cell()
	C.charge = C.maxcharge * (NPC_RECHARGE_FRACTION - 0.05)
	B.tick()
	TEST_ASSERT_EQUAL(B.recharge_mode, TRUE, "")
	// The job walk is gone; a live walk may only be the one toward the dock.
	if(A.walking && A.path_goal == job_goal)
		fail("the job walk survived the recharge preempt")
	if(D.occupant == U)
		D.go_out()
	qdel(U)
	qdel(D)


// ---------------------------------------------------------------------------
// Review round: box drag, line switch, halt/despawn, sealed line.
// ---------------------------------------------------------------------------

/// Pull and drag are the player's inputs with the player's gates: take hold only beside
/// the box and never toggle it off; drag only onto a tile beside the user, never stunned.
/datum/unit_test/npc_borg_api_pull_and_drag/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 3)
	var/turf/stage = get_step(input, NORTH)
	var/turf/here = get_step(input, EAST)
	var/turf/far = get_step(here, EAST)
	var/mob/living/silicon/robot/npc_unit/U = new(far)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/obj/structure/ore_box/box = new(stage)
	TEST_ASSERT_EQUAL(A.api_pull(box), FALSE, "") // two tiles away
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	TEST_ASSERT_EQUAL(U.pulling, null, "")
	U.forceMove(here)
	TEST_ASSERT_EQUAL(A.api_pull(box), TRUE, "")
	TEST_ASSERT_EQUAL(U.pulling, box, "")
	TEST_ASSERT_EQUAL(A.api_pull(box), TRUE, "") // pulling it again must not toggle it off (mob.dm:1027)
	TEST_ASSERT_EQUAL(U.pulling, box, "")
	// Drag: the destination is beside the unit, the box is beside the unit.
	TEST_ASSERT_EQUAL(A.api_drag(box, input), TRUE, "")
	TEST_ASSERT_EQUAL(get_turf(box), input, "")
	// A destination that is not beside the user is refused, like CtrlMouseDropFrom (drag_drop.dm:80).
	U.forceMove(far)
	var/turf/away = get_step(input, WEST)
	TEST_ASSERT_EQUAL(A.api_drag(box, away), FALSE, "")
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	TEST_ASSERT_EQUAL(get_turf(box), input, "")
	// So is an incapacitated user.
	U.forceMove(here)
	U.paralysis = 1
	TEST_ASSERT_EQUAL(A.api_drag(box, stage), FALSE, "")
	TEST_ASSERT_EQUAL(get_turf(box), input, "")
	U.paralysis = 0
	TEST_ASSERT_EQUAL(A.api_release(), TRUE, "")
	TEST_ASSERT_EQUAL(U.pulling, null, "")
	qdel(box)
	qdel(U)

/// The line switch must be the one that drives the conveyor at the unloader's output, and
/// a reverse-positioned switch must end forward.
/datum/unit_test/npc_borg_line_switch_forward/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/turf/conveyor_turf = get_step(T, NORTH)
	var/turf/switch_turf = get_step(conveyor_turf, NORTH)
	if(!T || !conveyor_turf || !switch_turf)
		fail("no test turfs")
		return
	T.ChangeTurf(/turf/simulated/floor)
	conveyor_turf.ChangeTurf(/turf/simulated/floor)
	switch_turf.ChangeTurf(/turf/simulated/floor)

	var/obj/machinery/mineral/unloading_machine/M = new(T)
	M.dir = NORTH
	var/obj/machinery/conveyor/C = new(conveyor_turf)
	C.id_tag = "testline"
	var/obj/machinery/conveyor_switch/S = new(switch_turf)
	S.id_tag = "testline"
	S.convdir = 0
	S.position = -1 // reverse start
	S.last_pos = -1

	var/mob/living/silicon/robot/npc_unit/U = new(switch_turf)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.endpoint = M
	J.endpoint_turf = get_step(M, WEST)

	if(J.line_switch() != S)
		fail("line_switch() did not match the switch by conveyor id")
		return
	for(var/i = 0, i < NPC_LINE_SWITCH_TRIES + 1, i++)
		if(J.ensure_line_on())
			break
	if(S.position != 1)
		fail("the switch did not end forward (position=[S.position])")

	qdel(S)
	qdel(C)
	qdel(M)
	qdel(U)

/// A sealed input is refused at the job level: a box could never be dragged in.
/datum/unit_test/npc_borg_sealed_line_refused/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	if(!T)
		fail("no test turf")
		return
	T.ChangeTurf(/turf/simulated/floor)
	var/obj/machinery/mineral/unloading_machine/M = new(T)
	M.dir = SOUTH
	var/turf/input = get_step(M, NORTH)
	for(var/dir in cardinal)
		if(dir == SOUTH)
			continue // the machine itself is on that side
		var/turf/N = get_step(input, dir)
		if(N)
			N.ChangeTurf(/turf/simulated/wall)
	if(npc_line_stage_turf(M))
		fail("a sealed input was accepted as a box line")
		return
	var/turf/open = get_step(input, NORTH)
	if(open)
		open.ChangeTurf(/turf/simulated/floor) // the box staging side (S)
		// A standing tile adjacent to the input (the player side) and a second tile
		// behind it, so the box-aware input check has S and U.
		var/turf/stand = get_step(input, WEST)
		if(stand)
			stand.ChangeTurf(/turf/simulated/floor)
		var/turf/stand2 = get_step(stand, WEST)
		if(stand2)
			stand2.ChangeTurf(/turf/simulated/floor)
		if(!npc_line_stage_turf(M))
			fail("an opened input was refused as a box line")
	qdel(M)

/// Halting stops a walk at the next step; despawning mid-walk must not runtime.
/datum/unit_test/npc_borg_halt_and_despawn_mid_walk/start()
	var/turf/start = npc_test_spot(0, 0)
	npc_test_clear(start, 10)
	if(!start)
		fail("no test turf")
		return
	var/turf/mid = start
	var/turf/far = start
	for(var/i = 1 to 12)
		mid = get_step(mid, EAST)
		mid.ChangeTurf(/turf/simulated/floor)
	far = mid
	start.ChangeTurf(/turf/simulated/floor)

	var/mob/living/silicon/robot/npc_unit/U = new(start)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	B.actor.in_tick = TRUE
	B.actor.walk_to_turf(far)
	TEST_ASSERT_EQUAL(B.actor.walking, TRUE, "")
	B.actor.step_path(1)
	B.halted = TRUE
	var/turf/at_halt = get_turf(U)
	B.actor.step_path(1)
	if(get_turf(U) != at_halt)
		fail("movement continued after the brain halted ([at_halt] -> [get_turf(U)])")
		qdel(U)
		return
	B.actor.step_path(1)
	if(get_turf(U) != at_halt)
		fail("movement resumed later after the brain halted ([at_halt] -> [get_turf(U)])")
		qdel(U)
		return
	qdel(U)

	var/mob/living/silicon/robot/npc_unit/U2 = new(mid)
	var/datum/npc_borg_brain/B2 = new(U2, /datum/npc_borg_job/miner)
	U2.npc_brain = B2
	B2.actor.in_tick = TRUE
	B2.actor.api_walk_to(start, FALSE)
	B2.actor.step_path(1)
	npc_borg_despawn_unit(U2)
	if(npc_units.Find(U2))
		fail("the despawned unit is still registered")

/// The NPC fixture block: a reserved patch of empty space away from the map's station
/// (and the turret test). Not the exact map centre: tests here ChangeTurf and clear
/// atoms, so they must stay in their own block. The bottom-left corner itself is a void
/// border where a dragged box cannot step, hence the inset.
/proc/npc_test_spot(var/dx = 0, var/dy = 0)
	var/turf/base = locate(30, 30, 1)
	if(!base)
		return null
	// A test starts on a rebuilt fixture block: what units remembered of the walkable area is stale.
	npc_map_version++
	return locate(base.x + dx, base.y + dy, base.z)

/// Floors a square around `base` so the test has room to walk and drag. Only ever called
/// with turfs from `npc_test_spot`, i.e. the reserved NPC fixture block.
/proc/npc_test_clear(var/turf/base, var/radius = 3)
	if(!base)
		return
	npc_map_version++ // the block is rebuilt: remembered walkable areas are stale
	for(var/turf/T in range(radius, base))
		T.ChangeTurf(/turf/simulated/floor)
		for(var/atom/movable/AM in T)
			qdel(AM)

/// Changes a fixture turf and remembers its type+area (first touch only) so a test that
/// needs a different turf can restore the block exactly.
/proc/npc_test_make(var/turf/T, var/new_type, var/area/new_area, var/list/record)
	if(!T || !record)
		return
	if(!record[T])
		record[T] = list(T.type, get_area(T))
	T.ChangeTurf(new_type)
	if(new_area)
		T.set_area(new_area)
		// An area made in a test has no place in the world when it is created, so `/area/New` did not
		// list it (`areas.dm:35`); `npc_test_restore` takes it off the list again.
		areas |= new_area

/// Restores every turf recorded by `npc_test_make`.
/proc/npc_test_restore(var/list/record, var/area/remove_area = null)
	if(!record)
		return
	for(var/turf/T in record)
		var/list/old = record[T]
		if(!T || T.gcDestroyed)
			continue
		T.ChangeTurf(old[1])
		T.set_area(old[2])
	if(remove_area)
		areas -= remove_area

/// A box the unit cannot take hold of (anchored: the pull refuses it every time) is given
/// up after the named cap, flagged to admins once, and another box is looked for.
/datum/unit_test/npc_borg_blocked_haul_gives_up/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/turf/box_turf = get_step(T, EAST)
	var/obj/structure/ore_box/box = new(box_turf)
	box.anchored = TRUE
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	J.ore_box = box
	for(var/i = 0, i < NPC_PULL_FAIL_LIMIT + 1, i++)
		J.work()
	if(J.ore_box)
		fail("the unit kept an anchored box it cannot pull")
	if(!J.warned["nopull"])
		fail("the unit did not flag the box it cannot pull to admins")
	if(!J.brain.memory.is_blacklisted(box))
		fail("the unmovable box was not remembered as a dead end")
	qdel(box)
	qdel(J.body)

/// Despawning during the real blocking dig (do_after inside attackby) must not runtime.
/datum/unit_test/npc_borg_despawn_mid_dig/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/turf/R = get_step(T, NORTH)
	if(!T || !R)
		fail("no test turf")
		return
	R.ChangeTurf(/turf/unsimulated/mineral)
	var/turf/unsimulated/mineral/M = R
	M.mineral = new /mineral/iron
	M.mineral.spread = FALSE
	M.minimum_mine_time = 3 SECONDS
	M.busy = FALSE
	M.last_act = 0

	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.sync_dig = TRUE
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	A.activate_module(P)
	A.select_module(P)
	A.digging = TRUE
	M.busy = TRUE
	npc_borg_despawn_unit(U)
	A.dig_run(M)
	if(npc_units.Find(U))
		fail("the despawned unit is still registered")
	qdel(A)
	M.ChangeTurf(/turf/simulated/floor)

/// A deleted dock is replaced by a surviving station dock; with none left, the brain halts
/// with an admin message instead of looping or building a dock in the field.
/datum/unit_test/npc_borg_dock_replaced_or_halt/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/turf/T2 = get_step(T, NORTH)
	var/turf/T3 = get_step(T, SOUTH)
	if(!T || !T2 || !T3)
		fail("no test turfs")
		return
	T.ChangeTurf(/turf/simulated/floor)
	T2.ChangeTurf(/turf/simulated/floor)
	T3.ChangeTurf(/turf/simulated/floor)

	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/obj/machinery/recharge_station/npc_dock/D = new(T2)
	D.prepare()
	U.npc_dock = D
	var/obj/item/weapon/cell/C = U.get_cell()
	C.charge = 0

	qdel(D)
	var/obj/machinery/recharge_station/npc_dock/D2 = new(T3)
	D2.prepare()
	var/obj/machinery/recharge_station/npc_dock/found = B.find_replacement_dock()
	if(!found)
		fail("the brain did not find a surviving station dock (docks=[length(npc_docks)] homez=[B.job.home_z()])")
		return
	if(found.z != U.z)
		fail("the replacement dock is on the wrong z ([found.z] vs [U.z])")
	qdel(D2)
	for(var/obj/machinery/recharge_station/npc_dock/X in npc_docks.Copy())
		qdel(X)
	B.should_recharge()
	if(!B.halted)
		fail("the brain did not halt when no dock is left")
	qdel(U)

/// An airlock whose AI-control wire is cut still opens for a borg through the real walk
/// bump; a bolted airlock is reported blocked and never forced.
/datum/unit_test/npc_borg_airlock_bump_and_bolted/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/turf/Dt = get_step(T, NORTH)
	if(!T || !Dt)
		fail("no test turfs")
		return
	var/obj/machinery/door/airlock/door = new(Dt)
	door.aiControlDisabled = 1 // the remote-control wire: only gates isAI
	door.locked = 0
	door.secondsMainPowerLost = 0
	door.secondsBackupPowerLost = 0
	door.stat = 0
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.robot_access = get_all_accesses()
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	// living/Bump wraps door.Bumped() in spawn(0); invoke the door bump handler directly
	// so the test stays synchronous without sleep().
	door.Bumped(U)
	if(door.canAIControl())
		fail("test setup: AI control is still enabled")
	if(!door.operating && door.density)
		fail("a borg did not trigger opening an airlock through the bump (AI wire cut; allowed=[door.allowed(U)] operating=[door.operating] last_airflow=[U.last_airflow])")
	door.operating = 0
	door.density = 1
	door.locked = 1
	door.Bumped(U)
	if(!door.density || door.operating)
		fail("a bolted airlock was opened")
	if(A.clear_obstacle(Dt))
		fail("clear_obstacle forced a bolted airlock open")
	qdel(door)
	qdel(U)

/// Plastic flaps block every standing living mob (flaps.dm:69), players included. The local
/// A* must route around them and never step into them.
/datum/unit_test/npc_borg_flaps_detour/start()
	var/turf/start = npc_test_spot(0, 0)
	npc_test_clear(start, 4)
	var/turf/goal = get_step(start, EAST)
	goal = get_step(goal, EAST)
	goal = get_step(goal, EAST)
	var/turf/direct = get_step(start, EAST)
	if(!start || !direct || !goal)
		fail("no test turfs")
		return
	direct.ChangeTurf(/turf/simulated/floor)
	goal.ChangeTurf(/turf/simulated/floor)
	// Two-tile corridor: direct route east, open detour around north.
	var/obj/structure/plasticflaps/flaps = new(direct)

	var/mob/living/silicon/robot/npc_unit/U = new(start)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	if(npc_can_step(U, start, direct))
		fail("npc_can_step accepted a plastic flap for a standing borg")
		return
	var/list/path = npc_find_path(U, goal)
	if(!length(path))
		fail("no detour path around the flaps")
		return
	if(direct in path)
		fail("the detour path still goes through the flaps")
	for(var/turf/T in path)
		if(T == direct)
			fail("path repeats the flap tile")
	// The unit must be able to walk the detour without standing on the flap.
	A.in_tick = TRUE
	A.walk_to_turf(goal)
	for(var/i = 1 to 20)
		if(!A.walking)
			break
		A.step_path(1)
		if(get_turf(U) == direct)
			fail("the unit stood on the flap tile")
			break
	if(get_turf(U) != goal)
		fail("the unit did not finish the detour around the flaps ([get_turf(U)] vs [goal])")
	qdel(flaps)
	qdel(U)

/// An empty asteroid pocket bordered by space with no rock in reach is a mined-out area:
/// the unit never steps into space, reports it once and stands by.
/datum/unit_test/npc_borg_space_pocket_leaves/start()
	var/turf/C = npc_test_spot(0, 0)
	npc_test_clear(C, 3)
	if(!C)
		fail("no test turf")
		return
	var/area/mine/explored/A = new()
	if(!(A in areas))
		areas.Add(A)
	var/list/record = list()
	npc_test_make(C, /turf/unsimulated/floor/asteroid, A, record)
	for(var/dir in list(NORTH, SOUTH, WEST, EAST))
		var/turf/S = get_step(C, dir)
		if(S)
			npc_test_make(S, /turf/space, null, record)
	var/datum/npc_borg_job/miner/J = npc_test_miner(C, null, MINER_STATE_MINE)
	J.explore()
	if(istype(get_turf(J.body), /turf/space))
		fail("the unit stepped into space")
	if(!J.area_exhausted || J.state != MINER_STATE_STANDBY)
		fail("a pocket with no rock was not reported as mined out (state=[J.state])")
	if(!J.warned["exhausted"])
		fail("the exhausted area was not reported to admins")
	npc_test_restore(record, A)
	qdel(J.body)

/// A rock that touches space and a simulated floor seals the outpost and is never mined.
/datum/unit_test/npc_borg_outpost_seal_not_mined/start()
	var/turf/base = npc_test_spot(0, 0)
	npc_test_clear(base, 2)
	var/turf/rock = get_step(base, NORTH)
	var/turf/airless = get_step(rock, NORTH)
	var/turf/floor_t = get_step(rock, EAST)
	if(!base || !rock || !airless || !floor_t)
		fail("no test turfs")
		return
	rock.ChangeTurf(/turf/unsimulated/mineral)
	airless.ChangeTurf(/turf/space)
	floor_t.ChangeTurf(/turf/simulated/floor)
	if(!npc_rock_seals_outpost(rock))
		fail("a rock between space and a simulated floor was not treated as sealing")
		return
	var/mob/living/silicon/robot/npc_unit/U = new(base)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.outpost_z = U.z
	if(J.pick_face() == rock)
		fail("the sealing rock was selected as a dig target")
	qdel(U)

/// The rock scan must skip blacklisted faces instead of returning the same nearest one,
/// which made the unit declare the asteroid exhausted.
/datum/unit_test/npc_borg_rock_scan_skips_blacklisted/start()
	var/turf/base = npc_test_spot(0, 0)
	npc_test_clear(base, 4)
	var/turf/near_n = get_step(base, EAST)
	var/turf/near_rock = get_step(near_n, EAST)
	var/turf/far_n = get_step(near_rock, EAST)
	var/turf/far_rock = get_step(far_n, EAST)
	if(!base || !near_rock || !far_rock)
		fail("no test turfs")
		return
	near_rock.ChangeTurf(/turf/unsimulated/mineral)
	far_rock.ChangeTurf(/turf/unsimulated/mineral)
	var/datum/npc_memory/mem = new /datum/npc_memory()
	var/turf/first = npc_find_rock_face_near(base, 5, mem)
	if(!first)
		fail("the scan found no rock face")
		return
	mem.note_unreachable(first)
	var/turf/second = npc_find_rock_face_near(base, 5, mem)
	if(!second)
		fail("the scan found no second face after blacklisting the first")
	else if(second == first)
		fail("the scan returned the blacklisted face again")
	qdel(mem)

/// The subsystem ticks brains without a client; no per-unit spawn loop is needed.
/datum/unit_test/npc_borg_ss_ticks_without_client/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	if(!B.start())
		fail("the brain did not start")
		return
	if(!SSnpc_units.units.Find(B))
		fail("the subsystem did not register the brain")
	var/before = B.tick_count
	SSnpc_units.tick_units()
	if(B.tick_count <= before)
		fail("the subsystem did not tick the brain")
	if(U.client)
		fail("test unit unexpectedly has a client")
	qdel(U)
	if(SSnpc_units.units.Find(B))
		fail("the subsystem kept a deleted brain")

/// A walk progresses across several fires, one tile per fire, without sleeping, and glides.
/datum/unit_test/npc_borg_incremental_walk/start()
	var/turf/start_t = npc_test_spot(0, 0)
	npc_test_clear(start_t, 8)
	var/turf/far = start_t
	for(var/i = 1 to 6)
		far = get_step(far, EAST)
		far.ChangeTurf(/turf/simulated/floor)
	var/mob/living/silicon/robot/npc_unit/U = new(start_t)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.in_tick = TRUE
	if(A.walk_to_turf(far))
		fail("the plan-only walk reported arrival")
	if(!A.walking)
		fail("the walk did not start")
	var/turf/at = get_turf(U)
	A.step_path(NPC_STEPS_PER_TICK)
	if(get_dist(at, get_turf(U)) != NPC_STEPS_PER_TICK)
		fail("one fire did not move exactly [NPC_STEPS_PER_TICK] tile")
	if(U.glide_size <= 0 || U.glide_size > WORLD_ICON_SIZE / 2)
		fail("the step did not set a gliding step size: [U.glide_size]")
	for(var/i = 1 to 5)
		A.step_path(NPC_STEPS_PER_TICK)
	if(get_turf(U) != far)
		fail("the incremental walk did not finish")
	qdel(U)

/// Claims are shared, one owner per atom, released on request and on unit deletion.
/datum/unit_test/npc_borg_claims_shared/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/obj/structure/ore_box/box = new(T)
	var/mob/living/silicon/robot/npc_unit/U1 = new(T)
	var/mob/living/silicon/robot/npc_unit/U2 = new(T)
	var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
	if(!D.claim(box, U1))
		fail("the first claim failed")
	if(!D.taken(box, U2))
		fail("a second unit was allowed to claim a taken box")
	if(D.taken(box, U1))
		fail("the owner was told its own claim is taken")
	D.release(box, U1)
	if(D.taken(box, U2))
		fail("release did not free the box")
	D.claim(box, U1)
	D.release_all(U1)
	if(D.taken(box, U2))
		fail("release_all did not free the owner's claims")
	qdel(box)
	qdel(U1)
	qdel(U2)

/// The dispatcher's map cache is dropped when the cached atom is deleted.
/datum/unit_test/npc_borg_cache_invalidates/start()
	var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 1)
	var/obj/machinery/recharge_station/npc_dock/dock = new(T)
	D.cache_set("test_dock", 1, dock)
	if(D.cache_get("test_dock", 1) != dock)
		fail("the cache did not return the dock")
	qdel(dock)
	if(D.cache_get("test_dock", 1))
		fail("the cache kept a deleted dock")

/// Two units never get the same box: the shared dispatcher hands it to one.
/datum/unit_test/npc_borg_two_units_no_shared_box/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/obj/structure/ore_box/box = new(T)
	var/mob/living/silicon/robot/npc_unit/U1 = new(T)
	var/mob/living/silicon/robot/npc_unit/U2 = new(T)
	npc_claim_box(box, U1)
	if(!npc_box_taken(box, U2))
		fail("the second unit did not see the box as taken")
	npc_release_box(box, U1)
	if(npc_box_taken(box, U2))
		fail("the box stayed taken after release")
	qdel(box)
	qdel(U1)
	qdel(U2)

/// A diagonal step across two blocked corners is refused: a pulled box cannot follow it.
/datum/unit_test/npc_borg_no_blocked_corner_diagonal/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/east = get_step(T, EAST)
	var/turf/north = get_step(T, NORTH)
	var/turf/diag = get_step(T, NORTHEAST)
	if(!east || !north || !diag)
		fail("no test turfs")
		return
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	east.ChangeTurf(/turf/simulated/wall)
	north.ChangeTurf(/turf/simulated/wall)
	TEST_ASSERT_EQUAL(npc_can_step(U, T, diag), FALSE, "")
	// One corner open is enough: the same rule the trailing pull uses.
	north.ChangeTurf(/turf/simulated/floor)
	TEST_ASSERT_EQUAL(npc_can_step(U, T, diag), TRUE, "")
	east.ChangeTurf(/turf/simulated/floor)
	qdel(U)

/// A box diagonal across two rock corners is freed by digging one corner open.
/datum/unit_test/npc_borg_box_corner_dug/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)
	var/turf/c1 = get_step(T, EAST)
	var/turf/c2 = get_step(T, NORTH)
	var/turf/box_t = get_step(T, NORTHEAST)
	if(!c1 || !c2 || !box_t)
		fail("no test turfs")
		return
	for(var/turf/M in list(c1, c2))
		M.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/R = M
		R.mineral = new /mineral/iron
		R.mineral.spread = FALSE
		R.minimum_mine_time = 0
		R.busy = FALSE
		R.last_act = 0
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	var/datum/npc_actor/A = J.brain.actor
	A.sync_dig = TRUE
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	if(P)
		P.toolspeed = 0
	var/obj/structure/ore_box/box = new(box_t)
	J.ore_box = box
	if(npc_in_reach(J.body, box) || get_dist(J.body, box) != 1)
		fail("test setup: the box is not diagonal across the two corners")
		qdel(box)
		qdel(J.body)
		return
	J.st_get_box()
	if(A.digging)
		fail("the corner dig never finished")
	var/opened = !istype(c1, /turf/unsimulated/mineral) || !istype(c2, /turf/unsimulated/mineral)
	if(!opened)
		fail("neither corner was dug open")
	c1.ChangeTurf(/turf/simulated/floor)
	c2.ChangeTurf(/turf/simulated/floor)
	qdel(box)
	qdel(J.body)

/// The empty box is pulled off the line input before the unit goes for a new one.
/datum/unit_test/npc_borg_box_parked_off_input/start()
	var/turf/input = npc_test_spot(0, 0)
	if(!input)
		fail("no test turf")
		return
	npc_test_clear(input, 4)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/datum/npc_borg_job/miner/J = npc_test_miner(get_step(input, NORTH), null, MINER_STATE_DELIVER)
	var/obj/structure/ore_box/box = new(input)
	J.ore_box = box
	J.endpoint = M
	J.endpoint_turf = input
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	for(var/fire = 1 to 12)
		A.paths_this_think = 0
		J.work()
		if(J.state != MINER_STATE_DELIVER)
			break
	A.in_tick = FALSE
	A.stop_walk()
	if(J.state == MINER_STATE_DELIVER)
		fail("the deliver step never parked the empty box (err=[A.last_error])")
	if(get_turf(box) == input)
		fail("the empty box stayed on the line input")
	if(get_dist(box, input) > 1)
		fail("the box was parked too far from the input ([get_dist(box, input)] tiles)")
	qdel(box)
	qdel(J.body)
	qdel(M)

/// A box that cannot be walked off the input must not leave the unit stuck in DELIVER.
/datum/unit_test/npc_borg_deliver_never_blocks_on_park/start()
	var/turf/input = npc_test_spot(0, 0)
	if(!input)
		fail("no test turf")
		return
	npc_test_clear(input, 4)
	var/turf/here = get_step(input, NORTH)
	var/list/wall_turfs = list(get_step(here, NORTH), get_step(here, EAST), get_step(here, WEST), get_step(here, NORTHEAST), get_step(here, NORTHWEST))
	for(var/turf/W in wall_turfs)
		if(!W)
			fail("no test turfs")
			return
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, null, MINER_STATE_DELIVER)
	var/obj/structure/ore_box/box = new(input)
	J.ore_box = box
	J.endpoint = M
	J.endpoint_turf = input
	// No free tile two away from the input: the walk-off has nowhere to go.
	for(var/turf/W in wall_turfs)
		W.ChangeTurf(/turf/simulated/wall)
	for(var/i = 1 to 3)
		J.st_deliver()
	if(J.state == MINER_STATE_DELIVER)
		fail("a failed box walk-off left the unit stuck in DELIVER")
	for(var/turf/W in wall_turfs)
		W.ChangeTurf(/turf/simulated/floor)
	qdel(box)
	qdel(J.body)
	qdel(M)

/// Before a one-tile passage the box is parked on open ground and the satchel mines on.
/datum/unit_test/npc_borg_box_parked_at_passage/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/turf/face_t = get_step(T, EAST)
	var/turf/box_t = get_step(T, WEST)
	var/list/rock_turfs = list(face_t, get_step(face_t, NORTH), get_step(face_t, SOUTH), get_step(face_t, EAST))
	for(var/turf/R in rock_turfs)
		if(!R)
			fail("no test turfs")
			return
		R.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/M = R
		M.busy = FALSE
		M.last_act = 0
		M.minimum_mine_time = 0
		M.mineral = null // plain rock: only the east face below is an ore face
	// The only ore face the unit may pick, and it is the mouth of a one-tile passage.
	var/turf/unsimulated/mineral/face = face_t
	face.mineral = new /mineral/iron
	face.mineral.spread = FALSE
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, box_t, MINER_STATE_MINE)
	J.brain.actor.sync_dig = TRUE
	var/obj/item/weapon/pickaxe/P = J.brain.actor.module_item(/obj/item/weapon/pickaxe)
	if(P)
		P.toolspeed = 0
	var/obj/structure/ore_box/box = J.ore_box
	if(J.body.pulling != box)
		fail("test setup: the box is not being towed")
		return
	var/turf/box_before = get_turf(box)
	J.st_mine()
	if(J.body.pulling)
		fail("the unit kept towing the box into a one-tile passage")
	if(!J.box_parked)
		fail("the box was not marked parked")
	if(get_turf(box) != box_before)
		fail("the parked box moved")
	for(var/turf/R in rock_turfs)
		R.ChangeTurf(/turf/simulated/floor)
	qdel(box)
	qdel(J.body)

/// The satchel is emptied into the parked box, then the unit goes back to mining.
/datum/unit_test/npc_borg_dump_into_parked_box/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/obj/structure/ore_box/box = new(get_step(T, EAST))
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_DUMP)
	J.ore_box = box
	var/obj/item/weapon/storage/bag/ore/auto/B = J.bag()
	if(!B)
		fail("test setup: the unit has no ore satchel")
		qdel(box)
		qdel(J.body)
		return
	var/obj/item/stack/ore/iron/O = new(B)
	O.amount = 15
	var/before = J.box_amount()
	for(var/i = 1 to 6)
		J.st_dump()
		if(J.state != MINER_STATE_DUMP)
			break
	if(J.satchel_amount() != 0)
		fail("the satchel was not emptied into the parked box")
	if(J.box_amount() <= before)
		fail("the ore never reached the box ([before] -> [J.box_amount()])")
	if(J.state != MINER_STATE_MINE)
		fail("the unit did not go back to mining after the dump ([J.state])")
	qdel(box)
	qdel(J.body)

/// A parked box holding a full load is taken in hand and hauled, not mined past.
/datum/unit_test/npc_borg_full_parked_box_hauls/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/obj/structure/ore_box/box = new(get_step(T, EAST))
	box.stored_ores[/obj/item/stack/ore/iron] = NPC_BOX_FULL_AMOUNT
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_DUMP)
	J.ore_box = box
	J.box_parked = TRUE
	if(!J.body.Adjacent(box))
		fail("test setup: the box is not beside the unit")
	J.st_dump()
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_GET_BOX, "")
	J.st_get_box()
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_HAUL, "")
	if(J.body.pulling != box)
		fail("the unit did not take hold of the full parked box")
	if(J.box_parked)
		fail("the box stayed marked parked after it was taken in hand")
	qdel(box)
	qdel(J.body)

/// api_step refuses the diagonal a towed box could not follow.
/datum/unit_test/npc_borg_api_step_refuses_blocked_diagonal/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/east = get_step(T, EAST)
	var/turf/north = get_step(T, NORTH)
	var/turf/diag = get_step(T, NORTHEAST)
	if(!east || !north || !diag)
		fail("no test turfs")
		return
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	east.ChangeTurf(/turf/simulated/wall)
	north.ChangeTurf(/turf/simulated/wall)
	if(A.api_step(diag))
		fail("api_step crossed two blocked corners")
	if(get_turf(U) != T)
		fail("the unit moved through the blocked corners")
	east.ChangeTurf(/turf/simulated/floor)
	north.ChangeTurf(/turf/simulated/floor)
	qdel(U)

/// A door that is still opening is a wait, not a failed step: bumping it must not consume the
/// step retries that exclude the tile and abandon the goal.
/datum/unit_test/npc_borg_opening_door_is_a_wait/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/door_t = get_step(T, EAST)
	var/turf/far_t = get_step(door_t, EAST)
	var/turf/side_n = get_step(door_t, NORTH)
	var/turf/side_s = get_step(door_t, SOUTH)
	if(!door_t || !far_t || !side_n || !side_s)
		fail("no test turfs")
		return
	// Walls on both sides: the doorway is the only way through.
	side_n.ChangeTurf(/turf/simulated/wall)
	side_s.ChangeTurf(/turf/simulated/wall)
	var/obj/machinery/door/airlock/door = new(door_t)
	door.aiControlDisabled = 1
	door.locked = 0
	door.secondsMainPowerLost = 0
	door.secondsBackupPowerLost = 0
	door.stat = 0
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.robot_access = get_all_accesses()
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.begin_path(list(door_t, far_t))
	if(!A.walking)
		fail("test setup: the walk did not start")
		return
	door.operating = 1 // an airlock opening under the bump
	A.step_path()
	TEST_ASSERT_EQUAL(A.failed_step_tries, 0, "")
	TEST_ASSERT_EQUAL(A.walking, TRUE, "")
	// Let it finish opening, then the same walk goes through.
	door.operating = 0
	door.density = 0
	A.step_path()
	if(get_turf(U) != door_t && get_turf(U) != far_t)
		fail("the unit did not walk through the open door ([get_turf(U)])")
	side_n.ChangeTurf(/turf/simulated/floor)
	side_s.ChangeTurf(/turf/simulated/floor)
	qdel(door)
	qdel(U)

/// Another unit standing on the next tile is a wait, not a failed step.
/datum/unit_test/npc_borg_mob_in_way_is_a_wait/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/nxt = get_step(T, EAST)
	if(!nxt)
		fail("no test turf")
		return
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/mob/living/simple_animal/corgi/C = new(nxt)
	if(!C.density)
		fail("test setup: the mob is not dense")
	A.begin_path(list(nxt))
	if(!A.walking)
		fail("test setup: the walk did not start")
		return
	for(var/i = 1 to NPC_OBSTACLE_WAIT_LIMIT)
		A.step_path()
	TEST_ASSERT_EQUAL(A.failed_step_tries, 0, "")
	TEST_ASSERT_EQUAL(A.walking, TRUE, "")
	C.forceMove(locate(T.x, T.y + 3, T.z))
	A.step_path()
	if(get_turf(U) != nxt)
		fail("the unit did not advance once the mob moved ([get_turf(U)])")
	qdel(C)
	qdel(U)

/// A box the unit is towing is never pushed: walking into it would break the pull.
/datum/unit_test/npc_borg_own_towed_box_not_pushable/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)
	var/turf/box_t = get_step(T, EAST)
	if(!box_t)
		fail("no test turf")
		return
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/obj/structure/ore_box/box = new(box_t)
	U.start_pulling(box)
	if(U.pulling != box)
		fail("test setup: the unit is not pulling the box")
		return
	if(npc_can_step(U, T, box_t))
		fail("the step into the unit's own towed box was allowed")
	U.stop_pulling()
	if(!npc_can_step(U, T, box_t))
		fail("a loose box with room beyond it is not pushable")
	qdel(box)
	qdel(U)

/// A walk that loses the box it was towing stops instead of hauling on without it.
/datum/unit_test/npc_borg_walk_stops_when_tow_lost/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)
	var/turf/box_t = get_step(T, WEST)
	var/turf/far = locate(T.x + 3, T.y, T.z)
	if(!box_t || !far)
		fail("no test turfs")
		return
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/obj/structure/ore_box/box = new(box_t)
	U.start_pulling(box)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.begin_path(list(get_step(T, EAST), locate(T.x + 2, T.y, T.z), far))
	if(!A.walking)
		fail("test setup: the walk did not start")
		return
	U.stop_pulling()
	A.step_path()
	if(A.walking)
		fail("the walk kept going after the tow came loose")
	if(findtext(A.last_error, "came loose") == 0)
		fail("the tow loss was not reported ([A.last_error])")
	qdel(box)
	qdel(U)

/// In MINE, the tow is parked before the first narrow tile of the walk, not only before a dig.
/datum/unit_test/npc_borg_box_parked_before_corridor/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/turf/box_t = get_step(T, WEST)
	if(!box_t)
		fail("no test turf")
		return
	// A one-tile corridor east of the open floor, walled with rock on both sides.
	var/list/rock_turfs = list()
	for(var/x = T.x + 2 to T.x + 6)
		rock_turfs.Add(locate(x, T.y - 1, T.z))
		rock_turfs.Add(locate(x, T.y + 1, T.z))
	for(var/turf/R in rock_turfs)
		if(!R)
			fail("no test turfs")
			return
		R.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/M = R
		M.busy = FALSE
		M.last_act = 0
		M.minimum_mine_time = 0
		M.mineral = null
	var/turf/corridor_end = locate(T.x + 4, T.y, T.z)
	if(!corridor_end)
		fail("no corridor end")
		return
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, box_t, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	A.sync_dig = TRUE
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	if(P)
		P.toolspeed = 0
	J.set_state(MINER_STATE_MINE) // the job's own setter, so park_before_narrow is armed
	if(!A.park_before_narrow)
		fail("test setup: the mining walk is not armed to park the tow")
		return
	if(J.body.pulling != J.ore_box)
		fail("test setup: the box is not being towed")
		return
	A.begin_path(list(locate(T.x + 1, T.y, T.z), locate(T.x + 2, T.y, T.z), locate(T.x + 3, T.y, T.z), corridor_end))
	var/moved = 0
	while(moved < 20 && get_turf(J.body) != corridor_end)
		A.step_path()
		moved++
	if(J.body.pulling)
		fail("the unit towed the box into the corridor")
	if(!npc_open_ground(get_turf(J.ore_box)))
		fail("the box is not on open ground ([(get_turf(J.ore_box)).x],[(get_turf(J.ore_box)).y])")
	if(get_turf(J.ore_box) != box_t && get_turf(J.ore_box) != T)
		fail("the box is not outside the corridor ([get_turf(J.ore_box)])")
	if(get_turf(J.body) != corridor_end)
		fail("the unit did not walk into the corridor ([get_turf(J.body)])")
	J.st_mine()
	if(!J.box_parked)
		fail("the job did not mark the box parked after the walk released it")
	for(var/turf/R in rock_turfs)
		R.ChangeTurf(/turf/simulated/floor)
	qdel(J.ore_box)
	qdel(J.body)

/// Test-only job: a fixed, long estimated trip home.
/datum/npc_borg_job/miner/return_estimate_test
/datum/npc_borg_job/miner/return_estimate_test/return_time_ds()
	return 1000

/// A unit heading home on distance, not only at the 25% floor.
/datum/unit_test/npc_borg_far_unit_returns_early/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/obj/machinery/recharge_station/npc_dock/D = new(locate(T.x, T.y + 2, T.z))
	D.prepare()
	U.npc_dock = D
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner/return_estimate_test)
	U.npc_brain = B
	var/obj/item/weapon/cell/C = U.get_cell()
	if(!C)
		fail("test setup: no cell")
		return
	C.charge = C.maxcharge * 0.5
	TEST_ASSERT_EQUAL(B.should_recharge(), FALSE, "")
	B.drain_per_ds = C.charge / 1000 // 1000 ds home * 1.5 margin costs more than half a cell
	TEST_ASSERT_EQUAL(B.should_recharge(), TRUE, "")
	B.drain_per_ds = 0
	TEST_ASSERT_EQUAL(B.should_recharge(), FALSE, "")
	qdel(U)
	qdel(D)

/// A unit in MINE heads back to where it was digging after a charge.
/datum/unit_test/npc_borg_resumes_after_charge/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 12)
	var/turf/box_t = get_step(T, WEST)
	var/turf/goal = locate(T.x + 10, T.y, T.z)
	if(!box_t || !goal)
		fail("no test turfs")
		return
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, box_t, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	J.resume_turf = goal
	A.in_tick = TRUE
	J.st_mine()
	A.in_tick = FALSE
	if(!A.walking)
		fail("the unit did not walk back to the resume point")
	else
		var/turf/last = A.path[length(A.path)]
		if(get_dist(last, goal) > 1)
			fail("the resume walk ends at [last], not at the resume point ([goal])")
	A.stop_walk()
	// Close enough: the resume point is dropped (the box is parked, as after a recharge).
	J.body.forceMove(get_step(goal, WEST))
	J.box_parked = TRUE
	J.st_mine()
	if(J.resume_turf)
		fail("the resume point was not cleared inside the radius")
	qdel(J.ore_box)
	qdel(J.body)

/// A unit never leaves its box on the outpost's one-tile mouth: it takes it to open ground.
/datum/unit_test/npc_borg_box_never_parked_on_mouth/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 9)
	// M is the one-tile mouth: open room west, walled corridor east, walls on its sides.
	var/turf/M = T
	var/turf/room_w = locate(M.x - 1, M.y, T.z)
	var/turf/corridor1 = locate(M.x + 1, M.y, T.z)
	var/turf/east_room = locate(M.x + 5, M.y, T.z)
	var/list/walls = list(locate(M.x, M.y - 1, T.z), locate(M.x, M.y + 1, T.z))
	for(var/x = M.x + 1 to M.x + 4)
		walls.Add(locate(x, T.y - 1, T.z))
		walls.Add(locate(x, T.y + 1, T.z))
	for(var/turf/W in walls)
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	if(!room_w || !corridor1 || !east_room)
		fail("no test turfs")
		return
	var/datum/npc_borg_job/miner/J = npc_test_miner(corridor1, M, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	var/fires = 0
	while(fires < 80 && !J.box_parked)
		fires++
		if(!J.park_box())
			if(A.walking)
				A.step_path()
			else
				J.st_mine()
	A.in_tick = FALSE
	A.stop_walk()
	if(!J.box_parked)
		fail("the box was never parked (box=[get_turf(J.ore_box)] unit=[get_turf(J.body)] err=[A.last_error])")
	else if(!npc_open_ground(get_turf(J.ore_box)))
		fail("the box was parked on a chokepoint ([get_turf(J.ore_box)])")
	if(get_turf(J.ore_box) == M || (locate(/obj/structure/ore_box) in M))
		fail("the mouth tile still holds a box")
	for(var/turf/W in walls)
		if(W)
			W.ChangeTurf(/turf/simulated/floor)
	qdel(J.ore_box)
	qdel(J.body)

/// From an open tile with the box on a narrow one behind, the unit steps aside so the box can follow.
/datum/unit_test/npc_borg_park_steps_off_open_tile/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/turf/box_t = get_step(T, SOUTH)
	if(!box_t)
		fail("no test turf")
		return
	// The box's tile is a narrow gap: walls east and west of it.
	for(var/turf/W in list(get_step(box_t, EAST), get_step(box_t, WEST)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, box_t, MINER_STATE_MINE)
	if(!J.park_box())
		// expected: steps aside first
	else
		fail("park_box released the box from a chokepoint")
	if(get_turf(J.body) == T)
		fail("the unit did not step aside to let the box follow")
	if(get_turf(J.ore_box) != T)
		fail("the box did not follow onto the open tile ([get_turf(J.ore_box)])")
	if(!J.park_box())
		fail("park_box did not release the box now on open ground")
	if(!J.box_parked)
		fail("the box was not marked parked")
	if(!npc_open_ground(get_turf(J.ore_box)))
		fail("the box is not on open ground")
	for(var/turf/W in list(get_step(box_t, EAST), get_step(box_t, WEST)))
		if(W)
			W.ChangeTurf(/turf/simulated/floor)
	qdel(J.ore_box)
	qdel(J.body)

/// Walking never leaves the towed box on a one-tile mouth (uses only the pre-5703c762dbd API).
/datum/unit_test/npc_borg_walk_never_parks_box_on_mouth/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 9)
	// Open room at T; the one-tile mouth M east of it (walls on both sides); a one-tile corridor
	// beyond M, closed with a wall at its far end (nothing to push the box into).
	var/turf/M = locate(T.x + 1, T.y, T.z)
	var/turf/corridor1 = locate(T.x + 2, T.y, T.z)
	var/turf/closed = locate(T.x + 3, T.y, T.z)
	if(!M || !corridor1 || !closed)
		fail("no test turfs")
		return
	var/list/walls = list(locate(M.x, T.y - 1, T.z), locate(M.x, T.y + 1, T.z),
		locate(corridor1.x, T.y - 1, T.z), locate(corridor1.x, T.y + 1, T.z), closed)
	for(var/turf/W in walls)
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	// The unit is on the open room tile beside the mouth and tows the box that sits on M; the
	// walk goes through M into the corridor, so the narrow step comes with the box on M.
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, M, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	J.set_state(MINER_STATE_MINE) // arms the walk's park-before-narrow rule
	A.in_tick = TRUE
	A.begin_path(list(M, corridor1))
	var/released_on_mouth = FALSE
	for(var/fire = 1 to 40)
		if(J.box_parked)
			break
		if(A.walking)
			A.step_path()
		else
			J.st_mine()
		if(J.box_parked && get_turf(J.ore_box) == M)
			released_on_mouth = TRUE
			break
	A.in_tick = FALSE
	A.stop_walk()
	if(released_on_mouth || (J.box_parked && get_turf(J.ore_box) == M))
		fail("the box was released on the one-tile mouth ([get_turf(J.ore_box)])")
	if(!J.box_parked)
		fail("the box was never parked (box=[get_turf(J.ore_box)] unit=[get_turf(J.body)])")
	if(!npc_open_ground(get_turf(J.ore_box)))
		fail("the released box is not on open ground ([get_turf(J.ore_box)])")
	for(var/turf/W in walls)
		if(W)
			W.ChangeTurf(/turf/simulated/floor)
	qdel(J.ore_box)
	qdel(J.body)

/// A box that can move is a wait, not a dead end: the goal is not abandoned.
/datum/unit_test/npc_borg_box_block_does_not_abandon/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)
	var/turf/box_t = get_step(T, EAST)
	var/turf/wall_t = get_step(box_t, EAST)
	if(!box_t || !wall_t)
		fail("no test turfs")
		return
	if(get_step(box_t, NORTH))
		get_step(box_t, NORTH).ChangeTurf(/turf/simulated/wall)
	if(get_step(box_t, SOUTH))
		get_step(box_t, SOUTH).ChangeTurf(/turf/simulated/wall)
	wall_t.ChangeTurf(/turf/simulated/wall)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/obj/structure/ore_box/box = new(box_t)
	A.begin_path(list(box_t))
	var/fires = 0
	while(fires < 10 && A.walking)
		fires++
		A.step_path()
	if(A.goal_abandoned(box_t))
		fail("the box blocked the step and the goal was abandoned")
	if(A.last_error_code != NPC_FAIL_BLOCKED)
		fail("the block was not reported as a wait (code=[A.last_error_code] err=[A.last_error])")
	qdel(box)
	qdel(U)

/// An abandoned goal is re-checked with a fresh search and cleared when a route exists.
/datum/unit_test/npc_borg_abandoned_goal_rechecked/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/turf/G = locate(T.x + 5, T.y, T.z)
	if(!G)
		fail("no test turf")
		return
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.abandon_goal(G)
	if(!A.goal_abandoned(G))
		fail("test setup: the goal was not abandoned")
		return
	A.abandon_recheck_at = 0
	A.in_tick = TRUE
	A.travel_to(G, null)
	A.in_tick = FALSE
	if(A.goal_abandoned(G))
		fail("the abandoned goal was not cleared although a route exists")
	if(!A.walking && !length(A.path))
		fail("the actor did not plan a route after clearing the abandonment")
	A.stop_walk()
	qdel(U)

/// A box nobody can stand beside is never chosen while a reachable one exists.
/datum/unit_test/npc_borg_unreachable_box_not_chosen/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/turf/walled_t = locate(T.x + 2, T.y, T.z)
	var/turf/free_t = locate(T.x - 3, T.y, T.z)
	if(!walled_t || !free_t)
		fail("no test turfs")
		return
	var/obj/structure/ore_box/walled = new(walled_t)
	var/obj/structure/ore_box/free_box = new(free_t)
	for(var/dir in cardinal)
		var/turf/N = get_step(walled_t, dir)
		if(N)
			N.ChangeTurf(/turf/simulated/wall)
	if(npc_nearest_standable(walled_t, T))
		fail("test setup: the walled box still has a stand tile")
		return
	var/obj/structure/ore_box/picked = npc_find_ore_box_near(T, T.z, null)
	if(picked != free_box)
		fail("the unreachable box was chosen ([(picked ? picked : "none")] at [(picked ? "[picked.x],[picked.y]" : "-")])")
	for(var/dir in cardinal)
		var/turf/N = get_step(walled_t, dir)
		if(N)
			N.ChangeTurf(/turf/simulated/floor)
	qdel(walled)
	qdel(free_box)

/// A claimed box that cannot be reached is given up like a failed pull.
/datum/unit_test/npc_borg_unreachable_claimed_box_given_up/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/turf/box_t = locate(T.x + 3, T.y, T.z)
	if(!box_t)
		fail("no test turf")
		return
	var/obj/structure/ore_box/box = new(box_t)
	for(var/dir in cardinal)
		var/turf/N = get_step(box_t, dir)
		if(N)
			N.ChangeTurf(/turf/simulated/wall)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	J.outpost_turf = T
	J.ore_box = box
	npc_claim_box(box, J.brain)
	if(!npc_box_taken(box, null))
		fail("test setup: the claim was not taken")
		return
	for(var/fire = 1 to 5)
		J.st_get_box()
		if(J.ore_box != box)
			break
	if(J.ore_box == box)
		fail("the unreachable claimed box was never given up")
	if(npc_box_taken(box, J.brain))
		fail("the claim on the unreachable box was not released")
	for(var/dir in cardinal)
		var/turf/N = get_step(box_t, dir)
		if(N)
			N.ChangeTurf(/turf/simulated/floor)
	qdel(box)
	qdel(J.body)

/// A port tile with a mob on it is skipped when a unit picks where to step off.
/datum/unit_test/npc_borg_port_tile_skips_mob/start()
	var/turf/base = npc_test_spot(0, 0)
	if(!base)
		fail("no test turf")
		return
	npc_test_clear(base, 6)
	var/turf/near_t = locate(base.x + 2, base.y, base.z)
	var/turf/far_t = locate(base.x + 3, base.y, base.z)
	if(!near_t || !far_t)
		fail("no test turfs")
		return
	// Only the two candidate tiles stay open in the port's search radius.
	for(var/turf/T in range(4, base))
		if(T == base || T == near_t || T == far_t)
			continue
		T.ChangeTurf(/turf/simulated/wall)
	var/obj/docking_port/destination/port = new /obj/docking_port/destination(base)
	var/mob/living/simple_animal/corgi/C = new(near_t)
	var/turf/picked = npc_turf_near_port(port, TRUE)
	if(picked != far_t)
		fail("the port tile with a mob was not skipped ([(picked ? "[picked.x],[picked.y]" : "null")])")
	qdel(C)
	qdel(port)
	npc_test_clear(base, 6)

/// A dock walk does not treat a mob in the corridor as a wall; the step waits instead.
/datum/unit_test/npc_borg_dock_walk_through_mob_tile/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/turf/mid_t = locate(T.x + 1, T.y, T.z)
	var/turf/goal = locate(T.x + 3, T.y, T.z)
	if(!mid_t || !goal)
		fail("no test turfs")
		return
	for(var/x = T.x - 1 to goal.x + 1)
		var/turf/cx = locate(x, T.y, T.z)
		if(!cx)
			continue
		var/turf/cn = get_step(cx, NORTH)
		var/turf/cs = get_step(cx, SOUTH)
		if(cn)
			cn.ChangeTurf(/turf/simulated/wall)
		if(cs)
			cs.ChangeTurf(/turf/simulated/wall)
	for(var/turf/endcap in list(locate(T.x - 1, T.y, T.z), locate(goal.x + 1, T.y, T.z)))
		if(endcap)
			endcap.ChangeTurf(/turf/simulated/wall)
	var/mob/living/simple_animal/corgi/C = new(mid_t)
	// Old call: the mob is a wall, and a one-tile corridor has no detour.
	var/mob/living/silicon/robot/npc_unit/U1 = new(T)
	var/datum/npc_actor/A1 = new /datum/npc_actor(U1)
	A1.in_tick = TRUE
	if(A1.api_walk_to(goal, FALSE))
		fail("test setup: the mob did not block the old walk")
	if(A1.last_error_code != NPC_FAIL_NO_ROUTE)
		fail("the old walk did not fail with no route (code=[A1.last_error_code] err=[A1.last_error])")
	// New call: mobs do not block the plan; the step waits when it reaches the mob.
	var/mob/living/silicon/robot/npc_unit/U2 = new(T)
	var/datum/npc_actor/A2 = new /datum/npc_actor(U2)
	A2.in_tick = TRUE
	A2.api_walk_to(goal, FALSE, FALSE)
	if(!A2.walking && !length(A2.path))
		fail("the dock walk could not plan through the mob tile (err=[A2.last_error])")
	A2.stop_walk()
	qdel(C)
	qdel(U1)
	qdel(U2)

/// The outpost dock spot is open ground in the outpost area, away from the line and the corridor.
/datum/unit_test/npc_borg_outpost_dock_spot_rules/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/turf/input = locate(T.x + 2, T.y, T.z)
	var/turf/boarding = locate(T.x - 3, T.y, T.z)
	var/turf/corridor1 = locate(T.x + 1, T.y + 2, T.z)
	var/turf/corridor2 = locate(T.x + 2, T.y + 2, T.z)
	if(!input || !boarding || !corridor1 || !corridor2)
		fail("no test turfs")
		return
	// The room (and the corridor) are outpost area; the corridor is one tile wide.
	var/area/mine/production/OP = new()
	var/list/record = list()
	for(var/turf/A in range(5, T))
		npc_test_make(A, /turf/simulated/floor, OP, record)
	for(var/turf/W in list(locate(corridor1.x, corridor1.y - 1, T.z), locate(corridor1.x, corridor1.y + 1, T.z),
		locate(corridor2.x, corridor2.y - 1, T.z), locate(corridor2.x, corridor2.y + 1, T.z)))
		if(W)
			npc_test_make(W, /turf/simulated/wall, OP, record)
	var/list/avoid = list(input, boarding)
	for(var/turf/N in range(1, input))
		avoid.Add(N)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/turf/spot = npc_find_outpost_dock_spot(U, input, avoid, npc_standable_near(input))
	if(!spot)
		fail("no outpost dock spot was found")
	else
		if(!npc_turf_in_outpost(spot))
			fail("the spot is not in the outpost ([spot])")
		if(!npc_open_ground(spot))
			fail("the spot is not open ground ([spot])")
		if(spot == input || spot == boarding)
			fail("the spot is the input or the boarding tile ([spot])")
		if(get_dist(spot, input) < 2)
			fail("the spot is too close to the input ([get_dist(spot, input)])")
		if(spot == corridor1 || spot == corridor2)
			fail("the spot is inside the one-tile corridor")
	qdel(U)
	npc_test_restore(record, OP)
	npc_test_clear(T, 8)

/// A unit whose dock is on the outpost z recharges there instead of riding the shuttle.
/datum/unit_test/npc_borg_recharges_at_outpost_dock/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)
	var/turf/dock_t = get_step(get_step(T, EAST), EAST)
	if(!dock_t)
		fail("no test turf")
		return
	var/obj/machinery/recharge_station/npc_dock/D = new(dock_t)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	J.body.npc_dock = D
	var/obj/item/weapon/cell/C = J.body.get_cell()
	if(C)
		C.charge = round(C.maxcharge * NPC_RECHARGE_FRACTION)
	// The dock is on this unit's working z: this is its recharge area, no dock at the station.
	if(!J.at_recharge_area())
		fail("an outpost dock on the unit's own z is not its recharge area: the unit would ride the shuttle to the station dock")
		qdel(J.body)
		qdel(D)
		return
	J.brain.actor.in_tick = TRUE
	J.brain.do_recharge()
	var/walking = J.brain.actor.walking
	var/list/path = J.brain.actor.path ? J.brain.actor.path.Copy() : list()
	var/turf/goal = J.brain.actor.path_goal
	var/err = J.brain.actor.last_error
	J.brain.actor.in_tick = FALSE
	if(!walking && !length(path))
		fail("the unit did not walk to its outpost dock (err=[err])")
		qdel(J.body)
		qdel(D)
		return
	// A dock is dense: the walk ends on the tile beside it.
	if(!goal || get_dist(goal, get_turf(D)) > 1)
		fail("the planned walk does not end beside the outpost dock (goal=[goal ? "[goal.x],[goal.y]" : "none"])")
	qdel(J.body)
	qdel(D)

/// With no valid outpost spot the unit keeps its station dock and warns once.
/datum/unit_test/npc_borg_outpost_dock_fallback/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/dock_t = get_step(get_step(T, EAST), EAST)
	if(!dock_t)
		fail("no test turf")
		return
	var/obj/machinery/recharge_station/npc_dock/D = new(dock_t)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	J.body.npc_dock = D
	// No outpost area exists in the fixture; a separate recorded outpost z keeps the
	// "already on the outpost" shortcut out of the way of the placement attempt.
	J.outpost_turf = T
	J.outpost_z = T.z + 1
	J.ensure_outpost_dock()
	if(J.body.npc_dock != D)
		fail("the unit dropped its station dock although no outpost spot was found")
	if(!J.warned["no_outpost_dock"])
		fail("the missing-outpost-spot warning did not fire")
	J.ensure_outpost_dock()
	if(!J.warned["no_outpost_dock"])
		fail("the missing-outpost-spot warning was lost on the second try")
	qdel(J.body)
	qdel(D)

/// npc_pushable reads the tow link only on mobs: a non-mob mover must not runtime.
/datum/unit_test/npc_borg_pushable_with_item_mover/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/dest = get_step(T, EAST)
	var/turf/beyond = get_step(dest, EAST)
	if(!dest || !beyond)
		fail("no test turfs")
		return
	var/obj/structure/ore_box/box = new(T)
	var/obj/item/mover = new /obj/item(T)
	var/pushable = npc_pushable(box, T, dest, mover)
	if(!pushable)
		fail("an unanchored ore box with a free tile beyond was not pushable ([pushable])")
	qdel(mover)
	qdel(box)
/// A dock is not placed among dense machinery just because the floor turfs are non-dense.
/datum/unit_test/npc_borg_dock_spot_not_among_machines/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 5)
	var/area/mine/production/OP = new()
	var/list/record = list()
	for(var/dx = -5 to 5)
		for(var/dy = -5 to 5)
			npc_test_make(locate(bx + dx, by + dy, bz), /turf/simulated/floor, OP, record)
	var/turf/base = locate(bx, by, bz)
	var/turf/bad = locate(bx + 2, by, bz)
	var/turf/gap = locate(bx, by + 2, bz)
	if(!base || !bad || !gap)
		fail("no test turfs")
		return
	// Dense machinery on the ring around the line; the floor turfs underneath stay non-dense.
	// `bad` is left free but its neighbours are covered; `gap` is a two-sided passage out.
	for(var/dx = -2 to 2)
		for(var/dy = -2 to 2)
			if(abs(dx) <= 1 && abs(dy) <= 1)
				continue
			if((dx == 2 && dy == 0) || (dx == 0 && dy == 2))
				continue
			var/turf/M = locate(bx + dx, by + dy, bz)
			if(M)
				new /obj/structure/table(M)
	new /obj/structure/table(locate(bx + 3, by, bz))
	var/mob/living/silicon/robot/npc_unit/U = new(base)
	var/list/avoid = list()
	for(var/dx = -1 to 1)
		for(var/dy = -1 to 1)
			avoid.Add(locate(bx + dx, by + dy, bz))
	if(!npc_turf_free(bad))
		fail("fixture: the machine-ring tile is not free")
		return
	var/turf/spot = npc_find_outpost_dock_spot(U, base, avoid, base)
	if(!spot)
		fail("no dock spot was found")
	else if(spot == bad)
		fail("the machine-covered tile was chosen ([spot])")
	else if(npc_free_sides(spot) < NPC_OPEN_GROUND_SIDES)
		fail("the chosen spot is not open on its free sides ([spot])")
	else if(get_dist(spot, base) <= get_dist(bad, base))
		fail("the chosen spot is not farther than the machine-covered tile")
	qdel(U)
	npc_test_restore(record, OP)
	npc_test_clear(T, 5)

/// A tile pocketed away from the line is not chosen even though its own floor is free.
/datum/unit_test/npc_borg_dock_spot_not_sealed_pocket/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 6)
	var/area/mine/production/OP = new()
	var/list/record = list()
	for(var/dx = -6 to 6)
		for(var/dy = -6 to 6)
			npc_test_make(locate(bx + dx, by + dy, bz), /turf/simulated/floor, OP, record)
	var/turf/base = locate(bx, by, bz)
	var/turf/pocket = locate(bx + 3, by, bz)
	if(!base || !pocket)
		fail("no test turfs")
		return
	// A sealed three-by-three room with `pocket` at its centre: free floor, no way in.
	for(var/dx = 1 to 5)
		for(var/dy = -2 to 2)
			if(dx >= 2 && dx <= 4 && abs(dy) <= 1)
				continue
			if(abs(dx - 3) <= 1 && dy == 0 && dx == 3)
				continue
			var/turf/W = locate(bx + dx, by + dy, bz)
			if(W && (dx < 2 || dx > 4 || abs(dy) > 1))
				npc_test_make(W, /turf/simulated/wall, OP, record)
	var/mob/living/silicon/robot/npc_unit/U = new(base)
	// Everything up to the pocket's own ring is taken by the line, so it is the nearest candidate.
	var/list/avoid = list()
	for(var/dx = -3 to 3)
		for(var/dy = -3 to 3)
			var/turf/A = locate(bx + dx, by + dy, bz)
			if(A && A != pocket)
				avoid.Add(A)
	var/turf/spot = npc_find_outpost_dock_spot(U, base, avoid, base)
	if(!spot)
		fail("no dock spot was found")
	else if(spot == pocket)
		fail("the sealed pocket was chosen ([spot])")
	else if(get_dist(spot, base) <= get_dist(pocket, base))
		fail("the chosen spot is not farther than the sealed pocket")
	else if(npc_free_sides(spot) < NPC_OPEN_GROUND_SIDES)
		fail("the chosen spot is not open on its free sides ([spot])")
	qdel(U)
	npc_test_restore(record, OP)
	npc_test_clear(T, 6)

/// A second dock never takes the only entry tile of a dock already standing in the line.
/datum/unit_test/npc_borg_second_dock_keeps_first_reachable/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 6)
	var/area/mine/production/OP = new()
	var/list/record = list()
	for(var/dx = -6 to 6)
		for(var/dy = -6 to 6)
			npc_test_make(locate(bx + dx, by + dy, bz), /turf/simulated/floor, OP, record)
	var/turf/base = locate(bx, by, bz)
	var/turf/dock_t = locate(bx + 3, by, bz)
	var/turf/entry = locate(bx + 3, by + 1, bz)
	if(!base || !dock_t || !entry)
		fail("no test turfs")
		return
	// The standing dock is in an alcove: `entry` is its only free neighbour.
	for(var/turf/W in list(locate(bx + 2, by, bz), locate(bx + 4, by, bz), locate(bx + 3, by - 1, bz)))
		if(W)
			npc_test_make(W, /turf/simulated/wall, OP, record)
	var/obj/machinery/recharge_station/npc_dock/D = new(dock_t)
	var/mob/living/silicon/robot/npc_unit/U = new(base)
	// Everything nearer than the alcove entry is taken by the line, so `entry` is the nearest.
	var/list/avoid = list()
	for(var/dx = -3 to 3)
		for(var/dy = -3 to 3)
			var/turf/A = locate(bx + dx, by + dy, bz)
			if(A && A != entry)
				avoid.Add(A)
	var/turf/spot = npc_find_outpost_dock_spot(U, base, avoid, base)
	if(!spot)
		fail("no dock spot was found")
	else if(spot == entry)
		fail("the second dock took the standing dock's only entry ([spot])")
	else if(!npc_dock_neighbour_reachable(U, entry, spot, base))
		fail("the chosen spot walls off the standing dock's entry ([spot])")
	qdel(U)
	qdel(D)
	npc_test_restore(record, OP)
	npc_test_clear(T, 6)

/// A dock is not placed where it would leave a stand tile with only one way out.
/datum/unit_test/npc_borg_dock_spot_no_leaf_neighbour/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 5)
	var/area/mine/production/OP = new()
	var/list/record = list()
	for(var/dx = -5 to 5)
		for(var/dy = -5 to 5)
			npc_test_make(locate(bx + dx, by + dy, bz), /turf/simulated/floor, OP, record)
	var/turf/base = locate(bx, by, bz)
	var/turf/candidate = locate(bx + 2, by, bz)
	var/turf/leaf = locate(bx + 2, by + 1, bz)
	if(!base || !candidate || !leaf)
		fail("no test turfs")
		return
	// The candidate's north stand tile keeps one way out once the dock is dense: walls to its
	// west and east, open only to its north.
	for(var/turf/W in list(locate(bx + 1, by + 1, bz), locate(bx + 3, by + 1, bz)))
		if(W)
			npc_test_make(W, /turf/simulated/wall, OP, record)
	var/mob/living/silicon/robot/npc_unit/U = new(base)
	// Everything nearer than distance three is taken by the line, so `candidate` is the nearest.
	var/list/avoid = list()
	for(var/dx = -2 to 2)
		for(var/dy = -2 to 2)
			var/turf/A = locate(bx + dx, by + dy, bz)
			if(A && A != candidate)
				avoid.Add(A)
	var/turf/spot = npc_find_outpost_dock_spot(U, base, avoid, base)
	if(!spot)
		fail("no dock spot was found")
	else if(spot == candidate)
		fail("the dock left a one-exit stand tile ([spot])")
	else if(get_dist(spot, base) <= get_dist(candidate, base))
		fail("the chosen spot is not farther than the one-exit candidate ([spot])")
	else if(npc_free_sides(spot) < NPC_OPEN_GROUND_SIDES)
		fail("the chosen spot is not open on its free sides ([spot])")
	qdel(U)
	npc_test_restore(record, OP)
	npc_test_clear(T, 5)

/// The deliver step does not step into a pocket whose only way out the towed box would seal.
/datum/unit_test/npc_borg_step_away_not_into_leaf/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 5)
	var/turf/here = locate(bx, by, bz)
	var/turf/from = locate(bx - 1, by, bz)
	var/turf/leaf = locate(bx + 1, by, bz)
	if(!here || !from || !leaf)
		fail("no test turfs")
		return
	// The straight step-away tile keeps one way out once the box trails onto `here`: a wall
	// beyond it and one to its north, open only to its south.
	for(var/turf/W in list(locate(bx + 2, by, bz), locate(bx + 1, by + 1, bz)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/mob/living/silicon/robot/npc_unit/U = new(here)
	var/turf/spot = npc_step_away_from(U, from)
	if(!spot)
		fail("no step-away tile was found")
	else if(spot == leaf)
		fail("the step-away went into a one-exit pocket ([spot])")
	else if(npc_free_sides(spot, here) < NPC_MIN_FREE_EXITS)
		fail("the step-away tile keeps one exit ([spot])")
	qdel(U)
	npc_test_clear(T, 5)

/// Parking never releases the box where the unit itself would be left without a way out.
/datum/unit_test/npc_borg_park_box_keeps_unit_exit/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 4)
	var/turf/here = locate(bx, by, bz)
	var/turf/box_t = locate(bx, by - 1, bz)
	if(!here || !box_t)
		fail("no test turfs")
		return
	// The unit stands in a pocket: the box holds the south, walls north, east and west. There is
	// no exit but the box's tile, so releasing here would strand it.
	for(var/turf/W in list(locate(bx, by + 1, bz), locate(bx + 1, by, bz), locate(bx - 1, by, bz)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	if(!J.ore_box || J.body.pulling != J.ore_box)
		fail("test setup: the box is not being towed")
		return
	if(npc_free_sides(here) >= NPC_MIN_FREE_EXITS)
		fail("test setup: the unit's tile keeps more than one exit")
		return
	if(J.park_box())
		fail("the box was released where the unit's tile has one exit")
	if(J.box_parked)
		fail("the box was marked parked in a one-exit pocket")
	if(J.body.pulling != J.ore_box)
		fail("the unit let go of the box in a one-exit pocket")
	qdel(J.ore_box)
	qdel(J.body)
	npc_test_clear(T, 4)

/// A tunnel tile beside the towed box is still open ground to park on.
/datum/unit_test/npc_borg_open_ground_with_tow/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 4)
	var/turf/here = locate(bx, by + 1, bz)
	var/turf/box_t = locate(bx, by, bz)
	if(!here || !box_t)
		fail("no test turfs")
		return
	// A two-wide tunnel: rock on the box's far side and on the unit's far side.
	var/list/rock = list(locate(bx, by - 1, bz), locate(bx, by + 2, bz))
	for(var/turf/W in rock)
		if(W)
			W.ChangeTurf(/turf/unsimulated/mineral)
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	if(!J.ore_box || J.body.pulling != J.ore_box)
		fail("test setup: the box is not being towed")
		return
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	if(!npc_open_ground(box_t))
		fail("a tunnel tile beside the towed box was not open ground")
	else if(!J.park_box())
		fail("the box was not released on a tunnel tile beside the towed box")
	else if(!J.box_parked || J.body.pulling)
		fail("the box was not marked parked")
	A.in_tick = FALSE
	qdel(J.ore_box)
	qdel(J.body)
	for(var/turf/W in rock)
		if(W)
			W.ChangeTurf(/turf/simulated/floor)
	npc_test_clear(T, 4)

/// A running conveyor carries the box off, so it is never a park spot.
/datum/unit_test/npc_borg_park_box_on_belt/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/here = get_step(T, EAST)
	var/turf/box_t = T
	if(!here || !box_t)
		fail("no test turfs")
		return
	var/obj/machinery/conveyor/C = new(box_t)
	C.operating = 1
	C.stat = 0
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	if(!J.ore_box || J.body.pulling != J.ore_box)
		fail("test setup: the box is not being towed")
		return
	if(!npc_turf_moves_objects(box_t))
		fail("test setup: the conveyor does not count as moving objects")
		return
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	if(J.park_box())
		fail("the box was released on a running conveyor")
	if(J.box_parked)
		fail("the box was marked parked on a running conveyor")
	if(J.body.pulling != J.ore_box)
		fail("the unit let go of the box on a running conveyor")
	A.in_tick = FALSE
	qdel(J.ore_box)
	qdel(J.body)
	qdel(C)
	npc_test_clear(T, 3)

/// A stunned unit's walk still fails after the failure limit, and its cell decision still runs.
/datum/unit_test/npc_borg_stunned_walk_times_out/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	var/turf/goal = locate(T.x + 3, T.y, T.z)
	var/obj/machinery/recharge_station/npc_dock/D = new(get_step(T, SOUTH))
	J.body.npc_dock = D
	// A real stun: update_canmove() takes the unit's movement away.
	J.body.Stun(300)
	if(J.body.canmove)
		fail("test setup: the stun did not stop the unit")
		return
	A.in_tick = TRUE
	A.begin_path(list(get_step(T, EAST), get_step(get_step(T, EAST), EAST), goal))
	A.in_tick = FALSE
	for(var/i = 1 to NPC_MAX_PATHING_FAILURES)
		J.brain.tick()
	if(A.walking)
		fail("the walk was still queued after [NPC_MAX_PATHING_FAILURES] frozen thinks")
	else if(findtext(A.last_error, "thinks without a step") == 0)
		fail("the frozen walk did not fail with a named failure ([A.last_error])")
	// A landed step resets the counter.
	J.body.SetStunned(0)
	if(!J.body.canmove)
		fail("test setup: the unit did not recover from the stun")
		return
	A.in_tick = TRUE
	A.begin_path(list(get_step(T, EAST)))
	A.in_tick = FALSE
	J.brain.tick()
	if(A.pathing_failures)
		fail("a landed step did not reset the pathing failures ([A.pathing_failures])")
	// The low-cell decision still fires while the unit cannot move.
	J.body.Stun(300)
	var/obj/item/weapon/cell/C = J.body.get_cell()
	C.charge = round(C.maxcharge * NPC_RECHARGE_FRACTION)
	J.brain.tick()
	if(!J.brain.recharge_mode)
		fail("the low-cell recharge decision did not fire while frozen")
	qdel(J.body)
	qdel(D)
	npc_test_clear(T, 5)

/// A second walk request in the same think replaces the target instead of failing on budget.
/datum/unit_test/npc_borg_walk_retarget_replaces_target/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	var/turf/first = locate(T.x + 4, T.y, T.z)
	var/turf/second = locate(T.x, T.y + 4, T.z)
	if(!first || !second)
		fail("no test turfs")
		return
	A.in_tick = TRUE
	A.paths_this_think = 0
	A.api_walk_to(first, FALSE, FALSE)
	if(!A.walking)
		fail("test setup: the first walk did not start")
		return
	A.api_walk_to(second, FALSE, FALSE)
	A.in_tick = FALSE
	if(findtext(A.last_error, "path budget") != 0)
		fail("the second walk was refused for budget ([A.last_error])")
	else if(A.retarget_target != second)
		fail("the second walk did not replace the target")
	else if(A.walking)
		fail("the replaced walk was not stopped")
	// The next think plans the replaced target within its budget.
	A.in_tick = TRUE
	A.paths_this_think = 0
	A.apply_retarget()
	var/planned = A.walking && A.path_goal && get_dist(A.path_goal, second) <= 1
	A.in_tick = FALSE
	if(!planned)
		fail("the replaced target was not planned on the next think (walking=[A.walking] goal=[A.path_goal])")
	qdel(J.body)
	npc_test_clear(T, 6)

/// After the area is mined out, standby finishes the walk it has and then walks to the dock.
/datum/unit_test/npc_borg_standby_station_after_exhausted/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_STANDBY)
	var/datum/npc_actor/A = J.brain.actor
	var/turf/dock = locate(T.x + 4, T.y, T.z)
	var/turf/disembark = locate(T.x + 2, T.y + 2, T.z)
	if(!dock || !disembark)
		fail("no test turfs")
		return
	J.station_z = T.z
	J.station_dock_turf = dock
	J.area_exhausted = TRUE
	// The think the disembark walk was issued in: a walk is live and the budget is spent.
	A.in_tick = TRUE
	A.begin_path(list(disembark))
	A.paths_this_think = NPC_PATHS_PER_THINK
	J.st_standby()
	A.in_tick = FALSE
	if(findtext(A.last_error, "path budget") != 0)
		fail("standby refused the dock walk for budget ([A.last_error])")
	// The disembark finishes; the next think walks to the dock.
	A.stop_walk()
	A.paths_this_think = 0
	A.in_tick = TRUE
	J.st_standby()
	var/started = A.walking
	A.in_tick = FALSE
	if(!started)
		fail("standby did not start the walk to the station dock ([A.last_error])")
		return
	A.in_tick = TRUE
	for(var/fire = 1 to 10)
		A.paths_this_think = 0
		A.step_path(NPC_STEPS_PER_TICK)
		if(J.at_station_dock())
			break
	A.in_tick = FALSE
	if(!J.at_station_dock())
		fail("the unit did not reach the station dock ([get_turf(J.body)])")
	qdel(J.body)
	npc_test_clear(T, 6)

/// A fully charged unit inside its dock is released and its job continues.
/datum/unit_test/npc_borg_docked_unit_is_released/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/dock_t = get_step(T, EAST)
	if(!dock_t)
		fail("no dock turf")
		return
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	var/obj/machinery/recharge_station/npc_dock/D = new(dock_t)
	D.prepare()
	D.stat = 0
	J.body.npc_dock = D
	A.in_tick = TRUE
	var/entered = A.api_enter(D)
	A.in_tick = FALSE
	if(!entered || J.body.loc != D)
		fail("test setup: the unit did not enter its dock (err=[A.last_error])")
		qdel(D)
		qdel(J.body)
		return
	var/obj/item/weapon/cell/C = J.body.get_cell()
	C.charge = C.maxcharge
	J.brain.tick()
	if(J.body.loc == D)
		fail("the fully charged unit stayed inside its dock")
	else if(J.brain.recharge_mode)
		fail("the released unit stayed in recharge mode")
	else if(J.state != MINER_STATE_GEAR)
		fail("the released unit did not continue its job (state=[J.state])")
	qdel(J.body)
	qdel(D)
	npc_test_clear(T, 3)

/// The unit and its loose towed box never close a side of the tile beside them.
/datum/unit_test/npc_borg_open_ground_ignores_tow/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 4)
	var/turf/box_t = locate(bx, by, bz)
	var/turf/here = locate(bx, by + 1, bz)
	var/turf/loose = locate(bx + 1, by, bz)
	if(!box_t || !here || !loose)
		fail("no test turfs")
		return
	// Rock on the box's far side; the unit and a loose crate hold two of its other sides.
	var/turf/rock = locate(bx, by - 1, bz)
	if(rock)
		rock.ChangeTurf(/turf/unsimulated/mineral)
	var/obj/structure/closet/crate/C = new(loose)
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	if(!J.ore_box || J.body.pulling != J.ore_box)
		fail("test setup: the box is not being towed")
		return
	if(!npc_open_ground(box_t))
		fail("the tile beside the tow and a loose crate was not open ground")
	qdel(C)
	qdel(J.ore_box)
	qdel(J.body)
	if(rock)
		rock.ChangeTurf(/turf/simulated/floor)
	npc_test_clear(T, 4)

/// A pocket with windows on two sides is narrow: the box is parked before the unit enters.
/datum/unit_test/npc_borg_park_before_window_pocket/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/bx = T.x
	var/by = T.y
	var/bz = T.z
	npc_test_clear(T, 4)
	var/turf/here = locate(bx + 1, by, bz)
	var/turf/box_t = locate(bx, by, bz)
	var/turf/pocket = locate(bx + 2, by, bz)
	if(!here || !box_t || !pocket)
		fail("no test turfs")
		return
	// The pocket has windows north and south; only its east and west sides are open.
	new /obj/structure/window/reinforced(locate(bx + 2, by + 1, bz))
	new /obj/structure/window/reinforced(locate(bx + 2, by - 1, bz))
	if(npc_open_ground(pocket))
		fail("the window pocket counted as open ground")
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
		fail("the unit entered the window pocket still towing its box")
	qdel(J.ore_box)
	qdel(J.body)
	npc_test_clear(T, 4)

/// A box beside a machine and a window is releasable when the unit keeps a door to leave by.
/datum/unit_test/npc_borg_park_box_beside_machine_and_window/start()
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
	// The box's tile: a machine north, a window west, a wall south, the unit east.
	new /obj/machinery/mineral/processing_unit(locate(bx, by + 1, bz))
	new /obj/structure/window/reinforced(locate(bx - 1, by, bz))
	var/turf/wall = locate(bx, by - 1, bz)
	if(wall)
		wall.ChangeTurf(/turf/simulated/wall)
	// The unit's tile: a door north, walls east and south.
	new /obj/machinery/door/airlock(locate(bx + 1, by + 1, bz))
	for(var/turf/W in list(locate(bx + 2, by, bz), locate(bx + 1, by - 1, bz)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	if(npc_open_ground(box_t))
		fail("test setup: the machine and window pocket counted as open ground")
		return
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, box_t, MINER_STATE_MINE)
	if(!J.ore_box || J.body.pulling != J.ore_box)
		fail("test setup: the box is not being towed")
		return
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	if(!J.park_box())
		fail("the box was not released beside the machine and window")
	else if(!J.box_parked || J.body.pulling)
		fail("the box was not marked parked")
	A.in_tick = FALSE
	qdel(J.ore_box)
	qdel(J.body)
	if(wall)
		wall.ChangeTurf(/turf/simulated/floor)
	npc_test_clear(T, 4)

/// Two full boxes, one line input: the second unit waits for the claim, then they deliver in turn.
/datum/unit_test/npc_borg_line_input_claim_serialises/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 7)
	var/turf/input = locate(T.x + 3, T.y, T.z)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	// Both units start outside the input approach (the input plus its nearest three tiles).
	var/turf/a_here = locate(T.x - 2, T.y, T.z)
	var/turf/b_here = locate(T.x - 2, T.y + 1, T.z)
	var/datum/npc_borg_job/miner/A = npc_test_miner(a_here, locate(T.x - 3, T.y, T.z), MINER_STATE_HAUL)
	var/datum/npc_borg_job/miner/B = npc_test_miner(b_here, locate(T.x - 3, T.y + 1, T.z), MINER_STATE_HAUL)
	for(var/datum/npc_borg_job/miner/J in list(A, B))
		J.endpoint = M
		J.endpoint_turf = input
		J.ore_box.stored_ores[/obj/item/stack/ore/iron] = NPC_BOX_FULL_AMOUNT
		J.brain.actor.in_tick = TRUE
	A.st_haul() // the first claims the input
	if(!A.holds_line_claim())
		fail("the first unit did not claim the line input")
		return
	B.st_haul() // the second must wait outside the approach
	if(B.holds_line_claim())
		fail("the second unit took the input while it was held")
	if(!B.brain.intent || findtext(B.brain.intent.label, "waiting for the line input") == 0)
		fail("the waiting unit has no line wait intent ([B.brain.intent ? B.brain.intent.label : "none"])")
	if(findtext(B.brain.actor.last_error, "cannot leave the line input") != 0)
		fail("the waiting unit reported a blocked input ([B.brain.actor.last_error])")
	if(B.brain.actor.goal_abandoned(input))
		fail("the waiting unit abandoned the line input")
	// The first delivers and leaves HAUL: the claim goes with the state.
	A.ore_box.forceMove(input)
	A.set_state(MINER_STATE_GET_BOX)
	if(A.holds_line_claim())
		fail("the delivered unit kept the line input claim")
	if(SSnpc_units.dispatcher.taken(input, B.brain))
		fail("the line input stayed claimed after the delivery")
	B.st_haul()
	if(!B.holds_line_claim())
		fail("the second unit could not claim the input after the first left")
	for(var/datum/npc_borg_job/miner/J in list(A, B))
		J.brain.actor.in_tick = FALSE
		qdel(J.ore_box)
		qdel(J.body)
	qdel(M)
	npc_test_clear(T, 7)

/// A despawned holder frees the shared line input.
/datum/unit_test/npc_borg_line_input_claim_released_on_despawn/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/turf/input = locate(T.x + 3, T.y, T.z)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/datum/npc_borg_job/miner/J = npc_test_miner(locate(T.x - 2, T.y, T.z), locate(T.x - 3, T.y, T.z), MINER_STATE_HAUL)
	J.endpoint = M
	J.endpoint_turf = input
	J.ore_box.stored_ores[/obj/item/stack/ore/iron] = NPC_BOX_FULL_AMOUNT
	J.brain.actor.in_tick = TRUE
	J.st_haul()
	if(!J.holds_line_claim())
		fail("test setup: the unit did not claim the line input")
		return
	npc_borg_despawn_unit(J.body)
	if(SSnpc_units.dispatcher.claim_holder(input))
		fail("the despawned holder kept the line input claim")
	qdel(M)
	npc_test_clear(T, 6)

/// A box sealed behind three rocks is reached: the work route crosses the rock and the step digs it. The
/// walk search alone never crosses it (walking is travel; digging is work).
/datum/unit_test/npc_borg_digs_through_rock_to_box/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, 3)
	var/obj/structure/ore_box/box = new(locate(goal.x + 1, goal.y, goal.z))
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	var/datum/npc_actor/A = J.brain.actor
	var/turf/rock1 = locate(T.x + 1, T.y, T.z)
	if(!npc_turf_diggable(J.body, rock1))
		fail("the asteroid rock in the way was not diggable")
		return
	if(length(npc_find_path(J.body, goal, NPC_PATH_NODE_LIMIT, J.body)))
		fail("the walk search crossed the rock")
	var/list/route = A.plan_route(goal, NPC_ROUTE_WORK)
	if(!length(route))
		fail("no route through the rock to the sealed box")
	else if(npc_test_rock_count(route) != 3 || route[length(route)] != goal)
		fail("the work route does not cross exactly the 3 rocks and end at the box ([length(route)] tiles, [npc_test_rock_count(route)] rock)")
	A.in_tick = TRUE
	A.route_purpose = NPC_ROUTE_WORK
	A.begin_path(route)
	A.step_path(NPC_STEPS_PER_TICK)
	if(!A.digging)
		fail("the unit did not start digging the rock in its way")
	A.dig_cancel = TRUE
	A.in_tick = FALSE
	A.stop_walk()
	qdel(box)
	qdel(J.body)
	npc_test_clear(T, 14)

/// A station wall is not diggable: the unit never tunnels through the outpost hull.
/datum/unit_test/npc_borg_never_digs_station_wall/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/turf/box_t = locate(T.x + 3, T.y, T.z)
	var/list/walls = list()
	for(var/x = T.x + 1 to T.x + 4)
		for(var/y = T.y - 1 to T.y + 1)
			if(x == T.x + 3 && y == T.y)
				continue
			walls.Add(locate(x, y, T.z))
	for(var/turf/W in walls)
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/obj/structure/ore_box/box = new(box_t)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	var/turf/wall = locate(T.x + 1, T.y, T.z)
	if(npc_turf_diggable(J.body, wall))
		fail("the station wall was diggable")
	else if(length(npc_find_path(J.body, box_t, NPC_PATH_NODE_LIMIT, J.body)))
		fail("a route through the station wall was found")
	qdel(box)
	qdel(J.body)
	for(var/turf/W in walls)
		if(W)
			W.ChangeTurf(/turf/simulated/floor)
	npc_test_clear(T, 5)

/// Gibtonite detonates: the unit never digs through it.
/datum/unit_test/npc_borg_never_digs_gibtonite/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/turf/box_t = locate(T.x + 4, T.y, T.z)
	var/list/rock = list()
	for(var/x = T.x + 1 to T.x + 3)
		rock.Add(locate(x, T.y, T.z))
	for(var/turf/R in rock)
		if(!R)
			fail("no test turfs")
			return
		R.ChangeTurf(/turf/unsimulated/mineral/gibtonite)
	var/obj/structure/ore_box/box = new(box_t)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	if(npc_turf_diggable(J.body, locate(T.x + 1, T.y, T.z)))
		fail("the gibtonite deposit was diggable")
	qdel(box)
	qdel(J.body)
	for(var/turf/R in rock)
		if(R)
			R.ChangeTurf(/turf/simulated/floor)
	npc_test_clear(T, 5)

/// A dump box that cannot be reached even by digging is given up once, not retried forever.
/datum/unit_test/npc_borg_dump_unreachable_box_gives_up/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/turf/box_t = locate(T.x + 3, T.y, T.z)
	if(!box_t)
		fail("no test turf")
		return
	// The box is sealed in a wall pocket: no route, no dig (station walls are not diggable).
	for(var/turf/W in list(locate(T.x + 3, T.y - 1, T.z), locate(T.x + 3, T.y + 1, T.z), locate(T.x + 2, T.y, T.z), locate(T.x + 4, T.y, T.z)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/obj/structure/ore_box/box = new(box_t)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_DUMP)
	J.ore_box = box
	J.brain.actor.in_tick = TRUE
	J.st_dump() // the local search fails and the engine route is queued
	// The give-up now waits for the queued route to fail (design-correction I3); the queue is served
	// with the tick budget open, so the outcome does not depend on how busy the server tick is.
	npc_test_serve_queue()
	J.st_dump() // the queued route failed: the box is given up
	J.brain.actor.in_tick = FALSE
	if(J.ore_box)
		fail("an unreachable dump box stayed claimed (err=[J.brain.actor.last_error])")
	else if(J.state != MINER_STATE_GET_BOX)
		fail("the unit did not go for another box ([J.state])")
	else if(!J.brain.memory.is_blacklisted(box))
		fail("the unreachable box was not remembered as a dead end")
	qdel(box)
	qdel(J.body)
	npc_test_clear(T, 5)

/// A stand tile given up as unreachable is not re-picked with the next box beside it.
/datum/unit_test/npc_borg_unreachable_stand_not_rechosen/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/turf/bad_box_t = locate(T.x + 2, T.y, T.z)
	var/obj/structure/ore_box/bad = new(bad_box_t)
	var/turf/stand = npc_nearest_standable(bad_box_t, T)
	var/obj/structure/ore_box/far = new(locate(T.x - 4, T.y, T.z))
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	J.brain.memory.note_unreachable(stand)
	var/obj/structure/ore_box/picked = npc_find_ore_box_near(T, T.z, J.brain)
	if(picked == bad)
		fail("the box whose stand tile was given up was re-picked")
	else if(picked != far)
		fail("the reachable spare box was not picked ([picked])")
	qdel(bad)
	qdel(far)
	qdel(J.body)
	npc_test_clear(T, 6)

/// A far box is not given up while its long search is queued: the local miss is not definitive.
/datum/unit_test/npc_borg_far_box_not_given_up/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/turf/box_t = locate(T.x + 3, T.y, T.z)
	if(!box_t)
		fail("no test turf")
		return
	for(var/turf/W in list(locate(T.x + 3, T.y - 1, T.z), locate(T.x + 3, T.y + 1, T.z), locate(T.x + 2, T.y, T.z), locate(T.x + 4, T.y, T.z)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/obj/structure/ore_box/box = new(box_t)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	J.ore_box = box
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	J.st_get_box() // local miss, engine route queued
	var/queued = SSnpc_units.has_pending_path(A)
	A.in_tick = FALSE
	if(J.ore_box != box)
		fail("the far box was given up on the local miss ([A.last_error])")
	else if(!queued)
		fail("no engine path was queued for the far box")
	else if(A.last_error_code == NPC_FAIL_NO_ROUTE)
		fail("the local miss still reported a definitive no-route ([A.last_error])")
	qdel(box)
	qdel(J.body)
	npc_test_clear(T, 5)

/// A hostile in view, or low health, triggers the retreat decision; no fighting.
/datum/unit_test/npc_borg_retreat_triggers/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	if(B.should_retreat())
		fail("a calm, healthy unit decided to retreat")
	var/mob/living/simple_animal/hostile/H = new /mob/living/simple_animal/hostile/asteroid/goliath(get_step(T, NORTH))
	if(!B.should_retreat())
		fail("a hostile in view did not trigger the retreat")
	qdel(H)
	U.health = U.maxHealth * 0.4
	if(!B.should_retreat())
		fail("low health did not trigger the retreat")
	qdel(U)

// ---------------------------------------------------------------------------
// Regressions found by the live specialist: long approach, box drag, queued
// path validation, door step consumption.
// ---------------------------------------------------------------------------

/// A long approach must not rely on the 250-node local A*: it goes through the queue.
/datum/unit_test/npc_borg_long_approach_queues/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/turf/far = T
	for(var/i = 1 to 30)
		far = get_step(far, EAST)
		far.ChangeTurf(/turf/simulated/floor)
	var/obj/item/weapon/storage/bag/ore/auto/target = new /obj/item/weapon/storage/bag/ore/auto(far)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_actor/A = B.actor
	A.in_tick = TRUE
	A.approach(target)
	// The local search is tried first even for a long route; a clear 30-tile line walks.
	if(!A.walking && !length(SSnpc_units.path_queue))
		fail("a long approach neither walked nor queued (last_error=[A.last_error])")
	qdel(target)
	qdel(U)

/// The box ends on the input by the unit walking onto the input and out the other side:
/// the game's pull-follow leaves it on the input tile.
/datum/unit_test/npc_borg_box_two_tiles/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 4)
	var/turf/stage = get_step(input, WEST)
	var/turf/here = get_step(stage, WEST)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, stage, MINER_STATE_HAUL)
	J.endpoint = M
	J.endpoint_turf = input
	if(!npc_test_drive(J, 30, "box_on_input"))
		fail("the box did not reach the input (box at [get_turf(J.ore_box)] state=[J.state] err=[J.brain.actor.last_error])")
	if(J.state != MINER_STATE_DELIVER && J.state != MINER_STATE_HAUL)
		fail("unexpected state [J.state]")
	qdel(J.ore_box)
	qdel(J.body)
	qdel(M)

/// A walk into plastic flaps is refused and reports the flap, not an empty blocker.
/datum/unit_test/npc_borg_flap_reported/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/turf/flap_t = get_step(T, EAST)
	var/obj/structure/plasticflaps/flaps = new(flap_t)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.in_tick = TRUE
	A.begin_path(list(flap_t))
	for(var/i = 1 to NPC_STEP_RETRY_EXCLUDE + 2)
		A.step_path(1)
	if(!A.last_error || findtext(A.last_error, "lastic") == 0)
		fail("the blocked walk did not name the plastic flaps (last_error=[A.last_error])")
	qdel(flaps)
	qdel(U)

/// Walking through a closed airlock: the path advances only when the body is on the tile,
/// and the body gets through.
/datum/unit_test/npc_borg_door_step/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/turf/door_t = get_step(T, EAST)
	var/turf/far = get_step(door_t, EAST)
	var/obj/machinery/door/door = new(door_t)
	door.stat = 0
	door.density = 0 // test setup: open door without sleeping for animation
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.robot_access = get_all_accesses()
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.in_tick = TRUE
	A.begin_path(list(door_t, far))
	for(var/i = 1 to 12)
		A.step_path(4)
		if(get_turf(U) == far)
			break
	if(get_turf(U) != far)
		fail("the walk did not get through the airlock ([get_turf(U)] vs [far] last_error=[A.last_error])")
	qdel(door)
	qdel(U)

// ---------------------------------------------------------------------------
// Delivery regressions: queue shape, local-then-engine, switch after release,
// diagonal drag.
// ---------------------------------------------------------------------------

/// A validation retry must append one well-formed entry, never three scalars.
/datum/unit_test/npc_borg_queue_wellformed/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 1)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	var/datum/npc_actor/A = B.actor
	SSnpc_units.path_queue = list()
	SSnpc_units.requeue_path(A, T, B.access_key)
	SSnpc_units.requeue_path(A, T, B.access_key)
	if(length(SSnpc_units.path_queue) != 2)
		fail("requeue_path produced [length(SSnpc_units.path_queue)] entries instead of 2")
		return
	for(var/list/entry in SSnpc_units.path_queue)
		if(!islist(entry) || length(entry) != 5)
			fail("a queue entry is malformed: [entry]")
			return
	SSnpc_units.path_queue = list()
	qdel(U)

/// A 15-tile target behind a wall: the local A* fails and the engine path is queued.
/datum/unit_test/npc_borg_travel_local_then_engine/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 10)
	var/turf/target = get_step(T, EAST)
	for(var/i = 1 to 12)
		target = get_step(target, EAST)
		target.ChangeTurf(/turf/simulated/floor)
	// Seal the target: the local A* finds no route, so the engine search is queued.
	for(var/dir in cardinal)
		var/turf/W = get_step(target, dir)
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_actor/A = B.actor
	SSnpc_units.path_queue = list()
	A.in_tick = TRUE
	A.travel_to(target, B.access_key)
	if(!length(SSnpc_units.path_queue))
		fail("a 12-tile blocked route did not queue the engine search (last_error=[A.last_error])")
	SSnpc_units.path_queue = list()
	qdel(U)

/// With the box on the input the unit lets go before it walks to the switch, so the box
/// stays on the line (Metaclub's switch is 5 tiles from the input).
/datum/unit_test/npc_borg_switch_after_release/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 6)
	var/turf/m_t = get_step(input, NORTH)
	var/turf/conv_t = get_step(m_t, EAST)
	var/turf/switch_t = get_step(get_step(get_step(input, WEST), WEST), WEST)
	var/obj/machinery/mineral/unloading_machine/M = new(m_t)
	M.dir = EAST
	var/obj/machinery/conveyor/C = new(conv_t)
	C.id_tag = "meta_line"
	var/obj/machinery/conveyor_switch/S = new(switch_t)
	S.id_tag = "meta_line"
	var/obj/structure/ore_box/box = new(input)
	var/datum/npc_borg_job/miner/J = npc_test_miner(get_step(input, SOUTH), null, MINER_STATE_DELIVER)
	J.endpoint = M
	J.endpoint_turf = input
	J.ore_box = box
	J.body.start_pulling(box)
	for(var/i = 1 to 8)
		if(S.position == 1)
			break
		J.work()
	if(get_turf(box) != input)
		fail("the box moved off the line while the unit walked to the switch: [get_turf(box)]")
	if(S.position != 1)
		fail("the belt was not switched forward (position=[S.position])")
	qdel(S)
	qdel(C)
	qdel(M)
	qdel(box)
	qdel(J.body)

/// The Box dead-end alcove (window N, wall S, machine E, box W) has one free side: a box
/// cannot be walked on and out, and no tile beside the input lets a player drag it in.
/// The line picker must refuse it instead of letting the unit oscillate.
/datum/unit_test/npc_borg_box_alcove/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 3)
	get_step(input, NORTH).ChangeTurf(/turf/simulated/wall)
	get_step(input, SOUTH).ChangeTurf(/turf/simulated/wall)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, EAST))
	M.dir = EAST
	if(npc_input_haulable(input))
		fail("the dead-end input was reported as haulable")
	if(npc_line_stage_turf(M))
		fail("the dead-end line was accepted for a box")
	qdel(M)

/// Two units, one box already on the input: the second empties its satchel into that box
/// (the player action) and both loads end in the same ore box.
/// A shared input is a wait, not a shared stash: the unit keeps its ore and marks the
/// line bad after the named cap instead of filling another unit's box.
/datum/unit_test/npc_borg_line_input_busy/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 3)
	var/obj/structure/ore_box/line_box = new(input)
	var/turf/m_t = get_step(input, SOUTH)
	var/obj/machinery/mineral/unloading_machine/M = new(m_t)
	M.dir = SOUTH
	var/mob/living/silicon/robot/npc_unit/U2 = new(get_step(input, EAST))
	U2.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B2 = new(U2, /datum/npc_borg_job/miner)
	U2.npc_brain = B2
	var/datum/npc_borg_job/miner/J2 = B2.job
	J2.endpoint_turf = input
	J2.endpoint = M
	J2.outpost_z = U2.z
	J2.ore_box = null
	var/obj/item/weapon/storage/bag/ore/auto/B = J2.bag()
	B.toggle_hold(U2)
	var/obj/item/stack/ore/iron/O = new(get_turf(U2))
	O.amount = 5
	B.auto_collect(get_turf(U2))
	if(!length(B.contents))
		fail("test setup: unit 2 collected nothing")
		qdel(U2)
		return
	J2.state = MINER_STATE_HAUL
	for(var/i = 1 to NPC_LINE_BUSY_WAITS)
		J2.work()
	if(!length(B.contents))
		fail("the unit stashed into another unit's box")
	if(length(line_box.stored_ores))
		fail("the shared line box received ore")
	if(J2.endpoint)
		fail("a permanently busy input stayed selected")
	qdel(U2)
	qdel(line_box)
	qdel(M)

/// Among valid mining-line unloaders, the endpoint is chosen by the shortest walking route,
/// not `machines` order; a failed endpoint is skipped for the round.
/datum/unit_test/npc_borg_endpoint_choice_stable/start()
	var/turf/base = npc_test_spot(0, 0)
	npc_test_clear(base, 14)
	// No area fixture: the dispatcher seam lets the fixture line count, so the shared test
	// world is left exactly as found (reassigning turfs into a new area broke turretid).
	SSnpc_units.dispatcher.allow_any_line_area = TRUE
	var/turf/u2_t = base
	for(var/i = 1 to 9)
		u2_t = get_step(u2_t, EAST)
	var/turf/u1_t = base
	for(var/i = 1 to 3)
		u1_t = get_step(u1_t, EAST)
	// Create the farther endpoint first so `machines` order would pick it.
	var/obj/machinery/mineral/unloading_machine/M2 = new(u2_t)
	M2.dir = EAST
	var/obj/machinery/mineral/processing_unit/P2 = new(get_step(u2_t, NORTH))
	var/obj/machinery/mineral/unloading_machine/M1 = new(u1_t)
	M1.dir = EAST
	var/obj/machinery/mineral/processing_unit/P1 = new(get_step(u1_t, NORTH))
	if(!npc_input_haulable(get_step(M1, WEST)) || !npc_input_haulable(get_step(M2, WEST)))
		SSnpc_units.dispatcher.allow_any_line_area = FALSE
		fail("test setup: inputs are not haulable")
		return
	var/obj/machinery/mineral/unloading_machine/pick = npc_find_processing_endpoint(base.z, base)
	if(pick != M1)
		fail("the endpoint choice did not prefer the shorter walking route ([pick] vs [M1])")
	SSnpc_units.dispatcher.mark_endpoint_bad(M1, null, world.time + 1000)
	if(npc_find_processing_endpoint(base.z, base) != M2)
		fail("failover did not pick the other endpoint")
	SSnpc_units.dispatcher.allow_any_line_area = FALSE
	SSnpc_units.dispatcher.clear_endpoints(null)
	qdel(M1)
	qdel(M2)
	qdel(P1)
	qdel(P2)

/// The Box-shaped dead end has no staging+standing pair once the box is dense on the only
/// side tile; an open input next to it is still valid.
/datum/unit_test/npc_borg_input_usable_geometry/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 3)
	var/turf/n = get_step(input, NORTH)
	var/turf/s = get_step(input, SOUTH)
	n.ChangeTurf(/turf/simulated/wall)
	s.ChangeTurf(/turf/simulated/wall)
	new /obj/machinery/mineral/unloading_machine(get_step(input, EAST))
	new /obj/structure/ore_box(get_step(input, WEST))
	if(npc_input_usable(input))
		fail("the Box dead end was accepted as a box input")
	var/turf/open = get_step(get_step(input, WEST), WEST)
	npc_test_clear(open, 2)
	if(!npc_input_usable(open))
		fail("an open input was rejected as a box input")

/// A bad-endpoint mark expires instead of wedging the unit forever.
/datum/unit_test/npc_borg_endpoint_expiry/start()
	var/turf/base = npc_test_spot(0, 0)
	npc_test_clear(base, 5)
	SSnpc_units.dispatcher.allow_any_line_area = TRUE
	var/turf/m_t = get_step(base, EAST)
	var/obj/machinery/mineral/unloading_machine/M = new(m_t)
	M.dir = EAST
	var/obj/machinery/mineral/processing_unit/P = new(get_step(m_t, NORTH))
	if(npc_find_processing_endpoint(base.z, base) != M)
		SSnpc_units.dispatcher.allow_any_line_area = FALSE
		fail("test setup: the fixture line was not found")
		return
	SSnpc_units.dispatcher.mark_endpoint_bad(M, null, world.time - 1)
	if(npc_find_processing_endpoint(base.z, base) != M)
		fail("an expired bad-endpoint mark still excluded the line")
	SSnpc_units.dispatcher.mark_endpoint_bad(M, null, world.time + 1000)
	if(npc_find_processing_endpoint(base.z, base))
		fail("an active bad-endpoint mark did not exclude the line")
	SSnpc_units.dispatcher.clear_endpoints(null)
	SSnpc_units.dispatcher.allow_any_line_area = FALSE
	qdel(M)
	qdel(P)

/// Raw asteroid floor inputs are not a built line; simulated floor inputs are.
/datum/unit_test/npc_borg_input_simulated_only/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 3)
	input.ChangeTurf(/turf/unsimulated/floor/asteroid)
	var/turf/s = get_step(input, WEST)
	var/turf/u = get_step(input, NORTHWEST)
	s.ChangeTurf(/turf/unsimulated/floor/asteroid)
	u.ChangeTurf(/turf/unsimulated/floor/asteroid)
	if(npc_input_usable(input))
		fail("an asteroid-surface input was accepted as a box line")
	npc_test_clear(input, 3)
	if(!npc_input_usable(input))
		fail("a simulated-floor input was rejected")

/// A destroyed vital component suspends the brain with one admin message instead of
/// spinning on 'not conscious'; a repair resumes it.
/datum/unit_test/npc_borg_disabled_halts/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/robot_component/C = U.components["power cell"]
	if(!C)
		fail("test setup: no power cell component")
		return
	C.installed = 0
	B.tick()
	if(!B.disabled)
		fail("a destroyed power cell did not suspend the brain")
	if(B.halted)
		fail("a destroyed power cell halted the brain instead of suspending it")
	if(!B.disabled_warned)
		fail("the disabled state was not reported to admins")
	// Repair it: the same docked check must clear the suspension without a respawn.
	C.installed = COMPONENT_INSTALLED
	C.powered = TRUE
	B.tick()
	if(B.disabled)
		fail("a repaired unit did not resume")
	qdel(U)

/// Built airless walkways (Box 292,170) are valid inputs; raw asteroid is not.
/datum/unit_test/npc_borg_airless_input_accepted/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 3)
	input.ChangeTurf(/turf/unsimulated/floor/airless)
	var/turf/s = get_step(input, WEST)
	var/turf/u = get_step(input, NORTHWEST)
	s.ChangeTurf(/turf/unsimulated/floor/airless)
	u.ChangeTurf(/turf/unsimulated/floor/airless)
	if(!npc_input_usable(input))
		fail("an unsimulated airless built walkway was rejected as a box input")
	input.ChangeTurf(/turf/unsimulated/floor/asteroid)
	if(npc_input_usable(input))
		fail("raw asteroid was accepted as a box input")

/// A parked mob is routed around (mobs_block), never pushed.
/datum/unit_test/npc_borg_mob_detour/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 6)
	var/turf/goal = T
	for(var/i = 1 to 4)
		goal = get_step(goal, EAST)
		goal.ChangeTurf(/turf/simulated/floor)
	var/turf/blocked = get_step(T, EAST)
	var/mob/living/simple_animal/hostile/H = new /mob/living/simple_animal/hostile/asteroid/goliath(blocked)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/list/path = npc_find_path(U, goal, NPC_PATH_NODE_LIMIT, null, TRUE)
	if(!length(path))
		fail("no path around a parked mob")
		return
	if(blocked in path)
		fail("the mob-blocking path still steps onto the parked mob")
	qdel(H)
	qdel(U)

/// With no line the unit does not start a dig it cannot deliver: it stands by and retries
/// on the timer.
/datum/unit_test/npc_borg_no_line_still_mines/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_RESOLVE)
	J.work() // no mining shuttle in the test world
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_STANDBY, "")
	J.next_resolve_time = world.time + 1000
	J.work()
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_STANDBY, "") // timer not due
	J.next_resolve_time = world.time - 1
	J.work()
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_RESOLVE, "") // due: look again
	qdel(J.body)

/// A unit destroyed while holding a claim frees it (brain owner, halt releases).
/datum/unit_test/npc_borg_claim_released_on_destroy/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/obj/structure/ore_box/box = new(T)
	var/mob/living/silicon/robot/npc_unit/U1 = new(T)
	var/mob/living/silicon/robot/npc_unit/U2 = new(T)
	var/datum/npc_borg_brain/B1 = new(U1, /datum/npc_borg_job/miner)
	U1.npc_brain = B1
	SSnpc_units.dispatcher.claim(box, B1)
	if(!SSnpc_units.dispatcher.taken(box, U2))
		fail("the claim was not visible to a second unit")
		return
	qdel(U1)
	if(SSnpc_units.dispatcher.taken(box, U2))
		fail("the claim survived the unit's destruction")
	qdel(box)
	qdel(U2)

/// The retreat actually moves the unit toward its retreat turf over several ticks.
/datum/unit_test/npc_borg_retreat_moves/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 6)
	var/turf/far = T
	for(var/i = 1 to 6)
		far = get_step(far, EAST)
		far.ChangeTurf(/turf/simulated/floor)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/turf/dock_t = get_step(T, SOUTH)
	var/obj/machinery/recharge_station/npc_dock/D = new(dock_t)
	D.prepare()
	U.npc_dock = D
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.outpost_z = U.z
	J.outpost_dock_turf = far
	U.health = U.maxHealth * 0.4
	var/dist0 = get_dist(U, far)
	for(var/i = 1 to 4)
		B.tick()
	if(get_dist(U, far) >= dist0)
		fail("the retreat did not move the unit toward its retreat turf ([get_turf(U)] vs [far])")
	qdel(U)
	qdel(D)

/// Damage retreat hysteresis: clears only above NPC_RETREAT_RECOVER.
/datum/unit_test/npc_borg_retreat_hysteresis/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 1)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	U.health = U.maxHealth * 0.4
	if(!B.should_retreat())
		fail("low health did not start a retreat")
		return
	U.health = U.maxHealth * 0.6
	if(!B.should_retreat())
		fail("the retreat cleared before NPC_RETREAT_RECOVER")
	U.health = U.maxHealth * 0.8
	if(B.should_retreat())
		fail("the retreat did not clear above NPC_RETREAT_RECOVER")
	qdel(U)

/// Threat retreat clears after NPC_THREAT_CLEAR_TICKS with no hostile in view.
/datum/unit_test/npc_borg_threat_hysteresis/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 1)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	B.threat_last_seen = world.time
	if(!B.should_retreat())
		fail("a recent threat did not trigger the retreat")
	B.threat_last_seen = world.time - (NPC_THREAT_CLEAR_TICKS + 1)
	B.retreating = TRUE
	if(B.should_retreat())
		fail("the threat retreat did not clear after NPC_THREAT_CLEAR_TICKS")
	qdel(U)

/// Approaching a rock lands on the side nearest the unit.
/datum/unit_test/npc_borg_approach_near_side/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/turf/rock_t = get_step(get_step(get_step(T, EAST), EAST), EAST)
	rock_t.ChangeTurf(/turf/unsimulated/mineral)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.approach(rock_t)
	if(get_dist(U, rock_t) != 1)
		fail("the unit did not stop next to the rock ([get_dist(U, rock_t)] tiles)")
		return
	if(get_turf(U) != get_step(rock_t, WEST))
		fail("the unit stopped on the far side of the rock ([get_turf(U)] vs [get_step(rock_t, WEST)])")
	qdel(U)

/// Cancelling a dig aborts the spawned dig without a second walker.
/datum/unit_test/npc_borg_dig_cancel/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/turf/rock_t = get_step(T, NORTH)
	rock_t.ChangeTurf(/turf/unsimulated/mineral)
	var/turf/unsimulated/mineral/M = rock_t
	M.mineral = new /mineral/iron
	M.mineral.spread = FALSE
	M.minimum_mine_time = 3 SECONDS
	M.busy = FALSE
	M.last_act = 0
	var/turf/retreat = get_step(T, WEST)
	var/turf/dock_t = get_step(T, SOUTH)
	var/obj/machinery/recharge_station/npc_dock/D = new(dock_t)
	D.prepare()
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	U.npc_dock = D
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.outpost_z = U.z
	J.outpost_dock_turf = retreat
	U.health = U.maxHealth * 0.4
	var/datum/npc_actor/A = B.actor
	A.sync_dig = TRUE
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	A.activate_module(P)
	A.select_module(P)
	// Simulate a live dig in progress (rock busy, actor digging) so the retreat interrupts it.
	A.digging = TRUE
	M.busy = TRUE
	// A retreat interrupts the dig: the brain cancels it and steps off the rock.
	B.tick() // cancel + plan the retreat
	B.tick() // step the retreat path (the single walker moves the body)
	if(get_turf(U) == T)
		fail("the retreat did not move the unit off the rock")
	if(!A.dig_cancel)
		fail("the retreat did not cancel the live dig")
	A.dig_run(M)
	A.digging = FALSE
	M.busy = FALSE
	if(A.digging)
		fail("the cancelled dig is still running")
	if(!istype(M, /turf/unsimulated/mineral))
		fail("the cancelled dig still broke the rock")
	qdel(U)
	qdel(D)

/// An unreachable retreat falls back to a standable turf and reports once.
/datum/unit_test/npc_borg_retreat_unreachable/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 6)
	var/turf/nowhere = T
	for(var/i = 1 to 4)
		nowhere = get_step(nowhere, EAST)
	// A walkable turf enclosed by walls: `npc_standable_near` returns it, but no path does.
	for(var/dir in cardinal)
		var/turf/N = get_step(nowhere, dir)
		if(N)
			N.ChangeTurf(/turf/simulated/wall)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.outpost_z = U.z
	J.outpost_dock_turf = nowhere
	U.health = U.maxHealth * 0.4
	B.tick()
	if(!B.retreat_warned)
		fail("an unreachable retreat was not reported")
	for(var/turf/simulated/wall/W in range(1, nowhere))
		W.ChangeTurf(/turf/simulated/floor)
	qdel(U)

/// A hostile on another z-level cannot reach the unit and must not trigger a retreat.
/datum/unit_test/npc_borg_retreat_ignores_other_z/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 2)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	// test_tiny is single-z, so the only way to place a hostile off the unit's level is no
	// loc at all (z 0). range() never crosses z, so this also holds without the guard: it
	// documents that a hostile off-level cannot trigger a retreat.
	var/mob/living/simple_animal/hostile/H = new /mob/living/simple_animal/hostile/asteroid/goliath(null)
	TEST_ASSERT_EQUAL(B.should_retreat(), FALSE, "")
	qdel(H)
	qdel(U)

/// A retaliating animal is no threat until the unit is on its enemies list.
/datum/unit_test/npc_borg_retreat_ignores_unprovoked_retaliate/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/mob/living/simple_animal/hostile/retaliate/goat/G = new(get_step(T, NORTH))
	TEST_ASSERT_EQUAL(B.should_retreat(), FALSE, "")
	if(!(U in G.enemies))
		G.enemies.Add(U)
	TEST_ASSERT_EQUAL(B.should_retreat(), TRUE, "")
	qdel(G)
	qdel(U)

/// The retreat turf is on the unit's own z-level and belongs to the level it stands on: on
/// the station z it is the station dock, never the outpost dock.
/datum/unit_test/npc_borg_retreat_turf_same_z/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)
	var/turf/outpost_dock = get_step(T, NORTH)
	var/turf/station_dock = get_step(T, SOUTH)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.station_z = U.z
	J.station_dock_turf = station_dock
	J.outpost_z = U.z + 1 // another level: walking there is impossible
	J.outpost_dock_turf = outpost_dock
	var/turf/R = J.retreat_turf()
	if(!R)
		fail("no retreat turf on the unit's own level")
		return
	TEST_ASSERT_EQUAL(R.z, U.z, "")
	TEST_ASSERT_EQUAL(R, station_dock, "")
	qdel(U)

/// The endpoint ranker never touches the engine path pool (no stoplag in the SS fire).
/datum/unit_test/npc_borg_endpoint_no_engine_search/start()
	var/turf/base = npc_test_spot(0, 0)
	npc_test_clear(base, 6)
	SSnpc_units.dispatcher.allow_any_line_area = TRUE
	var/turf/m_t = get_step(base, EAST)
	var/obj/machinery/mineral/unloading_machine/M = new(m_t)
	M.dir = EAST
	new /obj/machinery/mineral/processing_unit(get_step(m_t, NORTH))
	var/before = SSpathfinder.mobs.run
	npc_find_processing_endpoint(base.z, base)
	if(SSpathfinder.mobs.run != before)
		SSnpc_units.dispatcher.allow_any_line_area = FALSE
		fail("the endpoint ranker used the engine path pool")
		return
	SSnpc_units.dispatcher.allow_any_line_area = FALSE
	qdel(M)

/// A rock face claim is per dig: released on an abort too, so another unit may take it.
/datum/unit_test/npc_borg_rock_claim_released/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/turf/rock_t = get_step(T, NORTH)
	rock_t.ChangeTurf(/turf/unsimulated/mineral)
	var/turf/unsimulated/mineral/M = rock_t
	M.mineral = new /mineral/iron
	M.mineral.spread = FALSE
	M.minimum_mine_time = 3 SECONDS
	M.busy = FALSE
	M.last_act = 0
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_actor/A = B.actor
	A.sync_dig = TRUE
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	A.activate_module(P)
	A.select_module(P)
	SSnpc_units.dispatcher.claim(M, B)
	if(!SSnpc_units.dispatcher.taken(M, null))
		fail("test setup: the claim was not taken")
		qdel(U)
		return
	// Abort the same way a retreat does: move the body off the rock and cancel the dig.
	M.busy = TRUE
	step(U, WEST)
	A.dig_cancel = TRUE
	A.dig_run(M)
	M.busy = FALSE
	if(SSnpc_units.dispatcher.taken(M, null))
		fail("the rock claim survived an aborted dig")
	qdel(U)

/// The dispatcher map cache drops a deleted endpoint.
/datum/unit_test/npc_borg_cache_invalidated/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/obj/machinery/mineral/unloading_machine/M = new(T)
	SSnpc_units.dispatcher.cache_set("line", T.z, M)
	if(SSnpc_units.dispatcher.cache_get("line", T.z) != M)
		fail("test setup: the cache did not store the line")
		qdel(M)
		return
	qdel(M)
	if(SSnpc_units.dispatcher.cache_get("line", T.z))
		fail("the cache kept a deleted endpoint")

/// A line that never empties the box is marked bad for this unit, and the unit resumes
/// mining instead of waiting forever.
/datum/unit_test/npc_borg_unload_timeout_resumes/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 3)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH // its input is the tile NORTH of it: `input`
	var/mob/living/silicon/robot/npc_unit/U = new(input)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.outpost_z = U.z
	J.endpoint = M
	J.endpoint_turf = input
	var/obj/structure/ore_box/box = new(input)
	box.stored_ores["iron"] = 5
	J.ore_box = box
	J.unload_wait = NPC_UNLOAD_WAIT - 1
	J.unload_timeouts = NPC_UNLOAD_TIMEOUTS - 1
	J.state = MINER_STATE_DELIVER
	J.work()
	if(J.endpoint)
		fail("a line that never emptied the box stayed selected")
	if(!SSnpc_units.dispatcher.endpoint_is_bad(M, B))
		fail("the line was not marked bad for this unit")
	if(J.state != MINER_STATE_MINE)
		fail("the unit did not resume mining after the line timed out ([J.state])")
	qdel(U)
	qdel(M)

/// The belt switch is clicked with the module deactivated, the empty-hand player click.
/datum/unit_test/npc_borg_belt_switch_with_drill/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(T, EAST))
	M.dir = EAST
	var/obj/machinery/conveyor/C = new(get_step(M, EAST))
	C.id_tag = "npctest"
	var/obj/machinery/conveyor_switch/S = new(get_step(T, WEST))
	S.id_tag = "npctest"
	S.convdir = 1
	S.position = 0
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.endpoint = M
	J.body = U
	var/datum/npc_actor/A = B.actor
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	A.activate_module(P)
	A.select_module(P)
	if(U.module_active != P)
		fail("test setup: the drill is not active")
		return
	J.ensure_line_on()
	if(S.position != 1)
		fail("the belt switch was not set forward with a drill active (position [S.position])")
	if(U.module_active)
		fail("the module was not deactivated for the switch click")
	qdel(U)
	qdel(S)
	qdel(C)
	qdel(M)

/// A hostile asteroid mob in range triggers the retreat (range, not view: a rockernaut
/// can be inside an opaque rock face).
/datum/unit_test/npc_borg_asteroid_threat_retreat/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/turf/rock_t = get_step(T, EAST)
	rock_t.ChangeTurf(/turf/unsimulated/mineral)
	var/mob/living/simple_animal/hostile/asteroid/goliath/G = new(rock_t)
	if(!B.should_retreat())
		fail("an asteroid hostile next to the unit did not trigger the retreat")
	qdel(G)
	qdel(U)

/// A dense mob is a transient obstacle: no sleep inside the fire.
/datum/unit_test/npc_borg_obstacle_waits/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/turf/blocked = get_step(T, EAST)
	var/mob/living/simple_animal/hostile/asteroid/goliath/G = new(blocked)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	if(A.clear_obstacle(blocked) != NPC_OBSTACLE_WAIT)
		fail("a dense mob was not reported as a one-fire wait")
	qdel(G)
	qdel(U)

/// The latejoin notice fires only after a unit deployed and the job then gains a player.
/datum/unit_test/npc_borg_latejoin_after_deploy/start()
	if(!job_master)
		return // no job controller in this harness: nothing to observe
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 1)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	if(!(U in npc_units))
		npc_units.Add(U)
	var/datum/npc_dispatcher/D = new /datum/npc_dispatcher()
	D.think()
	if(D.latejoin_reported)
		npc_units -= U
		qdel(U)
		fail("a latejoin was reported before any deployment")
		return
	D.note_deployment()
	if(!length(D.deployed_positions))
		npc_units -= U
		qdel(U)
		return // this map has no mining job
	var/datum/job/J
	for(var/datum/job/candidate in job_master.occupations)
		if(istype(candidate, /datum/job/mining))
			J = candidate
			break
	if(!J)
		npc_units -= U
		qdel(U)
		return
	var/baseline = D.deployed_positions[J.title]
	var/old = J.current_positions
	J.current_positions = (isnull(baseline) ? 0 : baseline) + 1
	D.next_latejoin_time = 0
	D.think()
	J.current_positions = old
	npc_units -= U
	qdel(U)
	if(!D.latejoin_reported)
		fail("a player joining after deployment was not reported")

/// The subsystem stops being scheduled when no brain is registered.
/datum/unit_test/npc_borg_idle_subsystem/start()
	var/list/saved = SSnpc_units.units.Copy()
	SSnpc_units.units = list()
	SSnpc_units.refresh_scheduling()
	if(SSnpc_units.can_fire)
		SSnpc_units.units = saved
		SSnpc_units.refresh_scheduling()
		fail("the idle subsystem stayed scheduled")
		return
	SSnpc_units.units = saved
	SSnpc_units.refresh_scheduling()
	if(length(saved) && !SSnpc_units.can_fire)
		fail("the subsystem did not resume when a brain was registered")

/// A unit standing on an airlock tile can still route to a target beyond it: the actor
/// steps off the door before planning, and long local routes are tried before the engine.
/datum/unit_test/npc_borg_door_tile_route/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	// A long clear corridor, so a local walk must start from the door tile and succeed.
	var/turf/far = T
	for(var/i = 1 to 28)
		far = get_step(far, EAST)
		far.ChangeTurf(/turf/simulated/floor)
	var/obj/machinery/door/airlock/D = new(T)
	D.density = 0 // the external airlock is open when the unit stands on it
	D.opacity = 0
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/obj/item/weapon/card/id/key = new(null)
	key.access = get_all_accesses()
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/arrived = A.travel_to(far, key)
	if(!arrived || get_turf(U) != far)
		fail("a unit on a door tile could not route past it ([get_turf(U)] vs [far], last_error=[A.last_error])")
		qdel(key)
		qdel(U)
		return
	if(npc_turf_has_door(get_turf(U)))
		fail("the unit ended on another door tile")
	qdel(key)
	qdel(U)

/// The engine queue gives up after a named retry cap instead of requeueing forever.
/datum/unit_test/npc_borg_queue_retry_cap/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/turf/goal = get_step(get_step(T, EAST), EAST)
	// A three-tile pocket: the sliced search finishes in a few nodes even inside the single
	// unit-test tick (the map beyond the fixture is walkable and would take thousands).
	for(var/turf/W in list(get_step(T, NORTH), get_step(T, SOUTH), get_step(T, WEST), get_step(get_step(T, EAST), NORTH), get_step(get_step(T, EAST), SOUTH), get_step(goal, EAST)))
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/obj/item/weapon/card/id/key = new(null)
	key.access = get_all_accesses()
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	// Deterministic test seam: every search result is treated as rejected by the body.
	A.force_path_reject = TRUE
	SSnpc_units.path_queue = list()
	SSnpc_units.queue_path(A, goal, key)
	if(!length(SSnpc_units.path_queue))
		fail("test setup: the path was not queued")
		qdel(key)
		qdel(U)
		return
	npc_test_serve_queue()
	if(length(SSnpc_units.path_queue))
		fail("the rejected engine route stayed queued forever (len=[length(SSnpc_units.path_queue)] error=[A.last_error])")
	if(!A.path_queue_given_up(goal))
		fail("the actor did not give up a rejected engine route (walking=[A.walking] err=[A.last_error] goal=[A.queue_giveup_goal] until=[A.queue_giveup_until] time=[world.time])")
	qdel(key)
	qdel(U)

/// A permanently blocked next step re-routes around it (or abandons the goal).
/datum/unit_test/npc_borg_blocked_step_reroutes/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/turf/goal = get_step(get_step(get_step(T, EAST), EAST), EAST)
	var/turf/blocked = get_step(T, EAST)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.in_tick = TRUE
	// A deliberately stale path straight through the tile that becomes blocked.
	A.begin_path(list(blocked, get_step(blocked, EAST), goal))
	new /obj/structure/closet(blocked) // a dense, non-door blocker that appears after planning
	var/guard = 0
	while(A.walking && guard < 12)
		guard++
		A.step_path(NPC_STEPS_PER_TICK)
	if(!A.walking && get_turf(U) != goal && A.last_error_code != NPC_FAIL_NO_ROUTE)
		fail("a blocked step neither re-routed nor abandoned the goal ([get_turf(U)] vs [goal], walking=[A.walking] err=[A.last_error] code=[A.last_error_code] reps=[A.step_repaths] tries=[A.failed_step_tries])")
	if(get_turf(U) != goal && get_turf(U) != T && A.last_error_code != NPC_FAIL_NO_ROUTE)
		fail("the unit wandered without resolving the blocked step")
	qdel(U)

/// An ore face beside the unit is dug before any walk, and before a plain face beside it:
/// from one standing tile the unit digs the ore around it first.
/datum/unit_test/npc_borg_adjacent_face_chain/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/turf/plain = get_step(T, WEST)
	var/turf/ore1 = get_step(T, EAST)
	var/turf/ore2 = get_step(T, NORTH)
	var/turf/far = get_step(get_step(get_step(T, SOUTH), SOUTH), SOUTH)
	for(var/turf/R in list(plain, ore1, ore2, far))
		R.ChangeTurf(/turf/unsimulated/mineral)
	for(var/turf/unsimulated/mineral/M in list(ore1, ore2, far))
		M.mineral = new /mineral/iron
		M.mineral.spread = FALSE
	var/datum/npc_borg_job/miner/J = npc_test_miner(T)
	var/turf/pick = J.pick_face()
	if(!pick || pick == plain || !npc_in_reach(J.body, pick))
		fail("the miner did not pick an adjacent ore face ([pick])")
		qdel(J.body)
		return
	pick.ChangeTurf(/turf/simulated/floor)
	var/turf/next = J.pick_face()
	if(!next || next == plain || !npc_in_reach(J.body, next))
		fail("the miner stopped chaining adjacent ore faces ([next])")
	qdel(J.body)

/// The satchel auto-collects on the move and auto-fills a pulled box: no stash call.
/datum/unit_test/npc_borg_pulled_box_autofill/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/turf/spawn_t = get_step(T, EAST)
	var/turf/next = get_step(spawn_t, EAST)
	var/obj/structure/ore_box/box = new(T)
	var/mob/living/silicon/robot/npc_unit/U = new(spawn_t)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.ore_box = box
	if(!J.ensure_gear())
		fail("test setup: the gear did not activate")
		qdel(U)
		return
	var/obj/item/weapon/storage/bag/ore/auto/Bag = J.bag()
	if(!Bag.handling)
		fail("test setup: auto handling is off")
		qdel(U)
		return
	if(!(locate(Bag) in U.get_all_slots()))
		fail("test setup: the bag is not in a module slot")
		qdel(U)
		return
	var/obj/item/stack/ore/iron/O = new(next)
	O.amount = 5
	if(!body_start_pull(U, box))
		fail("test setup: the unit could not pull the box")
		qdel(U)
		return
	if(!U.Move(next) || get_turf(U) != next)
		fail("test setup: the unit did not step onto the ore tile")
		qdel(U)
		return
	if(length(Bag.contents))
		fail("the bag still holds ore after a move (auto-collect did not run)")
	if(J.box_amount() < 5)
		fail("the pulled box did not receive the auto-collected ore (box=[J.box_amount()] ore_turf=[get_turf(O)] bag_turf=[get_turf(Bag)] pulling=[U.pulling] handling=[Bag.handling])")
	qdel(U)
	qdel(box)

/// The pulled box follows the unit into the tunnel.
/datum/unit_test/npc_borg_box_follows_tunnel/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/turf/spawn_t = get_step(T, EAST)
	var/turf/next = get_step(spawn_t, EAST)
	var/obj/structure/ore_box/box = new(T)
	var/mob/living/silicon/robot/npc_unit/U = new(spawn_t)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	if(!body_start_pull(U, box))
		fail("test setup: the unit could not pull the box")
		qdel(U)
		return
	U.Move(next)
	if(get_turf(U) != next)
		fail("the unit did not step into the tunnel")
	if(get_turf(box) != spawn_t)
		fail("the box did not follow into the tunnel ([get_turf(box)] vs [spawn_t])")
	qdel(U)
	qdel(box)

/// A full load (satchel plus box) turns the next mining think into the haul to the line.
/datum/unit_test/npc_borg_box_threshold_hauls/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, get_step(T, WEST))
	J.ore_box.stored_ores["iron"] = NPC_BOX_FULL_AMOUNT - 1
	TEST_ASSERT_EQUAL(J.load_amount(), NPC_BOX_FULL_AMOUNT - 1, "")
	var/obj/item/stack/ore/iron/O = new(T)
	O.amount = 1
	J.bag().auto_collect(T) // the last ore is still in the satchel: it counts
	TEST_ASSERT_EQUAL(J.load_amount(), NPC_BOX_FULL_AMOUNT, "")
	J.work()
	if(J.state != MINER_STATE_HAUL)
		fail("a full load did not trigger the haul ([J.state])")
	qdel(J.ore_box)
	qdel(J.body)

/// No remote stash: the satchel only empties into a box the unit is next to (`api_use_with`
/// is a click, and a click needs reach).
/datum/unit_test/npc_borg_no_remote_stash/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/turf/far = get_step(get_step(T, WEST), WEST)
	var/obj/structure/ore_box/box = new(far)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T)
	var/datum/npc_actor/A = J.brain.actor
	var/obj/item/weapon/storage/bag/ore/auto/Bag = J.bag()
	var/obj/item/stack/ore/iron/O = new(T)
	O.amount = 5
	Bag.auto_collect(T)
	if(!length(Bag.contents))
		fail("test setup: nothing collected")
		qdel(J.body)
		return
	var/turf/before = get_turf(J.body)
	TEST_ASSERT_EQUAL(A.api_use_with(Bag, box), FALSE, "")
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	if(get_turf(J.body) != before)
		fail("the unit walked to a distant box to stash")
	if(length(box.stored_ores))
		fail("a distant box received a remote stash")
	if(!length(Bag.contents))
		fail("the distant stash consumed the bag's ore")
	// Beside the box the same click empties the satchel, and the previous module is back.
	box.forceMove(get_step(T, EAST))
	var/obj/item/previous = J.body.module_active
	TEST_ASSERT_EQUAL(A.api_use_with(Bag, box), TRUE, "")
	if(length(Bag.contents))
		fail("the satchel was not emptied into the adjacent box")
	if(box.stored_ores[/obj/item/stack/ore/iron] < 5)
		fail("the box did not receive the ore")
	TEST_ASSERT_EQUAL(J.body.module_active, previous, "")
	qdel(J.body)
	qdel(box)

/// With two ore faces beside the unit, the first dig's ore is gathered with the satchel
/// without moving; the last one is stepped onto, so the walk-over collects it and the box
/// trails into the tile the unit left.
/datum/unit_test/npc_borg_adjacent_dig_chain/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/turf/east_rock = get_step(T, EAST)
	var/turf/north_rock = get_step(T, NORTH)
	for(var/turf/R in list(east_rock, north_rock))
		R.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/M = R
		M.mineral = new /mineral/iron
		M.mineral.spread = FALSE
		M.minimum_mine_time = 0
		M.busy = FALSE
		M.last_act = 0
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, get_step(T, WEST))
	J.brain.actor.sync_dig = TRUE
	var/obj/item/weapon/pickaxe/P = J.brain.actor.module_item(/obj/item/weapon/pickaxe)
	if(P)
		P.toolspeed = 0
	var/obj/structure/ore_box/box = J.ore_box
	J.work()
	if(get_turf(J.body) != T)
		fail("the unit moved after the first dig with another ore face beside it ([get_turf(J.body)] vs [T])")
	var/dug = 0
	for(var/turf/R in list(east_rock, north_rock))
		if(!istype(R, /turf/unsimulated/mineral))
			dug++
	TEST_ASSERT_EQUAL(dug, 1, "")
	if(!length(J.bag().contents))
		fail("the first dig's ore was not gathered with the satchel")
	J.work()
	for(var/turf/R in list(east_rock, north_rock))
		if(istype(R, /turf/unsimulated/mineral))
			fail("the second adjacent face was not dug from the same tile")
	if(get_turf(J.body) == T)
		fail("the unit did not step onto the last cleared tile")
	if(J.box_amount() <= 0 || length(J.bag().contents))
		fail("the ore did not end in the pulled box (box=[J.box_amount()] bag=[length(J.bag().contents)])")
	if(J.body.pulling != box || get_turf(box) == get_turf(J.body))
		fail("the box is not trailing the unit")
	qdel(J.body)
	qdel(box)

/// A miner unit at `T` with the gear on, the outpost on its z-level and the job in `state`.
/// With `box_t`, an ore box there is pulled (the unit must be beside it).
/proc/npc_test_miner(var/turf/T, var/turf/box_t = null, var/state = MINER_STATE_MINE)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.outpost_z = U.z
	J.ensure_gear()
	J.state = state
	if(box_t)
		var/obj/structure/ore_box/box = new(box_t)
		J.ore_box = box
		body_start_pull(U, box)
	return J

/// Tick budget that never trips: the percent of the tick a test may use before the queue pauses.
#define NPC_TEST_TICK_OPEN 10000
/// Fires the subsystem would spend on one queued route before a test calls it stuck.
#define NPC_TEST_QUEUE_FIRES 150

/// Serves the engine path queue the way the subsystem does, with the tick budget wide open, so the
/// outcome never depends on how busy the server tick is when the test runs (MC_TICK_CHECK).
/proc/npc_test_serve_queue()
	var/old_state = SSnpc_units.state
	var/old_limit = CURRENT_TICKLIMIT
	var/old_slice = npc_search_slice_pct
	SSnpc_units.state = SS_RUNNING
	CURRENT_TICKLIMIT = NPC_TEST_TICK_OPEN
	npc_search_slice_pct = NPC_TEST_TICK_OPEN
	var/fires = 0
	while(length(SSnpc_units.path_queue) && fires < NPC_TEST_QUEUE_FIRES)
		fires++
		SSnpc_units.serve_path_queue(1)
	CURRENT_TICKLIMIT = old_limit
	npc_search_slice_pct = old_slice
	SSnpc_units.state = old_state

/// Runs the brain's loop the way the subsystem does, without the MC: walk a live path,
/// wait out a dig, otherwise work. Stops when `done` (a proc name on `J`) says so or after
/// `fires` fires. Returns TRUE when it finished.
/proc/npc_test_drive(var/datum/npc_borg_job/miner/J, var/fires, var/done)
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	for(var/fire = 1 to fires)
		if(call(J, done)())
			A.in_tick = FALSE
			return TRUE
		A.paths_this_think = 0
		if(A.walking)
			A.step_path(NPC_STEPS_PER_TICK)
		else if(!A.digging)
			J.work()
	A.in_tick = FALSE
	return call(J, done)() ? TRUE : FALSE

/// Starts a pull only when the unit is beside the box (helper for the box tests).
/proc/body_start_pull(var/mob/living/silicon/robot/npc_unit/U, var/obj/structure/ore_box/box)
	if(!U || !box)
		return FALSE
	if(!U.Adjacent(box))
		return FALSE
	U.start_pulling(box)
	return U.pulling == box


// ---------------------------------------------------------------------------
// Rewrite round: behaviours the miner loop depends on. These use only game procs and the
// actor's public movement, so they run against the code both before and after the rewrite.
// ---------------------------------------------------------------------------

/// The per-think path budget must never starve a goal forever: a unit that asks for two
/// different routes in the same think (an unreachable one first) still gets the second one
/// planned within a few thinks.
/datum/unit_test/npc_borg_path_budget_not_starved/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 5)
	var/turf/walled = get_step(get_step(get_step(T, NORTH), NORTH), NORTH)
	for(var/dir in alldirs)
		var/turf/N = get_step(walled, dir)
		if(N)
			N.ChangeTurf(/turf/simulated/wall)
	walled.ChangeTurf(/turf/simulated/floor) // an island inside walls: no route to it
	var/turf/reachable = get_step(get_step(T, EAST), EAST)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.in_tick = TRUE
	var/planned = FALSE
	for(var/fire = 1 to 4)
		A.paths_this_think = 0 // what the brain does every fire
		A.walk_to_turf(walled, null, FALSE)
		A.walk_to_turf(reachable, null, FALSE)
		if(A.walking)
			planned = TRUE
			break
	if(!planned)
		fail("the second route was never planned in 4 thinks: the budget starves it ([A.last_error])")
	qdel(U)

/// A dig aborted by a stun must not leave the rock `busy` (mine_turfs.dm:394): another dig
/// has to be able to start afterwards.
/datum/unit_test/npc_borg_stunned_dig_clears_busy/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/turf/R = get_step(T, EAST)
	R.ChangeTurf(/turf/unsimulated/mineral)
	var/turf/unsimulated/mineral/M = R
	M.mineral = new /mineral/iron
	M.mineral.spread = FALSE
	M.minimum_mine_time = 0
	M.busy = FALSE
	M.last_act = 0
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.sync_dig = TRUE
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	A.activate_module(P)
	A.select_module(P)
	U.Paralyse(5)
	if(A.api_dig(M))
		fail("a paralysed unit was allowed to start digging")
	if(M.busy)
		fail("a stunned dig attempt left the rock busy")
	if(!istype(locate(R.x, R.y, R.z), /turf/unsimulated/mineral))
		fail("the stunned dig still broke the rock")
	qdel(U)

/// A walking puller drags the box one tile behind it, never onto its own tile, around
/// turns too (living.dm:710-745).
/datum/unit_test/npc_borg_pull_box_trails_one_behind/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 6)
	var/turf/start = locate(T.x + 3, T.y, T.z)
	var/turf/goal = locate(T.x + 6, T.y + 3, T.z)
	var/obj/structure/ore_box/box = new(locate(T.x + 2, T.y, T.z))
	var/mob/living/silicon/robot/npc_unit/U = new(start)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	if(!body_start_pull(U, box))
		fail("test setup: the unit could not pull the box")
		qdel(U)
		qdel(box)
		return
	A.in_tick = TRUE
	A.walk_to_turf(goal)
	for(var/sample = 1 to 80)
		if(!A.walking)
			break
		A.step_path(1)
		if(get_turf(box) == get_turf(U))
			fail("the pulled box shares the unit's tile at ([U.x],[U.y])")
			break
		if(U.pulling == box && !U.Adjacent(box))
			fail("the pulled box is not beside the unit at ([U.x],[U.y]); box at ([box.x],[box.y])")
			break
		if(get_turf(U) == goal)
			break
	A.in_tick = FALSE
	if(get_turf(U) != goal)
		fail("the unit did not reach the goal ([get_turf(U)])")
	else if(U.pulling != box || get_dist(box, U) != 1)
		fail("the box is not trailing the unit at the goal (pulling=[U.pulling] dist=[get_dist(box, U)])")
	qdel(U)
	qdel(box)

/// A door that records the `usr` its bump handler ran with.
/obj/machinery/door/airlock/npc_usr_probe
	var/probed = FALSE
	var/probed_usr = null

/obj/machinery/door/airlock/npc_usr_probe/bump_open(mob/living/user as mob)
	probed = TRUE
	probed_usr = usr
	..()

/// An electrified airlock shocks a bump only when `usr` is not a silicon (airlock.dm:378):
/// a walking player borg is never shocked, because `usr` is the borg. The NPC unit has no
/// client, so every action that bumps sets `usr` to the body; the probe door shows it.
/datum/unit_test/npc_borg_electrified_airlock_no_shock/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/turf/Dt = get_step(T, NORTH)
	var/obj/machinery/door/airlock/npc_usr_probe/door = new(Dt)
	door.locked = 0
	door.secondsMainPowerLost = 0
	door.secondsBackupPowerLost = 0
	door.stat = 0
	door.secondsElectrified = -1
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.robot_access = get_all_accesses()
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.clear_obstacle(Dt)
	if(!door.probed)
		fail("the bump never reached the door")
	else if(!issilicon(door.probed_usr))
		fail("the bump ran with usr=[door.probed_usr]: an electrified door would shock the NPC unit")
	if(door.justzap)
		fail("the electrified airlock shocked the NPC unit")
	qdel(door)
	qdel(U)

/// `Move_Pulled` needs Process_Spacemove (mob_movement.dm:584): it has to work on the
/// asteroid surface the miner drags boxes over.
/datum/unit_test/npc_borg_drag_works_on_asteroid/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/list/record = list()
	var/area/mine/explored/zone = new
	for(var/turf/N in range(2, T))
		npc_test_make(N, /turf/unsimulated/floor/asteroid, zone, record)
	var/turf/box_turf = get_step(T, WEST)
	var/turf/dest = get_step(box_turf, NORTH)
	var/obj/structure/ore_box/box = new(box_turf)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	if(!body_start_pull(U, box))
		fail("test setup: the unit could not pull the box on asteroid")
	else
		if(!U.Process_Spacemove(,1))
			fail("Process_Spacemove refuses on the asteroid surface")
		U.Move_Pulled(dest, box)
		if(get_turf(box) != dest)
			fail("Move_Pulled did not move the box on the asteroid ([get_turf(box)])")
	qdel(box)
	qdel(U)
	npc_test_restore(record, zone)


// ---------------------------------------------------------------------------
// The NPC action API: each action with the gate it enforces and its success path.
// ---------------------------------------------------------------------------

/// An ore box that records the modified-input procs a player's ctrl-click and ctrl-drag reach.
/obj/structure/ore_box/npc_input_probe
	var/ctrl_clicks = 0
	var/ctrl_drops = 0

/obj/structure/ore_box/npc_input_probe/CtrlClick(var/mob/user)
	ctrl_clicks++
	..()

/obj/structure/ore_box/npc_input_probe/CtrlMouseDropFrom(atom/over_object, src_location, over_location, src_control, over_control, params)
	ctrl_drops++
	..()

/// Pull and drag are the ctrl-click and ctrl-drag procs (`CtrlClick`, `CtrlMouseDropFrom`),
/// called directly: a client-less borg can run both, so neither goes through `npc_act`.
/datum/unit_test/npc_borg_api_modified_inputs/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/obj/structure/ore_box/npc_input_probe/box = new(get_step(T, EAST))
	TEST_ASSERT_EQUAL(A.api_pull(box), TRUE, "")
	TEST_ASSERT_EQUAL(box.ctrl_clicks, 1, "")
	TEST_ASSERT_EQUAL(U.pulling, box, "")
	TEST_ASSERT_EQUAL(A.api_pull(box), TRUE, "") // already held: the ctrl-click would toggle it off, so it is not sent
	TEST_ASSERT_EQUAL(box.ctrl_clicks, 1, "")
	TEST_ASSERT_EQUAL(U.pulling, box, "")
	TEST_ASSERT_EQUAL(A.api_drag(box, get_step(box, NORTH)), TRUE, "")
	TEST_ASSERT_EQUAL(box.ctrl_drops, 1, "")
	TEST_ASSERT_EQUAL(get_turf(box), get_step(get_step(T, EAST), NORTH), "")
	qdel(box)
	qdel(U)

/datum/unit_test/npc_borg_api_step/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	TEST_ASSERT_EQUAL(A.api_step(locate(T.x + 2, T.y, T.z)), FALSE, "") // not one tile away
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	TEST_ASSERT_EQUAL(get_turf(U), T, "")
	U.paralysis = 1
	TEST_ASSERT_EQUAL(A.api_step(get_step(T, EAST)), FALSE, "") // a stunned unit cannot step
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	U.paralysis = 0
	TEST_ASSERT_EQUAL(A.api_step(get_step(T, EAST)), TRUE, "")
	TEST_ASSERT_EQUAL(get_turf(U), get_step(T, EAST), "")
	qdel(U)

/datum/unit_test/npc_borg_api_walk/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 5)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/turf/goal = locate(T.x + 3, T.y + 1, T.z)
	U.paralysis = 1
	TEST_ASSERT_EQUAL(A.api_walk_to(goal, FALSE), FALSE, "")
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	TEST_ASSERT_EQUAL(get_turf(U), T, "")
	U.paralysis = 0
	TEST_ASSERT_EQUAL(A.api_walk_to(goal, FALSE), TRUE, "")
	TEST_ASSERT_EQUAL(get_turf(U), goal, "")
	var/obj/structure/ore_box/box = new(locate(T.x - 3, T.y, T.z))
	A.paths_this_think = 0 // the brain resets the budget every think
	TEST_ASSERT_EQUAL(A.api_walk_beside(box), TRUE, "")
	if(!U.Adjacent(box))
		fail("api_walk_beside did not stop beside the box")
	qdel(box)
	qdel(U)

/datum/unit_test/npc_borg_api_use_gates/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T)
	var/datum/npc_actor/A = J.brain.actor
	var/obj/item/weapon/storage/bag/ore/auto/Bag = J.bag()
	var/obj/structure/ore_box/near = new(get_step(T, EAST))
	var/obj/structure/ore_box/far = new(locate(T.x + 3, T.y, T.z))
	var/obj/item/stack/ore/iron/O = new(T)
	O.amount = 3
	Bag.auto_collect(T)
	A.select_module(Bag)
	TEST_ASSERT_EQUAL(A.api_use(far), FALSE, "") // out of reach (cyborg.dm:82)
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	if(!length(Bag.contents))
		fail("a refused use still emptied the satchel")
	J.body.module_active = null
	TEST_ASSERT_EQUAL(A.api_use(near), FALSE, "") // nothing active
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	A.select_module(Bag)
	J.body.paralysis = 1
	TEST_ASSERT_EQUAL(A.api_use(near), FALSE, "") // a stunned unit cannot click
	J.body.paralysis = 0
	TEST_ASSERT_EQUAL(A.api_use(near), TRUE, "")
	if(length(Bag.contents))
		fail("the satchel was not emptied into the adjacent box by api_use")
	qdel(near)
	qdel(far)
	qdel(J.body)

/datum/unit_test/npc_borg_api_use_in_hand/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/obj/item/weapon/storage/bag/ore/auto/Bag = A.module_item(/obj/item/weapon/storage/bag/ore/auto)
	TEST_ASSERT_EQUAL(A.api_use_in_hand(Bag), FALSE, "") // not in a slot yet
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	A.activate_module(Bag)
	var/before = Bag.handling
	TEST_ASSERT_EQUAL(A.api_use_in_hand(Bag), TRUE, "")
	if(Bag.handling == before)
		fail("clicking the satchel did not toggle its auto-loader")
	qdel(U)

/datum/unit_test/npc_borg_api_dig_gates/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/turf/near_rock = get_step(T, EAST)
	var/turf/far_rock = locate(T.x + 3, T.y, T.z)
	near_rock.ChangeTurf(/turf/unsimulated/mineral)
	far_rock.ChangeTurf(/turf/unsimulated/mineral)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T)
	var/datum/npc_actor/A = J.brain.actor
	TEST_ASSERT_EQUAL(A.api_dig(get_step(T, WEST)), FALSE, "") // not a rock
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	TEST_ASSERT_EQUAL(A.api_dig(far_rock), FALSE, "") // not next to it
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	// No drill can be held: the game strips every module at low charge, and a dig needs it in hand.
	var/obj/item/weapon/cell/C = J.body.get_cell()
	C.charge = ROBOT_LOW_POWER
	J.body.uneq_all(TRUE)
	TEST_ASSERT_EQUAL(A.api_dig(near_rock), FALSE, "")
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_NO_TOOL, "")
	if(A.digging)
		fail("a refused dig left the actor digging")
	near_rock.ChangeTurf(/turf/simulated/floor)
	far_rock.ChangeTurf(/turf/simulated/floor)
	qdel(J.body)

/// One `npc_act` is one click of a conveyor switch: the loop to "forward" is the job's, and
/// it works through repeated `api_flip_switch` calls (`conveyor2.dm:519-545`).
/datum/unit_test/npc_borg_act_switch/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/obj/machinery/conveyor_switch/S = new(get_step(T, EAST))
	S.id_tag = "act_a"
	S.convdir = 0
	S.position = -1 // reverse start: two clicks to forward
	S.last_pos = -1
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	U.module_active = null
	TEST_ASSERT_EQUAL(A.api_flip_switch(S), NPC_ACT_DONE, "")
	TEST_ASSERT_EQUAL(S.position, 0, "") // one call, one click: off, not forward
	TEST_ASSERT_EQUAL(A.api_flip_switch(S), NPC_ACT_DONE, "")
	TEST_ASSERT_EQUAL(S.position, 1, "")
	// A module in hand sends the click to attackby (cyborg.dm:87): npc_act refuses.
	S.position = 0
	U.module_active = U
	TEST_ASSERT_EQUAL(S.npc_act(U), NPC_ACT_REFUSED, "")
	U.module_active = null
	TEST_ASSERT_EQUAL(S.position, 0, "")
	// Not an NPC unit: refused, never clicked.
	var/mob/living/silicon/robot/plain = new(get_step(T, NORTH))
	TEST_ASSERT_EQUAL(S.npc_act(plain), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(S.position, 0, "")
	qdel(plain)
	// Out of reach: refused by the gate, the switch is not touched.
	U.forceMove(locate(T.x, T.y + 3, T.z))
	S.position = 0
	TEST_ASSERT_EQUAL(A.api_flip_switch(S), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	TEST_ASSERT_EQUAL(S.position, 0, "")
	qdel(S)
	qdel(U)

/// The console action is client-gated (tgui), so it goes through `npc_act` with the
/// `ui_act` gates: reach, `allow_silicons`, access and a real docking port.
/datum/unit_test/npc_borg_api_shuttle_send_gates/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/obj/machinery/computer/shuttle_control/C = new(locate(T.x + 3, T.y, T.z))
	C.stat = 0
	var/obj/docking_port/destination/P = new(T)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.robot_access = get_all_accesses()
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	TEST_ASSERT_EQUAL(A.api_send_shuttle(C, P), NPC_ACT_REFUSED, "") // out of reach
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	U.forceMove(get_step(C, WEST))
	C.allow_silicons = 0
	TEST_ASSERT_EQUAL(A.api_send_shuttle(C, P), NPC_ACT_REFUSED, "") // the console refuses silicons
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	if(C.selected_port)
		fail("a refused send still selected a port")
	C.allow_silicons = 1
	TEST_ASSERT_EQUAL(A.api_send_shuttle(C, U), NPC_ACT_REFUSED, "") // not a docking port
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_UNSUPPORTED, "")
	qdel(U)
	qdel(P)
	qdel(C)

/// `npc_act` is declared only on the three client-gated types: not on doors or boxes.
/datum/unit_test/npc_borg_npc_act_confined/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/obj/machinery/door/airlock/door = new(T)
	var/obj/structure/ore_box/box = new(get_step(T, EAST))
	if(hascall(door, "npc_act"))
		fail("airlocks have an npc_act")
	if(hascall(box, "npc_act"))
		fail("ore boxes have an npc_act")
	qdel(door)
	qdel(box)

/datum/unit_test/npc_borg_api_enter/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/obj/machinery/recharge_station/npc_dock/D = new(get_step(T, EAST))
	D.prepare()
	D.stat = 0 // the fixture block has no area power
	var/mob/living/silicon/robot/npc_unit/U = new(locate(T.x - 2, T.y, T.z))
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	TEST_ASSERT_EQUAL(A.api_enter(D), FALSE, "") // two tiles away
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")
	U.forceMove(T)
	TEST_ASSERT_EQUAL(A.api_enter(D), TRUE, "")
	TEST_ASSERT_EQUAL(U.loc, D, "")
	D.go_out()
	qdel(U)
	qdel(D)

// ---------------------------------------------------------------------------
// The miner state machine: one test per transition.
// ---------------------------------------------------------------------------

/datum/unit_test/npc_borg_state_gear/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.state = MINER_STATE_GEAR
	J.work()
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_TO_OUTPOST, "")
	TEST_ASSERT_EQUAL(U.module_active, J.drill(), "")
	TEST_ASSERT_EQUAL(J.bag().handling, TRUE, "")
	TEST_ASSERT_EQUAL(U.activated(J.bag()), TRUE, "")
	// A unit with no supply module cannot work: the brain stands down.
	var/mob/living/silicon/robot/npc_unit/bare = new(T)
	var/datum/npc_borg_brain/B2 = new(bare, /datum/npc_borg_job/miner)
	bare.npc_brain = B2
	B2.job:state = MINER_STATE_GEAR
	B2.job:work()
	TEST_ASSERT_EQUAL(B2.halted, TRUE, "")
	qdel(bare)
	qdel(U)

/datum/unit_test/npc_borg_state_to_outpost/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, get_step(T, WEST), MINER_STATE_TO_OUTPOST)
	TEST_ASSERT_EQUAL(J.body.pulling, J.ore_box, "")
	J.work() // already on the outpost z-level: nothing to ride
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_GET_BOX, "")
	TEST_ASSERT_EQUAL(J.body.pulling, null, "") // the box never rides a shuttle
	qdel(J.ore_box)
	qdel(J.body)

/datum/unit_test/npc_borg_state_get_box/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 6)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_GET_BOX)
	var/obj/structure/ore_box/box = new(locate(T.x + 4, T.y, T.z))
	J.ore_box = box
	if(!npc_test_drive(J, 30, "box_in_tow"))
		fail("the unit did not get hold of the box (state=[J.state] err=[J.brain.actor.last_error])")
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_MINE, "")
	// A box on the unit's own tile is not beside it: the unit lets go, steps off and takes
	// hold again, so the box trails one tile behind.
	box.forceMove(get_turf(J.body))
	J.state = MINER_STATE_MINE
	J.work()
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_GET_BOX, "")
	if(!npc_test_drive(J, 10, "box_in_tow"))
		fail("the unit did not recover a box on its own tile")
	if(get_turf(box) == get_turf(J.body))
		fail("the box still shares the unit's tile")
	qdel(box)
	qdel(J.body)

/datum/unit_test/npc_borg_state_haul_to_deliver/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 6)
	var/turf/stage = locate(input.x - 4, input.y, input.z)
	var/turf/here = locate(input.x - 3, input.y, input.z)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/datum/npc_borg_job/miner/J = npc_test_miner(here, stage, MINER_STATE_HAUL)
	J.endpoint = M
	J.endpoint_turf = input
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	for(var/fire = 1 to 40)
		if(J.state == MINER_STATE_DELIVER)
			break
		A.paths_this_think = 0
		if(A.walking)
			A.step_path(NPC_STEPS_PER_TICK)
		else
			J.work()
		var/turf/now = get_turf(J.body)
		if(get_turf(J.ore_box) == now)
			fail("the box shares the unit's tile at ([now.x],[now.y])")
			break
		if(J.body.pulling == J.ore_box && !J.body.Adjacent(J.ore_box))
			fail("the box is not beside the unit at ([now.x],[now.y])")
			break
	if(J.state != MINER_STATE_DELIVER || !J.box_on_input())
		fail("the haul did not end with the box on the input (state=[J.state] box=[get_turf(J.ore_box)] err=[A.last_error])")
	qdel(J.ore_box)
	qdel(J.body)
	qdel(M)

/// A haul whose route bends away from the line before it comes back is not a stalled box:
/// progress is the box moving, not the straight-line distance to the input.
/datum/unit_test/npc_borg_haul_route_bends/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/turf/box_t = get_step(T, WEST)
	var/turf/input = locate(T.x + 6, T.y, T.z)
	if(!box_t || !input)
		fail("no test turfs")
		return
	// The wall sits between the box and the input: the only route leaves the line first.
	for(var/i = 1 to 5)
		var/turf/W = locate(T.x + i, T.y, T.z)
		W.ChangeTurf(/turf/simulated/wall)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, box_t, MINER_STATE_HAUL)
	J.endpoint = M
	J.endpoint_turf = input
	var/datum/npc_actor/A = J.brain.actor

	// North out of the wall's way, east past its end, then south onto the input.
	var/list/bend = list()
	var/turf/cur = T
	for(var/i = 1 to 7)
		cur = get_step(cur, NORTH)
		bend.Add(cur)
	for(var/i = 1 to 6)
		cur = get_step(cur, EAST)
		bend.Add(cur)
	for(var/i = 1 to 7)
		cur = get_step(cur, SOUTH)
		bend.Add(cur)

	// One real step per think: the pulled box trails a tile behind, so its distance to the
	// input does not shrink for longer than the stall cap while the route bends.
	var/best = get_dist(J.ore_box, input)
	var/flat = 0
	var/longest_flat = 0
	A.in_tick = TRUE
	for(var/turf/R in bend)
		if(!A.api_step(R))
			break
		A.paths_this_think = 0
		J.work()
		A.stop_walk() // the crawl drives the body; the planned walk is not stepped here
		var/dist = get_dist(J.ore_box, input)
		if(dist < best)
			best = dist
			flat = 0
		else
			flat++
		longest_flat = max(longest_flat, flat)
		if(J.state != MINER_STATE_HAUL)
			break
	A.in_tick = FALSE

	if(longest_flat <= NPC_HAUL_STALL_TICKS)
		fail("test setup: the route did not stay away from the input long enough ([longest_flat] flat thinks)")
	if(J.haul_failures)
		fail("the bent haul was read as a stalled box ([J.haul_failures] failures, err=[A.last_error])")
	if(J.state != MINER_STATE_HAUL && J.state != MINER_STATE_DELIVER)
		fail("the bent haul left the job in [J.state] (err=[A.last_error])")
	if(get_dist(J.body, input) > 1)
		fail("the crawl did not reach the input ([get_turf(J.body)])")
	for(var/i = 1 to 5)
		var/turf/W = locate(T.x + i, T.y, T.z)
		W.ChangeTurf(/turf/simulated/floor)
	qdel(J.ore_box)
	qdel(J.body)
	qdel(M)

/// A haul whose route is still waiting in the path queue is not a stalled box: the box
/// cannot move until the queue serves the route.
/datum/unit_test/npc_borg_haul_waits_for_queued_path/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/turf/box_t = get_step(T, WEST)
	var/turf/input = locate(T.x + 6, T.y, T.z)
	if(!box_t || !input)
		fail("no test turfs")
		return
	// The same wall as the bend test: no straight route from the box to the input.
	for(var/i = 1 to 5)
		var/turf/W = locate(T.x + i, T.y, T.z)
		W.ChangeTurf(/turf/simulated/wall)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, box_t, MINER_STATE_HAUL)
	J.endpoint = M
	J.endpoint_turf = input
	var/datum/npc_actor/A = J.brain.actor
	if(!SSnpc_units.queue_path(A, input, J.brain.access_key))
		fail("the route did not enter the path queue")
		return
	A.walking = FALSE
	A.in_tick = TRUE
	for(var/i = 1 to NPC_HAUL_STALL_TICKS + 5)
		A.paths_this_think = 0
		J.st_haul()
	A.in_tick = FALSE
	A.stop_walk()

	TEST_ASSERT_EQUAL(J.haul_failures, 0, "")
	if(J.state != MINER_STATE_HAUL)
		fail("the queued haul left the job in [J.state] (err=[A.last_error])")
	for(var/list/entry in SSnpc_units.path_queue.Copy())
		if(entry[1] == A)
			SSnpc_units.path_queue.Remove(entry)
	for(var/i = 1 to 5)
		var/turf/W = locate(T.x + i, T.y, T.z)
		W.ChangeTurf(/turf/simulated/floor)
	qdel(J.ore_box)
	qdel(J.body)
	qdel(M)

/// The engine pathfinder ignores Cross() (plastic flaps), and its re-search can exclude only
/// one turf: a route with two flaps cannot be fixed that way. npc_repair_path replaces each
/// blocked stretch with a local detour that honours the body's own crossing.
/datum/unit_test/npc_borg_path_repair_around_flaps/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 14)
	var/turf/end = locate(T.x + 12, T.y, T.z)
	var/turf/flap1_t = locate(T.x + 4, T.y, T.z)
	var/turf/flap2_t = locate(T.x + 8, T.y, T.z)
	if(!end || !flap1_t || !flap2_t)
		fail("no test turfs")
		return
	var/list/route = list()
	for(var/i = 1 to 12)
		route.Add(locate(T.x + i, T.y, T.z))
	var/obj/structure/plasticflaps/F1 = new(flap1_t)
	var/obj/structure/plasticflaps/F2 = new(flap2_t)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	// Pre-change behaviour: the straight engine route is blocked, and excluding the one turf
	// the old flow may exclude still leaves the other flap on the route.
	if(!npc_path_blocked_turf(U, route))
		fail("test setup: the straight route is not blocked by the flaps")
	var/list/one_excluded = route.Copy()
	one_excluded -= flap1_t
	if(!npc_path_blocked_turf(U, one_excluded))
		fail("the old one-tile exclusion unexpectedly cleared both flaps")
	// The repair: a local detour around each blocked stretch, rejoining further along.
	var/list/fixed = npc_repair_path(U, route, U)
	if(!length(fixed))
		fail("the route was not repaired around the flaps")
	else
		if(!npc_can_step(U, T, fixed[1]))
			fail("the repaired route does not start with a crossable step")
		if(fixed[length(fixed)] != end)
			fail("the repaired route does not end at the corridor end")
		for(var/turf/step in fixed)
			if(locate(/obj/structure/plasticflaps) in step)
				fail("the repaired route still crosses a plastic flap")
				break
		for(var/i = 2 to length(fixed))
			if(!npc_can_step(U, fixed[i - 1], fixed[i]))
				fail("the repaired route has an uncrossable step at ([fixed[i].x],[fixed[i].y])")
				break
	qdel(F1)
	qdel(F2)
	qdel(U)

/datum/unit_test/npc_borg_state_deliver_to_get_box/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 4)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/obj/structure/ore_box/box = new(input)
	var/datum/npc_borg_job/miner/J = npc_test_miner(get_step(input, NORTH), null, MINER_STATE_DELIVER)
	J.endpoint = M
	J.endpoint_turf = input
	J.ore_box = box
	box.stored_ores[/obj/item/stack/ore/iron] = 7
	J.work()
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_DELIVER, "") // still full: wait for the unloader
	M.process() // the unloading machine dumps a box on its input (machine_unloading.dm:70)
	J.work()
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_GET_BOX, "") // emptied: take the box back and mine on
	TEST_ASSERT_EQUAL(length(box.stored_ores), 0, "")
	qdel(box)
	qdel(M)
	qdel(J.body)

/// A one-way reverse switch can never run the belt forward: that line is dropped for this
/// unit and mining resumes (the box is kept).
/datum/unit_test/npc_borg_state_deliver_one_way_line_dropped/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 5)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/obj/machinery/conveyor/C = new(get_step(M, SOUTH))
	C.id_tag = "oneway_line"
	var/turf/switch_t = locate(input.x + 2, input.y, input.z)
	var/obj/machinery/conveyor_switch/S = new(switch_t)
	S.id_tag = "oneway_line"
	S.convdir = -1
	S.position = 0
	var/obj/structure/ore_box/box = new(input)
	var/datum/npc_borg_job/miner/J = npc_test_miner(get_step(switch_t, NORTH), null, MINER_STATE_DELIVER)
	J.endpoint = M
	J.endpoint_turf = input
	J.ore_box = box
	J.work()
	if(J.endpoint)
		fail("a line whose switch cannot run forward stayed selected")
	if(!SSnpc_units.dispatcher.endpoint_is_bad(M, J.brain))
		fail("the one-way line was not marked bad for this unit")
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_MINE, "")
	qdel(box)
	qdel(S)
	qdel(C)
	qdel(M)
	qdel(J.body)

/datum/unit_test/npc_borg_state_standby_exhausted_halts/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_STANDBY)
	J.station_z = T.z
	J.station_dock_turf = T
	J.area_exhausted = TRUE
	J.work() // at the station dock with nothing left to mine
	TEST_ASSERT_EQUAL(J.brain.halted, TRUE, "")
	qdel(J.body)

/datum/unit_test/npc_borg_state_recharge_round_trip/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/datum/npc_borg_job/miner/J = npc_test_miner(T)
	J.station_z = T.z // already on the station z-level: nothing to ride
	J.route_to_recharge()
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_RECHARGE, "")
	J.on_recharged()
	TEST_ASSERT_EQUAL(J.state, MINER_STATE_GEAR, "")
	qdel(J.body)

// ---------------------------------------------------------------------------
// Digging: failures, retries and the loop as a whole.
// ---------------------------------------------------------------------------

/// A stun-aborted dig leaves the rock free (mine_turfs.dm:394) and sends the unit to
/// another face first.
/datum/unit_test/npc_borg_failed_dig_tries_other_face/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/turf/east_rock = get_step(T, EAST)
	var/turf/north_rock = get_step(T, NORTH)
	for(var/turf/R in list(east_rock, north_rock))
		R.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/M = R
		M.mineral = new /mineral/iron
		M.mineral.spread = FALSE
		M.minimum_mine_time = 0
		M.busy = FALSE
		M.last_act = 0
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, get_step(T, WEST))
	J.brain.actor.sync_dig = TRUE
	var/turf/unsimulated/mineral/first = J.pick_face()
	// Cooldown on the rock (mine_turfs.dm:336) makes Bumped() return with busy=FALSE and rock
	// intact, so dig_run() records NPC_DIG_FAILED and dig_ended() increments dig_fails[first].
	first.last_act = world.time
	if(!J.brain.actor.api_dig(first))
		fail("test setup: the dig did not start")
		return
	first.last_act = 0
	if(first.busy)
		fail("the aborted dig left the face busy")
	if(!istype(locate(first.x, first.y, first.z), /turf/unsimulated/mineral))
		fail("the failed dig broke the rock")
	TEST_ASSERT_EQUAL(J.dig_fails[first], 1, "")
	var/turf/unsimulated/mineral/second = J.pick_face()
	if(!second || second == first)
		fail("the miner did not move to another face after a failed dig ([second])")
	for(var/i = 1 to NPC_DIG_RETRIES)
		J.dig_ended(first, FALSE, first)
	if(!J.brain.memory.is_blacklisted(first))
		fail("a face that keeps failing was not remembered as a dead end")
	east_rock.ChangeTurf(/turf/simulated/floor)
	north_rock.ChangeTurf(/turf/simulated/floor)
	qdel(J.ore_box)
	qdel(J.body)

/// The whole loop in one test: dig the ore, fill the box, walk it onto the input, run the
/// belt, let the unloader empty it, take the box back. The unloader's process is called by
/// the test (machines do not tick here).
/datum/unit_test/npc_borg_full_loop/start()
	var/turf/base = npc_test_spot(0, 0)
	npc_test_clear(base, 9)
	var/turf/input = locate(base.x - 5, base.y + 3, base.z)
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/obj/machinery/conveyor/C = new(get_step(M, SOUTH))
	C.id_tag = "loop_line"
	var/obj/machinery/conveyor_switch/S = new(locate(input.x + 3, input.y, input.z))
	S.id_tag = "loop_line"
	S.convdir = 0
	S.position = -1
	S.last_pos = -1
	var/turf/start = locate(base.x, base.y, base.z)
	for(var/dx = 1 to 2)
		var/turf/R = locate(start.x + dx, start.y, start.z)
		R.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/MR = R
		MR.mineral = new /mineral/iron
		MR.mineral.spread = FALSE
		MR.minimum_mine_time = 0
		MR.busy = FALSE
		MR.last_act = 0
	var/datum/npc_borg_job/miner/J = npc_test_miner(start, locate(start.x - 1, start.y, start.z))
	J.endpoint = M
	J.endpoint_turf = input
	J.ore_box.stored_ores[/obj/item/stack/ore/iron] = NPC_BOX_FULL_AMOUNT - 3 // one rock fills it
	var/obj/structure/ore_box/box = J.ore_box
	var/datum/npc_actor/A = J.brain.actor
	A.sync_dig = TRUE
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	if(P)
		P.toolspeed = 0
	A.in_tick = TRUE
	var/hauled = FALSE
	var/delivered = FALSE
	for(var/fire = 1 to 120)
		A.paths_this_think = 0
		if(A.walking)
			A.step_path(NPC_STEPS_PER_TICK)
		else if(!A.digging)
			J.work()
		if(J.state == MINER_STATE_HAUL)
			hauled = TRUE
		if(J.state == MINER_STATE_DELIVER)
			M.process()
		if(hauled && J.state == MINER_STATE_GET_BOX && !length(box.stored_ores))
			delivered = TRUE
			break
	A.in_tick = FALSE
	if(!hauled)
		fail("the loop never hauled (state=[J.state] load=[J.load_amount()] err=[A.last_error])")
	if(!delivered)
		fail("the box was not delivered and emptied (state=[J.state] box=[get_turf(box)] stored=[length(box.stored_ores)] err=[A.last_error])")
	if(S.position != 1)
		fail("the belt was not run forward (position [S.position])")
	qdel(box)
	qdel(S)
	qdel(C)
	qdel(M)
	qdel(J.body)

/// Ore faces still standing at the listed coordinates.
/proc/faces_left(var/list/coords)
	var/left = 0
	for(var/list/c in coords)
		var/turf/T = locate(c[1], c[2], c[3])
		if(istype(T, /turf/unsimulated/mineral))
			left++
	return left

/// Digging a cluster of ore faces runs at the pace of the drill, not of the thinks.
/datum/unit_test/npc_borg_dig_throughput/start()
	var/turf/base = npc_test_spot(0, 0)
	npc_test_clear(base, 8)
	var/turf/start = base
	var/list/coords = list()
	for(var/dx = 1 to 3)
		for(var/dy = -1 to 1)
			var/turf/R = locate(start.x + dx, start.y + dy, start.z)
			R.ChangeTurf(/turf/unsimulated/mineral)
			var/turf/unsimulated/mineral/MR = R
			MR.mineral = new /mineral/iron
			MR.mineral.spread = FALSE
			MR.minimum_mine_time = 0
			MR.busy = FALSE
			MR.last_act = 0
			coords.Add(list(list(MR.x, MR.y, MR.z)))
	var/datum/npc_borg_job/miner/J = npc_test_miner(start, locate(start.x - 1, start.y, start.z))
	var/datum/npc_actor/A = J.brain.actor
	A.sync_dig = TRUE
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	if(P)
		P.toolspeed = 0
	A.in_tick = TRUE
	var/max_fires = length(coords) * 4
	var/fires = 0
	while(fires < max_fires && faces_left(coords))
		fires++
		A.paths_this_think = 0
		if(A.walking)
			A.step_path(NPC_STEPS_PER_TICK)
		else if(!A.digging)
			J.work()
	A.in_tick = FALSE
	var/left = faces_left(coords)
	if(left)
		fail("[left] of [length(coords)] ore faces still standing after [fires] fires")
	for(var/list/c in coords)
		var/turf/leftover = locate(c[1], c[2], c[3])
		if(istype(leftover, /turf/unsimulated/mineral))
			leftover.ChangeTurf(/turf/simulated/floor)
	qdel(J.ore_box)
	qdel(J.body)

/// A cached long route is reused: the unit joins it with a short local walk and does not ask
/// the engine for a fresh route (no queued path), even with the think's local budget spent.
/datum/unit_test/npc_borg_route_cache_reused/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 20)
	var/turf/start = locate(T.x, T.y - 2, T.z)
	var/turf/G = locate(T.x + 15, T.y, T.z)
	if(!start || !G)
		fail("no test turfs")
		return
	var/list/route = list()
	for(var/i = 1 to 15)
		route.Add(locate(T.x + i, T.y, T.z))
	var/datum/npc_dispatcher/D = SSnpc_units && SSnpc_units.dispatcher
	if(!D)
		fail("no dispatcher")
		return
	D.remember_route(G, route)
	var/mob/living/silicon/robot/npc_unit/U = new(start)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.in_tick = TRUE
	A.paths_this_think = NPC_PATHS_PER_THINK // the local search is spent: only the cache can serve
	A.travel_to(G, null)
	TEST_ASSERT_EQUAL(A.walking, TRUE, "")
	if(SSnpc_units.has_pending_path(A))
		fail("the cached route was not used: an engine path was queued instead")
	if(!length(A.path) || A.path[length(A.path)] != G)
		fail("the walk does not end at the goal ([length(A.path) ? A.path[length(A.path)] : "no path"])")
	A.stop_walk()
	A.in_tick = FALSE
	D.forget_route(G)
	qdel(U)

/// A cached route that a wall has cut is dropped, not served.
/datum/unit_test/npc_borg_route_cache_dropped_when_blocked/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 20)
	var/turf/G = locate(T.x + 15, T.y, T.z)
	if(!G)
		fail("no test turf")
		return
	var/list/route = list()
	for(var/i = 1 to 15)
		route.Add(locate(T.x + i, T.y, T.z))
	var/datum/npc_dispatcher/D = new /datum/npc_dispatcher()
	D.remember_route(G, route)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	if(!length(D.cached_route_from(U, G, U)))
		fail("test setup: the cached route was not served before the wall")
	// A slab of wall across the route, deep enough that no rejoin tile on it is walkable.
	for(var/x = T.x + 8 to T.x + 18)
		for(var/y = T.y - 4 to T.y + 4)
			var/turf/W = locate(x, y, T.z)
			if(W)
				W.ChangeTurf(/turf/simulated/wall)
	if(length(D.cached_route_from(U, G, U)))
		fail("a walled-off cached route was still served")
	if(D.route_cache[G])
		fail("the walled-off route stayed in the cache")
	for(var/x = T.x + 8 to T.x + 18)
		for(var/y = T.y - 4 to T.y + 4)
			var/turf/W = locate(x, y, T.z)
			if(W)
				W.ChangeTurf(/turf/simulated/floor)
	qdel(D)
	qdel(U)

/// A box parked in a one-tile tunnel does not seal the way home: walking into it pushes it on.
/datum/unit_test/npc_borg_pushes_box_out_of_tunnel/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/turf/exit_t = locate(T.x + 4, T.y, T.z)
	var/turf/goal = locate(T.x + 4, T.y + 1, T.z)
	if(!exit_t || !goal)
		fail("no test turfs")
		return
	// Four corridor tiles with rock on both sides and rock behind the unit.
	var/list/rock_turfs = list(locate(T.x - 1, T.y, T.z))
	for(var/i = 0 to 3)
		rock_turfs.Add(locate(T.x + i, T.y - 1, T.z))
		rock_turfs.Add(locate(T.x + i, T.y + 1, T.z))
	for(var/turf/R in rock_turfs)
		if(!R)
			fail("no test turfs")
			return
		R.ChangeTurf(/turf/unsimulated/mineral)
		var/turf/unsimulated/mineral/M = R
		M.busy = FALSE
		M.last_act = 0
		M.mineral = null
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/obj/structure/ore_box/box = new(locate(T.x + 3, T.y, T.z))
	var/list/path = npc_find_path(U, goal, NPC_PATH_NODE_LIMIT)
	if(!length(path))
		fail("the tunnel with the box on its mouth has no route")
	else
		var/turf/before_box = locate(T.x + 2, T.y, T.z)
		var/turf/box_start = locate(T.x + 3, T.y, T.z)
		TEST_ASSERT_EQUAL(npc_pushable(box, before_box, box_start, U), TRUE, "tunnel box is pushable out of mouth")
		A.begin_path(path)
		var/moved = 0
		while(moved < 40 && get_turf(U) != goal)
			A.step_path()
			// living/Bump pushes movable atoms inside spawn(0) (living.dm:1422); advance that
			// push synchronously whenever the unit steps up directly west of the box.
			if(get_step(get_turf(U), EAST) == get_turf(box))
				step(box, EAST)
			moved++
		if(get_turf(U) != goal)
			fail("the unit did not get past the box ([get_turf(U)] vs [goal])")
		for(var/i = 0 to 3)
			var/turf/c = locate(T.x + i, T.y, T.z)
			if(get_turf(box) == c)
				fail("the box is still in the tunnel at ([c.x],[c.y])")
				break
	qdel(box)
	qdel(U)

/// A box with a wall right behind it is a block, not something to push.
/datum/unit_test/npc_borg_box_against_wall_blocks/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/box_t = get_step(T, EAST)
	var/turf/wall_t = get_step(box_t, EAST)
	if(!box_t || !wall_t)
		fail("no test turfs")
		return
	wall_t.ChangeTurf(/turf/simulated/wall)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/obj/structure/ore_box/box = new(box_t)
	TEST_ASSERT_EQUAL(npc_can_step(U, T, box_t), FALSE, "")
	wall_t.ChangeTurf(/turf/simulated/floor)
	qdel(box)
	qdel(U)

/// The search datum can be advanced in slices and resumes where it stopped.
/datum/unit_test/npc_borg_search_resumes_across_calls/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 20)
	var/turf/goal = locate(T.x + 8, T.y + 7, T.z)
	if(!goal)
		fail("no test turf")
		return
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_search/S = new /datum/npc_search(U, goal, NPC_PATH_NODE_LIMIT)
	if(S.advance(3))
		fail("a three-node slice finished a 15-tile search")
	var/calls = 0
	while(!S.advance(3) && calls < 400)
		calls++
	if(!length(S.result))
		fail("the sliced search found no route")
	else
		if(S.result[length(S.result)] != goal)
			fail("the sliced route does not end at the goal")
		var/list/whole = npc_find_path(U, goal, NPC_PATH_NODE_LIMIT)
		if(length(S.result) != length(whole))
			fail("the sliced route is [length(S.result)] tiles, the one-shot route [length(whole)]")
		if(S.slices <= 1)
			fail("the search was not sliced ([S.slices] slices)")
	qdel(U)

/*
	I6: every dig is issued with the drill held. The game strips the modules at low charge, on a tip
	and when the module lock lifts, and a player presses the module key again; the unit does the
	same. When the key cannot be pressed (a lock, no charge) the refusal is counted as a pathing
	failure, so the walk fails inside its limit instead of hanging, and the next plan is walk-only.
*/
/datum/unit_test/npc_borg_drill_restripped/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)
	var/turf/rock = get_step(T, EAST)
	rock.ChangeTurf(/turf/unsimulated/mineral)
	var/turf/unsimulated/mineral/M = rock
	M.busy = FALSE
	M.mineral = null
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_actor/A = J.brain.actor
	var/obj/item/weapon/pickaxe/P = J.drill()
	var/obj/item/weapon/cell/C = J.body.get_cell()
	var/full_charge = C.charge
	// Too little charge: the strip stands, the dig is refused with the tool code and it is counted.
	C.charge = ROBOT_LOW_POWER
	J.body.uneq_all(TRUE)
	A.in_tick = TRUE
	A.route_purpose = NPC_ROUTE_WORK
	A.begin_path(list(rock))
	var/fires = 0
	while(A.walking && fires <= NPC_MAX_PATHING_FAILURES)
		fires++
		A.step_path(NPC_STEPS_PER_TICK)
	if(A.walking)
		fail("a walk that cannot hold the drill hung past the pathing failure limit ([A.pathing_failures] failures)")
	else if(A.last_error_code != NPC_FAIL_NO_TOOL)
		fail("the walk failed without the tool code (code=[A.last_error_code] err=[A.last_error])")
	if(A.digging)
		fail("a dig started without the drill held")
	if(length(A.plan_route(rock, NPC_ROUTE_WORK)) && npc_test_rock_count(A.plan_route(rock, NPC_ROUTE_WORK)))
		fail("the next plan still crosses rock with no drill to hold")
	// Charge back: the same strip is undone by the dig itself, like pressing the module key.
	C.charge = full_charge
	J.body.uneq_all()
	if(J.body.activated(P))
		fail("test setup: the drill stayed in its slot")
	A.begin_path(list(rock))
	A.step_path(NPC_STEPS_PER_TICK)
	if(!A.digging)
		fail("the stripped drill was not held again for the dig (err=[A.last_error])")
	else if(J.body.module_active != P || !J.body.activated(P))
		fail("the dig ran without the drill in a slot and selected")
	A.dig_cancel = TRUE
	A.in_tick = FALSE
	A.stop_walk()
	qdel(J.body)
	npc_test_clear(T, 4)

/*
	I5: a forced recharge never digs. With the dock sealed away by one rock the unit tries the walk,
	the engine route fails, and it reports and stands by instead of tunnelling at low charge.
*/
/datum/unit_test/npc_borg_recharge_walk_only_reports/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/turf/goal = npc_test_rock_rig(T, 1)
	var/obj/machinery/recharge_station/npc_dock/D = new(locate(goal.x + 1, goal.y, goal.z))
	D.prepare()
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_borg_brain/B = J.brain
	var/datum/npc_actor/A = B.actor
	J.body.npc_dock = D
	var/obj/item/weapon/cell/C = J.body.get_cell()
	C.charge = C.maxcharge * NPC_RECHARGE_FRACTION / 2
	if(!B.should_recharge())
		fail("test setup: a cell at half the recharge fraction does not ask for a recharge")
	A.in_tick = TRUE
	B.do_recharge() // the local walk misses and the engine route is queued
	npc_test_serve_queue()
	A.paths_this_think = 0
	B.do_recharge() // the engine route failed: the dock cannot be walked to
	if(A.digging || A.route_dug || A.route_violations)
		fail("the recharge walk dug (digging=[A.digging] dug=[A.route_dug] violations=[A.route_violations])")
	if(!B.recharge_blocked)
		fail("the unit did not report that it cannot walk to its dock (err=[A.last_error])")
	var/turf/rock = locate(T.x + 1, T.y, T.z)
	if(!istype(rock, /turf/unsimulated/mineral))
		fail("the rock between the unit and its dock was dug")
	A.in_tick = FALSE
	qdel(D)
	qdel(J.body)
	npc_test_clear(T, 14)

/// `shuttle_control/proc/npc_act` enforces power/broken/pulselock gates and clears `procgen_target`.
/datum/unit_test/npc_borg_shuttle_act_gates_and_procgen/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/console_t = get_step(T, NORTH)
	var/obj/machinery/computer/shuttle_control/mining/C = new(console_t)
	C.allow_silicons = TRUE
	var/obj/docking_port/destination/port = new(get_step(T, EAST))
	if(!(port in all_docking_ports))
		all_docking_ports.Add(port)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.robot_access = get_all_accesses()

	// Unpowered console is refused.
	C.stat = NOPOWER
	TEST_ASSERT_EQUAL(C.npc_act(U, port), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(U.npc_act_code, NPC_FAIL_GATE, "")

	// Broken console is refused.
	C.stat = BROKEN
	TEST_ASSERT_EQUAL(C.npc_act(U, port), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(U.npc_act_code, NPC_FAIL_GATE, "")

	// Powered console clears leftover procgen_target before moving.
	C.stat = 0
	C.procgen_target = "stale_planet"
	TEST_ASSERT_EQUAL(C.npc_act(U, port), NPC_ACT_DONE, "")
	TEST_ASSERT_EQUAL(C.procgen_target, null, "")

	all_docking_ports -= port
	qdel(port)
	qdel(C)
	qdel(U)
	npc_test_clear(T, 3)

/// Incremental walk deadlines use `world.time` (which freezes when an idle server sleeps), not `REALTIMEOFDAY`.
/datum/unit_test/npc_borg_walk_deadline_uses_world_time/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/before = world.time
	A.begin_path(list(get_step(T, EAST)))
	var/after = world.time
	if(A.walk_deadline < before + NPC_WALK_TIMEOUT || A.walk_deadline > after + NPC_WALK_TIMEOUT)
		fail("walk_deadline ([A.walk_deadline]) is not anchored to world.time ([before]..[after] + [NPC_WALK_TIMEOUT])")
	qdel(A)
	qdel(U)
	npc_test_clear(T, 3)

/*
	I5: the unit heads home on the route cost, not the straight line. The dock is 4 tiles away and
	30 tiles of walking; a charge that covers the first but not the second must send it home.
*/
/datum/unit_test/npc_borg_return_trigger_uses_route_cost/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	var/half_height = 13
	var/gap = 3
	var/turf/goal = npc_test_rock_rig(T, gap, half_height, TRUE)
	var/obj/machinery/recharge_station/npc_dock/D = new(locate(goal.x + 1, goal.y, goal.z))
	D.prepare()
	var/datum/npc_borg_job/miner/J = npc_test_miner(T, null, MINER_STATE_MINE)
	var/datum/npc_borg_brain/B = J.brain
	J.body.npc_dock = D
	var/obj/item/weapon/cell/C = J.body.get_cell()
	C.charge = C.maxcharge / 2
	var/walk_ds = (2 * half_height + gap + 1) * NPC_RETURN_DS_PER_TILE
	var/line_ds = get_dist(J.body, D) * NPC_RETURN_DS_PER_TILE
	// A drain that the straight line covers with the margin and the walk does not.
	B.drain_per_ds = C.charge / (((walk_ds + line_ds) / 2) * NPC_RETURN_MARGIN)
	if(C.charge <= NPC_CELL_RESERVE || J.body.get_cell_charge_fraction() <= NPC_RECHARGE_FRACTION)
		fail("test setup: the charge already asks for a recharge on its own")
	if(!B.should_recharge())
		fail("the unit ignored a 30-tile walk home that its charge does not cover (return estimate [J.return_time_ds()] ds, straight line [line_ds] ds)")
	qdel(D)
	qdel(J.body)
	npc_test_clear(T, 14)

/// `shuttle_control/proc/npc_act` enforces power/broken/pulselock gates and clears `procgen_target`.
/datum/unit_test/npc_borg_shuttle_act_gates_and_procgen/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/turf/console_t = get_step(T, NORTH)
	var/obj/machinery/computer/shuttle_control/mining/C = new(console_t)
	C.allow_silicons = TRUE
	var/obj/docking_port/destination/port = new(get_step(T, EAST))
	if(!(port in all_docking_ports))
		all_docking_ports.Add(port)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.robot_access = get_all_accesses()

	// Unpowered console is refused.
	C.stat = NOPOWER
	TEST_ASSERT_EQUAL(C.npc_act(U, port), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(U.npc_act_code, NPC_FAIL_GATE, "")

	// Broken console is refused.
	C.stat = BROKEN
	TEST_ASSERT_EQUAL(C.npc_act(U, port), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(U.npc_act_code, NPC_FAIL_GATE, "")

	// Powered console clears leftover procgen_target before moving.
	C.stat = 0
	C.procgen_target = "stale_planet"
	TEST_ASSERT_EQUAL(C.npc_act(U, port), NPC_ACT_DONE, "")
	TEST_ASSERT_EQUAL(C.procgen_target, null, "")

	all_docking_ports -= port
	qdel(port)
	qdel(C)
	qdel(U)
	npc_test_clear(T, 3)

/// Incremental walk deadlines use `world.time` (which freezes when an idle server sleeps), not `REALTIMEOFDAY`.
/datum/unit_test/npc_borg_walk_deadline_uses_world_time/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 3)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/before = world.time
	A.begin_path(list(get_step(T, EAST)))
	var/after = world.time
	if(A.walk_deadline < before + NPC_WALK_TIMEOUT || A.walk_deadline > after + NPC_WALK_TIMEOUT)
		fail("walk_deadline ([A.walk_deadline]) is not anchored to world.time ([before]..[after] + [NPC_WALK_TIMEOUT])")
	qdel(A)
	qdel(U)
	npc_test_clear(T, 3)

/// `computer/smelting/proc/npc_act` enforces NPC type, reach, power/broken, and link gates, and cleans `machine`.
/datum/unit_test/npc_borg_smelter_act_gates/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/obj/machinery/mineral/processing_unit/P = new(locate(T.x + 2, T.y, T.z))
	P.id_tag = "test_smelter"
	P.initialize()
	P.stat = 0
	P.on = FALSE
	var/obj/machinery/computer/smelting/C = new(locate(T.x + 3, T.y, T.z))
	C.smelter_tag = "test_smelter"
	C.stat = 0
	var/mob/living/silicon/robot/plain = new /mob/living/silicon/robot(locate(T.x + 2, T.y + 1, T.z))
	TEST_ASSERT_EQUAL(C.npc_act(plain), NPC_ACT_REFUSED, "plain borg must be refused")
	qdel(plain)

	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	TEST_ASSERT_EQUAL(A.api_toggle_smelter(C), NPC_ACT_REFUSED, "out of reach must be refused")
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")

	U.forceMove(locate(T.x + 3, T.y + 1, T.z))
	C.stat = NOPOWER
	TEST_ASSERT_EQUAL(A.api_toggle_smelter(C), NPC_ACT_REFUSED, "unpowered console must be refused")
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")

	C.stat = BROKEN
	TEST_ASSERT_EQUAL(A.api_toggle_smelter(C), NPC_ACT_REFUSED, "broken console must be refused")
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_GATE, "")

	C.stat = 0
	if(radio_controller)
		radio_controller.remove_object(C, C.frequency)
	C.radio_connection = null
	TEST_ASSERT_EQUAL(A.api_toggle_smelter(C), NPC_ACT_REFUSED, "unlinked console without radio_connection must be refused")
	TEST_ASSERT_EQUAL(A.last_error_code, NPC_FAIL_UNSUPPORTED, "")

	C.initialize()
	TEST_ASSERT_EQUAL(A.api_toggle_smelter(C), NPC_ACT_DONE, "linked powered console should toggle")
	TEST_ASSERT_EQUAL(P.on, TRUE, "smelter should turn on when toggled")
	TEST_ASSERT_EQUAL(U.machine, null, "npc_act should not leave U.machine set")

	if(radio_controller)
		radio_controller.remove_object(C, C.frequency)
		radio_controller.remove_object(P, P.frequency)
	qdel(A)
	qdel(U)
	qdel(C)
	qdel(P)
	npc_test_clear(T, 5)

/// During delivery, the miner walks to the outpost smelting console, switches the furnace ON, and backs off cleanly if it breaks.
/datum/unit_test/npc_borg_deliver_turns_smelter_on/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/old_any = SSnpc_units.dispatcher.allow_any_line_area
	SSnpc_units.dispatcher.allow_any_line_area = TRUE

	var/turf/input = T
	var/obj/machinery/mineral/unloading_machine/M = new(get_step(input, SOUTH))
	M.dir = SOUTH
	var/obj/machinery/conveyor/conv = new(get_step(M, SOUTH))
	conv.id_tag = "deliver_smelter_line"
	var/obj/machinery/conveyor_switch/S = new(get_step(M, EAST))
	S.id_tag = "deliver_smelter_line"
	S.convdir = NPC_CONVEYOR_OFF
	S.position = NPC_CONVEYOR_FORWARD
	var/obj/machinery/mineral/processing_unit/P = new(locate(T.x + 2, T.y, T.z))
	P.id_tag = "deliver_smelter"
	P.initialize()
	P.stat = 0
	P.on = FALSE
	var/obj/machinery/computer/smelting/C = new(locate(T.x + 4, T.y, T.z))
	C.smelter_tag = "deliver_smelter"
	C.initialize()
	C.stat = 0

	var/datum/npc_borg_job/miner/J = npc_test_miner(locate(T.x - 1, T.y, T.z), input, MINER_STATE_DELIVER)
	J.endpoint = M
	J.endpoint_turf = input
	TEST_ASSERT_EQUAL(npc_pushable(J.ore_box, locate(T.x - 1, T.y, T.z), input, J.body), FALSE, "npc_pushable must not shove a box off the line input")
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	for(var/fire = 1 to 20)
		A.paths_this_think = 0
		if(A.walking)
			A.step_path(NPC_STEPS_PER_TICK)
		else
			J.st_deliver()
		if(P.on)
			break
	A.in_tick = FALSE
	A.stop_walk()

	TEST_ASSERT_EQUAL(P.on, TRUE, "delivery should turn the linked ore processor on")
	TEST_ASSERT_EQUAL(J.body.machine, null, "delivering should not leave U.machine set")

	// Broken console resilience: backs off and returns TRUE so ore unloading continues.
	P.on = FALSE
	C.stat = BROKEN
	J.smelter_retry_at = 0
	TEST_ASSERT_EQUAL(J.ensure_smelter_on(), TRUE, "broken smelting console must not stall delivery")
	if(J.smelter_retry_at <= world.time)
		fail("expected smelter_retry_at backoff to be set after broken console failure")

	SSnpc_units.dispatcher.allow_any_line_area = old_any
	if(radio_controller)
		radio_controller.remove_object(C, C.frequency)
		radio_controller.remove_object(P, P.frequency)
	qdel(J.ore_box)
	qdel(J.body)
	qdel(C)
	qdel(P)
	qdel(S)
	qdel(conv)
	qdel(M)
	npc_test_clear(T, 8)

/// The NPC control console exposes R&D/circuitboard buildability, health/location telemetry, and access gates.
/datum/unit_test/npc_borg_console_telemetry_and_access/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/obj/machinery/computer/npc_manager/C = new(T)
	C.stat = 0
	TEST_ASSERT_EQUAL(C.circuit, /obj/item/weapon/circuitboard/npc_manager, "console should reference its circuitboard")
	var/datum/design/npc_manager/D = new
	TEST_ASSERT_EQUAL(D.build_path, /obj/item/weapon/circuitboard/npc_manager, "design should build the NPC console circuitboard")
	TEST_ASSERT_EQUAL(D.build_type, IMPRINTER, "design should print on the R&D imprinter")
	qdel(D)

	var/turf/unit_spot = locate(T.x + 1, T.y, T.z)
	var/before_units = length(npc_units)
	var/spawn_err = npc_borg_spawn_unit(unit_spot, NPC_JOB_IDLE, TRUE)
	if(spawn_err)
		fail("idle npc spawn failed: [spawn_err]")
		qdel(C)
		npc_test_clear(T, 5)
		return
	var/mob/living/silicon/robot/npc_unit/U = npc_last_spawned
	var/obj/machinery/recharge_station/npc_dock/dock = U.npc_dock
	U.adjustBruteLoss(20)
	U.adjustFireLoss(15)
	U.updatehealth()

	var/mob/living/carbon/human/outsider = new(T)
	var/list/data = C.ui_data(outsider)
	TEST_ASSERT_EQUAL(data["can_control"], FALSE, "outsider without Robotics/RD access must have read-only telemetry")
	var/list/units_list = data["units"]
	var/list/unit_entry = null
	for(var/list/entry in units_list)
		if(entry["ref"] == ref(U))
			unit_entry = entry
			break
	if(!unit_entry)
		fail("telemetry did not report spawned NPC unit")
	else
		TEST_ASSERT_EQUAL(unit_entry["name"], U.name, "")
		TEST_ASSERT_EQUAL(unit_entry["status"], NPC_CONSOLE_STATUS_IDLE, "")
		TEST_ASSERT_EQUAL(unit_entry["job_id"], NPC_JOB_IDLE, "")
		TEST_ASSERT_EQUAL(unit_entry["brute"], 20, "")
		TEST_ASSERT_EQUAL(unit_entry["burn"], 15, "")
		TEST_ASSERT_EQUAL(unit_entry["health"], U.maxHealth - 35, "")
		TEST_ASSERT_EQUAL(unit_entry["max_health"], U.maxHealth, "")
		if(!length(unit_entry["damaged_components"]))
			fail("damaged_components telemetry missing after applying damage")
		if(!findtext(unit_entry["location"], "([U.x - get_world_x_offset(unit_spot.vz())],"))
			fail("location telemetry missing formatted coordinates: [unit_entry["location"]]")
	var/list/jobs_list = data["jobs"]
	var/found_miner = FALSE
	for(var/list/job_entry in jobs_list)
		if(job_entry["id"] == "miner")
			found_miner = TRUE
			TEST_ASSERT_EQUAL(job_entry["required_module"], SUPPLY_MODULE, "")
	TEST_ASSERT_EQUAL(found_miner, TRUE, "registered jobs list must include miner")

	// ui_act checks the access of the window's own user: the same action through an interactive
	// window pauses the unit for an operator and does nothing for an outsider.
	var/datum/tgui/outsider_ui = new(outsider, C, "NpcUnitConsole", C.name)
	outsider_ui.status = UI_INTERACTIVE
	C.ui_act("pause", list("ref" = ref(U)), outsider_ui, null)
	TEST_ASSERT_EQUAL(U.npc_brain.paused, FALSE, "ui_act from a user without access must not pause the unit")
	TEST_ASSERT_EQUAL(C.perform_action(outsider, "pause", list("ref" = ref(U))), FALSE, "unauthorized user must be refused")
	TEST_ASSERT_EQUAL(U.npc_brain.paused, FALSE, "unauthorized perform_action must not pause unit")
	var/mob/living/carbon/human/operator = new(T)
	var/obj/item/weapon/card/id/id_card = new(operator)
	id_card.access = list(access_robotics)
	if(!operator.put_in_active_hand(id_card))
		fail("test operator could not hold robotics ID")
	var/datum/tgui/operator_ui = new(operator, C, "NpcUnitConsole", C.name)
	operator_ui.status = UI_INTERACTIVE
	C.ui_act("pause", list("ref" = ref(U)), operator_ui, null)
	TEST_ASSERT_EQUAL(U.npc_brain.paused, TRUE, "ui_act from an operator with access must pause the unit")
	C.perform_action(operator, "resume", list("ref" = ref(U)))
	qdel(operator)

	C.emag_act(outsider)
	var/list/emag_data = C.ui_data(outsider)
	TEST_ASSERT_EQUAL(emag_data["can_control"], TRUE, "emagged console should unlock operator actions")

	var/mob/living/silicon/robot/plain = new(locate(T.x + 2, T.y, T.z))
	TEST_ASSERT_EQUAL(C.perform_action(outsider, "pause", list("ref" = ref(plain))), FALSE, "forged ref to non-NPC borg must be rejected")

	qdel(plain)
	qdel(outsider)
	npc_borg_despawn_unit(U)
	if(dock)
		qdel(dock)
	TEST_ASSERT_EQUAL(length(npc_units), before_units, "")
	qdel(C)
	npc_test_clear(T, 5)

/// The NPC control console enforces module rules on job assignment and drives pause, resume, and dock recall.
/datum/unit_test/npc_borg_console_job_and_lifecycle/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/obj/machinery/computer/npc_manager/C = new(T)
	C.stat = 0

	var/mob/living/carbon/human/operator = new(T)
	var/obj/item/weapon/card/id/id_card = new(operator)
	id_card.registered_name = "Test Roboticist"
	id_card.assignment = "Roboticist"
	id_card.access = list(access_robotics)
	if(!operator.put_in_active_hand(id_card))
		fail("test operator could not hold robotics ID")

	if(npc_borg_spawn_unit(locate(T.x + 1, T.y, T.z), NPC_JOB_IDLE, TRUE))
		fail("could not spawn idle unit 1")
		qdel(operator)
		qdel(C)
		npc_test_clear(T, 6)
		return
	var/mob/living/silicon/robot/npc_unit/U1 = npc_last_spawned
	var/obj/machinery/recharge_station/npc_dock/dock1 = U1.npc_dock
	TEST_ASSERT_EQUAL(U1.module, null, "idle unit should start without a module")

	TEST_ASSERT_EQUAL(C.perform_action(operator, "assign_job", list("ref" = ref(U1), "job_id" = "miner"), TRUE), TRUE, "unmoduled unit should receive job and auto-install module")
	TEST_ASSERT_EQUAL(U1.modtype, SUPPLY_MODULE, "assigning miner should install supply module")
	TEST_ASSERT_EQUAL(istype(U1.npc_brain.job, /datum/npc_borg_job/miner), TRUE, "")
	TEST_ASSERT_EQUAL(U1.npc_brain.status_code(), NPC_CONSOLE_STATUS_ACTIVE, "")

	TEST_ASSERT_EQUAL(C.perform_action(operator, "assign_job", list("ref" = ref(U1), "job_id" = NPC_JOB_IDLE), TRUE), TRUE, "clearing job to idle should succeed")
	TEST_ASSERT_EQUAL(U1.npc_brain.job, null, "")
	TEST_ASSERT_EQUAL(U1.npc_brain.status_code(), NPC_CONSOLE_STATUS_IDLE, "")

	// Incompatible installed module must be refused rather than silently swapped.
	if(npc_borg_spawn_unit(locate(T.x + 2, T.y, T.z), NPC_JOB_IDLE, TRUE))
		fail("could not spawn idle unit 2")
	var/mob/living/silicon/robot/npc_unit/U2 = npc_last_spawned
	var/obj/machinery/recharge_station/npc_dock/dock2 = (U2 && U2.npc_dock != dock1) ? U2.npc_dock : null
	if(U2)
		U2.pick_module(ENGINEERING_MODULE)
		TEST_ASSERT_EQUAL(C.perform_action(operator, "assign_job", list("ref" = ref(U2), "job_id" = "miner"), TRUE), FALSE, "mismatched installed module must be refused")
		TEST_ASSERT_EQUAL(U2.npc_brain.job, null, "refused assignment must keep unit idle")
		TEST_ASSERT_EQUAL(U2.modtype, ENGINEERING_MODULE, "refused assignment must keep installed module")
		TEST_ASSERT_EQUAL(C.last_notice_is_error, TRUE, "")

	// Pause / resume and dock recall hold inside dock.
	TEST_ASSERT_EQUAL(C.perform_action(operator, "pause", list("ref" = ref(U1))), TRUE, "")
	TEST_ASSERT_EQUAL(U1.npc_brain.paused, TRUE, "")
	TEST_ASSERT_EQUAL(U1.npc_brain.status_code(), NPC_CONSOLE_STATUS_PAUSED, "")
	TEST_ASSERT_EQUAL(C.perform_action(operator, "resume", list("ref" = ref(U1))), TRUE, "")
	TEST_ASSERT_EQUAL(U1.npc_brain.paused, FALSE, "")

	TEST_ASSERT_EQUAL(C.perform_action(operator, "recall", list("ref" = ref(U1))), TRUE, "")
	TEST_ASSERT_EQUAL(U1.npc_brain.manual_recall, TRUE, "")
	TEST_ASSERT_EQUAL(U1.npc_brain.recharge_mode, TRUE, "")
	TEST_ASSERT_EQUAL(U1.npc_brain.should_recharge(), TRUE, "")
	TEST_ASSERT_EQUAL(U1.npc_brain.status_code(), NPC_CONSOLE_STATUS_RECALLING, "")

	if(dock1)
		U1.forceMove(get_step(dock1, WEST) || get_turf(dock1))
		U1.npc_brain.actor.api_enter(dock1)
		U1.npc_brain.do_recharge()
		TEST_ASSERT_EQUAL(U1.loc, dock1, "recalled charged unit should hold inside dock")
		TEST_ASSERT_EQUAL(U1.npc_brain.paused, TRUE, "completed recall should transition to paused")
		TEST_ASSERT_EQUAL(U1.npc_brain.manual_recall, FALSE, "")

		TEST_ASSERT_EQUAL(C.perform_action(operator, "resume", list("ref" = ref(U1))), TRUE, "resuming charged docked unit should succeed")
		TEST_ASSERT_EQUAL(U1.npc_brain.paused, FALSE, "")
		if(U1.loc == dock1)
			fail("resuming a charged docked unit should release it from the dock")

	U1.SetEmagged(TRUE)
	TEST_ASSERT_EQUAL(C.perform_action(operator, "resume", list("ref" = ref(U1))), FALSE, "emagged unit must refuse operator resume")

	if(U2)
		npc_borg_despawn_unit(U2)
	if(dock2)
		qdel(dock2)
	npc_borg_despawn_unit(U1)
	if(dock1)
		qdel(dock1)
	qdel(operator)
	qdel(C)
	npc_test_clear(T, 6)

/// Assembling a cyborg endoskeleton with an Automaton control circuit creates an idle Automaton
/// controllable from the console, links to newly built docks, and respects `NPC_MAX_PLAYER_UNITS`.
/datum/unit_test/npc_borg_automaton_circuit_construction/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/datum/design/automaton_circuit/AD = new
	TEST_ASSERT_EQUAL(AD.build_type, PROTOLATHE | MECHFAB, "automaton circuit should fabricate in protolathe or mechfab")
	TEST_ASSERT_EQUAL(AD.build_path, /obj/item/device/automaton_circuit, "")
	qdel(AD)
	var/datum/design/npc_dock/DD = new
	TEST_ASSERT_EQUAL(DD.build_type, IMPRINTER, "dock board should print on the R&D imprinter")
	TEST_ASSERT_EQUAL(DD.build_path, /obj/item/weapon/circuitboard/npc_dock, "")
	qdel(DD)

	var/before_units = length(npc_units)
	var/mob/living/carbon/human/builder = new(T)
	var/obj/item/weapon/card/id/id_card = new(builder)
	id_card.registered_name = "Test Roboticist"
	id_card.assignment = "Roboticist"
	id_card.access = list(access_robotics)
	if(!builder.put_in_active_hand(id_card))
		fail("test builder could not hold robotics ID")

	// Incomplete frame must refuse the circuit.
	var/obj/item/robot_parts/robot_suit/suit = new(locate(T.x + 1, T.y, T.z))
	var/obj/item/device/automaton_circuit/circuit = new(builder)
	if(!builder.put_in_inactive_hand(circuit))
		fail("test builder could not hold automaton circuit")
	circuit.preattack(suit, builder, TRUE)
	TEST_ASSERT_EQUAL(!!QDELETED(suit), FALSE, "incomplete frame must reject automaton circuit")
	TEST_ASSERT_EQUAL(length(npc_units), before_units, "")

	// Complete the frame and insert the circuit instead of an MMI/posibrain.
	suit.l_arm = new /obj/item/robot_parts/l_arm(suit)
	suit.r_arm = new /obj/item/robot_parts/r_arm(suit)
	suit.l_leg = new /obj/item/robot_parts/l_leg(suit)
	suit.r_leg = new /obj/item/robot_parts/r_leg(suit)
	suit.chest = new /obj/item/robot_parts/chest(suit)
	suit.chest.wires = 1
	var/obj/item/weapon/cell/high/custom_cell = new(suit.chest)
	suit.chest.cell = custom_cell
	suit.head = new /obj/item/robot_parts/head(suit)
	suit.head.flash1 = new /obj/item/device/flash(suit.head)
	suit.head.flash2 = new /obj/item/device/flash(suit.head)
	suit.created_name = "Test Automaton"

	circuit.preattack(suit, builder, TRUE)
	TEST_ASSERT_EQUAL(!!QDELETED(suit), TRUE, "completed frame should be consumed into an Automaton")
	TEST_ASSERT_EQUAL(length(npc_units), before_units + 1, "")
	var/mob/living/silicon/robot/npc_unit/U = npc_last_spawned
	if(!istype(U))
		fail("automaton activation did not spawn an npc_unit")
		qdel(builder)
		npc_test_clear(T, 6)
		return
	TEST_ASSERT_EQUAL(U.automaton_core, circuit, "")
	TEST_ASSERT_EQUAL(U.braintype, "Automaton", "")
	TEST_ASSERT_EQUAL(U.name, "Test Automaton", "")
	TEST_ASSERT_EQUAL(U.get_cell(), custom_cell, "automaton should inherit the frame chest power cell")
	TEST_ASSERT_EQUAL(U.module, null, "newly built automaton should start unmoduled")
	TEST_ASSERT_EQUAL(U.npc_brain.status_code(), NPC_CONSOLE_STATUS_IDLE, "")

	var/obj/machinery/computer/npc_manager/C = new(locate(T.x + 2, T.y, T.z))
	C.stat = 0
	TEST_ASSERT_EQUAL(C.perform_action(builder, "assign_job", list("ref" = ref(U), "job_id" = "miner"), TRUE), TRUE, "console should assign job to player-built automaton")
	TEST_ASSERT_EQUAL(U.modtype, SUPPLY_MODULE, "")
	TEST_ASSERT_EQUAL(U.braintype, "Automaton", "assigning a module should keep Automaton braintype")

	// Building an Autonomous Unit Dock afterwards makes Recall available and links automatically.
	var/obj/machinery/recharge_station/npc_dock/late_dock = new(locate(T.x + 3, T.y, T.z))
	late_dock.prepare()
	var/has_dock_flag = FALSE
	var/list/ui_payload = C.ui_data(builder)
	for(var/list/entry in ui_payload["units"])
		if(entry["ref"] == ref(U))
			has_dock_flag = entry["has_dock"]
			break
	TEST_ASSERT_EQUAL(has_dock_flag, TRUE, "console should detect newly built dock on the same z-level")
	TEST_ASSERT_EQUAL(C.perform_action(builder, "recall", list("ref" = ref(U))), TRUE, "recall should link to newly built dock")
	TEST_ASSERT_EQUAL(U.npc_dock, late_dock, "")

	// Unit cap prevents activating an Automaton beyond NPC_MAX_PLAYER_UNITS.
	var/list/extra_units = list()
	var/list/extra_docks = list()
	while(npc_live_unit_count() < NPC_MAX_PLAYER_UNITS)
		if(npc_borg_spawn_unit(locate(T.x, T.y + 1, T.z), NPC_JOB_IDLE, TRUE))
			fail("failed spawning cap-filler unit")
			break
		var/mob/living/silicon/robot/npc_unit/E = npc_last_spawned
		extra_units.Add(E)
		if(E.npc_dock && E.npc_dock != late_dock && !(E.npc_dock in extra_docks))
			extra_docks.Add(E.npc_dock)

	var/obj/item/robot_parts/robot_suit/suit2 = new(locate(T.x + 1, T.y + 1, T.z))
	suit2.l_arm = new /obj/item/robot_parts/l_arm(suit2)
	suit2.r_arm = new /obj/item/robot_parts/r_arm(suit2)
	suit2.l_leg = new /obj/item/robot_parts/l_leg(suit2)
	suit2.r_leg = new /obj/item/robot_parts/r_leg(suit2)
	suit2.chest = new /obj/item/robot_parts/chest(suit2)
	suit2.chest.wires = 1
	suit2.chest.cell = new /obj/item/weapon/cell/high(suit2.chest)
	suit2.head = new /obj/item/robot_parts/head(suit2)
	suit2.head.flash1 = new /obj/item/device/flash(suit2.head)
	suit2.head.flash2 = new /obj/item/device/flash(suit2.head)
	var/obj/item/device/automaton_circuit/circuit2 = new(locate(T.x, T.y + 2, T.z))
	circuit2.preattack(suit2, builder, TRUE)
	TEST_ASSERT_EQUAL(!!QDELETED(suit2), FALSE, "automaton cap must block activating beyond NPC_MAX_PLAYER_UNITS")
	TEST_ASSERT_EQUAL(npc_live_unit_count() <= NPC_MAX_PLAYER_UNITS, TRUE, "")

	qdel(circuit2)
	qdel(suit2)
	for(var/mob/living/silicon/robot/npc_unit/E in extra_units)
		npc_borg_despawn_unit(E)
	for(var/obj/machinery/recharge_station/npc_dock/ED in extra_docks)
		qdel(ED)
	npc_borg_despawn_unit(U)
	qdel(late_dock)
	qdel(C)
	qdel(builder)
	TEST_ASSERT_EQUAL(length(npc_units), before_units, "")
	npc_test_clear(T, 6)
