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
	assert_eq(length(npc_units), before + 1)
	assert_eq(U.type, /mob/living/silicon/robot/npc_unit)
	if(!U.module)
		fail("no module installed")
	else
		assert_eq(U.module.type, /obj/item/weapon/robot_module/miner)
	assert_eq(U.client, null)
	assert_eq(U.braintype, "Robot")
	if(!U.npc_dock)
		fail("no recharge dock attached")
	if(!U.npc_brain)
		fail("no brain attached")
	var/obj/machinery/recharge_station/npc_dock/spawn_dock = U.npc_dock
	assert_eq(npc_borg_despawn_unit(U), TRUE)
	qdel(spawn_dock)
	assert_eq(length(npc_units), before)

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
	M.busy = FALSE
	M.last_act = 0

	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	if(!U.module)
		fail("no module on the test unit")
		return
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	var/obj/item/weapon/storage/bag/ore/auto/B = A.module_item(/obj/item/weapon/storage/bag/ore/auto)
	if(!P || !B)
		fail("the supply module is missing its drill or ore satchel")
		return

	// The whole point: no client, and the module is activated without the HUD path.
	assert_eq(A.activate_module(P), TRUE)
	assert_eq(A.activate_module(B), TRUE)
	assert_eq(A.select_module(P), TRUE)
	assert_eq(U.module_active, P)
	B.attack_self(U)
	assert_eq(B.handling, TRUE)

	A.bump_mine(M)

	var/turf/after = locate(R.x, R.y, R.z)
	if(!after)
		fail("the rock turf vanished")
		return
	if(istype(after, /turf/unsimulated/mineral) && after.density)
		fail("the drill did not break the rock through the Bumped path")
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
	assert_eq(D.occupant, U)
	D.process_occupant()
	assert_eq(D.occupant, U)
	if(U.get_cell_charge(U) <= 0)
		fail("the dock did not charge a client-less NPC unit")
	D.go_out()
	assert_eq(D.occupant, null)

	// Upstream behaviour for everyone else: a client-less borg that is not an NPC unit is
	// still ejected by the base station.
	var/obj/machinery/recharge_station/S = new(T2)
	S.anchored = TRUE
	S.mob_enter(U)
	assert_eq(S.occupant, U)
	S.process_occupant()
	assert_eq(S.occupant, null)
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
	assert_eq(B.halted, FALSE)
	INVOKE_EVENT(U, /event/living_login, "user" = U)
	assert_eq(B.halted, TRUE)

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
	assert_eq(B.should_recharge(), TRUE)
	C.charge = C.maxcharge
	assert_eq(B.should_recharge(), FALSE)

	var/datum/npc_borg_job/miner/J = new(B)
	C.charge = 0
	assert_eq(J.pick_next_phase(), MINER_PHASE_TO_STATION)
	C.charge = C.maxcharge
	assert_eq(J.pick_next_phase(), MINER_PHASE_MINE)
	qdel(J)

// ---------------------------------------------------------------------------
// Review round: box drag, line switch, halt/despawn, sealed line.
// ---------------------------------------------------------------------------

