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

/datum/npc_borg_job/hauler/proc/test_packed_crate()
	return crate && !crate.gcDestroyed && !crate.opened && crate_sheet_count() > 0 && snatcher_sheet_count() == 0

/datum/npc_borg_job/hauler/proc/test_delivered_one()
	return deliveries >= 1 && state == HAULER_STATE_TO_OUTPOST

/datum/npc_borg_job/hauler/proc/test_delivered_two()
	return deliveries >= 2 && state == HAULER_STATE_TO_OUTPOST

/datum/npc_borg_job/hauler/proc/test_mule_verified()
	return state == HAULER_STATE_MULE_VERIFY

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

	TEST_ASSERT_EQUAL(B.actor.api_release_stacker(C, "/obj/item/stack/sheet/metal"), NPC_ACT_REFUSED, "out of reach stacker release must fail")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_GATE, "")

	U.forceMove(T)
	C.stat = BROKEN
	TEST_ASSERT_EQUAL(B.actor.api_release_stacker(C, "/obj/item/stack/sheet/metal"), NPC_ACT_REFUSED, "broken stacker console must fail")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_GATE, "")
	C.stat = 0

	TEST_ASSERT_EQUAL(B.actor.api_release_stacker(C, ""), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_UNSUPPORTED, "")
	C.stacker_tag = null
	TEST_ASSERT_EQUAL(B.actor.api_release_stacker(C, "/obj/item/stack/sheet/metal"), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_UNSUPPORTED, "")
	C.stacker_tag = "test_hauler_stacker"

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

	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_POWER), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_GATE, "")

	U.forceMove(locate(T.x + 1, T.y + 1, T.z))
	TEST_ASSERT_EQUAL(B.actor.api_load_mulebot(M, CR), FALSE, "turned off mulebot must refuse crate load")
	M.open = 1
	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_POWER), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_GATE, "")
	M.open = 0

	M.cell.charge = 0
	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_POWER), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_GATE, "")
	M.cell.charge = M.cell.maxcharge

	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_DISPATCH, "Missing Beacon"), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_UNSUPPORTED, "")

	M.wires.CutWireIndex(WIRE_BEACON_RX)
	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_DISPATCH, "Hauler Dest"), NPC_ACT_REFUSED, "")
	TEST_ASSERT_EQUAL(B.actor.last_error_code, NPC_FAIL_UNSUPPORTED, "")
	M.wires.CutWireIndex(WIRE_BEACON_RX) // repair wire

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

/datum/unit_test/npc_borg_hauler_mulebot_delivery_and_fallback/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)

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

/datum/unit_test/npc_borg_hauler_console_and_reassignment/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/obj/machinery/computer/npc_console/manager/C = new(T)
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

/datum/npc_borg_job/hauler/proc/test_gave_up_crate()
	return !crate && state == HAULER_STATE_COLLECT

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

	var/turf/win_turf = locate(T.x + 2, T.y, T.z)
	var/obj/structure/closet/crate/CR_closed = new(win_turf)
	var/obj/structure/window/reinforced/W = new(win_turf)
	TEST_ASSERT_EQUAL(npc_find_crate_near(win_turf, T.z, 1), null, "npc_find_crate_near must skip closed crates on dense tiles")

	var/turf/door_turf = locate(T.x + 3, T.y, T.z)
	var/obj/structure/closet/crate/CR_door = new(door_turf)
	var/obj/machinery/door/airlock/D = new(door_turf)
	D.setDensity(TRUE)
	TEST_ASSERT_EQUAL(npc_crate_usable(CR_door), TRUE, "already-claimed closed crate on a closed door must remain usable")

	var/turf/vh_turf = locate(T.x - 1, T.y, T.z)
	var/obj/structure/closet/crate/CR_vh = new(vh_turf)
	var/mob/virtualhearer/VH = new(CR_vh)
	TEST_ASSERT_EQUAL(npc_find_crate_near(vh_turf, T.z, 0, null, FALSE, TRUE), CR_vh, "crate containing only a virtualhearer must count as empty")
	var/obj/item/stack/sheet/metal/vh_sheet = new(CR_vh)
	vh_sheet.amount = 5
	TEST_ASSERT_EQUAL(npc_crate_has_only_sheets(CR_vh), TRUE, "virtualhearer inside a sheet crate must be ignored")
	TEST_ASSERT_EQUAL(npc_crate_usable(CR_vh), TRUE, "sheet crate with a virtualhearer must remain usable")

	qdel(VH)
	qdel(vh_sheet)
	qdel(CR_vh)
	qdel(D)
	qdel(CR_door)
	qdel(W)
	qdel(CR_closed)
	qdel(J.body)
	qdel(blocker)
	qdel(CR)
	npc_test_clear(T, 4)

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

	var/obj/machinery/conveyor/C = new(T)
	var/obj/structure/plasticflaps/PF = new(get_step(T, EAST))
	TEST_ASSERT_EQUAL(!!(locate(/obj/machinery/conveyor) in T), TRUE, "")
	TEST_ASSERT_EQUAL(!!(locate(/obj/structure/plasticflaps) in get_step(T, EAST)), TRUE, "")

	qdel(PF)
	qdel(C)
	qdel(J.body)
	qdel(CR)
	npc_test_clear(T, 4)

