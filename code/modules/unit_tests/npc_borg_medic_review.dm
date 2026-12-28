/proc/npc_test_med_chemistry(var/turf/T, var/datum/npc_borg_job/medic/J)
	var/obj/machinery/chem_dispenser/CD = new(locate(T.x + 1, T.y, T.z))
	CD.stat = 0
	CD.energy = CD.max_energy
	var/obj/machinery/chem_master/CM = new(locate(T.x - 1, T.y, T.z))
	CM.stat = 0
	J.chem_dispenser = CD
	J.chem_master = CM
	return list(CD, CM)

/datum/unit_test/npc_med_pill_refuses_dirty_beaker/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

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
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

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

/datum/unit_test/npc_med_pill_leaves_foreign_container/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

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
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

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

/proc/npc_test_med_open_patient(var/turf/T, var/datum/npc_borg_job/medic/J)
	var/turf/ot_turf = locate(T.x + 1, T.y, T.z)
	var/obj/machinery/optable/OT = new(ot_turf)
	var/mob/living/carbon/human/H = new(ot_turf)
	H.lying = TRUE
	H.resting = TRUE
	H.sleeping = NPC_MED_SURGERY_STEP_WAIT
	OT.victim = H
	var/datum/organ/external/leg = H.get_organ(LIMB_LEFT_LEG)
	leg.open = NPC_MED_SURGERY_OPEN_CUT
	J.optable = OT
	J.set_patient(H)
	J.patient_scanned = TRUE
	J.surgery_zone = LIMB_LEFT_LEG
	J.set_state(MED_STATE_SURGERY_SETUP)
	return list(OT, H, leg)

/datum/unit_test/npc_med_surgery_wake_keeps_open_incision/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/fixture = npc_test_med_open_patient(T, J)
	var/mob/living/carbon/human/H = fixture[2]
	var/datum/organ/external/leg = fixture[3]
	H.sleeping = 0 // the patient wakes mid-surgery

	for(var/step = 1 to 30)
		J.work()
		if(!leg.open)
			break

	TEST_ASSERT_EQUAL((!leg.open || J.patient == H) ? TRUE : FALSE, TRUE, "a patient who wakes with an open incision must be closed or stay claimed")
	TEST_ASSERT_EQUAL((leg.open && J.brain.memory.is_blacklisted(H)) ? TRUE : FALSE, FALSE, "a patient lying open must never be blacklisted")

	qdel(H)
	qdel(fixture[1])
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_surgery_pipeline_fail_keeps_open_incision/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/fixture = npc_test_med_open_patient(T, J)
	var/mob/living/carbon/human/H = fixture[2]

	for(var/i = 1 to NPC_MED_MAX_PIPELINE_TRIES)
		J.pipeline_fail("test failure")
		J.pipeline_first_fail = world.time - NPC_MED_PIPELINE_FAIL_TIME // the step has been failing for a while

	TEST_ASSERT_EQUAL(J.patient, H, "pipeline failures must not drop a patient lying open")
	TEST_ASSERT_EQUAL(J.state == MED_STATE_STANDBY, FALSE, "pipeline failures must not send the medic to standby with an incision open")

	qdel(H)
	qdel(fixture[1])
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_surgery_recharge_waits_for_open_incision/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/recharge_station/npc_dock/D = new(get_step(T, NORTH))
	D.prepare()
	J.body.npc_dock = D
	var/list/fixture = npc_test_med_open_patient(T, J)
	var/mob/living/carbon/human/H = fixture[2]
	var/datum/organ/external/leg = fixture[3]
	var/obj/item/weapon/cell/C = J.body.get_cell()
	C.charge = C.maxcharge * NPC_RECHARGE_FRACTION
	TEST_ASSERT_EQUAL(C.charge > NPC_CELL_RESERVE, TRUE, "fixture: the low-cell threshold must sit above the reserve")

	TEST_ASSERT_EQUAL(J.brain.should_recharge(), FALSE, "a low cell must not pull the medic off a patient lying open")
	C.charge = NPC_CELL_RESERVE
	TEST_ASSERT_EQUAL(J.brain.should_recharge(), TRUE, "at the cell reserve the medic must go and recharge")
	C.charge = C.maxcharge * NPC_RECHARGE_FRACTION
	leg.open = initial(leg.open)
	TEST_ASSERT_EQUAL(J.brain.should_recharge(), TRUE, "with the incision closed a low cell recharges as usual")

	qdel(H)
	qdel(fixture[1])
	qdel(D)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_idle_chore_checks_back_off/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_STANDBY)
	var/list/chem = npc_test_med_chemistry(T, J)
	var/obj/machinery/chem_dispenser/CD = chem[1]
	CD.dispensable_reagents = list() // no recipe can be made: nothing to do
	J.standby_until = 0
	J.pill_backoff_until = 0
	J.cryo_backoff_until = 0

	J.work()

	TEST_ASSERT_EQUAL(J.state, MED_STATE_STANDBY, "fixture: an idle medic with nothing to do stays on standby")
	TEST_ASSERT_EQUAL(J.pill_backoff_until > world.time, TRUE, "a pill stock check that found nothing to make must back off")
	TEST_ASSERT_EQUAL(J.cryo_backoff_until > world.time, TRUE, "a cryomix stock check that found nothing to do must back off")

	qdel(chem[2])
	qdel(CD)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_resolve_refreshes_retry_time/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_STANDBY)
	J.next_resolve_time = 0

	TEST_ASSERT_EQUAL(J.resolve(), TRUE, "fixture: a resolved medic stays resolved")
	TEST_ASSERT_EQUAL(J.next_resolve_time > world.time, TRUE, "a resolve of an already resolved medbay must schedule the next one")

	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_find_machine_respects_path_budget/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/area/med_area = new /area/medical/medbay()
	var/list/rec = list()
	for(var/dx = -3 to 3)
		for(var/dy = -1 to 1)
			npc_test_make(locate(T.x + dx, T.y + dy, T.z), /turf/simulated/floor, med_area, rec)
	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_STANDBY)
	var/obj/machinery/sleeper/near = new(locate(T.x + 2, T.y, T.z))
	near.stat = 0
	var/obj/machinery/sleeper/far = new(locate(T.x - 3, T.y, T.z))
	far.stat = 0
	var/datum/npc_actor/A = J.brain.actor

	A.paths_this_think = 0
	npc_med_find_machine(/obj/machinery/sleeper, T.z, T, J.brain, TRUE)
	TEST_ASSERT_EQUAL(A.paths_this_think, NPC_PATHS_PER_THINK, "path searches made to choose a machine must be charged to the per-think budget and stop at it")

	TEST_ASSERT_EQUAL(npc_med_find_machine(/obj/machinery/sleeper, T.z, T, J.brain, TRUE), near, "out of budget, the nearest candidate is taken")
	TEST_ASSERT_EQUAL(A.paths_this_think, NPC_PATHS_PER_THINK, "no search may run once the budget is spent")

	qdel(near)
	qdel(far)
	qdel(J.body)
	npc_test_restore(rec, med_area)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_machine_index_sees_new_machine/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/area/med_area = new /area/medical/medbay()
	var/list/rec = list()
	for(var/dx = -1 to 1)
		npc_test_make(locate(T.x + dx, T.y, T.z), /turf/simulated/floor, med_area, rec)

	TEST_ASSERT_EQUAL(npc_med_find_machine(/obj/machinery/bodyscanner, T.z), null, "fixture: no body scanner yet")
	var/obj/machinery/bodyscanner/first = new(locate(T.x + 1, T.y, T.z))
	first.stat = 0
	TEST_ASSERT_EQUAL(npc_med_find_machine(/obj/machinery/bodyscanner, T.z), first, "a machine built after the index was made must be found")
	qdel(first)
	var/obj/machinery/bodyscanner/second = new(locate(T.x - 1, T.y, T.z))
	second.stat = 0
	TEST_ASSERT_EQUAL(npc_med_find_machine(/obj/machinery/bodyscanner, T.z), second, "a machine replacing a destroyed one must be found")

	qdel(second)
	npc_test_restore(rec, med_area)
	npc_test_clear(T, 5)

/datum/unit_test/npc_hauler_crate_scan_backs_off/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_HAULER_CRATE_RADIUS)

	var/datum/npc_borg_job/hauler/J = npc_test_hauler(T, null, HAULER_STATE_COLLECT)
	var/obj/machinery/mineral/stacking_machine/S = new(locate(T.x - 1, T.y, T.z))
	J.stacker = S
	J.work()
	TEST_ASSERT_EQUAL(J.crate, null, "fixture: there is no crate to find")
	TEST_ASSERT_EQUAL(J.crate_scan_retry_at > world.time, TRUE, "a crate scan that found nothing must back off")

	var/obj/structure/closet/crate/C = new(locate(T.x + 1, T.y, T.z))
	J.work()
	TEST_ASSERT_EQUAL(J.crate, null, "no new scan may run inside the backoff")
	J.crate_scan_retry_at = world.time
	J.work()
	TEST_ASSERT_EQUAL(J.crate, C, "the crate is found on the first scan after the backoff")

	qdel(C)
	qdel(S)
	qdel(J.body)
	npc_test_clear(T, NPC_HAULER_CRATE_RADIUS)

/datum/unit_test/npc_api_ui_refuses_unlisted_actions/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/chem = npc_test_med_chemistry(T, J)
	var/obj/machinery/chem_dispenser/CD = chem[1]
	var/obj/machinery/chem_master/CM = chem[2]
	var/datum/npc_actor/A = J.brain.actor
	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(CM)
	CM.container = B
	var/mode_before = CM.mode

	TEST_ASSERT_EQUAL(A.api_ui(CM, list("toggle" = "1")), FALSE, "api_ui must refuse a machine that is not on its list")
	TEST_ASSERT_EQUAL(CM.mode, mode_before, "a refused action must not reach the machine")
	TEST_ASSERT_EQUAL(A.api_npc_act(CM, list("toggle" = "1")), NPC_ACT_REFUSED, "the ChemMaster bridge must refuse an action it does not name")
	TEST_ASSERT_EQUAL(CM.mode, mode_before, "a refused bridge action must not reach the machine")
	TEST_ASSERT_EQUAL(A.api_ui(CD, list("togglePanel" = "1")), FALSE, "api_ui must refuse a key that is not listed for the machine")
	TEST_ASSERT_EQUAL(A.api_ui(CD, list("amount" = "20")), TRUE, "a listed action still goes through")
	TEST_ASSERT_EQUAL(A.api_npc_act(CM, list("eject" = "1")), NPC_ACT_DONE, "a named bridge action still goes through")

	qdel(B)
	qdel(CM)
	qdel(CD)
	qdel(J.body)
	npc_test_clear(T, 5)

