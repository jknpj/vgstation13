/datum/faction/clockwork/w03_test
	var/servants_allowed = TRUE
	var/offer_calls = 0
	var/add_calls = 0
	var/list/hierophant_messages = list()
	var/list/test_structures = list()

/datum/faction/clockwork/w03_test/count_structures(path, powered_only = FALSE)
	var/count = 0
	for(var/atom/S in test_structures)
		if(!QDELETED(S) && istype(S, path))
			count++
	return count

/datum/faction/clockwork/w03_test/can_add_servant(mob/living/M, source)
	if(!servants_allowed)
		return "The cult is full."
	return null

/datum/faction/clockwork/w03_test/offer_servitude(mob/living/M, mob/living/offerer, source)
	offer_calls++
	return servants_allowed

/datum/faction/clockwork/w03_test/add_servant(mob/living/M, source)
	add_calls++
	return servants_allowed

/datum/faction/clockwork/w03_test/hierophant_send(mob/speaker, message)
	hierophant_messages += message

/datum/unit_test/clockwork_w0/w03
	abstract_type = /datum/unit_test/clockwork_w0/w03

/datum/unit_test/clockwork_w0/w03/proc/make_w03_faction()
	var/datum/faction/clockwork/w03_test/faction = allocate(/datum/faction/clockwork/w03_test)
	if(ticker && ticker.mode)
		ticker.mode.factions += faction
	test_factions += faction
	return faction

