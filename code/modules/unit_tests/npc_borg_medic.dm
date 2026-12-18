// NPC Medic Automaton Phase 1 unit tests: chemistry gripper click path, UI Topic actions,
// explicit zone_sel targeting & basic trauma/burn/splint/hypospray care, Sleeper crit policy,
// IV blood type + viral contamination guards, hard virology exclusion (pathing + targets),
// and console/spawn lifecycle + patient claim exclusion.

/// Helper: creates a Medic Automaton on an isolated fixture without needing full map init.
/proc/npc_test_medic(var/turf/T, var/state = MED_STATE_TRIAGE)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(MEDICAL_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/medic)
	U.npc_brain = B
	B.actor.sync_dig = TRUE
	var/datum/npc_borg_job/medic/J = B.job
	J.on_deployed()
	J.home_turf = T
	J.resolved = TRUE
	J.next_resolve_time = world.time + 10000
	J.set_state(state)
	return J

/// Verifies `api_use_gripper` picks up a beaker with an empty chemistry gripper and inserts it
/// into an adjacent `chem_dispenser` or `chem_master` via `GripperClickOn`.
/datum/unit_test/npc_med_api_gripper_click/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T)
	var/obj/item/weapon/gripper/chemistry/G = J.brain.actor.module_item(/obj/item/weapon/gripper/chemistry)
	if(!G)
		fail("medical module has no chemistry gripper")
		qdel(J.body)
		npc_test_clear(T, 5)
		return
	TEST_ASSERT_EQUAL(J.brain.actor.hold_module(G), TRUE, "unit should hold chemistry gripper")

	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(locate(T.x + 1, T.y, T.z))
	var/obj/machinery/chem_dispenser/CD = new(locate(T.x, T.y + 1, T.z))
	var/obj/machinery/chem_master/CM = new(locate(T.x - 1, T.y, T.z))

	TEST_ASSERT_EQUAL(J.brain.actor.api_use_gripper(B), TRUE, "empty gripper should collect small beaker")
	TEST_ASSERT_EQUAL(G.wrapped, B, "gripper must wrap beaker after pickup")

	TEST_ASSERT_EQUAL(J.brain.actor.api_use_gripper(CD), TRUE, "filled gripper should insert beaker into chem dispenser")
	TEST_ASSERT_EQUAL(CD.container, B, "chem dispenser must receive gripped beaker")
	TEST_ASSERT_EQUAL(G.wrapped, null, "gripper must release beaker after insertion")

	TEST_ASSERT_EQUAL(J.brain.actor.api_ui(CD, list("ejectBeaker" = "1")), TRUE, "api_ui should eject beaker from dispenser")
	TEST_ASSERT_EQUAL(CD.container, null, "")
	var/obj/item/weapon/reagent_containers/glass/beaker/B_at = locate(/obj/item/weapon/reagent_containers/glass/beaker) in get_turf(CD)
	TEST_ASSERT_EQUAL(B_at, B, "ejected beaker should land on dispenser turf")

	TEST_ASSERT_EQUAL(J.brain.actor.api_use_gripper(B), TRUE, "empty gripper should pick up ejected beaker")
	TEST_ASSERT_EQUAL(J.brain.actor.api_use_gripper(CM), TRUE, "filled gripper should insert beaker into ChemMaster")
	TEST_ASSERT_EQUAL(CM.container, B, "ChemMaster must receive gripped beaker")

	qdel(CM)
	qdel(CD)
	qdel(B)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies prompt-free NanoUI/HTML `Topic` execution via `api_ui` without a client.
/datum/unit_test/npc_med_api_ui_topic/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T)
	var/obj/machinery/chem_dispenser/CD = new(locate(T.x + 1, T.y, T.z))
	CD.stat = 0
	CD.energy = 50
	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(CD)
	CD.container = B
	B.forceMove(CD)

	TEST_ASSERT_EQUAL(J.brain.actor.api_ui(CD, list("amount" = "20")), TRUE, "")
	TEST_ASSERT_EQUAL(CD.amount, 20, "api_ui must update dispenser amount")
	TEST_ASSERT_EQUAL(J.brain.actor.api_ui(CD, list("dispense" = OXYGEN)), TRUE, "")
	TEST_ASSERT_EQUAL(B.reagents.get_reagent_amount(OXYGEN), 20, "api_ui must dispense reagent into attached beaker without client")
	TEST_ASSERT_EQUAL(J.body.machine, null, "api_ui must unset body.machine after Topic")

	qdel(CD)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies `zone_sel` creation, explicit limb selection, bandage/ointment/splint application,