/proc/npc_test_med_sleeper(var/turf/T, var/datum/npc_borg_job/medic/J)
	var/obj/machinery/sleeper/SL = new(locate(T.x, T.y + 1, T.z))
	SL.stat = 0
	SL.available_options = list(INAPROVALINE = "Inaprovaline", BICARIDINE = "Bicaridine", KELOTANE = "Kelotane", ANTI_TOXIN = "Anti-Toxin")
	SL.crit_injectables = list(INAPROVALINE)
	J.sleeper = SL
	return SL

/datum/unit_test/npc_med_conscious_patient_not_hauled/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/sleeper/SL = npc_test_med_sleeper(T, J)
	var/mob/living/carbon/human/H = new(locate(T.x + 1, T.y, T.z))
	// Toxin damage: nothing to bandage, so the choice is between the sleeper and care on the spot.
	H.adjustToxLoss(NPC_MED_TREAT_DAMAGE + NPC_MED_SLEEPER_DONE_DAMAGE)
	H.updatehealth()
	TEST_ASSERT_EQUAL(H.stat == CONSCIOUS && !H.lying, TRUE, "fixture: the patient is conscious and standing")
	J.set_patient(H)
	J.patient_scanned = TRUE

	var/hauled = FALSE
	for(var/fire = 1 to 20)
		J.work()
		if(J.body.pulling == H || H.loc == SL || J.state == MED_STATE_SLEEPER)
			hauled = TRUE
			break
	TEST_ASSERT_EQUAL(hauled, FALSE, "a conscious, standing patient must never be pulled or put into a machine")

	H.lying = TRUE
	H.resting = TRUE
	J.set_patient(H)
	J.patient_scanned = TRUE
	J.set_state(MED_STATE_TRIAGE)
	J.work()
	TEST_ASSERT_EQUAL(J.state, MED_STATE_SLEEPER, "a patient lying down may be taken to the sleeper")

	qdel(SL)
	qdel(H)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_sleeper_no_readmit_loop/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/sleeper/SL = npc_test_med_sleeper(T, J)
	var/mob/living/carbon/human/H = new(locate(T.x + 1, T.y, T.z))
	H.adjustToxLoss(NPC_MED_TREAT_DAMAGE + NPC_MED_SLEEPER_DONE_DAMAGE)
	H.updatehealth()
	H.lying = TRUE
	H.resting = TRUE
	// The only chemical this sleeper has for toxin damage is already at the cap.
	H.reagents.add_reagent(ANTI_TOXIN, NPC_MED_SLEEPER_CHEM_CAP)
	J.set_patient(H)
	J.patient_scanned = TRUE

	J.work()
	TEST_ASSERT_EQUAL(J.state == MED_STATE_SLEEPER, FALSE, "a patient the sleeper can give nothing to must not be put into it")

	// Already inside, with nothing more to give: many thinks in the same instant must not eject.
	H.forceMove(SL)
	SL.occupant = H
	J.set_patient(H)
	J.patient_scanned = TRUE
	J.set_state(MED_STATE_SLEEPER)
	var/thinks = 40
	for(var/fire = 1 to thinks)
		J.work()
	TEST_ASSERT_EQUAL(SL.occupant, H, "the wait on a sleeper occupant is measured in time, not in thinks")

	SL.occupant = null
	qdel(H)
	qdel(SL)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_pill_count_is_deliberate/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_PILL_MAKE)
	var/list/chem = npc_test_med_chemistry(T, J)
	var/obj/machinery/chem_master/CM = chem[2]
	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(CM)
	CM.container = B
	CM.reagents.add_reagent(BICARIDINE, NPC_MED_PILL_BATCH_VOLUME)
	var/chemist_typed = 1 // the last chemist made a single pill
	CM.last_pill_amt = chemist_typed
	J.pill_target = BICARIDINE

	J.work()

	var/pills = 0
	var/strongest = 0
	for(var/obj/item/weapon/reagent_containers/pill/P in get_turf(CM))
		pills++
		strongest = max(strongest, P.reagents.total_volume)
	TEST_ASSERT_EQUAL(pills >= NPC_MED_PILL_TARGET, TRUE, "one batch must stock the target number of pills, whatever the last chemist typed (made [pills])")
	TEST_ASSERT_EQUAL(strongest < NPC_MED_PILL_BATCH_VOLUME, TRUE, "a batch must never be pressed into a single pill (strongest [strongest]u)")
	TEST_ASSERT_EQUAL(CM.last_pill_amt, chemist_typed, "the chemist's own pill count must be left as found")

	for(var/obj/item/weapon/reagent_containers/pill/P in get_turf(CM))
		qdel(P)
	qdel(CM)
	qdel(chem[1])
	qdel(J.body)
	npc_test_clear(T, 5)

/proc/npc_test_med_stalled_cryo(var/turf/T, var/datum/npc_borg_job/medic/J, var/mix_units)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = new(locate(T.x + 1, T.y, T.z))
	CRYO.stat = 0
	CRYO.node1 = CRYO // Mark plumbed for isolated unit fixture.
	CRYO.air_contents = new()
	CRYO.air_contents.temperature = T0C - NPC_MED_CRYO_MIN_BODYTEMP // well below freezing
	CRYO.air_contents.adjust_gas(GAS_OXYGEN, MOLES_CELLSTANDARD)
	CRYO.on = TRUE
	if(mix_units > 0)
		var/obj/item/weapon/reagent_containers/glass/beaker/mix = new(CRYO)
		mix.reagents.add_reagent(CRYOXADONE, mix_units)
		CRYO.beaker = mix
	var/mob/living/carbon/human/H = new(CRYO)
	CRYO.occupant = H
	H.bodytemperature = initial(H.bodytemperature) // warm, so the cell lets them out at once
	H.adjustCloneLoss(NPC_MED_CRYO_CLONE_DONE + NPC_MED_TREAT_DAMAGE)
	J.cryo_cell = CRYO
	J.set_patient(H)
	J.patient_scanned = TRUE
	J.set_state(MED_STATE_CRYO_ON)
	J.cryo_patient_last_dmg = npc_med_total_damage(H) + H.getCloneLoss()
	J.cryo_patient_start_time = world.time - NPC_MED_CRYO_TIMEOUT - NPC_THINK_WAIT
	return list(CRYO, H)

/datum/unit_test/npc_med_cryo_dry_cell_ejects_patient/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/fixture = npc_test_med_stalled_cryo(T, J, 0)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = fixture[1]
	var/mob/living/carbon/human/H = fixture[2]

	J.work()

	TEST_ASSERT_EQUAL(CRYO.occupant, null, "a patient in a cryo cell that ran dry must be ejected, not left inside")
	TEST_ASSERT_EQUAL(J.brain.memory.is_blacklisted(H), FALSE, "a patient ejected from a dry cell must not be blacklisted: they are taken back after the restock")

	qdel(H)
	qdel(CRYO)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_cryo_stalled_ejects_patient/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/fixture = npc_test_med_stalled_cryo(T, J, NPC_MED_CRYO_VOLUME)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = fixture[1]
	var/mob/living/carbon/human/H = fixture[2]

	J.work()

	TEST_ASSERT_EQUAL(CRYO.occupant, null, "a patient whose cryo care stalled must be ejected, not left inside")

	qdel(H)
	qdel(CRYO)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_cryo_open_panel_ejects_patient/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/fixture = npc_test_med_stalled_cryo(T, J, NPC_MED_CRYO_VOLUME)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = fixture[1]
	var/mob/living/carbon/human/H = fixture[2]
	CRYO.on = FALSE
	CRYO.panel_open = TRUE
	J.cryo_patient_start_time = world.time

	J.work()

	TEST_ASSERT_EQUAL(CRYO.occupant, null, "a patient in a cryo cell with an open maintenance panel must be ejected immediately")
	TEST_ASSERT_EQUAL(J.state, MED_STATE_TRIAGE, "the unit returns to triage after ejecting from an open-panel cryo cell")

	J.set_patient(H)
	J.set_state(MED_STATE_CRYO_ON)
	J.work()

	TEST_ASSERT_EQUAL(CRYO.occupant, null, "an open-panel cryo cell must not be loaded again")
	TEST_ASSERT_EQUAL(J.cryo_refused_for_patient, TRUE, "the open-panel cryo cell is refused for the patient")

	qdel(H)
	qdel(CRYO)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_console_emag_is_visible_and_reversible/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/obj/machinery/computer/npc_console/manager/C = new(T)
	C.stat = 0
	var/mob/living/carbon/human/outsider = new(locate(T.x + 1, T.y, T.z))
	var/mob/living/carbon/human/operator = new(locate(T.x - 1, T.y, T.z))
	var/obj/item/weapon/card/id/id_card = new(operator)
	id_card.access = list(access_robotics)
	if(!operator.put_in_active_hand(id_card))
		fail("test operator could not hold robotics ID")
	var/obj/item/device/multitool/tool = new(T)

	TEST_ASSERT_EQUAL(C.allowed(outsider), FALSE, "fixture: an outsider has no access")
	C.emag_act(outsider)
	TEST_ASSERT_EQUAL(C.allowed(outsider), TRUE, "an emagged console lets anybody in")
	TEST_ASSERT_EQUAL(C.emagged ? TRUE : FALSE, TRUE, "an emagged console must carry a visible emagged state")

	C.attackby(tool, outsider)
	TEST_ASSERT_EQUAL(C.allowed(outsider), TRUE, "somebody without access cannot reset the lock")
	C.attackby(tool, operator)
	TEST_ASSERT_EQUAL(C.allowed(outsider), FALSE, "an operator's multitool must restore the access lock")
	TEST_ASSERT_EQUAL(C.allowed(operator), TRUE, "the restored lock still lets operators in")

	qdel(tool)
	qdel(operator)
	qdel(outsider)
	qdel(C)
	npc_test_clear(T, 5)

