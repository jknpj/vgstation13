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

/obj/item/weapon/ratvar_relic/w11_test_relic
	var/forced_aspect = null
	var/move_to = null
	var/qdel_self = FALSE

/obj/item/weapon/ratvar_relic/w11_test_relic/pick_aspect(mob/user)
	if(qdel_self)
		qdel(src)
	else if(move_to && user)
		user.loc = move_to
	return forced_aspect

/obj/item/soulstone/w11_accepts
/obj/item/soulstone/w11_accepts/ask_shade_body(mob/living/simple_animal/shade/S)
	return "Accept"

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
	TEST_ASSERT(!relic.attune(user, slab), "A relic attuned with no clockwork faction.")
	TEST_ASSERT(!QDELETED(relic), "An inert relic crumbled.")
	TEST_ASSERT_EQUAL(user.mind.antag_roles[CLOCKWORK_SERVANT], R, "The inert relic touched the role.")

/datum/unit_test/clockwork_w11/relic_attune/start()
	var/datum/faction/clockwork/w11_test_faction/F = setup_faction()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(T)
	var/obj/item/clockwork_slab/slab = find_slab(servant)
	TEST_ASSERT_NOTNULL(slab, "The servant lost the slab.")

	var/obj/item/weapon/ratvar_relic/w11_test_relic/relic = allocate(/obj/item/weapon/ratvar_relic/w11_test_relic, T)
	relic.forced_aspect = CLOCK_GEIS
	relic.attackby(slab, servant)
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), CLOCK_RELIC_COMPONENTS, "Attacking a relic with a slab did not yield the chosen component type.")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_BELLIGERENT), 0, "The relic yielded the wrong component type.")
	TEST_ASSERT(QDELETED(relic), "An attuned relic should crumble.")
	TEST_ASSERT(!relic.attuning, "The attunement prompt stayed open after use.")

	var/mob/living/carbon/human/assistant = make_human(get_test_turf(1, 0))
	var/obj/item/clockwork_slab/other_slab = allocate(/obj/item/clockwork_slab, assistant.loc)
	assistant.put_in_hands(other_slab)
	var/obj/item/weapon/ratvar_relic/w11_test_relic/non_servant_relic = allocate(/obj/item/weapon/ratvar_relic/w11_test_relic, T)
	non_servant_relic.forced_aspect = CLOCK_GEIS
	non_servant_relic.attackby(other_slab, assistant)
	TEST_ASSERT(!QDELETED(non_servant_relic), "A non-servant attuned a relic.")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), CLOCK_RELIC_COMPONENTS, "A non-servant yielded components.")

	var/obj/item/weapon/ratvar_relic/w11_test_relic/busy_relic = allocate(/obj/item/weapon/ratvar_relic/w11_test_relic, T)
	busy_relic.forced_aspect = CLOCK_REPLICANT
	busy_relic.attuning = TRUE
	busy_relic.attackby(slab, servant)
	TEST_ASSERT(!QDELETED(busy_relic), "A relic with a prompt already open was attuned.")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_REPLICANT), 0, "A busy relic still yielded components.")
	busy_relic.attuning = FALSE

	var/turf/far_turf = get_test_turf(4, 0)
	var/obj/item/weapon/ratvar_relic/w11_test_relic/moved_relic = allocate(/obj/item/weapon/ratvar_relic/w11_test_relic, T)
	moved_relic.forced_aspect = CLOCK_HIEROPHANT
	moved_relic.move_to = far_turf
	moved_relic.attackby(slab, servant)
	TEST_ASSERT(!QDELETED(moved_relic), "A relic attuned after the user walked away.")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_HIEROPHANT), 0, "A relic yielded components after the user walked away.")
	servant.loc = T

	var/obj/item/weapon/ratvar_relic/w11_test_relic/deleted_relic = allocate(/obj/item/weapon/ratvar_relic/w11_test_relic, T)
	deleted_relic.forced_aspect = CLOCK_VANGUARD
	deleted_relic.qdel_self = TRUE
	deleted_relic.attackby(slab, servant)
	TEST_ASSERT(QDELETED(deleted_relic), "The test relic did not delete itself.")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_VANGUARD), 0, "A deleted relic still yielded components.")

