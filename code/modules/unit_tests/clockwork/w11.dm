/datum/faction/clockwork/w11_test_faction
	var/list/w11_components = list()
	var/w11_construct_slots = 1

/datum/faction/clockwork/w11_test_faction/get_components(id)
	return w11_components[id] || 0

/datum/faction/clockwork/w11_test_faction/add_components(id, amount)
	if(!id || amount <= 0)
		return 0
	w11_components[id] = get_components(id) + amount
	return amount

/datum/faction/clockwork/w11_test_faction/construct_slots_left()
	return w11_construct_slots

/datum/unit_test/clockwork_w11
	abstract_type = /datum/unit_test/clockwork_w11
	var/datum/faction/clockwork/w11_test_faction/faction = null
	var/list/added_religions = list()

/datum/unit_test/clockwork_w11/Destroy()
	if(faction)
		if(ticker && ticker.mode)
			ticker.mode.factions -= faction
		factions_with_hud_icons -= faction
		qdel(faction)
		faction = null
	if(ticker)
		for(var/datum/religion/R in added_religions)
			ticker.religions -= R
	added_religions.Cut()
	return ..()

/datum/unit_test/clockwork_w11/proc/setup_faction()
	if(!faction)
		faction = new()
		factions_with_hud_icons -= faction
		if(ticker && ticker.mode)
			ticker.mode.factions += faction
	return faction

/datum/unit_test/clockwork_w11/proc/make_human(turf/T, role = "Assistant")
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	H.loc = T
	H.mind_initialize()
	H.mind.assigned_role = role
	return H

/datum/unit_test/clockwork_w11/proc/make_servant(turf/T, role = "Assistant")
	var/mob/living/carbon/human/H = make_human(T, role)
	var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, setup_faction(), CLOCKWORK_SERVANT)
	H.mind.antag_roles[CLOCKWORK_SERVANT] = R
	var/obj/item/clockwork_slab/S = allocate(/obj/item/clockwork_slab, T)
	H.put_in_hands(S)
	return H

/datum/unit_test/clockwork_w11/proc/find_slab(mob/living/carbon/human/H)
	for(var/obj/item/clockwork_slab/S in H.held_items)
		return S
	return null

/datum/unit_test/clockwork_w11/proc/add_religion(datum/religion/R)
	added_religions += R
	if(ticker)
		ticker.religions += R
	return R

/datum/unit_test/clockwork_w11/relic_inert_without_cult/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/user = make_human(T)
	var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, null, CLOCKWORK_SERVANT)
	user.mind.antag_roles[CLOCKWORK_SERVANT] = R
	var/obj/item/clockwork_slab/slab = allocate(/obj/item/clockwork_slab, T)
	user.put_in_hands(slab)
	var/obj/item/weapon/ratvar_relic/relic = allocate(/obj/item/weapon/ratvar_relic, T)
	TEST_ASSERT_NULL(get_clockwork_faction(), "The test started with a clockwork faction.")
	TEST_ASSERT(isclockworkservant(user), "The test user should look like a servant.")
	TEST_ASSERT(!relic.attune(user, slab, CLOCK_BELLIGERENT), "A relic attuned with no clockwork faction.")
	TEST_ASSERT(!QDELETED(relic), "An inert relic crumbled.")
	TEST_ASSERT_EQUAL(user.mind.antag_roles[CLOCKWORK_SERVANT], R, "The inert relic touched the role.")

