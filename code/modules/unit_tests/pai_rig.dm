// The rigsuit integrated intelligence (pAI) module: insertion gating, the verb
// holder in the slotted pAI's contents, the verb bodies, suit movement gating,
// access while slotted and the teardown exits.
//
// No module damage gate is tested: rig modules have no damage states on this
// branch yet (that is step 6c).
//
// A headless test has no /client, so the insert path's client check is seam-only:
// the test pAI overrides pai_has_client() to TRUE and the production branch
// (pai_has_client() == !!client returning FALSE) is not executed by this suite.
// to_chat cannot be intercepted on a clientless mob, so the module routes every
// line it sends through tell_mob(), which the spy module below records.

/mob/living/silicon/pai/pai_rig_test
	var/emp_hits = 0
	///Times paiInterface() was called (the uninstall loop refreshes the progress screen through it).
	var/pai_interface_calls = 0
	///Highest uninstallprogress seen while paiInterface() was called: proves the uninstall loop ran.
	var/max_uninstall_progress = 0

/mob/living/silicon/pai/pai_rig_test/paiInterface()
	pai_interface_calls++
	if(uninstallprogress > max_uninstall_progress)
		max_uninstall_progress = uninstallprogress

/mob/living/silicon/pai/pai_rig_test/pai_has_client()
	return TRUE

/mob/living/silicon/pai/pai_rig_test/emp_act(severity)
	emp_hits++
	return ..()

/obj/item/rig_module/ai_container/pai_rig_spy
	///Every tell_mob() call: list(list(target, text)).
	var/list/spoken = list()

/obj/item/rig_module/ai_container/pai_rig_spy/tell_mob(var/mob/target, var/text)
	spoken += list(list(target, text))
	return ..()

/datum/unit_test/pai_rig
	abstract_type = /datum/unit_test/pai_rig

/datum/unit_test/pai_rig/proc/make_pai(turf/where, hardsuit = TRUE, neural = FALSE)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, where)
	var/mob/living/silicon/pai/pai = allocate(/mob/living/silicon/pai/pai_rig_test, card)
	card.setPersonality(pai)
	pai.software += SOFT_RT //No EMP death roll, so the EMP pins are deterministic
	if(hardsuit)
		pai.software += SOFT_HC
	if(neural)
		pai.software += SOFT_NL
	return pai

/datum/unit_test/pai_rig/proc/implant_neural_link(var/mob/living/carbon/human/wearer)
	var/obj/item/weapon/implant/rig_neural_link/I = allocate(/obj/item/weapon/implant/rig_neural_link)
	if(!I.insert(wearer, "chest", null))
		TEST_FAIL("The neural link implant could not be inserted into the test human.")
		return FALSE
	return TRUE

/datum/unit_test/pai_rig/proc/make_suit()
	return allocate(/obj/item/clothing/suit/space/rig)

/datum/unit_test/pai_rig/proc/make_module()
	return allocate(/obj/item/rig_module/ai_container/pai_rig_spy)

/datum/unit_test/pai_rig/proc/make_user()
	return allocate(/mob/living/carbon/human)

// Inserts the card through the module's try_insert_pai(), the path the suit's
// attackby() uses, with the card in the inserter's hand.
/datum/unit_test/pai_rig/proc/insert_pai(obj/item/rig_module/ai_container/module, mob/living/silicon/pai/pai, mob/user)
	var/obj/item/device/paicard/card = pai.card
	user.put_in_hands(card)
	var/handled = module.try_insert_pai(card, user)
	return handled && module.integratedpai == card

// A suit with the module installed, the pAI slotted and the suit worn by a
// test human. The human is left conscious.
/datum/unit_test/pai_rig/proc/make_worn_rig(var/mob/living/carbon/human/wearer, var/mob/user, neural = TRUE, implant = TRUE)
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/ai_container/module = make_module()
	if(!wearer)
		wearer = make_user()
	if(!user)
		user = make_user()
	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "The ai_container could not be installed on a fresh suit.")
	var/mob/living/silicon/pai/pai = make_pai(null, TRUE, neural)
	if(implant)
		implant_neural_link(wearer)
	wearer.equip_to_slot_or_del(suit, slot_wear_suit)
	TEST_ASSERT_EQUAL(suit.wearer, wearer, "The suit is not worn by the test human after equipping it.")
	TEST_ASSERT(insert_pai(module, pai, user), "The pAI card was not slotted into an installed ai_container.")
	return list("suit" = suit, "module" = module, "pai" = pai, "wearer" = wearer)

/datum/unit_test/pai_rig/proc/verb_paths()
	return list(
		/obj/item/rig_module/ai_container/ai_verbs/verb/toggle_seals,
		/obj/item/rig_module/ai_container/ai_verbs/verb/toggle_module,
		/obj/item/rig_module/ai_container/ai_verbs/verb/force_rest,
		/obj/item/rig_module/ai_container/ai_verbs/verb/release_control,
		/obj/item/rig_module/ai_container/ai_verbs/verb/check_charge
	)

/datum/unit_test/pai_rig/insert_refuses_empty_card_and_dead_pai/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/ai_container/module = make_module()
	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "The ai_container could not be installed.")
	var/mob/living/carbon/human/user = make_user()

	var/obj/item/device/paicard/empty_card = allocate(/obj/item/device/paicard)
	user.put_in_hands(empty_card)
	TEST_ASSERT_NULL(empty_card.pai, "A fresh pAI card already holds a pAI.")
	TEST_ASSERT_EQUAL(module.can_insert_pai(empty_card, user), FALSE, "An empty card was accepted.")
	module.try_insert_pai(empty_card, user)
	TEST_ASSERT_NULL(module.integratedpai, "An empty card was slotted anyway.")

	var/mob/living/silicon/pai/pai = make_pai()
	var/obj/item/device/paicard/card = pai.card
	pai.stat = DEAD
	TEST_ASSERT_EQUAL(module.can_insert_pai(card, user), FALSE, "A dead pAI was accepted.")
	user.put_in_hands(card)
	module.try_insert_pai(card, user)
	TEST_ASSERT_NULL(module.integratedpai, "A dead pAI's card was slotted anyway.")
	pai.stat = CONSCIOUS
	TEST_ASSERT_EQUAL(module.can_insert_pai(card, user), TRUE, "A live, connected pAI was refused.")

/datum/unit_test/pai_rig/suit_attackby_slots_the_card_into_the_module/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/ai_container/module = make_module()
	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "The ai_container could not be installed.")
	var/mob/living/silicon/pai/pai = make_pai()
	var/mob/living/carbon/human/user = make_user()

	user.put_in_hands(pai.card)
	suit.attackby(pai.card, user)
	TEST_ASSERT_EQUAL(module.integratedpai, pai.card, "Using the pAI card on the suit did not slot it.")
	TEST_ASSERT_EQUAL(pai.card.loc, module, "The slotted card is not inside the ai_container.")
	TEST_ASSERT_EQUAL(module.holds_controller(pai), TRUE, "The slotted pAI is not the module's controller.")

/datum/unit_test/pai_rig/verbs_are_granted_while_slotted_and_removed_on_eject/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/ai_container/module = make_module()
	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "The ai_container could not be installed.")
	var/mob/living/silicon/pai/pai = make_pai()
	var/mob/living/carbon/human/user = make_user()

	for(var/verb_path in verb_paths())
		TEST_ASSERT(!(verb_path in pai.verbs), "[verb_path] is on a free pAI's verb list.")

	TEST_ASSERT(insert_pai(module, pai, user), "The pAI card was not slotted.")
	for(var/verb_path in verb_paths())
		TEST_ASSERT(verb_path in pai.verbs, "[verb_path] was not granted to the slotted pAI.")
	var/obj/item/rig_module/ai_container/ai_verbs/holder = module.verb_holder
	TEST_ASSERT_NOTNULL(holder, "No verb holder was created.")
	TEST_ASSERT_EQUAL(holder.loc, pai, "The verb holder is not in the slotted pAI's contents.")

	TEST_ASSERT_EQUAL(suit.uninstall_module(module, null), TRUE, "The module was not uninstalled.")
	for(var/verb_path in verb_paths())
		TEST_ASSERT(!(verb_path in pai.verbs), "[verb_path] stayed on the pAI's verb list after uninstalling.")
	TEST_ASSERT(QDELETED(holder), "The verb holder was not deleted with the link.")

/datum/unit_test/pai_rig/check_charge_reports_the_suit_cell/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]

	suit.cell.charge = suit.cell.maxcharge / 2
	TEST_ASSERT_EQUAL(module.cell_charge_text(), "[suit.cell.maxcharge / 2] / [suit.cell.maxcharge] (50%)", "The cell charge text is not the current/max/percent readout.")
	TEST_ASSERT_EQUAL(module.ai_check_charge(pai), TRUE, "The Check charge verb action refused the slotted pAI.")

	qdel(suit.cell)
	suit.cell = null
	TEST_ASSERT_EQUAL(module.cell_charge_text(), "no power cell", "A suit with no cell does not say so.")

/datum/unit_test/pai_rig/toggle_module_verb_uses_the_radial_toggle_proc/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/mob/living/carbon/human/stranger = make_user()

	var/obj/item/rig_module/speed_boost/speed = allocate(/obj/item/rig_module/speed_boost)
	TEST_ASSERT_EQUAL(suit.install_module(speed, null), TRUE, "The speed module could not be installed.")
	suit.activated = TRUE

	var/list/choices = module.ai_toggle_choices()
	TEST_ASSERT(choices.len > 0, "The AI's toggle list offers no switchable module.")
	TEST_ASSERT(suit.activated, "The suit is not active for the toggle test.")

	// A human who is not the wearer cannot toggle; the slotted pAI can.
	suit.toggle_module(speed, stranger)
	TEST_ASSERT_EQUAL(speed.activated, FALSE, "A stranger toggled a module.")

	TEST_ASSERT_EQUAL(module.ai_toggle_module(speed, pai), TRUE, "The AI's toggle was refused.")
	TEST_ASSERT_EQUAL(speed.activated, TRUE, "The AI's toggle did not activate the speed module.")
	TEST_ASSERT_EQUAL(speed.manual_disabled, FALSE, "Activating left the module manually disabled.")

	TEST_ASSERT_EQUAL(module.ai_toggle_module(speed, pai), TRUE, "The AI's second toggle was refused.")
	TEST_ASSERT_EQUAL(speed.activated, FALSE, "The AI's second toggle did not deactivate the speed module.")
	TEST_ASSERT_EQUAL(speed.manual_disabled, TRUE, "Deactivating did not remember the manual disable.")

	// The wearer's own radial path still works on the same module.
	suit.toggle_module(speed, rig["wearer"])
	TEST_ASSERT_EQUAL(speed.activated, TRUE, "The wearer could not toggle the module back on.")

/datum/unit_test/pai_rig/movement_blocked_for_conscious_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/turf/before = get_turf(wearer)

	wearer.stat = CONSCIOUS
	TEST_ASSERT_EQUAL(suit.ai_override_enabled, FALSE, "The AI override should start off.")
	TEST_ASSERT_EQUAL(module.pAImove(pai, EAST), FALSE, "A conscious wearer was moved without the override.")
	TEST_ASSERT_EQUAL(get_turf(wearer), before, "The conscious wearer changed turf.")
	TEST_ASSERT_EQUAL(suit.cell.charge, suit.cell.maxcharge, "A refused move still drew cell charge.")

/datum/unit_test/pai_rig/movement_allowed_for_unconscious_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/turf/before = get_turf(wearer)

	wearer.stat = UNCONSCIOUS
	var/charge_before = suit.cell.charge
	TEST_ASSERT_EQUAL(module.pAImove(pai, EAST), TRUE, "An unconscious wearer was not moved by the slotted pAI.")
	TEST_ASSERT_EQUAL(get_turf(wearer), get_step(before, EAST), "The wearer did not step east.")
	TEST_ASSERT_EQUAL(suit.cell.charge, charge_before - RIG_AI_MOVE_POWER, "The AI move did not draw RIG_AI_MOVE_POWER from the cell.")
	TEST_ASSERT_EQUAL(module.getpAIMovementDelay(), RIG_AI_MOVE_DELAY, "The module's pAI movement delay is not RIG_AI_MOVE_DELAY.")

	var/turf/after = get_turf(wearer)
	// Both the framework delayer and the suit's own cooldown refuse an immediate second step.
	TEST_ASSERT_EQUAL(module.pAImove(pai, EAST), FALSE, "A second step was allowed immediately.")
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), FALSE, "The suit's own move cooldown did not refuse an immediate step.")
	TEST_ASSERT_EQUAL(get_turf(wearer), after, "The wearer moved during the cooldown.")

/datum/unit_test/pai_rig/movement_blocked_for_dead_wearer_without_override/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/turf/before = get_turf(wearer)

	wearer.stat = DEAD
	TEST_ASSERT_EQUAL(module.pAImove(pai, EAST), FALSE, "A dead wearer was moved without the override.")
	TEST_ASSERT_EQUAL(get_turf(wearer), before, "The dead wearer changed turf.")

/datum/unit_test/pai_rig/movement_allowed_with_override_for_dead_and_conscious_wearers/start()
	var/list/rig = make_worn_rig()
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]

	suit.ai_override_enabled = TRUE

	wearer.stat = DEAD
	var/turf/before = get_turf(wearer)
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), TRUE, "A dead wearer was not moved with the override on.")
	TEST_ASSERT_EQUAL(get_turf(wearer), get_step(before, EAST), "The dead wearer did not step east.")

	suit.wearer_move_delay = 0
	wearer.stat = CONSCIOUS
	before = get_turf(wearer)
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), TRUE, "A conscious wearer was not moved with the override on.")
	TEST_ASSERT_EQUAL(get_turf(wearer), get_step(before, EAST), "The conscious wearer did not step east.")

/datum/unit_test/pai_rig/force_rest_works_on_an_unconscious_wearer/start()
	var/list/rig = make_worn_rig()
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]

	wearer.stat = CONSCIOUS
	TEST_ASSERT_EQUAL(suit.force_rest(pai), FALSE, "The conscious wearer was forced to rest without the override.")
	TEST_ASSERT_EQUAL(wearer.resting, FALSE, "A refused force_rest still rested the wearer.")

	wearer.stat = UNCONSCIOUS
	TEST_ASSERT_EQUAL(suit.force_rest(pai), TRUE, "The unconscious wearer was not forced to rest.")
	TEST_ASSERT_EQUAL(wearer.resting, TRUE, "The wearer is not resting after force_rest.")

/datum/unit_test/pai_rig/release_control_clears_the_override_only_for_a_conscious_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]

	TEST_ASSERT_EQUAL(module.ai_release_control(pai), FALSE, "Releasing control worked with no override on.")
	TEST_ASSERT_EQUAL(suit.ai_override_enabled, FALSE, "Releasing control turned the override on.")

	suit.ai_override_enabled = TRUE
	wearer.stat = UNCONSCIOUS
	TEST_ASSERT_EQUAL(module.ai_release_control(pai), FALSE, "An unconscious wearer's override was released.")
	TEST_ASSERT_EQUAL(suit.ai_override_enabled, TRUE, "The unconscious wearer's override did not stay on.")

	wearer.stat = CONSCIOUS
	TEST_ASSERT_EQUAL(module.ai_release_control(pai), TRUE, "A conscious wearer could not release the override.")
	TEST_ASSERT_EQUAL(suit.ai_override_enabled, FALSE, "The conscious wearer's override was not cleared.")

/datum/unit_test/pai_rig/uninstall_and_destroy_eject_the_card_alive/start()
	// Uninstall path.
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/obj/item/device/paicard/card = pai.card

	TEST_ASSERT_EQUAL(suit.uninstall_module(module, null), TRUE, "The ai_container was not uninstalled.")
	TEST_ASSERT_NULL(module.integratedpai, "The uninstalled module still holds the card.")
	TEST_ASSERT(isturf(card.loc), "The uninstalled card was not put on a turf.")
	TEST_ASSERT_EQUAL(card.pai, pai, "The ejected card lost its pAI.")
	TEST_ASSERT(pai.stat != DEAD, "Uninstalling the module killed the pAI.")

	// Destroy path.
	rig = make_worn_rig()
	module = rig["module"]
	pai = rig["pai"]
	card = pai.card
	qdel(module)
	TEST_ASSERT_NULL(module.integratedpai, "The destroyed module still holds the card.")
	TEST_ASSERT(isturf(card.loc), "The card was not put on a turf when the module was destroyed.")
	TEST_ASSERT_EQUAL(card.pai, pai, "The card lost its pAI when the module was destroyed.")
	TEST_ASSERT(pai.stat != DEAD, "Destroying the module killed the pAI.")