/datum/unit_test/clockwork_w11/relic_chaplain_melt/start()
	var/turf/T = get_test_centre()
	var/datum/religion/default/leader_religion = add_religion(allocate(/datum/religion/default))
	var/mob/living/carbon/human/chaplain = make_human(T, "Chaplain")
	leader_religion.religiousLeader = chaplain.mind
	var/mob/living/carbon/human/assistant = make_human(get_test_turf(1, 0), "Assistant")
	var/obj/item/tool/weldingtool/welder = allocate(/obj/item/tool/weldingtool, T)
	welder.setWelding(TRUE)
	var/fuel_before = welder.get_fuel()
	var/obj/item/weapon/ratvar_relic/relic = allocate(/obj/item/weapon/ratvar_relic, T)
	var/obj/item/weapon/ratvar_relic/assistant_relic = allocate(/obj/item/weapon/ratvar_relic, T)
	assistant_relic.attackby(welder, assistant)
	TEST_ASSERT(!QDELETED(assistant_relic), "A non-chaplain melted a relic.")
	TEST_ASSERT_EQUAL(welder.get_fuel(), fuel_before, "A non-chaplain burned the welder's fuel.")
	relic.attackby(welder, chaplain)
	TEST_ASSERT(QDELETED(relic), "The religious leader did not melt the relic.")
	TEST_ASSERT_EQUAL(welder.get_fuel(), fuel_before - 1, "Melting the relic did not burn welding fuel.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/slag) in T, "Melting the relic left no slag.")

/datum/unit_test/clockwork_w11/artifact_claim_cv/start()
	setup_faction()
	get_test_turf(1, 1).ChangeTurf(/turf/simulated/wall)
	var/turf/wall_a = get_test_turf(1, 1)
	var/obj/machinery/artifact/unclaimed_artifact = allocate(/obj/machinery/artifact, wall_a, null, FALSE)
	var/datum/artifact_effect/clockwork/unclaimed = allocate(/datum/artifact_effect/clockwork, unclaimed_artifact)
	unclaimed_artifact.primary_effect = unclaimed
	unclaimed.effectrange = 0
	unclaimed.DoEffectPulse()
	var/turf/unclaimed_brass = get_test_turf(1, 1)
	TEST_ASSERT(istype(unclaimed_brass, /turf/simulated/wall/mineral/clockwork), "The unclaimed artifact did not brass the wall.")
	TEST_ASSERT_EQUAL(unclaimed_brass.clockwork_cv_multiplier, CLOCK_ARTIFACT_CV_MULT_UNCLAIMED, "Unclaimed artifact brass should count as no CV.")
	#ifdef CLOCKWORK_W6_BODIES
	TEST_ASSERT(unclaimed_brass.is_clockwork_dormant(), "Unclaimed artifact brass should be dormant.")
	TEST_ASSERT(!unclaimed_brass.is_clockwork_brass(), "Dormant artifact brass should not read as brass.")
	TEST_ASSERT(unclaimed_brass in unclaimed.dormant_brass, "Unclaimed artifact brass should be remembered for waking.")
	#endif

	var/turf/claimed_turf = get_test_turf(3, 1)
	var/obj/machinery/artifact/claimed_artifact = allocate(/obj/machinery/artifact, claimed_turf, null, FALSE)
	var/datum/artifact_effect/clockwork/claimed = allocate(/datum/artifact_effect/clockwork, claimed_artifact)
	claimed_artifact.primary_effect = claimed
	claimed.claimed = TRUE
	claimed.effectrange = 0
	var/obj/structure/table/table = allocate(/obj/structure/table, claimed_turf)
	claimed.DoEffectPulse()
	var/turf/claimed_floor = get_test_turf(3, 1)
	TEST_ASSERT(istype(claimed_floor, /turf/simulated/floor/mineral/clockwork), "The claimed artifact did not brass the floor.")
	TEST_ASSERT_EQUAL(claimed_floor.clockwork_cv_multiplier, CLOCK_ARTIFACT_CV_MULT, "Claimed artifact brass should count at the percentage.")
	#ifdef CLOCKWORK_W6_BODIES
	TEST_ASSERT(!claimed_floor.is_clockwork_dormant(), "Claimed artifact brass should be awake.")
	#endif
	var/obj/structure/table/reinforced/clockwork/brass_table = locate() in claimed_floor
	TEST_ASSERT_NOTNULL(brass_table, "The claimed artifact did not brass the table.")
	TEST_ASSERT_EQUAL(brass_table.clockwork_cv_multiplier, CLOCK_ARTIFACT_CV_MULT, "Claimed artifact furniture should count at the percentage.")
	qdel(table)

/datum/unit_test/clockwork_w11/artifact_claim_event/start()
	setup_faction()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(T)
	var/obj/item/clockwork_slab/slab = find_slab(servant)
	var/obj/machinery/artifact/artifact = allocate(/obj/machinery/artifact, T, null, FALSE)
	var/datum/artifact_effect/clockwork/effect = allocate(/datum/artifact_effect/clockwork, artifact)
	artifact.primary_effect = effect
	TEST_ASSERT(artifact.has_event(/event/attackby, effect, nameof(effect::on_artifact_attackby())), "The clockwork artifact did not register its attackby hook.")
	TEST_ASSERT(!effect.on_slab_touch(servant, slab), "An inactive artifact accepted a slab touch.")
	TEST_ASSERT(!effect.claiming, "An inactive artifact started channelling.")
	effect.activated = TRUE
	artifact.contained = TRUE
	TEST_ASSERT(!effect.on_slab_touch(servant, slab), "A contained artifact accepted a slab touch.")
	artifact.contained = FALSE
	var/mob/living/carbon/human/assistant = make_human(get_test_turf(1, 0))
	var/obj/item/clockwork_slab/other_slab = allocate(/obj/item/clockwork_slab, assistant.loc)
	assistant.put_in_hands(other_slab)
	TEST_ASSERT(!effect.on_slab_touch(assistant, other_slab), "A non-servant claimed the artifact.")
	servant.loc = get_test_turf(3, 0)
	TEST_ASSERT(!effect.on_slab_touch(servant, slab), "A distant servant claimed the artifact.")
	servant.loc = T
	effect.claiming = TRUE
	TEST_ASSERT(!effect.on_slab_touch(servant, slab), "A second channel started while one was running.")
	effect.claiming = FALSE
	TEST_ASSERT(!effect.claimed, "The artifact was claimed without a completed channel.")
	INVOKE_EVENT(artifact, /event/attackby, "attacker" = servant, "item" = slab)
	TEST_ASSERT(effect.claiming, "The attackby event did not start the claim channel.")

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
	TEST_ASSERT_EQUAL(F.schism_line, CLOCK_SCHISM_LINE, "The faction did not carry the schism line.")

	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/chaplain = make_human(T, "Chaplain")
	TEST_ASSERT(!clockwork_religion.convertCheck(chaplain), "A silent conversion offer was accepted.")
	clockwork_religion.religiousLeader = chaplain.mind
	var/obj/item/weapon/storage/bible/slab/slab_bible = allocate(/obj/item/weapon/storage/bible/slab, T)
	slab_bible.my_rel = clockwork_religion

	get_test_turf(1, 0).ChangeTurf(/turf/simulated/wall/mineral/clockwork)
	var/turf/brass_wall = get_test_turf(1, 0)
	slab_bible.afterattack(brass_wall, chaplain, 1)
	var/turf/after_wall = get_test_turf(1, 0)
	TEST_ASSERT(!istype(after_wall, /turf/simulated/wall/mineral/clockwork), "The slab-bible did not deconsecrate the brass wall.")
	TEST_ASSERT(istype(after_wall, /turf/simulated/wall), "The deconsecrated wall is not a plain wall.")

	get_test_turf(2, 0).ChangeTurf(/turf/simulated/wall/mineral/clockwork)
	slab_bible.afterattack(get_test_turf(2, 0), chaplain, 1)
	TEST_ASSERT(istype(get_test_turf(2, 0), /turf/simulated/wall/mineral/clockwork), "Deconsecrating twice ignored the cooldown.")
	clockwork_religion.next_deconsecrate = 0
	slab_bible.afterattack(get_test_turf(2, 0), chaplain, 1)
	TEST_ASSERT(!istype(get_test_turf(2, 0), /turf/simulated/wall/mineral/clockwork), "The slab-bible did not deconsecrate after the cooldown.")

	clockwork_religion.next_deconsecrate = 0
	get_test_turf(3, 0).ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	slab_bible.afterattack(get_test_turf(3, 0), chaplain, 1)
	TEST_ASSERT(istype(get_test_turf(3, 0), /turf/simulated/floor/mineral/clockwork), "The slab-bible deconsecrated a floor.")

	ticker.mode.factions -= F
	clockwork_religion.next_deconsecrate = 0
	get_test_turf(4, 0).ChangeTurf(/turf/simulated/wall/mineral/clockwork)
	slab_bible.afterattack(get_test_turf(4, 0), chaplain, 1)
	TEST_ASSERT(istype(get_test_turf(4, 0), /turf/simulated/wall/mineral/clockwork), "The slab-bible deconsecrated brass with no clockwork cult.")
	ticker.mode.factions += F

/datum/unit_test/clockwork_w11/soulstone_liberation/start()
	var/datum/faction/clockwork/w11_test_faction/F = setup_faction()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(T)
	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = allocate(/obj/item/device/mmi/posibrain/soul_vessel, T)

	var/obj/item/soulstone/stone = allocate(/obj/item/soulstone, T)
	var/mob/living/simple_animal/shade/S = allocate(/mob/living/simple_animal/shade, T)
	S.mind_initialize()
	stone.capture_shade(S, servant)
	TEST_ASSERT_EQUAL(stone.shade, S, "The shade was not captured into the soulstone.")
	var/datum/role/cultist/cult_role = allocate(/datum/role/cultist, null, null, CULTIST)
	cult_role.antag = S.mind
	S.mind.antag_roles[CULTIST] = cult_role
	TEST_ASSERT(iscultist(S), "The test shade should be a blood cultist.")
	TEST_ASSERT(stone.attackby(vessel, servant), "Using a soul vessel on a soulstone did not liberate the shade.")
	TEST_ASSERT_NULL(stone.shade, "The soulstone still holds the shade.")
	TEST_ASSERT_EQUAL(S.loc, T, "The shade was not freed onto the turf.")
	TEST_ASSERT_EQUAL(S.master, servant, "The liberated shade's master was not its liberator.")
	TEST_ASSERT(!iscultist(S), "A liberated blood-cult shade kept its cult role.")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), CLOCK_SHADE_LIBERATION_GEIS, "Liberating the shade did not yield geis capacitors.")
	TEST_ASSERT(!QDELETED(S), "The liberated shade was deleted.")

	var/mob/living/carbon/human/assistant = make_human(get_test_turf(1, 0))
	var/obj/item/soulstone/other_stone = allocate(/obj/item/soulstone, T)
	var/mob/living/simple_animal/shade/second = allocate(/mob/living/simple_animal/shade, T)
	other_stone.capture_shade(second, assistant)
	other_stone.attackby(vessel, assistant)
	TEST_ASSERT_EQUAL(other_stone.shade, second, "A non-servant liberated a shade.")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), CLOCK_SHADE_LIBERATION_GEIS, "A non-servant still yielded geis capacitors.")

	var/obj/item/soulstone/w11_accepts/refusing_stone = allocate(/obj/item/soulstone/w11_accepts, T)
	var/mob/living/simple_animal/shade/chaplain_shade = allocate(/mob/living/simple_animal/shade, T)
	chaplain_shade.mind_initialize()
	chaplain_shade.mind.assigned_role = "Chaplain"
	refusing_stone.capture_shade(chaplain_shade, servant)
	var/datum/mind/chaplain_mind = chaplain_shade.mind
	refusing_stone.attackby(vessel, servant)
	TEST_ASSERT(!QDELETED(chaplain_shade), "A shade the Clockwork refuses lost its shade body.")
	TEST_ASSERT_EQUAL(chaplain_shade.mind, chaplain_mind, "A refused shade did not keep its mind.")
	TEST_ASSERT(!istype(chaplain_mind.current, /mob/living/simple_animal/hostile/clockwork/beholder), "A Chaplain mind became a beholder.")

	var/obj/item/soulstone/w11_accepts/harvested_stone = allocate(/obj/item/soulstone/w11_accepts, T)
	var/mob/living/simple_animal/shade/harvested_shade = allocate(/mob/living/simple_animal/shade, T)
	harvested_shade.mind_initialize()
	harvested_stone.capture_shade(harvested_shade, servant)
	harvested_shade.mind.clockwork_harvested = TRUE
	var/datum/mind/harvested_mind = harvested_shade.mind
	harvested_stone.attackby(vessel, servant)
	TEST_ASSERT(QDELETED(harvested_shade), "The accepted shade was not consumed into the beholder.")
	TEST_ASSERT(istype(harvested_mind.current, /mob/living/simple_animal/hostile/clockwork/beholder), "A harvested mind did not take the beholder body.")

	var/obj/item/soulstone/w11_accepts/servant_stone = allocate(/obj/item/soulstone/w11_accepts, T)
	var/mob/living/simple_animal/shade/servant_shade = allocate(/mob/living/simple_animal/shade, T)
	servant_shade.mind_initialize()
	servant_shade.mind.assigned_role = "Assistant"
	servant_stone.capture_shade(servant_shade, servant)
	var/datum/role/clockwork/servant/shade_role = allocate(/datum/role/clockwork/servant, null, F, CLOCKWORK_SERVANT)
	servant_shade.mind.antag_roles[CLOCKWORK_SERVANT] = shade_role
	var/datum/mind/servant_mind = servant_shade.mind
	servant_stone.attackby(vessel, servant)
	TEST_ASSERT(istype(servant_mind.current, /mob/living/simple_animal/hostile/clockwork/beholder), "A servant mind did not take the beholder body.")
	TEST_ASSERT(isclockworkservant(servant_mind.current), "A servant beholder lost its servant role.")