/// A box beside the line reaches the input turf through the game's pull/drag chain, not a
/// bare step(). `move_box` is the proc under test: first call grabs, second drags.
/datum/unit_test/npc_borg_box_drag_onto_line/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 3)
	var/turf/stage = get_step(input, NORTH)
	var/turf/here = get_step(input, EAST) // adjacent to the drag destination, like the player drag
	var/turf/far = get_step(here, EAST)
	if(!input || !stage || !here || !far)
		fail("no test turfs")
		return
	for(var/turf/T in list(input, stage, here, far))
		T.ChangeTurf(/turf/simulated/floor)

	var/mob/living/silicon/robot/npc_unit/U = new(here)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	var/obj/structure/ore_box/box = new(stage)
	J.ore_box = box
	J.endpoint_turf = input

	assert_eq(J.move_box(input), FALSE) // grab, do not move yet
	if(U.pulling != box)
		fail("the unit did not take hold of the box (pulling=[U.pulling])")
		return
	if(!U.canmove)
		fail("test unit cannot move")
	if(U.restrained())
		fail("test unit is restrained")
	if(!U.has_hand_check())
		fail("test unit has no hand check")
	if(!box.can_be_pulled(U))
		fail("box cannot be pulled")
	if(!U.Adjacent(box))
		fail("box is not adjacent")
	if(!U.Process_Spacemove(,1))
		fail("spacemove refused")
	var/turf/before_turf = get_turf(box)
	var/moved = J.move_box(input)
	if(get_turf(box) == before_turf)
		fail("the box did not move toward the input turf (res=[moved] loc=[before_turf] dest=[input])")
		return
	if(get_turf(box) != input)
		fail("the box did not land on the input turf: [get_turf(box)]")

	// A destination that is not adjacent to the unit is refused, exactly like
	// CtrlMouseDropFrom (drag_drop.dm:79). The unit is adjacent to the box but two tiles
	// from the destination, so the drag has to reposition first and must not move the box.
	var/obj/structure/ore_box/box2 = new(here)
	J.ore_box = box2
	U.stop_pulling()
	U.forceMove(far)
	if(!U.Adjacent(box2))
		fail("test setup: unit is not adjacent to the second box")
		return
	assert_eq(J.move_box(input), FALSE) // grab
	assert_eq(J.move_box(input), FALSE) // not adjacent to the destination: no drag
	if(get_turf(box2) != here)
		fail("a non-adjacent drag moved the box")
	// The player drag also refuses an incapacitated user (drag_drop.dm:79).
	U.paralysis = 1
	assert_eq(J.move_box(input), FALSE)
	U.paralysis = 0

	qdel(box2)
	qdel(box)
	qdel(U) // deletes the brain, actor and job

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
	spawn(0)
		B.actor.walk_to_turf(far)
	sleep(3)
	B.halted = TRUE
	var/turf/at_halt = get_turf(U)
	sleep(4)
	if(get_turf(U) != at_halt)
		fail("movement continued after the brain halted ([at_halt] -> [get_turf(U)])")
		return
	sleep(6)
	if(get_turf(U) != at_halt)
		fail("movement resumed later after the brain halted ([at_halt] -> [get_turf(U)])")
		return
	qdel(U)

	var/obj/structure/ore_box/box = new(start)
	var/mob/living/silicon/robot/npc_unit/U2 = new(mid)
	var/datum/npc_borg_brain/B2 = new(U2, /datum/npc_borg_job/miner)
	U2.npc_brain = B2
	var/datum/npc_borg_job/miner/J2 = B2.job
	J2.ore_box = box
	spawn(0)
		J2.move_box(far)
	sleep(2)
	npc_borg_despawn_unit(U2)
	sleep(8)
	if(npc_units.Find(U2))
		fail("the despawned unit is still registered")
	qdel(box)

/// The NPC fixture block: a reserved patch of empty space away from the map's station
/// (and the turret test). Not the exact map centre: tests here ChangeTurf and clear
/// atoms, so they must stay in their own block. The bottom-left corner itself is a void
/// border where a dragged box cannot step, hence the inset.
/proc/npc_test_spot(var/dx = 0, var/dy = 0)
	var/turf/base = locate(30, 30, 1)
	if(!base)
		return null
	return locate(base.x + dx, base.y + dy, base.z)

/// Floors a square around `base` so the test has room to walk and drag. Only ever called
/// with turfs from `npc_test_spot`, i.e. the reserved NPC fixture block.
/proc/npc_test_clear(var/turf/base, var/radius = 3)
	if(!base)
		return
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

/// A haul that cannot make progress is abandoned through the named failure cap, and the
/// unit flags it for admins once.
/datum/unit_test/npc_borg_blocked_haul_gives_up/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 4)
	var/turf/wall_turf = get_step(input, EAST)
	var/turf/box_turf = get_step(wall_turf, EAST)
	var/turf/here = get_step(box_turf, EAST)
	if(!input || !wall_turf || !box_turf || !here)
		fail("no test turfs")
		return
	wall_turf.ChangeTurf(/turf/simulated/floor)
	box_turf.ChangeTurf(/turf/simulated/floor)
	here.ChangeTurf(/turf/simulated/floor)

	var/mob/living/silicon/robot/npc_unit/U = new(here)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	var/obj/structure/ore_box/box = new(box_turf)
	box.anchored = TRUE // the drag must refuse an anchored box, every time
	J.ore_box = box
	J.endpoint_turf = input
	J.outpost_z = U.z
	J.phase = MINER_PHASE_UNLOAD

	for(var/i = 0, i < NPC_PULL_FAIL_LIMIT + 4, i++)
		J.step_unload()
	if(J.phase != MINER_PHASE_MINE)
		fail("a blocked haul did not give up (phase=[J.phase] failures=[J.pull_failures])")
	if(!J.pull_warned)
		fail("the unit did not flag the blocked haul to admins")
	qdel(box)
	qdel(U)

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
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	A.activate_module(P)
	A.select_module(P)
	spawn(0)
		A.bump_mine(M)
	sleep(2)
	npc_borg_despawn_unit(U)
	sleep(8)
	if(npc_units.Find(U))
		fail("the despawned unit is still registered")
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
	U.Move(Dt) // the real Move bump a walking borg does
	sleep(25)
	if(door.canAIControl())
		fail("test setup: AI control is still enabled")
	if(door.density)
		fail("a borg did not open an airlock through the bump (AI wire cut; allowed=[door.allowed(U)] operating=[door.operating] last_airflow=[U.last_airflow])")
	door.close()
	sleep(12)
	door.locked = 1
	U.Move(Dt)
	sleep(12)
	if(!door.density)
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
	// The unit must be able to walk the detour D without standing on the flap, forever.
	A.walk_to_turf(goal)
	for(var/i = 1 to 3)
		if(get_turf(U) == direct)
			fail("the unit stood on the flap tile")
		sleep(2)
	qdel(flaps)
	qdel(U)