/datum/unit_test/clockwork_w11/relic_attune/start()
	var/datum/faction/clockwork/w11_test_faction/F = setup_faction()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(T)
	var/obj/item/clockwork_slab/slab = find_slab(servant)
	TEST_ASSERT_NOTNULL(slab, "The servant lost the slab.")
	var/obj/item/weapon/ratvar_relic/relic = allocate(/obj/item/weapon/ratvar_relic, T)
	TEST_ASSERT(relic.attune(servant, slab, CLOCK_GEIS), "A servant could not attune a relic.")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), CLOCK_RELIC_COMPONENTS, "The relic should yield the chosen component type.")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_BELLIGERENT), 0, "The relic yielded the wrong component type.")
	TEST_ASSERT(QDELETED(relic), "An attuned relic should crumble.")

	var/obj/item/weapon/ratvar_relic/second = allocate(/obj/item/weapon/ratvar_relic, T)
	var/mob/living/carbon/human/non_servant = make_human(get_test_turf(1, 0))
	TEST_ASSERT(!second.attune(non_servant, slab, CLOCK_GEIS), "A non-servant attuned a relic.")
	TEST_ASSERT(!QDELETED(second), "The relic crumbled for a non-servant.")
	TEST_ASSERT(!second.attune(servant, slab, "not a component"), "The relic accepted an unknown component type.")
	TEST_ASSERT(!QDELETED(second), "The relic crumbled for an unknown component type.")