/datum/unit_test/clockwork_w11/pai_scanner_range/start()
	setup_faction()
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
	pai.stat = DEAD
	TEST_ASSERT(!pai.clockwork_scanner_scan(), "A dead pAI scanner scanned.")
	pai.stat = CONSCIOUS
	pai.software -= SOFT_CLOCKWORK_SCANNER
	TEST_ASSERT(!pai.clockwork_scanner_scan(), "The scanner scanned without its software installed.")

/datum/unit_test/clockwork_w11/pai_scanner_no_cult/start()
	var/turf/pai_turf = get_test_turf(0, 0)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, pai_turf)
	var/mob/living/silicon/pai/pai = allocate(/mob/living/silicon/pai, card)
	card.setPersonality(pai)
	TEST_ASSERT_NULL(get_clockwork_faction(), "This test needs a no-cult round.")
	TEST_ASSERT(!findtext(pai.downloadSoftware(), SOFT_CLOCKWORK_SCANNER), "The resonance scanner was offered with no clockwork cult.")
	var/mob/living/carbon/human/reciter = make_human(get_test_turf(1, 0))
	reciter.mind.clockwork_reciting = TRUE
	reciter.mind.clockwork_recite_expires = world.time + CLOCK_RECITE_LOCK_TIMEOUT
	pai.software += SOFT_CLOCKWORK_SCANNER
	pai.clockwork_scanner_timer = addtimer(new /callback(pai, nameof(pai::clockwork_scanner_scan())), 60 SECONDS, TIMER_STOPPABLE)
	TEST_ASSERT(!pai.clockwork_scanner_scan(), "The resonance scanner scanned with no clockwork cult.")
	TEST_ASSERT_NULL(pai.clockwork_scanner_timer, "The resonance scanner timer survived with no clockwork cult.")
	pai.software -= SOFT_CLOCKWORK_SCANNER
	setup_faction()
	TEST_ASSERT(findtext(pai.downloadSoftware(), SOFT_CLOCKWORK_SCANNER), "The resonance scanner was not offered to a clockwork cult.")
	reciter.mind.clockwork_reciting = FALSE

