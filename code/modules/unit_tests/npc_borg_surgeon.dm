#define NPC_TEST_SURG_CLEAR 5
#define NPC_TEST_SURG_MAX_STEPS 60
#define NPC_TEST_SURG_OP_OFFSET 1

/proc/npc_test_surgeon(var/turf/T, var/initial_state = SURG_STATE_IDLE)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(MEDICAL_MODULE)
	var/datum/npc_borg_brain/B = new(U, /datum/npc_borg_job/surgeon)
	U.npc_brain = B
	B.actor.sync_dig = TRUE
	B.actor.api_set_zone(LIMB_CHEST)
	var/datum/npc_borg_job/surgeon/S = B.job
	S.on_deployed()
	S.home_turf = T
	S.resolved = TRUE
	S.next_resolve_time = world.time + NPC_MED_RESOLVE_RETRY
	S.state = initial_state
	return S

/proc/npc_test_surg_table(var/turf/T, var/datum/npc_borg_job/surgeon/S)
	var/obj/machinery/optable/OT = new(locate(T.x + NPC_TEST_SURG_OP_OFFSET, T.y, T.z))
	OT.stat = 0
	S.optable = OT
	return OT

/proc/npc_test_surg_queue(var/obj/machinery/computer/npc_console/surgery/C, var/mob/user, var/mob/living/carbon/human/H, var/op_id, var/zone = null, var/auto_sedate = FALSE)
	var/datum/tgui/ui = new(user, C, "NpcSurgeryConsole", C.name)
	ui.status = UI_INTERACTIVE
	var/result = C.perform_action(user, "queue_order", list("patient_ref" = ref(H), "op_id" = op_id, "zone" = zone, "auto_sedate" = auto_sedate))
	qdel(ui)
	return result

/proc/npc_test_surg_run(var/datum/npc_borg_job/surgeon/S, var/datum/npc_surgery_order/order, var/steps = NPC_TEST_SURG_MAX_STEPS)
	for(var/i = 1 to steps)
		S.next_patient_scan = 0
		S.retry_time = 0
		S.body.attack_delayer.next_allowed = 0
		S.work()
		if(order && (order.status in list(NPC_SURG_ORDER_DONE, NPC_SURG_ORDER_FAILED, NPC_SURG_ORDER_CANCELED)))
			break

