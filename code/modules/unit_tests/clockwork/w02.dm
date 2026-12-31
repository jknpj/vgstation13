/datum/unit_test/clockwork_slab
	abstract_type = /datum/unit_test/clockwork_slab
	var/datum/faction/clockwork/test_faction = null

/datum/unit_test/clockwork_slab/Destroy()
	if(test_faction && ticker && ticker.mode)
		ticker.mode.factions -= test_faction
	test_faction = null
	clockwork_holomap_claim_overlays = list()
	clockwork_holomap_claimed_areas = list()
	clockwork_slab_records = list("conversions" = 0, "harvests" = 0)
	clockwork_slab_faction = null
	return ..()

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

/datum/unit_test/clockwork_slab/records_next_tier/start()
	test_faction = allocate(/datum/faction/clockwork)
	if(ticker && ticker.mode)
		ticker.mode.factions += test_faction
	var/mob/living/carbon/human/servant = allocate(/mob/living/carbon/human, get_test_centre())
	servant.mind = new /datum/mind("clockwork_slab_records_unit_test")
	servant.mind.current = servant
	var/datum/role/clockwork/servant/role = allocate(/datum/role/clockwork/servant, null, test_faction, CLOCKWORK_SERVANT)
	servant.mind.antag_roles[CLOCKWORK_SERVANT] = role
	var/obj/item/clockwork_slab/slab = allocate(/obj/item/clockwork_slab, servant.loc)
	servant.put_in_hands(slab)
	var/list/data = slab.ui_data(servant)
	var/list/progress = data["tier_progress"]
	TEST_ASSERT(progress && progress.len, "The next tier should list its progress bars.")
	for(var/list/bar in progress)
		TEST_ASSERT(bar["key"] in list("caches", "cv", "obelisks", "machines"), "The next tier listed [bar["key"]], which is not a machinery or CV goal.")
	var/list/records = data["records"]
	TEST_ASSERT_EQUAL(records["conversions"], 0, "A fresh cult should have no conversions.")
	TEST_ASSERT_EQUAL(records["harvests"], 0, "A fresh cult should have no harvests.")
	INVOKE_EVENT(test_faction, /event/clockwork_servant_added, "M" = servant.mind, "source" = CLOCK_SERVANT_SOURCE_ROUNDSTART)
	INVOKE_EVENT(test_faction, /event/clockwork_harvested, "M" = servant.mind)
	data = slab.ui_data(servant)
	TEST_ASSERT_EQUAL(data["records"]["conversions"], 0, "A roundstart servant should not count as a conversion.")
	INVOKE_EVENT(test_faction, /event/clockwork_servant_added, "M" = servant.mind, "source" = "unit_test")
	data = slab.ui_data(servant)
	TEST_ASSERT_EQUAL(data["records"]["conversions"], 1, "An added servant should count as a conversion.")
	TEST_ASSERT_EQUAL(data["records"]["harvests"], 1, "A harvest should count.")
	for(var/key in data["records"])
		TEST_ASSERT(!findtext(key, "servant"), "Records showed an active servant count.")
	TEST_ASSERT_EQUAL(data["schism"], get_clockwork_schism_line(), "Records did not show the schism line.")

/datum/unit_test/clockwork_slab/dormant_brass/start()
	var/list/dormant_types = list(
		/turf/simulated/wall/mineral/clockwork/w02_dormant,
		/turf/simulated/wall/r_wall/mineral/clockwork/w02_dormant,
		/turf/simulated/floor/mineral/clockwork/w02_dormant,
	)
	var/list/awake_types = list(
		/turf/simulated/wall/mineral/clockwork/w02_awake,
		/turf/simulated/wall/r_wall/mineral/clockwork/w02_awake,
		/turf/simulated/floor/mineral/clockwork/w02_awake,
	)
	var/dx = 0
	for(var/dormant_type in dormant_types)
		var/turf/B = get_test_turf(dx, 0)
		B.ChangeTurf(dormant_type)
		TEST_ASSERT_EQUAL(get_test_turf(dx, 0).is_clockwork_brass(), FALSE, "Dormant [dormant_type] counted as brass.")
		dx++
	for(var/awake_type in awake_types)
		var/turf/B = get_test_turf(dx, 0)
		B.ChangeTurf(awake_type)
		TEST_ASSERT_EQUAL(get_test_turf(dx, 0).is_clockwork_brass(), TRUE, "Awake [awake_type] did not count as brass.")
		dx++