/datum/unit_test/clockwork_w0/w03/proc/make_casting_pair(turf/T)
	var/datum/faction/clockwork/w03_test/faction = make_w03_faction()
	var/mob/living/carbon/human/servant = make_servant(T, "Servant", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	return list(faction, servant, slab)

/datum/unit_test/clockwork_w0/w03/w03_costs/start()
	var/turf/centre = get_test_centre()
	var/list/data = make_casting_pair(centre)
	var/datum/faction/clockwork/faction = data[1]
	var/mob/living/carbon/human/servant = data[2]
	var/obj/item/clockwork_slab/slab = data[3]
	var/list/scripts = list(
		list(CLOCK_SCRIPTURE_BELLIGERENT, null, CLOCK_COST_BELLIGERENT),
		list(CLOCK_SCRIPTURE_SIGIL_OF_TRANSGRESSION, CLOCK_HOLD_TRANSGRESSION, CLOCK_COST_TRANSGRESSION),
		list(CLOCK_SCRIPTURE_VANGUARD, null, CLOCK_COST_VANGUARD),
		list(CLOCK_SCRIPTURE_SENTINELS_COMPROMISE, CLOCK_HOLD_COMPROMISE, CLOCK_COST_COMPROMISE),
		list(CLOCK_SCRIPTURE_REPLICANT, null, CLOCK_COST_REPLICANT),
		list(CLOCK_SCRIPTURE_TINKERERS_CACHE, CLOCK_HOLD_CACHE, CLOCK_COST_CACHE),
		list(CLOCK_SCRIPTURE_HIEROPHANT, null, CLOCK_COST_HIEROPHANT),
		list(CLOCK_SCRIPTURE_WRAITHS_SPECTACLES, CLOCK_HOLD_SPECTACLES, CLOCK_COST_SPECTACLES),
		list(CLOCK_SCRIPTURE_GEIS, null, CLOCK_COST_GEIS),
		list(CLOCK_SCRIPTURE_SIGIL_OF_SUBMISSION, CLOCK_HOLD_SUBMISSION, CLOCK_COST_SUBMISSION),
		list(CLOCK_SCRIPTURE_INTEGRATION_COG, null, CLOCK_COST_INTEGRATION_COG),
		list(CLOCK_SCRIPTURE_ABSCOND, null, CLOCK_COST_ABSCOND),
	)
	for(var/list/entry in scripts)
		var/datum/clockwork_scripture/S = get_clockwork_scripture(entry[1])
		TEST_ASSERT_NOTNULL(S, "missing driver scripture [entry[1]]")
		var/list/expected_held = entry[2]
		if(isnull(expected_held))
			TEST_ASSERT_NULL(S.held, "[entry[1]] should have no held cost")
		else
			TEST_ASSERT_NOTNULL(S.held, "[entry[1]] should have a held cost")
			TEST_ASSERT_EQUAL(S.held.len, expected_held.len, "[entry[1]] held cost size")
			for(var/id in expected_held)
				TEST_ASSERT_EQUAL(S.held[id], expected_held[id], "[entry[1]] held [id] mismatch")
		var/list/expected_consumed = entry[3]
		TEST_ASSERT_NOTNULL(S.consumed, "[entry[1]] should have a consumed cost")
		TEST_ASSERT_EQUAL(S.consumed.len, expected_consumed.len, "[entry[1]] consumed cost size")
		for(var/id in expected_consumed)
			TEST_ASSERT_EQUAL(S.consumed[id], expected_consumed[id], "[entry[1]] consumed [id] mismatch")
			faction.add_components(id, 20)
	for(var/list/entry in scripts)
		var/datum/clockwork_scripture/S = get_clockwork_scripture(entry[1])
		if(entry[1] == CLOCK_SCRIPTURE_ABSCOND)
			continue
		TEST_ASSERT_NULL(S.can_recite(servant, slab), "[entry[1]] should be recitable when stocked")

/datum/unit_test/clockwork_w0/w03/w03_vanguard/start()
	var/turf/centre = get_test_centre()
	var/list/data = make_casting_pair(centre)
	var/datum/faction/clockwork/faction = data[1]
	var/mob/living/carbon/human/servant = data[2]
	var/obj/item/clockwork_slab/slab = data[3]
	faction.add_components(CLOCK_VANGUARD, 1)
	var/datum/clockwork_scripture/vanguard/S = get_clockwork_scripture(CLOCK_SCRIPTURE_VANGUARD)
	TEST_ASSERT_EQUAL(S.channel_time, CLOCK_VANGUARD_CHANNEL, "Vanguard channel time")
	S.channel_time = 0
	TEST_ASSERT(S.recite(servant, slab), "Vanguard recite failed")
	TEST_ASSERT_NOTNULL(servant.clockwork_vanguard, "Vanguard did not start")
	var/mutable_appearance/aura = servant.clockwork_vanguard.aura
	var/has_aura_art = ("vanguard_aura" in icon_states('icons/effects/clockwork_effects.dmi'))
	if(has_aura_art)
		TEST_ASSERT(aura in servant.overlays, "Vanguard did not show its aura overlay")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_VANGUARD), 0, "Vanguard did not spend its cost")
	servant.Stun(5)
	TEST_ASSERT_EQUAL(servant.stunned, 0, "Vanguard did not absorb a stun")
	TEST_ASSERT_EQUAL(servant.clockwork_vanguard.stun_absorbed, 5, "Vanguard did not track the absorbed stun")
	servant.SetStunned(7)
	TEST_ASSERT_EQUAL(servant.stunned, 0, "Vanguard did not absorb SetStunned")
	TEST_ASSERT_EQUAL(servant.clockwork_vanguard.stun_absorbed, 7, "Vanguard should keep the largest absorbed stun, not the sum")
	servant.AdjustStunned(4)
	TEST_ASSERT_EQUAL(servant.stunned, 0, "Vanguard did not absorb AdjustStunned")
	TEST_ASSERT_EQUAL(servant.clockwork_vanguard.stun_absorbed, 7, "Vanguard summed a smaller absorbed stun")
	servant.SetKnockdown(6)
	TEST_ASSERT_EQUAL(servant.knockdown, 0, "Vanguard did not absorb SetKnockdown")
	servant.Knockdown(3)
	TEST_ASSERT_EQUAL(servant.knockdown, 0, "Vanguard did not absorb Knockdown")
	var/datum/clockwork_scripture/vanguard/retry = get_clockwork_scripture(CLOCK_SCRIPTURE_VANGUARD)
	TEST_ASSERT_NOTNULL(retry.can_recite(servant, slab), "Vanguard should refuse to recast while active")
	servant.clockwork_vanguard.finish()
	TEST_ASSERT_NULL(servant.clockwork_vanguard, "Vanguard did not clear itself")
	if(has_aura_art)
		TEST_ASSERT(!(aura in servant.overlays), "Vanguard did not remove its aura overlay")
	TEST_ASSERT(servant.knockdown > 0, "Vanguard recoil did not knock the servant down")
	servant.SetKnockdown(0)
	var/datum/clockwork_vanguard/removed = new(servant)
	var/image/removed_aura = removed.aura
	INVOKE_EVENT(faction, /event/clockwork_servant_removed, "M" = servant.mind, "reason" = "test")
	TEST_ASSERT_NULL(servant.clockwork_vanguard, "Deconversion did not end Vanguard")
	if(has_aura_art)
		TEST_ASSERT(!(removed_aura in servant.overlays), "Deconversion did not remove the Vanguard aura overlay")
	var/datum/clockwork_vanguard/died = new(servant)
	var/image/died_aura = died.aura
	INVOKE_EVENT(servant, /event/death, "user" = servant, "body_destroyed" = FALSE)
	TEST_ASSERT_NULL(servant.clockwork_vanguard, "Death did not end Vanguard")
	if(has_aura_art)
		TEST_ASSERT(!(died_aura in servant.overlays), "Death did not remove the Vanguard aura overlay")