/datum/unit_test/npc_console_unit_picture_is_cached/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/obj/machinery/computer/npc_console/manager/C = new(T)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(MEDICAL_MODULE)
	var/first = C.serialize_unit(U)["borgimage"]
	var/list/entry = npc_console_icon_cache[ref(U)]
	TEST_ASSERT_EQUAL(islist(entry), TRUE, "the picture must be kept after it is made")
	var/made_at = "kept"
	entry[2] = made_at // stands in for the stored picture: a second request must hand this back
	TEST_ASSERT_EQUAL(C.serialize_unit(U)["borgimage"], made_at, "an unchanged unit must be served the kept picture")
	U.icon_state = "[U.icon_state]-changed"
	TEST_ASSERT_EQUAL(C.serialize_unit(U)["borgimage"] == made_at, FALSE, "a unit whose look changed must get a new picture")
	TEST_ASSERT_EQUAL(length(first) > 0, TRUE, "fixture: a picture was made")

	npc_console_icon_cache -= ref(U)
	qdel(U)
	qdel(C)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_supplies_only_from_medbay/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/turf/next_door = locate(T.x + NPC_TEST_MED_WARD_RADIUS + 1, T.y, T.z)
	var/turf/in_ward = locate(T.x - NPC_TEST_MED_WARD_RADIUS, T.y, T.z)
	TEST_ASSERT_EQUAL(npc_med_is_medbay_area(get_area(next_door)), FALSE, "fixture: the tile next door is outside Medbay")
	TEST_ASSERT_EQUAL(get_dist(T, next_door) <= NPC_MED_BEAKER_SCAN_RADIUS, TRUE, "fixture: next door is well within the search radius")

	var/mob/living/carbon/human/H = new(T)
	var/obj/item/weapon/reagent_containers/glass/beaker/their_beaker = new(next_door)
	var/obj/item/weapon/reagent_containers/blood/their_blood = new(next_door)
	their_blood.blood_type = NPC_MED_UNIVERSAL_DONOR
	their_blood.reagents.clear_reagents()
	their_blood.reagents.add_reagent(BLOOD, their_blood.volume, list("blood_type" = NPC_MED_UNIVERSAL_DONOR, "virus2" = list()))
	TEST_ASSERT_EQUAL(npc_med_container_compatible_blood(their_blood, H), TRUE, "fixture: the blood next door would suit the patient")

	TEST_ASSERT_EQUAL(npc_med_find_beaker(T.z, T, J.brain), null, "an empty beaker outside Medbay must not be taken")
	TEST_ASSERT_EQUAL(npc_med_find_blood_container(H, T, T.z, J.brain), null, "blood outside Medbay must not be taken")

	var/obj/item/weapon/reagent_containers/glass/beaker/ward_beaker = new(in_ward)
	their_blood.forceMove(in_ward)
	TEST_ASSERT_EQUAL(npc_med_find_beaker(T.z, T, J.brain), ward_beaker, "an empty beaker inside Medbay is found")
	TEST_ASSERT_EQUAL(npc_med_find_blood_container(H, T, T.z, J.brain), their_blood, "blood inside Medbay is found")

	qdel(ward_beaker)
	qdel(their_beaker)
	qdel(their_blood)
	qdel(H)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/proc/npc_test_console_user(var/turf/T, var/list/access)
	var/mob/living/carbon/human/H = new(T)
	var/obj/item/weapon/card/id/id_card = new(H)
	id_card.access = access
	H.put_in_active_hand(id_card)
	return H

/datum/unit_test/npc_console_access_roles/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/obj/machinery/computer/npc_console/manager/C = new(T)
	C.stat = 0
	var/spawn_err = npc_borg_spawn_unit(locate(T.x + 1, T.y, T.z), NPC_JOB_IDLE, TRUE)
	if(spawn_err)
		fail("idle npc spawn failed: [spawn_err]")
		qdel(C)
		npc_test_clear(T, 5)
		return
	var/mob/living/silicon/robot/npc_unit/U = npc_last_spawned
	var/obj/machinery/recharge_station/npc_dock/dock = U.npc_dock
	var/mob/living/carbon/human/captain = npc_test_console_user(locate(T.x - 1, T.y, T.z), list(access_heads, access_captain))
	var/mob/living/carbon/human/security_head = npc_test_console_user(locate(T.x, T.y + 1, T.z), list(access_heads, access_hos))

	TEST_ASSERT_EQUAL(C.allowed(security_head), FALSE, "a head of staff of another department must not have console access")
	var/list/head_data = C.ui_data(security_head)
	TEST_ASSERT_EQUAL(head_data["can_control"], FALSE, "a head of staff without access must be shown a read-only console")
	TEST_ASSERT_EQUAL(C.perform_action(security_head, "pause", list("ref" = ref(U))), FALSE, "a head of staff without access must be refused the action")
	TEST_ASSERT_EQUAL(U.npc_brain.paused, FALSE, "a refused action must not pause the unit")

	TEST_ASSERT_EQUAL(C.allowed(captain), TRUE, "the Captain must have console access")
	TEST_ASSERT_EQUAL(C.perform_action(captain, "pause", list("ref" = ref(U))), TRUE, "the Captain must be able to pause a unit")
	TEST_ASSERT_EQUAL(U.npc_brain.paused, TRUE, "the Captain's action must pause the unit")

	qdel(security_head)
	qdel(captain)
	npc_borg_despawn_unit(U)
	if(dock)
		qdel(dock)
	qdel(C)
	npc_test_clear(T, 5)

/proc/npc_test_med_cloning(var/turf/T, var/datum/npc_borg_job/medic/J)
	var/obj/machinery/computer/cloning/CC = new(locate(T.x + 1, T.y, T.z))
	CC.stat = 0
	var/obj/machinery/cloning/clonepod/POD = new(locate(T.x + 2, T.y, T.z))
	POD.stat = 0
	POD.biomass = NPC_MED_CLONE_BIOMASS
	CC.updatemodules()
	J.cloning_console = CC
	return list(CC, POD)

/proc/npc_test_med_clone_record(var/obj/machinery/computer/cloning/CC, var/mob/living/carbon/human/H, var/record_ckey)
	if(!H.mind)
		H.mind = new /datum/mind()
	H.mind.current = H
	var/datum/dna2/record/R = new()
	R.ckey = record_ckey
	R.mind = "\ref[H.mind]"
	R.dna = new()
	R.dna.real_name = H.real_name
	CC.records += R
	return R

/datum/unit_test/npc_med_prescan_record_is_left_alone/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/cloning = npc_test_med_cloning(T, J)
	var/obj/machinery/computer/cloning/CC = cloning[1]
	var/obj/machinery/cloning/clonepod/POD = cloning[2]
	var/obj/machinery/sleeper/SL = npc_test_med_sleeper(T, J)
	var/mob/living/carbon/human/crew = new(locate(T.x - NPC_TEST_MED_WARD_RADIUS, T.y - NPC_TEST_MED_WARD_RADIUS, T.z))
	var/datum/dna2/record/R = npc_test_med_clone_record(CC, crew, "prescanned")
	var/menu_before = CC.menu
	TEST_ASSERT_EQUAL(npc_med_find_clone_pod(CC, TRUE, TRUE), POD, "fixture: the pod is linked, empty and stocked, ready to clone")
	var/mob/living/carbon/human/hurt = new(locate(T.x - 1, T.y, T.z))
	hurt.adjustToxLoss(NPC_MED_TREAT_DAMAGE + NPC_MED_SLEEPER_DONE_DAMAGE)
	hurt.updatehealth()
	hurt.lying = TRUE
	hurt.resting = TRUE

	var/tried_to_clone = FALSE
	var/took_patient = FALSE
	var/thinks = 12
	for(var/fire = 1 to thinks)
		J.work()
		if(J.state == MED_STATE_CLONE_START)
			tried_to_clone = TRUE
		if(J.patient == hurt && J.state == MED_STATE_SLEEPER)
			took_patient = TRUE

	TEST_ASSERT_EQUAL(tried_to_clone, FALSE, "a record the unit did not make must never send it to start a clone")
	TEST_ASSERT_EQUAL(took_patient, TRUE, "the non-critical patient must be treated while a pre-scan sits in the console")
	TEST_ASSERT_EQUAL(CC.active_record, null, "the console's open record must be left alone")
	TEST_ASSERT_EQUAL(CC.menu, menu_before, "the console's screen must be left alone")
	TEST_ASSERT_EQUAL((R in CC.records), TRUE, "the pre-scan record must stay in the console")
	TEST_ASSERT_EQUAL(length(POD.occupants), 0, "nobody may be cloned")

	if(SL.occupant == hurt)
		SL.occupant = null
	crew.mind = null
	qdel(hurt)
	qdel(crew)
	qdel(SL)
	qdel(POD)
	qdel(CC)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_clone_only_own_dead_record/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/cloning = npc_test_med_cloning(T, J)
	var/obj/machinery/computer/cloning/CC = cloning[1]
	var/obj/machinery/cloning/clonepod/POD = cloning[2]
	var/mob/living/carbon/human/alive = new(locate(T.x - 1, T.y, T.z))
	var/mob/living/carbon/human/dead = new(locate(T.x, T.y + 1, T.z))
	dead.death()
	var/datum/dna2/record/theirs = npc_test_med_clone_record(CC, alive, "somebodyelse")
	var/datum/dna2/record/own = npc_test_med_clone_record(CC, dead, "thedead")

	TEST_ASSERT_EQUAL(npc_med_record_clonable(own, dead), TRUE, "the corpse's own record, mind in the dead body, may be cloned")
	TEST_ASSERT_EQUAL(npc_med_record_clonable(theirs, dead), FALSE, "another person's record must never be cloned for this corpse")
	dead.mind.current = alive // the mind has moved on into a living body
	TEST_ASSERT_EQUAL(npc_med_record_clonable(own, dead), FALSE, "a record whose mind is in a living body must not be cloned")

	// The corpse's record is gone from the console: the unit does not fall back on somebody else's.
	CC.records -= own
	J.set_corpse(dead)
	J.clone_target_ckey = own.ckey
	J.set_state(MED_STATE_CLONE_START)
	J.work()
	TEST_ASSERT_EQUAL(J.state, MED_STATE_MORGUE, "with its record gone the corpse goes to the morgue")
	TEST_ASSERT_EQUAL((theirs in CC.records), TRUE, "another person's record must not be used instead")
	TEST_ASSERT_EQUAL(length(POD.occupants), 0, "nobody may be cloned")

	alive.mind = null
	dead.mind = null
	qdel(own)
	qdel(alive)
	qdel(dead)
	qdel(POD)
	qdel(CC)
	qdel(J.body)
	npc_test_clear(T, 5)