/datum/unit_test/npc_borg_hauler_mulebot_setup_and_routing/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 7)

	var/obj/machinery/bot/mulebot/M = new(T)
	M.initialize()
	M.on = 0
	M.home_destination = ""

	var/obj/machinery/navbeacon/NB_qm1 = new(locate(T.x + 1, T.y, T.z))
	NB_qm1.freq = M.beacon_freq
	NB_qm1.location = "QM #1"
	NB_qm1.codes_txt = "delivery;dir=8"
	NB_qm1.set_codes()
	NB_qm1.initialize()

	var/obj/machinery/navbeacon/NB_qm2 = new(locate(T.x + 3, T.y, T.z))
	NB_qm2.freq = M.beacon_freq
	NB_qm2.location = "QM #2"
	NB_qm2.codes_txt = "delivery;dir=8"
	NB_qm2.set_codes()
	NB_qm2.initialize()

	var/obj/machinery/navbeacon/NB_sci = new(locate(T.x + 4, T.y, T.z))
	NB_sci.freq = M.beacon_freq
	NB_sci.location = "Research Division"
	NB_sci.codes_txt = "delivery;dir=8"
	NB_sci.set_codes()
	NB_sci.initialize()

	var/obj/machinery/navbeacon/NB_mech = new(locate(T.x + 5, T.y, T.z))
	NB_mech.freq = M.beacon_freq
	NB_mech.location = "Mechanics"
	NB_mech.codes_txt = "delivery;dir=4"
	NB_mech.set_codes()
	NB_mech.initialize()

	var/obj/machinery/navbeacon/NB_med = new(locate(T.x + 6, T.y, T.z))
	NB_med.freq = M.beacon_freq
	NB_med.location = "Medbay"
	NB_med.codes_txt = "delivery;dir=4"
	NB_med.set_codes()
	NB_med.initialize()

	var/obj/machinery/navbeacon/NB_viro = null
	var/area/medical/virology/viro = locate(/area/medical/virology) in areas
	if(viro)
		for(var/turf/VT in viro.contents)
			if(VT.z == T.z && !VT.density && get_dist(M, VT) > NPC_MULE_MIN_DIST)
				NB_viro = new(VT)
				NB_viro.freq = M.beacon_freq
				NB_viro.location = "Medbay Virology"
				NB_viro.codes_txt = "delivery;dir=2"
				NB_viro.set_codes()
				NB_viro.initialize()
				break

	var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
	D.reset_hauler_rules()
	var/datum/npc_hauler_rule/med_rule = D.hauler_rules[1]

	var/list/seen_general = list()
	for(var/i = 1 to 4)
		var/obj/machinery/navbeacon/picked = npc_pick_mulebot_beacon(M, i, null, NPC_HAULER_MAT_OTHER)
		if(!picked)
			fail("general beacon selection returned null at index [i]")
			break
		TEST_ASSERT_EQUAL(picked != NB_med, TRUE, "general delivery must not pick Medbay")
		if(NB_viro)
			TEST_ASSERT_EQUAL(picked != NB_viro, TRUE, "general delivery must not pick Virology")
		seen_general.Add(picked)
	if(length(seen_general) == 4)
		TEST_ASSERT_EQUAL((NB_sci in seen_general), TRUE, "general rotation must include Science beacon")
		TEST_ASSERT_EQUAL((NB_mech in seen_general), TRUE, "general rotation must include Mechanics beacon")
		TEST_ASSERT_EQUAL(seen_general[1] != seen_general[2], TRUE, "Science and Mechanics should alternate")

	TEST_ASSERT_EQUAL(npc_pick_mulebot_beacon(M, 1, null, /obj/item/stack/sheet/mineral/plasma), NB_med, "plasma delivery must select Medbay beacon")
	var/datum/npc_memory/mem = new()
	mem.note_unreachable(NB_med)
	TEST_ASSERT_EQUAL(npc_pick_mulebot_beacon(M, 1, mem, /obj/item/stack/sheet/mineral/plasma, med_rule), null, "forced Medical plasma delivery must return null when Medbay beacon is blacklisted")
	TEST_ASSERT_EQUAL(npc_pick_mulebot_beacon(M, 1, mem, /obj/item/stack/sheet/mineral/plasma), NB_sci, "plasma delivery must roll over to Science when Medbay beacon is blacklisted")
	qdel(mem)
	D.reset_hauler_rules()

	var/mob/living/silicon/robot/npc_unit/U = new(locate(T.x, T.y + 1, T.z))
	var/datum/npc_borg_brain/B = new(U, null)
	U.npc_brain = B

	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_DISPATCH, "Research Division"), NPC_ACT_DONE, "dispatch should succeed with blank home_destination")
	TEST_ASSERT_EQUAL(M.home_destination, "QM #1", "dispatch must configure blank home_destination to nearest Cargo beacon")
	TEST_ASSERT_EQUAL(M.auto_unload, TRUE, "")
	TEST_ASSERT_EQUAL(M.auto_return, TRUE, "")
	TEST_ASSERT_EQUAL(M.on, 1, "")

	M.home_destination = "QM #2"
	TEST_ASSERT_EQUAL(B.actor.api_dispatch_mulebot(M, NPC_MULE_ACT_DISPATCH, "Mechanics"), NPC_ACT_DONE, "")
	TEST_ASSERT_EQUAL(M.home_destination, "QM #2", "dispatch must preserve an existing valid home_destination")

	if(radio_controller)
		radio_controller.remove_object(NB_qm1, NB_qm1.freq)
		radio_controller.remove_object(NB_qm2, NB_qm2.freq)
		radio_controller.remove_object(NB_sci, NB_sci.freq)
		radio_controller.remove_object(NB_mech, NB_mech.freq)
		radio_controller.remove_object(NB_med, NB_med.freq)
		if(NB_viro)
			radio_controller.remove_object(NB_viro, NB_viro.freq)
	qdel(U)
	qdel(M)
	qdel(NB_qm1)
	qdel(NB_qm2)
	qdel(NB_sci)
	qdel(NB_mech)
	qdel(NB_med)
	if(NB_viro)
		qdel(NB_viro)
	npc_test_clear(T, 7)