/datum/unit_test/npc_surg_console_access_and_validation/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/obj/machinery/computer/npc_console/surgery/C = new(T)
	C.stat = 0
	var/mob/living/carbon/human/outsider = npc_test_console_user(locate(T.x - 1, T.y, T.z), list())
	var/mob/living/carbon/human/surgeon_user = npc_test_console_user(locate(T.x - 1, T.y + 1, T.z), list(access_surgery))
	var/mob/living/carbon/human/cmo_user = npc_test_console_user(locate(T.x - 1, T.y - 1, T.z), list(access_cmo))
	var/mob/living/carbon/human/patient = new(locate(T.x + 1, T.y, T.z))
	var/obj/item/device/multitool/tool = new(T)

	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, outsider, patient, NPC_SURG_OP_EYES), FALSE, "outsider cannot queue surgery")
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, surgeon_user, patient, NPC_SURG_OP_EYES), TRUE, "surgery access can queue eye surgery")
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, surgeon_user, patient, NPC_SURG_OP_EYES), FALSE, "duplicate active order is refused")
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, cmo_user, patient, NPC_SURG_OP_AMPUTATE, LIMB_HEAD), FALSE, "cannot amputate head")
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, cmo_user, patient, NPC_SURG_OP_AMPUTATE, LIMB_CHEST), FALSE, "cannot amputate chest")
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, cmo_user, patient, NPC_SURG_OP_PREP_STUMP, LIMB_LEFT_ARM), FALSE, "cannot prep intact limb as stump")

	TEST_ASSERT_EQUAL(C.perform_action(surgeon_user, "queue_order", list("patient_ref" = ref(tool), "op_id" = NPC_SURG_OP_EYES)), FALSE, "non-living ref is refused")
	if(world.maxz >= 2)
		var/turf/other_z = locate(T.x, T.y, 2)
		if(other_z)
			var/list/other_rec = list()
			var/area/other_ward = npc_test_med_ward(other_z, 0, other_rec)
			var/mob/living/carbon/human/remote_patient = new(other_z)
			TEST_ASSERT_EQUAL(npc_test_surg_queue(C, surgeon_user, remote_patient, NPC_SURG_OP_EYES), FALSE, "patient on another z-level is refused")
			qdel(remote_patient)
			npc_test_restore(other_rec, other_ward)

	if(SSnpc_units && SSnpc_units.dispatcher)
		var/list/filler_orders = list()
		while(length(SSnpc_units.dispatcher.surgery_orders) < NPC_SURG_MAX_ORDERS)
			var/datum/npc_surgery_order/fill = new()
			fill.id = SSnpc_units.dispatcher.next_surgery_order_id++
			fill.patient = patient
			fill.op_id = NPC_SURG_OP_TRAUMA
			fill.ordered_by = surgeon_user.name
			SSnpc_units.dispatcher.surgery_orders.Add(fill)
			filler_orders.Add(fill)
		TEST_ASSERT_EQUAL(npc_test_surg_queue(C, surgeon_user, patient, NPC_SURG_OP_FACE), FALSE, "active queue cap refuses excess order")
		var/datum/npc_surgery_order/first_filler = filler_orders[1]
		TEST_ASSERT_EQUAL(C.perform_action(surgeon_user, "cancel_order", list("order_id" = first_filler.id)), TRUE, "cancel frees active queue slot")
		TEST_ASSERT_EQUAL(npc_test_surg_queue(C, surgeon_user, patient, NPC_SURG_OP_FACE), TRUE, "can queue again after canceling an active order")

	C.emag_act(outsider)
	TEST_ASSERT_EQUAL(C.allowed(outsider), TRUE, "emagged console lets outsider in")
	C.attackby(tool, outsider)
	TEST_ASSERT_EQUAL(C.emagged, TRUE, "unauthorized multitool does not reset emag")
	C.attackby(tool, cmo_user)
	TEST_ASSERT_EQUAL(C.emagged, FALSE, "authorized multitool resets emag")

	if(SSnpc_units && SSnpc_units.dispatcher)
		for(var/datum/npc_surgery_order/O in SSnpc_units.dispatcher.surgery_orders)
			qdel(O)
		SSnpc_units.dispatcher.surgery_orders = list()
		TEST_ASSERT_EQUAL(npc_test_surg_queue(C, cmo_user, patient, NPC_SURG_OP_AMPUTATE, LIMB_LEFT_ARM), TRUE, "can queue limb amputation")
		var/list/ui = C.ui_data(cmo_user)
		var/list/ui_orders = ui["orders"]
		TEST_ASSERT_EQUAL(length(ui_orders), 1, "ui_data returns queued order")
		TEST_ASSERT_EQUAL(ui_orders[1]["zone"], "left arm", "ui_data formats internal limb zone id for display")
		for(var/datum/npc_surgery_order/O in SSnpc_units.dispatcher.surgery_orders)
			qdel(O)
		SSnpc_units.dispatcher.surgery_orders = list()
	qdel(tool)
	qdel(patient)
	qdel(cmo_user)
	qdel(surgeon_user)
	qdel(outsider)
	qdel(C)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_eye_operation_end_to_end/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	var/obj/machinery/optable/OT = npc_test_surg_table(T, S)
	var/obj/machinery/computer/npc_console/surgery/C = new(locate(T.x - 1, T.y, T.z))
	C.stat = 0
	var/mob/living/carbon/human/doc = npc_test_console_user(locate(T.x - 1, T.y + 1, T.z), list(access_surgery))
	var/mob/living/carbon/human/H = new(OT.loc)
	H.sleeping = 10
	H.lying = TRUE
	H.resting = TRUE
	H.disabilities |= NEARSIGHTED
	var/datum/organ/internal/eyes = H.internal_organs_by_name["eyes"]
	eyes.damage = 15

	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_EYES), TRUE, "eye surgery order queued")
	var/datum/npc_surgery_order/order = SSnpc_units.dispatcher.surgery_orders[1]
	npc_test_surg_run(S, order)

	TEST_ASSERT_EQUAL(order.status, NPC_SURG_ORDER_DONE, "eye surgery order completes")
	TEST_ASSERT_EQUAL(H.op_stage.eyes, 0, "eye incision is closed")
	TEST_ASSERT_EQUAL(eyes.damage, 0, "eye damage is repaired")
	TEST_ASSERT_EQUAL((H.disabilities & NEARSIGHTED) ? TRUE : FALSE, FALSE, "nearsightedness is cured")

	qdel(order)
	SSnpc_units.dispatcher.surgery_orders = list()
	qdel(H)
	qdel(doc)
	qdel(C)
	qdel(OT)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_face_reconstruction_end_to_end/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	var/obj/machinery/optable/OT = npc_test_surg_table(T, S)
	var/obj/machinery/computer/npc_console/surgery/C = new(locate(T.x - 1, T.y, T.z))
	C.stat = 0
	var/mob/living/carbon/human/doc = npc_test_console_user(locate(T.x - 1, T.y + 1, T.z), list(access_surgery))
	var/mob/living/carbon/human/H = new(OT.loc)
	H.sleeping = 10
	H.lying = TRUE
	H.resting = TRUE
	var/datum/organ/external/head/HO = H.get_organ(LIMB_HEAD)
	HO.disfigured = TRUE

	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_FACE), TRUE, "face reconstruction order queued")
	var/datum/npc_surgery_order/order = SSnpc_units.dispatcher.surgery_orders[1]
	npc_test_surg_run(S, order)

	TEST_ASSERT_EQUAL(order.status, NPC_SURG_ORDER_DONE, "face reconstruction completes")
	TEST_ASSERT_EQUAL(H.op_stage.face, 0, "face incision is closed")
	TEST_ASSERT_EQUAL(HO.disfigured ? TRUE : FALSE, FALSE, "face is no longer disfigured")

	qdel(order)
	SSnpc_units.dispatcher.surgery_orders = list()
	qdel(H)
	qdel(doc)
	qdel(C)
	qdel(OT)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_amputate_and_prep_stump/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	var/obj/machinery/optable/OT = npc_test_surg_table(T, S)
	var/obj/machinery/computer/npc_console/surgery/C = new(locate(T.x - 1, T.y, T.z))
	C.stat = 0
	var/mob/living/carbon/human/doc = npc_test_console_user(locate(T.x - 1, T.y + 1, T.z), list(access_surgery))
	var/mob/living/carbon/human/H = new(OT.loc)
	H.sleeping = 10
	H.lying = TRUE
	H.resting = TRUE
	var/datum/organ/external/arm = H.get_organ(LIMB_LEFT_ARM)

	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_AMPUTATE, LIMB_LEFT_ARM), TRUE, "amputation queued")
	var/datum/npc_surgery_order/amp = SSnpc_units.dispatcher.surgery_orders[1]
	npc_test_surg_run(S, amp)
	TEST_ASSERT_EQUAL(amp.status, NPC_SURG_ORDER_DONE, "amputation completes")
	TEST_ASSERT_EQUAL((arm.status & ORGAN_DESTROYED) ? TRUE : FALSE, TRUE, "arm is destroyed after amputation")

	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_PREP_STUMP, LIMB_LEFT_ARM), TRUE, "stump prep queued")
	var/datum/npc_surgery_order/prep = SSnpc_units.dispatcher.surgery_orders[2]
	npc_test_surg_run(S, prep)
	TEST_ASSERT_EQUAL(prep.status, NPC_SURG_ORDER_DONE, "stump prep completes")
	TEST_ASSERT_EQUAL((arm.status & ORGAN_ATTACHABLE) ? TRUE : FALSE, TRUE, "stump is ready for attachment")
	TEST_ASSERT_EQUAL(arm.open, 0, "stump is closed")

	qdel(prep)
	qdel(amp)
	SSnpc_units.dispatcher.surgery_orders = list()
	qdel(H)
	qdel(doc)
	qdel(C)
	qdel(OT)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_refuses_awake_and_closes_if_woken/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	var/obj/machinery/optable/OT = npc_test_surg_table(T, S)
	var/obj/machinery/computer/npc_console/surgery/C = new(locate(T.x - 1, T.y, T.z))
	C.stat = 0
	var/mob/living/carbon/human/doc = npc_test_console_user(locate(T.x - 1, T.y + 1, T.z), list(access_surgery))
	var/mob/living/carbon/human/H = new(OT.loc)
	H.sleeping = 0

	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_EYES), TRUE, "eye order queued on awake patient")
	var/datum/npc_surgery_order/order = SSnpc_units.dispatcher.surgery_orders[1]
	S.work()
	TEST_ASSERT_EQUAL(order.status, NPC_SURG_ORDER_WAITING, "awake patient waits for anaesthesia")
	TEST_ASSERT_EQUAL(H.op_stage.eyes, 0, "surgeon never cuts an awake patient")

	// Patient with an already-open face incision who wakes up: closed without blacklisting.
	H.op_stage.face = 1
	H.lying = TRUE
	H.resting = TRUE
	H.resting = TRUE
	H.lying = TRUE
	var/datum/npc_surgery_order/open_order = new()
	open_order.id = SSnpc_units.dispatcher.next_surgery_order_id++
	open_order.patient = H
	open_order.op_id = NPC_SURG_OP_FACE
	open_order.zone = NPC_SURG_ZONE_MOUTH
	open_order.started_cut = TRUE
	open_order.ordered_by = doc.name
	SSnpc_units.dispatcher.surgery_orders.Add(open_order)
	S.claim_order(open_order)
	S.state = SURG_STATE_SETUP
	npc_test_surg_run(S, open_order, 20)
	TEST_ASSERT_EQUAL((!H.op_stage.face || S.patient == H) ? TRUE : FALSE, TRUE, "woken patient with open incision is closed or kept claimed")
	TEST_ASSERT_EQUAL(S.brain.memory.is_blacklisted(H), FALSE, "patient with open incision is never blacklisted")

	H.op_stage.face = 0
	var/datum/organ/external/arm = H.get_organ(LIMB_LEFT_ARM)
	arm.fracture()
	arm.open = 1
	H.sleeping = 0
	H.lying = TRUE
	H.resting = TRUE
	H.forceMove(OT.loc)
	var/datum/npc_surgery_order/broken_order = new()
	broken_order.id = SSnpc_units.dispatcher.next_surgery_order_id++
	broken_order.patient = H
	broken_order.op_id = NPC_SURG_OP_TRAUMA
	broken_order.zone = LIMB_LEFT_ARM
	broken_order.auto_sedate = FALSE
	broken_order.ordered_by = doc.name
	SSnpc_units.dispatcher.surgery_orders.Add(broken_order)
	S.claim_order(broken_order)
	S.state = SURG_STATE_SETUP
	for(var/i = 1 to 20)
		S.next_patient_scan = 0
		S.retry_time = 0
		S.body.attack_delayer.next_allowed = 0
		S.work()
		if(arm.open == 0 && broken_order.status != NPC_SURG_ORDER_ACTIVE)
			break
	TEST_ASSERT_EQUAL(arm.open, 0, "woken patient's open arm incision is closed")
	TEST_ASSERT((arm.status & ORGAN_BROKEN) ? TRUE : FALSE, "fracture remains unrepaired after wake-up close")
	TEST_ASSERT_EQUAL(broken_order.status, NPC_SURG_ORDER_WAITING, "incomplete closed surgery waits for anaesthesia instead of reporting done")

	qdel(broken_order)
	qdel(open_order)
	qdel(order)
	SSnpc_units.dispatcher.surgery_orders = list()
	qdel(H)
	qdel(doc)
	qdel(C)
	qdel(OT)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_gender_and_embryo_and_implant/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	var/obj/machinery/optable/OT = npc_test_surg_table(T, S)
	var/obj/machinery/computer/npc_console/surgery/C = new(locate(T.x - 1, T.y, T.z))
	C.stat = 0
	var/mob/living/carbon/human/doc = npc_test_console_user(locate(T.x - 1, T.y + 1, T.z), list(access_surgery))
	var/mob/living/carbon/human/H = new(OT.loc)
	H.sleeping = 20
	H.lying = TRUE
	H.resting = TRUE
	H.setGender(MALE)

	// Gender reassignment
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_GENDER), TRUE, "gender order queued")
	var/datum/npc_surgery_order/g_order = SSnpc_units.dispatcher.surgery_orders[1]
	npc_test_surg_run(S, g_order)
	TEST_ASSERT_EQUAL(g_order.status, NPC_SURG_ORDER_DONE, "gender surgery completes")
	TEST_ASSERT_EQUAL(H.gender, FEMALE, "gender flipped from male to female")
	TEST_ASSERT_EQUAL(H.get_organ(LIMB_GROIN).open, 0, "groin is closed")

	// Alien embryo removal
	new /obj/item/alien_embryo(H)
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_REMOVE_EMBRYO), TRUE, "embryo removal queued")
	var/datum/npc_surgery_order/e_order = SSnpc_units.dispatcher.surgery_orders[2]
	npc_test_surg_run(S, e_order)
	TEST_ASSERT_EQUAL(e_order.status, NPC_SURG_ORDER_DONE, "embryo removal completes")
	TEST_ASSERT_EQUAL((locate(/obj/item/alien_embryo) in H) ? TRUE : FALSE, FALSE, "embryo removed from patient")
	TEST_ASSERT_EQUAL(H.get_organ(LIMB_CHEST).open, 0, "chest is closed after embryo removal")

	// Implant removal
	var/datum/organ/external/leg = H.get_organ(LIMB_RIGHT_LEG)
	var/obj/item/weapon/implant/tracking/imp = new(H)
	leg.implants += imp
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_REMOVE_IMPLANT, LIMB_RIGHT_LEG), TRUE, "implant removal queued")
	var/datum/npc_surgery_order/i_order = SSnpc_units.dispatcher.surgery_orders[3]
	npc_test_surg_run(S, i_order)
	TEST_ASSERT_EQUAL(i_order.status, NPC_SURG_ORDER_DONE, "implant removal completes")
	TEST_ASSERT_EQUAL(length(leg.implants), 0, "implant removed from limb")
	TEST_ASSERT_EQUAL(leg.open, 0, "limb is closed after implant removal")

	qdel(imp)
	qdel(i_order)
	qdel(e_order)
	qdel(g_order)
	SSnpc_units.dispatcher.surgery_orders = list()
	qdel(H)
	qdel(doc)
	qdel(C)
	qdel(OT)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_autonomous_trauma_never_elective/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	var/obj/machinery/optable/OT = npc_test_surg_table(T, S)
	var/mob/living/carbon/human/H = new(OT.loc)
	H.sleeping = 20
	H.lying = TRUE
	H.resting = TRUE
	H.setGender(MALE)
	var/datum/organ/external/leg = H.get_organ(LIMB_RIGHT_LEG)
	leg.fracture()

	for(var/i = 1 to NPC_TEST_SURG_MAX_STEPS)
		S.next_patient_scan = 0
		S.retry_time = 0
		S.body.attack_delayer.next_allowed = 0
		S.work()
		if(!(leg.status & ORGAN_BROKEN) && leg.open == 0)
			break

	TEST_ASSERT_EQUAL((leg.status & ORGAN_BROKEN) ? TRUE : FALSE, FALSE, "surgeon autonomously repairs broken bone")
	TEST_ASSERT_EQUAL(leg.open, 0, "incision is closed after autonomous repair")
	TEST_ASSERT_EQUAL(H.gender, MALE, "surgeon never performs elective gender change autonomously")
	TEST_ASSERT_EQUAL((leg.status & ORGAN_DESTROYED) ? TRUE : FALSE, FALSE, "surgeon never amputates autonomously")

	qdel(H)
	qdel(OT)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_cancel_order_and_virology_ban/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	var/obj/machinery/optable/OT = npc_test_surg_table(T, S)
	var/obj/machinery/computer/npc_console/surgery/C = new(locate(T.x - 1, T.y, T.z))
	C.stat = 0
	var/mob/living/carbon/human/doc = npc_test_console_user(locate(T.x - 1, T.y + 1, T.z), list(access_surgery))
	var/mob/living/carbon/human/H = new(OT.loc)
	H.sleeping = 10
	H.lying = TRUE
	H.resting = TRUE

	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_EYES), TRUE, "eye order queued")
	var/datum/npc_surgery_order/order = SSnpc_units.dispatcher.surgery_orders[1]
	TEST_ASSERT_EQUAL(C.perform_action(doc, "cancel_order", list("order_id" = order.id)), TRUE, "order canceled via console")
	TEST_ASSERT_EQUAL(order.status, NPC_SURG_ORDER_CANCELED, "order marked canceled")
	S.work()
	TEST_ASSERT_EQUAL(H.op_stage.eyes, 0, "canceled order is never started")
	var/expected_name = H.real_name
	qdel(H)
	H = null
	var/list/orders_after = C.ui_data(doc)["orders"]
	TEST_ASSERT_EQUAL(length(orders_after), 1, "canceled order remains in history")
	TEST_ASSERT_EQUAL(orders_after[1]["patient_name"], expected_name, "deleted patient keeps name in history")

	var/turf/viro_turf = locate(T.x + 2, T.y, T.z)
	var/list/viro_rec = list()
	var/area/viro = new /area/medical/virology()
	npc_test_make(viro_turf, viro_turf.type, viro, viro_rec)
	var/mob/living/carbon/human/viro_patient = new(viro_turf)
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, viro_patient, NPC_SURG_OP_EYES), FALSE, "virology patient is refused by console")
	qdel(viro_patient)
	npc_test_restore(viro_rec, viro)

	qdel(order)
	SSnpc_units.dispatcher.surgery_orders = list()
	qdel(H)
	qdel(doc)
	qdel(C)
	qdel(OT)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_hover_bed_fallback/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	TEST_ASSERT_EQUAL(S.deploy_check(T), null, "surgeon deploys without a fixed optable")
	var/obj/item/robot_rack/bed/rack = S.brain.actor.module_item(/obj/item/robot_rack/bed)
	TEST_ASSERT(istype(rack) && length(rack.held) == 1, "surgeon starts with a hover bed in its bed rack")
	var/obj/machinery/optable/occ_ot = new(locate(T.x, T.y - 2, T.z))
	occ_ot.stat = 0
	var/mob/living/carbon/human/occupant = new(occ_ot.loc)
	occupant.lying = TRUE
	occupant.resting = TRUE
	S.optable = occ_ot
	var/mob/living/carbon/human/H = new(locate(T.x + 2, T.y, T.z))
	H.sleeping = 10
	H.lying = TRUE
	H.resting = TRUE
	var/datum/organ/external/arm = H.get_organ(LIMB_LEFT_ARM)
	arm.fracture()

	var/obj/machinery/computer/npc_console/surgery/C = new(locate(T.x - 1, T.y, T.z))
	C.stat = 0
	var/mob/living/carbon/human/doc = npc_test_console_user(locate(T.x - 1, T.y + 1, T.z), list(access_surgery))
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_TRAUMA, LIMB_LEFT_ARM), TRUE, "trauma order queued")
	var/datum/npc_surgery_order/order = SSnpc_units.dispatcher.surgery_orders[1]

	// First verify standard hover bed deploys, pulls and buckles the patient, and stows back when idle.
	for(var/i = 1 to 20)
		S.next_patient_scan = 0
		S.retry_time = 0
		S.body.attack_delayer.next_allowed = 0
		S.work()
		if(S.deployed_bed && npc_med_on_surgery_surface(H, TRUE))
			break
	TEST_ASSERT(istype(S.deployed_bed, /obj/structure/bed/roller/borg), "surgeon deployed its hover bed when no optable was available")
	TEST_ASSERT_EQUAL(npc_med_on_surgery_surface(H, TRUE), TRUE, "patient was pulled and buckled onto the hover bed")
	TEST_ASSERT(H.loc != occ_ot.loc, "surgeon did not drag patient onto occupied cached optable")
	S.release_order(NPC_SURG_ORDER_CANCELED, "test stow")
	S.state = SURG_STATE_IDLE
	for(var/i = 1 to 10)
		S.next_patient_scan = world.time + NPC_MED_RESOLVE_RETRY
		S.body.attack_delayer.next_allowed = 0
		S.work()
		if(!S.deployed_bed)
			break
	TEST_ASSERT_EQUAL(S.deployed_bed, null, "surgeon stowed the hover bed back into its rack")
	TEST_ASSERT_EQUAL(length(rack.held), 1, "bed rack holds the hover bed again")

	// Replace rack contents with a surgical roller for deterministic 100% trauma repair completion.
	for(var/obj/old_bed in rack.held)
		qdel(old_bed)
	rack.held = list(new /obj/structure/bed/roller/surgery(rack))
	rack.update_icon()
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_TRAUMA, LIMB_LEFT_ARM), TRUE, "second trauma order queued")
	var/datum/npc_surgery_order/order2 = SSnpc_units.dispatcher.surgery_orders[2]
	npc_test_surg_run(S, order2)
	TEST_ASSERT_EQUAL(order2.status, NPC_SURG_ORDER_DONE, "trauma repair finishes on deployed surgical roller")
	TEST_ASSERT_EQUAL((arm.status & ORGAN_BROKEN) ? TRUE : FALSE, FALSE, "fracture is repaired")
	TEST_ASSERT_EQUAL(arm.open, 0, "incision is closed")

	qdel(order2)
	qdel(order)
	SSnpc_units.dispatcher.surgery_orders = list()
	qdel(occupant)
	qdel(occ_ot)
	qdel(H)
	qdel(doc)
	qdel(C)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_attach_limb_from_freezer/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	TEST_ASSERT((/obj/item/borg/upgrade/organ_gripper in S.body.module.upgrades) ? TRUE : FALSE, "surgeon auto-installs organ gripper upgrade")
	TEST_ASSERT(istype(S.brain.actor.module_item(/obj/item/weapon/gripper/organ), /obj/item/weapon/gripper/organ), "surgeon has organ gripper module")
	var/obj/machinery/optable/OT = npc_test_surg_table(T, S)
	var/obj/structure/closet/crate/freezer/surgery/FR = new(locate(T.x, T.y + 2, T.z))
	FR.opened = FALSE
	var/obj/item/robot_parts/l_arm/arm_part = new(FR)
	var/obj/item/robot_parts/r_leg/spare_part = new(FR)
	FR.update_icon()

	var/obj/machinery/computer/npc_console/surgery/C = new(locate(T.x - 1, T.y, T.z))
	C.stat = 0
	var/mob/living/carbon/human/doc = npc_test_console_user(locate(T.x - 1, T.y + 1, T.z), list(access_surgery))
	var/mob/living/carbon/human/H = new(OT.loc)
	H.sleeping = 10
	H.lying = TRUE
	H.resting = TRUE
	var/datum/organ/external/arm = H.get_organ(LIMB_LEFT_ARM)
	arm.droplimb(1, display_message = FALSE)
	TEST_ASSERT_EQUAL((arm.status & ORGAN_DESTROYED) ? TRUE : FALSE, TRUE, "left arm starts missing")

	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_ATTACH_LIMB, LIMB_LEFT_ARM), TRUE, "attach limb order queued")
	var/datum/npc_surgery_order/order = SSnpc_units.dispatcher.surgery_orders[1]
	npc_test_surg_run(S, order)
	TEST_ASSERT_EQUAL(order.status, NPC_SURG_ORDER_DONE, "attach limb finishes end-to-end")
	TEST_ASSERT_EQUAL((arm.status & ORGAN_DESTROYED) ? TRUE : FALSE, FALSE, "left arm is reattached")
	TEST_ASSERT_EQUAL((arm.status & ORGAN_ROBOT) ? TRUE : FALSE, TRUE, "attached left arm is robotic")
	TEST_ASSERT_EQUAL(FR.opened, FALSE, "surgery freezer was closed again")
	TEST_ASSERT_EQUAL(spare_part.loc, FR, "spare part remains inside closed freezer")
	TEST_ASSERT(arm_part.gcDestroyed, "used robotic arm was consumed by attachment")

	qdel(order)
	SSnpc_units.dispatcher.surgery_orders = list()
	qdel(spare_part)
	qdel(FR)
	qdel(H)
	qdel(doc)
	qdel(C)
	qdel(OT)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_replace_organ_from_freezer/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	var/obj/machinery/optable/OT = npc_test_surg_table(T, S)
	var/obj/structure/closet/crate/freezer/surgery/FR = new(locate(T.x, T.y + 2, T.z))
	FR.opened = FALSE
	var/obj/item/organ/internal/liver/new_liver = new(FR)
	new_liver.update()
	var/obj/item/organ/internal/heart/spare_heart = new(FR)
	spare_heart.update()
	FR.update_icon()

	var/obj/machinery/computer/npc_console/surgery/C = new(locate(T.x - 1, T.y, T.z))
	C.stat = 0
	var/mob/living/carbon/human/doc = npc_test_console_user(locate(T.x - 1, T.y + 1, T.z), list(access_surgery))
	var/list/ui = C.ui_data(doc)
	var/list/stock = ui["stock"]
	TEST_ASSERT(length(stock) >= 2, "console ui_data reports Medbay replacement stock")

	var/mob/living/carbon/human/H = new(OT.loc)
	H.sleeping = 10
	H.lying = TRUE
	H.resting = TRUE
	var/datum/organ/internal/old_liver = H.internal_organs_by_name["liver"]
	TEST_ASSERT(istype(old_liver), "patient starts with a liver")
	old_liver.damage = 25

	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_REPLACE_ORGAN, "liver"), TRUE, "liver transplant order queued")
	var/datum/npc_surgery_order/order = SSnpc_units.dispatcher.surgery_orders[1]
	npc_test_surg_run(S, order)
	TEST_ASSERT_EQUAL(order.status, NPC_SURG_ORDER_DONE, "liver transplant finishes end-to-end")
	var/datum/organ/internal/final_liver = H.internal_organs_by_name["liver"]
	TEST_ASSERT(istype(final_liver) && final_liver != old_liver, "patient received the replacement liver")
	TEST_ASSERT_EQUAL(final_liver.damage, 0, "replacement liver is undamaged")
	TEST_ASSERT_EQUAL((final_liver.status & ORGAN_CUT_AWAY) ? TRUE : FALSE, FALSE, "replacement liver is reattached")
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	TEST_ASSERT_EQUAL(chest.open, 0, "chest incision is closed")
	TEST_ASSERT_EQUAL(FR.opened, FALSE, "surgery freezer was closed again")
	TEST_ASSERT_EQUAL(spare_heart.loc, FR, "spare organ remains inside closed freezer")

	qdel(order)
	SSnpc_units.dispatcher.surgery_orders = list()
	qdel(spare_heart)
	qdel(FR)
	qdel(H)
	qdel(doc)
	qdel(C)
	qdel(OT)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_auto_sedate_via_sleeper/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	var/obj/item/robot_rack/bed/rack = S.brain.actor.module_item(/obj/item/robot_rack/bed)
	var/obj/machinery/optable/OT = npc_test_surg_table(T, S)
	var/obj/machinery/sleeper/SL = new(locate(T.x - 2, T.y + 2, T.z))
	SL.stat = 0
	var/obj/machinery/computer/npc_console/surgery/C = new(locate(T.x - 1, T.y, T.z))
	C.stat = 0
	var/mob/living/carbon/human/doc = npc_test_console_user(locate(T.x - 1, T.y + 1, T.z), list(access_surgery))
	var/mob/living/carbon/human/H = new(locate(T.x + 2, T.y + 2, T.z))
	H.sleeping = 0
	H.lying = TRUE
	H.resting = TRUE
	var/datum/organ/external/arm = H.get_organ(LIMB_LEFT_ARM)
	arm.fracture()

	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_TRAUMA, LIMB_LEFT_ARM, FALSE), TRUE, "awake order without auto_sedate queued")
	var/datum/npc_surgery_order/order1 = SSnpc_units.dispatcher.surgery_orders[1]
	S.work()
	TEST_ASSERT_EQUAL(order1.status, NPC_SURG_ORDER_WAITING, "order without auto_sedate waits for anaesthesia")
	TEST_ASSERT_EQUAL(SL.occupant, null, "sleeper is not used without auto_sedate")
	TEST_ASSERT_EQUAL(C.perform_action(doc, "cancel_order", list("order_id" = order1.id)), TRUE, "first order canceled")

	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_TRAUMA, LIMB_LEFT_ARM, TRUE), TRUE, "awake order with auto_sedate queued")
	var/datum/npc_surgery_order/order2 = SSnpc_units.dispatcher.surgery_orders[2]
	var/list/ui_orders = C.ui_data(doc)["orders"]
	TEST_ASSERT_EQUAL(ui_orders[2]["auto_sedate"], TRUE, "ui_data exposes auto_sedate flag")

	var/saw_borg_bed = FALSE
	for(var/i = 1 to 60)
		S.next_patient_scan = 0
		S.retry_time = 0
		S.body.attack_delayer.next_allowed = 0
		S.work()
		if(istype(S.deployed_bed, /obj/structure/bed/roller/borg) && istype(H.locked_to, /obj/structure/bed/roller/borg))
			saw_borg_bed = TRUE
		if(SL.occupant == H)
			break
	TEST_ASSERT_EQUAL(saw_borg_bed, TRUE, "surgeon transported patient to sleeper on its borg bed")
	TEST_ASSERT_EQUAL(SL.occupant, H, "surgeon placed awake patient into sleeper")
	SL.sedativeblock = FALSE
	for(var/i = 1 to 15)
		S.retry_time = 0
		S.body.attack_delayer.next_allowed = 0
		S.work()
		if(H.reagents.get_reagent_amount(STOXIN2) >= NPC_SURG_SEDATE_DOSE)
			break
	TEST_ASSERT(H.reagents.get_reagent_amount(STOXIN2) >= NPC_SURG_SEDATE_DOSE, "sleeper injected STOXIN2")

	for(var/i = 1 to 11)
		H.reagents.metabolize(H)
	TEST_ASSERT(H.sleeping >= NPC_SURG_SEDATE_READY_SLEEP, "STOXIN2 put patient to sleep")

	npc_test_surg_run(S, order2, 100)
	TEST_ASSERT_EQUAL(SL.occupant, null, "surgeon ejected sedated patient from sleeper")
	TEST_ASSERT_EQUAL(order2.status, NPC_SURG_ORDER_DONE, "trauma repair completes after auto-sedation")
	TEST_ASSERT_EQUAL((arm.status & ORGAN_BROKEN) ? TRUE : FALSE, FALSE, "fracture is repaired")
	TEST_ASSERT_EQUAL(arm.open, 0, "incision is closed")
	TEST_ASSERT_EQUAL(S.deployed_bed, null, "surgeon stowed its borg bed after delivering patient to optable")
	TEST_ASSERT_EQUAL(length(rack.held), 1, "bed rack holds the hover bed again")

	qdel(order2)
	qdel(order1)
	SSnpc_units.dispatcher.surgery_orders = list()
	qdel(H)
	qdel(doc)
	qdel(C)
	qdel(SL)
	qdel(OT)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_surg_recovers_folded_bed_for_surgery/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.surgery_orders = list()

	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(T)
	var/obj/item/robot_rack/bed/rack = S.brain.actor.module_item(/obj/item/robot_rack/bed)
	qdel(rack.held[1])
	rack.held.Cut()
	var/obj/item/roller/surgery/folded = new(locate(T.x - 2, T.y, T.z))
	var/mob/living/carbon/human/H = new(locate(T.x + 2, T.y, T.z))
	H.sleeping = 10
	H.lying = TRUE
	H.resting = TRUE
	var/datum/organ/external/arm = H.get_organ(LIMB_LEFT_ARM)
	arm.fracture()

	var/obj/machinery/computer/npc_console/surgery/C = new(locate(T.x - 1, T.y + 1, T.z))
	C.stat = 0
	var/mob/living/carbon/human/doc = npc_test_console_user(locate(T.x - 1, T.y + 2, T.z), list(access_surgery))
	TEST_ASSERT_EQUAL(npc_test_surg_queue(C, doc, H, NPC_SURG_OP_TRAUMA, LIMB_LEFT_ARM), TRUE, "trauma order queued")
	var/datum/npc_surgery_order/order = SSnpc_units.dispatcher.surgery_orders[1]

	npc_test_surg_run(S, order, 100)
	TEST_ASSERT(!folded || folded.gcDestroyed, "surgeon unfolded the loose roller bed")
	TEST_ASSERT_EQUAL(order.status, NPC_SURG_ORDER_DONE, "surgery finished on the recovered bed")
	TEST_ASSERT_EQUAL((arm.status & ORGAN_BROKEN) ? TRUE : FALSE, FALSE, "fracture is repaired")
	TEST_ASSERT_EQUAL(arm.open, 0, "incision is closed")

	SSnpc_units.dispatcher.surgery_orders = list()
	qdel(H)
	qdel(doc)
	qdel(C)
	qdel(S.body)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

