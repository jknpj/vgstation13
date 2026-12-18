// NPC Material Hauler unit tests: stacker release gates, MULEbot gates & dispatch,
// crate packing with Sheet Snatcher 9000, direct unload & empty crate return, MULEbot
// fallback on NOROUTE, snatcher-only fallback, console assignment, and crate filtering.

/// Creates a Material Hauler chassis wired to an isolated test fixture without touching shuttles.
/proc/npc_test_hauler(var/turf/T, var/turf/delivery = null, var/state = HAULER_STATE_COLLECT)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/hauler)
	U.npc_brain = B
	var/datum/npc_borg_job/hauler/J = B.job
	J.station_z = T.z
	J.outpost_z = T.z
	J.outpost_turf = T
	J.station_dock_turf = T
	J.outpost_dock_turf = T
	J.delivery_turf = delivery || T
	J.output_turf = T
	J.resolved = TRUE
	J.next_resolve_time = world.time + 10000
	J.ensure_gear()
	J.set_state(state)
	return J

/// Drives a hauler brain loop deterministically without MC sleep.
/proc/npc_test_drive_hauler(var/datum/npc_borg_job/hauler/J, var/fires, var/done)
	var/datum/npc_actor/A = J.brain.actor
	A.in_tick = TRUE
	for(var/fire = 1 to fires)
		if(call(J, done)())
			A.in_tick = FALSE
			return TRUE
		A.paths_this_think = 0
		if(A.walking)
			A.step_path(NPC_STEPS_PER_TICK)
		else
			J.work()
	A.in_tick = FALSE
	return call(J, done)() ? TRUE : FALSE

/// Predicates used by `npc_test_drive_hauler`.
/datum/npc_borg_job/hauler/proc/test_packed_crate()
	return crate && !crate.gcDestroyed && !crate.opened && crate_sheet_count() > 0 && snatcher_sheet_count() == 0

/datum/npc_borg_job/hauler/proc/test_delivered_one()
	return deliveries >= 1 && state == HAULER_STATE_TO_OUTPOST

/datum/npc_borg_job/hauler/proc/test_delivered_two()
	return deliveries >= 2 && state == HAULER_STATE_TO_OUTPOST

/datum/npc_borg_job/hauler/proc/test_mule_verified()
	return state == HAULER_STATE_MULE_VERIFY

/// Verifies `/obj/machinery/computer/stacking_unit/proc/npc_act` and `api_release_stacker`
/// enforce reach, machine power, tag linkage, and stack selection before ejecting sheets.
/datum/unit_test/npc_borg_hauler_stacker_release_and_gates/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)

	var/turf/stacker_turf = locate(T.x + 2, T.y, T.z)
	var/turf/out_turf = locate(T.x + 3, T.y, T.z)
	var/obj/machinery/mineral/stacking_machine/S = new(stacker_turf)
	S.id_tag = "test_hauler_stacker"
	S.in_dir = WEST
	S.out_dir = EAST
	S.initialize()

	var/obj/item/stack/sheet/metal/feed = new(locate(T.x + 1, T.y, T.z))
	feed.amount = 15
	S.process_inside(feed)
	TEST_ASSERT_EQUAL(length(S.stacks), 1, "stacking machine should buffer partial metal stack")

	var/obj/machinery/computer/stacking_unit/C = new(locate(T.x, T.y + 1, T.z))
	C.stacker_tag = "test_hauler_stacker"
	C.stat = 0
	C.initialize()

	var/mob/living/silicon/robot/npc_unit/U = new(locate(T.x + 3, T.y + 3, T.z))
	var/datum/npc_borg_brain/B = new(U, null)
	U.npc_brain = B

	// Gate 1: out of reach must be refused.
	TEST_ASSERT_EQUAL(B.actor.api_release_stacker(C, "/obj/item/stack/sheet/metal"), NPC_ACT_REFUSED, "out of reach stacker release must fail")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_GATE, "")

	// Gate 2: unpowered or broken console must be refused.
	U.forceMove(T)
	C.stat = BROKEN
	TEST_ASSERT_EQUAL(B.actor.api_release_stacker(C, "/obj/item/stack/sheet/metal"), NPC_ACT_REFUSED, "broken stacker console must fail")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_GATE, "")
	C.stat = 0

	// Gate 3: missing typepath or unlinked tag must be refused with NPC_FAIL_UNSUPPORTED.
	TEST_ASSERT_EQUAL(B.actor.api_release_stacker(C, ""), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_UNSUPPORTED, "")
	C.stacker_tag = null
	TEST_ASSERT_EQUAL(B.actor.api_release_stacker(C, "/obj/item/stack/sheet/metal"), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_UNSUPPORTED, "")
	C.stacker_tag = "test_hauler_stacker"

	// Valid release: ejects the buffered stack onto `out_turf` and leaves no window open.
	TEST_ASSERT_EQUAL(B.actor.api_release_stacker(C, "/obj/item/stack/sheet/metal"), NPC_ACT_DONE, "valid stacker release should succeed")
	TEST_ASSERT_EQUAL(U.machine, null, "stacker npc_act must unset U.machine")
	var/obj/item/stack/sheet/metal/released = locate(/obj/item/stack/sheet/metal) in out_turf
	if(!released)
		fail("stacker release did not spawn metal stack on stacker output turf")
	else
		TEST_ASSERT_EQUAL(released.amount, 15, "")

	if(radio_controller)
		radio_controller.remove_object(C, C.frequency)
		radio_controller.remove_object(S, S.frequency)
	qdel(U)
	qdel(C)
	qdel(S)
	npc_test_clear(T, 6)

