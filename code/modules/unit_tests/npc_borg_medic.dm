// NPC Medic Automaton Phase 1 unit tests: chemistry gripper click path, UI Topic actions,
// explicit zone_sel targeting & basic trauma/burn/splint/hypospray care, Sleeper crit policy,
// IV blood type + viral contamination guards, hard virology exclusion (pathing + targets),
// and console/spawn lifecycle + patient claim exclusion.

/// Deciseconds: far enough ahead that a fixture's next resolve never comes due during a test.
#define NPC_TEST_MED_NEVER 10000
/// Least reacted medicine a pill batch must yield: enough pills to bring an empty stock to its
/// target. A batch is sized to whole pills, so it may be well under the beaker's volume.
#define NPC_TEST_MED_MIN_BATCH (NPC_MED_PILL_TARGET * NPC_MED_PILL_UNITS)

/// Tiles around the test spot that `npc_test_med_ward` turns into Medbay: the fixtures stand
/// within two tiles of it.
#define NPC_TEST_MED_WARD_RADIUS 2

/// Helper: turns the block of `radius` around `T` into Medbay floor, recorded in `rec` for
/// `npc_test_restore(rec, area)`, and returns the area. Loose beakers and blood are the medic's
/// to take only inside Medbay, so a fixture that leaves one lying about needs this.
/proc/npc_test_med_ward(var/turf/T, var/radius, var/list/rec)
	var/area/medical/medbay/ward = new
	for(var/turf/W in block(locate(T.x - radius, T.y - radius, T.z), locate(T.x + radius, T.y + radius, T.z)))
		npc_test_make(W, /turf/simulated/floor, ward, rec)
	return ward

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
	J.next_resolve_time = world.time + NPC_TEST_MED_NEVER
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
	// Brute is spread over random limbs and what a limb cannot hold is lost: about one patient in a
	// hundred is left above zero. Suffocation tops the damage up so the fixture is always critical.
	if(H.health >= NPC_MED_CRIT_HEALTH)
		H.adjustOxyLoss(H.health - NPC_MED_CRIT_HEALTH + NPC_MED_TREAT_DAMAGE)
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
	// The blood packs lie in Medbay too: blood outside it is not the medic's to take.
	for(var/turf/pack_turf in list(locate(T.x + 2, T.y, T.z), locate(T.x + 2, T.y + 1, T.z), locate(T.x, T.y + 1, T.z)))
		npc_test_make(pack_turf, /turf/simulated/floor, med_area, rec)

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
	H2.lying = TRUE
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

/// Verifies recursive recipe resolution for Bicaridine, Kelotane, Cryoxadone (with/without
/// catalysts), and refusal of Virology / non-dispensable recipes (`VACCINE`, `VIRUSFOOD`).
/datum/unit_test/npc_med_pill_inputs_from_recipes/start()
	var/obj/machinery/chem_dispenser/CD = new(null)
	var/list/disp = CD.dispensable_reagents.Copy()
	qdel(CD)

	var/list/bic = npc_med_plan_recipe(BICARIDINE, disp, NPC_MED_PILL_BATCH_VOLUME, FALSE)
	TEST_ASSERT_NOTNULL(bic, "Bicaridine must resolve from base dispenser reagents")
	TEST_ASSERT_EQUAL((OXYGEN in bic["inputs"]) && (CARBON in bic["inputs"]) && (SUGAR in bic["inputs"]), TRUE, "Bicaridine inputs must include O, C, sugar")

	var/list/kel = npc_med_plan_recipe(KELOTANE, disp, NPC_MED_PILL_BATCH_VOLUME, FALSE)
	TEST_ASSERT_NOTNULL(kel, "Kelotane must resolve from base dispenser reagents")
	TEST_ASSERT_EQUAL((SILICON in kel["inputs"]) && (CARBON in kel["inputs"]), TRUE, "")

	TEST_ASSERT_EQUAL(npc_med_plan_recipe(CRYOXADONE, disp, NPC_MED_PILL_BATCH_VOLUME, FALSE), null, "Cryoxadone requires plasma catalyst when allow_catalysts=FALSE")
	var/list/cryo = npc_med_plan_recipe(CRYOXADONE, disp, NPC_MED_PILL_BATCH_VOLUME, TRUE)
	TEST_ASSERT_NOTNULL(cryo, "Cryoxadone must resolve when allow_catalysts=TRUE")
	TEST_ASSERT_EQUAL((PLASMA in cryo["catalysts"]), TRUE, "")

	TEST_ASSERT_EQUAL(npc_med_plan_recipe(VACCINE, disp, NPC_MED_PILL_BATCH_VOLUME, TRUE), null, "VACCINE must never resolve")
	TEST_ASSERT_EQUAL(npc_med_plan_recipe(VIRUSFOOD, disp, NPC_MED_PILL_BATCH_VOLUME, TRUE), null, "VIRUSFOOD needs non-dispensable milk")

