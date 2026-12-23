// Regression tests for the Medic Automaton review findings: contaminated beakers, other people's
// chemistry, open incisions, idle scans, the Topic allow-list, patient selection, the sleeper
// loop, pill strength, the cryo timeout, console access, and medbay-only reach.

/// Helper: a chem dispenser and a ChemMaster either side of `T`, powered for an isolated fixture.
/proc/npc_test_med_chemistry(var/turf/T, var/datum/npc_borg_job/medic/J)
	var/obj/machinery/chem_dispenser/CD = new(locate(T.x + 1, T.y, T.z))
	CD.stat = 0
	CD.energy = CD.max_energy
	var/obj/machinery/chem_master/CM = new(locate(T.x - 1, T.y, T.z))
	CM.stat = 0
	J.chem_dispenser = CD
	J.chem_master = CM
	return list(CD, CM)

/// A beaker that already holds something is never used for a pill batch: not the one sitting in the
/// dispenser, not a loose one. Nothing is dispensed on top of it and no pill carries its contents.
/datum/unit_test/npc_med_pill_refuses_dirty_beaker/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/chem = npc_test_med_chemistry(T, J)
	var/obj/machinery/chem_dispenser/CD = chem[1]
	var/obj/machinery/chem_master/CM = chem[2]
	var/dirty_units = 30
	var/obj/item/weapon/reagent_containers/glass/beaker/in_dispenser = new(CD)
	in_dispenser.reagents.add_reagent(CHLORALHYDRATE, dirty_units)
	CD.container = in_dispenser
	var/obj/item/weapon/reagent_containers/glass/beaker/loose = new(locate(T.x, T.y + 1, T.z))
	loose.reagents.add_reagent(CHLORALHYDRATE, dirty_units)

	J.pill_target = BICARIDINE
	J.set_state(MED_STATE_PILL_PREP)
	for(var/step = 1 to 40)
		J.work()
		if(J.state == MED_STATE_TRIAGE)
			break

	TEST_ASSERT_EQUAL(in_dispenser.reagents.total_volume, dirty_units, "nothing may be dispensed on top of a beaker that was not empty")
	TEST_ASSERT_EQUAL(loose.reagents.total_volume, dirty_units, "a loose beaker that was not empty must be left alone")
	var/tainted = 0
	for(var/obj/item/weapon/reagent_containers/pill/P in range(2, T))
		if(P.reagents && P.reagents.has_reagent(CHLORALHYDRATE))
			tainted++
	TEST_ASSERT_EQUAL(tainted, 0, "no pill may carry what was already in a beaker")
	TEST_ASSERT_EQUAL(CM.reagents.has_reagent(CHLORALHYDRATE), FALSE, "the ChemMaster buffer must not receive a dirty beaker's contents")

	qdel(loose)
	qdel(CM)
	qdel(CD)
	qdel(J.body)
	npc_test_clear(T, 5)

/// A beaker holding cryoxadone and something else is never taken for the cryo cell, however much
/// cryoxadone it shows.
/datum/unit_test/npc_med_cryo_refuses_dirty_beaker/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/chem = npc_test_med_chemistry(T, J)
	var/obj/machinery/chem_dispenser/CD = chem[1]
	var/obj/machinery/chem_master/CM = chem[2]
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = new(locate(T.x, T.y + 1, T.z))
	CRYO.stat = 0
	CRYO.node1 = CRYO // Mark plumbed for isolated unit fixture.
	J.cryo_cell = CRYO
	var/obj/item/weapon/reagent_containers/glass/beaker/dirty = new(CD)
	dirty.reagents.add_reagent(CRYOXADONE, NPC_MED_CRYO_LOW_VOLUME)
	dirty.reagents.add_reagent(CHLORALHYDRATE, NPC_MED_CRYO_PLASMA_CATALYST)
	CD.container = dirty

	J.set_state(MED_STATE_CRYO_PREP)
	for(var/step = 1 to 40)
		J.work()
		if(J.state == MED_STATE_TRIAGE)
			break

	TEST_ASSERT_EQUAL(CRYO.beaker == dirty, FALSE, "a contaminated beaker must never be loaded into the cryo cell")
	TEST_ASSERT_EQUAL(CD.container, dirty, "the contaminated beaker must stay where it was found")

	qdel(CRYO)
	qdel(CM)
	qdel(CD)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Somebody's chemistry in the ChemMaster buffer is never disposed of. The buffer lives only while