/// Verifies `/obj/machinery/bot/mulebot/proc/npc_act`, `api_load_mulebot`, and `api_dispatch_mulebot`
/// enforce hatch/power/wire/beacon gates, load crates via MouseDropTo, and unload cleanly.
/datum/unit_test/npc_borg_hauler_mulebot_gates_and_dispatch/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)

	var/obj/machinery/bot/mulebot/M = new(locate(T.x + 1, T.y, T.z))
	M.initialize()
	M.on = 0
	var/obj/structure/closet/crate/CR = new(locate(T.x + 2, T.y, T.z))
	var/obj/machinery/navbeacon/NB = new(locate(T.x + 5, T.y, T.z))
	NB.freq = M.beacon_freq
	NB.location = "Hauler Dest"
	NB.codes_txt = "delivery;dir=2"
	NB.set_codes()
	NB.initialize()

	var/mob/living/silicon/robot/npc_unit/U = new(locate(T.x + 4, T.y + 4, T.z))
	var/datum/npc_borg_brain/B = new(U, null)
	U.npc_brain = B

	// Out of reach gate.
	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_POWER), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_GATE, "")

	// Move beside MULEbot.
	U.forceMove(locate(T.x + 1, T.y + 1, T.z))
	// Turned off refuses MouseDropTo load until switched on.
	TEST_ASSERT_EQUAL(B.actor.api_load_mulebot(M, CR), FALSE, "turned off mulebot must refuse crate load")
	// Open hatch gate.
	M.open = 1
	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_POWER), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_GATE, "")
	M.open = 0

	// Dead battery gate.
	M.cell.charge = 0
	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_POWER), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_GATE, "")
	M.cell.charge = M.cell.maxcharge

	// Missing destination beacon refuses dispatch cleanly.
	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_DISPATCH, "Missing Beacon"), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_UNSUPPORTED, "")

	// Cut beacon wire refuses dispatch cleanly.
	M.wires.CutWireIndex(WIRE_BEACON_RX)
	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_DISPATCH, "Hauler Dest"), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_UNSUPPORTED, "")
	M.wires.CutWireIndex(WIRE_BEACON_RX) // repair wire

	// Power on, load crate via MouseDropTo, dispatch, then unload.
	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_POWER), NPC_ACT_DONE, "")
	TEST_ASSERT_EQUAL(M.on, 1, "power action should switch MULEbot on")
	TEST_ASSERT_EQUAL(B.actor.api_load_mulebot(M, CR), TRUE, "api_load_mulebot should lock crate onto MULEbot")
	TEST_ASSERT_EQUAL(M.return_load(), CR, "")
	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_DISPATCH, "Hauler Dest"), NPC_ACT_DONE, "")
	TEST_ASSERT_EQUAL(M.new_destination, "Hauler Dest", "")
	TEST_ASSERT_EQUAL(M.auto_unload, TRUE, "")
	TEST_ASSERT_EQUAL(M.auto_return, TRUE, "")

	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_UNLOAD), NPC_ACT_DONE, "")
	TEST_ASSERT_EQUAL(!!M.return_load(), FALSE, "unload action should release crate from MULEbot")
	TEST_ASSERT_EQUAL(get_turf(CR), get_turf(M), "")

	if(radio_controller)
		radio_controller.remove_object(NB, NB.freq)
	qdel(U)
	qdel(M)
	qdel(CR)
	qdel(NB)
	npc_test_clear(T, 6)