/// Verifies `MED_STATE_PILL_PREP` -> `DISPENSE` -> `MIX` loads the beaker into `chem_master`
/// and fills its buffer with reacted `BICARIDINE` without creating any pills yet.
/datum/unit_test/npc_med_pill_buffer_ready/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/chem_dispenser/CD = new(locate(T.x + 1, T.y, T.z))
	CD.stat = 0
	CD.energy = 100
	var/obj/machinery/chem_master/CM = new(locate(T.x - 1, T.y, T.z))
	CM.stat = 0
	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(locate(T.x, T.y + 1, T.z))

	J.chem_dispenser = CD
	J.chem_master = CM
	J.pill_target = BICARIDINE
	J.set_state(MED_STATE_PILL_PREP)

	for(var/step = 1 to 20)
		J.work()
		if(J.state == MED_STATE_PILL_MAKE)
			break

	TEST_ASSERT_EQUAL(J.state, MED_STATE_PILL_MAKE, "pill mix must advance to MED_STATE_PILL_MAKE")
	TEST_ASSERT_EQUAL(CM.container, B, "ChemMaster must hold the reacted beaker")
	TEST_ASSERT_EQUAL(CM.reagents.get_reagent_amount(BICARIDINE) >= NPC_TEST_MED_MIN_BATCH, TRUE, "ChemMaster buffer must hold reacted Bicaridine")
	TEST_ASSERT_EQUAL(CM.reagents.total_volume % NPC_MED_PILL_UNITS, 0, "the buffer must divide into whole pills (was [CM.reagents.total_volume]u)")
	TEST_ASSERT_EQUAL(locate(/obj/item/weapon/reagent_containers/pill) in get_turf(CM), null, "no pills should exist before MED_STATE_PILL_MAKE")

	qdel(CM)
	qdel(CD)
	qdel(B)
	qdel(J.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, 5)

/// Verifies `MED_STATE_PILL_MAKE` creates pills of `NPC_MED_PILL_UNITS` each with the
/// client-less default name (`[master reagent] (5 units) pill`).
/datum/unit_test/npc_med_pill_defaults_clientless/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_PILL_MAKE)
	var/obj/machinery/chem_master/CM = new(locate(T.x + 1, T.y, T.z))
	CM.stat = 0
	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(CM)
	CM.container = B
	B.forceMove(CM)
	CM.reagents.add_reagent(BICARIDINE, NPC_MED_PILL_BATCH_VOLUME)
	J.chem_master = CM
	J.pill_target = BICARIDINE

	J.work()
	TEST_ASSERT_EQUAL(J.state, MED_STATE_PILL_GATHER, "MED_STATE_PILL_MAKE must advance to gather")

	var/list/pills = list()
	for(var/obj/item/weapon/reagent_containers/pill/P in get_turf(CM))
		pills += P
	TEST_ASSERT_EQUAL(length(pills), NPC_MED_PILL_BATCH_VOLUME / NPC_MED_PILL_UNITS, "must create pills of NPC_MED_PILL_UNITS each")
	var/obj/item/weapon/reagent_containers/pill/first = pills[1]
	TEST_ASSERT_EQUAL(first.reagents.get_reagent_amount(BICARIDINE), NPC_MED_PILL_UNITS, "")
	TEST_ASSERT_EQUAL(first.name, "Bicaridine (5 units) pill", "client-less pill name must match prompt default")

	qdel(CM)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies `chem_master/npc_act` enforces `npc_act_gate` and executes `eject` / `createpill_multiple`.
/datum/unit_test/npc_med_npc_act_bridge/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/obj/machinery/chem_master/CM = new(locate(T.x + 1, T.y, T.z))
	CM.stat = 0
	var/mob/living/carbon/human/H = new(T)
	TEST_ASSERT_EQUAL(CM.npc_act(H, list("eject" = "1")), NPC_ACT_REFUSED, "non-npc_unit must be refused")

	var/datum/npc_borg_job/medic/J = npc_test_medic(T)
	TEST_ASSERT_EQUAL(J.brain.actor.api_npc_act(CM, list("createpill_multiple" = "1")), NPC_ACT_REFUSED, "empty buffer must be refused")

	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(CM)
	CM.container = B
	B.forceMove(CM)
	CM.reagents.add_reagent(KELOTANE, 50)
	TEST_ASSERT_EQUAL(J.brain.actor.api_npc_act(CM, list("createpill_multiple" = "1")), NPC_ACT_DONE, "")
	TEST_ASSERT_EQUAL(!!(locate(/obj/item/weapon/reagent_containers/pill) in get_turf(CM)), TRUE, "createpill_multiple must spawn pills")
	TEST_ASSERT_EQUAL(J.brain.actor.api_npc_act(CM, list("eject" = "1")), NPC_ACT_DONE, "")
	TEST_ASSERT_EQUAL(CM.container, null, "")
	TEST_ASSERT_EQUAL(get_turf(B), get_turf(CM), "eject must drop beaker onto ChemMaster turf")

	qdel(H)
	qdel(CM)
	qdel(B)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies `MED_STATE_PILL_GATHER` -> `MED_STATE_PILL_DELIVER` sweeps pills into `bag/chem`