/datum/unit_test/npc_borg_hauler_plasma_separation_and_medical_delivery/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 7)

	var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
	D.reset_hauler_rules()
	var/datum/npc_hauler_rule/med_rule = D.hauler_rules[1]

	// 1. Mixed stacker pile must never mix plasma and non-plasma into the same batch/crate.
	var/obj/machinery/mineral/stacking_machine/S = new(locate(T.x - 1, T.y, T.z))
	S.id_tag = "plasma_sep_stacker"
	S.in_dir = WEST
	S.out_dir = EAST
	S.initialize()

	var/obj/item/stack/sheet/metal/m_pile = new(T)
	m_pile.amount = 20
	var/obj/item/stack/sheet/mineral/plasma/p_pile = new(T)
	p_pile.amount = 10
	var/obj/structure/closet/crate/CR = new(locate(T.x + 2, T.y, T.z))

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(locate(T.x + 1, T.y - 1, T.z), locate(T.x, T.y + 4, T.z), HAULER_STATE_COLLECT)
	J.stacker = S
	J.output_turf = T

	var/packed = npc_test_drive_hauler(J, 80, nameof(/datum/npc_borg_job/hauler/proc/test_packed_crate))
	TEST_ASSERT_EQUAL(packed, TRUE, "hauler should pack one separated sheet batch (state=[J.state] cs=[J.crate_sheet_count()] ss=[J.snatcher_sheet_count()])")
	if(packed)
		var/c_metal = J.crate_sheet_count(NPC_HAULER_MAT_OTHER)
		var/c_plasma = J.crate_sheet_count(/obj/item/stack/sheet/mineral/plasma)
		TEST_ASSERT_EQUAL(c_metal == 20 && c_plasma == 0, TRUE, "first batch should pack only metal (metal=[c_metal] plasma=[c_plasma])")
		var/obj/item/stack/sheet/mineral/plasma/left_plasma = locate(/obj/item/stack/sheet/mineral/plasma) in T
		TEST_ASSERT_EQUAL(!!left_plasma, TRUE, "plasma sheets must remain separated on stacker output turf")
		if(left_plasma)
			TEST_ASSERT_EQUAL(left_plasma.amount, 10, "")

	// 2. Plasma crate via MULEbot must route to Medbay, configure blank home, and preserve mule_dest_index.
	var/turf/deliver = locate(T.x, T.y + 4, T.z)
	var/turf/med_spot = locate(T.x - 3, T.y + 4, T.z)
	var/obj/machinery/bot/mulebot/M = new(locate(T.x + 1, T.y + 4, T.z))
	M.initialize()
	M.on = 0
	M.home_destination = ""

	var/obj/machinery/navbeacon/NB_qm = new(locate(T.x + 2, T.y + 4, T.z))
	NB_qm.freq = M.beacon_freq
	NB_qm.location = "QM #1"
	NB_qm.codes_txt = "delivery;dir=8"
	NB_qm.set_codes()
	NB_qm.initialize()

	var/obj/machinery/navbeacon/NB_sci = new(locate(T.x + 4, T.y + 4, T.z))
	NB_sci.freq = M.beacon_freq
	NB_sci.location = "Research Division"
	NB_sci.codes_txt = "delivery;dir=8"
	NB_sci.set_codes()
	NB_sci.initialize()

	var/obj/machinery/navbeacon/NB_med = new(locate(T.x + 5, T.y + 4, T.z))
	NB_med.freq = M.beacon_freq
	NB_med.location = "Medbay"
	NB_med.codes_txt = "delivery;dir=4"
	NB_med.set_codes()
	NB_med.initialize()

	var/obj/structure/closet/crate/CR_p = new(locate(T.x - 1, T.y + 4, T.z))
	var/obj/item/stack/sheet/mineral/plasma/p_crate = new(CR_p)
	p_crate.amount = 10

	if(J.crate)
		npc_release_box(J.crate, J.brain)
	J.crate = CR_p
	npc_claim_box(CR_p, J.brain)
	J.delivery_turf = deliver
	J.medical_delivery_turf = med_spot
	J.body.forceMove(deliver)
	J.mule_dest_index = 2
	J.set_state(HAULER_STATE_DELIVER)

	var/dispatched = npc_test_drive_hauler(J, 50, nameof(/datum/npc_borg_job/hauler/proc/test_mule_verified))
	TEST_ASSERT_EQUAL(dispatched, TRUE, "plasma crate should dispatch via MULEbot (state=[J.state] mule=[M.return_load()])")
	TEST_ASSERT_EQUAL(M.new_destination, "Medbay", "plasma crate must target Medbay beacon")
	TEST_ASSERT_EQUAL(M.home_destination, "QM #1", "plasma MULEbot dispatch must configure blank home_destination")
	M.mode = MODE_MOVING
	J.work()
	TEST_ASSERT_EQUAL(J.mule_dest_index, 2, "plasma MULEbot delivery must not advance Science/Mechanics rotation index")
	TEST_ASSERT_EQUAL(med_rule.delivered, 10, "plasma MULEbot delivery must credit Medical rule")
	var/datum/npc_hauler_rule/next_r = D.hauler_next_finite_rule(/obj/item/stack/sheet/mineral/plasma)
	TEST_ASSERT_EQUAL(next_r && next_r.location == NPC_HAULER_LOC_SCIENCE, TRUE, "full Medical rule must roll over to Science")

	// 3. Direct plasma delivery with no MULEbot targets medical_delivery_turf.
	med_rule.delivered = 0
	if(radio_controller)
		radio_controller.remove_object(NB_med, NB_med.freq)
	qdel(NB_med)
	M.unload(0)
	qdel(M)

	var/obj/item/stack/sheet/mineral/plasma/p_direct = new(J.snatcher())
	p_direct.amount = 8
	J.body.forceMove(deliver)
	J.set_state(HAULER_STATE_DELIVER)

	var/delivered = npc_test_drive_hauler(J, 60, nameof(/datum/npc_borg_job/hauler/proc/test_delivered_two))
	TEST_ASSERT_EQUAL(delivered, TRUE, "plasma snatcher batch should deliver directly to medical_delivery_turf (deliveries=[J.deliveries] state=[J.state])")
	TEST_ASSERT_EQUAL(med_rule.delivered, 8, "direct Medical plasma delivery must credit Medical rule")
	var/obj/item/stack/sheet/mineral/plasma/at_med = locate(/obj/item/stack/sheet/mineral/plasma) in med_spot
	TEST_ASSERT_EQUAL(!!at_med, TRUE, "plasma must be dropped at medical_delivery_turf")
	if(at_med)
		TEST_ASSERT_EQUAL(at_med.amount, 8, "")

	// 4. Walled-off medical_delivery_turf blacklists it and falls back to Cargo delivery_turf.
	med_rule.delivered = 0
	for(var/dir in alldirs)
		var/turf/W = get_step(med_spot, dir)
		if(W)
			W.ChangeTurf(/turf/simulated/wall)
	var/obj/item/stack/sheet/mineral/plasma/p_fallback = new(J.snatcher())
	p_fallback.amount = 6
	J.body.forceMove(deliver)
	J.set_state(HAULER_STATE_DELIVER)

	var/fell_back = FALSE
	var/datum/npc_actor/act = J.brain.actor
	act.in_tick = TRUE
	for(var/fire = 1 to 60)
		if(J.deliveries >= 3 && J.state == HAULER_STATE_TO_OUTPOST)
			fell_back = TRUE
			break
		act.paths_this_think = 0
		if(act.walking)
			act.step_path(NPC_STEPS_PER_TICK)
		else
			J.work()
			if(length(SSnpc_units.path_queue))
				npc_test_serve_queue()
	act.in_tick = FALSE
	TEST_ASSERT_EQUAL(fell_back, TRUE, "unreachable medical_delivery_turf must fall back cleanly to Cargo delivery_turf (deliveries=[J.deliveries] state=[J.state])")
	TEST_ASSERT_EQUAL(J.brain.memory.is_blacklisted(med_spot), TRUE, "unreachable medical_delivery_turf must be blacklisted")
	var/obj/item/stack/sheet/mineral/plasma/at_cargo = locate(/obj/item/stack/sheet/mineral/plasma) in deliver
	TEST_ASSERT_EQUAL(!!at_cargo, TRUE, "fallback plasma must land on Cargo delivery_turf")
	if(at_cargo)
		TEST_ASSERT_EQUAL(at_cargo.amount, 6, "")

	D.reset_hauler_rules()
	if(radio_controller)
		radio_controller.remove_object(NB_qm, NB_qm.freq)
		radio_controller.remove_object(NB_sci, NB_sci.freq)
		radio_controller.remove_object(S, S.frequency)
	qdel(J.body)
	qdel(CR)
	qdel(CR_p)
	qdel(NB_qm)
	qdel(NB_sci)
	qdel(S)
	npc_test_clear(T, 7)