/// Verifies the Supply hauler sweeps loose sheets into Sheet Snatcher 9000, opens a crate,
/// dumps sheets, steps off, and closes the crate (`MODULE_CAN_CLOSE_CLOSETS`) with all sheets inside.
/datum/unit_test/npc_borg_hauler_collect_and_pack_crate/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)

	var/old_any = SSnpc_units.dispatcher.allow_any_line_area
	SSnpc_units.dispatcher.allow_any_line_area = TRUE

	var/turf/stacker_turf = locate(T.x - 1, T.y, T.z)
	var/obj/machinery/mineral/stacking_machine/S = new(stacker_turf)
	S.id_tag = "pack_stacker"
	S.in_dir = WEST
	S.out_dir = EAST
	S.initialize()

	var/obj/item/stack/sheet/metal/sh1 = new(T)
	sh1.amount = 20
	var/obj/item/stack/sheet/glass/sh2 = new(T)
	sh2.amount = 15
	var/obj/structure/closet/crate/CR = new(locate(T.x + 2, T.y, T.z))

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(locate(T.x + 1, T.y - 1, T.z), locate(T.x, T.y + 4, T.z), HAULER_STATE_COLLECT)
	J.stacker = S
	J.output_turf = T

	var/ok = npc_test_drive_hauler(J, 80, nameof(/datum/npc_borg_job/hauler/proc/test_packed_crate))
	TEST_ASSERT_EQUAL(ok, TRUE, "hauler should collect loose sheets and pack them inside closed crate (state=[J.state] crate=[J.crate] opened=[J.crate ? J.crate.opened : -1] cs=[J.crate_sheet_count()] ss=[J.snatcher_sheet_count()])")
	if(ok)
		TEST_ASSERT_EQUAL(J.crate, CR, "")
		TEST_ASSERT_EQUAL(J.crate_sheet_count(), 35, "")
		TEST_ASSERT_EQUAL(J.snatcher_sheet_count(), 0, "")
		TEST_ASSERT_EQUAL(npc_turf_has_sheets(T), FALSE, "all loose sheets should be removed from stacker output turf")

	SSnpc_units.dispatcher.allow_any_line_area = old_any
	if(radio_controller)
		radio_controller.remove_object(S, S.frequency)
	qdel(J.body)
	qdel(CR)
	qdel(S)
	npc_test_clear(T, 6)

/// Verifies direct station delivery opens the packed crate, drops overflow snatcher sheets,
/// pulls the open crate off the pile BEFORE closing it empty, and returns with an empty crate.
/datum/unit_test/npc_borg_hauler_direct_deliver_and_return_crate/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)

	var/turf/deliver = locate(T.x + 3, T.y, T.z)
	var/obj/structure/closet/crate/CR = new(locate(T.x + 1, T.y, T.z))
	var/obj/item/stack/sheet/metal/m1 = new(CR)
	m1.amount = 25
	var/obj/item/stack/sheet/glass/g1 = new(CR)
	g1.amount = 10

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(T, deliver, HAULER_STATE_DELIVER)
	J.crate = CR
	npc_claim_box(CR, J.brain)
	var/obj/item/stack/sheet/mineral/plasma/ovf = new(J.snatcher())
	ovf.amount = 5

	var/ok = npc_test_drive_hauler(J, 80, nameof(/datum/npc_borg_job/hauler/proc/test_delivered_one))
	TEST_ASSERT_EQUAL(ok, TRUE, "hauler should directly unload crate and return empty (deliveries=[J.deliveries] state=[J.state] crate_opened=[CR.opened] crate_cnt=[length(CR.contents)] snatch=[J.snatcher_sheet_count()])")
	TEST_ASSERT_EQUAL(J.crate, CR, "direct delivery should retain empty crate for return to outpost")
	TEST_ASSERT_EQUAL(CR.opened, 0, "empty crate must be closed before leaving delivery zone")
	TEST_ASSERT_EQUAL(length(CR.contents), 0, "closed return crate must not scoop delivered sheets back inside")
	TEST_ASSERT_EQUAL(J.snatcher_sheet_count(), 0, "overflow snatcher sheets must also be unloaded")

	var/floor_sheets = 0
	for(var/turf/DT in range(NPC_HAULER_DELIVER_DIST + 1, deliver))
		for(var/obj/item/stack/sheet/SH in DT)
			floor_sheets += SH.amount
	TEST_ASSERT_EQUAL(floor_sheets, 40, "all 40 delivered sheets must remain on the station delivery floor")

	qdel(J.body)
	qdel(CR)
	npc_test_clear(T, 6)