/proc/npc_test_med_growing_clone(var/obj/machinery/cloning/clonepod/POD, var/datum/npc_borg_job/medic/J)
	var/mob/living/carbon/human/clone = new(POD)
	clone.adjustCloneLoss(NPC_MED_CRYO_CLONE_DONE + NPC_MED_TREAT_DAMAGE)
	POD.occupants += clone
	POD.working = TRUE
	POD.locked = TRUE
	J.clone_pod = POD
	J.clone_wait_start = world.time
	J.set_state(MED_STATE_CLONE_WAIT)
	return clone

/datum/unit_test/npc_med_crit_preempts_clone_wait/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/cloning = npc_test_med_cloning(T, J)
	var/obj/machinery/cloning/clonepod/POD = cloning[2]
	var/mob/living/carbon/human/clone = npc_test_med_growing_clone(POD, J)

	J.work()
	TEST_ASSERT_EQUAL(J.state, MED_STATE_CLONE_WAIT, "fixture: with nobody dying the unit waits at the pod")
	TEST_ASSERT_EQUAL(J.patient, null, "a clone still in its pod is not a patient")

	var/mob/living/carbon/human/dying = new(locate(T.x - 1, T.y, T.z))
	dying.adjustOxyLoss(dying.maxHealth + NPC_MED_TREAT_DAMAGE)
	dying.updatehealth()
	TEST_ASSERT_EQUAL(dying.health <= NPC_MED_CRIT_HEALTH, TRUE, "fixture: the new patient is critical")
	J.next_patient_scan = 0 // the look-for-patients interval has passed
	J.work()

	TEST_ASSERT_EQUAL(J.patient, dying, "a critical patient must take the unit away from a growing clone")
	TEST_ASSERT_EQUAL(J.state == MED_STATE_CLONE_WAIT, FALSE, "the unit must not keep standing at the pod")
	TEST_ASSERT_EQUAL((clone in POD.occupants), TRUE, "the pod is left to finish on its own")

	POD.occupants.Cut()
	qdel(clone)
	qdel(dying)
	qdel(POD)
	qdel(cloning[1])
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_clone_wait_timeout_no_pingpong/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/cloning = npc_test_med_cloning(T, J)
	var/obj/machinery/cloning/clonepod/POD = cloning[2]
	var/mob/living/carbon/human/clone = npc_test_med_growing_clone(POD, J)
	J.clone_wait_start = world.time - NPC_MED_CLONE_TIMEOUT - NPC_THINK_WAIT

	J.work()
	TEST_ASSERT_EQUAL(J.state == MED_STATE_CLONE_WAIT, FALSE, "fixture: the wait timed out")
	var/went_back = FALSE
	var/thinks = 8
	for(var/fire = 1 to thinks)
		J.work()
		if(J.state == MED_STATE_CLONE_WAIT)
			went_back = TRUE
	TEST_ASSERT_EQUAL(went_back, FALSE, "after a timeout the unit must not go straight back to wait on the same pod")
	TEST_ASSERT_EQUAL(J.clone_wait_start, 0, "the timed-out wait's start time must be cleared")

	POD.occupants.Cut()
	qdel(clone)
	qdel(POD)
	qdel(cloning[1])
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_failed_corpse_is_released/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/mob/living/carbon/human/dead = new(locate(T.x, T.y + 1, T.z))
	dead.death()
	TEST_ASSERT_EQUAL(npc_med_find_corpse(T.z, J.brain), dead, "fixture: the corpse is there to be found")
	J.set_corpse(dead)
	J.set_state(MED_STATE_CLONE_SCAN)

	for(var/failure = 1 to NPC_MED_MAX_PIPELINE_TRIES)
		J.pipeline_fail("no route to DNA scanner")
		J.pipeline_first_fail = world.time - NPC_MED_PIPELINE_FAIL_TIME // the step has been failing for a while

	TEST_ASSERT_EQUAL(J.state, MED_STATE_STANDBY, "fixture: the failures put the unit on standby")
	TEST_ASSERT_EQUAL(J.corpse, null, "a corpse the unit cannot move must be let go")
	TEST_ASSERT_EQUAL(npc_box_taken(dead, null), FALSE, "the claim on the corpse must be dropped")
	TEST_ASSERT_EQUAL(J.brain.memory.is_blacklisted(dead) ? TRUE : FALSE, TRUE, "the corpse must be left alone for a while")
	TEST_ASSERT_EQUAL(npc_med_find_corpse(T.z, J.brain), null, "the unit must not pick the same corpse again at once")

	qdel(dead)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_corpse_in_crew_hands_is_left/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/turf/corpse_turf = locate(T.x, T.y + 1, T.z)
	var/mob/living/carbon/human/dead = new(corpse_turf)
	dead.death()
	var/mob/living/carbon/human/doctor = new(locate(T.x + 1, T.y + 1, T.z))
	TEST_ASSERT_EQUAL(npc_med_find_corpse(T.z, J.brain), dead, "fixture: a corpse nobody is handling is found")

	dead.pulledby = doctor
	TEST_ASSERT_EQUAL(npc_med_find_corpse(T.z, J.brain), null, "a corpse a doctor is pulling must be left alone")
	dead.pulledby = J.body
	TEST_ASSERT_EQUAL(npc_med_find_corpse(T.z, J.brain), dead, "the unit's own pull does not count as somebody else's")
	dead.pulledby = null

	var/obj/structure/bed/bed = new(corpse_turf)
	dead.locked_to = bed
	TEST_ASSERT_EQUAL(npc_med_find_corpse(T.z, J.brain), null, "a buckled corpse must be left alone")
	dead.locked_to = null
	qdel(bed)

	var/obj/machinery/optable/table = new(corpse_turf)
	TEST_ASSERT_EQUAL(npc_med_find_corpse(T.z, J.brain), null, "a corpse on the operating table must be left alone")
	qdel(table)

	var/datum/organ/external/chest = dead.get_organ(LIMB_CHEST)
	chest.open = TRUE
	TEST_ASSERT_EQUAL(npc_med_find_corpse(T.z, J.brain), null, "a corpse with an incision open must be left alone")
	chest.open = FALSE
	TEST_ASSERT_EQUAL(npc_med_find_corpse(T.z, J.brain), dead, "fixture: the corpse is free again")

	// The doctor takes the corpse while the unit is on its way to it.
	J.set_corpse(dead)
	J.set_state(MED_STATE_MORGUE)
	dead.pulledby = doctor
	J.work()
	TEST_ASSERT_EQUAL(J.corpse, null, "a corpse a doctor takes over must be let go")
	TEST_ASSERT_EQUAL(dead.pulledby, doctor, "the unit must not pull the corpse out of the doctor's hands")

	dead.pulledby = null
	qdel(doctor)
	qdel(dead)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/proc/npc_test_med_morgue(var/turf/T, var/datum/npc_borg_job/medic/J)
	var/obj/structure/morgue/MG = new(locate(T.x - 1, T.y + 1, T.z))
	MG.dir = EAST
	J.target_morgue = MG
	return MG