/datum/unit_test/npc_borg_hauler_console_delivery_setup/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 7)

	var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
	D.reset_hauler_rules()

	var/obj/machinery/computer/npc_console/manager/C = new(T)
	C.stat = 0
	var/mob/living/carbon/human/unauth = new(T)
	var/mob/living/carbon/human/operator = new(T)
	var/obj/item/weapon/card/id/id_card = new(operator)
	id_card.access = list(access_qm)
	operator.wear_id = id_card

	var/obj/machinery/bot/mulebot/M = new(T)
	M.initialize()
	var/obj/machinery/navbeacon/NB_qm = new(locate(T.x + 1, T.y, T.z))
	NB_qm.freq = M.beacon_freq
	NB_qm.location = "QM #1"
	NB_qm.codes_txt = "delivery;dir=8"
	NB_qm.set_codes()
	NB_qm.initialize()

	var/obj/machinery/navbeacon/NB_sci = new(locate(T.x + 3, T.y, T.z))
	NB_sci.freq = M.beacon_freq
	NB_sci.location = "Research Division"
	NB_sci.codes_txt = "delivery;dir=8"
	NB_sci.set_codes()
	NB_sci.initialize()

	var/obj/machinery/navbeacon/NB_bridge = new(locate(T.x + 4, T.y, T.z))
	NB_bridge.freq = M.beacon_freq
	NB_bridge.location = "Bridge"
	NB_bridge.codes_txt = "delivery;dir=1"
	NB_bridge.set_codes()
	NB_bridge.initialize()

	var/obj/machinery/navbeacon/NB_hydro = new(locate(T.x + 5, T.y, T.z))
	NB_hydro.freq = M.beacon_freq
	NB_hydro.location = "Hydroponics"
	NB_hydro.codes_txt = "delivery;dir=2"
	NB_hydro.set_codes()
	NB_hydro.initialize()

	var/list/ui = C.ui_data(operator)
	TEST_ASSERT_EQUAL(length(ui["hauler_rules"]), 5, "ui_data must expose 5 default delivery rules")
	TEST_ASSERT_EQUAL(ui["hauler_limit_max"], NPC_HAULER_LIMIT_MAX, "")
	var/list/mat_ids = list()
	for(var/list/m in ui["hauler_materials"])
		mat_ids.Add(m["id"])
	TEST_ASSERT_EQUAL((NPC_HAULER_MAT_OTHER in mat_ids), TRUE, "")
	TEST_ASSERT_EQUAL(("/obj/item/stack/sheet/metal" in mat_ids), TRUE, "")
	TEST_ASSERT_EQUAL(("/obj/item/stack/sheet/glass/glass" in mat_ids), TRUE, "")
	TEST_ASSERT_EQUAL(("/obj/item/stack/sheet/mineral/plasma" in mat_ids), TRUE, "")
	TEST_ASSERT_EQUAL(("/obj/item/stack/sheet/mineral/gold" in mat_ids), TRUE, "")
	var/list/loc_ids = list()
	for(var/list/l in ui["hauler_locations"])
		loc_ids.Add(l["id"])
	TEST_ASSERT_EQUAL((NPC_HAULER_LOC_MEDICAL in loc_ids), TRUE, "")
	TEST_ASSERT_EQUAL(("Bridge" in loc_ids), TRUE, "live Bridge beacon must appear in locations")
	TEST_ASSERT_EQUAL(("Hydroponics" in loc_ids), TRUE, "live Hydroponics beacon must appear in locations")

	// Unauthorized access checks.
	TEST_ASSERT_EQUAL(C.perform_action(unauth, "hauler_add_rule", list("material" = "/obj/item/stack/sheet/mineral/gold", "location" = "Bridge", "limit" = 15)), FALSE, "")
	TEST_ASSERT_EQUAL(C.perform_action(unauth, "hauler_remove_rule", list("rule_id" = 1)), FALSE, "")
	TEST_ASSERT_EQUAL(C.perform_action(unauth, "hauler_move_rule", list("rule_id" = 1, "dir" = "down")), FALSE, "")
	TEST_ASSERT_EQUAL(C.perform_action(unauth, "hauler_set_rule_limit", list("rule_id" = 1, "limit" = 0)), FALSE, "")
	TEST_ASSERT_EQUAL(C.perform_action(unauth, "hauler_reset_counts", list()), FALSE, "")
	TEST_ASSERT_EQUAL(C.perform_action(unauth, "hauler_reset_defaults", list()), FALSE, "")

	// Add custom rules: Gold -> Bridge (15), Glass -> Hydroponics (Unlimited).
	TEST_ASSERT_EQUAL(C.perform_action(operator, "hauler_add_rule", list("material" = "/obj/item/stack/sheet/mineral/gold", "location" = "Bridge", "limit" = 15)), TRUE, "")
	TEST_ASSERT_EQUAL(C.perform_action(operator, "hauler_add_rule", list("material" = "/obj/item/stack/sheet/glass/glass", "location" = "Hydroponics", "unlimited" = TRUE)), TRUE, "")
	var/datum/npc_hauler_rule/gold_rule = D.hauler_rules[6]
	var/datum/npc_hauler_rule/glass_rule = D.hauler_rules[7]
	TEST_ASSERT_EQUAL(gold_rule.limit, 15, "")
	TEST_ASSERT_EQUAL(glass_rule.limit, NPC_HAULER_LIMIT_UNLIMITED, "")

	// Mixed Metal + Gold separates Gold into its own batch and caps collection at 15 sheets.
	var/turf/out_t = locate(T.x - 2, T.y + 3, T.z)
	var/obj/machinery/mineral/stacking_machine/S = new(locate(out_t.x - 1, out_t.y, out_t.z))
	S.id_tag = "rule_setup_stacker"
	S.in_dir = WEST
	S.out_dir = EAST
	S.initialize()
	var/obj/item/stack/sheet/mineral/gold/g1 = new(out_t)
	g1.amount = 15
	var/obj/item/stack/sheet/metal/m1 = new(out_t)
	m1.amount = 20
	var/obj/item/stack/sheet/mineral/gold/g2 = new(locate(out_t.x, out_t.y - 1, out_t.z))
	g2.amount = 10

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(locate(out_t.x + 1, out_t.y, out_t.z), locate(T.x, T.y + 3, T.z), HAULER_STATE_COLLECT)
	J.stacker = S
	J.output_turf = out_t
	J.work()
	TEST_ASSERT_EQUAL(J.snatcher_sheet_count(/obj/item/stack/sheet/mineral/gold), 15, "capped Gold collect must grab only 15 sheets (state=[J.state] err=[J.brain.actor.last_error])")
	TEST_ASSERT_EQUAL(J.snatcher_sheet_count(NPC_HAULER_MAT_OTHER), 0, "Metal on mixed tile must remain separate from Gold")
	TEST_ASSERT_EQUAL(!!(locate(/obj/item/stack/sheet/metal) in out_t), TRUE, "")
	J.work()
	TEST_ASSERT_EQUAL(J.state, HAULER_STATE_TO_STATION, "meeting Gold limit must dispatch immediately")

	// Routing checks: Gold -> Bridge until full, then overflow null in Cargo; Glass -> Hydroponics.
	var/list/out_r = list()
	TEST_ASSERT_EQUAL(npc_pick_mulebot_beacon(M, 1, null, /obj/item/stack/sheet/mineral/gold, null, out_r), NB_bridge, "Gold must route to Bridge")
	TEST_ASSERT_EQUAL(out_r["rule"], gold_rule, "")
	TEST_ASSERT_EQUAL(npc_pick_mulebot_beacon(M, 1, null, /obj/item/stack/sheet/glass/glass), NB_hydro, "Glass must route to Hydroponics")
	D.record_hauler_rule_delivery(gold_rule.id, 15)
	TEST_ASSERT_EQUAL(gold_rule.delivered, 15, "")
	TEST_ASSERT_EQUAL(npc_pick_mulebot_beacon(M, 1, null, /obj/item/stack/sheet/mineral/gold), null, "full Gold rule in Cargo must overflow to Cargo direct delivery")

	// Reorder, clamp, unlimited, remove, reset counts, reset defaults.
	TEST_ASSERT_EQUAL(C.perform_action(operator, "hauler_move_rule", list("rule_id" = glass_rule.id, "dir" = "up")), TRUE, "")
	TEST_ASSERT_EQUAL(D.hauler_rules[6], glass_rule, "")
	TEST_ASSERT_EQUAL(C.perform_action(operator, "hauler_set_rule_limit", list("rule_id" = gold_rule.id, "limit" = 9999)), TRUE, "")
	TEST_ASSERT_EQUAL(gold_rule.limit, NPC_HAULER_LIMIT_MAX, "")
	TEST_ASSERT_EQUAL(C.perform_action(operator, "hauler_set_rule_limit", list("rule_id" = gold_rule.id, "unlimited" = TRUE)), TRUE, "")
	TEST_ASSERT_EQUAL(gold_rule.limit, NPC_HAULER_LIMIT_UNLIMITED, "")
	TEST_ASSERT_EQUAL(C.perform_action(operator, "hauler_reset_counts", list()), TRUE, "")
	TEST_ASSERT_EQUAL(gold_rule.delivered, 0, "")
	TEST_ASSERT_EQUAL(C.perform_action(operator, "hauler_remove_rule", list("rule_id" = glass_rule.id)), TRUE, "")
	TEST_ASSERT_EQUAL(length(D.hauler_rules), 6, "")
	TEST_ASSERT_EQUAL(C.perform_action(operator, "hauler_reset_defaults", list()), TRUE, "")
	TEST_ASSERT_EQUAL(length(D.hauler_rules), 5, "")

	D.reset_hauler_rules()

	if(job_master && length(job_master.occupations))
		var/list/needs = D.department_needs()
		TEST_ASSERT_EQUAL(("Captain" in needs), FALSE, "department_needs must exclude non-automaton role Captain")
		TEST_ASSERT_EQUAL(("Assistant" in needs), FALSE, "department_needs must exclude non-automaton role Assistant")
		TEST_ASSERT_EQUAL(("Clown" in needs), FALSE, "department_needs must exclude non-automaton role Clown")

	if(radio_controller)
		radio_controller.remove_object(S, S.frequency)
		radio_controller.remove_object(NB_qm, NB_qm.freq)
		radio_controller.remove_object(NB_sci, NB_sci.freq)
		radio_controller.remove_object(NB_bridge, NB_bridge.freq)
		radio_controller.remove_object(NB_hydro, NB_hydro.freq)
	qdel(S)
	qdel(J.body)
	qdel(M)
	qdel(NB_qm)
	qdel(NB_sci)
	qdel(NB_bridge)
	qdel(NB_hydro)
	qdel(unauth)
	qdel(operator)
	qdel(C)
	npc_test_clear(T, 7)