/// and Spaceacillin/Tricordrazine hypospray delivery.
/datum/unit_test/npc_med_zone_sel_and_basic_care/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T)
	if(!J.body.zone_sel)
		fail("Medic job must create body.zone_sel on deploy")
	TEST_ASSERT_EQUAL(J.body.zone_sel.selecting, LIMB_CHEST, "")

	var/mob/living/carbon/human/H = new(locate(T.x + 1, T.y, T.z))
	var/datum/organ/external/left_arm = H.get_organ(LIMB_LEFT_ARM)
	var/datum/organ/external/right_arm = H.get_organ(LIMB_RIGHT_ARM)
	if(!left_arm || !right_arm)
		fail("human missing expected arm organs")
		qdel(H)
		qdel(J.body)
		npc_test_clear(T, 5)
		return
	H.apply_damage(20, BRUTE, LIMB_LEFT_ARM)
	H.apply_damage(20, BURN, LIMB_RIGHT_ARM)
	left_arm.status |= ORGAN_BROKEN
	H.germ_level = INFECTION_LEVEL_ONE + 50
	H.updatehealth()

	TEST_ASSERT_EQUAL(npc_med_find_bandagable_limb(H), left_arm, "damaged arm must be detected as bandagable")
	TEST_ASSERT_EQUAL(npc_med_find_salvable_limb(H), right_arm, "burned right arm must be detected as salvable")
	TEST_ASSERT_EQUAL(npc_med_find_splintable_limb(H), left_arm, "broken arm must be detected as splintable")

	J.set_patient(H)
	J.patient_scanned = TRUE
	for(var/step = 1 to 12)
		J.work()

	TEST_ASSERT_EQUAL(npc_med_find_bandagable_limb(H), null, "medic must bandage left arm brute wounds")
	TEST_ASSERT_EQUAL(npc_med_find_salvable_limb(H), null, "medic must salve right arm burn wounds")
	TEST_ASSERT_EQUAL(!!(left_arm.status & ORGAN_SPLINTED), TRUE, "medic must splint broken left arm")
	TEST_ASSERT_EQUAL(H.reagents.get_reagent_amount(SPACEACILLIN) >= NPC_MED_HYPO_SHOT_MIN, TRUE, "medic must inject Spaceacillin for infection")

	qdel(H)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies Sleeper crit policy (§7.7 Decision): below 0 HP only Inaprovaline is allowed on
/// a standard sleeper; refusal of non-crit chems ejects cleanly without incrementing pipeline_tries.
/datum/unit_test/npc_med_sleeper_crit_policy/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/sleeper/SL = new(locate(T.x, T.y + 1, T.z))
	SL.stat = 0
	SL.works_in_crit = FALSE
	SL.available_options = list(INAPROVALINE = "Inaprovaline", BICARIDINE = "Bicaridine", KELOTANE = "Kelotane")
	SL.crit_injectables = list(INAPROVALINE)
	J.sleeper = SL

	var/mob/living/carbon/human/H = new(locate(T.x + 1, T.y, T.z))
	H.adjustBruteLoss(120)
	H.updatehealth()
	if(H.health >= NPC_MED_CRIT_HEALTH)
		fail("test patient should start in critical condition")

	J.set_patient(H)
	J.patient_scanned = TRUE
	J.set_state(MED_STATE_SLEEPER)

	var/saw_inap = FALSE
	var/saw_crit_eject = FALSE
	for(var/fire = 1 to 15)
		J.work()
		if(H.reagents && H.reagents.get_reagent_amount(INAPROVALINE) > 0)
			saw_inap = TRUE
		if(J.sleeper_crit_refused && SL.occupant != H)
			saw_crit_eject = TRUE
			break

	TEST_ASSERT_EQUAL(saw_inap, TRUE, "crit patient in standard sleeper should receive inaprovaline")
	TEST_ASSERT_EQUAL(H.reagents.get_reagent_amount(BICARIDINE), 0, "bicaridine must not be injected while patient < 0 HP")
	TEST_ASSERT_EQUAL(saw_crit_eject, TRUE, "medic must cleanly eject crit-blocked patient back to triage")
	TEST_ASSERT_EQUAL(J.pipeline_tries, 0, "crit sleeper refusal must not count as pipeline failure")

	qdel(SL)
	qdel(H)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies IV drip blood-type compatibility (`NPC_MED_UNIVERSAL_DONOR` "O-" + matching type)