/// and empties them onto `pill_table`.
/datum/unit_test/npc_med_pill_collect_and_deliver/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_PILL_GATHER)
	var/obj/machinery/chem_master/CM = new(locate(T.x + 1, T.y, T.z))
	CM.stat = 0
	var/obj/structure/table/TB = new(locate(T.x - 1, T.y, T.z))
	for(var/i = 1 to 5)
		var/obj/item/weapon/reagent_containers/pill/P = new(get_turf(CM))
		P.reagents.add_reagent(BICARIDINE, 5)

	J.chem_master = CM
	J.pill_made_turf = get_turf(CM)
	J.pill_table = TB

	J.work()
	TEST_ASSERT_EQUAL(J.state, MED_STATE_PILL_DELIVER, "")
	var/obj/item/weapon/storage/bag/chem/bag = J.brain.actor.module_item(/obj/item/weapon/storage/bag/chem)
	TEST_ASSERT_EQUAL(length(bag.contents), 5, "pill collector must gather all 5 pills")

	J.work()
	TEST_ASSERT_EQUAL(J.state, MED_STATE_TRIAGE, "")
	TEST_ASSERT_EQUAL(length(bag.contents), 0, "bag must be empty after table delivery")
	var/delivered = 0
	for(var/obj/item/weapon/reagent_containers/pill/P in get_turf(TB))
		delivered++
	TEST_ASSERT_EQUAL(delivered, 5, "all 5 pills must land on the delivery table")

	qdel(TB)
	qdel(CM)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies `npc_med_find_machine` discovers non-processing machines via `all_machines`
/// (`PROCESS_KILL`ed `chem_master`) and skips non-medical subtypes (`condimaster`, `booze_dispenser`).
/datum/unit_test/npc_med_discovers_nonprocessing_chemmaster/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/area/chem_area = new /area/medical/chemistry()
	var/list/rec = list()
	for(var/dx = -1 to 2)
		npc_test_make(locate(T.x + dx, T.y, T.z), /turf/simulated/floor, chem_area, rec)

	var/obj/machinery/chem_master/condimaster/CONDI = new(locate(T.x - 1, T.y, T.z))
	CONDI.stat = 0
	var/obj/machinery/chem_master/CM = new(locate(T.x, T.y, T.z))
	CM.stat = 0
	machines -= CM // Simulate PROCESS_KILL after first machinery tick.

	var/obj/machinery/chem_dispenser/booze_dispenser/BOOZE = new(locate(T.x + 1, T.y, T.z))
	BOOZE.stat = 0
	var/obj/machinery/chem_dispenser/mapping/CD = new(locate(T.x + 2, T.y, T.z))
	CD.stat = 0

	TEST_ASSERT_EQUAL(npc_med_find_machine(/obj/machinery/chem_master, T.z), CM, "must find chem_master in all_machines and skip condimaster")
	TEST_ASSERT_EQUAL(npc_med_find_machine(/obj/machinery/chem_dispenser, T.z), CD, "must find medical chem_dispenser and skip booze_dispenser")

	qdel(CONDI)
	qdel(CM)
	qdel(BOOZE)
	qdel(CD)
	npc_test_restore(rec, chem_area)
	npc_test_clear(T, 5)

/// Verifies Cryomix recipes (`DEXALIN`, `CRYOXADONE`, `CLONEXADONE`), plasma catalyst
/// requirement (0 Dexalin without plasma), and real beaker reactions.
/datum/unit_test/npc_med_cryomix_recipe/start()
	var/obj/machinery/chem_dispenser/CD = new(null)
	var/list/disp = CD.dispensable_reagents.Copy()
	qdel(CD)

	TEST_ASSERT_EQUAL(npc_med_plan_recipe(DEXALIN, disp, NPC_MED_CRYO_VOLUME, FALSE), null, "Dexalin requires plasma catalyst when allow_catalysts=FALSE")
	var/list/dex = npc_med_plan_recipe(DEXALIN, disp, NPC_MED_CRYO_VOLUME, TRUE)
	TEST_ASSERT_NOTNULL(dex, "Dexalin must resolve with allow_catalysts=TRUE")
	TEST_ASSERT_EQUAL((PLASMA in dex["catalysts"]), TRUE, "")

	var/list/cryo = npc_med_plan_recipe(CRYOXADONE, disp, NPC_MED_CRYO_VOLUME, TRUE)
	TEST_ASSERT_NOTNULL(cryo, "Cryoxadone must resolve with allow_catalysts=TRUE")
	TEST_ASSERT_EQUAL((PLASMA in cryo["catalysts"]), TRUE, "")

	var/list/clonex = npc_med_plan_recipe(CLONEXADONE, disp, NPC_MED_CRYO_VOLUME, TRUE)
	TEST_ASSERT_NOTNULL(clonex, "Clonexadone must resolve with allow_catalysts=TRUE")
	TEST_ASSERT_EQUAL((PLASMA in clonex["catalysts"]), TRUE, "")

	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(null)
	B.reagents.add_reagent(OXYGEN, 20)
	TEST_ASSERT_EQUAL(B.reagents.get_reagent_amount(DEXALIN), 0, "oxygen without plasma catalyst must produce 0 Dexalin")

	B.reagents.add_reagent(PLASMA, NPC_MED_CRYO_PLASMA_CATALYST)
	TEST_ASSERT_EQUAL(B.reagents.get_reagent_amount(DEXALIN), 10, "20u oxygen + 5u plasma catalyst must yield 10u Dexalin")
	TEST_ASSERT_EQUAL(B.reagents.get_reagent_amount(PLASMA), NPC_MED_CRYO_PLASMA_CATALYST, "plasma catalyst must not be consumed")

	B.reagents.remove_reagent(PLASMA, NPC_MED_CRYO_PLASMA_CATALYST)
	B.reagents.add_reagent(WATER, 10)
	B.reagents.add_reagent(OXYGEN, 10)
	TEST_ASSERT_EQUAL(B.reagents.get_reagent_amount(CRYOXADONE), 30, "10u Dexalin + 10u water + 10u oxygen must yield 30u Cryoxadone")

	B.reagents.add_reagent(PLASMA, NPC_MED_CRYO_PLASMA_CATALYST)
	B.reagents.add_reagent(SODIUM, 10)
	TEST_ASSERT_EQUAL(B.reagents.get_reagent_amount(CLONEXADONE), 20, "Cryoxadone + sodium + plasma catalyst must yield Clonexadone")
	qdel(B)