/datum/unit_test/npc_borg_hauler_dead_end_crate_untrap/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)

	var/turf/mouth = locate(T.x, T.y, T.z)
	var/turf/west = locate(T.x - 1, T.y, T.z)
	var/turf/dock = locate(T.x - 3, T.y, T.z)
	var/turf/alcove = locate(T.x + 1, T.y, T.z)
	var/list/walls = list(
		locate(T.x, T.y + 1, T.z),
		locate(T.x, T.y - 1, T.z),
		locate(T.x + 1, T.y + 1, T.z),
		locate(T.x + 1, T.y - 1, T.z),
		locate(T.x + 2, T.y + 1, T.z),
		locate(T.x + 2, T.y - 1, T.z),
		locate(T.x + 3, T.y, T.z)
	)
	for(var/turf/W in walls)
		W.ChangeTurf(/turf/simulated/wall)

	// Subtest A: closing a crate on the mouth steps toward the dock, never into the dead-end alcove.
	var/obj/structure/closet/crate/C = new(mouth)
	C.opened = TRUE
	C.setDensity(FALSE)
	C.icon_state = C.icon_opened
	var/obj/item/stack/sheet/metal/S = new(mouth)
	S.amount = 25

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(mouth, dock, HAULER_STATE_PACK)
	J.crate = C
	npc_claim_box(C, J.brain)
	J.outpost_dock_turf = dock
	J.outpost_turf = dock
	J.station_z = T.z + 1
	J.outpost_z = T.z

	TEST_ASSERT_EQUAL(J.find_step_aside_turf(mouth), west, "step-aside must prefer the open dock side over the dead-end alcove")
	J.work()
	TEST_ASSERT_EQUAL(get_turf(J.body), west, "packing on a 1-wide mouth must step out toward the dock")
	TEST_ASSERT_EQUAL(C.opened, FALSE, "crate must be closed after stepping out")
	TEST_ASSERT_EQUAL(J.crate_sheet_count(), 25, "all sheets must remain inside the closed crate")

	// Subtest B: when already trapped inside the alcove behind a closed crate, deliver_direct() untraps through it and completes delivery.
	J.release_crate_claim()
	qdel(C)
	var/obj/structure/closet/crate/C2 = new(mouth)
	var/obj/item/stack/sheet/metal/S2 = new(C2)
	S2.amount = 25
	J.crate = C2
	npc_claim_box(C2, J.brain)
	J.station_z = T.z
	J.outpost_z = T.z + 1
	J.delivery_turf = dock
	J.body.forceMove(alcove)
	J.body.start_pulling(C2)
	J.set_state(HAULER_STATE_DELIVER)

	var/delivered = FALSE
	var/datum/npc_actor/act = J.brain.actor
	act.in_tick = TRUE
	for(var/fire = 1 to 60)
		if(J.test_delivered_one())
			delivered = TRUE
			break
		act.paths_this_think = 0
		if(act.walking)
			act.step_path(NPC_STEPS_PER_TICK)
		else
			J.work()
			if(length(SSnpc_units.path_queue))
				npc_test_serve_queue()
	act.in_tick = FALSE
	TEST_ASSERT_EQUAL(delivered, TRUE, "hauler must escape dead-end alcove through crate and complete delivery (state=[J.state] at=[J.body.x],[J.body.y] err=[J.brain.actor.last_error])")
	TEST_ASSERT_EQUAL(J.crate_sheet_count(), 0, "sheets should be unloaded at delivery spot")
	TEST_ASSERT_EQUAL(get_dist(J.body, dock) <= NPC_HAULER_DELIVER_DIST, TRUE, "hauler should reach delivery spot")

	qdel(J.body)
	for(var/turf/W in walls)
		W.ChangeTurf(/turf/simulated/floor)
	npc_test_clear(T, 6)