/// and blocks virus-contaminated blood and virus-positive patients from IV blood work.
/datum/unit_test/npc_med_iv_blood_compatibility_and_virus_block/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/turf/patient_turf = locate(T.x + 1, T.y, T.z)
	var/turf/iv_turf = locate(T.x + 1, T.y + 1, T.z)
	var/area/med_area = new /area/medical/medbay()
	var/list/rec = list()
	npc_test_make(patient_turf, /turf/simulated/floor, med_area, rec)
	npc_test_make(iv_turf, /turf/simulated/floor, med_area, rec)

	var/mob/living/carbon/human/H = new(patient_turf)
	H.dna.b_type = "A+"
	H.vessel.remove_reagent(BLOOD, 250)

	var/obj/item/weapon/reagent_containers/blood/wrong_pack = new(locate(T.x + 2, T.y, T.z))
	wrong_pack.blood_type = "B+"
	wrong_pack.reagents.clear_reagents()
	wrong_pack.reagents.add_reagent(BLOOD, 200, list("blood_type" = "B+", "virus2" = list()))

	var/datum/disease2/disease/test_virus = new()
	test_virus.uniqueID = 4242
	test_virus.subID = 1

	var/obj/item/weapon/reagent_containers/blood/virus_pack = new(locate(T.x + 2, T.y + 1, T.z))
	virus_pack.blood_type = "O-"
	virus_pack.reagents.clear_reagents()
	virus_pack.reagents.add_reagent(BLOOD, 200, list("blood_type" = "O-", "virus2" = list("[test_virus.uniqueID]" = test_virus)))

	var/obj/item/weapon/reagent_containers/blood/good_pack = new(locate(T.x, T.y + 1, T.z))
	good_pack.blood_type = "O-"
	good_pack.reagents.clear_reagents()
	good_pack.reagents.add_reagent(BLOOD, 200, list("blood_type" = "O-", "virus2" = list()))

	TEST_ASSERT_EQUAL(npc_med_container_compatible_blood(wrong_pack, H), FALSE, "incompatible blood type must be rejected")
	TEST_ASSERT_EQUAL(npc_med_container_compatible_blood(virus_pack, H), FALSE, "virus-carrying blood must be rejected")
	TEST_ASSERT_EQUAL(npc_med_container_compatible_blood(good_pack, H), TRUE, "clean O- universal donor must be accepted")

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/iv_drip/IV = new(iv_turf)
	IV.mode = IVDRIP_DRAWING // Must be toggled to injecting automatically.

	// Infected patient: virus_present blocks IV blood work completely even when IV + good_pack exist.
	H.virus2["[test_virus.uniqueID]"] = test_virus
	J.set_patient(H)
	J.diagnose_patient()
	TEST_ASSERT_EQUAL(J.patient_infected, TRUE, "get_occupant_data virus_present must flag patient_infected")
	TEST_ASSERT_EQUAL(J.can_start_iv(), FALSE, "infected patient must not start IV blood transfusion")
	TEST_ASSERT_EQUAL(IV.attached, null, "")

	// Clean patient: IV resolves in Medbay, loads O- clean pack, switches mode to injecting, and attaches.
	H.virus2.Cut()
	J.patient_infected = FALSE
	J.patient_scanned = TRUE
	J.set_state(MED_STATE_IV)
	for(var/step = 1 to 10)
		J.work()
		if(IV.attached == H)
			break

	TEST_ASSERT_EQUAL(IV.beaker, good_pack, "only clean compatible O- pack may load onto IV drip")
	TEST_ASSERT_EQUAL(IV.mode, IVDRIP_INJECTING, "api_iv_attach must switch IV to injecting mode")
	TEST_ASSERT_EQUAL(IV.attached, H, "IV drip should attach to clean blood-deficient patient")

	qdel(IV)
	qdel(wrong_pack)
	qdel(virus_pack)
	qdel(good_pack)
	qdel(test_virus)
	qdel(H)
	qdel(J.body)
	npc_test_restore(rec, med_area)
	npc_test_clear(T, 5)