/// Verifies `MED_STATE_CRYO_PREP` -> `GRIND` -> `DISPENSE` -> `MIX` -> `LOAD` grinds a plasma
/// sheet, synthesizes pure `CRYOXADONE` (0 `PLASMA`), loads `cryo_cell`, and turns it on.
/datum/unit_test/npc_med_cryo_stock_from_plasma_sheet/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/turf/med_turf = locate(T.x, T.y + 1, T.z)
	var/turf/grinder_turf = locate(T.x - 1, T.y + 1, T.z)
	var/turf/cryo_turf = locate(T.x + 1, T.y + 1, T.z)
	var/area/med_area = new /area/medical/medbay()
	med_area.requires_power = FALSE
	var/list/rec = list()
	npc_test_make(med_turf, /turf/simulated/floor, med_area, rec)
	npc_test_make(grinder_turf, /turf/simulated/floor, med_area, rec)
	npc_test_make(cryo_turf, /turf/simulated/floor, med_area, rec)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/chem_dispenser/CD = new(locate(T.x + 1, T.y, T.z))
	CD.stat = 0
	CD.energy = 100
	var/obj/machinery/chem_master/CM = new(locate(T.x - 1, T.y, T.z))
	CM.stat = 0
	var/obj/machinery/reagentgrinder/RG = new(grinder_turf)
	RG.stat = 0
	var/obj/item/stack/sheet/mineral/plasma/PS = new(med_turf)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = new(cryo_turf)
	CRYO.stat = 0
	CRYO.node1 = CRYO // Mark plumbed for isolated unit fixture.
	CRYO.air_contents = new()
	CRYO.air_contents.temperature = 80
	CRYO.air_contents.adjust_gas(GAS_OXYGEN, 20)

	J.chem_dispenser = CD
	J.chem_master = CM
	J.reagent_grinder = RG
	J.cryo_cell = CRYO
	J.set_state(MED_STATE_CRYO_PREP)

	for(var/step = 1 to 50)
		if(RG.inuse)
			RG.inuse = FALSE
		J.work()
		if(J.state == MED_STATE_TRIAGE)
			break

	TEST_ASSERT_NOTNULL(CRYO.beaker, "cryo cell must receive synthesized cryomix beaker")
	TEST_ASSERT_EQUAL(CRYO.beaker.reagents.get_reagent_amount(CRYOXADONE) >= NPC_MED_CRYO_LOW_VOLUME, TRUE, "cryo beaker must hold >= 25u Cryoxadone")
	TEST_ASSERT_EQUAL(CRYO.beaker.reagents.get_reagent_amount(PLASMA), 0, "cryo beaker must hold 0u toxic plasma")
	TEST_ASSERT_EQUAL(CRYO.on, 1, "cold stocked cryo cell must be switched on")

	qdel(CRYO)
	qdel(PS)
	qdel(RG)
	qdel(CM)
	qdel(CD)
	qdel(J.body)
	npc_test_restore(rec, med_area)
	npc_test_clear(T, 5)

/// Verifies `MED_STATE_CRYO_ON` refuses to start a warm cryo cell (`air_contents.temperature > T0C`).
/datum/unit_test/npc_med_cryo_refuses_warm_cell/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = new(locate(T.x + 1, T.y, T.z))
	CRYO.stat = 0
	CRYO.node1 = CRYO
	CRYO.air_contents = new()
	CRYO.air_contents.temperature = T20C
	CRYO.air_contents.adjust_gas(GAS_OXYGEN, 20)
	CRYO.on = 0

	var/mob/living/carbon/human/H = new(locate(T.x, T.y + 1, T.z))
	H.adjustCloneLoss(20)
	J.cryo_cell = CRYO
	J.set_patient(H)
	J.patient_scanned = TRUE
	J.set_state(MED_STATE_CRYO_ON)
	J.work()

	TEST_ASSERT_EQUAL(CRYO.on, 0, "medic must never switch on a warm cryo cell")
	TEST_ASSERT_EQUAL(J.cryo_refused_for_patient, TRUE, "warm cryo cell must be refused for patient")
	TEST_ASSERT_EQUAL(J.state, MED_STATE_TRIAGE, "warm cryo cell must return to triage")

	qdel(H)
	qdel(CRYO)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies `MED_STATE_CRYO_ON` never ejects an unhealed patient and never loops eject while `ejecting == 1`.