/datum/unit_test/clockwork_w0/w03/w03_compromise/start()
	var/turf/centre = get_test_centre()
	var/list/data = make_casting_pair(centre)
	var/datum/faction/clockwork/faction = data[1]
	var/mob/living/carbon/human/caster = data[2]
	var/obj/item/clockwork_slab/slab = data[3]
	var/mob/living/carbon/human/target = make_servant(get_step(centre, EAST), "Wounded", faction)
	faction.add_components(CLOCK_VANGUARD, 2)
	var/datum/clockwork_scripture/sentinels_compromise/S = get_clockwork_scripture(CLOCK_SCRIPTURE_SENTINELS_COMPROMISE)
	TEST_ASSERT_EQUAL(S.channel_time, CLOCK_COMPROMISE_CHANNEL, "Compromise channel time")
	S.channel_time = 0
	target.adjustBruteLoss(50)
	target.adjustFireLoss(40)
	TEST_ASSERT(S.recite(caster, slab), "Compromise recite failed")
	TEST_ASSERT_EQUAL(target.getBruteLoss(), 0, "Compromise did not heal brute")
	TEST_ASSERT_EQUAL(target.getFireLoss(), 0, "Compromise did not heal burn")
	TEST_ASSERT(target.getToxLoss() > 0, "Compromise did not add toxin")
	TEST_ASSERT(target.getHalLoss() > 0, "Compromise did not add pain")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_VANGUARD), 1, "Compromise consumed the wrong number of components")

/datum/unit_test/clockwork_w0/w03/w03_replicant_cache/start()
	var/turf/centre = get_test_centre()
	var/list/data = make_casting_pair(centre)
	var/datum/faction/clockwork/w03_test/faction = data[1]
	var/mob/living/carbon/human/servant = data[2]
	var/obj/item/clockwork_slab/slab = data[3]
	faction.add_components(CLOCK_REPLICANT, 10)
	var/datum/clockwork_scripture/replicant/R = get_clockwork_scripture(CLOCK_SCRIPTURE_REPLICANT)
	R.channel_time = 0
	TEST_ASSERT(R.recite(servant, slab), "Replicant recite failed")
	var/obj/item/clockwork_slab/made = locate(/obj/item/clockwork_slab) in get_turf(servant)
	TEST_ASSERT_NOTNULL(made, "Replicant did not form a slab")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_REPLICANT), 9, "Replicant did not spend its alloy")
	qdel(made)

	var/datum/clockwork_scripture/tinkerers_cache/C = get_clockwork_scripture(CLOCK_SCRIPTURE_TINKERERS_CACHE)
	C.channel_time = 0
	for(var/i in 1 to CLOCK_MAX_CACHES)
		TEST_ASSERT(C.recite(servant, slab), "Cache recite [i] failed")
		for(var/obj/structure/clockwork/cache/cache in range(1, centre))
			if(!(cache in faction.test_structures))
				faction.test_structures += cache
	var/datum/clockwork_scripture/tinkerers_cache/over = get_clockwork_scripture(CLOCK_SCRIPTURE_TINKERERS_CACHE)
	over.channel_time = 0
	TEST_ASSERT_NOTNULL(over.can_recite(servant, slab), "Cache should refuse past CLOCK_MAX_CACHES")
	for(var/obj/structure/clockwork/cache/cache in range(1, centre))
		qdel(cache)
	TEST_ASSERT_NULL(over.can_recite(servant, slab), "Removing a cache should free a cache slot")

/obj/item/clockwork_slab/w03_test
	var/hierophant_opens = 0

/obj/item/clockwork_slab/w03_test/open_hierophant(mob/living/user, duration = CLOCK_HIEROPHANT_OPEN_TIME)
	hierophant_opens++
	return TRUE