/// Verifies hard virology exclusion in pathing (`npc_can_step` / `api_step`), area lookups,
/// `disease2` machinery, virus dishes, vials, and antibody scanners.
/datum/unit_test/npc_med_never_enters_virology_or_targets_viro/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/turf/viro_turf = locate(T.x + 1, T.y, T.z)
	var/turf/med_turf = locate(T.x - 1, T.y, T.z)
	var/area/viro_area = new /area/medical/virology()
	var/area/med_area = new /area/medical/medbay()
	var/list/rec = list()
	npc_test_make(viro_turf, /turf/simulated/floor, viro_area, rec)
	npc_test_make(med_turf, /turf/simulated/floor, med_area, rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T)
	TEST_ASSERT_EQUAL(npc_can_step(J.body, T, viro_turf, J.body), FALSE, "npc_can_step must block stepping into virology")
	TEST_ASSERT_EQUAL(J.brain.actor.api_step(viro_turf), FALSE, "api_step must refuse direct step into virology")
	TEST_ASSERT_EQUAL(get_turf(J.body), T, "medic must not enter virology turf")

	var/obj/machinery/disease2/diseaseanalyser/DA = new(med_turf)
	var/obj/item/weapon/virusdish/VD = new(med_turf)
	var/obj/item/device/antibody_scanner/AS = new(med_turf)
	var/obj/item/weapon/reagent_containers/glass/beaker/vial/VL = new(med_turf)

	TEST_ASSERT_EQUAL(npc_med_is_forbidden_atom(DA), TRUE, "disease2 analyser must be forbidden")
	TEST_ASSERT_EQUAL(npc_med_is_forbidden_atom(VD), TRUE, "virus dish must be forbidden")
	TEST_ASSERT_EQUAL(npc_med_is_forbidden_atom(AS), TRUE, "antibody scanner must be forbidden")
	TEST_ASSERT_EQUAL(npc_med_is_forbidden_atom(VL), TRUE, "viro vial must be forbidden")
	TEST_ASSERT_EQUAL(npc_med_find_machine(/obj/machinery/disease2/diseaseanalyser, T.z, T, J.brain), null, "disease2 must never resolve")

	qdel(VL)
	qdel(AS)
	qdel(VD)
	qdel(DA)
	npc_test_restore(rec, viro_area)
	areas -= med_area
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies `medic` registers in console job catalog (`MEDICAL_MODULE`), deploys via console,
/// names all chassis with `Automaton`, enforces `npc_manager` access, and claims patients cleanly.
/datum/unit_test/npc_med_spawn_console_and_patient_claim/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/turf/med_turf = locate(T.x + 1, T.y, T.z)
	var/turf/sleeper_turf = locate(T.x + 2, T.y, T.z)
	var/area/med_area = new /area/medical/medbay()
	var/list/rec = list()
	npc_test_make(med_turf, /turf/simulated/floor, med_area, rec)
	npc_test_make(sleeper_turf, /turf/simulated/floor, med_area, rec)
	var/obj/machinery/sleeper/SL = new(sleeper_turf)
	SL.stat = 0

	var/obj/machinery/computer/npc_manager/C = new(T)
	C.stat = 0
	var/mob/living/carbon/human/operator = new(T)
	var/obj/item/weapon/card/id/id_card = new(operator)
	id_card.access = list(access_robotics)
	if(!operator.put_in_active_hand(id_card))
		fail("operator could not hold robotics ID")

	var/list/ui = C.ui_data(operator)
	var/found_medic = FALSE
	for(var/list/entry in ui["jobs"])
		if(entry["id"] == "medic")
			found_medic = TRUE
			TEST_ASSERT_EQUAL(entry["required_module"], MEDICAL_MODULE, "")
	TEST_ASSERT_EQUAL(found_medic, TRUE, "console jobs catalog must include medic")

	if(npc_borg_spawn_unit(locate(T.x - 1, T.y, T.z), NPC_JOB_IDLE, TRUE))
		fail("could not spawn idle automaton")
	var/mob/living/silicon/robot/npc_unit/U = npc_last_spawned
	var/obj/machinery/recharge_station/npc_dock/dock = U ? U.npc_dock : null
	TEST_ASSERT_EQUAL(findtext(U.name, "Automaton") > 0, TRUE, "all npc_unit chassis must carry Automaton suffix ([U.name])")

	TEST_ASSERT_EQUAL(C.perform_action(operator, "assign_job", list("ref" = ref(U), "job_id" = "medic"), TRUE), TRUE, "")
	TEST_ASSERT_EQUAL(U.modtype, MEDICAL_MODULE, "")
	TEST_ASSERT_EQUAL(istype(U.npc_brain.job, /datum/npc_borg_job/medic), TRUE, "")
	TEST_ASSERT_EQUAL(length(U.forbidden_areas) > 0, TRUE, "medic deploy must populate forbidden_areas")

	// Patient claim sharing: second medic must see claimed patient as taken.
	var/mob/living/carbon/human/P = new(med_turf)
	P.adjustBruteLoss(25)
	var/datum/npc_borg_job/medic/M2 = npc_test_medic(T)
	var/datum/npc_borg_job/medic/M1 = U.npc_brain.job
	M1.set_patient(P)
	TEST_ASSERT_EQUAL(npc_med_find_patient(T.z, M2.brain, null), null, "second medic must skip already claimed patient")

	qdel(P)
	qdel(M2.body)
	if(U)
		npc_borg_despawn_unit(U)
	if(dock)
		qdel(dock)
	npc_test_restore(rec, med_area)
	qdel(SL)
	qdel(operator)
	qdel(C)
	npc_test_clear(T, 5)