/datum/unit_test/npc_hauler_disposals_custom_delivery_and_auto_chute/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/list/rec = list()
	var/area/supply/storage/bay = new
	for(var/turf/W in block(locate(T.x - 4, T.y - 3, T.z), locate(T.x + 4, T.y + 3, T.z)))
		npc_test_make(W, /turf/simulated/floor, bay, rec)

	var/list/old_tags = tagger_locations.Copy()
	tagger_locations |= list(DISP_MEDBAY, DISP_RESEARCH)
	var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
	var/list/old_deliv = D.cargo_deliveries.Copy()
	D.cargo_deliveries = list()
	var/old_unload = D.hauler_unload_shuttle
	D.hauler_unload_shuttle = FALSE

	var/obj/machinery/disposal/deliveryChute/chute = new(locate(T.x - 3, T.y, T.z))
	chute.dir = EAST
	chute.stat = 0
	var/obj/structure/closet/crate/C = new(locate(T.x + 1, T.y, T.z))
	var/obj/machinery/computer/npc_console/manager/console = new(locate(T.x + 2, T.y + 2, T.z))
	console.stat = 0
	var/mob/living/carbon/human/qm = npc_test_console_user(locate(T.x + 2, T.y + 1, T.z), list(access_qm))

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(T, T, HAULER_STATE_STANDBY)
	J.cargo_chute = chute
	var/obj/item/stack/package_wrap/wrap = J.brain.actor.module_item(/obj/item/stack/package_wrap)
	var/wrap_before = wrap.amount

	TEST_ASSERT_EQUAL(console.perform_action(qm, "hauler_queue_delivery", list("target_ref" = ref(C), "location" = NPC_HAULER_LOC_MEDICAL, "method" = NPC_HAULER_METHOD_DISPOSALS)), TRUE, "custom disposals delivery queued")
	TEST_ASSERT_EQUAL(length(D.cargo_deliveries), 1, "queue has one delivery")
	var/datum/npc_cargo_delivery/O = D.cargo_deliveries[1]

	var/datum/npc_actor/act = J.brain.actor
	act.in_tick = TRUE
	for(var/i = 1 to 60)
		J.next_cargo_scan = 0
		J.body.attack_delayer.next_allowed = 0
		if(act.walking)
			act.step_path(NPC_STEPS_PER_TICK)
		else
			J.work()
		if(O.status == NPC_CARGO_DELIV_DONE || O.status == NPC_CARGO_DELIV_FAILED)
			break
	act.in_tick = FALSE
	TEST_ASSERT_EQUAL(O.status, NPC_CARGO_DELIV_DONE, "custom delivery completed via disposals (state=[J.state] detail=[O.status_detail] tgt=[J.cargo_target]@[J.cargo_target ? "[J.cargo_target.x],[J.cargo_target.y]" : "-"] body=[J.body.x],[J.body.y] err=[act.last_error])")
	TEST_ASSERT_EQUAL(wrap.amount, wrap_before - NPC_CARGO_WRAP_CRATE_COST, "wrapping crate consumed 3 package wrap")
	TEST_ASSERT(J.disposal_deliveries >= 1, "hauler counted disposal delivery")

	// Auto-chute an already wrapped and tagged parcel in Cargo.
	var/obj/structure/closet/crate/C2 = new(locate(T.x + 1, T.y - 1, T.z))
	var/obj/item/delivery/large/P2 = new(C2.loc, C2)
	C2.forceMove(P2)
	P2.sortTag = uppertext(DISP_RESEARCH)
	var/auto_before = J.disposal_deliveries
	J.set_state(HAULER_STATE_STANDBY)
	act.in_tick = TRUE
	for(var/i = 1 to 60)
		J.next_cargo_scan = 0
		J.body.attack_delayer.next_allowed = 0
		if(act.walking)
			act.step_path(NPC_STEPS_PER_TICK)
		else
			J.work()
		if(J.disposal_deliveries > auto_before)
			break
	act.in_tick = FALSE
	TEST_ASSERT(J.disposal_deliveries > auto_before, "hauler auto-chuted wrapped and tagged parcel")
	TEST_ASSERT(!isturf(P2.loc) || P2.loc == chute.loc, "tagged parcel reached delivery chute")

	tagger_locations = old_tags
	D.cargo_deliveries = old_deliv
	D.hauler_unload_shuttle = old_unload
	qdel(O)
	if(P2 && !P2.gcDestroyed)
		qdel(P2)
	if(C && !C.gcDestroyed)
		qdel(C)
	if(C2 && !C2.gcDestroyed)
		qdel(C2)
	qdel(chute)
	qdel(qm)
	qdel(console)
	qdel(J.body)
	npc_test_restore(rec, bay)
	npc_test_clear(T, 6)

/datum/unit_test/npc_hauler_unloads_docked_cargo_shuttle/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/list/rec = list()
	var/area/supply/storage/bay = new
	var/area/shuttle/supply/shuttle_area = new
	for(var/turf/W in block(locate(T.x - 3, T.y - 2, T.z), locate(T.x, T.y + 2, T.z)))
		npc_test_make(W, /turf/simulated/floor, bay, rec)
	for(var/turf/S in block(locate(T.x + 1, T.y - 2, T.z), locate(T.x + 3, T.y + 2, T.z)))
		npc_test_make(S, /turf/simulated/floor, shuttle_area, rec)

	var/datum/shuttle/supply/old_shuttle = cargo_shuttle
	var/datum/shuttle/supply/test_shuttle = new(starting_area = shuttle_area.type)
	test_shuttle.linked_area = shuttle_area
	test_shuttle.linked_areas = list(shuttle_area)
	cargo_shuttle = test_shuttle
	var/old_at = SSsupply_shuttle.at_station
	var/old_moving = SSsupply_shuttle.moving
	SSsupply_shuttle.at_station = 1
	SSsupply_shuttle.moving = 0
	var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
	var/old_unload = D.hauler_unload_shuttle
	D.hauler_unload_shuttle = TRUE

	var/obj/structure/closet/crate/incoming = new(locate(T.x + 2, T.y, T.z))
	new /obj/item/weapon/paper/manifest(incoming)
	var/obj/structure/closet/crate/export_crate = new(locate(T.x + 2, T.y + 1, T.z))

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(T, T, HAULER_STATE_STANDBY)
	var/datum/npc_actor/act = J.brain.actor
	act.in_tick = TRUE
	for(var/i = 1 to 60)
		J.next_cargo_scan = 0
		if(act.walking)
			act.step_path(NPC_STEPS_PER_TICK)
		else
			J.work()
		if(J.shuttle_unloads >= 1)
			break
	act.in_tick = FALSE
	TEST_ASSERT_EQUAL(J.shuttle_unloads, 1, "hauler unloaded arriving supply crate from shuttle")
	TEST_ASSERT(istype(get_area(incoming), /area/supply/storage), "incoming crate moved to cargo storage")
	TEST_ASSERT(istype(get_area(export_crate), /area/shuttle/supply), "export crate without manifest stayed on shuttle")

	cargo_shuttle = old_shuttle
	SSsupply_shuttle.at_station = old_at
	SSsupply_shuttle.moving = old_moving
	D.hauler_unload_shuttle = old_unload
	qdel(test_shuttle)
	qdel(incoming)
	qdel(export_crate)
	qdel(J.body)
	npc_test_restore(rec, bay)
	npc_test_restore(rec, shuttle_area)
	npc_test_clear(T, 6)