/datum/unit_test/clockwork_w11/artifact_no_cult/start()
	TEST_ASSERT_NULL(get_clockwork_faction(), "This test needs a no-cult round.")
	get_test_turf(2, 2).ChangeTurf(/turf/simulated/floor/plating)
	var/turf/plain_floor = get_test_turf(2, 2)
	var/obj/machinery/artifact/vanilla_artifact = allocate(/obj/machinery/artifact, plain_floor, null, FALSE)
	var/datum/artifact_effect/clockwork/vanilla = allocate(/datum/artifact_effect/clockwork, vanilla_artifact)
	vanilla_artifact.primary_effect = vanilla
	vanilla.effectrange = 0
	vanilla.DoEffectPulse()
	var/turf/vanilla_brass = get_test_turf(2, 2)
	TEST_ASSERT(istype(vanilla_brass, /turf/simulated/floor/mineral/clockwork), "The unclaimed artifact did not brass the floor.")
	TEST_ASSERT_EQUAL(vanilla.dormant_brass.len, 0, "A no-cult artifact recorded dormant brass.")
	TEST_ASSERT_EQUAL(vanilla_brass.clockwork_cv_multiplier, CLOCK_ARTIFACT_CV_MULT_UNCLAIMED, "A no-cult artifact left its brass at full CV.")
	var/turf/simulated/floor/mineral/clockwork/vanilla_brass_floor = vanilla_brass
	TEST_ASSERT(vanilla_brass_floor.dormant, "A no-cult artifact left its brass awake.")
	TEST_ASSERT(!vanilla_brass.has_event(/event/destroyed, vanilla, nameof(vanilla::on_brass_destroyed())), "A no-cult artifact registered a destroyed listener.")

	get_test_turf(4, 2).ChangeTurf(/turf/simulated/floor/plating)
	var/turf/cult_floor = get_test_turf(4, 2)
	setup_faction()
	var/obj/machinery/artifact/cult_artifact = allocate(/obj/machinery/artifact, cult_floor, null, FALSE)
	var/datum/artifact_effect/clockwork/cult_effect = allocate(/datum/artifact_effect/clockwork, cult_artifact)
	cult_artifact.primary_effect = cult_effect
	cult_effect.effectrange = 0
	var/obj/structure/table/furniture = allocate(/obj/structure/table, cult_floor)
	cult_effect.DoEffectPulse()
	var/turf/cult_brass = get_test_turf(4, 2)
	TEST_ASSERT(istype(cult_brass, /turf/simulated/floor/mineral/clockwork), "The cult artifact did not brass the floor.")
	TEST_ASSERT(cult_brass in cult_effect.dormant_brass, "The cult artifact did not record its dormant brass turf.")
	var/obj/structure/table/reinforced/clockwork/cult_table = locate() in cult_brass
	TEST_ASSERT_NOTNULL(cult_table, "The cult artifact did not brass the table.")
	TEST_ASSERT(cult_table in cult_effect.dormant_brass, "The cult artifact did not record its dormant brass table.")
	TEST_ASSERT(cult_table.has_event(/event/destroyed, cult_effect, nameof(cult_effect::on_brass_destroyed())), "The cult artifact did not listen for its dormant brass being destroyed.")
	qdel(cult_table)
	TEST_ASSERT(!(cult_table in cult_effect.dormant_brass), "Destroyed dormant brass stayed in the artifact's list.")
	qdel(furniture)