/// Verifies a Medic towing a standing patient sidesteps them via `api_drag` in a 2-wide hallway,
/// and walks cleanly over a lying/crit towed patient in a 1-wide corridor without stalling.
/datum/unit_test/npc_med_pull_patient_sidestep_and_walkover/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	// Part A: standing towed patient in a 2-wide east-west hallway -> `api_drag` sidestep.
	for(var/x = T.x - 1 to T.x + 4)
		locate(x, T.y - 1, T.z).ChangeTurf(/turf/simulated/wall)
		locate(x, T.y + 2, T.z).ChangeTurf(/turf/simulated/wall)
	locate(T.x - 1, T.y, T.z).ChangeTurf(/turf/simulated/wall)
	locate(T.x - 1, T.y + 1, T.z).ChangeTurf(/turf/simulated/wall)

	var/turf/patient_turf = locate(T.x + 1, T.y, T.z)
	var/turf/mid_turf = locate(T.x + 2, T.y, T.z)
	var/turf/goal_turf = locate(T.x + 3, T.y, T.z)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T)
	var/mob/living/carbon/human/H = new(patient_turf)

	TEST_ASSERT_EQUAL(J.brain.actor.api_pull(H), TRUE, "medic must pull standing patient")
	J.brain.actor.begin_path(list(patient_turf, mid_turf, goal_turf))

	for(var/tick = 1 to 10)
		if(!J.brain.actor.walking)
			break
		J.brain.actor.step_path(1)
		sleep(1)

	TEST_ASSERT_EQUAL(get_turf(J.body), goal_turf, "medic must sidestep towed patient via api_drag and reach exit")
	TEST_ASSERT_EQUAL(J.body.pulling, H, "sidestep must keep pulling standing patient")
	TEST_ASSERT_EQUAL(!!J.body.Adjacent(H), TRUE, "standing patient must follow medic out of hallway")

	qdel(H)
	qdel(J.body)
	npc_test_clear(T, 5)

	// Part B: lying/crit towed patient in a 1-wide corridor -> direct walk-over.
	for(var/x = T.x - 1 to T.x + 4)
		locate(x, T.y + 1, T.z).ChangeTurf(/turf/simulated/wall)
		locate(x, T.y - 1, T.z).ChangeTurf(/turf/simulated/wall)
	locate(T.x - 1, T.y, T.z).ChangeTurf(/turf/simulated/wall)

	var/datum/npc_borg_job/medic/J2 = npc_test_medic(T)
	var/mob/living/carbon/human/H2 = new(patient_turf)
	H2.lying = 1
	H2.density = FALSE

	TEST_ASSERT_EQUAL(J2.brain.actor.api_pull(H2), TRUE, "medic must pull lying patient")
	J2.brain.actor.begin_path(list(patient_turf, mid_turf, goal_turf))

	for(var/tick = 1 to 10)
		if(!J2.brain.actor.walking)
			break
		J2.brain.actor.step_path(1)
		sleep(1)

	TEST_ASSERT_EQUAL(get_turf(J2.body), goal_turf, "medic must walk over lying towed patient in 1-wide corridor")
	TEST_ASSERT_EQUAL(J2.body.pulling, H2, "walk-over must keep pulling lying patient")
	TEST_ASSERT_EQUAL(!!J2.body.Adjacent(H2), TRUE, "lying patient must follow medic out of corridor")

	qdel(H2)
	qdel(J2.body)
	npc_test_clear(T, 5)