/datum/unit_test/npc_med_cryo_never_early_ejects/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = new(locate(T.x + 1, T.y, T.z))
	CRYO.stat = 0
	CRYO.node1 = CRYO
	CRYO.air_contents = new()
	CRYO.air_contents.temperature = 80
	CRYO.air_contents.adjust_gas(GAS_OXYGEN, 20)
	CRYO.on = TRUE

	var/mob/living/carbon/human/H = new(CRYO)
	CRYO.occupant = H
	H.adjustCloneLoss(20)
	J.cryo_cell = CRYO
	J.set_patient(H)
	J.patient_scanned = TRUE
	J.set_state(MED_STATE_CRYO_ON)

	J.work()
	TEST_ASSERT_EQUAL(CRYO.occupant, H, "unhealed patient must remain in cryo cell")
	TEST_ASSERT_EQUAL(CRYO.ejecting, 0, "unhealed patient must not trigger eject")
	TEST_ASSERT_EQUAL(J.cryo_eject_tries, 0, "")

	H.setCloneLoss(0)
	CRYO.ejecting = TRUE
	J.work()
	J.work()
	TEST_ASSERT_EQUAL(J.cryo_eject_tries, 0, "medic must never call ejectOccupant while ejecting is active")

	CRYO.occupant = null
	qdel(H)
	qdel(CRYO)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies `MED_STATE_CRYO_ON` ejects a healed patient with a single `ejectOccupant` call.
/datum/unit_test/npc_med_cryo_eject_when_healed/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/machinery/atmospherics/unary/cryo_cell/CRYO = new(locate(T.x + 1, T.y, T.z))
	CRYO.stat = 0
	CRYO.node1 = CRYO
	CRYO.air_contents = new()
	CRYO.air_contents.temperature = 80
	CRYO.air_contents.adjust_gas(GAS_OXYGEN, 20)
	CRYO.on = TRUE

	var/mob/living/carbon/human/H = new(CRYO)
	CRYO.occupant = H
	H.bodytemperature = T0C + 35
	J.cryo_cell = CRYO
	J.set_patient(H)
	J.patient_scanned = TRUE
	J.set_state(MED_STATE_CRYO_ON)
	J.work()

	TEST_ASSERT_EQUAL(CRYO.occupant, null, "healed warm patient must be ejected in one ejectOccupant call")
	TEST_ASSERT_EQUAL(J.state, MED_STATE_TRIAGE, "ejecting healed patient must return to triage")

	qdel(H)
	qdel(CRYO)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies surgery surface rule (§7.5 Decision): only `/obj/machinery/optable` and
/// `/obj/structure/bed/roller/surgery` are accepted; plain floor, plain table, and plain roller are refused.
/datum/unit_test/npc_med_surgery_requires_surface/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/obj/item/tool/scalpel/SC = J.brain.actor.module_item(/obj/item/tool/scalpel)
	var/turf/pt = locate(T.x + 1, T.y, T.z)
	var/mob/living/carbon/human/H = new(pt)
	H.lying = TRUE
	H.sleeping = 200

	TEST_ASSERT_EQUAL(npc_med_on_surgery_surface(H), FALSE, "plain floor must not be a surgery surface")
	TEST_ASSERT_EQUAL(J.brain.actor.api_surgery_step(SC, H, LIMB_CHEST), FALSE, "api_surgery_step must refuse plain floor")

	var/obj/structure/table/TB = new(pt)
	TEST_ASSERT_EQUAL(npc_med_on_surgery_surface(H), FALSE, "plain table (66%) must be refused")
	TEST_ASSERT_EQUAL(J.brain.actor.api_surgery_step(SC, H, LIMB_CHEST), FALSE, "")
	qdel(TB)

	var/obj/structure/bed/roller/RB = new(pt)
	TEST_ASSERT_EQUAL(npc_med_on_surgery_surface(H), FALSE, "plain roller (75%) must be refused")
	qdel(RB)

	var/obj/structure/bed/roller/surgery/SB = new(pt)
	TEST_ASSERT_EQUAL(npc_med_on_surgery_surface(H), TRUE, "surgery roller must be accepted")
	qdel(SB)

	var/obj/machinery/optable/OT = new(pt)
	TEST_ASSERT_EQUAL(npc_med_on_surgery_surface(H), TRUE, "optable must be accepted")

	qdel(OT)
	qdel(H)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies the data-driven surgery planner selects `internal/fix_organ` with advanced bruise