/datum/unit_test/npc_med_corpse_tray_drag_gives_up/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/structure/morgue/MG = npc_test_med_morgue(T, J)
	var/mob/living/carbon/human/dead = new(locate(T.x + 1, T.y + 1, T.z))
	dead.death()
	dead.anchored = TRUE
	J.set_corpse(dead)
	J.target_morgue = MG
	J.set_state(MED_STATE_MORGUE)

	var/thinks = NPC_MED_CORPSE_STEP_TRIES * 4
	for(var/fire = 1 to thinks)
		J.work()
		if(!J.corpse)
			break

	TEST_ASSERT_EQUAL(J.corpse, null, "a corpse that will not go onto the tray must be given up")
	TEST_ASSERT_EQUAL(J.state, MED_STATE_STANDBY, "the unit stands by after giving the corpse up")
	TEST_ASSERT_EQUAL(J.brain.memory.is_blacklisted(dead) ? TRUE : FALSE, TRUE, "the corpse must be left alone for a while")
	TEST_ASSERT_EQUAL(isturf(dead.loc), TRUE, "the corpse stays where it was")
	TEST_ASSERT_EQUAL(MG.connected, null, "the empty tray must be pushed back in")

	qdel(dead)
	if(MG.connected)
		qdel(MG.connected)
	qdel(MG)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_corpse_tray_close_gives_up/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/structure/morgue/MG = npc_test_med_morgue(T, J)
	MG.open_up()
	TEST_ASSERT_EQUAL(!!MG.connected, TRUE, "fixture: the tray is out")
	var/mob/living/carbon/human/dead = new(locate(T.x + 1, T.y + 1, T.z))
	dead.death()
	dead.forceMove(MG.connected.loc)
	dead.anchored = TRUE
	dead.density = FALSE // a corpse lies flat: the tray slides out under it
	J.set_corpse(dead)
	J.target_morgue = MG
	J.set_state(MED_STATE_MORGUE)

	var/closes = 0
	var/thinks = NPC_MED_CORPSE_STEP_TRIES * 6
	for(var/fire = 1 to thinks)
		var/was_open = MG.connected ? TRUE : FALSE
		J.work()
		if(was_open && !MG.connected)
			closes++
		if(!J.corpse)
			break

	TEST_ASSERT_EQUAL(J.corpse, null, "a corpse the tray will not take in must be given up")
	TEST_ASSERT_EQUAL(closes <= NPC_MED_CORPSE_STEP_TRIES, TRUE, "the tray must not be shut more than [NPC_MED_CORPSE_STEP_TRIES] times (was [closes])")
	TEST_ASSERT_EQUAL(isturf(dead.loc), TRUE, "the corpse stays where it was")

	qdel(dead)
	if(MG.connected)
		qdel(MG.connected)
	qdel(MG)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_tray_not_shut_on_bystander/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/structure/morgue/MG = npc_test_med_morgue(T, J)
	var/turf/tray_turf = locate(T.x, T.y + 1, T.z)
	MG.open_up()
	TEST_ASSERT_EQUAL(!!MG.connected, TRUE, "fixture: the tray is out")
	var/mob/living/carbon/human/dead = new(locate(T.x + 1, T.y + 1, T.z))
	dead.death()
	dead.forceMove(tray_turf)
	var/mob/living/carbon/human/bystander = new(locate(T.x + 1, T.y + 1, T.z))
	bystander.forceMove(tray_turf)
	J.set_corpse(dead)
	J.target_morgue = MG
	J.set_state(MED_STATE_MORGUE)

	var/thinks = NPC_MED_CORPSE_STEP_TRIES * 4
	for(var/fire = 1 to thinks)
		J.work()
		if(!J.corpse)
			break

	TEST_ASSERT_EQUAL(bystander.loc, tray_turf, "a living person on the tray must not be shut into the morgue")
	TEST_ASSERT_EQUAL(J.corpse, null, "the unit gives the corpse up rather than wait at the tray for good")

	qdel(bystander)
	qdel(dead)
	if(MG.connected)
		qdel(MG.connected)
	qdel(MG)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_post_clone_is_the_pods_clone/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/cloning = npc_test_med_cloning(T, J)
	var/obj/machinery/cloning/clonepod/POD = cloning[2]
	var/mob/living/carbon/human/clone = npc_test_med_growing_clone(POD, J)
	var/mob/living/carbon/human/veteran = new(locate(T.x, T.y + 1, T.z))
	veteran.times_cloned = 1
	J.work()
	TEST_ASSERT_EQUAL(J.state, MED_STATE_CLONE_WAIT, "fixture: the unit waits at the pod")

	// The pod empties, but its clone does not come out alive and whole: it is gone.
	POD.occupants.Cut()
	POD.working = FALSE
	POD.locked = FALSE
	qdel(clone)
	J.work()

	TEST_ASSERT_EQUAL(J.post_clone_patient, null, "somebody cloned earlier must not be taken for the pod's clone")
	TEST_ASSERT_EQUAL(J.state == MED_STATE_POST_CLONE, FALSE, "with the pod's clone gone there is no post-clone care to give")

	qdel(veteran)
	qdel(POD)
	qdel(cloning[1])
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_clone_scan_leaves_scanner_unlocked/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/computer/cloning/CC = new(locate(T.x + 1, T.y, T.z))
	CC.stat = 0
	var/obj/machinery/dna_scannernew/SC = new(locate(T.x + 2, T.y, T.z))
	SC.stat = 0
	CC.updatemodules()
	var/mob/living/carbon/human/dead = new(locate(T.x + 1, T.y + 1, T.z))
	dead.death()
	dead.mind = new /datum/mind()
	J.cloning_console = CC
	J.clone_scanner = SC
	J.set_corpse(dead)
	J.set_state(MED_STATE_CLONE_SCAN)

	var/thinks = 40
	for(var/fire = 1 to thinks)
		J.work()
		if(CC.loading || J.clone_scan_waiting)
			break

	TEST_ASSERT_EQUAL(SC.occupant, dead, "fixture: the corpse is in the scanner")
	TEST_ASSERT_EQUAL(J.clone_scan_waiting, TRUE, "fixture: the scan was asked for")
	TEST_ASSERT_EQUAL(SC.locked ? TRUE : FALSE, FALSE, "the scanner must not be locked for a scan")

	CC.loading = 0
	SC.occupant = null
	dead.mind = null
	qdel(dead)
	qdel(SC)
	qdel(CC)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_triage_look_is_rate_limited/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	J.work() // the unit looks, and finds nobody
	TEST_ASSERT_EQUAL(J.next_patient_scan, world.time + NPC_MED_SCAN_INTERVAL, "a look by triage must start the interval to the next one")

	var/mob/living/carbon/human/hurt = new(locate(T.x - 1, T.y, T.z))
	hurt.adjustToxLoss(NPC_MED_TREAT_DAMAGE + NPC_MED_SLEEPER_DONE_DAMAGE)
	hurt.updatehealth()
	var/mob/living/carbon/human/dead = new(locate(T.x, T.y + 1, T.z))
	dead.death()

	// The first look found nobody, so the chores were considered. Forget that they were.
	J.cryo_backoff_until = 0
	J.pill_backoff_until = 0
	J.set_state(MED_STATE_TRIAGE)
	J.work()
	TEST_ASSERT_EQUAL(J.patient, null, "triage sent back within the interval must not look for patients again")
	TEST_ASSERT_EQUAL(J.corpse, null, "triage sent back within the interval must not look for corpses again")
	TEST_ASSERT_EQUAL(J.state, MED_STATE_STANDBY, "without a look the unit waits for the next one")
	TEST_ASSERT_EQUAL(J.cryo_backoff_until + J.pill_backoff_until, 0, "no chore may be considered before a look has found no patient")

	J.next_patient_scan = world.time // the interval has passed
	J.set_state(MED_STATE_TRIAGE)
	J.work()
	TEST_ASSERT_EQUAL(J.patient, hurt, "once the interval has passed triage looks and takes the patient")

	qdel(hurt)
	qdel(dead)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/proc/npc_test_walk_east(var/datum/npc_actor/A, var/turf/T, var/tiles)
	var/list/route = list()
	for(var/step = 1 to tiles)
		route += locate(T.x + step, T.y, T.z)
	A.in_tick = TRUE
	A.begin_path(route.Copy()) // the actor eats its path as it walks
	return route

/datum/unit_test/npc_actor_goes_round_standing_mob/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_STANDBY)
	var/datum/npc_actor/A = J.brain.actor
	var/route_tiles = 5
	var/list/route = npc_test_walk_east(A, T, route_tiles)
	var/turf/goal = route[route_tiles]
	var/mob/living/carbon/human/stander = new(route[1])
	stander.anchored = TRUE // stays where it is whatever walks into it

	// One obstacle wait, then a tile a fire for the way round (two tiles longer than the way through).
	var/fires = NPC_OBSTACLE_WAIT_LIMIT + 1 + route_tiles + 2 + 1
	for(var/fire = 1 to fires)
		A.step_path()
		if(get_turf(J.body) == goal)
			break
	A.in_tick = FALSE

	TEST_ASSERT_EQUAL(get_turf(J.body), goal, "the unit must go round somebody standing on its route (err=[A.last_error])")
	TEST_ASSERT_EQUAL(get_turf(stander), route[1], "the person standing there is not moved when there is a way round")

	qdel(stander)
	qdel(J.body)
	npc_test_clear(T, 8)

/datum/unit_test/npc_actor_walks_into_standing_mob/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/route_tiles = 4
	var/list/rec = list()
	for(var/dx = -1 to route_tiles + 1)
		npc_test_make(locate(T.x + dx, T.y + 1, T.z), /turf/simulated/wall, null, rec)
		npc_test_make(locate(T.x + dx, T.y - 1, T.z), /turf/simulated/wall, null, rec)
	npc_test_make(locate(T.x - 1, T.y, T.z), /turf/simulated/wall, null, rec) // no way round behind the unit either

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_STANDBY)
	var/datum/npc_actor/A = J.brain.actor
	var/list/route = npc_test_walk_east(A, T, route_tiles)
	var/mob/living/carbon/human/stander = new(route[1])
	sleep(1) // the swap rule wants both to have been standing for a moment

	// One obstacle wait, the bump, and a few fires for the step that follows it.
	var/fires = NPC_OBSTACLE_WAIT_LIMIT + 1 + NPC_STEP_RETRY_EXCLUDE
	for(var/fire = 1 to fires)
		A.step_path()
		sleep(1) // the game handles the bump in its own time (`to_bump` spawns)
		if(get_turf(J.body) == route[1])
			break
	A.in_tick = FALSE

	TEST_ASSERT_EQUAL(get_turf(J.body), route[1], "the unit must walk into somebody standing in a one-tile passage and get past or push on (err=[A.last_error])")
	TEST_ASSERT_EQUAL(get_turf(stander) == route[1], FALSE, "the person is swapped or pushed off the tile by the game's own rule")

	A.stop_walk()
	qdel(stander)
	qdel(J.body)
	npc_test_restore(rec)
	npc_test_clear(T, 8)