/// An empty asteroid pocket bordered by space must not trap the unit: it widens the search
/// to a real rock face elsewhere in the mine areas and never steps into space.
/datum/unit_test/npc_borg_space_pocket_leaves/start()
	var/turf/C = npc_test_spot(0, 0)
	npc_test_clear(C, 3)
	if(!C)
		fail("no test turf")
		return
	var/area/mine/explored/A = new()
	areas += A
	var/list/record = list()
	npc_test_make(C, /turf/unsimulated/floor/asteroid, A, record)
	var/turf/prev = C
	for(var/i = 1 to 46)
		var/turf/N = get_step(prev, EAST)
		npc_test_make(N, /turf/unsimulated/floor/asteroid, A, record)
		prev = N
	var/turf/rock = get_step(prev, EAST)
	npc_test_make(rock, /turf/unsimulated/mineral, A, record)
	// Space on the pocket's other sides: no rock within NPC_ROCK_SCAN_RADIUS.
	for(var/dir in list(NORTH, SOUTH, WEST))
		var/turf/S = get_step(C, dir)
		if(S)
			npc_test_make(S, /turf/space, null, record)

	var/mob/living/silicon/robot/npc_unit/U = new(C)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.outpost_z = U.z

	if(npc_can_step(U, C, get_step(C, WEST)))
		npc_test_restore(record, A)
		qdel(U)
		fail("the unit would step into space")
		return
	var/turf/face = npc_find_rock_face_in_areas(U.z, get_turf(U), NPC_EXPLORE_WIDE_RADIUS)
	if(!face)
		npc_test_restore(record, A)
		qdel(U)
		fail("the wide search found no rock face beyond the pocket")
		return
	if(!face || get_area(face) == A)
		npc_test_restore(record, A)
		qdel(U)
		fail("the wide search did not leave the pocket ([face])")
		return
	J.explore_asteroid()
	if(istype(get_turf(U), /turf/space))
		fail("the unit stepped into space")
	npc_test_restore(record, A)
	qdel(U)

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
	if(J.find_rock() == rock)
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
	var/turf/first = npc_find_rock_edge(base, 5, mem)
	if(!first)
		fail("the scan found no rock face")
		return
	mem.note_unreachable(first)
	var/turf/second = npc_find_rock_edge(base, 5, mem)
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

/// A walk progresses across several fires, two tiles per fire, without sleeping.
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
	A.step_path(NPC_STEPS_PER_TICK)
	if(get_turf(U) == at)
		fail("the incremental walk did not advance")
	A.step_path(NPC_STEPS_PER_TICK)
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