/datum/unit_test/clockwork_w0/w03/w03_hierophant/start()
	var/turf/centre = get_test_centre()
	var/list/data = make_casting_pair(centre)
	var/datum/faction/clockwork/faction = data[1]
	var/mob/living/carbon/human/servant = data[2]
	var/obj/item/clockwork_slab/slab = data[3]
	faction.add_components(CLOCK_HIEROPHANT, 1)
	qdel(slab)
	var/obj/item/clockwork_slab/w03_test/test_slab = allocate(/obj/item/clockwork_slab/w03_test, servant.loc)
	servant.put_in_hands(test_slab)
	var/datum/clockwork_scripture/hierophant/S = get_clockwork_scripture(CLOCK_SCRIPTURE_HIEROPHANT)
	S.channel_time = 0
	TEST_ASSERT(S.recite(servant, test_slab), "Hierophant recite failed")
	TEST_ASSERT_EQUAL(test_slab.hierophant_opens, 1, "Hierophant did not open the slab's link")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_HIEROPHANT), 0, "Hierophant did not spend its cost")

/datum/unit_test/clockwork_w0/w03/w03_spectacles/start()
	var/turf/centre = get_test_centre()
	var/list/data = make_casting_pair(centre)
	var/datum/faction/clockwork/faction = data[1]
	var/mob/living/carbon/human/servant = data[2]
	var/obj/item/clockwork_slab/slab = data[3]
	faction.add_components(CLOCK_HIEROPHANT, 2)
	var/datum/clockwork_scripture/wraiths_spectacles/S = get_clockwork_scripture(CLOCK_SCRIPTURE_WRAITHS_SPECTACLES)
	S.channel_time = 0
	TEST_ASSERT(S.recite(servant, slab), "Wraith's Spectacles recite failed")
	var/obj/item/clothing/glasses/wraith_spectacles/spectacles = locate() in get_turf(servant)
	TEST_ASSERT_NOTNULL(spectacles, "Wraith's Spectacles did not spawn")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_HIEROPHANT), 1, "Wraith's Spectacles spent the wrong amount")
	qdel(spectacles)

/datum/unit_test/clockwork_w0/w03/w03_geis/start()
	var/turf/centre = get_test_centre()
	var/list/data = make_casting_pair(centre)
	var/datum/faction/clockwork/faction = data[1]
	var/mob/living/carbon/human/servant = data[2]
	var/obj/item/clockwork_slab/slab = data[3]
	var/mob/living/carbon/human/target = make_human(get_step(centre, EAST), "Heretic", faction, FALSE)
	faction.add_components(CLOCK_GEIS, 1)
	var/datum/clockwork_scripture/geis/S = get_clockwork_scripture(CLOCK_SCRIPTURE_GEIS)
	TEST_ASSERT_EQUAL(S.channel_time, CLOCK_GEIS_CHANNEL, "Geis channel time")
	TEST_ASSERT(S.on_channel_tick(servant, slab, list(servant)), "Geis channel tick failed")
	S.channel_time = 0
	var/obj/item/weapon/nullrod/rod = allocate(/obj/item/weapon/nullrod, target.loc)
	target.put_in_hands(rod)
	TEST_ASSERT(S.recite(servant, slab), "Geis recite failed")
	TEST_ASSERT_NOTNULL(servant.clockwork_geis_arm, "Geis did not arm the slab")
	TEST_ASSERT(!slab.preattack(target, servant, 1, null), "A null rod should let the normal click continue")
	TEST_ASSERT_NULL(target.clockwork_geis, "A null rod did not block Geis")
	TEST_ASSERT_NOTNULL(servant.clockwork_geis_arm, "A null rod should not consume the Geis charge")
	target.drop_from_inventory(rod)
	TEST_ASSERT(!slab.preattack(target, servant, 1, "shift=1"), "A modified click should let the normal click continue")
	TEST_ASSERT_NULL(target.clockwork_geis, "A modified click should not bind with Geis")
	TEST_ASSERT(slab.preattack(target, servant, 1, null), "Geis preattack did not claim the bind click")
	TEST_ASSERT_NOTNULL(target.clockwork_geis, "Geis did not bind the target")
	TEST_ASSERT(target.stunned > 0, "Geis did not stun the target")
	TEST_ASSERT(target.silent > 0, "Geis did not mute the target")
	TEST_ASSERT_NOTNULL(servant.clockwork_geis_arm, "Geis should keep its charge for the second touch")
	TEST_ASSERT_EQUAL(servant.clockwork_geis_arm.bound_target, target, "Geis did not keep the bound target")
	qdel(target.clockwork_geis)
	target.SetStunned(0)
	TEST_ASSERT(!slab.preattack(target, servant, 1, null), "A cooldown refusal should let the normal click continue")
	TEST_ASSERT_NULL(target.clockwork_geis, "Geis tried to rebind during its cooldown")
	TEST_ASSERT_NOTNULL(servant.clockwork_geis_arm, "A cooldown refusal should not consume the Geis charge")
	target.clockwork_geis_cooldown_until = world.time - 1
	TEST_ASSERT(slab.preattack(target, servant, 1, null), "Geis preattack did not claim the post-cooldown bind")
	TEST_ASSERT_NOTNULL(target.clockwork_geis, "Geis could not bind after its cooldown expired")
	qdel(target.clockwork_geis)