/datum/unit_test/npc_med_blocked_walk_gives_up_in_time/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_SLEEPER)
	var/datum/npc_actor/A = J.brain.actor
	var/mob/living/carbon/human/hurt = new(locate(T.x + 3, T.y, T.z))
	J.set_patient(hurt)
	var/turf/blocked = locate(T.x + 1, T.y, T.z)
	var/first_block = world.time + NPC_THINK_WAIT

	A.mover_block_turf = blocked
	A.mover_block_time = first_block
	TEST_ASSERT_EQUAL(J.route_blocked_too_long(), FALSE, "the first blocked walk starts the wait")
	A.mover_block_time = first_block + NPC_MED_WALK_BLOCKED_WAIT / 2
	TEST_ASSERT_EQUAL(J.route_blocked_too_long(), FALSE, "half the wait is not yet too long")
	TEST_ASSERT_EQUAL(J.patient, hurt, "the patient is kept while the unit waits")

	A.mover_block_time = first_block + NPC_MED_WALK_BLOCKED_WAIT
	J.work()
	TEST_ASSERT_EQUAL(J.patient, null, "after the full wait the job is given up")
	TEST_ASSERT_EQUAL(J.state, MED_STATE_STANDBY, "the unit stands by after giving the job up")
	TEST_ASSERT_EQUAL(J.brain.memory.is_blacklisted(hurt) ? TRUE : FALSE, TRUE, "the patient is left alone for a moment")
	TEST_ASSERT_EQUAL(J.brain.memory.blacklist[hurt] <= world.time + NPC_MED_MOVER_BLACKLIST_TIME, TRUE, "a patient given up because somebody stood in the way is left alone only briefly")

	qdel(hurt)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_pipeline_fail_needs_time/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_SLEEPER)
	var/mob/living/carbon/human/hurt = new(locate(T.x + 1, T.y, T.z))
	var/mob/living/carbon/human/dead = new(locate(T.x, T.y + 1, T.z))
	dead.death()
	J.set_corpse(dead)
	J.set_patient(hurt)
	TEST_ASSERT_EQUAL(J.corpse, dead, "fixture: the unit holds a corpse and a patient")

	for(var/failure = 1 to NPC_MED_MAX_PIPELINE_TRIES)
		J.pipeline_fail("no route to sleeper")
	TEST_ASSERT_EQUAL(J.patient, hurt, "failures within a second must not give the patient up")

	sleep(NPC_MED_PIPELINE_FAIL_TIME + NPC_THINK_WAIT)
	J.pipeline_fail("no route to sleeper")
	TEST_ASSERT_EQUAL(J.patient, null, "a step that kept failing for the named time gives the patient up")
	TEST_ASSERT_EQUAL(J.brain.memory.blacklist[hurt] > world.time + NPC_MED_MOVER_BLACKLIST_TIME, TRUE, "with nobody in the way the patient is left alone for the full time")
	TEST_ASSERT_EQUAL(J.corpse, dead, "the corpse in hand is not given up over a patient's failure")

	qdel(hurt)
	qdel(dead)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_unhelpable_patient_is_deferred/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	// Poisoned, medicine already at its dose, no machine to use: nothing more to give.
	var/mob/living/carbon/human/stuck = new(locate(T.x - 1, T.y, T.z))
	stuck.adjustToxLoss(NPC_MED_TREAT_DAMAGE * 4)
	stuck.updatehealth()
	stuck.reagents.add_reagent(TRICORDRAZINE, NPC_MED_HYPO_TRICORD_TARGET)
	TEST_ASSERT_EQUAL(npc_med_find_patient(T.z, J.brain, null), stuck, "fixture: the patient counts as needing care")

	var/thinks = 6
	for(var/fire = 1 to thinks)
		J.next_patient_scan = 0 // each think is a fresh look
		J.work()
	TEST_ASSERT_EQUAL(J.patient, null, "fixture: there is nothing to do for the patient")
	TEST_ASSERT_EQUAL(J.cryo_backoff_until + J.pill_backoff_until > 0, TRUE, "the chores must get their turn while such a patient lies in Medbay")

	var/mob/living/carbon/human/other = new(locate(T.x + 1, T.y, T.z))
	other.adjustToxLoss(NPC_MED_TREAT_DAMAGE * 2)
	other.updatehealth()
	var/took_other = FALSE
	for(var/fire = 1 to thinks)
		J.next_patient_scan = 0
		J.work()
		if(J.patient == other)
			took_other = TRUE
			break
	TEST_ASSERT_EQUAL(took_other, TRUE, "a less damaged patient who can be helped must not wait behind one who cannot")

	J.release_patient()
	J.set_state(MED_STATE_STANDBY)
	stuck.adjustOxyLoss(stuck.maxHealth)
	stuck.updatehealth()
	TEST_ASSERT_EQUAL(stuck.health <= NPC_MED_CRIT_HEALTH, TRUE, "fixture: the first patient is now critical")
	J.next_patient_scan = 0
	J.work()
	TEST_ASSERT_EQUAL(J.patient, stuck, "a passed-over patient who goes critical is taken at once")

	qdel(stuck)
	qdel(other)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_pill_batch_is_whole_pills/start()
	var/obj/machinery/chem_dispenser/CD = new(null)
	var/list/disp = CD.dispensable_reagents.Copy()
	qdel(CD)

	for(var/chem in npc_med_pill_targets())
		var/list/plan = npc_med_plan_recipe(chem, disp, NPC_MED_PILL_BATCH_VOLUME, FALSE, NPC_MED_PILL_UNITS)
		if(!plan)
			continue // not every medicine comes out of every dispenser
		var/yield = plan["yield"]
		TEST_ASSERT_EQUAL(yield > 0 && yield <= NPC_MED_PILL_BATCH_VOLUME, TRUE, "[chem]: the batch must fit the beaker (was [yield]u)")
		TEST_ASSERT_EQUAL(yield % NPC_MED_PILL_UNITS, 0, "[chem]: a batch of [yield]u does not divide into [NPC_MED_PILL_UNITS]u pills")

	var/list/bicaridine = npc_med_plan_recipe(BICARIDINE, disp, NPC_MED_PILL_BATCH_VOLUME, FALSE, NPC_MED_PILL_UNITS)
	TEST_ASSERT_NOTNULL(bicaridine, "fixture: bicaridine comes out of the stock dispenser")

/datum/unit_test/npc_med_treats_patients_while_clone_grows/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/cloning = npc_test_med_cloning(T, J)
	var/obj/machinery/cloning/clonepod/POD = cloning[2]
	var/mob/living/carbon/human/clone = npc_test_med_growing_clone(POD, J)
	var/mob/living/carbon/human/hurt = new(locate(T.x - 1, T.y, T.z))
	hurt.adjustToxLoss(NPC_MED_TREAT_DAMAGE * 4)
	hurt.updatehealth()
	TEST_ASSERT_EQUAL(hurt.health > NPC_MED_CRIT_HEALTH, TRUE, "fixture: the patient is not critical")

	J.next_patient_scan = 0
	J.work()
	TEST_ASSERT_EQUAL(J.patient, hurt, "a non-critical patient must be treated while a clone grows")
	TEST_ASSERT_EQUAL(J.state == MED_STATE_CLONE_WAIT, FALSE, "the unit must not stand at the pod with a patient waiting")
	var/thinks = 4
	for(var/fire = 1 to thinks)
		J.work()
	TEST_ASSERT_EQUAL(J.state == MED_STATE_CLONE_WAIT, FALSE, "the unit must not go back to the pod while the patient needs it")
	TEST_ASSERT_EQUAL((clone in POD.occupants), TRUE, "the pod is left to grow the clone")

	// The pod finishes while the unit is busy with the patient.
	POD.occupants.Cut()
	POD.working = FALSE
	POD.locked = FALSE
	clone.forceMove(locate(T.x, T.y - 1, T.z))
	J.set_patient(hurt)
	J.set_state(MED_STATE_TRIAGE)
	J.work()
	TEST_ASSERT_EQUAL(J.state, MED_STATE_POST_CLONE, "a clone that has come out is tended before non-critical care goes on")
	TEST_ASSERT_EQUAL(J.post_clone_patient, clone, "the clone tended is the one that grew in the pod")

	qdel(clone)
	qdel(hurt)
	qdel(POD)
	qdel(cloning[1])
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_clone_starts_for_own_corpse/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/cloning = npc_test_med_cloning(T, J)
	var/obj/machinery/computer/cloning/CC = cloning[1]
	var/obj/machinery/cloning/clonepod/POD = cloning[2]
	var/mob/living/carbon/human/dead = new(locate(T.x, T.y + 1, T.z))
	dead.death()
	var/datum/dna2/record/own = npc_test_med_clone_record(CC, dead, "thedead")
	own.dna = dead.dna.Clone()
	var/datum/mind/dead_mind = dead.mind

	J.set_corpse(dead)
	J.clone_target_ckey = own.ckey
	J.set_state(MED_STATE_CLONE_START)
	J.work()

	TEST_ASSERT_EQUAL(length(POD.occupants), 1, "the pod must be growing the clone")
	TEST_ASSERT_EQUAL(length(CC.records), 0, "the console uses the record up when the clone starts")
	TEST_ASSERT_EQUAL(J.state, MED_STATE_CLONE_WAIT, "the unit waits on the clone it started")
	TEST_ASSERT_EQUAL(J.clone_pod, POD, "the unit watches the pod it started")

	for(var/mob/living/grown in POD.occupants)
		grown.mind = null
		grown.ckey = null
		POD.occupants -= grown
		qdel(grown)
	if(dead_mind)
		dead_mind.current = null
	dead.mind = null
	qdel(dead)
	qdel(POD)
	qdel(CC)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_clone_tracks_started_pod/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/cloning = npc_test_med_cloning(T, J)
	var/obj/machinery/computer/cloning/CC = cloning[1]
	var/obj/machinery/cloning/clonepod/POD1 = cloning[2]
	var/mob/living/carbon/human/other_clone = new(POD1)
	POD1.occupants += other_clone
	POD1.working = TRUE
	var/obj/machinery/cloning/clonepod/POD2 = new(locate(T.x + 1, T.y + 1, T.z))
	POD2.stat = 0
	POD2.biomass = NPC_MED_CLONE_BIOMASS
	CC.pods += POD2
	var/mob/living/carbon/human/dead = new(locate(T.x, T.y + 1, T.z))
	dead.death()
	var/datum/dna2/record/own = npc_test_med_clone_record(CC, dead, "thedead2")
	own.dna = dead.dna.Clone()
	var/datum/mind/dead_mind = dead.mind

	J.set_corpse(dead)
	J.clone_target_ckey = own.ckey
	J.set_state(MED_STATE_CLONE_START)
	J.work()

	TEST_ASSERT_EQUAL(length(POD2.occupants), 1, "the second pod must be growing the clone")
	TEST_ASSERT_EQUAL(J.state, MED_STATE_CLONE_WAIT, "the unit waits on the clone it started")
	TEST_ASSERT_EQUAL(J.clone_pod, POD2, "the unit must track the pod it started, not the already-busy pod")

	for(var/mob/living/grown in POD2.occupants)
		grown.mind = null
		grown.ckey = null
		POD2.occupants -= grown
		qdel(grown)
	POD1.occupants -= other_clone
	qdel(other_clone)
	if(dead_mind)
		dead_mind.current = null
	dead.mind = null
	qdel(dead)
	qdel(POD2)
	qdel(POD1)
	qdel(CC)
	qdel(J.body)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_crit_preempts_clone_work/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/mob/living/carbon/human/dead = new(locate(T.x, T.y + 1, T.z))
	dead.death()
	var/mob/living/carbon/human/fresh_clone = new(locate(T.x + 1, T.y + 1, T.z))
	var/mob/living/carbon/human/dying = new(locate(T.x - 1, T.y, T.z))
	dying.adjustOxyLoss(dying.maxHealth + NPC_MED_TREAT_DAMAGE)
	dying.updatehealth()
	TEST_ASSERT_EQUAL(dying.health <= NPC_MED_CRIT_HEALTH, TRUE, "fixture: the patient is critical")

	for(var/clone_state in list(MED_STATE_CLONE_SCAN, MED_STATE_CLONE_START, MED_STATE_POST_CLONE))
		J.release_patient()
		if(clone_state == MED_STATE_POST_CLONE)
			J.post_clone_patient = fresh_clone
		else
			J.set_corpse(dead)
		J.set_state(clone_state)
		J.next_patient_scan = 0 // the look-for-patients interval has passed
		J.work()
		TEST_ASSERT_EQUAL(J.patient, dying, "[clone_state]: a critical patient must take the unit away")
		TEST_ASSERT_EQUAL(J.state, MED_STATE_TRIAGE, "[clone_state]: the unit must turn to the patient at once")
		TEST_ASSERT_EQUAL(J.corpse, null, "[clone_state]: the corpse is let go")
		TEST_ASSERT_EQUAL(J.post_clone_patient, null, "[clone_state]: the clone is left for later")

	qdel(dying)
	qdel(fresh_clone)
	qdel(dead)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_actor_does_not_shove_into_things/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 8)
	var/route_tiles = 4
	var/list/rec = list()
	for(var/dx = -1 to route_tiles + 1)
		npc_test_make(locate(T.x + dx, T.y + 1, T.z), /turf/simulated/wall, null, rec)
		npc_test_make(locate(T.x + dx, T.y - 1, T.z), /turf/simulated/wall, null, rec)
	npc_test_make(locate(T.x - 1, T.y, T.z), /turf/simulated/wall, null, rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_STANDBY)
	var/datum/npc_actor/A = J.brain.actor
	var/list/route = npc_test_walk_east(A, T, route_tiles)
	var/mob/living/carbon/human/stander = new(route[1])
	var/obj/machinery/recharge_station/station = new(route[2])
	sleep(1)

	var/fires = NPC_OBSTACLE_WAIT_LIMIT + 1 + NPC_STEP_RETRY_EXCLUDE
	for(var/fire = 1 to fires)
		A.step_path()
		sleep(1)
	A.in_tick = FALSE
	A.stop_walk()

	TEST_ASSERT_EQUAL(stander.loc, route[1], "somebody with a machine behind them must not be pushed into it")

	if(station.occupant == stander)
		station.occupant = null
	qdel(stander)
	qdel(station)
	qdel(J.body)
	npc_test_restore(rec)
	npc_test_clear(T, 8)