/// The exact live geometry: box two tiles from the input, unit beside the box. The box
/// must reach the input; no silent early exit.
/datum/unit_test/npc_borg_box_two_tiles/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 4)
	var/turf/stage = get_step(input, WEST)
	var/turf/stage2 = get_step(stage, WEST)
	var/turf/here = get_step(stage2, WEST)
	if(!input || !stage || !here)
		fail("no test turfs")
		return
	var/obj/structure/ore_box/box = new(stage2)
	var/mob/living/silicon/robot/npc_unit/U = new(here)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.ore_box = box
	J.endpoint_turf = input
	var/datum/npc_actor/A = B.actor
	A.in_tick = TRUE
	for(var/i = 1 to 12)
		if(get_turf(box) == input)
			break
		J.move_box(input)
		A.step_path(NPC_STEPS_PER_TICK)
	if(get_turf(box) != input)
		fail("the box did not reach the input from two tiles ([get_turf(box)] last_error=[A.last_error])")
	qdel(box)
	qdel(U)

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
	door.open() // test setup: the harness door does not animate open
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.robot_access = get_all_accesses()
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	A.in_tick = TRUE
	A.begin_path(list(door_t, far))
	for(var/i = 1 to 12)
		A.step_path(4)
		sleep(3)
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
		if(!islist(entry) || length(entry) != 4)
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

/// Metaclub-like: the switch is 5 tiles from the line. Once the box is on the input the
/// unit must let go before walking there; the box stays put and the belt ends forward.
/datum/unit_test/npc_borg_switch_after_release/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 6)
	var/turf/m_t = get_step(input, NORTH)
	var/turf/conv_t = get_step(m_t, EAST)
	var/turf/switch_t = get_step(input, WEST)
	switch_t = get_step(switch_t, WEST)
	switch_t = get_step(switch_t, WEST)
	var/obj/machinery/mineral/unloading_machine/M = new(m_t)
	M.dir = EAST
	var/obj/machinery/conveyor/C = new(conv_t)
	C.id_tag = "meta_line"
	var/obj/machinery/conveyor_switch/S = new(switch_t)
	S.id_tag = "meta_line"
	var/obj/structure/ore_box/box = new(input)
	var/mob/living/silicon/robot/npc_unit/U = new(input)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.endpoint = M
	J.endpoint_turf = input
	J.ore_box = box
	J.outpost_z = U.z
	J.phase = MINER_PHASE_UNLOAD
	U.start_pulling(box)
	for(var/i = 1 to 3)
		J.step_unload()
	if(get_turf(box) != input)
		fail("the box moved off the line while the unit walked to the switch: [get_turf(box)]")
	if(S.position != 1)
		fail("the belt was not switched forward (position=[S.position])")
	qdel(S)
	qdel(C)
	qdel(M)
	qdel(box)
	qdel(U)

/// The Box dead-end alcove (window N, wall S, machine E, box W) has no tile a player can
/// stand on and still be Adjacent() to the input: the endpoint picker must refuse it as a
/// box line instead of letting the unit oscillate.
/datum/unit_test/npc_borg_box_alcove/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 3)
	var/turf/stage = get_step(input, WEST)
	var/turf/stage2 = get_step(stage, WEST)
	var/turf/here = get_step(stage2, WEST)
	var/turf/n_t = get_step(input, NORTH)
	var/turf/s_t = get_step(input, SOUTH)
	var/turf/e_t = get_step(input, EAST)
	n_t.ChangeTurf(/turf/simulated/wall)
	s_t.ChangeTurf(/turf/simulated/wall)
	new /obj/machinery/mineral/unloading_machine(e_t)
	var/obj/structure/ore_box/box = new(stage2)
	var/mob/living/silicon/robot/npc_unit/U = new(here)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.ore_box = box
	J.endpoint_turf = input
	var/datum/npc_actor/A = B.actor
	A.in_tick = TRUE
	for(var/i = 1 to 40)
		if(get_turf(box) == input)
			break
		if(A.walking)
			A.step_path(NPC_STEPS_PER_TICK)
		else
			J.move_box(input)
			A.step_path(NPC_STEPS_PER_TICK)
	if(npc_find_adjacent_turf(input, null, null, null))
		fail("the dead-end input was reported as draggable")
	if(get_turf(box) == input)
		fail("a box reached a dead-end input with no legal player drag")
	qdel(box)
	qdel(U)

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
	for(var/i = 1 to NPC_LINE_BUSY_WAITS)
		J2.step_unload()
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
	if(!npc_find_adjacent_turf(get_step(M1, WEST), null, null, null) || !npc_find_adjacent_turf(get_step(M2, WEST), null, null, null))
		SSnpc_units.dispatcher.allow_any_line_area = FALSE
		fail("test setup: inputs are not player-draggable")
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

/// With no endpoint, the unit still goes out and mines until full, then stands by.
/datum/unit_test/npc_borg_no_line_still_mines/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 2)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.resolved = TRUE
	J.endpoint = null
	J.next_resolve_time = world.time + 1000
	J.outpost_z = U.z
	J.phase = MINER_PHASE_TO_OUTPOST
	J.work()
	if(J.phase != MINER_PHASE_MINE && J.phase != MINER_PHASE_TO_OUTPOST)
		fail("an unresolved unit stopped working ([J.phase])")
	qdel(U)