/datum/unit_test/clockwork_w0/w03/w03_transgression/start()
	var/turf/centre = get_test_centre()
	var/list/data = make_casting_pair(centre)
	var/datum/faction/clockwork/faction = data[1]
	var/mob/living/carbon/human/servant = data[2]
	var/obj/item/clockwork_slab/slab = data[3]
	faction.add_components(CLOCK_BELLIGERENT, 2)
	var/datum/clockwork_scripture/sigil_of_transgression/S = get_clockwork_scripture(CLOCK_SCRIPTURE_SIGIL_OF_TRANSGRESSION)
	TEST_ASSERT_EQUAL(S.channel_time, CLOCK_TRANSGRESSION_CHANNEL, "Transgression channel time")
	S.channel_time = 0
	TEST_ASSERT(S.recite(servant, slab), "Transgression recite failed")
	var/obj/effect/clockwork_sigil/transgression/sigil = locate(/obj/effect/clockwork_sigil/transgression) in centre
	TEST_ASSERT_NOTNULL(sigil, "Transgression sigil did not spawn")
	var/mob/living/simple_animal/mouse/mouse = allocate(/mob/living/simple_animal/mouse, centre)
	TEST_ASSERT(!sigil.on_trigger(mouse), "Transgression should not trigger on a mouse")
	TEST_ASSERT(!QDELETED(sigil), "A mouse spent the Transgression sigil")
	var/mob/living/carbon/human/victim = make_human(centre, "Victim", faction, FALSE)
	TEST_ASSERT(sigil.on_trigger(victim), "Transgression did not trigger")
	TEST_ASSERT(victim.stunned > 0, "Transgression did not stun")
	TEST_ASSERT(QDELETED(sigil), "Transgression sigil was not spent")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), 1, "Transgression consumed the wrong number of components")

/datum/unit_test/clockwork_w0/w03/w03_submission/start()
	var/turf/centre = get_test_centre()
	var/list/data = make_casting_pair(centre)
	var/datum/faction/clockwork/w03_test/faction = data[1]
	var/mob/living/carbon/human/servant = data[2]
	var/obj/item/clockwork_slab/slab = data[3]
	var/mob/living/carbon/human/target = make_human(centre, "Recruit", faction, FALSE)
	faction.add_components(CLOCK_GEIS, 2)
	var/datum/clockwork_scripture/sigil_of_submission/S = get_clockwork_scripture(CLOCK_SCRIPTURE_SIGIL_OF_SUBMISSION)
	TEST_ASSERT_EQUAL(S.channel_time, CLOCK_SUBMISSION_CHANNEL, "Submission channel time")
	TEST_ASSERT(S.living_invokers_only, "Submission should ignore machine invokers")
	S.channel_time = 0
	TEST_ASSERT(S.recite(servant, slab), "Submission recite failed")
	var/obj/effect/clockwork_sigil/submission/sigil = locate(/obj/effect/clockwork_sigil/submission) in centre
	TEST_ASSERT_NOTNULL(sigil, "Submission sigil did not spawn")
	faction.servants_allowed = FALSE
	TEST_ASSERT(sigil.on_trigger(target), "Submission did not start on the target")
	sigil.conversion_start = world.time - CLOCK_SUBMISSION_TIME
	sigil.process()
	TEST_ASSERT_EQUAL(faction.offer_calls, 1, "Submission did not go through offer_servitude")
	TEST_ASSERT(!isclockworkservant(target), "Submission converted a target when the cap was full")
	faction.servants_allowed = TRUE
	TEST_ASSERT(sigil.on_trigger(target), "Submission could not retry after a refusal")
	sigil.conversion_start = world.time - CLOCK_SUBMISSION_TIME
	sigil.process()
	TEST_ASSERT_EQUAL(faction.offer_calls, 2, "Submission did not retry offer_servitude")
	var/mob/living/carbon/human/second = make_human(get_step(centre, WEST), "Second Recruit", faction, FALSE)
	target.forceMove(get_step(centre, SOUTH))
	second.forceMove(centre)
	sigil.process()
	TEST_ASSERT_EQUAL(sigil.target, second, "Submission did not pick up the next non-servant on its tile")
	var/mob/living/carbon/human/third = make_human(get_step(centre, NORTH), "Third Recruit", faction, FALSE)
	second.forceMove(get_step(centre, SOUTH))
	third.forceMove(centre)
	sigil.process()
	TEST_ASSERT_EQUAL(sigil.target, third, "Submission did not pick up a replacement when its target left")
	qdel(sigil)