/// their beaker is loaded (`detach()` clears it), so the medic never ejects that beaker either: it
/// backs off, and the beaker, the buffer and the transfer mode stay as found.
/datum/unit_test/npc_med_pill_leaves_foreign_buffer/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/chem = npc_test_med_chemistry(T, J)
	var/obj/machinery/chem_dispenser/CD = chem[1]
	var/obj/machinery/chem_master/CM = chem[2]
	var/theirs_units = 100
	var/obj/item/weapon/reagent_containers/glass/beaker/theirs = new(CM)
	CM.container = theirs
	CM.reagents.add_reagent(CHLORALHYDRATE, theirs_units)
	var/mode_before = CM.mode
	// The medic's own reacted beaker, ready to go into the ChemMaster.
	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(locate(T.x, T.y + 1, T.z))
	B.reagents.add_reagent(BICARIDINE, NPC_MED_PILL_BATCH_VOLUME)
	J.pill_beaker = B
	J.pill_target = BICARIDINE
	J.set_state(MED_STATE_PILL_MIX)

	for(var/step = 1 to 40)
		J.work()
		if(J.state == MED_STATE_TRIAGE)
			break

	TEST_ASSERT_EQUAL(CM.reagents.get_reagent_amount(CHLORALHYDRATE), theirs_units, "somebody's buffer contents must never be disposed of")
	TEST_ASSERT_EQUAL(CM.mode, mode_before, "the ChemMaster transfer mode must be left as found")
	TEST_ASSERT_EQUAL(CM.container, theirs, "somebody's beaker must stay in a ChemMaster whose buffer is in use")
	TEST_ASSERT_EQUAL(locate(/obj/item/weapon/reagent_containers/pill) in range(2, T), null, "no pills may be made while the buffer is in use")

	qdel(B)
	qdel(CM)
	qdel(CD)
	qdel(J.body)
	npc_test_clear(T, 5)

/// A loaded beaker somebody left in the dispenser is never ejected to make room: the dispenser is
/// in use and stays exactly as found, even with a clean beaker to hand.
/datum/unit_test/npc_med_pill_leaves_foreign_container/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/chem = npc_test_med_chemistry(T, J)
	var/obj/machinery/chem_dispenser/CD = chem[1]
	var/obj/machinery/chem_master/CM = chem[2]
	var/theirs_units = 30
	var/obj/item/weapon/reagent_containers/glass/beaker/theirs = new(CD)
	theirs.reagents.add_reagent(CHLORALHYDRATE, theirs_units)
	CD.container = theirs
	var/obj/item/weapon/reagent_containers/glass/beaker/clean = new(locate(T.x, T.y + 1, T.z))

	J.pill_target = BICARIDINE
	J.set_state(MED_STATE_PILL_PREP)
	for(var/step = 1 to 40)
		J.work()
		if(J.state == MED_STATE_TRIAGE)
			break

	TEST_ASSERT_EQUAL(CD.container, theirs, "somebody's loaded beaker must stay in the dispenser")
	TEST_ASSERT_EQUAL(theirs.reagents.total_volume, theirs_units, "somebody's beaker must not be dispensed into")
	TEST_ASSERT_EQUAL(clean.reagents.total_volume, 0, "no batch may be started while the dispenser is in use")

	qdel(clean)
	qdel(CM)
	qdel(CD)
	qdel(J.body)
	npc_test_clear(T, 5)

/// A cryo cell whose beaker still holds somebody's cryomix keeps that beaker: the medic never
/// ejects it to load its own.
/datum/unit_test/npc_med_cryo_leaves_foreign_cell_beaker/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = new(locate(T.x + 1, T.y, T.z))
	CRYO.stat = 0
	CRYO.node1 = CRYO // Mark plumbed for isolated unit fixture.
	var/obj/item/weapon/reagent_containers/glass/beaker/theirs = new(CRYO)
	theirs.reagents.add_reagent(CRYOXADONE, NPC_MED_CRYO_PLASMA_CATALYST)
	CRYO.beaker = theirs
	var/obj/item/weapon/reagent_containers/glass/beaker/finished = new(locate(T.x, T.y + 1, T.z))
	finished.reagents.add_reagent(CRYOXADONE, NPC_MED_CRYO_VOLUME)
	J.cryo_cell = CRYO
	J.cryo_beaker = finished
	J.set_state(MED_STATE_CRYO_LOAD)

	for(var/step = 1 to 40)
		J.work()
		if(J.state == MED_STATE_TRIAGE)
			break

	TEST_ASSERT_EQUAL(CRYO.beaker, theirs, "somebody's cryomix beaker must stay in the cell")

	qdel(finished)
	qdel(CRYO)
	qdel(J.body)
	npc_test_clear(T, 5)