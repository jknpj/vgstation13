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
	assert_eq(npc_borg_despawn_unit(U), TRUE)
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

/datum/unit_test/npc_borg_deploy_refusal/start()
	var/datum/npc_borg_job/miner/J = new(null)
	var/reason = J.deploy_check(run_loc_bottom_left)
	if(!reason)
		fail("deploy_check accepted a map with no mining loop")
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