/datum/unit_test/clockwork_w11/relic_chaplain_melt/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/chaplain = make_human(T, "Chaplain")
	var/mob/living/carbon/human/assistant = make_human(get_test_turf(1, 0), "Assistant")
	var/obj/item/tool/weldingtool/welder = allocate(/obj/item/tool/weldingtool, T)
	welder.setWelding(TRUE)
	var/obj/item/weapon/ratvar_relic/relic = allocate(/obj/item/weapon/ratvar_relic, T)
	var/obj/item/weapon/ratvar_relic/assistant_relic = allocate(/obj/item/weapon/ratvar_relic, T)
	assistant_relic.attackby(welder, assistant)
	TEST_ASSERT(!QDELETED(assistant_relic), "A non-chaplain melted a relic.")
	relic.attackby(welder, chaplain)
	TEST_ASSERT(QDELETED(relic), "The chaplain did not melt the relic.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/slag) in T, "Melting the relic left no slag.")

/datum/unit_test/clockwork_w11/artifact_claim_cv/start()
	setup_faction()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(T)
	var/obj/item/clockwork_slab/slab = find_slab(servant)
	var/obj/machinery/artifact/artifact = allocate(/obj/machinery/artifact, get_test_turf(1, 1), null, FALSE)
	var/datum/artifact_effect/clockwork/effect = allocate(/datum/artifact_effect/clockwork, artifact)
	artifact.primary_effect = effect
	effect.activated = TRUE
	TEST_ASSERT(effect.claim_artifact(servant, slab), "An active artifact should be claimable.")
	TEST_ASSERT(effect.claimed, "The claim did not hold.")
	TEST_ASSERT(!effect.claim_artifact(servant, slab), "A claimed artifact was claimed twice.")

	var/source_x = get_test_turf(2, 1).x
	var/source_y = get_test_turf(2, 1).y
	var/source_z = get_test_turf(2, 1).z
	get_test_turf(2, 1).ChangeTurf(/turf/simulated/floor/w11_brass_source)
	var/turf/source_now = locate(source_x, source_y, source_z)
	effect.clockworkify_turf(source_now)
	var/turf/brass = locate(source_x, source_y, source_z)
	TEST_ASSERT(istype(brass, /turf/simulated/floor/w11_brass), "The claimed artifact did not brass the floor.")
	TEST_ASSERT_EQUAL(brass.clockwork_cv_multiplier, CLOCK_ARTIFACT_CV_MULT, "Claimed brass was not scaled.")
	TEST_ASSERT_EQUAL(round(brass.clockwork_cv() * brass.clockwork_cv_multiplier), round(CLOCK_CV_WALL * CLOCK_ARTIFACT_CV_MULT), "Claimed brass CV is not at the percentage.")

	var/unclaimed_x = get_test_turf(3, 1).x
	var/unclaimed_y = get_test_turf(3, 1).y
	var/unclaimed_z = get_test_turf(3, 1).z
	get_test_turf(3, 1).ChangeTurf(/turf/simulated/floor/w11_brass_source)
	var/turf/unclaimed_now = locate(unclaimed_x, unclaimed_y, unclaimed_z)
	var/datum/artifact_effect/clockwork/fresh_effect = allocate(/datum/artifact_effect/clockwork, artifact)
	fresh_effect.clockworkify_turf(unclaimed_now)
	var/turf/unclaimed_brass = locate(unclaimed_x, unclaimed_y, unclaimed_z)
	TEST_ASSERT(istype(unclaimed_brass, /turf/simulated/floor/w11_brass), "The unclaimed artifact did not brass the floor.")
	TEST_ASSERT_EQUAL(unclaimed_brass.clockwork_cv_multiplier, 1, "Unclaimed brass was scaled.")

	var/obj/machinery/artifact/contained_artifact = allocate(/obj/machinery/artifact, get_test_turf(4, 1), null, FALSE)
	contained_artifact.contained = TRUE
	var/datum/artifact_effect/clockwork/contained_effect = allocate(/datum/artifact_effect/clockwork, contained_artifact)
	contained_effect.activated = TRUE
	TEST_ASSERT(!contained_effect.claim_artifact(servant, slab), "A contained artifact was claimable.")

/datum/unit_test/clockwork_w11/schism/start()
	var/datum/faction/clockwork/w11_test_faction/F = setup_faction()
	var/datum/religion/plain = allocate(/datum/religion)
	TEST_ASSERT_EQUAL(plain.on_clockwork_doubt(null, 7), 7, "A plain religion changed clockwork doubt.")
	var/datum/religion/clockworkcult/clockwork_religion = allocate(/datum/religion/clockworkcult)
	TEST_ASSERT_EQUAL(clockwork_religion.on_clockwork_doubt(null, 7), 7 * CLOCK_SCHISM_DOUBT_MULT, "The Clockwork religion did not double doubt.")
	TEST_ASSERT_NULL(get_clockwork_schism_line(), "A schism line showed with no Clockwork religion.")
	add_religion(clockwork_religion)
	TEST_ASSERT_EQUAL(get_clockwork_religion(), clockwork_religion, "The Clockwork religion was not found.")
	TEST_ASSERT_EQUAL(get_clockwork_schism_line(), CLOCK_SCHISM_LINE, "The schism line did not name the heresy.")
	TEST_ASSERT(F.schism_active, "The faction did not record the schism.")
	F.update_clockwork_schism()
	TEST_ASSERT_NOTNULL(F.schism_line, "The faction schism line stayed empty.")

	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/chaplain = make_human(T, "Chaplain")
	TEST_ASSERT(!clockwork_religion.convertCheck(chaplain), "A silent conversion offer was accepted.")
	clockwork_religion.religiousLeader = chaplain.mind
	var/obj/item/weapon/storage/bible/slab/slab_bible = allocate(/obj/item/weapon/storage/bible/slab, T)
	slab_bible.my_rel = clockwork_religion

	get_test_turf(1, 0).ChangeTurf(/turf/simulated/wall/mineral/clockwork)
	var/turf/brass_wall = get_test_turf(1, 0)
	TEST_ASSERT(istype(brass_wall, /turf/simulated/wall/mineral/clockwork), "The test did not build a brass wall.")
	slab_bible.afterattack(brass_wall, chaplain, 1)
	var/turf/after_wall = get_test_turf(1, 0)
	TEST_ASSERT(!istype(after_wall, /turf/simulated/wall/mineral/clockwork), "The slab-bible did not deconsecrate the brass turf.")
	TEST_ASSERT(istype(after_wall, /turf/simulated/wall), "The deconsecrated wall is not a plain wall.")

	get_test_turf(2, 0).ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	var/turf/brass_floor = get_test_turf(2, 0)
	slab_bible.afterattack(brass_floor, chaplain, 1)
	TEST_ASSERT(istype(get_test_turf(2, 0), /turf/simulated/floor/mineral/clockwork), "Deconsecrating twice ignored the cooldown.")
	clockwork_religion.next_deconsecrate = 0
	slab_bible.afterattack(get_test_turf(2, 0), chaplain, 1)
	TEST_ASSERT(!istype(get_test_turf(2, 0), /turf/simulated/floor/mineral/clockwork), "The slab-bible did not deconsecrate the brass floor after the cooldown.")

/datum/unit_test/clockwork_w11/soulstone_liberation/start()
	var/datum/faction/clockwork/w11_test_faction/F = setup_faction()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(T)
	var/obj/item/soulstone/stone = allocate(/obj/item/soulstone, T)
	var/mob/living/simple_animal/shade/S = allocate(/mob/living/simple_animal/shade, T)
	stone.capture_shade(S, servant)
	TEST_ASSERT_EQUAL(stone.shade, S, "The shade was not captured into the soulstone.")
	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = allocate(/obj/item/device/mmi/posibrain/soul_vessel, T)
	TEST_ASSERT(stone.attackby(vessel, servant), "Using a soul vessel on a soulstone did not liberate the shade.")
	TEST_ASSERT_NULL(stone.shade, "The soulstone still holds the shade.")
	TEST_ASSERT_EQUAL(S.loc, T, "The shade was not freed onto the turf.")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), CLOCK_SHADE_LIBERATION_GEIS, "Liberating the shade did not yield geis capacitors.")
	TEST_ASSERT(!QDELETED(S), "The liberated shade was deleted.")

	var/mob/living/carbon/human/assistant = make_human(get_test_turf(1, 0))
	var/obj/item/soulstone/other_stone = allocate(/obj/item/soulstone, T)
	var/mob/living/simple_animal/shade/second = allocate(/mob/living/simple_animal/shade, T)
	other_stone.capture_shade(second, assistant)
	other_stone.attackby(vessel, assistant)
	TEST_ASSERT_EQUAL(other_stone.shade, second, "A non-servant liberated a shade.")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), CLOCK_SHADE_LIBERATION_GEIS, "A non-servant still yielded geis capacitors.")