/datum/unit_test/clockwork_slab/focus_cooldown/start()
	test_faction = allocate(/datum/faction/clockwork)
	if(ticker && ticker.mode)
		ticker.mode.factions += test_faction
	var/mob/living/carbon/human/servant = allocate(/mob/living/carbon/human, get_test_centre())
	servant.mind = new /datum/mind("clockwork_slab_focus_unit_test")
	servant.mind.current = servant
	var/datum/role/clockwork/servant/role = allocate(/datum/role/clockwork/servant, null, test_faction, CLOCKWORK_SERVANT)
	servant.mind.antag_roles[CLOCKWORK_SERVANT] = role
	var/obj/item/clockwork_slab/slab = allocate(/obj/item/clockwork_slab, servant.loc)
	servant.put_in_hands(slab)
	TEST_ASSERT_EQUAL(slab.ui_data(servant)["focus_change_ready"], TRUE, "The first focus pick should be allowed.")
	TEST_ASSERT_EQUAL(slab.set_focus(CLOCK_VANGUARD), TRUE, "The first focus pick was refused.")
	TEST_ASSERT_EQUAL(slab.set_focus(CLOCK_REPLICANT), FALSE, "A focus change during the cooldown succeeded.")
	TEST_ASSERT_EQUAL(slab.get_focus(), CLOCK_VANGUARD, "A refused focus change altered the focus.")
	TEST_ASSERT_EQUAL(role.focus, CLOCK_VANGUARD, "A refused focus change altered the role focus.")
	TEST_ASSERT_EQUAL(slab.ui_data(servant)["focus_change_ready"], FALSE, "The window did not show the focus cooldown.")
	role.focus_change_ready_at = world.time - 1
	TEST_ASSERT_EQUAL(slab.ui_data(servant)["focus_change_ready"], TRUE, "The window kept the focus control locked after the cooldown.")
	TEST_ASSERT_EQUAL(slab.set_focus(CLOCK_REPLICANT), TRUE, "A focus change after the cooldown was refused.")
	TEST_ASSERT_EQUAL(slab.get_focus(), CLOCK_REPLICANT, "The focus did not change after the cooldown.")

/datum/unit_test/clockwork_slab/holomap_claim/start()
	test_faction = allocate(/datum/faction/clockwork)
	if(ticker && ticker.mode)
		ticker.mode.factions += test_faction
	var/turf/T = get_test_centre()
	var/area/A = get_area(T)
	var/z = T.z
	var/px = T.x + (map.holomap_offset_x.len >= z ? map.holomap_offset_x[z] : 0)
	var/py = T.y + (map.holomap_offset_y.len >= z ? map.holomap_offset_y[z] : 0)
	TEST_ASSERT_NULL(get_clockwork_claim_overlay(z), "An unclaimed station should have no tinted holomap.")
	INVOKE_EVENT(test_faction, /event/clockwork_area_claimed, "A" = A, "claimed" = TRUE)
	var/icon/claimed = get_clockwork_claim_overlay(z)
	TEST_ASSERT_NOTNULL(claimed, "A claimed area should tint the holomap.")
	if(claimed)
		var/pixel = claimed.GetPixel(px, py)
		TEST_ASSERT(findtext(lowertext(pixel), "7a560a"), "A claimed area was tinted [pixel] instead of the deep gold color.")
	INVOKE_EVENT(test_faction, /event/clockwork_area_claimed, "A" = A, "claimed" = FALSE)
	TEST_ASSERT_NULL(get_clockwork_claim_overlay(z), "A released area should remove its holomap tint.")
	for(var/dx = 0 to CLOCK_HOLOMAP_TINT_THRESHOLD - 1)
		var/turf/B = get_test_turf(dx, 0)
		B.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	INVOKE_EVENT(test_faction, /event/clockwork_brass_changed, "A" = A)
	var/icon/brass = get_clockwork_claim_overlay(z)
	TEST_ASSERT_NOTNULL(brass, "Brass past the threshold should tint the area holomap.")
	if(brass)
		var/pixel = brass.GetPixel(px, py)
		TEST_ASSERT(findtext(lowertext(pixel), "a97f1b"), "A brass area was tinted [pixel] instead of the brass gold color.")

/turf/simulated/wall/mineral/clockwork/w02_dormant
/turf/simulated/wall/mineral/clockwork/w02_dormant/is_clockwork_dormant()
	return TRUE

/turf/simulated/wall/mineral/clockwork/w02_awake
/turf/simulated/wall/mineral/clockwork/w02_awake/is_clockwork_dormant()
	return FALSE

/turf/simulated/wall/r_wall/mineral/clockwork/w02_dormant
/turf/simulated/wall/r_wall/mineral/clockwork/w02_dormant/is_clockwork_dormant()
	return TRUE

/turf/simulated/wall/r_wall/mineral/clockwork/w02_awake
/turf/simulated/wall/r_wall/mineral/clockwork/w02_awake/is_clockwork_dormant()
	return FALSE

/turf/simulated/floor/mineral/clockwork/w02_dormant
/turf/simulated/floor/mineral/clockwork/w02_dormant/is_clockwork_dormant()
	return TRUE

/turf/simulated/floor/mineral/clockwork/w02_awake
/turf/simulated/floor/mineral/clockwork/w02_awake/is_clockwork_dormant()
	return FALSE
