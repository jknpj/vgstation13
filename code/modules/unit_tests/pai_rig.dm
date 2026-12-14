// The rigsuit integrated intelligence (pAI) module: insertion gating, the verb
// holder in the slotted pAI's contents, the verb actions, suit movement gating,
// access while slotted and the teardown exits.
//
// No module damage gate is tested: rig modules have no damage states on this
// branch yet (that is step 6c).

/mob/living/silicon/pai/pai_rig_test
/mob/living/silicon/pai/pai_rig_test/pai_has_client()
	return TRUE

/datum/unit_test/pai_rig
	abstract_type = /datum/unit_test/pai_rig

/datum/unit_test/pai_rig/proc/make_pai(turf/where)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, where)
	var/mob/living/silicon/pai/pai = allocate(/mob/living/silicon/pai/pai_rig_test, card)
	card.setPersonality(pai)
	return pai

/datum/unit_test/pai_rig/proc/make_suit()
	return allocate(/obj/item/clothing/suit/space/rig)

/datum/unit_test/pai_rig/proc/make_module()
	return allocate(/obj/item/rig_module/ai_container)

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
/datum/unit_test/pai_rig/proc/make_worn_rig(var/mob/living/carbon/human/wearer, var/mob/user)
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/ai_container/module = make_module()
	if(!wearer)
		wearer = make_user()
	if(!user)
		user = make_user()
	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "The ai_container could not be installed on a fresh suit.")
	var/mob/living/silicon/pai/pai = make_pai()
	TEST_ASSERT(insert_pai(module, pai, user), "The pAI card was not slotted into an installed ai_container.")
	wearer.equip_to_slot_or_del(suit, slot_wear_suit)
	TEST_ASSERT_EQUAL(suit.wearer, wearer, "The suit is not worn by the test human after equipping it.")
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
	var/obj/item/rig_module/ai_container/module = make_module()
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
	var/mob/living/silicon/pai/pai = rig["pai"]

	TEST_ASSERT_NULL(pai.silence_time, "A fresh pAI is already silenced.")
	module.emp_act(1)
	TEST_ASSERT_NOTNULL(pai.silence_time, "The EMP did not reach the slotted pAI.")
	TEST_ASSERT(pai.silence_time > world.time, "The slotted pAI's silence is not in the future.")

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