/datum/unit_test/clockwork_w0/w03/w03_ai_conversion/start()
	var/turf/centre = get_test_centre()
	var/datum/faction/clockwork/w03_test/faction = make_w03_faction()
	var/mob/living/silicon/ai/AI = allocate(/mob/living/silicon/ai, centre, null, null, TRUE)
	TEST_ASSERT(!isclockworkservant(AI), "The AI should not start as a servant.")
	var/mob/living/carbon/human/caster = make_servant(get_step(centre, WEST), "Caster", faction)
	var/obj/item/clockwork_slab/slab = give_slab(caster)
	faction.add_components(CLOCK_GEIS, 2)
	var/datum/clockwork_scripture/sigil_of_submission/S = get_clockwork_scripture(CLOCK_SCRIPTURE_SIGIL_OF_SUBMISSION)
	S.channel_time = 0
	TEST_ASSERT(S.recite(caster, slab), "AI conversion cast failed")
	var/obj/effect/clockwork_sigil/submission/sigil = locate(/obj/effect/clockwork_sigil/submission) in centre
	TEST_ASSERT_NOTNULL(sigil, "AI conversion did not place the sigil under the core")
	TEST_ASSERT_EQUAL(sigil.loc, centre, "AI conversion sigil did not form on the AI core's turf")
	make_servant(get_step(centre, EAST), "First", faction)
	allocate(/obj/structure/clockwork/w0_weight_structure, get_step(centre, SOUTH))
	sigil.process()
	TEST_ASSERT_EQUAL(sigil.ai_progress_start, 0, "AI conversion should need CLOCK_AI_INVOKERS living servants")
	TEST_ASSERT_EQUAL(faction.add_calls, 0, "AI conversion started with too few servants")
	TEST_ASSERT(sigil in processing_objects, "The submission sigil stopped processing while the AI was on it")
	make_servant(get_step(centre, NORTH), "Second", faction)
	sigil.process()
	TEST_ASSERT_NOTNULL(sigil.ai_progress_start, "AI conversion did not track its progress with enough servants")
	sigil.ai_progress_start = world.time - CLOCK_AI_CONVERSION_TIME
	faction.servants_allowed = FALSE
	sigil.process()
	TEST_ASSERT_EQUAL(faction.add_calls, 0, "AI conversion ignored the servant cap")
	faction.servants_allowed = TRUE
	sigil.ai_progress_start = world.time - CLOCK_AI_CONVERSION_TIME
	sigil.process()
	TEST_ASSERT_EQUAL(faction.add_calls, 1, "AI conversion did not call add_servant")
	qdel(sigil)