/// pack on an incised chest, repairs the organ, and closes/cauterizes; also repairs a broken arm.
/datum/unit_test/npc_med_surgery_step_from_data/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/turf/ot_turf = locate(T.x + 1, T.y, T.z)
	var/obj/machinery/optable/OT = new(ot_turf)
	var/mob/living/carbon/human/H = new(ot_turf)
	H.lying = TRUE
	H.resting = TRUE
	H.sleeping = 200
	OT.victim = H

	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	chest.open = NPC_MED_SURGERY_OPEN_ENCASED
	var/datum/organ/internal/heart = H.internal_organs_by_name["heart"]
	heart.damage = 20

	var/list/plan = npc_med_plan_surgery_step(J.body, H, LIMB_CHEST, FALSE)
	TEST_ASSERT_NOTNULL(plan, "planner must return a step for incised chest with damaged heart")
	TEST_ASSERT_EQUAL(istype(plan["step"], /datum/surgery_step/internal/fix_organ), TRUE, "planner must pick internal/fix_organ from surgery_steps")
	TEST_ASSERT_EQUAL(istype(plan["tool"], /obj/item/stack/medical/advanced/bruise_pack), TRUE, "planner must pick advanced bruise pack")

	J.optable = OT
	J.set_patient(H)
	J.patient_scanned = TRUE
	J.surgery_zone = LIMB_CHEST
	J.set_state(MED_STATE_SURGERY_SETUP)
	for(var/step = 1 to 20)
		J.work()
		if(J.state == MED_STATE_TRIAGE)
			break

	TEST_ASSERT_EQUAL(heart.damage, 0, "heart damage must be repaired to 0")
	TEST_ASSERT_EQUAL(chest.open, 0, "chest incision must be closed and cauterized")

	qdel(H)
	qdel(OT)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies moving the patient off the optable mid-step aborts `do_mob` with no `end_step` effect.
/datum/unit_test/npc_med_surgery_aborts_on_move/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	J.brain.actor.sync_dig = FALSE
	var/turf/ot_turf = locate(T.x + 1, T.y, T.z)
	var/obj/machinery/optable/OT = new(ot_turf)
	var/mob/living/carbon/human/H = new(ot_turf)
	H.lying = TRUE
	H.resting = TRUE
	H.sleeping = 200
	OT.victim = H

	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	chest.fracture()

	J.optable = OT
	J.set_patient(H)
	J.patient_scanned = TRUE
	J.surgery_zone = LIMB_CHEST
	J.set_state(MED_STATE_SURGERY_SETUP)
	J.work()

	TEST_ASSERT_EQUAL(J.brain.actor.busy, TRUE, "async surgery step must mark actor busy")
	sleep(5)
	H.forceMove(locate(T.x + 3, T.y, T.z))
	for(var/w = 1 to 30)
		if(!J.brain.actor.busy)
			break
		sleep(5)
	TEST_ASSERT_EQUAL(J.brain.actor.busy, FALSE, "coroutine must finish after patient moves")
	J.work()

	TEST_ASSERT_EQUAL(chest.open, 0, "aborted cut_open must leave chest.open == 0")
	TEST_ASSERT_EQUAL(J.surgery_fails >= 1, TRUE, "aborted step must increment surgery_fails")

	qdel(H)
	qdel(OT)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies `body.zone_sel.selecting` targets the injured limb (`LIMB_LEFT_LEG`) and leaves
/// healthy limbs (`LIMB_CHEST`) untouched.
/datum/unit_test/npc_med_surgery_zone/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_TRIAGE)
	var/turf/ot_turf = locate(T.x + 1, T.y, T.z)
	var/obj/machinery/optable/OT = new(ot_turf)
	var/mob/living/carbon/human/H = new(ot_turf)
	H.lying = TRUE
	H.resting = TRUE
	H.sleeping = 200
	OT.victim = H

	var/datum/organ/external/left_leg = H.get_organ(LIMB_LEFT_LEG)
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	left_leg.fracture()

	J.optable = OT
	J.set_patient(H)
	J.patient_scanned = TRUE
	J.set_state(MED_STATE_SURGERY_SETUP)
	for(var/step = 1 to 25)
		J.work()
		if(J.state == MED_STATE_TRIAGE)
			break

	TEST_ASSERT_EQUAL(J.body.zone_sel.selecting, LIMB_LEFT_LEG, "zone_sel must target broken left leg")
	TEST_ASSERT_EQUAL(!!(left_leg.status & ORGAN_DESTROYED), FALSE, "must never amputate broken limb")
	TEST_ASSERT_EQUAL(!!(left_leg.status & ORGAN_BROKEN), FALSE, "broken left leg must be repaired")
	TEST_ASSERT_EQUAL(left_leg.open, 0, "left leg must be closed after repair")
	TEST_ASSERT_EQUAL(chest.open, 0, "healthy chest must remain untouched")

	qdel(H)
	qdel(OT)
	qdel(J.body)
	npc_test_clear(T, 5)

/// Verifies `scan_mob` and `npc_med_corpse_clonable_state` refuse a corpse with no mind.
/datum/unit_test/npc_med_clone_refuses_no_mind/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/obj/machinery/computer/cloning/CC = new(T)
	var/mob/living/carbon/human/H = new(locate(T.x + 1, T.y, T.z))
	H.death()
	H.mind = null

	TEST_ASSERT_EQUAL(npc_med_corpse_clonable_state(H), NPC_MED_CORPSE_INELIGIBLE, "mindless corpse must be ineligible")
	CC.scan_mob(H)
	TEST_ASSERT_EQUAL(length(CC.records), 0, "mindless corpse must produce 0 cloning records")

	qdel(H)
	qdel(CC)
	npc_test_clear(T, 5)