#ifdef CLOCKWORK_API_BODIES
/datum/unit_test/clockwork_w11/glare/start()
	setup_faction()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(T)
	var/obj/item/clockwork_component/belligerent/eye = allocate(/obj/item/clockwork_component/belligerent, T)
	servant.put_in_hands(eye)
	eye.next_old_enemy_glare = 0
	eye.process()
	TEST_ASSERT_EQUAL(eye.next_old_enemy_glare, 0, "The eye glared with no blood-cult objects nearby.")

	var/obj/item/weapon/tome/floor_tome = allocate(/obj/item/weapon/tome, get_test_turf(1, 0))
	eye.process()
	TEST_ASSERT(eye.next_old_enemy_glare > 0, "The eye did not glare at a tome on the floor.")

	eye.next_old_enemy_glare = 0
	qdel(floor_tome)
	var/mob/living/carbon/human/carrier = make_human(get_test_turf(2, 0))
	var/obj/item/weapon/tome/carried_tome = allocate(/obj/item/weapon/tome, get_test_turf(2, 0))
	carrier.put_in_hands(carried_tome)
	eye.process()
	TEST_ASSERT(eye.next_old_enemy_glare > 0, "The eye did not glare at a carried tome.")

	eye.next_old_enemy_glare = 0
	qdel(carried_tome)
	var/obj/item/weapon/tome/foot_tome = allocate(/obj/item/weapon/tome, T)
	eye.process()
	TEST_ASSERT(eye.next_old_enemy_glare > 0, "The eye did not glare at an object on the same tile.")
	qdel(foot_tome)
#endif