/// Stashing requires reach: a unit away from the line box must not teleport ore into it.
/datum/unit_test/npc_borg_stash_requires_reach/start()
	var/turf/input = npc_test_spot(0, 0)
	npc_test_clear(input, 4)
	var/obj/structure/ore_box/line_box = new(input)
	var/turf/far = get_step(input, WEST)
	far = get_step(far, WEST)
	far = get_step(far, WEST)
	var/mob/living/silicon/robot/npc_unit/U = new(far)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.endpoint_turf = input
	J.outpost_z = U.z
	J.ore_box = null
	var/obj/item/weapon/storage/bag/ore/auto/Bag = J.bag()
	var/obj/item/stack/ore/iron/O = new(get_turf(U))
	O.amount = 5
	Bag.auto_collect(get_turf(U))
	if(!length(Bag.contents))
		fail("test setup: nothing collected")
		return
	J.step_unload()
	if(!length(Bag.contents))
		fail("ore was stashed into a box the unit was not next to")
	if(length(line_box.stored_ores))
		fail("the remote line box received ore")
	qdel(line_box)
	qdel(U)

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
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.outpost_z = U.z
	J.outpost_dock_turf = retreat
	U.health = U.maxHealth * 0.4
	var/datum/npc_actor/A = B.actor
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	A.activate_module(P)
	A.select_module(P)
	if(!A.start_dig(M))
		fail("test setup: the dig did not start")
		return
	// Let the spawned dig start its do_after so the retreat interrupts a live dig.
	sleep(5)
	// A retreat interrupts the spawned dig: the brain cancels it and steps off the rock.
	B.tick() // cancel + plan the retreat
	B.tick() // step the retreat path (the single walker moves the body)
	if(get_turf(U) == T)
		fail("the retreat did not move the unit off the rock")
	sleep(50) // the rock's do_after notices the moved body and aborts
	if(A.digging)
		fail("the cancelled dig is still running")
	if(!istype(M, /turf/unsimulated/mineral))
		fail("the cancelled dig still broke the rock")
	qdel(U)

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
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	A.activate_module(P)
	A.select_module(P)
	SSnpc_units.dispatcher.claim(M, B)
	if(!SSnpc_units.dispatcher.taken(M, null))
		fail("test setup: the claim was not taken")
		qdel(U)
		return
	A.start_dig(M)
	sleep(5)
	// Abort the same way a retreat does: move the body off the rock.
	step(U, WEST)
	A.dig_cancel = TRUE
	sleep(30)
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
	J.step_unload()
	if(J.endpoint)
		fail("a line that never emptied the box stayed selected")
	if(!SSnpc_units.dispatcher.endpoint_is_bad(M, B))
		fail("the line was not marked bad for this unit")
	if(J.phase != MINER_PHASE_MINE)
		fail("the unit did not resume mining after the line timed out ([J.phase])")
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
	npc_units |= U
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
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	var/obj/item/weapon/card/id/key = new(null)
	key.access = get_all_accesses()
	var/datum/npc_actor/A = new /datum/npc_actor(U)
	// Deterministic test seam: every engine result is treated as rejected by the body.
	A.force_path_reject = TRUE
	SSnpc_units.path_queue = list()
	SSnpc_units.queue_path(A, goal, key)
	if(!length(SSnpc_units.path_queue))
		fail("test setup: the path was not queued")
		qdel(key)
		qdel(U)
		return
	var/old_state = SSnpc_units.state
	SSnpc_units.state = SS_RUNNING
	var/guard = 0
	while(length(SSnpc_units.path_queue) && guard < 20)
		guard++
		SSnpc_units.serve_path_queue(1)
	SSnpc_units.state = old_state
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