/datum/unit_test/npc_hauler_material_rule_disposals_method/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/list/rec = list()
	var/area/supply/storage/bay = new
	for(var/turf/W in block(locate(T.x - 4, T.y - 3, T.z), locate(T.x + 4, T.y + 3, T.z)))
		npc_test_make(W, /turf/simulated/floor, bay, rec)

	var/list/old_tags = tagger_locations.Copy()
	tagger_locations |= list(DISP_MEDBAY)
	var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
	var/list/old_rules = D.hauler_rules.Copy()
	D.hauler_rules = list()
	var/obj/machinery/computer/npc_console/manager/console = new(locate(T.x + 2, T.y + 2, T.z))
	console.stat = 0
	var/mob/living/carbon/human/qm = npc_test_console_user(locate(T.x + 2, T.y + 1, T.z), list(access_qm))

	TEST_ASSERT_EQUAL(console.perform_action(qm, "hauler_add_rule", list("material" = "/obj/item/stack/sheet/mineral/plasma", "location" = NPC_HAULER_LOC_MEDICAL, "method" = NPC_HAULER_METHOD_DISPOSALS, "limit" = 20, "unlimited" = FALSE)), TRUE, "disposals rule added")
	var/datum/npc_hauler_rule/R = D.hauler_rules[1]
	TEST_ASSERT_EQUAL(R.method, NPC_HAULER_METHOD_DISPOSALS, "rule stored disposals method")

	var/obj/machinery/disposal/deliveryChute/chute = new(locate(T.x - 3, T.y, T.z))
	chute.dir = EAST
	chute.stat = 0
	var/obj/structure/closet/crate/C = new(locate(T.x + 1, T.y, T.z))
	var/obj/item/stack/sheet/mineral/plasma/PS = new(C)
	PS.amount = 10

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(T, T, HAULER_STATE_DELIVER)
	J.cargo_chute = chute
	J.crate = C
	npc_claim_box(C, J.brain)
	var/datum/npc_actor/act = J.brain.actor
	act.in_tick = TRUE
	for(var/i = 1 to 60)
		J.body.attack_delayer.next_allowed = 0
		if(act.walking)
			act.step_path(NPC_STEPS_PER_TICK)
		else
			J.work()
		if(J.disposal_deliveries >= 1)
			break
	act.in_tick = FALSE
	TEST_ASSERT_EQUAL(J.disposal_deliveries, 1, "plasma crate sent via disposals rule (state=[J.state] tgt=[J.cargo_target]@[J.cargo_target ? "[J.cargo_target.x],[J.cargo_target.y]" : "-"] body=[J.body.x],[J.body.y] err=[act.last_error])")
	TEST_ASSERT_EQUAL(R.delivered, 10, "disposals delivery updated rule counter")

	tagger_locations = old_tags
	QDEL_LIST(D.hauler_rules)
	D.hauler_rules = old_rules
	if(C && !C.gcDestroyed)
		qdel(C)
	qdel(chute)
	qdel(qm)
	qdel(console)
	qdel(J.body)
	npc_test_restore(rec, bay)
	npc_test_clear(T, 6)

/datum/unit_test/npc_hauler_chute_windoor_and_conveyor_switch/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/list/rec = list()
	var/area/supply/storage/bay = new
	bay.requires_power = 0
	for(var/turf/W in block(locate(T.x - 4, T.y - 3, T.z), locate(T.x + 4, T.y + 3, T.z)))
		npc_test_make(W, /turf/simulated/floor, bay, rec)

	var/list/old_tags = tagger_locations.Copy()
	tagger_locations |= list(DISP_MEDBAY, DISP_RESEARCH)
	var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
	var/list/old_deliv = D.cargo_deliveries.Copy()
	D.cargo_deliveries = list()
	var/old_unload = D.hauler_unload_shuttle
	D.hauler_unload_shuttle = FALSE

	var/turf/chute_t = locate(T.x, T.y + 2, T.z)
	var/turf/intake_t = locate(T.x, T.y + 1, T.z)
	var/obj/structure/disposalpipe/trunk/trunk = new(chute_t)
	var/obj/machinery/disposal/deliveryChute/chute = new(chute_t)
	chute.dir = SOUTH
	chute.stat = 0
	chute.mode = 1
	var/obj/structure/window/reinforced/wn = new(chute_t)
	wn.dir = NORTH
	var/obj/structure/window/reinforced/we = new(chute_t)
	we.dir = EAST
	var/obj/structure/window/reinforced/ww = new(chute_t)
	ww.dir = WEST
	var/obj/machinery/door/window/inlet = new(chute_t)
	inlet.dir = SOUTH
	inlet.req_access_txt = "31"
	inlet.set_electronics()

	var/obj/machinery/conveyor/belt = new(intake_t, NORTH)
	belt.id_tag = "test_chute_belt"
	belt.set_frequency(1367)
	belt.stat = 0
	var/obj/machinery/conveyor_switch/oneway/decoy_sw = new(locate(T.x - 1, T.y + 1, T.z))
	decoy_sw.id_tag = "wrong_belt"
	decoy_sw.set_frequency(1367)
	decoy_sw.stat = 0
	var/obj/machinery/conveyor_switch/oneway/real_sw = new(locate(T.x - 2, T.y, T.z))
	real_sw.id_tag = "test_chute_belt"
	real_sw.set_frequency(1367)
	real_sw.stat = 0

	var/obj/structure/closet/crate/C = new(locate(T.x + 2, T.y - 1, T.z))
	var/obj/machinery/computer/npc_console/manager/console = new(locate(T.x + 3, T.y + 2, T.z))
	console.stat = 0
	var/mob/living/carbon/human/qm = npc_test_console_user(locate(T.x + 3, T.y + 1, T.z), list(access_qm))

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(locate(T.x + 1, T.y, T.z), locate(T.x + 1, T.y, T.z), HAULER_STATE_STANDBY)
	J.cargo_chute = chute

	TEST_ASSERT_EQUAL(console.perform_action(qm, "hauler_queue_delivery", list("target_ref" = ref(C), "location" = NPC_HAULER_LOC_MEDICAL, "method" = NPC_HAULER_METHOD_DISPOSALS)), TRUE, "custom delivery queued for windoor+conveyor chute")
	var/datum/npc_cargo_delivery/O = D.cargo_deliveries[1]

	var/datum/npc_actor/act = J.brain.actor
	act.in_tick = TRUE
	for(var/i = 1 to 120)
		J.next_cargo_scan = 0
		J.body.attack_delayer.next_allowed = 0
		if(inlet.operating)
			sleep(2)
			continue
		if(belt.operating != 0 && (locate(/obj/item/delivery) in intake_t))
			belt.process()
			sleep(2)
		if(act.walking)
			act.step_path(NPC_STEPS_PER_TICK)
		else
			J.work()
		if(O.status == NPC_CARGO_DELIV_DONE || O.status == NPC_CARGO_DELIV_FAILED)
			break
	act.in_tick = FALSE
	TEST_ASSERT_EQUAL(inlet.density, FALSE, "hauler opened delivery inlet windoor")
	TEST_ASSERT_EQUAL(decoy_sw.position, 0, "hauler ignored nearer mismatched conveyor switch")
	TEST_ASSERT_EQUAL(real_sw.position, 1, "hauler turned on id_tag-matched conveyor switch")
	TEST_ASSERT_EQUAL(O.status, NPC_CARGO_DELIV_DONE, "custom delivery completed via windoor+conveyor chute (state=[J.state] detail=[O.status_detail] body=[J.body.x],[J.body.y] err=[act.last_error])")

	// Second pre-tagged parcel while the intake conveyor is already running.
	var/obj/structure/closet/crate/C2 = new(locate(T.x + 2, T.y, T.z))
	var/obj/item/delivery/large/P2 = new(C2.loc, C2)
	C2.forceMove(P2)
	P2.sortTag = uppertext(DISP_RESEARCH)
	var/auto_before = J.disposal_deliveries
	J.set_state(HAULER_STATE_STANDBY)
	act.in_tick = TRUE
	for(var/i = 1 to 120)
		J.next_cargo_scan = 0
		J.body.attack_delayer.next_allowed = 0
		if(belt.operating != 0 && (locate(/obj/item/delivery) in intake_t))
			belt.process()
			sleep(2)
		if(act.walking)
			act.step_path(NPC_STEPS_PER_TICK)
		else
			J.work()
		if(J.disposal_deliveries > auto_before)
			break
	act.in_tick = FALSE
	TEST_ASSERT(J.disposal_deliveries > auto_before, "hauler auto-chuted second parcel while conveyor already running")
	TEST_ASSERT(isturf(J.body.loc) && J.body.z == T.z && get_turf(J.body) != chute_t, "hauler did not walk into the chute")

	tagger_locations = old_tags
	D.cargo_deliveries = old_deliv
	D.hauler_unload_shuttle = old_unload
	qdel(O)
	if(P2 && !P2.gcDestroyed)
		qdel(P2)
	if(C && !C.gcDestroyed)
		qdel(C)
	if(C2 && !C2.gcDestroyed)
		qdel(C2)
	qdel(belt)
	qdel(decoy_sw)
	qdel(real_sw)
	qdel(inlet)
	qdel(wn)
	qdel(we)
	qdel(ww)
	qdel(chute)
	qdel(trunk)
	qdel(qm)
	qdel(console)
	qdel(J.body)
	npc_test_restore(rec, bay)
	npc_test_clear(T, 6)