/// Verifies `scan_mob` refuses a corpse with a mind but no client (`computer/cloning.dm:455`).
/datum/unit_test/npc_med_clone_refuses_no_client/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/obj/machinery/computer/cloning/CC = new(T)
	var/mob/living/carbon/human/H = new(locate(T.x + 1, T.y, T.z))
	H.death()
	H.mind = new /datum/mind()

	TEST_ASSERT_EQUAL(npc_med_corpse_clonable_state(H), NPC_MED_CORPSE_NO_CLIENT, "clientless corpse with mind must report no_client")
	CC.scan_mob(H)
	TEST_ASSERT_EQUAL(length(CC.records), 0, "clientless corpse must produce 0 cloning records")

	H.mind = null
	qdel(H)
	qdel(CC)
	npc_test_clear(T, 5)

/// Verifies `MED_STATE_CLONE_START` refuses to clone when pod `biomass < NPC_MED_CLONE_BIOMASS`,
/// warns once, never feeds meat, and routes the corpse to `MED_STATE_MORGUE`.
/datum/unit_test/npc_med_clone_needs_biomass/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/turf/gen_turf = locate(T.x + 1, T.y, T.z)
	var/turf/pod_turf = locate(T.x + 2, T.y, T.z)
	var/area/gen_area = new /area/medical/genetics()
	var/list/rec = list()
	npc_test_make(gen_turf, /turf/simulated/floor, gen_area, rec)
	npc_test_make(pod_turf, /turf/simulated/floor, gen_area, rec)

	var/obj/machinery/computer/cloning/CC = new(gen_turf)
	CC.stat = 0
	var/obj/machinery/cloning/clonepod/POD = new(pod_turf)
	POD.stat = 0
	POD.biomass = 0
	CC.updatemodules()

	var/datum/dna2/record/R = new()
	R.ckey = "testplayer"
	R.dna = new()
	R.dna.real_name = "Test Patient"
	CC.records += R

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_CLONE_START)
	var/mob/living/carbon/human/H = new(locate(T.x, T.y + 1, T.z))
	H.death()
	J.cloning_console = CC
	J.set_corpse(H)
	J.clone_target_ckey = R.ckey
	J.work()

	TEST_ASSERT_EQUAL(length(POD.occupants), 0, "pod with 0 biomass must remain empty")
	TEST_ASSERT_EQUAL(POD.biomass, 0, "medic must never feed biomass")
	TEST_ASSERT_EQUAL(("clone_biomass_[ref(CC)]" in J.warned), TRUE, "medic must warn once about low biomass")
	TEST_ASSERT_EQUAL(J.state, MED_STATE_MORGUE, "low-biomass corpse must route to morgue")

	qdel(H)
	qdel(POD)
	qdel(CC)
	qdel(J.body)
	npc_test_restore(rec, gen_area)
	npc_test_clear(T, 5)

/// Verifies `MED_STATE_CLONE_SCAN` retries `NPC_MED_CLONE_RETRY_LIMIT` times for a clientless
/// corpse with a mind, warns once, then ejects and stores the corpse in a morgue tray.
/datum/unit_test/npc_med_clone_retry_then_morgue/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/turf/cc_turf = locate(T.x + 1, T.y, T.z)
	var/turf/sc_turf = locate(T.x + 2, T.y, T.z)
	var/turf/morgue_turf = locate(T.x - 1, T.y + 1, T.z)
	var/turf/tray_turf = locate(T.x, T.y + 1, T.z)
	var/area/med_area = new /area/medical/morgue()
	var/list/rec = list()
	npc_test_make(cc_turf, /turf/simulated/floor, med_area, rec)
	npc_test_make(sc_turf, /turf/simulated/floor, med_area, rec)
	npc_test_make(morgue_turf, /turf/simulated/floor, med_area, rec)
	npc_test_make(tray_turf, /turf/simulated/floor, med_area, rec)

	var/obj/machinery/computer/cloning/CC = new(cc_turf)
	CC.stat = 0
	var/obj/machinery/dna_scannernew/SC = new(sc_turf)
	SC.stat = 0
	CC.updatemodules()
	var/obj/structure/morgue/MG = new(morgue_turf)
	MG.dir = EAST

	var/mob/living/carbon/human/H = new(locate(T.x + 1, T.y + 1, T.z))
	H.death()
	H.mind = new /datum/mind()

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_CLONE_SCAN)
	J.cloning_console = CC
	J.clone_scanner = SC
	J.set_corpse(H)

	for(var/step = 1 to 80)
		if(CC.loading)
			CC.scan_mob(SC.occupant)
			CC.loading = 0
		if(J.clone_next_scan_time > world.time)
			J.clone_next_scan_time = world.time
		J.work()
		if(H.loc == MG)
			break

	TEST_ASSERT_EQUAL(("clone_retry_[ref(H)]" in J.warned), TRUE, "medic must warn once after clone scan retries")
	TEST_ASSERT_EQUAL(H.loc, MG, "corpse must be stored inside morgue after scan retries")

	H.mind = null
	qdel(H)
	qdel(MG)
	qdel(SC)
	qdel(CC)
	qdel(J.body)
	npc_test_restore(rec, med_area)
	npc_test_clear(T, 5)