/datum/unit_test/clockwork_w0/w03/w03_belligerent/start()
	var/turf/centre = get_test_centre()
	var/list/data = make_casting_pair(centre)
	var/datum/faction/clockwork/faction = data[1]
	var/mob/living/carbon/human/servant = data[2]
	var/obj/item/clockwork_slab/slab = data[3]
	faction.add_components(CLOCK_BELLIGERENT, 1)
	var/mob/living/carbon/human/victim = make_human(get_step(centre, EAST), "Victim", faction, FALSE)
	var/mob/living/carbon/human/blood_cultist = make_human(get_step(centre, WEST), "Blood Cultist", faction, FALSE)
	var/datum/role/cultist/cult_role = allocate(/datum/role/cultist)
	blood_cultist.mind.antag_roles[CULTIST] = cult_role
	var/datum/clockwork_scripture/belligerent/S = get_clockwork_scripture(CLOCK_SCRIPTURE_BELLIGERENT)
	TEST_ASSERT_EQUAL(S.channel_time, CLOCK_BELLIGERENT_MAX_CHANNEL, "Belligerent channel time")
	TEST_ASSERT(CLOCK_BELLIGERENT_WALK_LINGER > CLOCK_BELLIGERENT_MAX_CHANNEL / 10, "Belligerent walk linger should outlast the channel tick interval")
	victim.m_intent = M_INTENT_RUN
	blood_cultist.m_intent = M_INTENT_RUN
	TEST_ASSERT(S.on_channel_tick(servant, slab, list(servant)), "Belligerent tick failed")
	TEST_ASSERT_EQUAL(victim.m_intent, M_INTENT_WALK, "Belligerent did not force a non-servant to walk")
	TEST_ASSERT(blood_cultist.getFireLoss() > 0, "Belligerent did not burn a blood cultist")
	TEST_ASSERT(S.invoke(servant, slab, list(servant)), "Belligerent invoke failed")
	TEST_ASSERT_EQUAL(victim.m_intent, M_INTENT_RUN, "Belligerent did not restore the victim's intent")
	TEST_ASSERT(servant.knockdown > 0, "Belligerent did not knock down the chanter")
	servant.SetKnockdown(0)
	faction.add_components(CLOCK_BELLIGERENT, 1)
	var/before = faction.get_components(CLOCK_BELLIGERENT)
	var/datum/clockwork_scripture/belligerent/early = get_clockwork_scripture(CLOCK_SCRIPTURE_BELLIGERENT)
	early.channel_start_time = world.time - (CLOCK_BELLIGERENT_MAX_CHANNEL - 1 SECONDS)
	victim.m_intent = M_INTENT_RUN
	TEST_ASSERT_EQUAL(early.on_channel_tick(servant, slab, list(servant)), CLOCK_CHANNEL_COMPLETED_EARLY, "Belligerent did not stop early at 29 seconds")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before - 1, "An early-stop Belligerent did not pay its cost")
	TEST_ASSERT(servant.knockdown > 0, "An early-stop Belligerent did not apply recoil")
	TEST_ASSERT_EQUAL(victim.m_intent, M_INTENT_RUN, "An early-stop Belligerent did not restore the victim's intent")
	TEST_ASSERT_NULL(early.consumed, "An early-stop Belligerent would charge its cost twice")
	servant.SetKnockdown(0)
	TEST_ASSERT(early.invoke(servant, slab, list(servant)), "Belligerent invoke failed after an early stop")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before - 1, "Belligerent charged twice after an early stop")
	TEST_ASSERT_EQUAL(servant.knockdown, 0, "Belligerent applied recoil twice after an early stop")

/datum/unit_test/clockwork_w0/w03/w03_abscond/start()
	var/turf/centre = get_test_centre()
	var/list/data = make_casting_pair(centre)
	var/datum/faction/clockwork/faction = data[1]
	var/mob/living/carbon/human/servant = data[2]
	var/obj/item/clockwork_slab/slab = data[3]
	faction.add_components(CLOCK_GEIS, 1)
	var/datum/clockwork_scripture/abscond/S = get_clockwork_scripture(CLOCK_SCRIPTURE_ABSCOND)
	TEST_ASSERT_NOTNULL(S.can_recite(servant, slab), "Abscond should refuse without Reebe")
	TEST_ASSERT(!S.recite(servant, slab), "Abscond should not recite without Reebe")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_GEIS), 1, "A refused Abscond should not spend components")

/obj/machinery/power/apc/w03_test
	name = "clockwork test APC"

/obj/machinery/power/apc/w03_test/initialize()
	return

/obj/machinery/power/apc/w03_test/update()
	return

/obj/machinery/power/apc/w03_test/process()
	return