/datum/unit_test/pai_rig/emp_reaches_the_slotted_pai/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai_rig_test/pai = rig["pai"]

	TEST_ASSERT_NULL(pai.silence_time, "A fresh pAI is already silenced.")
	var/expected_silence = world.time + 15 SECONDS //Redundant Threading's window, no death roll
	module.emp_act(1)
	TEST_ASSERT_EQUAL(pai.emp_hits, 1, "The EMP reached the slotted pAI [pai.emp_hits] times.")
	TEST_ASSERT_EQUAL(pai.silence_time, expected_silence, "The slotted pAI's silence window is not the 15 seconds Redundant Threading gives.")

/datum/unit_test/pai_rig/access_is_neutered_while_slotted/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/ai_container/module = make_module()
	var/mob/living/silicon/pai/pai = make_pai()
	var/mob/living/carbon/human/user = make_user()

	TEST_ASSERT_EQUAL(pai.hasFullAccess(), TRUE, "A free pAI lost its silicon all-access.")
	var/list/access_before = pai.GetAccess()
	TEST_ASSERT_EQUAL(access_before.len, get_all_accesses().len, "A free pAI does not report the silicon access list.")

	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "The ai_container could not be installed.")
	TEST_ASSERT(insert_pai(module, pai, user), "The pAI card was not slotted.")
	TEST_ASSERT_EQUAL(pai.hasFullAccess(), FALSE, "A slotted pAI kept all access.")
	TEST_ASSERT_EQUAL(pai.GetAccess().len, 0, "A slotted pAI kept its access list.")

	TEST_ASSERT_EQUAL(suit.uninstall_module(module, null), TRUE, "The module was not uninstalled.")
	TEST_ASSERT_EQUAL(pai.hasFullAccess(), TRUE, "The ejected pAI did not get its access back.")
	TEST_ASSERT_EQUAL(pai.GetAccess().len, access_before.len, "The ejected pAI did not get its access list back.")

/datum/unit_test/pai_rig/sundowner_starts_with_the_ai_module/start()
	var/obj/item/clothing/suit/space/rig/sundowner/suit = allocate(/obj/item/clothing/suit/space/rig/sundowner)

	TEST_ASSERT_EQUAL(suit.can_take_pai, FALSE, "The sundowner suit still takes a pAI card directly.")
	TEST_ASSERT_EQUAL(suit.modules.len, 1, "The sundowner did not start with exactly its ai_container.")
	TEST_ASSERT(istype(suit.modules[1], /obj/item/rig_module/ai_container), "The sundowner's starting module is not the ai_container.")
	TEST_ASSERT_EQUAL(suit.get_complexity_used(), RIG_MODULE_COST_MAJOR, "The sundowner's ai_container does not cost RIG_MODULE_COST_MAJOR.")
	TEST_ASSERT(suit.complexity_max >= RIG_MODULE_COST_MAJOR, "The sundowner's capacity does not fit its ai_container.")

// B1: the verb holder must never outlive the slot, and a stale holder must not
// let a pAI that is no longer slotted drive the suit.

/datum/unit_test/pai_rig/proc/call_verb(var/obj/item/rig_module/ai_container/ai_verbs/verb_src, var/verb_path, var/mob/as_usr)
	usr = as_usr
	call(verb_src, verb_path)()
	usr = null

/datum/unit_test/pai_rig/proc/make_verb_src()
	return allocate(/obj/item/rig_module/ai_container/ai_verbs)

/datum/unit_test/pai_rig/framework_remove_pai_revokes_the_holder_and_verbs/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/device/paicard/card = pai.card
	var/obj/item/rig_module/ai_container/ai_verbs/holder = module.verb_holder
	TEST_ASSERT_NOTNULL(holder, "The slotted pAI has no verb holder.")

	usr = wearer
	call(module, /atom/movable/proc/remove_pai)()
	usr = null

	TEST_ASSERT_NULL(module.integratedpai, "The framework Remove pAI did not clear the slot.")
	TEST_ASSERT_EQUAL(card.loc, wearer, "The framework Remove pAI did not hand the card to the remover.")
	TEST_ASSERT(QDELETED(holder), "The framework Remove pAI left the verb holder alive.")
	TEST_ASSERT_NULL(locate(/obj/item/rig_module/ai_container/ai_verbs) in pai, "The framework Remove pAI left the verb holder in the pAI's contents.")
	TEST_ASSERT(!(/obj/item/rig_module/ai_container/ai_verbs/verb/toggle_seals in pai.verbs), "The toggle-seals verb stayed on the pAI after the framework Remove pAI.")
	TEST_ASSERT(!(/obj/item/rig_module/ai_container/ai_verbs/verb/check_charge in pai.verbs), "The check-charge verb stayed on the pAI after the framework Remove pAI.")

/datum/unit_test/pai_rig/toggle_seals_verb_requires_the_live_controller/start()
	var/list/rig = make_worn_rig()
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/obj/item/rig_module/ai_container/ai_verbs/verb_src = make_verb_src()
	suit.activated = TRUE //toggle_suit() deactivates the suit if the verb reaches it

	// The card is moved out without an eject, leaving the old host stale and the holder behind.
	pai.teleport_to(get_test_centre())
	TEST_ASSERT_NOTNULL(locate(/obj/item/rig_module/ai_container/ai_verbs) in pai, "The stale verb holder is missing; this pin needs it present.")
	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/toggle_seals, pai)
	TEST_ASSERT_EQUAL(suit.activated, TRUE, "A pAI that is no longer slotted toggled the worn suit's seals.")

/datum/unit_test/pai_rig/reinsert_into_another_rig_leaves_one_holder/start()
	var/list/rig = make_worn_rig()
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/user = make_user()

	pai.teleport_to(get_test_centre())
	TEST_ASSERT_NOTNULL(locate(/obj/item/rig_module/ai_container/ai_verbs) in pai, "The stale holder is missing before the reinsert.")

	var/obj/item/clothing/suit/space/rig/suit2 = make_suit()
	var/obj/item/rig_module/ai_container/module2 = make_module()
	TEST_ASSERT_EQUAL(suit2.install_module(module2, null), TRUE, "The second ai_container could not be installed.")
	TEST_ASSERT(insert_pai(module2, pai, user), "The pAI could not be reinserted into the second rig.")

	var/holders = 0
	for(var/obj/item/rig_module/ai_container/ai_verbs/V in pai)
		holders++
	TEST_ASSERT_EQUAL(holders, 1, "The pAI carries [holders] verb holders after reinserting into a second rig.")
	TEST_ASSERT_EQUAL(module2.verb_holder.loc, pai, "The second rig's verb holder is not in the pAI.")

// B2 + I1: the pAI-driven step mirrors the wearer's own movement gates and only
// pays for a step that happened.

/datum/unit_test/pai_rig/movement_refused_when_the_wearer_is_held_or_pinned/start()
	var/list/rig = make_worn_rig()
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	wearer.stat = UNCONSCIOUS
	var/turf/before = get_turf(wearer)
	var/charge_before = suit.cell.charge

	wearer.grabbed_by += suit
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), FALSE, "A grabbed wearer was walked by the pAI.")
	TEST_ASSERT_EQUAL(get_turf(wearer), before, "The grabbed wearer changed turf.")
	TEST_ASSERT_EQUAL(suit.cell.charge, charge_before, "A refused grabbed step charged the cell.")
	TEST_ASSERT_EQUAL(suit.wearer_move_delay, 0, "A refused grabbed step used the cooldown.")
	wearer.grabbed_by -= suit

	wearer.pinned += suit
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), FALSE, "A pinned wearer was walked by the pAI.")
	TEST_ASSERT_EQUAL(get_turf(wearer), before, "The pinned wearer changed turf.")
	TEST_ASSERT_EQUAL(suit.cell.charge, charge_before, "A refused pinned step charged the cell.")
	TEST_ASSERT_EQUAL(suit.wearer_move_delay, 0, "A refused pinned step used the cooldown.")
	wearer.pinned -= suit

	wearer.locked_to = suit
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), FALSE, "A locked wearer was walked by the pAI.")
	TEST_ASSERT_EQUAL(get_turf(wearer), before, "The locked wearer changed turf.")
	TEST_ASSERT_EQUAL(suit.cell.charge, charge_before, "A refused locked step charged the cell.")
	TEST_ASSERT_EQUAL(suit.wearer_move_delay, 0, "A refused locked step used the cooldown.")
	wearer.locked_to = null

/datum/unit_test/pai_rig/movement_refused_without_gravity_and_no_spacemove/start()
	var/list/rig = make_worn_rig()
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	wearer.stat = UNCONSCIOUS
	var/turf/before = get_turf(wearer)
	var/area/test_area = before.loc
	var/old_gravity = test_area.gravity
	var/charge_before = suit.cell.charge

	test_area.gravity = 0
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), FALSE, "A wearer floating in no gravity without spacemove support was walked by the pAI.")
	TEST_ASSERT_EQUAL(get_turf(wearer), before, "The floating wearer changed turf.")
	TEST_ASSERT_EQUAL(suit.cell.charge, charge_before, "A refused no-gravity step charged the cell.")
	TEST_ASSERT_EQUAL(suit.wearer_move_delay, 0, "A refused no-gravity step used the cooldown.")
	test_area.gravity = old_gravity

	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), TRUE, "A wearer on a gravity floor was not moved by the pAI.")

/datum/unit_test/pai_rig/failed_step_costs_no_charge_and_no_cooldown/start()
	var/list/rig = make_worn_rig()
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	wearer.stat = UNCONSCIOUS
	var/turf/before = get_turf(wearer)
	var/turf/east = get_step(before, EAST)
	var/original_type = east.type
	var/charge_before = suit.cell.charge

	east.ChangeTurf(/turf/simulated/wall)
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), FALSE, "A step into a wall reported success.")
	TEST_ASSERT_EQUAL(get_turf(wearer), before, "The wearer moved into the wall.")
	TEST_ASSERT_EQUAL(suit.cell.charge, charge_before, "A failed step still charged the cell.")
	TEST_ASSERT_EQUAL(suit.wearer_move_delay, 0, "A failed step still used the cooldown.")

	east.ChangeTurf(original_type)
	suit.cell.charge = RIG_AI_MOVE_POWER - 1
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), FALSE, "A step was taken with less than RIG_AI_MOVE_POWER in the cell.")
	TEST_ASSERT_EQUAL(get_turf(wearer), before, "The wearer moved without enough cell charge.")
	TEST_ASSERT_EQUAL(suit.cell.charge, RIG_AI_MOVE_POWER - 1, "A refused low-charge step changed the cell.")
	TEST_ASSERT_EQUAL(suit.wearer_move_delay, 0, "A refused low-charge step used the cooldown.")

// I2 / N6: the pAI is a helper as much as a pilot, so seals and module toggles
// stay usable on a conscious wearer, but the wearer is told about each one.
// N2: ai_toggle_module() only reports success when the module actually toggled.

/datum/unit_test/pai_rig/pai_initiated_toggles_notify_the_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/pai_rig_spy/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/obj/item/rig_module/speed_boost/speed = allocate(/obj/item/rig_module/speed_boost)
	TEST_ASSERT_EQUAL(suit.install_module(speed, null), TRUE, "The speed module could not be installed.")
	suit.activated = TRUE

	module.spoken.Cut()
	TEST_ASSERT_EQUAL(module.ai_toggle_module(speed, pai), TRUE, "The AI module toggle failed.")
	TEST_ASSERT_EQUAL(module.spoken.len, 1, "A module toggle by the pAI did not send exactly one wearer line.")
	TEST_ASSERT_EQUAL(module.spoken[1][1], wearer, "The module toggle notification did not go to the wearer.")
	TEST_ASSERT(findtext(module.spoken[1][2], "was toggled by the integrated pAI") > 0, "The module toggle notification has the wrong text.")

	module.spoken.Cut()
	call_verb(make_verb_src(), /obj/item/rig_module/ai_container/ai_verbs/verb/toggle_seals, pai)
	TEST_ASSERT_EQUAL(suit.activated, FALSE, "The Toggle seals verb did not toggle the suit.")
	TEST_ASSERT_EQUAL(module.spoken.len, 1, "A seal toggle by the pAI did not send exactly one wearer line.")
	TEST_ASSERT_EQUAL(module.spoken[1][1], wearer, "The seal notification did not go to the wearer.")
	TEST_ASSERT(findtext(module.spoken[1][2], "seals were toggled by the integrated pAI") > 0, "The seal notification has the wrong text.")

/datum/unit_test/pai_rig/ai_toggle_module_reports_when_the_rig_refuses/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/pai_rig_spy/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/obj/item/rig_module/speed_boost/speed = allocate(/obj/item/rig_module/speed_boost)
	TEST_ASSERT_EQUAL(suit.install_module(speed, null), TRUE, "The speed module could not be installed.")
	suit.activated = FALSE //toggle_module refuses on an inactive suit
	module.spoken.Cut()

	TEST_ASSERT_EQUAL(module.ai_toggle_module(speed, pai), FALSE, "ai_toggle_module reported success while the suit was inactive.")
	TEST_ASSERT_EQUAL(speed.activated, FALSE, "The module activated on an inactive suit.")
	TEST_ASSERT_EQUAL(module.spoken.len, 0, "A refused toggle still notified the wearer.")

// I3: an active EMP shield protects the slotted pAI no matter the install order.

/datum/unit_test/pai_rig/emp_shield_keeps_the_pai_protected_regardless_of_install_order/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/ai_container/module = make_module()
	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "The ai_container could not be installed.")
	var/obj/item/rig_module/emp_shield/shield = allocate(/obj/item/rig_module/emp_shield)
	TEST_ASSERT_EQUAL(suit.install_module(shield, null), TRUE, "The EMP shield could not be installed after the ai_container.")
	var/mob/living/silicon/pai/pai_rig_test/pai = make_pai()
	var/mob/living/carbon/human/user = make_user()
	TEST_ASSERT(insert_pai(module, pai, user), "The pAI card was not slotted.")
	TEST_ASSERT_EQUAL(suit.modules[1], module, "The ai_container is not first in the suit's module order; this pin needs it first.")

	shield.activated = TRUE
	module.emp_act(1)
	TEST_ASSERT_EQUAL(pai.emp_hits, 0, "The EMP reached the pAI through an active EMP shield.")
	TEST_ASSERT_NULL(pai.silence_time, "An active EMP shield did not protect the slotted pAI.")

	shield.activated = FALSE
	module.emp_act(1)
	TEST_ASSERT_EQUAL(pai.emp_hits, 1, "The EMP was not forwarded with the shield inactive.")
	TEST_ASSERT_NOTNULL(pai.silence_time, "The slotted pAI was not silenced with the shield inactive.")

// I4: a slotted pAI that dies frees the slot instead of wedging it.

/datum/unit_test/pai_rig/pai_death_frees_the_slot_and_revokes_the_holder/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/obj/item/device/paicard/card = pai.card
	var/obj/item/rig_module/ai_container/ai_verbs/holder = module.verb_holder
	TEST_ASSERT_NOTNULL(holder, "The slotted pAI has no verb holder.")

	pai.death()
	TEST_ASSERT(QDELETED(pai), "The pAI death did not delete the pAI.")
	TEST_ASSERT_NULL(module.integratedpai, "The slotted pAI's death left the slot wedged.")
	TEST_ASSERT(QDELETED(holder), "The slotted pAI's death left the verb holder alive.")
	TEST_ASSERT_EQUAL(card.loc, module, "The dead pAI's card did not stay in the module.")
	TEST_ASSERT_NULL(card.pai, "The dead pAI's card still points at the pAI.")

	var/mob/living/carbon/human/user = make_user()
	var/mob/living/silicon/pai/replacement = make_pai()
	TEST_ASSERT(insert_pai(module, replacement, user), "A new pAI could not be slotted after the previous one died.")
	TEST_ASSERT_EQUAL(module.holds_controller(replacement), TRUE, "The replacement pAI is not the controller.")

// I5 / N4: the module's declared slots and its install gate are honest.

/datum/unit_test/pai_rig/accepts_item_is_the_paicard_only/start()
	var/obj/item/rig_module/ai_container/module = make_module()
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard)
	var/obj/item/device/aicard/ai_card = allocate(/obj/item/device/aicard)
	var/obj/item/device/mmi/brain = allocate(/obj/item/device/mmi)
	TEST_ASSERT_EQUAL(module.accepts_item(card), TRUE, "The module does not accept a pAI card.")
	TEST_ASSERT_EQUAL(module.accepts_item(ai_card), FALSE, "The module claims to accept an AI card it does not wire up.")
	TEST_ASSERT_EQUAL(module.accepts_item(brain), FALSE, "The module claims to accept an MMI it does not wire up.")
	TEST_ASSERT_EQUAL(module.accepts_item(null), FALSE, "The module accepts null.")

/datum/unit_test/pai_rig/insert_refused_when_the_module_is_not_installed/start()
	var/obj/item/rig_module/ai_container/module = make_module()
	var/mob/living/silicon/pai/pai = make_pai()
	var/mob/living/carbon/human/user = make_user()
	TEST_ASSERT_NULL(module.rig, "A fresh module already has a rig.")
	TEST_ASSERT_EQUAL(module.can_insert_pai(pai.card, user), FALSE, "A module that is not installed accepted a pAI.")
	user.put_in_hands(pai.card)
	module.try_insert_pai(pai.card, user)
	TEST_ASSERT_NULL(module.integratedpai, "A card was slotted into a module that is not installed.")
	TEST_ASSERT_NULL(pai.get_rig_ai_container(), "An uninstalled module still neutered the pAI's access.")