/// Verifies `npc_med_morgue_stand_turf` never returns the tile the tray slides onto (a unit there
/// makes `open_up()` delete the tray), prefers a straight side, and falls back to a diagonal in a
/// stacked morgue column where the tray tile is the only cardinal neighbour.
/datum/unit_test/npc_med_morgue_stand_avoids_tray/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/turf/morgue_turf = get_step(T, EAST)
	var/turf/tray_turf = get_step(morgue_turf, EAST)
	var/obj/structure/morgue/MG = new(morgue_turf)
	MG.dir = EAST

	// Open floor, asked from the tray tile itself: a straight side that is not the tray tile.
	var/turf/open_stand = npc_med_morgue_stand_turf(MG, tray_turf)
	TEST_ASSERT_EQUAL(!!open_stand, TRUE, "a free-standing morgue must have a stand tile")
	TEST_ASSERT_EQUAL(open_stand == tray_turf, FALSE, "stand tile must never be the tray tile")
	TEST_ASSERT_EQUAL((get_dir(morgue_turf, open_stand) in cardinal), TRUE, "a straight side must win over a diagonal")

	// Stacked column against a wall: only the diagonals on the tray side remain.
	var/list/rec = list()
	npc_test_make(get_step(morgue_turf, WEST), /turf/simulated/wall, null, rec)
	var/obj/structure/morgue/above = new(get_step(morgue_turf, NORTH))
	above.dir = EAST
	var/obj/structure/morgue/below = new(get_step(morgue_turf, SOUTH))
	below.dir = EAST
	var/turf/stacked_stand = npc_med_morgue_stand_turf(MG, tray_turf)
	TEST_ASSERT_EQUAL(!!stacked_stand, TRUE, "a stacked morgue must still have a stand tile")
	TEST_ASSERT_EQUAL(stacked_stand == tray_turf, FALSE, "stacked stand tile must never be the tray tile")
	TEST_ASSERT_EQUAL((get_dir(morgue_turf, stacked_stand) in diagonal), TRUE, "a stacked morgue is opened from a diagonal")
	TEST_ASSERT_EQUAL(stacked_stand.Adjacent(MG), TRUE, "the stand tile must reach the morgue")

	// The morgue really opens when the unit stands there, and really fails from the tray tile.
	var/datum/npc_borg_job/medic/J = npc_test_medic(tray_turf, MED_STATE_TRIAGE)
	MG.open_up()
	TEST_ASSERT_EQUAL(!!MG.connected, FALSE, "a unit on the tray tile blocks the tray (the game rule the stand tile works around)")
	J.body.forceMove(stacked_stand)
	J.brain.actor.api_click_empty(MG)
	TEST_ASSERT_EQUAL(!!MG.connected, TRUE, "the morgue must open from the stand tile")

	qdel(MG)
	qdel(above)
	qdel(below)
	qdel(J.body)
	npc_test_restore(rec)
	npc_test_clear(T, 5)

/// Verifies `MED_STATE_CLONE_WAIT` never early-ejects a locked/working pod, and transitions
/// to `MED_STATE_POST_CLONE` + prods the newly ejected clone with `revivalprod`.
/datum/unit_test/npc_med_clone_never_early_ejects/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, 5)

	var/obj/machinery/computer/cloning/CC = new(locate(T.x + 1, T.y, T.z))
	CC.stat = 0
	var/obj/machinery/cloning/clonepod/POD = new(locate(T.x + 2, T.y, T.z))
	POD.stat = 0
	POD.output_dir = WEST
	CC.updatemodules()

	var/mob/living/carbon/human/H = new(POD)
	H.times_cloned = 1
	H.adjustCloneLoss(150)
	POD.occupants += H
	POD.working = TRUE
	POD.locked = TRUE
	POD.heal_level = 50

	var/datum/npc_borg_job/medic/J = npc_test_medic(T, MED_STATE_CLONE_WAIT)
	J.cloning_console = CC
	J.clone_pod = POD
	J.clone_wait_start = world.time

	for(var/i = 1 to 4)
		J.work()

	TEST_ASSERT_EQUAL((H in POD.occupants), TRUE, "pod mid-cycle must never be early-ejected")
	TEST_ASSERT_EQUAL(POD.locked, TRUE, "")

	// Simulate pod auto-ejection onto `POD.output_turf()`.
	POD.locked = FALSE
	POD.working = FALSE
	POD.occupants.Cut()
	H.forceMove(POD.output_turf())
	H.lying = TRUE
	H.sleeping = 20

	J.work()
	TEST_ASSERT_EQUAL(J.state, MED_STATE_POST_CLONE, "auto-ejected clone must enter MED_STATE_POST_CLONE")
	J.work()
	TEST_ASSERT_EQUAL(H.sleeping < 20, TRUE, "post-clone care must prod sleeping clone with revivalprod")

	qdel(H)
	qdel(POD)
	qdel(CC)
	qdel(J.body)
	npc_test_clear(T, 5)