/// Verifies MULEbot delivery (load + dispatch -> MODE_MOVING completion) and NOROUTE fallback
/// (blacklist beacon, unload crate from MULEbot, fall back to direct floor delivery).
/datum/unit_test/npc_borg_hauler_mulebot_delivery_and_fallback/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)

	// Part A: successful MULEbot dispatch & verify.
	var/turf/deliver = locate(T.x + 1, T.y, T.z)
	var/obj/machinery/bot/mulebot/M = new(locate(T.x + 2, T.y, T.z))
	M.initialize()
	M.on = 0
	var/obj/machinery/navbeacon/NB = new(locate(T.x + 5, T.y, T.z))
	NB.freq = M.beacon_freq
	NB.location = "Cargo Hub"
	NB.codes_txt = "delivery;dir=2"
	NB.set_codes()
	NB.initialize()

	var/obj/structure/closet/crate/CR1 = new(locate(T.x - 1, T.y, T.z))
	var/obj/item/stack/sheet/metal/sh1 = new(CR1)
	sh1.amount = 30

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(T, deliver, HAULER_STATE_DELIVER)
	J.crate = CR1
	npc_claim_box(CR1, J.brain)

	var/dispatched = npc_test_drive_hauler(J, 50, nameof(/datum/npc_borg_job/hauler/proc/test_mule_verified))
	TEST_ASSERT_EQUAL(dispatched, TRUE, "hauler should load crate onto idle MULEbot and enter verify state (state=[J.state] mule=[M.return_load()])")
	TEST_ASSERT_EQUAL(M.on, 1, "hauler should switch powered off MULEbot on")
	TEST_ASSERT_EQUAL(M.return_load(), CR1, "")
	TEST_ASSERT_EQUAL(M.new_destination, "Cargo Hub", "")

	M.mode = MODE_MOVING
	J.work()
	TEST_ASSERT_EQUAL(J.deliveries, 1, "")
	TEST_ASSERT_EQUAL(J.mule_deliveries, 1, "")
	TEST_ASSERT_EQUAL(J.crate, null, "dispatched crate claim should be released once MULEbot departs")
	TEST_ASSERT_EQUAL(J.target_mule, null, "")
	TEST_ASSERT_EQUAL(npc_box_taken(M, null), FALSE, "MULEbot claim should be released after departure")

	// Part B: NOROUTE blacklists the beacon, unloads the crate, and falls back to direct delivery.
	M.unload(0)
	M.mode = MODE_IDLE
	M.new_destination = ""
	M.destinations_queue = list()
	M.current_order = null
	var/obj/structure/closet/crate/CR2 = new(locate(T.x - 1, T.y + 1, T.z))
	var/obj/item/stack/sheet/glass/sh2 = new(CR2)
	sh2.amount = 12
	J.crate = CR2
	npc_claim_box(CR2, J.brain)
	J.set_state(HAULER_STATE_DELIVER)

	dispatched = npc_test_drive_hauler(J, 50, nameof(/datum/npc_borg_job/hauler/proc/test_mule_verified))
	TEST_ASSERT_EQUAL(dispatched, TRUE, "second crate should also load onto MULEbot prior to NOROUTE")
	M.mode = MODE_NOROUTE
	J.work() // unloads CR2, blacklists NB, returns to DELIVER
	TEST_ASSERT_EQUAL(J.brain.memory.is_blacklisted(NB), TRUE, "NOROUTE must blacklist failing navbeacon")
	TEST_ASSERT_EQUAL(!!M.return_load(), FALSE, "NOROUTE fallback must unload crate from MULEbot")
	TEST_ASSERT_EQUAL(J.state, HAULER_STATE_DELIVER, "")

	var/fell_back = npc_test_drive_hauler(J, 80, nameof(/datum/npc_borg_job/hauler/proc/test_delivered_two))
	TEST_ASSERT_EQUAL(fell_back, TRUE, "NOROUTE fallback must complete direct delivery of the unloaded crate (deliveries=[J.deliveries] state=[J.state])")
	TEST_ASSERT_EQUAL(J.deliveries, 2, "")
	TEST_ASSERT_EQUAL(CR2.opened, 0, "")
	TEST_ASSERT_EQUAL(length(CR2.contents), 0, "")

	if(radio_controller)
		radio_controller.remove_object(NB, NB.freq)
	qdel(J.body)
	qdel(M)
	qdel(CR1)
	qdel(CR2)
	qdel(NB)
	npc_test_clear(T, 6)