/datum/unit_test/clockwork_w11/pai_scanner_range/start()
	var/turf/pai_turf = get_test_turf(0, 0)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, pai_turf)
	var/mob/living/silicon/pai/pai = allocate(/mob/living/silicon/pai, card)
	card.setPersonality(pai)
	pai.software += SOFT_CLOCKWORK_SCANNER
	TEST_ASSERT(!pai.clockwork_scanner_scan(), "The scanner found resonance with no servants.")
	var/turf/in_range = get_test_turf(CLOCK_PAI_SCANNER_RANGE, 0)
	var/mob/living/carbon/human/reciter = make_human(in_range)
	reciter.mind.clockwork_reciting = TRUE
	reciter.mind.clockwork_recite_expires = world.time + CLOCK_RECITE_LOCK_TIMEOUT
	TEST_ASSERT(pai.clockwork_scanner_scan(), "The scanner missed a recital at the edge of its range.")
	reciter.mind.clockwork_reciting = FALSE
	TEST_ASSERT(!pai.clockwork_scanner_scan(), "The scanner kept chirping after the recital ended.")
	var/turf/out_of_range = get_test_turf(CLOCK_PAI_SCANNER_RANGE + 1, 0)
	reciter.loc = out_of_range
	reciter.mind.clockwork_reciting = TRUE
	TEST_ASSERT(!pai.clockwork_scanner_scan(), "The scanner detected a recital outside its range.")
	reciter.mind.clockwork_recite_expires = world.time - 1
	TEST_ASSERT(!pai.clockwork_scanner_scan(), "The scanner detected an expired recital lock.")
	reciter.mind.clockwork_reciting = FALSE
	pai.software -= SOFT_CLOCKWORK_SCANNER
	TEST_ASSERT(!pai.clockwork_scanner_scan(), "The scanner scanned without its software installed.")

/turf/simulated/floor/w11_brass_source/clockworkify()
	ChangeTurf(/turf/simulated/floor/w11_brass)

/turf/simulated/floor/w11_brass/is_clockwork_brass()
	return TRUE

/turf/simulated/floor/w11_brass/clockwork_cv()
	return CLOCK_CV_WALL
