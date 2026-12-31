/datum/unit_test/clockwork_slab
	abstract_type = /datum/unit_test/clockwork_slab

/datum/unit_test/clockwork_slab/production/start()
	var/mob/living/carbon/human/servant_body = allocate(/mob/living/carbon/human, get_test_centre())
	servant_body.mind = new /datum/mind("clockwork_slab_production_unit_test") // minds must never be deleted
	servant_body.mind.current = servant_body
	var/datum/role/clockwork/servant/servant = allocate(/datum/role/clockwork/servant, null)
	servant.id = CLOCKWORK_SERVANT
	servant.AssignToRole(servant_body.mind, TRUE)
	var/obj/item/clockwork_slab/slab = allocate(/obj/item/clockwork_slab)
	slab.set_focus(CLOCK_VANGUARD)

	TEST_ASSERT_EQUAL(slab.produce(), FALSE, "A slab produced while it was on the floor.")
	TEST_ASSERT_EQUAL(slab.stored_components[CLOCK_VANGUARD], 0, "A slab on the floor stored a component.")

	var/mob/living/carbon/human/outsider = allocate(/mob/living/carbon/human, get_test_turf(1, 1))
	outsider.put_in_hands(slab)
	TEST_ASSERT(outsider.is_holding_item(slab), "The outsider could not hold the slab.")
	TEST_ASSERT_EQUAL(slab.produce(), FALSE, "A slab produced for a holder who is not a servant.")
	TEST_ASSERT_EQUAL(slab.stored_components[CLOCK_VANGUARD], 0, "A slab stored a component for a non-servant.")

	outsider.drop_from_inventory(slab)
	servant_body.put_in_hands(slab)
	TEST_ASSERT(servant_body.is_holding_item(slab), "The servant could not hold the slab.")
	TEST_ASSERT_EQUAL(slab.produce(), TRUE, "A slab held by a servant did not produce.")
	TEST_ASSERT_EQUAL(slab.stored_components[CLOCK_VANGUARD], 1, "The slab did not store its focus component.")

	for(var/i = 1 to CLOCK_SLAB_CAPACITY)
		slab.produce()
	TEST_ASSERT_EQUAL(slab.stored_components[CLOCK_VANGUARD], CLOCK_SLAB_CAPACITY, "The slab did not fill to its capacity.")
	TEST_ASSERT_EQUAL(slab.produce(), FALSE, "The slab produced past its capacity.")

/datum/unit_test/clockwork_slab/quickbind_cap/start()
	var/obj/item/clockwork_slab/slab = allocate(/obj/item/clockwork_slab)
	initialize_clockwork_scriptures()
	var/list/ids = list()
	for(var/id in clockwork_scriptures)
		var/datum/clockwork_scripture/S = clockwork_scriptures[id]
		if(S.quickbind_allowed)
			ids += id
		if(ids.len > CLOCK_QUICKBIND_MAX)
			break
	TEST_ASSERT(ids.len > CLOCK_QUICKBIND_MAX, "Not enough quickbindable scripture to test the cap.")
	for(var/index = 1 to CLOCK_QUICKBIND_MAX)
		TEST_ASSERT_EQUAL(slab.quickbind_scripture(ids[index]), TRUE, "Quickbind refused scripture in slot [index].")
	TEST_ASSERT_EQUAL(slab.quickbound.len, CLOCK_QUICKBIND_MAX, "Quickbind did not stop at the cap.")
	TEST_ASSERT_EQUAL(slab.quickbind_scripture(ids[CLOCK_QUICKBIND_MAX + 1]), FALSE, "Quickbind accepted a scripture past the cap.")
	TEST_ASSERT_EQUAL(slab.quickbound.len, CLOCK_QUICKBIND_MAX, "Quickbind grew past the cap.")
	TEST_ASSERT_EQUAL(slab.unbind_scripture(ids[1]), TRUE, "Unbind refused a bound scripture.")
	TEST_ASSERT_EQUAL(slab.quickbound.len, CLOCK_QUICKBIND_MAX - 1, "Unbind did not free a slot.")
	TEST_ASSERT_EQUAL(slab.quickbind_scripture(ids[CLOCK_QUICKBIND_MAX + 1]), TRUE, "Quickbind refused a scripture after an unbind.")

/datum/unit_test/clockwork_slab/read/start()
	var/mob/living/carbon/human/outsider = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	var/obj/item/clockwork_slab/slab = allocate(/obj/item/clockwork_slab, get_test_turf(1, 0))
	outsider.confused = 0
	slab.attack_self(outsider)
	TEST_ASSERT(outsider.confused > 0, "A non-servant reading the slab was not confused.")
	TEST_ASSERT_EQUAL(outsider.getFireLoss(), 0, "A non-cultist reading the slab was burned.")

	var/mob/living/carbon/human/blood_cultist = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	blood_cultist.mind = new /datum/mind("clockwork_slab_read_unit_test") // minds must never be deleted
	blood_cultist.mind.current = blood_cultist
	var/datum/role/cultist/cult_role = allocate(/datum/role/cultist, null)
	blood_cultist.mind.antag_roles[CULTIST] = cult_role
	blood_cultist.confused = 0
	slab.attack_self(blood_cultist)
	TEST_ASSERT(blood_cultist.confused > 0, "A blood cultist reading the slab was not confused.")
	TEST_ASSERT(blood_cultist.getFireLoss() > 0, "A blood cultist reading the slab was not burned.")