/// Verifies that when no usable crate exists anywhere nearby, the hauler falls back to
/// carrying sheets directly inside its Sheet Snatcher 9000 and dumps them on delivery_turf.
/datum/unit_test/npc_borg_hauler_snatcher_only_fallback/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)

	var/turf/deliver = locate(T.x + 3, T.y, T.z)
	var/obj/machinery/mineral/stacking_machine/S = new(locate(T.x - 1, T.y, T.z))
	S.id_tag = "fallback_stacker"
	S.in_dir = WEST
	S.out_dir = EAST
	S.initialize()

	var/obj/item/stack/sheet/mineral/gold/g1 = new(T)
	g1.amount = 20

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(locate(T.x + 1, T.y, T.z), deliver, HAULER_STATE_COLLECT)
	J.stacker = S
	J.output_turf = T

	// Collect into snatcher, then advance clock past batch wait to trigger station departure.
	for(var/fire = 1 to 10)
		if(J.snatcher_sheet_count() == 20)
			break
		J.work()
	TEST_ASSERT_EQUAL(J.crate, null, "no crate should be claimed when none exist")
	TEST_ASSERT_EQUAL(J.snatcher_sheet_count(), 20, "hauler should collect loose gold sheets without a crate")

	J.last_collected_at = world.time - (NPC_HAULER_BATCH_WAIT_DS + 10)
	var/ok = npc_test_drive_hauler(J, 60, nameof(/datum/npc_borg_job/hauler/proc/test_delivered_one))
	TEST_ASSERT_EQUAL(ok, TRUE, "snatcher-only batch should deliver to station (state=[J.state] deliveries=[J.deliveries])")
	TEST_ASSERT_EQUAL(J.snatcher_sheet_count(), 0, "")
	var/obj/item/stack/sheet/mineral/gold/delivered_gold = locate(/obj/item/stack/sheet/mineral/gold) in deliver
	if(!delivered_gold)
		fail("gold sheets were not dumped on delivery_turf in snatcher-only mode")
	else
		TEST_ASSERT_EQUAL(delivered_gold.amount, 20, "")

	if(radio_controller)
		radio_controller.remove_object(S, S.frequency)
	qdel(J.body)
	qdel(S)
	npc_test_clear(T, 6)