// I6: the verb bodies themselves, driven with usr set to the pAI.

/datum/unit_test/pai_rig/check_charge_verb_body_sends_the_charge_to_the_slotted_pai/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/pai_rig_spy/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/obj/item/rig_module/ai_container/ai_verbs/verb_src = make_verb_src()
	suit.cell.charge = 2500

	module.spoken.Cut()
	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/check_charge, pai)
	TEST_ASSERT_EQUAL(module.spoken.len, 1, "The Check charge verb did not send exactly one line.")
	TEST_ASSERT_EQUAL(module.spoken[1][1], pai, "The charge line did not go to the slotted pAI.")
	TEST_ASSERT(findtext(module.spoken[1][2], "2500 / 10000 (25%)") > 0, "The charge line does not carry the current/max/percent text.")

	var/mob/living/silicon/pai/stranger = make_pai()
	module.spoken.Cut()
	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/check_charge, stranger)
	TEST_ASSERT_EQUAL(module.spoken.len, 0, "An unslotted pAI got a charge readout.")
	TEST_ASSERT_EQUAL(wearer.stat, CONSCIOUS, "The wearer was disturbed by the Check charge verb.")

/datum/unit_test/pai_rig/toggle_seals_verb_body_toggles_the_seals_and_tells_the_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/pai_rig_spy/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/obj/item/rig_module/ai_container/ai_verbs/verb_src = make_verb_src()
	suit.activated = TRUE

	module.spoken.Cut()
	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/toggle_seals, pai)
	TEST_ASSERT_EQUAL(suit.activated, FALSE, "The slotted pAI's Toggle seals verb did not unseal the suit.")
	TEST_ASSERT_EQUAL(module.spoken.len, 1, "The wearer was not told once about the pAI toggling the seals.")
	TEST_ASSERT_EQUAL(module.spoken[1][1], wearer, "The seal notification did not go to the wearer.")
	TEST_ASSERT(findtext(module.spoken[1][2], "seals were toggled by the integrated pAI") > 0, "The wearer's seal notification has the wrong text.")

/datum/unit_test/pai_rig/toggle_seals_verb_body_refuses_a_foreign_pai/start()
	var/list/rig = make_worn_rig()
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/obj/item/rig_module/ai_container/ai_verbs/verb_src = make_verb_src()
	var/mob/living/silicon/pai/stranger = make_pai()
	suit.activated = TRUE

	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/toggle_seals, stranger)
	TEST_ASSERT_EQUAL(suit.activated, TRUE, "A pAI that is not slotted toggled the worn suit's seals.")
	TEST_ASSERT_EQUAL(wearer.stat, CONSCIOUS, "The wearer was disturbed by a foreign pAI.")

/datum/unit_test/pai_rig/force_rest_verb_body_rests_an_unconscious_wearer_only_for_its_pai/start()
	var/list/rig = make_worn_rig()
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/rig_module/ai_container/ai_verbs/verb_src = make_verb_src()
	wearer.stat = UNCONSCIOUS

	var/mob/living/silicon/pai/stranger = make_pai()
	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/force_rest, stranger)
	TEST_ASSERT_EQUAL(wearer.resting, FALSE, "A pAI that is not slotted rested the wearer.")

	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/force_rest, pai)
	TEST_ASSERT_EQUAL(wearer.resting, TRUE, "The slotted pAI's Force rest verb did not rest the wearer.")

/datum/unit_test/pai_rig/release_control_verb_body_clears_the_override_only_for_the_slotted_pai/start()
	var/list/rig = make_worn_rig()
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/obj/item/rig_module/ai_container/ai_verbs/verb_src = make_verb_src()
	suit.ai_override_enabled = TRUE
	wearer.stat = CONSCIOUS

	var/mob/living/silicon/pai/stranger = make_pai()
	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/release_control, stranger)
	TEST_ASSERT_EQUAL(suit.ai_override_enabled, TRUE, "A pAI that is not slotted released the override.")

	wearer.stat = UNCONSCIOUS
	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/release_control, pai)
	TEST_ASSERT_EQUAL(suit.ai_override_enabled, TRUE, "The slotted pAI's Release control verb cleared the override of an unconscious wearer.")

	wearer.stat = CONSCIOUS
	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/release_control, pai)
	TEST_ASSERT_EQUAL(suit.ai_override_enabled, FALSE, "The slotted pAI's Release control verb did not clear the override of a conscious wearer.")

/datum/unit_test/pai_rig/toggle_module_verb_body_refuses_a_foreign_pai_and_says_when_nothing_is_switchable/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/pai_rig_spy/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/obj/item/rig_module/ai_container/ai_verbs/verb_src = make_verb_src()
	var/obj/item/rig_module/speed_boost/speed = allocate(/obj/item/rig_module/speed_boost)
	TEST_ASSERT_EQUAL(suit.install_module(speed, null), TRUE, "The speed module could not be installed.")
	suit.activated = TRUE

	module.spoken.Cut()
	var/mob/living/silicon/pai/stranger = make_pai()
	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/toggle_module, stranger)
	TEST_ASSERT_EQUAL(speed.activated, FALSE, "A pAI that is not slotted toggled a module.")
	TEST_ASSERT_EQUAL(module.spoken.len, 0, "A pAI that is not slotted got a response from Toggle module.")

	// A headless input() returns no choice, so the verb must leave the module alone.
	module.spoken.Cut()
	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/toggle_module, pai)
	TEST_ASSERT_EQUAL(speed.activated, FALSE, "The Toggle module verb toggled a module without a chosen entry.")

	// With nothing switchable the verb says so instead of prompting.
	TEST_ASSERT_EQUAL(suit.uninstall_module(speed, null), TRUE, "The speed module could not be uninstalled for the empty-list pin.")
	module.spoken.Cut()
	call_verb(verb_src, /obj/item/rig_module/ai_container/ai_verbs/verb/toggle_module, pai)
	TEST_ASSERT_EQUAL(module.spoken.len, 1, "The Toggle module verb said nothing when there was nothing switchable.")
	TEST_ASSERT(findtext(module.spoken[1][2], "no switchable modules installed") > 0, "The Toggle module verb's empty-list line has the wrong text.")

// N5: the sundowner's built-in ai_container slots a card end to end.

/datum/unit_test/pai_rig/sundowner_slots_a_pai_end_to_end/start()
	var/obj/item/clothing/suit/space/rig/sundowner/suit = allocate(/obj/item/clothing/suit/space/rig/sundowner)
	var/obj/item/rig_module/ai_container/module = suit.get_ai_container()
	TEST_ASSERT_NOTNULL(module, "The sundowner's preset has no ai_container.")
	var/mob/living/silicon/pai/pai = make_pai()
	var/mob/living/carbon/human/user = make_user()

	user.put_in_hands(pai.card)
	suit.attackby(pai.card, user)
	TEST_ASSERT_EQUAL(module.integratedpai, pai.card, "The sundowner's ai_container did not take the card.")
	TEST_ASSERT_EQUAL(module.holds_controller(pai), TRUE, "The sundowner's slotted pAI is not the controller.")
	TEST_ASSERT(/obj/item/rig_module/ai_container/ai_verbs/verb/toggle_seals in pai.verbs, "The sundowner's slotted pAI got no verbs.")

// Copilot hands, throw and the mirrored HUD (rig_ai_hud.dm).

/datum/unit_test/pai_rig/proc/count_hud(var/obj/item/rig_module/ai_container/module)
	return module.pai_hud ? module.pai_hud.objects.len : 0

/datum/unit_test/pai_rig/slotted_pai_click_uses_the_wearers_hands/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/turf/adjacent = get_step(wearer, EAST)
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, adjacent)
	TEST_ASSERT_NULL(wearer.get_active_hand(), "The wearer starts with something in hand.")

	TEST_ASSERT_EQUAL(module.on_integrated_pai_click(pai, pen, ""), TRUE, "The slotted pAI's click on an adjacent item was refused.")
	TEST_ASSERT_EQUAL(wearer.get_active_hand(), pen, "The adjacent item did not end up in the wearer's hand.")
	TEST_ASSERT_EQUAL(module.pai_hud.right_hand.held, pen, "The mirrored hand slot does not show the item the pAI picked up.")

	// Out of range: two tiles away.
	var/turf/far = get_step(adjacent, EAST)
	var/obj/item/weapon/pen/far_pen = allocate(/obj/item/weapon/pen, far)
	TEST_ASSERT_EQUAL(module.on_integrated_pai_click(pai, far_pen, ""), FALSE, "The pAI's click on an out-of-range item was forwarded.")
	TEST_ASSERT_EQUAL(far_pen.loc, far, "The out-of-range item was picked up.")
	TEST_ASSERT_EQUAL(wearer.get_active_hand(), pen, "The out-of-range click changed the wearer's hold.")

	// A foreign pAI cannot click with the wearer's hands.
	var/mob/living/silicon/pai/stranger = make_pai()
	var/obj/item/weapon/pen/other_pen = allocate(/obj/item/weapon/pen, adjacent)
	TEST_ASSERT_EQUAL(module.on_integrated_pai_click(stranger, other_pen, ""), FALSE, "A pAI that is not slotted clicked with the wearer's hands.")
	TEST_ASSERT_EQUAL(other_pen.loc, adjacent, "The foreign pAI's click moved the item.")

/datum/unit_test/pai_rig/unconscious_wearer_click_follows_clickon/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, get_step(wearer, EAST))
	wearer.stat = UNCONSCIOUS
	// ClickOn refuses an unconscious wearer at its own isStunned() gate; the pAI does not force it.
	module.on_integrated_pai_click(pai, pen, "")
	TEST_ASSERT_EQUAL(pen.loc, get_step(wearer, EAST), "An unconscious wearer picked up an item through ClickOn.")
	TEST_ASSERT_NULL(wearer.get_active_hand(), "The unconscious wearer's hand changed.")

/datum/unit_test/pai_rig/slotted_pai_throw_hurls_the_wearers_item/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/turf/start_turf = get_turf(wearer)
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, wearer)
	TEST_ASSERT_EQUAL(wearer.put_in_active_hand(pen), TRUE, "The pen could not be put in the wearer's active hand.")
	pai.dir = EAST

	TEST_ASSERT_EQUAL(module.throwkey_integrated_pai(pai), TRUE, "The slotted pAI's throw key did not throw the wearer's held item.")
	TEST_ASSERT_NULL(wearer.get_active_hand(), "The thrown item stayed in the wearer's hand.")
	// The one-tile throw to the facing turf completes in one synchronous step.
	TEST_ASSERT_EQUAL(get_turf(pen), get_step(start_turf, EAST), "The item did not land on the turf the pAI faced.")

	// Empty hand: silent no-op, like a human empty-hand throw.
	TEST_ASSERT_EQUAL(module.throwkey_integrated_pai(pai), FALSE, "An empty-hand throw reported success.")

	// A foreign pAI cannot use the wearer's throw.
	var/obj/item/weapon/pen/second_pen = allocate(/obj/item/weapon/pen, wearer)
	wearer.put_in_active_hand(second_pen)
	var/mob/living/silicon/pai/stranger = make_pai()
	TEST_ASSERT_EQUAL(module.throwkey_integrated_pai(stranger), FALSE, "A pAI that is not slotted threw the wearer's item.")
	TEST_ASSERT_EQUAL(wearer.get_active_hand(), second_pen, "The foreign pAI's throw removed the wearer's item.")

/datum/unit_test/pai_rig/mirrored_hud_present_while_slotted_and_removed_on_eject/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/ai_container/module = make_module()
	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "The ai_container could not be installed.")
	var/mob/living/silicon/pai/pai = make_pai(null, TRUE, TRUE)
	var/mob/living/carbon/human/user = make_user()
	TEST_ASSERT_NULL(module.pai_hud, "A module with no slotted pAI already has a mirrored HUD.")
	TEST_ASSERT(implant_neural_link(user), "The neural link implant could not be inserted.")
	user.equip_to_slot_or_del(suit, slot_wear_suit)

	TEST_ASSERT(insert_pai(module, pai, user), "The pAI card was not slotted.")
	TEST_ASSERT_NOTNULL(module.pai_hud, "No mirrored HUD was created for the slotted pAI.")
	TEST_ASSERT_EQUAL(count_hud(module), 33, "The mirrored HUD does not have the 33 expected objects (2 rig action mirrors + internals + battery rig-side; 29 body-side).")
	TEST_ASSERT_NULL(locate(/obj/abstract/screen/alert) in module.pai_hud.objects, "A screen alarm was mirrored.")
	TEST_ASSERT_EQUAL(locate(/obj/abstract/screen/pai_rig/intent) in module.pai_hud.objects, module.pai_hud.intent_obj, "The intent selector is missing.")

	var/obj/item/rig_module/ai_container/ai_verbs/holder = module.verb_holder
	usr = user
	call(module, /atom/movable/proc/remove_pai)()
	usr = null
	TEST_ASSERT_NULL(module.pai_hud, "The framework Remove pAI left the mirrored HUD behind.")
	TEST_ASSERT(QDELETED(holder), "The verb holder survived the framework Remove pAI.")

	// Uninstall path too, on a fresh suit.
	var/obj/item/clothing/suit/space/rig/suit2 = make_suit()
	module = make_module()
	TEST_ASSERT_EQUAL(suit2.install_module(module, null), TRUE, "A second ai_container could not be installed.")
	TEST_ASSERT(insert_pai(module, pai, user), "The pAI could not be slotted again.")
	TEST_ASSERT_NOTNULL(module.pai_hud, "The re-slotted pAI has no mirrored HUD.")
	TEST_ASSERT_EQUAL(suit2.uninstall_module(module, null), TRUE, "The module was not uninstalled.")
	TEST_ASSERT_NULL(module.pai_hud, "Uninstalling left the mirrored HUD behind.")

/datum/unit_test/pai_rig/mirrored_hud_clicks_act_on_the_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, get_step(wearer, EAST))
	TEST_ASSERT(module.on_integrated_pai_click(pai, pen, ""), "The pAI could not pick up the pen for the hand pin.")
	TEST_ASSERT_EQUAL(hud.right_hand.held, pen, "The hand slot does not show the held pen.")

	// Intent selector cycles the wearer's intent.
	var/start_intent = wearer.a_intent
	usr = pai
	hud.intent_obj.Click()
	usr = null
	TEST_ASSERT_NOTEQUAL(wearer.a_intent, start_intent, "The mirrored intent selector did not cycle the wearer's intent.")

	// Pull toggles the wearer's pulling.
	TEST_ASSERT_NULL(wearer.pulling, "The wearer starts pulling something.")
	var/obj/item/weapon/pen/pulled = allocate(/obj/item/weapon/pen, get_step(wearer, EAST))
	wearer.start_pulling(pulled)
	TEST_ASSERT_EQUAL(wearer.pulling, pulled, "The pen could not be pulled for the pin.")
	usr = pai
	hud.pull_obj.Click()
	usr = null
	TEST_ASSERT_NULL(wearer.pulling, "The mirrored pull button did not stop the wearer's pull.")

	// A foreign pAI's click on any object does nothing.
	var/mob/living/silicon/pai/stranger = make_pai()
	var/before_intent = wearer.a_intent
	usr = stranger
	hud.intent_obj.Click()
	hud.pull_obj.Click()
	usr = null
	TEST_ASSERT_EQUAL(wearer.a_intent, before_intent, "A foreign pAI's click changed the wearer's intent.")

/datum/unit_test/pai_rig/slotted_pai_opens_the_wearers_suit_storage/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/datum/pai_rig_hud/hud = module.pai_hud

	// No storage accessory yet: the click is refused, nothing opens.
	TEST_ASSERT_EQUAL(module.open_wearer_storage(pai), FALSE, "A suit with no storage opened one.")
	TEST_ASSERT_EQUAL(module.last_storage_user, null, "A failed storage open recorded a user.")

	var/obj/item/clothing/accessory/storage/S = allocate(/obj/item/clothing/accessory/storage, suit)
	TEST_ASSERT_NOTNULL(S.hold, "The storage accessory has no storage datum.")
	suit.accessories += S
	TEST_ASSERT_NOTNULL(S.hold, "The storage accessory lost its storage datum.")

	// Headless note: show_to() returns early without a client, so the pin is that the
	// module reaches the wearer's storage accessory and records the pAI as its user.
	usr = pai
	hud.suit_obj.Click()
	usr = null
	TEST_ASSERT_EQUAL(module.last_storage_user, pai, "The mirrored suit storage button did not open the wearer's suit storage for the pAI.")

	// A foreign pAI cannot open it.
	module.last_storage_user = null
	var/mob/living/silicon/pai/stranger = make_pai()
	usr = stranger
	hud.suit_obj.Click()
	usr = null
	TEST_ASSERT_NULL(module.last_storage_user, "A foreign pAI opened the wearer's suit storage.")
	TEST_ASSERT_EQUAL(module.open_wearer_storage(stranger), FALSE, "A foreign pAI's storage open was accepted.")