/datum/unit_test/clockwork_w0/w03/w03_cog/start()
	var/turf/centre = get_test_centre()
	var/turf/apc_turf = get_test_turf(2, 2)
	var/datum/faction/clockwork/faction = make_w03_faction()
	var/mob/living/carbon/human/servant = make_servant(centre, "Engineer", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	var/datum/role/clockwork/servant/role = servant.mind.GetRole(CLOCKWORK_SERVANT)
	role.focus = CLOCK_HIEROPHANT
	faction.add_components(CLOCK_REPLICANT, 1)
	var/datum/clockwork_scripture/integration_cog/S = get_clockwork_scripture(CLOCK_SCRIPTURE_INTEGRATION_COG)
	S.channel_time = 0
	TEST_ASSERT(S.recite(servant, slab), "Integration Cog recite failed")
	var/obj/item/clockwork_integration_cog/cog = locate(/obj/item/clockwork_integration_cog) in centre
	TEST_ASSERT_NOTNULL(cog, "Integration Cog did not form")
	TEST_ASSERT_EQUAL(cog.focus, CLOCK_HIEROPHANT, "Cog did not inherit the servant's focus")
	var/obj/machinery/power/apc/w03_test/apc = allocate(/obj/machinery/power/apc/w03_test, apc_turf, SOUTH, 1)
	apc.opened = TRUE
	apc.operating = TRUE
	apc.stat = 0
	var/obj/item/weapon/cell/cell = allocate(/obj/item/weapon/cell, apc)
	cell.charge = cell.maxcharge
	apc.cell = cell
	servant.put_in_hands(cog)
	TEST_ASSERT(cog.apc_insert(apc, servant), "Cog insertion was not handled")
	TEST_ASSERT_EQUAL(cog.loc, apc, "Cog was not seated in the APC")
	TEST_ASSERT(apc.stat & NOAICONTROL, "Cog did not block AI APC control")
	apc.enable_AI_control()
	TEST_ASSERT(!(apc.stat & NOAICONTROL), "Test APC AI control did not clear")
	cog.process()
	TEST_ASSERT(apc.stat & NOAICONTROL, "Cog did not re-apply AI control after a wire pulse")
	cog.last_process_time = world.time - CLOCK_COG_PRODUCTION_TIME
	var/charge_before = cell.charge
	var/hiero_before = faction.get_components(CLOCK_HIEROPHANT)
	cog.process()
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_HIEROPHANT), hiero_before + 1, "Cog did not produce its focus")
	TEST_ASSERT(cell.charge < charge_before, "Cog did not drain the APC cell")
	apc.operating = FALSE
	cog.last_process_time = world.time - CLOCK_COG_PRODUCTION_TIME
	hiero_before = faction.get_components(CLOCK_HIEROPHANT)
	cog.process()
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_HIEROPHANT), hiero_before, "Cog produced while the APC was off")
	apc.operating = TRUE
	var/old_station_z = map.zMainStation
	map.zMainStation = apc_turf.z + 1
	cog.last_process_time = world.time - CLOCK_COG_PRODUCTION_TIME
	cog.process()
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_HIEROPHANT), hiero_before, "Cog produced off the station z-level")
	map.zMainStation = old_station_z
	var/obj/item/tool/screwdriver/screwdriver = allocate(/obj/item/tool/screwdriver, servant)
	servant.put_in_hands(screwdriver)
	apc.opened = TRUE
	apc.attackby(screwdriver, servant)
	TEST_ASSERT_NULL(cog.apc, "A screwdriver did not detach the cog")
	TEST_ASSERT(!(apc.stat & NOAICONTROL), "Removing the cog did not restore AI APC control")
	qdel(screwdriver)
	servant.put_in_hands(cog)
	TEST_ASSERT(cog.apc_insert(apc, servant), "Cog reinsertion was not handled")
	var/obj/item/tool/solder/screw/screwlike = allocate(/obj/item/tool/solder/screw, servant)
	servant.put_in_hands(screwlike)
	TEST_ASSERT(screwlike.is_screwdriver(servant), "The test tool should count as a screwdriver")
	apc.opened = TRUE
	apc.attackby(screwlike, servant)
	TEST_ASSERT_NULL(cog.apc, "A screwdriver-like tool did not detach the cog")
	TEST_ASSERT(!(apc.stat & NOAICONTROL), "Removing the cog with a screwdriver-like tool did not restore AI APC control")
	qdel(screwlike)
	servant.put_in_hands(cog)
	TEST_ASSERT(cog.apc_insert(apc, servant), "Cog reinsertion was not handled")
	var/ai_wire = 0
	for(var/colour in apc.wires.wires)
		if(apc.wires.wire_names["[apc.wires.wires[colour]]"] == "AI Control")
			ai_wire = apc.wires.wires[colour]
	TEST_ASSERT(ai_wire, "Could not identify the APC AI control wire")
	apc.wires.wires_status |= ai_wire
	cog.detach()
	TEST_ASSERT(apc.stat & NOAICONTROL, "Removing the cog restored AI control while the AI wire was cut")
	apc.wires.wires_status &= ~ai_wire
	apc.opened = FALSE
	apc.has_electronics = 2
	apc.stat = 0
	apc.wiresexposed = FALSE
	var/obj/item/tool/screwdriver/panel_screwdriver = allocate(/obj/item/tool/screwdriver, servant)
	apc.attackby(panel_screwdriver, servant)
	TEST_ASSERT(apc.wiresexposed, "A screwdriver did not open the APC panel when no cog was installed")
	TEST_ASSERT(!apc.opened, "Opening the APC panel should not open the cover")