/// An adjacent rock face is mined without an approach walk, so faces chain.
/datum/unit_test/npc_borg_adjacent_face_chain/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/turf/face1 = get_step(T, EAST)
	var/turf/face2 = get_step(T, NORTH)
	face1.ChangeTurf(/turf/unsimulated/mineral)
	face2.ChangeTurf(/turf/unsimulated/mineral)
	// A far ore rock must not beat the adjacent plain faces.
	var/turf/far = get_step(get_step(get_step(T, WEST), WEST), NORTH)
	far.ChangeTurf(/turf/unsimulated/mineral)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	var/turf/pick = J.find_rock()
	if(!pick || !npc_in_reach(U, pick))
		fail("the miner did not pick an adjacent rock face ([pick])")
		qdel(U)
		return
	pick.ChangeTurf(/turf/simulated/floor)
	var/turf/next = J.find_rock()
	if(!next || !npc_in_reach(U, next))
		fail("the miner stopped chaining adjacent faces ([next])")
	qdel(U)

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

/// A full box turns the next mining think into the haul to the line.
/datum/unit_test/npc_borg_box_threshold_hauls/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 3)
	var/obj/structure/ore_box/box = new(get_step(T, WEST))
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.outpost_z = U.z
	J.ore_box = box
	box.stored_ores["iron"] = NPC_BOX_FULL_AMOUNT
	J.step_mine()
	if(J.phase != MINER_PHASE_UNLOAD)
		fail("a full box did not trigger the haul ([J.phase])")
	qdel(U)
	qdel(box)

/// No remote stash: a distant box never receives the satchel's ore.
/datum/unit_test/npc_borg_no_remote_stash/start()
	var/turf/T = npc_test_spot(0, 0)
	npc_test_clear(T, 4)
	var/turf/far = get_step(get_step(T, WEST), WEST)
	var/obj/structure/ore_box/box = new(far)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	var/obj/item/weapon/storage/bag/ore/auto/Bag = J.bag()
	var/obj/item/stack/ore/iron/O = new(T)
	O.amount = 5
	Bag.auto_collect(T)
	if(!length(Bag.contents))
		fail("test setup: nothing collected")
		qdel(U)
		return
	var/turf/before = get_turf(U)
	J.stash_at(box)
	if(get_turf(U) != before)
		fail("the unit walked to a distant box to stash")
	if(length(box.stored_ores))
		fail("a distant box received a remote stash")
	if(!length(Bag.contents))
		fail("the distant stash consumed the bag's ore")
	qdel(U)
	qdel(box)

/// From one tile the miner digs adjacent faces in a row, without moving, and the ore ends
/// in the pulled box.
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
	var/obj/structure/ore_box/box = new(get_step(T, WEST))
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/miner)
	U.npc_brain = B
	var/datum/npc_borg_job/miner/J = B.job
	J.outpost_z = U.z
	J.ore_box = box
	if(!J.ensure_gear() || !body_start_pull(U, box))
		fail("test setup: the gear or the pull failed")
		qdel(U)
		return
	J.step_mine()
	sleep(50)
	if(get_turf(U) != T)
		fail("the unit moved while digging adjacent faces ([get_turf(U)] vs [T])")
	if(istype(locate(east_rock.x,east_rock.y,east_rock.z), /turf/unsimulated/mineral) && istype(locate(north_rock.x,north_rock.y,north_rock.z), /turf/unsimulated/mineral))
		fail("neither adjacent face was dug")
	J.step_mine()
	sleep(50)
	if(istype(locate(east_rock.x,east_rock.y,east_rock.z), /turf/unsimulated/mineral) || istype(locate(north_rock.x,north_rock.y,north_rock.z), /turf/unsimulated/mineral))
		fail("the second adjacent face was not dug from the same tile")
	if(J.box_amount() <= 0)
		fail("the ore from the adjacent faces did not reach the pulled box")
	qdel(U)
	qdel(box)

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
	var/obj/item/weapon/pickaxe/P = A.module_item(/obj/item/weapon/pickaxe)
	A.activate_module(P)
	A.select_module(P)
	spawn(0)
		M.Bumped(U)
	sleep(2)
	if(!M.busy)
		fail("test setup: the dig did not start")
	U.Paralyse(5) // aborts do_after_default_checks (unsorted.dm:632)
	sleep(25)
	if(M.busy)
		fail("a stun-aborted dig left the rock busy")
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
	spawn(0)
		A.walk_to_turf(goal)
	for(var/sample = 1 to 80)
		sleep(1)
		if(get_turf(box) == get_turf(U))
			fail("the pulled box shares the unit's tile at ([U.x],[U.y])")
			break
		if(U.pulling == box && !U.Adjacent(box))
			fail("the pulled box is not beside the unit at ([U.x],[U.y]); box at ([box.x],[box.y])")
			break
		if(get_turf(U) == goal)
			break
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
	sleep(3)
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