// Two-software gating: Hardsuit Control (SOFT_HC) = rig verbs; Neural Link
// (SOFT_NL) + the wearer's neural implant = body control (hands, throw,
// movement, body HUD). Tests use the software seam: make_pai() installs
// SOFT_HC, make_worn_rig() adds SOFT_NL + the implant by default and takes
// neural/implant = FALSE for the refusal pins. No client is needed; the
// headless remainder (pAI software UI, windows) is not exercised.

/datum/unit_test/pai_rig/insert_refused_without_hardsuit_control/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/ai_container/module = make_module()
	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "The ai_container could not be installed.")
	var/mob/living/silicon/pai/pai = make_pai(null, FALSE, FALSE)
	var/mob/living/carbon/human/user = make_user()
	TEST_ASSERT_EQUAL(module.can_insert_pai(pai.card, user), FALSE, "A pAI without Hardsuit Control was accepted.")
	user.put_in_hands(pai.card)
	module.try_insert_pai(pai.card, user)
	TEST_ASSERT_NULL(module.integratedpai, "A pAI without Hardsuit Control was slotted anyway.")
	pai.software += SOFT_HC
	TEST_ASSERT_EQUAL(module.can_insert_pai(pai.card, user), TRUE, "A pAI with Hardsuit Control was refused.")
	TEST_ASSERT(insert_pai(module, pai, user), "A pAI with Hardsuit Control could not be slotted.")

/datum/unit_test/pai_rig/hardsuit_control_alone_runs_the_suit_but_not_the_body/start()
	var/list/rig = make_worn_rig(null, null, FALSE, FALSE)
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/obj/item/rig_module/speed_boost/speed = allocate(/obj/item/rig_module/speed_boost)
	TEST_ASSERT_EQUAL(suit.install_module(speed, null), TRUE, "The speed module could not be installed.")
	TEST_ASSERT_EQUAL(suit.install_module(speed, null), FALSE, "Duplicate check went missing.")
	suit.activated = TRUE

	// Suit verbs work on Hardsuit Control alone.
	TEST_ASSERT_EQUAL(module.ai_check_charge(pai), TRUE, "Check charge failed without Neural Link.")
	TEST_ASSERT_EQUAL(suit.toggle_module(speed, pai), null, "toggle_module returned a value.")
	TEST_ASSERT_EQUAL(speed.activated, TRUE, "The suit verb toggle failed without Neural Link.")
	TEST_ASSERT_EQUAL(module.ai_release_control(pai), FALSE, "Release control claimed to clear an off override.")

	// Body control is refused without Neural Link and the implant.
	wearer.stat = CONSCIOUS
	var/turf/adjacent = get_step(wearer, EAST)
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, adjacent)
	TEST_ASSERT_EQUAL(module.on_integrated_pai_click(pai, pen, ""), FALSE, "Hands worked without Neural Link.")
	TEST_ASSERT_EQUAL(pen.loc, adjacent, "The pen was picked up without Neural Link.")
	var/obj/item/weapon/pen/held = allocate(/obj/item/weapon/pen, wearer)
	wearer.put_in_active_hand(held)
	pai.dir = EAST
	TEST_ASSERT_EQUAL(module.throwkey_integrated_pai(pai), FALSE, "Throw worked without Neural Link.")
	TEST_ASSERT_EQUAL(wearer.get_active_hand(), held, "The throw took the item without Neural Link.")
	wearer.stat = UNCONSCIOUS
	TEST_ASSERT_EQUAL(module.pAImove(pai, EAST), FALSE, "Movement worked without Neural Link.")
	TEST_ASSERT_EQUAL(module.pai_hud.objects.len, 4, "Body HUD objects appeared without Neural Link.")

/datum/unit_test/pai_rig/neural_link_needs_software_and_implant/start()
	var/list/rig = make_worn_rig(null, null, TRUE, FALSE) //Neural Link software, no implant
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	TEST_ASSERT_EQUAL(module.pai_neural_linked(pai), FALSE, "Body control linked without the wearer implant.")
	var/turf/adjacent = get_step(wearer, EAST)
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, adjacent)
	TEST_ASSERT_EQUAL(module.on_integrated_pai_click(pai, pen, ""), FALSE, "Hands worked without the wearer implant.")
	TEST_ASSERT_EQUAL(module.pai_hud.objects.len, 4, "Body HUD objects appeared without the wearer implant.")

	TEST_ASSERT(implant_neural_link(wearer), "The neural link implant could not be inserted.")
	TEST_ASSERT_EQUAL(module.pai_neural_linked(pai), TRUE, "Body control did not link with software and implant.")
	TEST_ASSERT_EQUAL(module.pai_hud.objects.len, 4, "The HUD set is only rebuilt on slot; it should not grow mid-slot.")
	TEST_ASSERT_EQUAL(module.on_integrated_pai_click(pai, pen, ""), TRUE, "Hands refused with the full neural link.")
	TEST_ASSERT_EQUAL(wearer.get_active_hand(), pen, "The pen was not picked up with the full neural link.")

/datum/unit_test/pai_rig/unconscious_movement_needs_neural_link/start()
	var/list/rig = make_worn_rig(null, null, TRUE, FALSE) //software only
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	wearer.stat = UNCONSCIOUS
	var/turf/before = get_turf(wearer)

	TEST_ASSERT_EQUAL(module.pAImove(pai, EAST), FALSE, "An unconscious wearer moved without the implant.")
	TEST_ASSERT_EQUAL(get_turf(wearer), before, "The wearer moved without the implant.")

	TEST_ASSERT(implant_neural_link(wearer), "The neural link implant could not be inserted.")
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), TRUE, "An unconscious wearer did not move with the full neural link.")
	TEST_ASSERT_EQUAL(get_turf(wearer), get_step(before, EAST), "The wearer did not step east with the full neural link.")

	// Conscious wearer: still blocked without the override even when linked.
	wearer.stat = CONSCIOUS
	suit.wearer_move_delay = 0
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), FALSE, "A conscious wearer moved without the AI override.")

/datum/unit_test/pai_rig/rig_softwares_cannot_be_uninstalled_while_slotted/start()
	var/list/rig = make_worn_rig()
	var/mob/living/silicon/pai/pai = rig["pai"]
	TEST_ASSERT_EQUAL(pai.can_uninstall_rig_software(SOFT_HC), FALSE, "Hardsuit Control could be uninstalled while slotted.")
	TEST_ASSERT_EQUAL(pai.can_uninstall_rig_software(SOFT_NL), FALSE, "Neural Link could be uninstalled while slotted.")
	TEST_ASSERT_EQUAL(pai.can_uninstall_rig_software(SOFT_RT), TRUE, "An unrelated software was blocked from uninstalling.")

	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/carbon/human/user = make_user()
	usr = user
	call(module, /atom/movable/proc/remove_pai)()
	usr = null
	TEST_ASSERT_EQUAL(pai.can_uninstall_rig_software(SOFT_HC), TRUE, "Hardsuit Control stayed locked after the pAI left the rig.")
	TEST_ASSERT_EQUAL(pai.can_uninstall_rig_software(SOFT_NL), TRUE, "Neural Link stayed locked after the pAI left the rig.")

/datum/unit_test/pai_rig/mirrored_hud_splits_rig_and_body_sides/start()
	var/list/rig = make_worn_rig(null, null, FALSE, FALSE) //Hardsuit Control only
	var/obj/item/rig_module/ai_container/module = rig["module"]
	TEST_ASSERT_EQUAL(module.pai_hud.objects.len, 4, "Hardsuit Control alone should mirror only the rig-side objects.")
	TEST_ASSERT_NOTNULL(module.pai_hud.modules_obj, "The rig modules button is not rig-side.")
	TEST_ASSERT_NOTNULL(module.pai_hud.internals_obj, "The rig internals indicator is not rig-side.")
	TEST_ASSERT_NULL(module.pai_hud.left_hand, "A hand slot was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.intent_obj, "The intent selector was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.pull_obj, "The pull button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.throw_obj, "The throw button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.move_obj, "The move-intent button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.swap_obj, "The swap-hands button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.swap_obj2, "The second swap-hands button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.drop_obj, "The drop button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.rest_obj, "The rest button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.resist_obj, "The resist button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.equip_obj, "The equip button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.aim_obj, "The aim/zone-select doll was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.kick_obj, "The kick button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.bite_obj, "The bite button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.gun_mode_obj, "The gun-mode button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.suit_obj, "The suit storage button was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.back_slot, "The backpack slot was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.belt_slot, "The belt slot was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.l_store_slot, "The left pocket slot was created without the neural link.")
	TEST_ASSERT_NULL(module.pai_hud.r_store_slot, "The right pocket slot was created without the neural link.")
	TEST_ASSERT_NOTEQUAL(module.pai_hud.objects.len, 33, "Hardsuit Control alone mirrored the full body HUD.")

// Re-review fixes: J1 uninstall completion race, J2 stale body HUD after implant
// removal + mid-session HUD upgrade, J3 force-rest tiering, install_pai HC check.

/datum/unit_test/pai_rig/uninstall_completion_refuses_when_slotted_mid_loop/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	TEST_ASSERT(SOFT_HC in pai.software, "The slotted pAI does not have Hardsuit Control.")

	// Completion after the loop, while still slotted: aborted, no removal, no refund.
	var/ram_before = pai.ram
	TEST_ASSERT_EQUAL(pai.complete_software_uninstall(SOFT_HC, 30), FALSE, "Hardsuit Control was removed at completion while slotted.")
	TEST_ASSERT(SOFT_HC in pai.software, "Hardsuit Control left the software list while slotted.")
	TEST_ASSERT_EQUAL(pai.ram, ram_before, "RAM was refunded for an aborted uninstall.")

	// The Topic entry guard refuses before starting the loop.
	usr = pai
	pai.Topic("", list("software" = SOFT_UN, "sub" = "1", "uninstall" = SOFT_HC))
	usr = null
	TEST_ASSERT(SOFT_HC in pai.software, "The uninstall Topic path removed Hardsuit Control while slotted.")
	TEST_ASSERT_EQUAL(pai.uninstallprogress, -1, "The uninstall Topic path started a loop while slotted.")

	// Free again: completion removes it and refunds the RAM.
	var/mob/living/carbon/human/user = make_user()
	usr = user
	call(module, /atom/movable/proc/remove_pai)()
	usr = null
	var/ram_free = pai.ram
	pai.uninstallprogress = 0
	TEST_ASSERT_EQUAL(pai.complete_software_uninstall(SOFT_HC, 30), TRUE, "Hardsuit Control could not be uninstalled once free.")
	TEST_ASSERT(!(SOFT_HC in pai.software), "Hardsuit Control stayed after a free uninstall.")
	TEST_ASSERT_EQUAL(pai.ram, ram_free + 30, "A completed uninstall did not refund its RAM.")

/datum/unit_test/pai_rig/body_hud_follows_the_neural_link/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_NOTNULL(hud.left_hand, "The body HUD was not created with the full link.")
	TEST_ASSERT_EQUAL(hud.objects.len, 33, "The full-link HUD does not have 33 objects.")

	// Remove the implant mid-session.
	for(var/datum/organ/external/O in wearer.organs)
		for(var/obj/item/weapon/implant/rig_neural_link/I in O.implants)
			I.remove(null)
	TEST_ASSERT_EQUAL(module.pai_neural_linked(pai), FALSE, "The link survived the implant removal.")

	// The stale body object refuses even before the HUD is refreshed.
	var/start_intent = wearer.a_intent
	usr = pai
	hud.intent_obj.Click()
	usr = null
	TEST_ASSERT_EQUAL(wearer.a_intent, start_intent, "A stale body HUD object still changed the wearer's intent after implant removal.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.pull_obj, pai), FALSE, "A stale pull button still acted after implant removal.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.suit_obj, pai), FALSE, "A stale storage button still acted after implant removal.")

	// update() drops the body objects; the rig-side ones stay, with Hardsuit Control only.
	hud.update()
	TEST_ASSERT_NULL(hud.left_hand, "The body objects were not dropped when the implant went away.")
	TEST_ASSERT_NULL(hud.intent_obj, "The intent selector survived the implant removal.")
	TEST_ASSERT_EQUAL(hud.objects.len, 4, "The HUD did not fall back to the four rig-side objects.")
	TEST_ASSERT_NOTNULL(hud.modules_obj, "The rig modules button was dropped with the body objects.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.modules_obj, pai), TRUE, "The rig-side modules button stopped working without the neural link.")

	// Insert the implant back mid-session: the body objects come back on the next update.
	TEST_ASSERT(implant_neural_link(wearer), "The neural link implant could not be reinserted.")
	TEST_ASSERT_EQUAL(module.pai_neural_linked(pai), TRUE, "The link did not come back with the implant.")
	module.refresh_pai_hud()
	TEST_ASSERT_NOTNULL(hud.left_hand, "The body objects did not come back when the implant was reinserted mid-slot.")
	TEST_ASSERT_EQUAL(hud.objects.len, 33, "The HUD did not return to 33 objects after the reinsert.")

/datum/unit_test/pai_rig/hardsuit_control_alone_rests_and_does_not_move/start()
	var/list/rig = make_worn_rig(null, null, FALSE, FALSE)
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	wearer.stat = UNCONSCIOUS

	TEST_ASSERT_EQUAL(suit.force_rest(pai), TRUE, "Hardsuit Control alone could not steady an unconscious wearer.")
	TEST_ASSERT_EQUAL(wearer.resting, TRUE, "The wearer is not resting after Hardsuit Control's force_rest.")
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), FALSE, "Hardsuit Control alone moved the wearer.")

/datum/unit_test/pai_rig/direct_install_without_hardsuit_control_is_ejected/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/ai_container/module = make_module()
	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "The ai_container could not be installed.")
	var/mob/living/silicon/pai/pai = make_pai(null, FALSE, FALSE)
	var/mob/living/carbon/human/user = make_user()
	user.put_in_hands(pai.card)
	module.install_pai(pai.card)
	TEST_ASSERT_NULL(module.integratedpai, "A pAI without Hardsuit Control stayed slotted through a direct install_pai.")
	TEST_ASSERT_NULL(module.verb_holder, "Verbs were granted to a pAI without Hardsuit Control.")
	TEST_ASSERT_NULL(module.pai_hud, "A HUD was created for a pAI without Hardsuit Control.")

// Free pAI uninstall through the real Topic href: the synchronously driven loop
// (5 RAM -> 10 steps, ~9 s of sleep) must engage and refresh the progress screen
// before completion. The sleep timing itself is not asserted; the loop's progress
// steps are, through the paiInterface() override on the test pAI.

/datum/unit_test/pai_rig/free_uninstall_topic_runs_the_uninstall_loop/start()
	var/mob/living/silicon/pai/pai_rig_test/pai = make_pai()
	TEST_ASSERT_NULL(pai.get_rig_ai_container(), "The test pAI should be free for the loop pin.")
	TEST_ASSERT_EQUAL(pai.uninstallprogress, -1, "A fresh pAI is mid-uninstall.")
	pai.software += SOFT_AS //5 RAM: the cheapest loop, cost*2 = 10 steps
	var/ram_before = pai.ram
	pai.pai_interface_calls = 0
	pai.max_uninstall_progress = 0

	usr = pai
	pai.Topic("", list("software" = SOFT_UN, "sub" = "1", "uninstall" = SOFT_AS))
	usr = null

	TEST_ASSERT(pai.max_uninstall_progress >= 10, "The uninstall jumped straight to completion: the loop did not run (peak progress [pai.max_uninstall_progress]).")
	TEST_ASSERT(pai.pai_interface_calls > 5, "The progress screen was not refreshed during the uninstall ([pai.pai_interface_calls] calls).")
	TEST_ASSERT(!(SOFT_AS in pai.software), "The software was not removed after the loop completed.")
	TEST_ASSERT_EQUAL(pai.ram, ram_before + 5, "The completed uninstall did not refund its RAM.")
	TEST_ASSERT_EQUAL(pai.uninstallprogress, -1, "The uninstall progress was not reset after completion.")

// Mirrored HUD rendering: every mirrored object has a real icon_state in its icon
// file (the human HUD default ui_style icons/mob/screen1_White.dmi for the screen
// objects, icons/obj/module.dmi for the rig modules button like the human action
// button, and the human worn-suit slot "standard" state for the suit storage slot).
// add_to_screen() pins the client-screen registration seam headlessly; seeing the
// sprites on a real client is the live-check item.