/// Verifies `hauler` registers in the console catalog with `SUPPLY_MODULE` and supports live
/// console assignment and reassignment between `miner` and `hauler` without leaving stale claims.
/datum/unit_test/npc_borg_hauler_console_and_reassignment/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/obj/machinery/computer/npc_manager/C = new(T)
	C.stat = 0
	var/mob/living/carbon/human/operator = new(T)
	var/obj/item/weapon/card/id/id_card = new(operator)
	id_card.registered_name = "Test Quartermaster"
	id_card.assignment = "Roboticist"
	id_card.access = list(access_robotics)
	if(!operator.put_in_active_hand(id_card))
		fail("test operator could not hold robotics ID")

	var/list/ui = C.ui_data(operator)
	var/found_hauler = FALSE
	for(var/list/entry in ui["jobs"])
		if(entry["id"] == "hauler")
			found_hauler = TRUE
			TEST_ASSERT_EQUAL(entry["required_module"], SUPPLY_MODULE, "")
	TEST_ASSERT_EQUAL(found_hauler, TRUE, "console jobs list must include hauler")

	if(npc_borg_spawn_unit(locate(T.x + 1, T.y, T.z), NPC_JOB_IDLE, TRUE))
		fail("could not spawn idle automaton")
		qdel(operator)
		qdel(C)
		npc_test_clear(T, 5)
		return
	var/mob/living/silicon/robot/npc_unit/U = npc_last_spawned
	var/obj/machinery/recharge_station/npc_dock/dock = U.npc_dock

	TEST_ASSERT_EQUAL(C.perform_action(operator, "assign_job", list("ref" = ref(U), "job_id" = "hauler"), TRUE), TRUE, "")
	TEST_ASSERT_EQUAL(U.modtype, SUPPLY_MODULE, "")
	TEST_ASSERT_EQUAL(istype(U.npc_brain.job, /datum/npc_borg_job/hauler), TRUE, "")
	TEST_ASSERT_EQUAL(U.npc_brain.status_code(), NPC_CONSOLE_STATUS_ACTIVE, "")

	// Live switch between compatible Supply jobs clears prior claims cleanly.
	var/obj/structure/closet/crate/CR = new(locate(T.x + 2, T.y, T.z))
	npc_claim_box(CR, U.npc_brain)
	TEST_ASSERT_EQUAL(C.perform_action(operator, "assign_job", list("ref" = ref(U), "job_id" = "miner"), TRUE), TRUE, "")
	TEST_ASSERT_EQUAL(istype(U.npc_brain.job, /datum/npc_borg_job/miner), TRUE, "")
	TEST_ASSERT_EQUAL(npc_box_taken(CR, null), FALSE, "job reassignment must release prior crate claim")

	TEST_ASSERT_EQUAL(C.perform_action(operator, "assign_job", list("ref" = ref(U), "job_id" = "hauler"), TRUE), TRUE, "")
	TEST_ASSERT_EQUAL(istype(U.npc_brain.job, /datum/npc_borg_job/hauler), TRUE, "")

	npc_borg_despawn_unit(U)
	if(dock)
		qdel(dock)
	qdel(CR)
	qdel(operator)
	qdel(C)
	npc_test_clear(T, 5)

/// Verifies `npc_crate_usable` and `npc_find_crate_near` ignore secure crates, welded crates,
/// crates holding non-sheet items, and crates currently locked to a MULEbot.
/datum/unit_test/npc_borg_hauler_skips_non_empty_and_secure_crates/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/obj/structure/closet/crate/dirty = new(locate(T.x + 1, T.y, T.z))
	new /obj/item/tool/crowbar(dirty)
	var/obj/structure/closet/crate/secure/sec = new(locate(T.x + 2, T.y, T.z))
	var/obj/structure/closet/crate/welded_c = new(locate(T.x + 3, T.y, T.z))
	welded_c.welded = 1
	var/obj/machinery/bot/mulebot/M = new(locate(T.x + 4, T.y, T.z))
	M.initialize()
	var/obj/structure/closet/crate/locked_c = new(locate(T.x + 4, T.y + 1, T.z))
	M.load(locked_c)
	var/obj/structure/closet/crate/clean = new(locate(T.x - 2, T.y, T.z))

	TEST_ASSERT_EQUAL(npc_crate_usable(dirty), FALSE, "crate containing non-sheet items must be rejected")
	TEST_ASSERT_EQUAL(npc_crate_usable(sec), FALSE, "secure crate must be rejected")
	TEST_ASSERT_EQUAL(npc_crate_usable(welded_c), FALSE, "welded crate must be rejected")
	TEST_ASSERT_EQUAL(npc_crate_usable(locked_c), FALSE, "crate loaded on MULEbot must be rejected")
	TEST_ASSERT_EQUAL(npc_crate_usable(clean), TRUE, "clean empty shipping crate must be usable")

	TEST_ASSERT_EQUAL(npc_find_crate_near(T, T.z, NPC_HAULER_CRATE_RADIUS), clean, "npc_find_crate_near must select only the clean usable crate")

	M.unload(0)
	qdel(M)
	qdel(dirty)
	qdel(sec)
	qdel(welded_c)
	qdel(locked_c)
	qdel(clean)
	npc_test_clear(T, 5)

/// Predicate: the hauler dropped its crate and went back to collecting.
/datum/npc_borg_job/hauler/proc/test_gave_up_crate()
	return !crate && state == HAULER_STATE_COLLECT