/datum/unit_test/npc_med_crit_patient_not_cycled_through_sleeper/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/sleeper/SL = npc_test_med_sleeper(T, J)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = new(locate(T.x - 1, T.y, T.z))
	CRYO.stat = 0
	CRYO.node1 = CRYO
	CRYO.air_contents = new()
	CRYO.air_contents.temperature = T20C // warm: out of the unit's reach
	CRYO.air_contents.adjust_gas(GAS_OXYGEN, MOLES_CELLSTANDARD)
	J.cryo_cell = CRYO
	var/mob/living/carbon/human/H = new(locate(T.x + 1, T.y, T.z))
	// Genetic damage only: no sleeper chemical mends it.
	H.adjustCloneLoss(H.maxHealth + NPC_MED_TREAT_DAMAGE)
	H.updatehealth()
	TEST_ASSERT_EQUAL(H.health <= NPC_MED_CRIT_HEALTH, TRUE, "fixture: the patient is critical")
	J.set_patient(H)
	J.patient_scanned = TRUE

	var/machine_pass = FALSE
	var/thinks = 30
	for(var/fire = 1 to thinks)
		npc_test_med_rested(J)
		J.work()
		if(J.state == MED_STATE_SLEEPER || J.state == MED_STATE_CRYO_ON || !isturf(H.loc))
			machine_pass = TRUE
			break
	TEST_ASSERT_EQUAL(machine_pass, FALSE, "a critical patient no machine can help must not be put through one")
	TEST_ASSERT_EQUAL((H in J.crit_holds), TRUE, "the critical patient stays in the unit's care")
	TEST_ASSERT_EQUAL(J.brain.memory.is_blacklisted(H), FALSE, "the critical patient is not blacklisted")
	TEST_ASSERT_EQUAL(length(J.deferred), 0, "the critical patient is not deferred")
	TEST_ASSERT_EQUAL(H.reagents.get_reagent_amount(INAPROVALINE) > 0, TRUE, "the unit keeps the patient stable meanwhile")

	CRYO.air_contents.temperature = T0C - NPC_MED_CRYO_MIN_BODYTEMP
	var/obj/item/weapon/reagent_containers/glass/beaker/mix = new(CRYO)
	mix.reagents.add_reagent(CRYOXADONE, NPC_MED_CRYO_VOLUME)
	CRYO.beaker = mix
	var/went_to_cryo = FALSE
	for(var/fire = 1 to thinks)
		npc_test_med_think(J)
		if(J.state == MED_STATE_CRYO_ON)
			went_to_cryo = TRUE
			break
	TEST_ASSERT_EQUAL(went_to_cryo, TRUE, "once the cryo cell is ready the critical patient is taken to it")

	if(CRYO.occupant == H)
		CRYO.occupant = null
	qdel(H)
	qdel(CRYO)
	qdel(SL)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_crit_patient_held_after_stalled_cryo/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/fixture = npc_test_med_stalled_cryo(T, J, NPC_MED_CRYO_VOLUME)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = fixture[1]
	var/mob/living/carbon/human/H = fixture[2]
	H.adjustCloneLoss(H.maxHealth + NPC_MED_CRIT_RETRY_HEALTH)
	H.updatehealth()
	TEST_ASSERT_EQUAL(H.health <= NPC_MED_CRIT_HEALTH, TRUE, "fixture: the patient is critical")
	J.cryo_patient_last_dmg = npc_med_total_damage(H) + H.getCloneLoss()

	J.work()
	TEST_ASSERT_EQUAL(CRYO.occupant, null, "cryo care that stalled ends with the patient outside")
	TEST_ASSERT_EQUAL(J.patient, H, "a critical patient stays in the unit's care after a stalled cryo pass")
	TEST_ASSERT_EQUAL(J.brain.memory.is_blacklisted(H), FALSE, "a critical patient is not blacklisted")

	var/back_in = FALSE
	var/thinks = 30
	for(var/fire = 1 to thinks)
		npc_test_med_think(J)
		if(J.state == MED_STATE_CRYO_ON || H.loc == CRYO)
			back_in = TRUE
			break
	TEST_ASSERT_EQUAL(back_in, FALSE, "with nothing changed the patient is not put back into the cell")
	TEST_ASSERT_EQUAL((H in J.crit_holds), TRUE, "the patient stays in the unit's care")

	H.adjustCloneLoss(NPC_MED_CRIT_RETRY_HEALTH)
	H.updatehealth()
	for(var/fire = 1 to thinks)
		npc_test_med_think(J)
		if(J.state == MED_STATE_CRYO_ON)
			back_in = TRUE
			break
	TEST_ASSERT_EQUAL(back_in, TRUE, "a patient getting worse is reason to try the cell again")

	if(CRYO.occupant == H)
		CRYO.occupant = null
	qdel(H)
	qdel(CRYO)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/obj/item/device/radio/borg/npc_test
	var/list/sent = list()

/obj/item/device/radio/borg/npc_test/talk_into(var/datum/speech/speech_orig, var/channel = null)
	sent += "[channel]: [speech_orig.message]"

/// Stands in for the attack delay running out between two thinks.
/proc/npc_test_med_rested(var/datum/npc_borg_job/medic/J)
	J.body.attack_delayer.next_allowed = 0

/// Opens the scan and standby gates, so a fixture does not have to sleep through them.
/proc/npc_test_med_think(var/datum/npc_borg_job/medic/J)
	J.next_patient_scan = 0
	J.standby_until = 0
	npc_test_med_rested(J)
	J.work()

/// A critical patient with genetic damage only, in a ward with no machine: nothing the unit carries mends it.
/proc/npc_test_med_hold(var/turf/T, var/datum/npc_borg_job/medic/J)
	var/mob/living/silicon/robot/U = J.body
	var/has_medical = ("Medical" in U.radio.channels) ? TRUE : FALSE
	qdel(U.radio)
	var/obj/item/device/radio/borg/npc_test/radio = new(U)
	U.radio = radio
	var/mob/living/carbon/human/H = new(locate(T.x, T.y + 1, T.z))
	H.real_name = "Hold Patient"
	H.name = H.real_name
	H.adjustCloneLoss(H.maxHealth + NPC_MED_TREAT_DAMAGE)
	H.updatehealth()
	var/thinks = 30
	for(var/fire = 1 to thinks)
		npc_test_med_think(J)
		if(J.crit_holds[H])
			break
	return list(H, radio, has_medical)