/datum/unit_test/pai_rig/mirrored_hud_icons_exist/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_EQUAL(hud.objects.len, 33, "The mirrored HUD does not have 33 objects.")

	for(var/obj/abstract/screen/pai_rig/O in hud.objects)
		TEST_ASSERT(istext(O.icon_state) && O.icon_state != "", "[O.name] ([O.type]) has no icon_state.")
		TEST_ASSERT(has_icon(O.icon, O.icon_state), "[O.name] ([O.type]) icon_state '[O.icon_state]' does not exist in [O.icon].")

	// The human HUD's own icon file and states for the movement/intent elements.
	TEST_ASSERT_EQUAL(hud.right_hand.icon, 'icons/mob/screen1_White.dmi', "The hand slots do not use the human HUD icons.")
	TEST_ASSERT_EQUAL(hud.right_hand.icon_state, "hand_active", "The active hand slot does not show hand_active.")
	TEST_ASSERT_EQUAL(hud.left_hand.icon_state, "hand_inactive", "The inactive hand slot does not show hand_inactive.")
	TEST_ASSERT_EQUAL(hud.intent_obj.icon_state, "intent_help", "The intent selector does not show the default help intent.")
	TEST_ASSERT_EQUAL(hud.pull_obj.icon_state, "pull0", "The pull button does not show the idle pull state.")
	TEST_ASSERT_EQUAL(hud.throw_obj.icon_state, "act_throw_off", "The throw button does not show the idle throw state.")
	TEST_ASSERT_EQUAL(hud.modules_obj.icon, 'icons/mob/actions.dmi', "The rig modules mirror does not use the human action button background icon.")
	TEST_ASSERT_EQUAL(hud.modules_obj.icon_state, "bg_default", "The rig modules mirror does not show the bordered action button background.")
	TEST_ASSERT_EQUAL(hud.modules_obj.overlays.len, 1, "The rig modules mirror has no glyph overlay.")
	TEST_ASSERT_EQUAL(hud.modules_obj.overlays[1]:icon, 'icons/obj/module.dmi', "The rig modules glyph overlay does not use the module icon.")
	TEST_ASSERT_EQUAL(hud.modules_obj.overlays[1]:icon_state, "std_mod", "The rig modules glyph overlay does not use the std_mod state.")
	TEST_ASSERT_EQUAL(hud.suit_obj.icon_state, "equip", "The suit slot does not show the human worn-suit slot state.")

/datum/unit_test/pai_rig/mirrored_hud_registers_on_a_client_screen/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	var/list/screen = list()

	TEST_ASSERT_EQUAL(hud.add_to_client(null), FALSE, "add_to_client accepted a null client.")
	TEST_ASSERT_EQUAL(hud.add_to_screen(screen), TRUE, "add_to_screen refused a screen list.")
	TEST_ASSERT_EQUAL(screen.len, 34, "Not every mirrored object registered on the screen list.")
	for(var/obj/abstract/screen/pai_rig/O in hud.objects)
		TEST_ASSERT(O in screen, "[O.name] ([O.type]) did not register on the screen list.")
	TEST_ASSERT_EQUAL(hud.add_to_screen(screen), TRUE, "A second registration was refused.")
	TEST_ASSERT_EQUAL(screen.len, 34, "Registering twice duplicated objects on the screen list.")

	// Registering again after the body objects drop only adds the rig-side pair.
	for(var/datum/organ/external/organ in rig["wearer"].organs)
		for(var/obj/item/weapon/implant/rig_neural_link/I in organ.implants)
			I.remove(null)
	hud.update()
	var/list/screen2 = list()
	hud.add_to_screen(screen2)
	TEST_ASSERT_EQUAL(screen2.len, 4, "The screen registration did not follow the body-object drop.")
	TEST_ASSERT(hud.modules_obj in screen2, "The rig modules button did not re-register.")

// Mirrored hand slots show the held item the same way the human HUD does: the
// wearer's actual held item atom is registered in the pAI client's screen at the
// hand-slot location human/update_inv_hand gives it (put_in_hand adds the same atom
// to the wearer's own client screen; a screen list is per client, so both see it).
// The slot background keeps its hand_active/hand_inactive icon underneath.

/datum/unit_test/pai_rig/mirrored_hands_show_the_held_item/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_NULL(hud.right_hand.screen_item, "An empty right hand already registered an item atom.")
	TEST_ASSERT_NULL(hud.left_hand.screen_item, "An empty left hand already registered an item atom.")
	TEST_ASSERT_EQUAL(hud.hand_screen_items.len, 0, "An empty HUD already has registered hand items.")
	TEST_ASSERT_EQUAL(hud.right_hand.screen_loc, wearer.get_held_item_ui_location(1), "The mirrored right-hand slot is not at the human hand-slot location.")
	TEST_ASSERT_EQUAL(hud.left_hand.screen_loc, wearer.get_held_item_ui_location(2), "The mirrored left-hand slot is not at the human hand-slot location.")

	// Crowbar in the right (active) hand: the actual atom is registered for the pAI client.
	var/obj/item/tool/crowbar/crowbar = allocate(/obj/item/tool/crowbar, wearer)
	TEST_ASSERT_EQUAL(wearer.put_in_active_hand(crowbar), TRUE, "The crowbar could not be put in the wearer's active hand.")
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.right_hand.held, crowbar, "The right-hand slot does not track the held crowbar.")
	TEST_ASSERT_EQUAL(hud.right_hand.screen_item, crowbar, "The right-hand slot did not register the crowbar atom.")
	TEST_ASSERT_NULL(hud.left_hand.screen_item, "The empty left hand registered an item atom.")
	TEST_ASSERT_EQUAL(hud.hand_screen_items.len, 1, "The HUD registered more than the right hand's item.")
	TEST_ASSERT(crowbar in hud.hand_screen_items, "The crowbar atom is not in the HUD's registered hand items.")
	TEST_ASSERT_EQUAL(crowbar.screen_loc, wearer.get_held_item_ui_location(1, crowbar), "The registered crowbar is not at the human right-hand location.")
	TEST_ASSERT_EQUAL(hud.right_hand.icon_state, "hand_active", "The active right-hand slot lost its active styling.")
	var/list/screen = list()
	hud.add_to_screen(screen)
	TEST_ASSERT(crowbar in screen, "The registered crowbar is not added with the mirrored HUD screen objects.")

	// Left hand: the other slot registers independently.
	var/obj/item/weapon/pen/second_pen = allocate(/obj/item/weapon/pen, wearer)
	TEST_ASSERT_EQUAL(wearer.put_in_inactive_hand(second_pen), TRUE, "The pen could not be put in the left hand.")
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.left_hand.held, second_pen, "The left-hand slot does not track its held pen.")
	TEST_ASSERT_EQUAL(hud.left_hand.screen_item, second_pen, "The left-hand slot did not register the pen atom.")
	TEST_ASSERT_EQUAL(hud.right_hand.screen_item, crowbar, "Registering the left hand disturbed the right hand.")
	TEST_ASSERT_EQUAL(hud.hand_screen_items.len, 2, "The HUD did not register both held items.")
	TEST_ASSERT_EQUAL(second_pen.screen_loc, wearer.get_held_item_ui_location(2, second_pen), "The registered pen is not at the human left-hand location.")

	// Swapping hands moves the active styling, not the items: each registration stays
	// with its held_items slot and keeps lining up with that slot's background.
	wearer.swap_hand()
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.right_hand.screen_item, crowbar, "The right-hand registration moved on swap.")
	TEST_ASSERT_EQUAL(hud.left_hand.screen_item, second_pen, "The left-hand registration moved on swap.")
	TEST_ASSERT_EQUAL(hud.hand_screen_items.len, 2, "The swap left stale or duplicate hand item registrations.")
	TEST_ASSERT_EQUAL(hud.right_hand.icon_state, "hand_inactive", "The swapped-out right hand did not become inactive.")
	TEST_ASSERT_EQUAL(hud.left_hand.icon_state, "hand_active", "The swapped-in left hand did not become active.")

	// Dropping clears only that hand's registration.
	TEST_ASSERT(wearer.drop_item(crowbar), "The right-hand crowbar could not be dropped.")
	module.refresh_pai_hud()
	TEST_ASSERT_NULL(hud.right_hand.screen_item, "Dropping the right-hand item left it registered.")
	TEST_ASSERT(!(crowbar in hud.hand_screen_items), "The dropped crowbar is still in the registered hand items.")
	TEST_ASSERT_EQUAL(hud.left_hand.screen_item, second_pen, "Dropping the right-hand item cleared the left-hand registration.")
	TEST_ASSERT_EQUAL(hud.hand_screen_items.len, 1, "Dropping the right-hand item did not drop its registration.")
	TEST_ASSERT(wearer.drop_item(second_pen), "The left-hand pen could not be dropped.")
	module.refresh_pai_hud()
	TEST_ASSERT_NULL(hud.left_hand.screen_item, "Dropping the left-hand item left it registered.")
	TEST_ASSERT_EQUAL(hud.hand_screen_items.len, 0, "The empty hands still have registered items.")

/datum/unit_test/pai_rig/mirrored_hands_show_the_item_before_slotting/start()
	var/mob/living/carbon/human/wearer = make_user()
	var/obj/item/tool/crowbar/crowbar = allocate(/obj/item/tool/crowbar, wearer)
	TEST_ASSERT_EQUAL(wearer.put_in_active_hand(crowbar), TRUE, "The crowbar could not be put in the wearer's active hand.")
	var/list/rig = make_worn_rig(wearer)
	var/datum/pai_rig_hud/hud = rig["module"].pai_hud
	TEST_ASSERT_EQUAL(hud.right_hand.screen_item, crowbar, "Slotting the pAI did not register the item the wearer was already holding.")

/datum/unit_test/pai_rig/mirrored_hands_follow_pai_pickup_and_throw/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	var/obj/item/tool/crowbar/crowbar = allocate(/obj/item/tool/crowbar, get_step(wearer, EAST))

	// The click path refreshes the HUD itself: no manual update() here.
	TEST_ASSERT_EQUAL(module.on_integrated_pai_click(pai, crowbar, ""), TRUE, "The pAI could not pick up the crowbar for the hand pin.")
	TEST_ASSERT_EQUAL(hud.right_hand.held, crowbar, "The active slot did not track the picked-up crowbar.")
	TEST_ASSERT_EQUAL(hud.right_hand.screen_item, crowbar, "The pickup click did not register the crowbar atom for the pAI client.")
	TEST_ASSERT(crowbar in hud.hand_screen_items, "The picked-up crowbar is not in the registered hand items.")
	TEST_ASSERT_NULL(hud.left_hand.screen_item, "The empty inactive slot registered an item after the pickup.")

	// The throw key refreshes the HUD too and the empty hand drops its registration.
	pai.dir = EAST
	TEST_ASSERT_EQUAL(module.throwkey_integrated_pai(pai), TRUE, "The pAI could not throw the held crowbar for the hand pin.")
	TEST_ASSERT_EQUAL(hud.right_hand.held, null, "The slot still tracks the thrown item.")
	TEST_ASSERT_NULL(hud.right_hand.screen_item, "Throwing the item left it registered for the pAI client.")
	TEST_ASSERT_EQUAL(hud.hand_screen_items.len, 0, "The thrown item stayed in the registered hand items.")

/datum/unit_test/pai_rig/mirrored_hand_items_leave_with_the_link/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	var/obj/item/tool/crowbar/crowbar = allocate(/obj/item/tool/crowbar, wearer)
	TEST_ASSERT_EQUAL(wearer.put_in_active_hand(crowbar), TRUE, "The crowbar could not be put in the wearer's active hand.")
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.right_hand.screen_item, crowbar, "The active hand did not register the crowbar before the unlink.")

	// Implant removed mid-session: the body objects and their item registrations go.
	for(var/datum/organ/external/organ in wearer.organs)
		for(var/obj/item/weapon/implant/rig_neural_link/I in organ.implants)
			I.remove(null)
	module.refresh_pai_hud()
	TEST_ASSERT_NULL(hud.right_hand, "The body-side hand objects survived losing the neural link.")
	TEST_ASSERT_EQUAL(hud.hand_screen_items.len, 0, "The hand item registrations survived losing the neural link.")
	TEST_ASSERT_EQUAL(crowbar.loc, wearer, "Unlinking moved the wearer's held crowbar.")

	// Link back: the body objects and the registration return.
	TEST_ASSERT(implant_neural_link(wearer), "The neural link implant could not be reinserted.")
	module.refresh_pai_hud()
	TEST_ASSERT_NOTNULL(hud.right_hand, "The body-side hand objects did not return with the neural link.")
	TEST_ASSERT_EQUAL(hud.right_hand.screen_item, crowbar, "The hand item registration did not return with the neural link.")

	// Eject: the HUD datum is destroyed and its registrations are dropped.
	var/mob/living/carbon/human/user = make_user()
	usr = user
	call(module, /atom/movable/proc/remove_pai)()
	usr = null
	TEST_ASSERT_NULL(module.pai_hud, "Ejecting left the mirrored HUD behind.")
	TEST_ASSERT(QDELETED(hud), "Ejecting did not destroy the mirrored HUD datum.")
	TEST_ASSERT_EQUAL(hud.hand_screen_items.len, 0, "Ejecting left hand item registrations behind.")
	TEST_ASSERT_EQUAL(crowbar.loc, wearer, "Ejecting moved the wearer's held crowbar.")

// Missing human-HUD elements: move intent, swap hands, drop, the inventory row
// (back/belt/pockets), internals/air, and the charge reading moved from a floating
// maptext into the modules button tooltip. Health, alarms, zone select and the rest
// of the human HUD stay excluded by user decision.