/datum/unit_test/npc_medic_surgeon_organic_referral_and_postop/start()
	var/turf/T = npc_test_spot(0, 0)
	if(!T)
		fail("no test turf")
		return
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)
	var/list/ward_rec = list()
	var/area/ward = npc_test_med_ward(T, NPC_TEST_MED_WARD_RADIUS, ward_rec)
	var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
	var/old_handoff = D.med_surgeon_handoff
	var/old_auto_sedate = D.med_referral_auto_sedate
	D.surgery_orders = list()

	var/obj/machinery/computer/npc_console/manager/mgr = new(locate(T.x - 2, T.y + 2, T.z))
	mgr.stat = 0
	var/obj/machinery/computer/npc_console/surgery/sc = new(locate(T.x - 1, T.y + 2, T.z))
	sc.stat = 0
	var/mob/living/carbon/human/cmo = npc_test_console_user(locate(T.x - 2, T.y + 1, T.z), list(access_cmo, access_surgery, access_rd))

	// Mirrored toggles work from both consoles.
	TEST_ASSERT_EQUAL(mgr.perform_action(cmo, "med_toggle_surgeon_handoff", list("enabled" = FALSE)), TRUE, "manager toggled handoff off")
	TEST_ASSERT_EQUAL(D.med_surgeon_handoff, FALSE, "handoff disabled via manager")
	TEST_ASSERT_EQUAL(sc.perform_action(cmo, "med_toggle_surgeon_handoff", list("enabled" = TRUE)), TRUE, "surgery console toggled handoff on")
	TEST_ASSERT_EQUAL(D.med_surgeon_handoff, TRUE, "handoff enabled via surgery console")
	TEST_ASSERT_EQUAL(mgr.perform_action(cmo, "med_toggle_referral_sedate", list("enabled" = FALSE)), TRUE, "manager toggled referral sedate off")
	TEST_ASSERT_EQUAL(D.med_referral_auto_sedate, FALSE, "referral auto-sedate disabled")
	TEST_ASSERT_EQUAL(sc.perform_action(cmo, "med_toggle_referral_sedate", list("enabled" = TRUE)), TRUE, "surgery console toggled referral sedate on")
	TEST_ASSERT_EQUAL(D.med_referral_auto_sedate, TRUE, "referral auto-sedate enabled")

	var/obj/machinery/sleeper/SL = new(locate(T.x - 2, T.y, T.z))
	SL.stat = 0
	SL.sedativeblock = FALSE
	var/obj/machinery/optable/OT = new(locate(T.x + 2, T.y, T.z))
	var/obj/machinery/recharge_station/npc_dock/dock = new(locate(T.x + 2, T.y + 2, T.z))
	var/datum/npc_borg_job/surgeon/S = npc_test_surgeon(locate(T.x + 1, T.y, T.z))
	S.optable = OT
	S.body.npc_dock = dock
	var/datum/npc_borg_job/medic/M = npc_test_medic(locate(T.x, T.y, T.z))
	M.resolved = TRUE
	M.optable = OT
	M.sleeper = SL
	M.body.npc_dock = dock
	SSnpc_units.units |= list(S.brain, M.brain)

	var/mob/living/carbon/human/H = new(locate(T.x, T.y - 1, T.z))
	H.sleeping = 0
	H.lying = TRUE
	H.resting = TRUE
	var/datum/organ/external/arm = H.get_organ(LIMB_LEFT_ARM)
	arm.fracture()
	H.adjustBruteLoss(15)
	M.set_patient(H)
	M.patient_scanned = TRUE
	M.st_triage()

	TEST_ASSERT_EQUAL(length(D.surgery_orders), 1, "medic queued surgical referral")
	var/datum/npc_surgery_order/order = D.surgery_orders[1]
	TEST_ASSERT_EQUAL(order.patient, H, "referral targets patient")
	TEST_ASSERT_EQUAL(order.op_id, NPC_SURG_OP_TRAUMA, "referral is trauma repair")
	TEST_ASSERT_EQUAL(order.zone, LIMB_LEFT_ARM, "referral targets fractured arm")
	TEST_ASSERT_EQUAL(order.auto_sedate, TRUE, "referral inherits auto-sedate toggle")
	TEST_ASSERT_EQUAL(M.patient, null, "medic released patient for surgeon")
	TEST_ASSERT_EQUAL(M.state, MED_STATE_STANDBY, "medic stepped back to standby")
	TEST_ASSERT_EQUAL(npc_med_find_patient(T.z, M.brain, null, null, null), null, "medic skips queued surgery patient during triage")

	// Surgeon claims referral, sedates in sleeper, repairs fracture, and wakes medic deferral.
	for(var/i = 1 to 120)
		S.next_patient_scan = 0
		S.retry_time = 0
		S.body.attack_delayer.next_allowed = 0
		if(SL.occupant == H)
			SL.sedativeblock = FALSE
			if(H.reagents && H.reagents.get_reagent_amount(STOXIN2) >= NPC_SURG_SEDATE_MIN_AMOUNT && H.sleeping < NPC_SURG_SEDATE_READY_SLEEP)
				H.reagents.metabolize(H)
		S.work()
		if(order.status == NPC_SURG_ORDER_DONE || order.status == NPC_SURG_ORDER_FAILED)
			break
	TEST_ASSERT_EQUAL(order.status, NPC_SURG_ORDER_DONE, "surgeon completed referred surgery")
	TEST_ASSERT_EQUAL((arm.status & ORGAN_BROKEN) ? TRUE : FALSE, FALSE, "fracture repaired by surgeon")
	TEST_ASSERT_EQUAL(arm.open, 0, "incision closed cleanly")
	TEST_ASSERT(!(H in M.deferred), "surgeon cleared medic deferral after surgery")
	TEST_ASSERT_EQUAL(M.next_patient_scan, 0, "surgeon triggered immediate medic post-op scan")

	// With handoff disabled, medic keeps its fallback behavior (does not queue a new order).
	D.surgery_orders = list()
	D.med_surgeon_handoff = FALSE
	arm.fracture()
	M.set_patient(H)
	M.patient_scanned = TRUE
	M.st_triage()
	TEST_ASSERT_EQUAL(length(D.surgery_orders), 0, "handoff disabled prevents auto-referral")

	D.med_surgeon_handoff = old_handoff
	D.med_referral_auto_sedate = old_auto_sedate
	D.surgery_orders = list()
	qdel(H)
	qdel(cmo)
	qdel(sc)
	qdel(mgr)
	qdel(SL)
	qdel(OT)
	SSnpc_units.units -= list(S.brain, M.brain)
	qdel(M.body)
	qdel(S.body)
	qdel(dock)
	npc_test_restore(ward_rec, ward)
	npc_test_clear(T, NPC_TEST_SURG_CLEAR)

#undef NPC_TEST_SURG_CLEAR
#undef NPC_TEST_SURG_MAX_STEPS
#undef NPC_TEST_SURG_OP_OFFSET