/datum/unit_test/npc_med_held_crit_calls_doctor_once/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/fixture = npc_test_med_hold(T, J)
	var/mob/living/carbon/human/H = fixture[1]
	var/obj/item/device/radio/borg/npc_test/radio = fixture[2]
	TEST_ASSERT_EQUAL(fixture[3], TRUE, "the medical module's radio carries the medical channel")
	var/datum/npc_med_crit_hold/hold = J.crit_holds[H]
	TEST_ASSERT_EQUAL(!!hold, TRUE, "a critical patient nothing more can be done for is held")
	TEST_ASSERT_EQUAL(length(radio.sent), 1, "a doctor is called once")
	var/said = length(radio.sent) ? radio.sent[1] : ""
	TEST_ASSERT_EQUAL(findtext(said, "Medical: ") == 1, TRUE, "the call goes out on the medical channel")
	TEST_ASSERT_EQUAL(findtext(said, H.name) > 0, TRUE, "the call names the patient")
	TEST_ASSERT_EQUAL(findtext(said, get_area_name(H, TRUE)) > 0, TRUE, "the call says where the patient is")
	TEST_ASSERT_EQUAL(J.brain.memory.is_blacklisted(H), FALSE, "the held patient is not blacklisted")
	TEST_ASSERT_EQUAL(length(J.deferred), 0, "the held patient is not deferred")

	var/thinks = 30
	var/check_backs = 3
	for(var/round = 1 to check_backs)
		hold.next_check = world.time
		for(var/fire = 1 to thinks)
			npc_test_med_think(J)
	TEST_ASSERT_EQUAL(length(radio.sent), 1, "check-backs do not repeat the call")

	qdel(H)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_held_crit_leaves_unit_free/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/fixture = npc_test_med_hold(T, J)
	var/mob/living/carbon/human/H = fixture[1]
	TEST_ASSERT_EQUAL(!!J.crit_holds[H], TRUE, "fixture: the critical patient is held")

	var/list/chem = npc_test_med_chemistry(T, J)
	var/mob/living/carbon/human/other = new(locate(T.x, T.y - 1, T.z))
	other.adjustToxLoss(NPC_MED_TREAT_DAMAGE * 2)
	other.updatehealth()
	var/treated_other = FALSE
	var/did_chore = FALSE
	var/went_back = FALSE
	var/thinks = 60
	for(var/fire = 1 to thinks)
		npc_test_med_think(J)
		if(J.patient == H)
			went_back = TRUE
		if(J.patient == other && other.reagents.get_reagent_amount(TRICORDRAZINE) > 0)
			treated_other = TRUE
		if(J.state == MED_STATE_PILL_PREP)
			did_chore = TRUE
		if(treated_other && did_chore)
			break
	TEST_ASSERT_EQUAL(treated_other, TRUE, "a non-critical patient is treated while the critical one is held")
	TEST_ASSERT_EQUAL(did_chore, TRUE, "a chore is started while the critical patient is held")
	TEST_ASSERT_EQUAL(went_back, FALSE, "the unit does not go back before the check-back is due")
	TEST_ASSERT_EQUAL(!!J.crit_holds[H], TRUE, "the critical patient is still held")

	qdel(other)
	qdel(H)
	qdel(chem[2])
	qdel(chem[1])
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_held_crit_checked_at_interval/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/fixture = npc_test_med_hold(T, J)
	var/mob/living/carbon/human/H = fixture[1]
	var/datum/npc_med_crit_hold/hold = J.crit_holds[H]
	TEST_ASSERT_EQUAL(!!hold, TRUE, "fixture: the critical patient is held")
	TEST_ASSERT_EQUAL(hold.next_check, world.time + NPC_MED_CRIT_CHECK_INTERVAL, "the check-back is set one interval ahead")

	var/went_back = FALSE
	var/thinks = 30
	for(var/fire = 1 to thinks)
		npc_test_med_think(J)
		if(J.patient == H)
			went_back = TRUE
	TEST_ASSERT_EQUAL(went_back, FALSE, "a stable held patient is left until the check-back is due")

	H.reagents.del_reagent(INAPROVALINE)
	hold.next_check = world.time
	for(var/fire = 1 to thinks)
		npc_test_med_think(J)
		if(J.patient == H)
			went_back = TRUE
	TEST_ASSERT_EQUAL(went_back, TRUE, "the unit goes back to the patient when the check-back is due")
	TEST_ASSERT_EQUAL(H.reagents.get_reagent_amount(INAPROVALINE) > 0, TRUE, "the check-back doses the patient again")
	TEST_ASSERT_EQUAL(hold.next_check, world.time + NPC_MED_CRIT_CHECK_INTERVAL, "the next check-back is set after it")

	qdel(H)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_held_crit_health_drop_returns/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/fixture = npc_test_med_hold(T, J)
	var/mob/living/carbon/human/H = fixture[1]
	var/datum/npc_med_crit_hold/hold = J.crit_holds[H]
	TEST_ASSERT_EQUAL(!!hold, TRUE, "fixture: the critical patient is held")

	H.adjustCloneLoss(NPC_MED_CRIT_RETRY_HEALTH - 1)
	H.updatehealth()
	npc_test_med_think(J)
	TEST_ASSERT_EQUAL(J.patient, null, "a drop below the threshold does not bring the unit back")

	H.adjustCloneLoss(1)
	H.updatehealth()
	TEST_ASSERT_EQUAL(world.time < hold.next_check, TRUE, "fixture: the check-back is not due")
	npc_test_med_think(J)
	TEST_ASSERT_EQUAL(J.patient, H, "a drop of the threshold brings the unit back at once")

	qdel(H)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_two_medics_share_crit_hold/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J1 = npc_test_medic(T, MED_STATE_TRIAGE)
	var/datum/npc_borg_job/medic/J2 = npc_test_medic(locate(T.x + 1, T.y, T.z), MED_STATE_TRIAGE)
	qdel(J2.body.radio)
	var/obj/item/device/radio/borg/npc_test/radio2 = new(J2.body)
	J2.body.radio = radio2

	var/list/fixture = npc_test_med_hold(T, J1)
	var/mob/living/carbon/human/H = fixture[1]
	var/obj/item/device/radio/borg/npc_test/radio1 = fixture[2]
	var/datum/npc_med_crit_hold/hold = J1.crit_holds[H]
	TEST_ASSERT_EQUAL(!!hold, TRUE, "fixture: first medic holds the critical patient")
	TEST_ASSERT_EQUAL(length(radio1.sent), 1, "fixture: first medic called a doctor once")

	var/thinks = 30
	for(var/fire = 1 to thinks)
		npc_test_med_think(J2)
	TEST_ASSERT_EQUAL(J2.patient, null, "second medic must leave a held critical patient alone until check-back")
	TEST_ASSERT_EQUAL(length(radio2.sent), 0, "second medic must not repeat the doctor call")

	H.reagents.del_reagent(INAPROVALINE)
	hold.next_check = world.time
	for(var/fire = 1 to thinks)
		npc_test_med_think(J2)
		if(H.reagents.get_reagent_amount(INAPROVALINE) > 0)
			break
	TEST_ASSERT_EQUAL(H.reagents.get_reagent_amount(INAPROVALINE) > 0, TRUE, "second medic handles the due check-back")
	TEST_ASSERT_EQUAL(length(radio2.sent), 0, "second medic still does not repeat the doctor call")

	qdel(H)
	qdel(J2.body)
	qdel(J1.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_two_medics_no_duplicate_cryo_batch/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J1 = npc_test_medic(T, MED_STATE_TRIAGE)
	var/datum/npc_borg_job/medic/J2 = npc_test_medic(locate(T.x + 1, T.y, T.z), MED_STATE_TRIAGE)
	var/list/chem = npc_test_med_chemistry(T, J1)
	var/obj/machinery/chem_dispenser/CD = chem[1]
	var/obj/machinery/chem_master/CM = chem[2]
	CD.dispensable_reagents = list(PLASMA, OXYGEN, WATER)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = new(locate(T.x, T.y + 1, T.z))
	CRYO.stat = 0
	CRYO.node1 = CRYO // Mark plumbed for isolated unit fixture.
	var/obj/item/weapon/reagent_containers/glass/beaker/b1 = new(locate(T.x + 1, T.y + 1, T.z))
	var/obj/item/weapon/reagent_containers/glass/beaker/b2 = new(locate(T.x - 1, T.y + 1, T.z))
	J1.cryo_cell = CRYO
	J2.cryo_cell = CRYO
	J2.chem_dispenser = CD
	J2.chem_master = CM

	TEST_ASSERT_EQUAL(J1.can_stock_cryo(), TRUE, "fixture: first medic can stock the dry cryo cell")
	TEST_ASSERT_EQUAL(J2.can_stock_cryo(), TRUE, "fixture: second medic can stock the dry cryo cell")

	J1.set_state(MED_STATE_CRYO_PREP)
	J1.work()
	TEST_ASSERT_EQUAL(J2.can_stock_cryo(), FALSE, "second medic must not start a duplicate cryomix batch for a claimed cell")

	J1.reset_cryo_batch()
	TEST_ASSERT_EQUAL(J2.can_stock_cryo(), TRUE, "cell is available again once the first batch resets")

	qdel(b2)
	qdel(b1)
	qdel(CRYO)
	qdel(CM)
	qdel(CD)
	qdel(J2.body)
	qdel(J1.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/datum/unit_test/npc_med_triage_corpse_before_chores/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/list/chem = npc_test_med_chemistry(T, J)
	var/obj/machinery/chem_dispenser/CD = chem[1]
	var/obj/machinery/chem_master/CM = chem[2]
	CD.dispensable_reagents = npc_med_pill_targets()
	var/obj/structure/morgue/MG = npc_test_med_morgue(T, J)

	var/mob/living/carbon/human/H = new(locate(T.x + 1, T.y, T.z))
	H.death()
	TEST_ASSERT_EQUAL(H.stat, DEAD, "fixture: corpse is dead")
	TEST_ASSERT_EQUAL((H in dead_mob_list) ? TRUE : FALSE, TRUE, "fixture: corpse is in dead_mob_list")

	J.next_patient_scan = 0
	J.pill_backoff_until = 0
	J.cryo_backoff_until = 0
	TEST_ASSERT_EQUAL(!!J.pill_batch_due(), TRUE, "fixture: pill chore is due")
	J.pill_backoff_until = 0
	J.set_state(MED_STATE_TRIAGE)
	J.work()

	TEST_ASSERT_EQUAL(J.state, MED_STATE_MORGUE, "triage must handle a corpse before starting a pill chore")
	TEST_ASSERT_EQUAL(J.corpse, H, "triage must claim the corpse")

	qdel(H)
	qdel(MG)
	qdel(CM)
	qdel(CD)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)