/datum/unit_test/pai_rig/mirrored_hud_presence_matrix/start()
	var/list/rig = make_worn_rig(null, null, FALSE, FALSE) //Hardsuit Control only
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_EQUAL(hud.objects.len, 4, "Hardsuit Control alone should mirror only the four rig-side objects.")
	TEST_ASSERT_NOTNULL(hud.modules_obj, "The rig modules button is not rig-side.")
	TEST_ASSERT_NOTNULL(hud.internals_obj, "The internals indicator is not rig-side.")
	TEST_ASSERT_NOTNULL(hud.battery_obj, "The battery indicator is not rig-side.")
	TEST_ASSERT_EQUAL(hud.action_objs.len, 2, "Hardsuit Control alone should still mirror the wearer's rig action buttons.")
	TEST_ASSERT_NULL(hud.move_obj, "The move-intent button is not body-side.")
	TEST_ASSERT_NULL(hud.back_slot, "The backpack slot is not body-side.")
	for(var/obj/abstract/screen/pai_rig/O in hud.objects)
		TEST_ASSERT_NOTEQUAL(O.name, "rig charge", "A standalone charge maptext object is still mirrored.")

	// The cell reading lives in the modules tooltip.
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	suit.cell.charge = suit.cell.maxcharge / 2
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.modules_obj.name, "rig modules (cell [suit.cell.percent()]%)", "The modules tooltip does not carry the cell charge.")

	var/list/full = make_worn_rig()
	var/datum/pai_rig_hud/fhud = full["module"].pai_hud
	TEST_ASSERT_EQUAL(fhud.objects.len, 33, "The full-link mirrored HUD does not have the 33 expected objects.")
	TEST_ASSERT_NOTNULL(fhud.right_hand, "The right hand slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.left_hand, "The left hand slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.intent_obj, "The intent selector is missing.")
	TEST_ASSERT_NOTNULL(fhud.pull_obj, "The pull button is missing.")
	TEST_ASSERT_NOTNULL(fhud.throw_obj, "The throw button is missing.")
	TEST_ASSERT_NOTNULL(fhud.move_obj, "The move-intent button is missing.")
	TEST_ASSERT_NOTNULL(fhud.swap_obj, "The swap-hands button is missing.")
	TEST_ASSERT_NOTNULL(fhud.swap_obj2, "The second swap-hands button is missing.")
	TEST_ASSERT_NOTNULL(fhud.drop_obj, "The drop button is missing.")
	TEST_ASSERT_NOTNULL(fhud.rest_obj, "The rest button is missing.")
	TEST_ASSERT_NOTNULL(fhud.resist_obj, "The resist button is missing.")
	TEST_ASSERT_NOTNULL(fhud.equip_obj, "The equip button is missing.")
	TEST_ASSERT_NOTNULL(fhud.aim_obj, "The aim/zone-select doll is missing.")
	TEST_ASSERT_NOTNULL(fhud.kick_obj, "The kick button is missing.")
	TEST_ASSERT_NOTNULL(fhud.bite_obj, "The bite button is missing.")
	TEST_ASSERT_NOTNULL(fhud.gun_mode_obj, "The gun-mode button is missing.")
	TEST_ASSERT_NOTNULL(fhud.suit_obj, "The suit slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.back_slot, "The backpack slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.belt_slot, "The belt slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.l_store_slot, "The left pocket slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.r_store_slot, "The right pocket slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.modules_obj, "The rig modules button is missing.")
	TEST_ASSERT_EQUAL(fhud.action_objs.len, 2, "The wearer's two rig suit action buttons were not mirrored.")
	TEST_ASSERT_NOTNULL(fhud.internals_obj, "The internals indicator is missing.")
	TEST_ASSERT_NOTNULL(fhud.battery_obj, "The battery indicator is missing.")
	TEST_ASSERT_NOTNULL(fhud.w_uniform_slot, "The uniform slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.wear_id_slot, "The id slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.wear_mask_slot, "The mask slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.head_slot, "The head slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.ears_slot, "The ears slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.glasses_slot, "The glasses slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.gloves_slot, "The gloves slot is missing.")
	TEST_ASSERT_NOTNULL(fhud.shoes_slot, "The shoes slot is missing.")
	for(var/obj/abstract/screen/pai_rig/O in fhud.objects)
		TEST_ASSERT_NOTEQUAL(O.name, "rig charge", "A standalone charge maptext object is still mirrored.")
		TEST_ASSERT_NOTEQUAL(O.name, "health", "A health doll object was mirrored.")
	TEST_ASSERT_NULL(locate(/obj/abstract/screen/alert) in fhud.objects, "A health alarm object was mirrored.")
	TEST_ASSERT_NULL(locate(/obj/abstract/screen/zone_sel) in fhud.objects, "A zone selector was mirrored.")

/datum/unit_test/pai_rig/mirrored_move_intent_toggles_the_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	// A clientless test human has no hud_used.move_intent for toggle_move_intent to
	// write, so give it the minimal HUD object the production human has.
	wearer.hud_used = new /datum/hud(wearer)
	wearer.hud_used.move_intent = new /obj/abstract/screen
	wearer.m_intent = M_INTENT_RUN
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.move_obj.icon_state, "running", "The move-intent button does not show running.")

	TEST_ASSERT_EQUAL(hud.handle_click(hud.move_obj, pai), TRUE, "The mirrored move-intent button refused the pAI.")
	TEST_ASSERT_EQUAL(wearer.m_intent, M_INTENT_WALK, "The move-intent click did not switch the wearer to walk.")
	TEST_ASSERT_EQUAL(hud.move_obj.icon_state, "walking", "The move-intent button did not show walking.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.move_obj, pai), TRUE, "The mirrored move-intent button refused the second click.")
	TEST_ASSERT_EQUAL(wearer.m_intent, M_INTENT_RUN, "The second move-intent click did not switch the wearer back to run.")
	TEST_ASSERT_EQUAL(hud.move_obj.icon_state, "running", "The move-intent button did not show running.")

/datum/unit_test/pai_rig/mirrored_swap_and_drop_act_on_the_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_EQUAL(wearer.active_hand, 1, "The test human does not start with the right hand active.")

	TEST_ASSERT_EQUAL(hud.swap_obj.screen_loc, ui_swaphand1, "The hand1 swap button is not at the human ui_swaphand1 anchor.")
	TEST_ASSERT_EQUAL(hud.swap_obj2.screen_loc, ui_swaphand2, "The hand2 swap button is not at the human ui_swaphand2 anchor.")
	TEST_ASSERT_EQUAL(hud.swap_obj.icon_state, "hand1", "The first swap button does not use the human hand1 state.")
	TEST_ASSERT_EQUAL(hud.swap_obj2.icon_state, "hand2", "The second swap button does not use the human hand2 SWAP state.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.swap_obj, pai), TRUE, "The mirrored swap-hands button refused the pAI.")
	TEST_ASSERT_EQUAL(wearer.active_hand, 2, "The swap-hands click did not activate the other hand.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.swap_obj2, pai), TRUE, "The mirrored SWAP button refused the pAI.")
	TEST_ASSERT_EQUAL(wearer.active_hand, 1, "The SWAP button click did not activate the other hand.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.swap_obj2, pai), TRUE, "The mirrored SWAP button refused the second click.")
	TEST_ASSERT_EQUAL(wearer.active_hand, 2, "The second SWAP click did not return to the left hand.")
	wearer.swap_hand()
	TEST_ASSERT_EQUAL(wearer.active_hand, 1, "The test human could not be put back on the right hand.")

	var/obj/item/tool/crowbar/crowbar = allocate(/obj/item/tool/crowbar, wearer)
	TEST_ASSERT_EQUAL(wearer.put_in_active_hand(crowbar), TRUE, "The crowbar could not be put in the active hand.")
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.right_hand.screen_item, crowbar, "The active-hand crowbar was not registered before the drop.")
	TEST_ASSERT_EQUAL(hud.drop_obj.icon_state, "act_drop", "The mirrored drop button does not show the human act_drop state.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.drop_obj, pai), TRUE, "The mirrored drop button refused the pAI.")
	TEST_ASSERT_EQUAL(crowbar.loc, get_turf(wearer), "The drop click did not drop the active-hand item on the wearer's turf.")
	TEST_ASSERT_NULL(hud.right_hand.screen_item, "The dropped item stayed registered in the hand slot.")

/datum/unit_test/pai_rig/mirrored_inventory_slots_show_items_and_open_storage/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud

	var/obj/item/weapon/storage/backpack/backpack = allocate(/obj/item/weapon/storage/backpack, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(backpack, slot_back), TRUE, "The backpack could not be equipped.")
	var/obj/item/weapon/storage/belt/utility/belt = allocate(/obj/item/weapon/storage/belt/utility, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(belt, slot_belt), TRUE, "The belt could not be equipped.")
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, wearer)
	wearer.l_store = pen
	wearer.update_inv_pockets()
	module.refresh_pai_hud()

	TEST_ASSERT_EQUAL(hud.back_slot.screen_item, backpack, "The backpack slot does not show the worn backpack.")
	TEST_ASSERT_EQUAL(hud.belt_slot.screen_item, belt, "The belt slot does not show the worn belt.")
	TEST_ASSERT_EQUAL(hud.l_store_slot.screen_item, pen, "The left pocket slot does not show its item.")
	TEST_ASSERT_NULL(hud.r_store_slot.screen_item, "The empty right pocket registered an item.")
	TEST_ASSERT(backpack in hud.inventory_screen_items, "The backpack atom is not in the registered slot items.")

	// Storage containers open on the pAI's own screen (show_to path, pinned by last_storage_user).
	module.last_storage_user = null
	TEST_ASSERT_EQUAL(hud.handle_click(hud.back_slot, pai), TRUE, "The mirrored backpack slot refused the pAI.")
	TEST_ASSERT_EQUAL(module.last_storage_user, pai, "The backpack slot did not open the storage to the pAI.")
	module.last_storage_user = null
	TEST_ASSERT_EQUAL(hud.handle_click(hud.belt_slot, pai), TRUE, "The mirrored belt slot refused the pAI.")
	TEST_ASSERT_EQUAL(module.last_storage_user, pai, "The belt slot did not open the storage to the pAI.")

	// A foreign pAI cannot open the wearer's storage.
	module.last_storage_user = null
	var/mob/living/silicon/pai/stranger = make_pai()
	TEST_ASSERT_EQUAL(hud.handle_click(hud.back_slot, stranger), FALSE, "A foreign pAI clicked the wearer's backpack slot.")
	TEST_ASSERT_NULL(module.last_storage_user, "A foreign pAI opened the wearer's backpack.")

	// Plain worn items use the wearer-actor slot interaction: the pocket pen goes to the wearer's hand.
	TEST_ASSERT_NULL(wearer.get_active_hand(), "The wearer started with something in hand.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.l_store_slot, pai), TRUE, "The mirrored pocket slot refused the pAI.")
	TEST_ASSERT_EQUAL(wearer.get_active_hand(), pen, "The pocket click did not run the wearer's slot interaction.")

/datum/unit_test/pai_rig/mirrored_internals_reflects_and_toggles/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	var/obj/item/clothing/mask/breath/mask = allocate(/obj/item/clothing/mask/breath, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(mask, slot_wear_mask), TRUE, "The breath mask could not be equipped.")
	var/obj/item/weapon/tank/oxygen/tank = allocate(/obj/item/weapon/tank/oxygen, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(tank, slot_s_store), TRUE, "The oxygen tank could not be equipped.")
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.internals_obj.icon_state, "internal-oxy-0", "The internals indicator does not start off.")

	TEST_ASSERT_EQUAL(hud.handle_click(hud.internals_obj, pai), TRUE, "The mirrored internals indicator refused the pAI.")
	TEST_ASSERT_EQUAL(wearer.internal, tank, "The internals click did not turn the wearer's internals on.")
	TEST_ASSERT_EQUAL(hud.internals_obj.icon_state, "internal-oxy-1", "The internals indicator does not show the on state.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.internals_obj, pai), TRUE, "The mirrored internals indicator refused the second click.")
	TEST_ASSERT_NULL(wearer.internal, "The second internals click did not turn the wearer's internals off.")
	TEST_ASSERT_EQUAL(hud.internals_obj.icon_state, "internal-oxy-0", "The internals indicator does not show the off state.")

/datum/unit_test/pai_rig/new_mirrored_objects_leave_with_the_link/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	var/obj/item/weapon/storage/backpack/backpack = allocate(/obj/item/weapon/storage/backpack, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(backpack, slot_back), TRUE, "The backpack could not be equipped.")
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.back_slot.screen_item, backpack, "The backpack was not registered before the unlink.")

	for(var/datum/organ/external/organ in wearer.organs)
		for(var/obj/item/weapon/implant/rig_neural_link/I in organ.implants)
			I.remove(null)
	module.refresh_pai_hud()
	TEST_ASSERT_NULL(hud.move_obj, "The move-intent button survived losing the neural link.")
	TEST_ASSERT_NULL(hud.swap_obj, "The swap-hands button survived losing the neural link.")
	TEST_ASSERT_NULL(hud.drop_obj, "The drop button survived losing the neural link.")
	TEST_ASSERT_NULL(hud.back_slot, "The backpack slot survived losing the neural link.")
	TEST_ASSERT_NULL(hud.belt_slot, "The belt slot survived losing the neural link.")
	TEST_ASSERT_NULL(hud.l_store_slot, "The left pocket slot survived losing the neural link.")
	TEST_ASSERT_NULL(hud.r_store_slot, "The right pocket slot survived losing the neural link.")
	TEST_ASSERT_EQUAL(hud.inventory_screen_items.len, 0, "Item registrations survived losing the neural link.")
	TEST_ASSERT_EQUAL(backpack.loc, wearer, "Unlinking moved the wearer's backpack.")

	TEST_ASSERT(implant_neural_link(wearer), "The neural link implant could not be reinserted.")
	module.refresh_pai_hud()
	TEST_ASSERT_NOTNULL(hud.move_obj, "The move-intent button did not return with the neural link.")
	TEST_ASSERT_NOTNULL(hud.back_slot, "The backpack slot did not return with the neural link.")
	TEST_ASSERT_EQUAL(hud.back_slot.screen_item, backpack, "The backpack registration did not return with the neural link.")


// Every rig action mirror takes its source action button's screen_loc: the human
// action-bar slot assigned by update_action_buttons (action_button.dm:77-128), or
// the button's dragged slot when moved. The modules radial opener sits wherever
// the wearer's toggle_rig_modules button sits.
/datum/unit_test/pai_rig/mirrored_modules_button_matches_source_action_button/start()
	var/list/rig = make_worn_rig(null, null, FALSE, FALSE) //Hardsuit Control only: action mirrors are always present
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_NOTNULL(hud.modules_obj, "The rig modules mirror is missing.")
	var/datum/action/modules_action = hud.modules_obj.linked_action
	TEST_ASSERT_NOTNULL(modules_action, "The modules mirror has no linked action.")
	TEST_ASSERT_NOTNULL(modules_action.button, "The modules action has no source button.")
	TEST_ASSERT_NOTNULL(hud.modules_obj.screen_loc, "The modules mirror has no screen_loc.")
	TEST_ASSERT_EQUAL(hud.modules_obj.screen_loc, modules_action.button.screen_loc, "The modules mirror is not at the wearer's toggle_rig_modules action button position.")
	var/expected_number = 0
	for(var/datum/action/A in wearer.actions)
		expected_number++
		if(A == modules_action)
			break
	TEST_ASSERT_EQUAL(modules_action.button.screen_loc, hud.action_bar_loc(expected_number), "The source action button does not carry its human action-bar position.")

// Rig action button mirrors: one screen object per rig /datum/action/item_action
// granted to the wearer (suit/helmet/module), icon/state mirroring the human
// button glyph, click triggering the action with the wearer as actor.

/datum/unit_test/pai_rig/mirrored_rig_action_buttons_follow_the_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_EQUAL(hud.action_objs.len, 2, "The two rig suit action buttons were not mirrored.")
	TEST_ASSERT_NOTNULL(hud.modules_obj, "The toggle_rig_modules action mirror is missing.")
	var/obj/abstract/screen/pai_rig/rig_action/suit_action = null
	for(var/obj/abstract/screen/pai_rig/rig_action/R in hud.action_objs)
		TEST_ASSERT_NOTNULL(R.linked_action, "A rig action mirror has no linked action.")
		TEST_ASSERT_EQUAL(R.linked_action.owner, wearer, "A mirrored action is not owned by the wearer.")
		if(istype(R.linked_action, /datum/action/item_action/toggle_rig_suit))
			suit_action = R
	TEST_ASSERT_NOTNULL(suit_action, "The toggle_rig_suit action mirror is missing.")
	// Every mirror is built like the human action button: bordered background +
	// glyph overlay, and positioned at its source action button's screen_loc.
	for(var/obj/abstract/screen/pai_rig/rig_action/R in hud.action_objs)
		TEST_ASSERT_EQUAL(R.icon, 'icons/mob/actions.dmi', "A rig action mirror does not use the human action button background icon.")
		TEST_ASSERT_EQUAL(R.icon_state, "bg_default", "A rig action mirror does not show the bordered action button background.")
		TEST_ASSERT_EQUAL(R.overlays.len, 1, "A rig action mirror does not have its glyph overlay.")
		TEST_ASSERT_NOTNULL(R.screen_loc, "A rig action mirror has no screen_loc.")
		TEST_ASSERT_EQUAL(R.screen_loc, R.linked_action.button.screen_loc, "A rig action mirror is not at its source action button's screen_loc.")
	TEST_ASSERT_EQUAL(suit_action.overlays[1]:icon, suit.icon, "The suit action glyph does not use the suit icon.")
	TEST_ASSERT_EQUAL(suit_action.overlays[1]:icon_state, suit.icon_state, "The suit action glyph does not match the suit icon_state.")
	TEST_ASSERT_EQUAL(hud.modules_obj.overlays[1]:icon, 'icons/obj/module.dmi', "The modules action glyph does not use the module icon.")
	TEST_ASSERT_EQUAL(hud.modules_obj.overlays[1]:icon_state, "std_mod", "The modules action glyph does not use the module state.")
	TEST_ASSERT_EQUAL(suit_action.icon_state, suit_action.linked_action.button.icon_state, "The action mirror background state diverged from the source button.")
	TEST_ASSERT_EQUAL(suit_action.overlays.len, suit_action.linked_action.button.overlays.len, "The action mirror overlays diverged from the source button.")
	// A moved source button positions its mirror at the dragged loc.
	suit_action.linked_action.button.moved = "WEST+5:12,SOUTH:5"
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(suit_action.screen_loc, "WEST+5:12,SOUTH:5", "The action mirror did not follow the source button's moved slot.")
	suit_action.linked_action.button.moved = FALSE
	module.refresh_pai_hud()

	// Equipping the rig helmet grants its toggle_rig_light action: a third mirror.
	var/obj/item/clothing/head/helmet/space/rig/helmet = suit.H
	TEST_ASSERT_NOTNULL(helmet, "The rig suit has no built-in helmet.")
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(helmet, slot_head), TRUE, "The rig helmet could not be equipped.")
	TEST_ASSERT_EQUAL(helmet.rig, suit, "The helmet did not autolink to the rig suit.")
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.action_objs.len, 3, "The helmet light action was not mirrored.")
	var/obj/abstract/screen/pai_rig/rig_action/light_action = null
	for(var/obj/abstract/screen/pai_rig/rig_action/R in hud.action_objs)
		if(R.linked_action.target == helmet)
			light_action = R
	TEST_ASSERT_NOTNULL(light_action, "The toggle_rig_light action mirror is missing.")
	TEST_ASSERT(istype(light_action.linked_action, /datum/action/item_action/toggle_rig_light), "The helmet action is not the rig light action.")
	TEST_ASSERT_EQUAL(light_action.icon, 'icons/mob/actions.dmi', "The light action mirror does not use the human action button background icon.")
	TEST_ASSERT_EQUAL(light_action.icon_state, "bg_default", "The light action mirror does not show the bordered action button background.")
	TEST_ASSERT_EQUAL(light_action.screen_loc, light_action.linked_action.button.screen_loc, "The light action mirror is not at its source action button's screen_loc.")
	TEST_ASSERT_EQUAL(light_action.overlays[1]:icon_state, helmet.icon_state, "The light action glyph does not match the unlit helmet icon_state.")
	TEST_ASSERT_EQUAL(light_action.overlays[1]:icon_state, "rig0-engineering", "The helmet did not start unlit.")

	// Clicking flips the wearer's light and refreshes the mirror's icon state.
	TEST_ASSERT_EQUAL(hud.handle_click(light_action, pai), TRUE, "The mirrored light action refused the pAI.")
	TEST_ASSERT_EQUAL(helmet.on, TRUE, "The light action click did not turn the wearer's helmet light on.")
	TEST_ASSERT_EQUAL(helmet.icon_state, "rig1-engineering", "The helmet did not switch to its lit icon_state.")
	TEST_ASSERT_EQUAL(light_action.overlays[1]:icon_state, helmet.icon_state, "The light action glyph did not refresh to the lit icon_state.")
	TEST_ASSERT_EQUAL(hud.handle_click(light_action, pai), TRUE, "The mirrored light action refused the second click.")
	TEST_ASSERT_EQUAL(helmet.on, FALSE, "The second light action click did not turn the helmet light off.")
	TEST_ASSERT_EQUAL(light_action.overlays[1]:icon_state, helmet.icon_state, "The light action glyph did not refresh back to unlit.")

	// A foreign pAI cannot click the wearer's rig action buttons.
	var/mob/living/silicon/pai/stranger = make_pai()
	TEST_ASSERT_EQUAL(hud.handle_click(light_action, stranger), FALSE, "A foreign pAI clicked the wearer's light action.")
	TEST_ASSERT_EQUAL(helmet.on, FALSE, "A foreign pAI toggled the wearer's helmet light.")

/datum/unit_test/pai_rig/mirrored_equip_slots_show_items_and_clear_on_unequip/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.suit_obj.screen_item, suit, "The suit slot does not show the worn rig suit.")

	var/obj/item/clothing/under/color/grey/uniform = allocate(/obj/item/clothing/under/color/grey, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(uniform, slot_w_uniform), TRUE, "The uniform could not be equipped.")
	var/obj/item/weapon/card/id/id = allocate(/obj/item/weapon/card/id, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(id, slot_wear_id), TRUE, "The id could not be equipped.")
	var/obj/item/clothing/mask/breath/mask = allocate(/obj/item/clothing/mask/breath, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(mask, slot_wear_mask), TRUE, "The mask could not be equipped.")
	var/obj/item/clothing/head/helmet/space/rig/helmet = suit.H
	TEST_ASSERT_NOTNULL(helmet, "The rig suit has no built-in helmet.")
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(helmet, slot_head), TRUE, "The helmet could not be equipped.")
	var/obj/item/device/radio/headset/ears = allocate(/obj/item/device/radio/headset, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(ears, slot_ears), TRUE, "The headset could not be equipped.")
	var/obj/item/clothing/glasses/sunglasses/glasses = allocate(/obj/item/clothing/glasses/sunglasses, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(glasses, slot_glasses), TRUE, "The glasses could not be equipped.")
	var/obj/item/clothing/gloves/black/gloves = allocate(/obj/item/clothing/gloves/black, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(gloves, slot_gloves), TRUE, "The gloves could not be equipped.")
	var/obj/item/clothing/shoes/black/shoes = allocate(/obj/item/clothing/shoes/black, wearer)
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(shoes, slot_shoes), TRUE, "The shoes could not be equipped.")
	module.refresh_pai_hud()

	TEST_ASSERT_EQUAL(hud.w_uniform_slot.screen_item, uniform, "The uniform slot does not show the worn uniform.")
	TEST_ASSERT_EQUAL(hud.wear_id_slot.screen_item, id, "The id slot does not show the worn id.")
	TEST_ASSERT_EQUAL(hud.wear_mask_slot.screen_item, mask, "The mask slot does not show the worn mask.")
	TEST_ASSERT_EQUAL(hud.head_slot.screen_item, helmet, "The head slot does not show the worn helmet.")
	TEST_ASSERT_EQUAL(hud.ears_slot.screen_item, ears, "The ears slot does not show the worn headset.")
	TEST_ASSERT_EQUAL(hud.glasses_slot.screen_item, glasses, "The glasses slot does not show the worn glasses.")
	TEST_ASSERT_EQUAL(hud.gloves_slot.screen_item, gloves, "The gloves slot does not show the worn gloves.")
	TEST_ASSERT_EQUAL(hud.shoes_slot.screen_item, shoes, "The shoes slot does not show the worn shoes.")
	TEST_ASSERT(uniform.screen_loc == ui_iclothing, "The uniform atom is not at the human uniform slot location.")
	TEST_ASSERT(helmet.screen_loc == ui_head, "The helmet atom is not at the human head slot location.")

	// Unequipping clears the registration (and keeps the others).
	TEST_ASSERT(wearer.remove_from_mob(helmet), "The helmet could not be removed.")
	TEST_ASSERT(wearer.remove_from_mob(uniform), "The uniform could not be removed.")
	module.refresh_pai_hud()
	TEST_ASSERT_NULL(hud.head_slot.screen_item, "Removing the helmet left it registered in the head slot.")
	TEST_ASSERT_NULL(hud.w_uniform_slot.screen_item, "Removing the uniform left it registered in the uniform slot.")
	TEST_ASSERT(!(helmet in hud.inventory_screen_items), "The removed helmet is still in the registered slot items.")
	TEST_ASSERT(!(uniform in hud.inventory_screen_items), "The removed uniform is still in the registered slot items.")
	TEST_ASSERT_EQUAL(hud.wear_mask_slot.screen_item, mask, "Removing the helmet cleared the mask slot.")

	// A foreign pAI cannot click the wearer's equip slots.
	var/mob/living/silicon/pai/stranger = make_pai()
	TEST_ASSERT_EQUAL(hud.handle_click(hud.wear_mask_slot, stranger), FALSE, "A foreign pAI clicked the wearer's mask slot.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.head_slot, stranger), FALSE, "A foreign pAI clicked the wearer's head slot.")

/datum/unit_test/pai_rig/mirrored_expansion_is_revoked_on_eject/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	var/obj/item/clothing/head/helmet/space/rig/helmet = suit.H
	TEST_ASSERT_NOTNULL(helmet, "The rig suit has no built-in helmet.")
	TEST_ASSERT_EQUAL(wearer.equip_to_slot_or_del(helmet, slot_head), TRUE, "The rig helmet could not be equipped.")
	module.refresh_pai_hud()
	var/list/old_objects = hud.objects.Copy()
	var/list/old_actions = hud.action_objs.Copy()
	var/obj/abstract/screen/pai_rig/inventory/old_head = hud.head_slot
	TEST_ASSERT_EQUAL(old_actions.len, 3, "The eject fixture does not have all three rig action mirrors.")
	TEST_ASSERT_NOTNULL(old_head, "The eject fixture has no head slot.")

	var/mob/living/carbon/human/user = make_user()
	usr = user
	call(module, /atom/movable/proc/remove_pai)()
	usr = null
	TEST_ASSERT_NULL(module.pai_hud, "Ejecting left the mirrored HUD behind.")
	TEST_ASSERT(QDELETED(hud), "Ejecting did not destroy the mirrored HUD datum.")
	TEST_ASSERT_EQUAL(hud.objects.len, 0, "Ejecting left mirrored objects in the HUD list.")
	TEST_ASSERT_EQUAL(hud.action_objs.len, 0, "Ejecting left rig action mirrors in the HUD list.")
	TEST_ASSERT_EQUAL(hud.inventory_screen_items.len, 0, "Ejecting left item registrations behind.")
	for(var/obj/abstract/screen/pai_rig/O in old_objects)
		TEST_ASSERT(QDELETED(O), "Ejecting did not delete a mirrored object ([O.type]).")
	for(var/obj/abstract/screen/pai_rig/rig_action/R in old_actions)
		TEST_ASSERT(QDELETED(R), "Ejecting did not delete a rig action mirror.")
	TEST_ASSERT(QDELETED(old_head), "Ejecting did not delete the head slot object.")

// Aim (zone-select) and rest mirrors: the remaining human HUD body-control
// elements, plus the quick-equip and resist buttons.

/datum/unit_test/pai_rig/mirrored_aim_zone_select_follows_the_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_NOTNULL(hud.aim_obj, "The aim/zone-select doll is missing with the full link.")
	TEST_ASSERT_EQUAL(hud.aim_obj.icon_state, "zone_sel", "The aim doll does not use the human zone_sel icon_state.")
	TEST_ASSERT_EQUAL(hud.aim_obj.screen_loc, ui_zonesel, "The aim doll is not at the human zone-select location.")
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.aim_obj.selecting, LIMB_CHEST, "The aim doll does not start on the default chest zone.")
	TEST_ASSERT_EQUAL(hud.aim_obj.overlays.len, 1, "The aim doll has no per-zone overlay.")
	TEST_ASSERT_EQUAL(hud.aim_obj.overlays[1]:icon_state, LIMB_CHEST, "The aim overlay does not show the chest zone.")

	// Click goes through the human zone_sel Click mapping with the wearer as actor.
	// Right leg: icon_x 10-15, icon_y 4-9 (screen_objects.dm:276-283).
	TEST_ASSERT_EQUAL(hud.handle_click(hud.aim_obj, pai, "icon-x=10;icon-y=5"), TRUE, "The mirrored aim doll refused the pAI.")
	TEST_ASSERT_NOTNULL(wearer.zone_sel, "The aim click did not use/create the wearer's zone_sel.")
	TEST_ASSERT_EQUAL(wearer.zone_sel.selecting, LIMB_RIGHT_LEG, "The aim click did not select the human right-leg zone.")
	TEST_ASSERT_EQUAL(hud.aim_obj.selecting, LIMB_RIGHT_LEG, "The mirror did not follow the wearer's right-leg zone.")
	TEST_ASSERT_EQUAL(hud.aim_obj.overlays[1]:icon_state, LIMB_RIGHT_LEG, "The aim overlay did not refresh to the right-leg zone.")

	// Mouth: icon_x 15-17, icon_y 23-24.
	TEST_ASSERT_EQUAL(hud.handle_click(hud.aim_obj, pai, "icon-x=16;icon-y=23"), TRUE, "The mirrored aim doll refused the mouth click.")
	TEST_ASSERT_EQUAL(wearer.zone_sel.selecting, "mouth", "The aim click did not select the human mouth zone.")
	TEST_ASSERT_EQUAL(hud.aim_obj.overlays[1]:icon_state, "mouth", "The aim overlay did not refresh to the mouth zone.")

	// Chest: icon_x 12-20, icon_y 14-22.
	TEST_ASSERT_EQUAL(hud.handle_click(hud.aim_obj, pai, "icon-x=14;icon-y=20"), TRUE, "The mirrored aim doll refused the chest click.")
	TEST_ASSERT_EQUAL(wearer.zone_sel.selecting, LIMB_CHEST, "The aim click did not select the human chest zone.")

	// The wearer changing zone from their own client is picked up by the next refresh/update.
	wearer.zone_sel.selecting = LIMB_HEAD
	wearer.zone_sel.update_icon()
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.aim_obj.selecting, LIMB_HEAD, "The mirror did not sync the wearer's own zone change.")
	TEST_ASSERT_EQUAL(hud.aim_obj.overlays[1]:icon_state, LIMB_HEAD, "The aim overlay did not sync the wearer's own zone change.")

	// A foreign pAI cannot aim for the wearer.
	var/mob/living/silicon/pai/stranger = make_pai()
	TEST_ASSERT_EQUAL(hud.handle_click(hud.aim_obj, stranger, "icon-x=10;icon-y=5"), FALSE, "A foreign pAI clicked the wearer's aim doll.")
	TEST_ASSERT_EQUAL(wearer.zone_sel.selecting, LIMB_HEAD, "A foreign pAI changed the wearer's aim zone.")

	// Link loss and eject remove the body-side aim doll.
	for(var/datum/organ/external/organ in wearer.organs)
		for(var/obj/item/weapon/implant/rig_neural_link/I in organ.implants)
			I.remove(null)
	module.refresh_pai_hud()
	TEST_ASSERT_NULL(hud.aim_obj, "The aim doll survived losing the neural link.")