/datum/unit_test/npc_hauler_miner_sync_modes_and_console/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 6)
	var/list/rec = list()
	var/area/supply/storage/bay = new
	for(var/turf/W in block(locate(T.x - 4, T.y - 3, T.z), locate(T.x + 4, T.y + 3, T.z)))
		npc_test_make(W, /turf/simulated/floor, bay, rec)

	var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
	var/old_mode = D.hauler_sync_mode
	var/old_min = D.hauler_min_pickup_sheets
	var/old_unload = D.hauler_unload_shuttle
	var/list/old_sig = D.miner_unload_signal.Copy()
	var/list/old_cnt = D.miner_unload_count.Copy()
	D.hauler_unload_shuttle = FALSE
	D.miner_unload_signal = list()
	D.miner_unload_count = list()

	var/obj/machinery/computer/npc_console/manager/console = new(locate(T.x + 2, T.y + 2, T.z))
	console.stat = 0
	var/mob/living/carbon/human/qm = npc_test_console_user(locate(T.x + 2, T.y + 1, T.z), list(access_qm))

	TEST_ASSERT_EQUAL(console.perform_action(qm, "hauler_set_sync_mode", list("mode" = NPC_HAULER_SYNC_AUTO)), TRUE, "console set sync mode to auto")
	TEST_ASSERT_EQUAL(D.hauler_sync_mode, NPC_HAULER_SYNC_AUTO, "dispatcher stored auto sync mode")
	TEST_ASSERT_EQUAL(console.perform_action(qm, "hauler_set_min_pickup", list("sheets" = 30)), TRUE, "console set min pickup threshold")
	TEST_ASSERT_EQUAL(D.hauler_min_pickup_sheets, 30, "dispatcher stored min pickup threshold")

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(T, T, HAULER_STATE_TO_OUTPOST)
	J.station_z = T.z
	J.outpost_z = T.z + 1
	J.delivery_turf = T
	J.next_outpost_sync_check = 0
	J.cached_outpost_sheets = 0

	// Auto mode with zero sheets and no miner unload keeps the hauler in Cargo.
	J.st_to_outpost()
	TEST_ASSERT_EQUAL(J.waiting_in_cargo, TRUE, "hauler waits in Cargo with zero outpost sheets and no miner unload")
	TEST_ASSERT_EQUAL(J.body.z, T.z, "hauler remained on station z-level")
	TEST_ASSERT_EQUAL(J.trace_phase(), "waiting for materials", "trace phase reports waiting for materials")

	// Miner unloading ore wakes the hauler even with zero cached sheets.
	D.miner_unload_signal["[J.outpost_z]"] = world.time
	D.miner_unload_count["[J.outpost_z]"] = 1
	J.st_to_outpost()
	TEST_ASSERT_EQUAL(J.waiting_in_cargo, FALSE, "miner unload signal wakes hauler from Cargo wait")

	// Threshold met via outpost sheets also wakes the hauler with no miner signal.
	D.miner_unload_count["[J.outpost_z]"] = 0
	var/turf/stack_t = locate(T.x - 2, T.y, T.z)
	var/obj/item/stack/sheet/metal/MS = new(stack_t)
	MS.amount = 35
	J.output_turf = stack_t
	J.next_outpost_sync_check = 0
	J.cached_outpost_sheets = 0
	J.st_to_outpost()
	TEST_ASSERT_EQUAL(J.waiting_in_cargo, FALSE, "outpost sheets meeting threshold wake hauler")

	// Cargo Only keeps the hauler in Cargo even when sheets exceed threshold.
	TEST_ASSERT_EQUAL(console.perform_action(qm, "hauler_set_sync_mode", list("mode" = NPC_HAULER_SYNC_CARGO_ONLY)), TRUE, "console set cargo_only mode")
	J.st_to_outpost()
	TEST_ASSERT_EQUAL(J.waiting_in_cargo, TRUE, "cargo_only holds hauler in Cargo despite outpost sheets")
	TEST_ASSERT_EQUAL(J.trace_phase(), "cargo duty", "trace phase reports cargo duty")

	// Patrol Outpost ignores zero sheets and zero miner unloads.
	TEST_ASSERT_EQUAL(console.perform_action(qm, "hauler_set_sync_mode", list("mode" = NPC_HAULER_SYNC_PATROL)), TRUE, "console set patrol mode")
	D.miner_unload_count["[J.outpost_z]"] = 0
	J.output_turf = null
	J.next_outpost_sync_check = 0
	J.cached_outpost_sheets = 0
	J.st_to_outpost()
	TEST_ASSERT_EQUAL(J.waiting_in_cargo, FALSE, "patrol mode does not wait in Cargo")

	D.hauler_sync_mode = old_mode
	D.hauler_min_pickup_sheets = old_min
	D.hauler_unload_shuttle = old_unload
	D.miner_unload_signal = old_sig
	D.miner_unload_count = old_cnt
	qdel(MS)
	qdel(qm)
	qdel(console)
	qdel(J.body)
	npc_test_restore(rec, bay)
	npc_test_clear(T, 6)