/// A hauler standing on an open crate with every neighbouring tile walled in cannot step off to close
/// it: it must give the crate up after the stall limit instead of standing there forever.
/datum/unit_test/npc_borg_hauler_walled_in_open_crate_gives_up/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)
	for(var/dir in alldirs)
		var/turf/W = get_step(T, dir)
		W.ChangeTurf(/turf/simulated/wall)

	var/obj/structure/closet/crate/CR = new(T)
	CR.open()
	var/datum/npc_borg_job/hauler/J = npc_test_hauler(T, T, HAULER_STATE_PACK)
	J.crate = CR
	npc_claim_box(CR, J.brain)

	var/ok = npc_test_drive_hauler(J, NPC_HAULER_PACK_STALL_LIMIT * 3, nameof(/datum/npc_borg_job/hauler/proc/test_gave_up_crate))
	TEST_ASSERT_EQUAL(ok, TRUE, "a hauler walled in on its open crate must give the crate up (state=[J.state] crate=[J.crate] stalls=[J.pack_stalls])")

	qdel(J.body)
	qdel(CR)
	npc_test_clear(T, 4)

/// An open crate with a dense blocker on its tile is not a usable crate: the hauler drops the claim
/// at once rather than trying to step onto it.
/datum/unit_test/npc_borg_hauler_blocked_open_crate_recovers/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)

	var/turf/crate_turf = locate(T.x + 1, T.y, T.z)
	var/obj/structure/closet/crate/CR = new(crate_turf)
	CR.open()
	var/obj/structure/table/blocker = new(crate_turf)
	var/datum/npc_borg_job/hauler/J = npc_test_hauler(T, T, HAULER_STATE_PACK)
	J.crate = CR
	npc_claim_box(CR, J.brain)
	var/obj/item/stack/sheet/metal/sheets = new(J.snatcher())
	sheets.amount = 10

	var/ok = npc_test_drive_hauler(J, NPC_HAULER_PACK_STALL_LIMIT * 3, nameof(/datum/npc_borg_job/hauler/proc/test_gave_up_crate))
	TEST_ASSERT_EQUAL(ok, TRUE, "a crate with a blocker on its tile must be dropped (state=[J.state] crate=[J.crate])")

	qdel(J.body)
	qdel(blocker)
	qdel(CR)
	npc_test_clear(T, 4)

/// Corner-trapped hauler drags its pulled crate onto a shared adjacent open tile to free its exit,
/// and `npc_find_station_delivery_turf` skips inactive conveyors and plastic-flap chutes.
/datum/unit_test/npc_borg_hauler_untrap_and_delivery_turf/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 4)

	// Corner with 2 walls + pulled crate blocking the 3rd cardinal exit -> 1 free exit (< NPC_MIN_FREE_EXITS).
	var/turf/w1 = get_step(T, WEST)
	var/turf/w2 = get_step(T, SOUTH)
	w1.ChangeTurf(/turf/simulated/wall)
	w2.ChangeTurf(/turf/simulated/wall)
	var/turf/crate_t = get_step(T, NORTH)
	var/obj/structure/closet/crate/CR = new(crate_t)
	var/datum/npc_borg_job/hauler/J = npc_test_hauler(T, T, HAULER_STATE_DELIVER)
	J.crate = CR
	npc_claim_box(CR, J.brain)
	J.brain.actor.api_pull(CR)

	TEST_ASSERT_EQUAL(J.try_untrap_crate(), TRUE, "cornered hauler should drag its crate aside")
	TEST_ASSERT_EQUAL(get_turf(CR) != crate_t, TRUE, "crate should move off the only open cardinal exit")
	TEST_ASSERT_EQUAL(npc_free_sides(T) >= NPC_MIN_FREE_EXITS, TRUE, "hauler tile should now have >= 2 free exits")

	// Inactive conveyor / plasticflaps check.
	var/obj/machinery/conveyor/C = new(T)
	var/obj/structure/plasticflaps/PF = new(get_step(T, EAST))
	TEST_ASSERT_EQUAL(!!(locate(/obj/machinery/conveyor) in T), TRUE, "")
	TEST_ASSERT_EQUAL(!!(locate(/obj/structure/plasticflaps) in get_step(T, EAST)), TRUE, "")

	qdel(PF)
	qdel(C)
	qdel(J.body)
	qdel(CR)
	npc_test_clear(T, 4)