/datum/unit_test/pai_rig/mirrored_rest_button_toggles_the_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_NOTNULL(hud.rest_obj, "The rest button is missing with the full link.")
	TEST_ASSERT_EQUAL(hud.rest_obj.screen_loc, ui_rest, "The rest button is not at the human rest location.")
	TEST_ASSERT_EQUAL(hud.rest_obj.icon_state, "act_rest_off", "The rest button does not start in the resting-off state.")
	TEST_ASSERT_EQUAL(wearer.resting, FALSE, "The wearer starts resting.")

	TEST_ASSERT_EQUAL(hud.handle_click(hud.rest_obj, pai), TRUE, "The mirrored rest button refused the pAI.")
	TEST_ASSERT_EQUAL(wearer.resting, TRUE, "The rest click did not put the wearer down to rest.")
	TEST_ASSERT_EQUAL(hud.rest_obj.icon_state, "act_rest_on", "The rest button did not refresh to the resting-on state.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.rest_obj, pai), TRUE, "The mirrored rest button refused the second click.")
	TEST_ASSERT_EQUAL(wearer.resting, FALSE, "The second rest click did not stand the wearer up.")
	TEST_ASSERT_EQUAL(hud.rest_obj.icon_state, "act_rest_off", "The rest button did not refresh back to the resting-off state.")

	var/mob/living/silicon/pai/stranger = make_pai()
	TEST_ASSERT_EQUAL(hud.handle_click(hud.rest_obj, stranger), FALSE, "A foreign pAI clicked the wearer's rest button.")
	TEST_ASSERT_EQUAL(wearer.resting, FALSE, "A foreign pAI changed the wearer's rest state.")

/datum/unit_test/pai_rig/mirrored_equip_and_resist_buttons_act_on_the_wearer/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_NOTNULL(hud.equip_obj, "The equip button is missing with the full link.")
	TEST_ASSERT_NOTNULL(hud.resist_obj, "The resist button is missing with the full link.")
	TEST_ASSERT_EQUAL(hud.equip_obj.icon_state, "act_equip", "The equip button does not use the human act_equip state.")
	TEST_ASSERT_EQUAL(hud.resist_obj.icon_state, "act_resist", "The resist button does not use the human act_resist state.")

	// Quick-equip moves the wearer's active-hand helmet into the head slot, and the
	// mirrored head slot picks up the newly worn atom.
	var/obj/item/clothing/head/helmet/helmet = allocate(/obj/item/clothing/head/helmet, wearer)
	TEST_ASSERT_EQUAL(wearer.put_in_active_hand(helmet), TRUE, "The helmet could not be put in the active hand.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.equip_obj, pai), TRUE, "The mirrored equip button refused the pAI.")
	TEST_ASSERT_EQUAL(wearer.head, helmet, "The equip click did not quick-equip the helmet to the wearer's head.")
	TEST_ASSERT_EQUAL(hud.head_slot.screen_item, helmet, "The head slot did not pick up the quick-equipped helmet.")

	// Resist runs the human handler for the wearer (safe no-op when unrestrained).
	TEST_ASSERT_EQUAL(hud.handle_click(hud.resist_obj, pai), TRUE, "The mirrored resist button refused the pAI.")

	var/mob/living/silicon/pai/stranger = make_pai()
	TEST_ASSERT_EQUAL(hud.handle_click(hud.equip_obj, stranger), FALSE, "A foreign pAI clicked the wearer's equip button.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.resist_obj, stranger), FALSE, "A foreign pAI clicked the wearer's resist button.")

// Kick/bite attack-type mirrors (body-side) and the client-bound gun-mode toggle.

/datum/unit_test/pai_rig/mirrored_kick_and_bite_follow_attack_type/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_NOTNULL(hud.kick_obj, "The kick attack-type button is missing with the full link.")
	TEST_ASSERT_NOTNULL(hud.bite_obj, "The bite attack-type button is missing with the full link.")
	TEST_ASSERT_EQUAL(hud.kick_obj.icon_state, "act_kick", "The kick button does not start in the off state.")
	TEST_ASSERT_EQUAL(hud.bite_obj.icon_state, "act_bite", "The bite button does not start in the off state.")
	TEST_ASSERT_EQUAL(hud.kick_obj.screen_loc, ui_kick_bite, "The kick button is not at the human kick/bite location.")
	TEST_ASSERT_EQUAL(hud.bite_obj.screen_loc, ui_kick_bite, "The bite button is not at the human kick/bite location.")
	TEST_ASSERT_EQUAL(wearer.attack_type, NORMAL_ATTACK, "The wearer does not start on the normal attack type.")

	// Clicking kick selects kick (human set_attack_type handler with the wearer as actor).
	TEST_ASSERT_EQUAL(hud.handle_click(hud.kick_obj, pai), TRUE, "The mirrored kick button refused the pAI.")
	TEST_ASSERT_EQUAL(wearer.attack_type, ATTACK_KICK, "The kick click did not select the wearer's kick attack type.")
	TEST_ASSERT_EQUAL(hud.kick_obj.icon_state, "act_kick_on", "The kick button did not refresh to its on state.")
	TEST_ASSERT_EQUAL(hud.bite_obj.icon_state, "act_bite", "The bite button changed state on a kick.")

	// Clicking bite selects bite; clicking bite again toggles back to normal.
	TEST_ASSERT_EQUAL(hud.handle_click(hud.bite_obj, pai), TRUE, "The mirrored bite button refused the pAI.")
	TEST_ASSERT_EQUAL(wearer.attack_type, ATTACK_BITE, "The bite click did not select the wearer's bite attack type.")
	TEST_ASSERT_EQUAL(hud.bite_obj.icon_state, "act_bite_on", "The bite button did not refresh to its on state.")
	TEST_ASSERT_EQUAL(hud.kick_obj.icon_state, "act_kick", "The kick button stayed on after selecting bite.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.bite_obj, pai), TRUE, "The mirrored bite button refused the reset click.")
	TEST_ASSERT_EQUAL(wearer.attack_type, NORMAL_ATTACK, "The second bite click did not cycle back to the normal attack type.")
	TEST_ASSERT_EQUAL(hud.bite_obj.icon_state, "act_bite", "The bite button did not refresh back to its off state.")

	// A wearer-side attack-type change is synced by the next update()/refresh.
	wearer.attack_type = ATTACK_KICK
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.kick_obj.icon_state, "act_kick_on", "The kick mirror did not sync a wearer-side attack-type change.")

	// A foreign pAI cannot change the wearer's attack type.
	var/mob/living/silicon/pai/stranger = make_pai()
	TEST_ASSERT_EQUAL(hud.handle_click(hud.kick_obj, stranger), FALSE, "A foreign pAI clicked the wearer's kick button.")
	TEST_ASSERT_EQUAL(wearer.attack_type, ATTACK_KICK, "A foreign pAI changed the wearer's attack type.")

	// HC-only has no body-side attack-type buttons; link loss drops them.
	var/list/hc = make_worn_rig(null, null, FALSE, FALSE)
	var/datum/pai_rig_hud/hchud = hc["module"].pai_hud
	TEST_ASSERT_NULL(hchud.kick_obj, "The kick button exists without the neural link.")
	TEST_ASSERT_NULL(hchud.bite_obj, "The bite button exists without the neural link.")
	for(var/datum/organ/external/organ in wearer.organs)
		for(var/obj/item/weapon/implant/rig_neural_link/I in organ.implants)
			I.remove(null)
	module.refresh_pai_hud()
	TEST_ASSERT_NULL(hud.kick_obj, "The kick button survived losing the neural link.")
	TEST_ASSERT_NULL(hud.bite_obj, "The bite button survived losing the neural link.")

/datum/unit_test/pai_rig/mirrored_gun_mode_follows_the_wearer_client/start()
	// Trace: the human gun-mode button is /obj/abstract/screen/gun/mode (human.dm:447-452);
	// its click calls usr.client.ToggleGunMode() (screen_objects.dm:637-638). The state is
	// the server-side /client var gun_mode (targeting.dm:256-260), flipped by
	// /client/proc ToggleGunMode (targeting.dm:300-312) which also drives the wearer's
	// gun_setting_icon and client.add_gun_icons() permission buttons. It is client-bound:
	// without a wearer /client there is no gun-mode state to mirror or toggle, so the
	// button mirrors the off state and a clientless click is refused (no fake client state).
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_NULL(wearer.client, "The headless fixture unexpectedly has a wearer client.")
	TEST_ASSERT_NOTNULL(hud.gun_mode_obj, "The gun-mode toggle is missing with the full link.")
	TEST_ASSERT_EQUAL(hud.gun_mode_obj.icon_state, "gun0", "The gun-mode toggle does not show the default off state.")
	TEST_ASSERT_EQUAL(hud.gun_mode_obj.screen_loc, ui_gun_select, "The gun-mode toggle is not at the human gun-mode location.")
	TEST_ASSERT_EQUAL(hud.handle_click(hud.gun_mode_obj, pai), FALSE, "A clientless wearer was toggled into gun mode.")

	// The targeting permission sub-buttons (client.add_gun_icons, targeting.dm:263-282)
	// are client-screen state for a targeting gun and are not mirrored as widgets.
	for(var/obj/abstract/screen/pai_rig/O in hud.objects)
		TEST_ASSERT_NOTEQUAL(O.name, "Allow Walking", "A gun targeting permission sub-button was mirrored.")
		TEST_ASSERT_NOTEQUAL(O.name, "Allow Running", "A gun targeting permission sub-button was mirrored.")
		TEST_ASSERT_NOTEQUAL(O.name, "Allow Item Use", "A gun targeting permission sub-button was mirrored.")

	var/mob/living/silicon/pai/stranger = make_pai()
	TEST_ASSERT_EQUAL(hud.handle_click(hud.gun_mode_obj, stranger), FALSE, "A foreign pAI clicked the wearer's gun-mode toggle.")

	var/list/hc = make_worn_rig(null, null, FALSE, FALSE)
	TEST_ASSERT_NULL(hc["module"].pai_hud.gun_mode_obj, "The gun-mode toggle exists without the neural link.")
	for(var/datum/organ/external/organ in wearer.organs)
		for(var/obj/item/weapon/implant/rig_neural_link/I in organ.implants)
			I.remove(null)
	module.refresh_pai_hud()
	TEST_ASSERT_NULL(hud.gun_mode_obj, "The gun-mode toggle survived losing the neural link.")


// Neural-link power draw: passive linked drain rides rig.process_rig_modules()
// through get_power_usage(); dead cells drop the link; forwarded body-control
// clicks and successful throws pay RIG_NL_ACTION_POWER; movement stays 5/step.

/datum/unit_test/pai_rig/neural_link_passive_drain/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	// Passive modules activate with the sealed suit (initialize_suit activates every
	// installed module); process_rig_modules drains each activated module per tick.
	module.activated = TRUE
	suit.activated = TRUE
	var/before = suit.cell.charge
	suit.process_rig_modules()
	TEST_ASSERT_EQUAL(suit.cell.charge, before - RIG_NL_PASSIVE_POWER, "A linked process tick did not drain RIG_NL_PASSIVE_POWER.")
	suit.process_rig_modules()
	TEST_ASSERT_EQUAL(suit.cell.charge, before - 2 * RIG_NL_PASSIVE_POWER, "The second linked process tick did not drain the passive rate.")

	// Hardsuit Control alone (no Neural Link/implant): zero drain.
	var/list/hc = make_worn_rig(null, null, FALSE, FALSE)
	var/obj/item/rig_module/ai_container/hc_module = hc["module"]
	var/obj/item/clothing/suit/space/rig/hc_suit = hc["suit"]
	hc_module.activated = TRUE
	hc_suit.activated = TRUE
	var/hc_before = hc_suit.cell.charge
	hc_suit.process_rig_modules()
	TEST_ASSERT_EQUAL(hc_suit.cell.charge, hc_before, "A Hardsuit-Control-only slot drained the cell.")

	// Unslotted module (no pAI card): zero drain.
	var/obj/item/clothing/suit/space/rig/empty_suit = make_suit()
	var/obj/item/rig_module/ai_container/empty_module = make_module()
	TEST_ASSERT_EQUAL(empty_suit.install_module(empty_module, null), TRUE, "The empty ai_container could not be installed.")
	empty_module.activated = TRUE
	empty_suit.activated = TRUE
	var/empty_before = empty_suit.cell.charge
	empty_suit.process_rig_modules()
	TEST_ASSERT_EQUAL(empty_suit.cell.charge, empty_before, "An unslotted ai_container drained the cell.")

/datum/unit_test/pai_rig/dead_cell_drops_the_neural_link/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	suit.cell.charge = 0
	TEST_ASSERT_EQUAL(module.pai_neural_linked(pai), FALSE, "The neural link stayed up on a dead cell.")

	var/turf/adjacent = get_step(wearer, EAST)
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, adjacent)
	TEST_ASSERT_EQUAL(module.on_integrated_pai_click(pai, pen, ""), FALSE, "Hands worked on a dead cell.")
	TEST_ASSERT_EQUAL(pen.loc, adjacent, "A dead-cell click moved the pen.")
	var/obj/item/weapon/pen/held = allocate(/obj/item/weapon/pen, wearer)
	TEST_ASSERT_EQUAL(wearer.put_in_active_hand(held), TRUE, "The pen could not be put in the active hand.")
	pai.dir = EAST
	TEST_ASSERT_EQUAL(module.throwkey_integrated_pai(pai), FALSE, "Throw worked on a dead cell.")
	TEST_ASSERT_EQUAL(wearer.get_active_hand(), held, "The dead-cell throw took the item.")
	wearer.stat = UNCONSCIOUS
	var/turf/before = get_turf(wearer)
	TEST_ASSERT_EQUAL(module.pAImove(pai, EAST), FALSE, "Movement worked on a dead cell.")
	TEST_ASSERT_EQUAL(suit.forced_move(EAST, pai), FALSE, "forced_move worked on a dead cell.")
	TEST_ASSERT_EQUAL(get_turf(wearer), before, "The wearer moved on a dead cell.")

	// Body HUD follows the predicate change; rig-side objects and check-charge stay.
	module.refresh_pai_hud()
	TEST_ASSERT_NULL(module.pai_hud.left_hand, "Body HUD hands stayed on a dead cell.")
	TEST_ASSERT_NULL(module.pai_hud.aim_obj, "Body HUD aim stayed on a dead cell.")
	TEST_ASSERT_NULL(module.pai_hud.back_slot, "Body HUD inventory stayed on a dead cell.")
	TEST_ASSERT_EQUAL(module.pai_hud.objects.len, 4, "Rig-side objects were dropped on a dead cell.")
	TEST_ASSERT_EQUAL(module.ai_check_charge(pai), TRUE, "Check charge stopped working on a dead cell.")

/datum/unit_test/pai_rig/neural_link_action_costs/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/silicon/pai/pai = rig["pai"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/start_charge = suit.cell.charge

	// Forwarded click: charged exactly once.
	var/turf/adjacent = get_step(wearer, EAST)
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, adjacent)
	TEST_ASSERT_EQUAL(module.on_integrated_pai_click(pai, pen, ""), TRUE, "The linked pickup click was refused.")
	TEST_ASSERT_EQUAL(wearer.get_active_hand(), pen, "The pickup click did not move the pen to the wearer's hand.")
	TEST_ASSERT_EQUAL(suit.cell.charge, start_charge - RIG_NL_ACTION_POWER, "A forwarded click did not charge exactly RIG_NL_ACTION_POWER.")

	// Successful throw: charged exactly once.
	pai.dir = EAST
	var/before_throw = suit.cell.charge
	TEST_ASSERT_EQUAL(module.throwkey_integrated_pai(pai), TRUE, "The linked throw was refused.")
	TEST_ASSERT_EQUAL(suit.cell.charge, before_throw - RIG_NL_ACTION_POWER, "A successful throw did not charge exactly RIG_NL_ACTION_POWER.")

	// Refused attempts deduct nothing: out of range, foreign pAI, empty-hand throw.
	var/obj/item/weapon/pen/far_pen = allocate(/obj/item/weapon/pen, get_step(adjacent, EAST))
	var/before_refusals = suit.cell.charge
	TEST_ASSERT_EQUAL(module.on_integrated_pai_click(pai, far_pen, ""), FALSE, "An out-of-range click was forwarded.")
	TEST_ASSERT_EQUAL(suit.cell.charge, before_refusals, "An out-of-range click charged the cell.")
	var/mob/living/silicon/pai/stranger = make_pai()
	var/obj/item/weapon/pen/other_pen = allocate(/obj/item/weapon/pen, adjacent)
	TEST_ASSERT_EQUAL(module.on_integrated_pai_click(stranger, other_pen, ""), FALSE, "A foreign pAI click was forwarded.")
	TEST_ASSERT_EQUAL(suit.cell.charge, before_refusals, "A foreign pAI click charged the wearer's cell.")
	TEST_ASSERT_EQUAL(module.throwkey_integrated_pai(pai), FALSE, "An empty-hand throw reported success.")
	TEST_ASSERT_EQUAL(suit.cell.charge, before_refusals, "An empty-hand throw charged the cell.")

	// Movement keeps its own 5/step cost and is not double-charged by the action path.
	wearer.stat = UNCONSCIOUS
	suit.wearer_move_delay = 0
	var/before_move = suit.cell.charge
	TEST_ASSERT_EQUAL(module.pAImove(pai, EAST), TRUE, "The linked pAI step was refused.")
	TEST_ASSERT_EQUAL(suit.cell.charge, before_move - RIG_AI_MOVE_POWER, "A pAI step charged anything other than RIG_AI_MOVE_POWER.")

/datum/unit_test/pai_rig/mirrored_hud_carries_the_silicon_tint/start()
	var/list/rig = make_worn_rig()
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/mob/living/carbon/human/wearer = rig["wearer"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	var/obj/item/tool/crowbar/crowbar = allocate(/obj/item/tool/crowbar, wearer)
	TEST_ASSERT_EQUAL(wearer.put_in_active_hand(crowbar), TRUE, "The crowbar could not be put in the active hand.")
	module.refresh_pai_hud()
	var/list/human_skin = list(hud.right_hand, hud.left_hand, hud.intent_obj, hud.pull_obj, hud.throw_obj, hud.move_obj, hud.swap_obj, hud.swap_obj2, hud.drop_obj, hud.rest_obj, hud.resist_obj, hud.equip_obj, hud.aim_obj, hud.kick_obj, hud.bite_obj, hud.back_slot, hud.belt_slot, hud.wear_id_slot, hud.wear_mask_slot, hud.head_slot, hud.ears_slot, hud.glasses_slot, hud.gloves_slot, hud.shoes_slot, hud.suit_obj)
	for(var/obj/abstract/screen/pai_rig/O in human_skin)
		TEST_ASSERT_NOTNULL(O, "A representative mirrored object is missing for the skin pin.")
		TEST_ASSERT_EQUAL(O.icon, 'icons/mob/screen1_White.dmi', "[O.type] does not use the human HUD skin icons.")
		TEST_ASSERT(has_icon(O.icon, O.icon_state), "[O.type] icon_state does not exist in the human HUD skin.")
		TEST_ASSERT_EQUAL(O.color, null, "[O.type] still carries a transform tint.")
	TEST_ASSERT_EQUAL(hud.internals_obj.icon, 'icons/mob/screen1.dmi', "The internals indicator does not use the human screen1.dmi states.")
	TEST_ASSERT_EQUAL(hud.gun_mode_obj.icon, 'icons/mob/screen1.dmi', "The gun-mode toggle does not use the human screen1.dmi states.")
	TEST_ASSERT_EQUAL(hud.battery_obj.icon, 'icons/mob/pai_charge.dmi', "The battery indicator is not the sole portrait charge icon user.")
	for(var/obj/abstract/screen/pai_rig/O in hud.objects)
		if(O != hud.battery_obj)
			TEST_ASSERT_NOTEQUAL(O.icon, 'icons/mob/pai_charge.dmi', "A non-battery object uses the charge icon file.")
	TEST_ASSERT_EQUAL(crowbar.color, null, "The held item atom glyph was tinted instead of staying native.")

/datum/unit_test/pai_rig/mirrored_battery_indicator_follows_the_rig_cell/start()
	var/list/rig = make_worn_rig(null, null, FALSE, FALSE) //Hardsuit Control only
	var/obj/item/rig_module/ai_container/module = rig["module"]
	var/obj/item/clothing/suit/space/rig/suit = rig["suit"]
	var/datum/pai_rig_hud/hud = module.pai_hud
	TEST_ASSERT_NOTNULL(hud.battery_obj, "The battery indicator is not a rig-side object.")
	TEST_ASSERT_EQUAL(hud.battery_obj.icon, 'icons/mob/pai_charge.dmi', "The battery indicator does not use the ported Bay charge icons.")
	TEST_ASSERT_EQUAL(hud.battery_obj.icon_state, "charge4", "A full cell is not shown at charge4.")
	suit.cell.maxcharge = 100
	// Bay formula: clamp(ceil(percent/25), 0, 4); percent is rounded by the cell.
	for(var/spec in list(list(0, "charge0"), list(1, "charge1"), list(25, "charge1"), list(26, "charge2"), list(50, "charge2"), list(75, "charge3"), list(100, "charge4")))
		suit.cell.charge = spec[1]
		module.refresh_pai_hud()
		TEST_ASSERT_EQUAL(hud.battery_obj.icon_state, spec[2], "The battery indicator does not follow the Bay percent band at [spec[1]]%.")
	// Missing cell -> charge-empty.
	qdel(suit.cell)
	suit.cell = null
	module.refresh_pai_hud()
	TEST_ASSERT_EQUAL(hud.battery_obj.icon_state, "charge-empty", "A missing cell does not show charge-empty.")
