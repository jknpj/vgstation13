var/global/clockwork_unit_test_serial = 0

/datum/unit_test/clockwork
	abstract_type = /datum/unit_test/clockwork

/datum/unit_test/clockwork/proc/make_faction()
	if(!ticker.mode)
		ticker.mode = new /datum/gamemode
	var/datum/faction/clockwork/F = allocate(/datum/faction/clockwork)
	factions_with_hud_icons -= F
	F.cap_value = CLOCK_CAP_MIN
	return F

/datum/unit_test/clockwork/proc/give_mind(mob/M, var/job = "Assistant")
	var/datum/mind/unit_mind = new /datum/mind("clockwork_unit_[++clockwork_unit_test_serial]")
	unit_mind.current = M
	M.mind = unit_mind
	unit_mind.assigned_role = job
	unit_mind.name = M.real_name ? M.real_name : M.name
	return unit_mind

/datum/unit_test/clockwork/proc/make_human(var/job = "Assistant")
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	give_mind(H, job)
	return H

/datum/unit_test/clockwork/proc/make_robot(var/job = "Cyborg")
	var/mob/living/silicon/robot/R = allocate(/mob/living/silicon/robot)
	give_mind(R, job)
	return R

/datum/unit_test/clockwork/proc/make_ai()
	var/mob/living/silicon/ai/A = allocate(/mob/living/silicon/ai)
	give_mind(A, "AI")
	return A

/datum/unit_test/clockwork/proc/make_mommi()
	var/mob/living/silicon/robot/mommi/M = allocate(/mob/living/silicon/robot/mommi)
	give_mind(M, "Mobile MMI")
	return M

/datum/unit_test/clockwork/proc/give_loyalty(mob/living/carbon/human/H)
	var/obj/item/weapon/implant/loyalty/I = allocate(/obj/item/weapon/implant/loyalty, H)
	I.imp_in = H
	return I

/datum/unit_test/clockwork/proc/add_servants(datum/faction/clockwork/F, var/count)
	var/list/made = list()
	for(var/i = 1 to count)
		var/mob/living/carbon/human/H = make_human()
		if(!F.add_servant(H, "unit test"))
			break
		made += H
	return made

/obj/structure/clockwork/unit_test_cv
	cv_value = CLOCK_CV_CACHE

/obj/structure/clockwork/unit_test_cv/offstation
	counts_for_cv()
		return FALSE

/datum/shuttle/escape/clockwork_unit_test
	var/area/target = null

/datum/shuttle/escape/clockwork_unit_test/has_area(var/area/A)
	return A == target

/mob/living/silicon/robot/mommi/cogspider/clockwork_unit_test/is_clockwork_construct()
	return TRUE

/mob/living/carbon/human/clockwork_strike_test
	var/strike_calls = 0
	var/mob/living/last_striker = null

/mob/living/carbon/human/clockwork_strike_test/clockwork_record_strike(mob/living/attacker)
	strike_calls++
	last_striker = attacker
	return TRUE

/mob/living/carbon/human/clockwork_strike_test/get_unarmed_damage(atom/victim)
	return 10

/mob/living/carbon/human/clockwork_strike_test/zero_damage/apply_damage(var/damage = 0,var/damagetype = BRUTE, var/def_zone = null, var/blocked = 0, var/sharp = 0, var/edge = 0, var/obj/used_weapon = null, ignore_events = 0)
	return 0

/mob/living/carbon/human/clockwork_strike_test/armoured/run_armor_check(var/def_zone = null, var/attack_flag = "melee", var/absorb_text = null, var/soften_text = null, modifier = 1, var/quiet = 0, var/armor_penetration = 0)
	return 100

/mob/living/silicon/robot/clockwork_strike_test
	var/strike_calls = 0
	var/mob/living/last_striker = null

/mob/living/silicon/robot/clockwork_strike_test/clockwork_record_strike(mob/living/attacker)
	strike_calls++
	last_striker = attacker
	return TRUE

/mob/living/simple_animal/hostile/clockwork/clockwork_strike_test
	var/strike_calls = 0
	var/mob/living/last_striker = null

/mob/living/simple_animal/hostile/clockwork/clockwork_strike_test/clockwork_record_strike(mob/living/attacker)
	strike_calls++
	last_striker = attacker
	return TRUE

/datum/unit_test/clockwork/proc/prepare_projectile_hit(obj/item/projectile/P, mob/living/attacker, atom/target)
	P.firer = attacker
	P.is_crit = TRUE
	P.nodamage = TRUE
	P.def_zone = LIMB_CHEST
	P.starting = get_turf(target)
	return P

/datum/clockwork_event_probe
	var/list/sources = list()

/datum/clockwork_event_probe/proc/on_added(datum/mind/M, source)
	sources += source

/datum/faction/clockwork/unit_test_offer_faction
	var/next_answer = null
	var/reenter = FALSE
	var/reentered = FALSE
	var/reentrant_result = null
	var/turf/move_target_to = null

/datum/faction/clockwork/unit_test_offer_faction/prompt_servitude(mob/living/M, source)
	if(reenter && !reentered)
		reentered = TRUE
		reentrant_result = offer_servitude(M, null, source)
	if(move_target_to)
		M.forceMove(move_target_to)
	return next_answer

/datum/unit_test/clockwork/roundstart_real_path/start()
	var/datum/gamemode/dynamic/D = new /datum/gamemode/dynamic
	var/datum/gamemode/old_mode = ticker.mode
	ticker.mode = D
	var/datum/dynamic_ruleset/roundstart/clockwork/CW = new
	var/turf/T = get_test_turf(0, 0)
	var/mob/new_player/P = allocate(/mob/new_player)
	P.mind = new /datum/mind("w1roundstart_new")
	P.mind.current = P
	P.mind.assigned_role = "Assistant"
	CW.assigned = list(P)
	var/datum/faction/clockwork/F = D.CreateFaction(/datum/faction/clockwork, null, 1)
	var/datum/clockwork_event_probe/probe = allocate(/datum/clockwork_event_probe)
	F.register_event(/event/clockwork_servant_added, probe, nameof(probe::on_added()))
	TEST_ASSERT(CW.execute(), "The roundstart ruleset failed to assign a new_player")
	TEST_ASSERT_NOTNULL(F, "The roundstart ruleset made no faction")
	TEST_ASSERT_EQUAL(probe.sources.len, 1, "The roundstart servant did not fire the added event")
	TEST_ASSERT_EQUAL(probe.sources[1], CLOCK_SERVANT_SOURCE_ROUNDSTART, "The roundstart event source flag is wrong")
	var/datum/role/clockwork/servant/R = P.mind.GetRole(CLOCKWORK_SERVANT)
	TEST_ASSERT_NOTNULL(R, "The roundstart ruleset did not assign the role to the new_player mind")
	TEST_ASSERT_EQUAL(F.count_servants(), 0, "A new_player was counted as a living servant before post-setup")
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	P.mind.current = H
	H.mind = P.mind
	P.mind = null
	F.OnPostSetup()
	TEST_ASSERT_NOTNULL(R.slab, "Roundstart OnPostSetup did not give the servant a slab")
	TEST_ASSERT(isclockworkservant(H), "The roundstart servant lost the role after post-setup")
	factions_with_hud_icons -= F
	D.factions -= F
	qdel(F)
	ticker.mode = old_mode

/datum/unit_test/clockwork/economy_pool_cap/start()
	var/datum/faction/clockwork/F = make_faction()
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), 0, "A new pool already holds components")
	TEST_ASSERT_EQUAL(F.add_components(CLOCK_GEIS, 1000), CLOCK_POOL_BASE_CAPACITY, "The base pool cap is wrong")
	TEST_ASSERT_EQUAL(F.add_components(CLOCK_GEIS, 1000), 0, "The base pool accepted components above its cap")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), CLOCK_POOL_BASE_CAPACITY, "The pool count is wrong")

	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache)
	F.register_structure(cache)
	TEST_ASSERT_EQUAL(F.add_components(CLOCK_GEIS, 1000), CLOCK_CACHE_STORAGE, "Pool did not accept the cache's storage")
	F.unregister_structure(cache)
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), CLOCK_POOL_BASE_CAPACITY + CLOCK_CACHE_STORAGE, "Pool contents changed when the cap fell")
	F.add_components(CLOCK_GEIS, 1)
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), CLOCK_POOL_BASE_CAPACITY + CLOCK_CACHE_STORAGE, "Pool accepted components above its base cap after a cache was removed")

/datum/unit_test/clockwork/slab_only_focus/start()
	var/datum/faction/clockwork/F = make_faction()
	var/obj/item/clockwork_slab/S = allocate(/obj/item/clockwork_slab)
	S.stored_components[CLOCK_GEIS] = 2
	F.pool[CLOCK_GEIS] = 5
	TEST_ASSERT(F.has_components(list(CLOCK_GEIS = 1), S), "A slab holding the component could not pay for it")
	TEST_ASSERT(F.spend_components(list(CLOCK_GEIS = 2), S), "The slab could not pay two components")
	TEST_ASSERT(!S.stored_components[CLOCK_GEIS], "The slab did not pay first")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), 5, "The pool was spent before the slab")
	TEST_ASSERT(F.spend_components(list(CLOCK_GEIS = 3), S), "The pool could not pay the rest")
	TEST_ASSERT_EQUAL(F.get_components(CLOCK_GEIS), 2, "The pool did not pay the rest")
	TEST_ASSERT(!F.spend_components(list(CLOCK_GEIS = 3), S), "Spending more than was available succeeded")
	TEST_ASSERT_EQUAL(F.components_spent[CLOCK_GEIS], 5, "Spent components were not counted")

/datum/unit_test/clockwork/cv_ignores_off_station/start()
	var/datum/faction/clockwork/F = make_faction()
	var/obj/structure/clockwork/unit_test_cv/onsite = allocate(/obj/structure/clockwork/unit_test_cv)
	var/obj/structure/clockwork/unit_test_cv/offstation/off = allocate(/obj/structure/clockwork/unit_test_cv/offstation)
	F.register_structure(onsite)
	F.register_structure(off)
	TEST_ASSERT_EQUAL(F.station_cv(), CLOCK_CV_CACHE, "Off-station structure counted towards CV")
	F.unregister_structure(off)
	TEST_ASSERT_EQUAL(F.station_cv(), CLOCK_CV_CACHE, "Unregistering the off-station structure changed CV")
	F.unregister_structure(onsite)
	TEST_ASSERT_EQUAL(F.station_cv(), 0, "Unregistering the station structure did not remove its CV")

/datum/unit_test/clockwork/cv_multiplier_applied/start()
	var/datum/faction/clockwork/F = make_faction()
	var/obj/structure/clockwork/unit_test_cv/plain = allocate(/obj/structure/clockwork/unit_test_cv)
	plain.cv_value = CLOCK_CV_CACHE
	F.register_structure(plain)
	for(var/i = 1 to 2)
		var/obj/structure/clockwork/unit_test_cv/scaled = allocate(/obj/structure/clockwork/unit_test_cv)
		scaled.cv_value = CLOCK_CV_AIRLOCK
		scaled.clockwork_cv_multiplier = CLOCK_ARTIFACT_CV_PCT / 100
		F.register_structure(scaled)
	var/expected = CLOCK_CV_CACHE + 2 * round(CLOCK_CV_AIRLOCK * CLOCK_ARTIFACT_CV_PCT / 100)
	TEST_ASSERT_EQUAL(F.station_cv(), expected, "Scaled CV did not apply the multiplier and round each structure")
	TEST_ASSERT_EQUAL(F.peak_cv, expected, "Peak CV did not record the scaled CV")
	TEST_ASSERT_EQUAL(F.cached_cv, expected, "Cached CV did not record the scaled CV")

/datum/unit_test/clockwork/tier_latch/start()
	var/datum/faction/clockwork/F = make_faction()
	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache)
	F.register_structure(cache)
	TEST_ASSERT(!F.tier_unlocked(CLOCK_TIER_SCRIPT), "Scripts unlocked below the CV gate")
	var/obj/structure/clockwork/unit_test_cv/cv_piece = allocate(/obj/structure/clockwork/unit_test_cv)
	cv_piece.cv_value = CLOCK_SCRIPTS_CV - CLOCK_CV_CACHE
	F.register_structure(cv_piece)
	TEST_ASSERT(F.tier_unlocked(CLOCK_TIER_SCRIPT), "Scripts did not unlock with a cache and CLOCK_SCRIPTS_CV")
	F.unregister_structure(cache)
	TEST_ASSERT(F.tier_unlocked(CLOCK_TIER_SCRIPT), "The unlocked Scripts tier did not stay unlocked")

	var/datum/faction/clockwork/F2 = make_faction()
	for(var/i = 1 to CLOCK_APPS_CACHES)
		F2.register_structure(allocate(/obj/structure/clockwork/cache))
	var/obj/structure/clockwork/unit_test_cv/fill = allocate(/obj/structure/clockwork/unit_test_cv)
	fill.cv_value = CLOCK_APPS_CV - CLOCK_APPS_CACHES * CLOCK_CV_CACHE
	F2.register_structure(fill)
	TEST_ASSERT(!F2.tier_unlocked(CLOCK_TIER_APPLICATION), "Applications unlocked without an obelisk")
	F2.register_structure(allocate(/obj/structure/clockwork/obelisk))
	TEST_ASSERT(F2.tier_unlocked(CLOCK_TIER_APPLICATION), "Applications did not unlock at its gate")
	TEST_ASSERT(!F2.tier_unlocked(CLOCK_TIER_REVENANT), "Revenant unlocked below its CV and machines")
	var/obj/structure/clockwork/unit_test_cv/revenant_cv = allocate(/obj/structure/clockwork/unit_test_cv)
	revenant_cv.cv_value = CLOCK_REVENANT_CV
	F2.register_structure(revenant_cv)
	TEST_ASSERT(!F2.tier_unlocked(CLOCK_TIER_REVENANT), "Revenant unlocked without powered machines")
	F2.register_structure(allocate(/obj/structure/clockwork/mania_motor))
	F2.register_structure(allocate(/obj/structure/clockwork/mania_motor))
	TEST_ASSERT(F2.tier_unlocked(CLOCK_TIER_REVENANT), "Revenant did not unlock with CV and powered machines")

	var/datum/faction/clockwork/AI_F = make_faction()
	var/mob/living/silicon/ai/A = make_ai()
	TEST_ASSERT(AI_F.add_servant(A, "unit test"), "AI conversion failed")
	TEST_ASSERT(AI_F.ai_converted, "AI conversion did not flag the AI path")
	TEST_ASSERT(AI_F.tier_unlocked(CLOCK_TIER_JUDGEMENT), "AI conversion did not unlock Judgement")
	AI_F.ai_converted = FALSE
	AI_F.ai_destroyed = FALSE
	TEST_ASSERT(AI_F.tier_unlocked(CLOCK_TIER_JUDGEMENT), "The unlocked Judgement tier did not stay unlocked")

/datum/unit_test/clockwork/construct_cap_scales_with_cv/start()
	var/datum/faction/clockwork/F = make_faction()
	TEST_ASSERT_EQUAL(F.construct_slots_left(), CLOCK_CONSTRUCT_MIN, "Empty CV should give the minimum construct slots")
	var/obj/structure/clockwork/unit_test_cv/cv_piece = allocate(/obj/structure/clockwork/unit_test_cv)
	cv_piece.cv_value = CLOCK_CONSTRUCT_CV_PER_SLOT * 2
	F.register_structure(cv_piece)
	TEST_ASSERT_EQUAL(F.construct_slots_left(), 2, "Construct slots did not scale with CV")
	cv_piece.cv_value = CLOCK_CONSTRUCT_CV_PER_SLOT * CLOCK_CONSTRUCT_MAX * 2
	F.station_cv()
	TEST_ASSERT_EQUAL(F.construct_slots_left(), CLOCK_CONSTRUCT_MAX, "Construct slots exceeded the maximum")
	var/mob/living/simple_animal/hostile/clockwork/first_construct = allocate(/mob/living/simple_animal/hostile/clockwork)
	F.register_construct(first_construct)
	TEST_ASSERT_EQUAL(F.construct_slots_left(), CLOCK_CONSTRUCT_MAX - 1, "A registered construct did not take a slot")
	F.unregister_construct(first_construct)
	TEST_ASSERT_EQUAL(F.construct_slots_left(), CLOCK_CONSTRUCT_MAX, "Unregistering a construct did not free a slot")

/datum/unit_test/clockwork/cap_formula_and_ratchet/start()
	var/datum/faction/clockwork/F = make_faction()
	var/list/old_players = player_list.Copy()
	var/list/added = list()
	var/list/pops = list(12, 24, 40)
	var/list/expected = list(5, 6, 10)
	for(var/i = 1 to pops.len)
		for(var/j = 1 to pops[i] - added.len)
			var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
			added += H
			player_list += H
		F.update_cap()
		TEST_ASSERT_EQUAL(F.servant_cap(), expected[i], "Cap formula wrong at population [pops[i]]")
	player_list.Cut()
	for(var/mob/P in old_players)
		player_list += P
	F.update_cap()
	TEST_ASSERT_EQUAL(F.servant_cap(), 10, "The servant cap did not ratchet down with the population")

/datum/unit_test/clockwork/cap_and_refusals/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/offerer = make_human()
	add_servants(F, CLOCK_CAP_MIN)
	TEST_ASSERT_EQUAL(F.count_servants(), CLOCK_CAP_MIN, "Did not make the cap's worth of servants")

	var/mob/living/carbon/human/extra = make_human()
	TEST_ASSERT_NOTNULL(F.can_add_servant(extra, "unit test"), "A full cult accepted another servant")
	TEST_ASSERT(!F.add_servant(extra, "unit test"), "add_servant ignored the cap")
	TEST_ASSERT(!F.offer_servitude(extra, offerer, "unit test"), "offer_servitude ignored the cap")
	TEST_ASSERT(!isclockworkservant(extra), "A full cult converted a servant")
	TEST_ASSERT(extra.stunned > 0, "A refused target was not bound")

	var/mob/living/carbon/human/admin_added = make_human()
	TEST_ASSERT(F.add_servant(admin_added, "admin", TRUE), "Admin override did not bypass the cap")
	TEST_ASSERT(isclockworkservant(admin_added), "Admin override did not make a servant")

	var/datum/faction/clockwork/F2 = make_faction()
	var/mob/living/carbon/human/implanted = make_human()
	give_loyalty(implanted)
	TEST_ASSERT_NOTNULL(F2.can_add_servant(implanted, "unit test"), "A loyalty-implanted target was convertible")
	TEST_ASSERT(!F2.offer_servitude(implanted, offerer, "unit test"), "An implanted target accepted an offer")
	TEST_ASSERT(!isclockworkservant(implanted), "An implanted target became a servant")
	TEST_ASSERT(implanted.stunned > 0, "An implanted refusal was not bound")

	var/mob/living/carbon/human/chaplain = make_human("Chaplain")
	TEST_ASSERT_NOTNULL(F2.can_add_servant(chaplain, "unit test"), "The Chaplain was convertible")
	TEST_ASSERT(!F2.offer_servitude(chaplain, offerer, "unit test"), "The Chaplain accepted an offer")
	TEST_ASSERT(!isclockworkservant(chaplain), "The Chaplain became a servant")

	var/mob/living/silicon/robot/mommi/mommi = make_mommi()
	TEST_ASSERT_NOTNULL(F2.can_add_servant(mommi, "unit test"), "A MoMMI was convertible")
	TEST_ASSERT(!F2.offer_servitude(mommi, offerer, "unit test"), "A MoMMI accepted an offer")
	TEST_ASSERT(!isclockworkservant(mommi), "A MoMMI became a servant")

	var/datum/faction/clockwork/F3 = make_faction()
	var/mob/living/carbon/human/cult_target = make_human()
	cult_target.mind.antag_roles[CULTIST] = cult_target.mind
	TEST_ASSERT_NOTNULL(F3.can_add_servant(cult_target, "unit test"), "A blood cultist was convertible")
	var/mob/living/carbon/human/servant_target = make_human()
	TEST_ASSERT(F3.add_servant(servant_target, "unit test"), "Could not make the servant target")
	TEST_ASSERT_NOTNULL(F3.can_add_servant(cult_target, "unit test"), "A blood cultist passed the second check")
	var/datum/role/cultist/C = new
	TEST_ASSERT(!C.CanBeAssigned(servant_target.mind), "The blood cult role accepted a clockwork servant")
	ticker.mode.orphaned_roles -= C
	qdel(C)

/datum/unit_test/clockwork/consent_accept_refuse/start()
	var/datum/faction/clockwork/unit_test_offer_faction/F = allocate(/datum/faction/clockwork/unit_test_offer_faction)
	factions_with_hud_icons -= F
	F.cap_value = CLOCK_CAP_MIN
	var/mob/living/carbon/human/offerer = make_human()

	F.next_answer = "Refuse"
	F.reenter = TRUE
	var/mob/living/carbon/human/refuser = make_human()
	TEST_ASSERT(!F.offer_servitude(refuser, offerer, "unit test"), "A refusal was accepted")
	TEST_ASSERT(!isclockworkservant(refuser), "A refuser became a servant")
	TEST_ASSERT(refuser.stunned >= CLOCK_SUBMISSION_REFUSAL_BIND, "A refusal did not bind the target")
	TEST_ASSERT_EQUAL(F.reentrant_result, FALSE, "A second offer was allowed while the first was pending")

	F.next_answer = "Accept"
	F.reenter = FALSE
	F.reentered = FALSE
	var/mob/living/carbon/human/accepted = make_human()
	TEST_ASSERT(F.offer_servitude(accepted, offerer, "unit test"), "An accepted prompt was refused")
	TEST_ASSERT(isclockworkservant(accepted), "An accepted prompt did not make a servant")

	F.next_answer = null
	var/mob/living/carbon/human/silent = make_human()
	TEST_ASSERT(F.offer_servitude(silent, offerer, "unit test"), "A consent timeout did not accept")
	TEST_ASSERT(isclockworkservant(silent), "A consent timeout did not make a servant")

	F.next_answer = "Accept"
	F.move_target_to = get_test_turf(8, 8)
	var/mob/living/carbon/human/moved = make_human()
	TEST_ASSERT(!F.offer_servitude(moved, offerer, "unit test"), "A target that left the sigil was accepted")
	TEST_ASSERT(!isclockworkservant(moved), "A target that left the sigil became a servant")

	var/datum/faction/clockwork/F2 = make_faction()
	var/mob/living/silicon/robot/R = make_robot()
	TEST_ASSERT(F2.offer_servitude(R, offerer, "unit test"), "A cyborg was not converted")
	TEST_ASSERT(isclockworkservant(R), "A cyborg did not become a servant")
	TEST_ASSERT(istype(R.laws, /datum/ai_laws/ratvar), "A converted cyborg did not get the ratvar laws")
	TEST_ASSERT(R.stunned == 0, "A cyborg was bound instead of converted")

/datum/unit_test/clockwork/ai_and_linked_borgs/start()
	var/datum/faction/clockwork/F = make_faction()
	add_servants(F, 3)
	var/mob/living/silicon/ai/A = make_ai()
	var/list/borgs = list()
	for(var/i = 1 to 3)
		var/mob/living/silicon/robot/R = make_robot()
		R.connected_ai = A
		A.connected_robots += R
		borgs += R
	TEST_ASSERT(F.add_servant(A, "unit test"), "The AI was not converted")
	TEST_ASSERT(isclockworkservant(A), "The AI did not become a servant")
	TEST_ASSERT(istype(A.laws, /datum/ai_laws/ratvar), "The AI did not get the ratvar laws")
	TEST_ASSERT_EQUAL(F.count_servants(), CLOCK_CAP_MIN, "Linked borgs exceeded the cap")
	TEST_ASSERT(isclockworkservant(borgs[1]), "The first linked borg was not converted")
	TEST_ASSERT(!isclockworkservant(borgs[2]) && !borgs[2].connected_ai, "An over-cap linked borg was not unlinked")
	TEST_ASSERT(!isclockworkservant(borgs[3]) && !borgs[3].connected_ai, "The last over-cap linked borg was not unlinked")

/datum/unit_test/clockwork/ascended_counts/start()
	var/datum/faction/clockwork/F = make_faction()
	var/list/servants = add_servants(F, CLOCK_CAP_MIN)
	var/datum/role/clockwork/servant/ascended_one = isclockworkservant(servants[1])
	ascended_one.ascended = TRUE
	var/mob/living/carbon/human/extra = make_human()
	TEST_ASSERT_NOTNULL(F.can_add_servant(extra, "unit test"), "An ascended servant did not count for the cap")
	TEST_ASSERT_EQUAL(F.count_servants(), CLOCK_CAP_MIN, "An ascended servant was not counted")

	var/datum/role/clockwork/eminence/ghost_eminence = allocate(/datum/role/clockwork/eminence)
	F.members += ghost_eminence
	TEST_ASSERT_EQUAL(F.count_servants(), CLOCK_CAP_MIN, "A ghost Eminence counted as a servant")
	TEST_ASSERT_NOTNULL(F.can_add_servant(extra, "unit test"), "A ghost Eminence changed the cap")

/datum/unit_test/clockwork/silicon_objective_destroyed_counts/start()
	var/datum/faction/clockwork/F = make_faction()
	var/datum/objective/clockwork_silicons/SO = new
	F.objective_holder.AddObjective(SO, null, F)
	TEST_ASSERT(SO.IsFulfilled(), "No tracked silicons was not a success")

	var/mob/living/silicon/robot/R = make_robot()
	F.update_silicon_tracking()
	var/list/results = SO.count_silicons()
	TEST_ASSERT_EQUAL(results[2], 1, "A living station borg was not tracked")
	TEST_ASSERT(!SO.IsFulfilled(), "An unconverted tracked borg fulfilled the objective")

	R.stat = DEAD
	F.update_silicon_tracking()
	results = SO.count_silicons()
	TEST_ASSERT_EQUAL(results[1], 0, "A destroyed unconverted borg counted as converted")
	TEST_ASSERT(!SO.IsFulfilled(), "A destroyed unconverted borg fulfilled the objective")

	var/datum/faction/clockwork/F2 = make_faction()
	var/datum/objective/clockwork_silicons/SO2 = new
	F2.objective_holder.AddObjective(SO2, null, F2)
	var/mob/living/silicon/robot/R2 = make_robot()
	F2.update_silicon_tracking()
	TEST_ASSERT(F2.add_servant(R2, "unit test"), "The second borg was not converted")
	R2.stat = DEAD
	F2.update_silicon_tracking()
	TEST_ASSERT(SO2.IsFulfilled(), "A borg that died while a servant did not count as converted")

/datum/unit_test/clockwork/deconversion/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/converted = make_human()
	TEST_ASSERT(F.add_servant(converted, "unit test"), "Could not convert the test servant")
	var/datum/role/clockwork/servant/R = isclockworkservant(converted)
	R.handle_splashed_reagent(HOLYWATER, TOUCH, CLOCK_HOLY_DOUBT_MAX / CLOCK_HOLY_DOUBT_PER_UNIT)
	TEST_ASSERT(!isclockworkservant(converted), "Holy water did not deconvert the servant")

	var/datum/faction/clockwork/F2 = make_faction()
	var/mob/living/carbon/human/founder = make_human()
	TEST_ASSERT(F2.add_servant(founder, CLOCK_SERVANT_SOURCE_ROUNDSTART), "Could not make the roundstart servant")
	var/datum/role/clockwork/servant/R2 = isclockworkservant(founder)
	R2.handle_splashed_reagent(HOLYWATER, TOUCH, CLOCK_HOLY_DOUBT_MAX / CLOCK_HOLY_DOUBT_PER_UNIT)
	TEST_ASSERT(isclockworkservant(founder), "Holy water freed a roundstart servant")
	TEST_ASSERT_EQUAL(R2.doubt, CLOCK_HOLY_DOUBT_MAX, "Holy water doubt did not cap for a roundstart servant")

	var/datum/faction/clockwork/F3 = make_faction()
	var/mob/living/carbon/human/implanted = make_human()
	TEST_ASSERT(F3.add_servant(implanted, "unit test"), "Could not convert the implanted test servant")
	var/obj/item/weapon/implant/loyalty/I = give_loyalty(implanted)
	var/datum/role/clockwork/servant/R3 = isclockworkservant(implanted)
	TEST_ASSERT(!R3.on_loyalty_implant(I), "The converted servant reported resisting the implant")
	TEST_ASSERT(!isclockworkservant(implanted), "The loyalty implant did not deconvert the servant")

	var/datum/faction/clockwork/F4 = make_faction()
	var/mob/living/carbon/human/resisting = make_human()
	TEST_ASSERT(F4.add_servant(resisting, CLOCK_SERVANT_SOURCE_ROUNDSTART), "Could not make the resisting founder")
	var/obj/item/weapon/implant/loyalty/I2 = give_loyalty(resisting)
	var/datum/role/clockwork/servant/R4 = isclockworkservant(resisting)
	TEST_ASSERT(R4.on_loyalty_implant(I2), "The roundstart founder did not report resisting the implant")
	I2.implanted(null)
	TEST_ASSERT(QDELETED(I2), "The resisting founder did not destroy the implant")
	TEST_ASSERT(isclockworkservant(resisting), "The resisting founder lost the servant role")

/datum/unit_test/clockwork/holy_water_doubt_hook/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/H = make_human()
	TEST_ASSERT(F.add_servant(H, "unit test"), "Could not convert the test servant")
	var/datum/role/clockwork/servant/R = isclockworkservant(H)
	R.handle_splashed_reagent(HOLYWATER, TOUCH, 1)
	TEST_ASSERT_EQUAL(R.doubt, CLOCK_HOLY_DOUBT_PER_UNIT, "Holy water doubt did not use the base amount without a religion")
#ifdef CLOCKWORK_W11_BODIES
	var/datum/religion/clockworkcult/religion = allocate(/datum/religion/clockworkcult)
	ticker.religions += religion
	var/mob/living/carbon/human/H2 = make_human()
	TEST_ASSERT(F.add_servant(H2, "unit test"), "Could not convert the second test servant")
	var/datum/role/clockwork/servant/R2 = isclockworkservant(H2)
	R2.handle_splashed_reagent(HOLYWATER, TOUCH, 1)
	TEST_ASSERT_EQUAL(R2.doubt, CLOCK_HOLY_DOUBT_PER_UNIT * CLOCK_SCHISM_DOUBT_MULT, "The Clockwork religion did not scale holy water doubt")
	ticker.religions -= religion
#endif

/datum/unit_test/clockwork/faction_lifecycle/start()
	var/datum/faction/clockwork/F = make_faction()
	var/datum/objective_holder/OH = F.objective_holder
	var/datum/stat/faction/SD = F.stat_datum
#ifdef CLOCKWORK_W16_BODIES
	TEST_ASSERT(F.has_event(/event/clockwork_structure_changed, F, "clockwork_claim_structure_changed"), "New did not set up claim tracking")
#endif
	F.process()
	TEST_ASSERT(!QDELETED(F), "process destroyed the faction")
	factions_with_hud_icons -= F
	qdel(F)
	TEST_ASSERT(QDELETED(OH), "Destroy did not clean up objectives")
	TEST_ASSERT(QDELETED(SD), "Destroy did not clean up stats")
#ifdef CLOCKWORK_W16_BODIES
	TEST_ASSERT(!F.has_event(/event/clockwork_structure_changed, F, "clockwork_claim_structure_changed"), "Destroy did not shut down claim tracking")
#endif

/datum/unit_test/clockwork/servant_strike_unarmed/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/clockwork_strike_test/servant = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(servant)
	var/mob/living/carbon/human/clockwork_strike_test/attacker = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(attacker)
	var/mob/living/carbon/human/clockwork_strike_test/target = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(target)
	TEST_ASSERT(F.add_servant(servant, "unit test"), "Could not convert the punch-test servant")
	servant.unarmed_attack_mob(target)
	TEST_ASSERT_EQUAL(target.strike_calls, 0, "A servant attacker recorded a strike on its target")
	TEST_ASSERT_EQUAL(servant.strike_calls, 0, "A servant attacker recorded a strike on itself")
	attacker.unarmed_attack_mob(servant)
	TEST_ASSERT_EQUAL(servant.strike_calls, 1, "A punch did not record exactly one strike on the servant")
	TEST_ASSERT_EQUAL(servant.last_striker, attacker, "The punch recorded the wrong attacker")
	var/mob/living/carbon/human/clockwork_strike_test/zero_damage/zero = allocate(/mob/living/carbon/human/clockwork_strike_test/zero_damage)
	give_mind(zero)
	TEST_ASSERT(F.add_servant(zero, "unit test"), "Could not convert the zero-damage-test servant")
	attacker.unarmed_attack_mob(zero)
	TEST_ASSERT_EQUAL(zero.strike_calls, 1, "A 0-damage punch did not record exactly one strike")
	TEST_ASSERT_EQUAL(zero.last_striker, attacker, "The 0-damage punch recorded the wrong attacker")
	var/mob/living/carbon/human/clockwork_strike_test/armoured/armoured = allocate(/mob/living/carbon/human/clockwork_strike_test/armoured)
	give_mind(armoured)
	TEST_ASSERT(F.add_servant(armoured, "unit test"), "Could not convert the armoured-test servant")
	attacker.unarmed_attack_mob(armoured)
	TEST_ASSERT_EQUAL(armoured.strike_calls, 1, "A fully armour-blocked punch did not record exactly one strike")
	TEST_ASSERT_EQUAL(armoured.last_striker, attacker, "The armour-blocked punch recorded the wrong attacker")

/datum/unit_test/clockwork/servant_strike_projectile/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/clockwork_strike_test/H = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(H)
	var/mob/living/carbon/human/clockwork_strike_test/attacker = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(attacker)
	TEST_ASSERT(F.add_servant(H, "unit test"), "Could not convert the gun-test servant")
	var/obj/item/projectile/bullet/P = allocate(/obj/item/projectile/bullet)
	prepare_projectile_hit(P, attacker, H)
	P.to_bump(H)
	TEST_ASSERT_EQUAL(H.strike_calls, 1, "A normal bullet did not record exactly one strike on the human servant")
	TEST_ASSERT_EQUAL(H.last_striker, attacker, "The normal bullet recorded the wrong attacker")

	var/mob/living/silicon/robot/clockwork_strike_test/R = allocate(/mob/living/silicon/robot/clockwork_strike_test)
	give_mind(R, "Cyborg")
	TEST_ASSERT(F.add_servant(R, "unit test"), "Could not convert the silicon-test servant")
	var/obj/item/projectile/bullet/P2 = allocate(/obj/item/projectile/bullet)
	prepare_projectile_hit(P2, attacker, R)
	P2.to_bump(R)
	TEST_ASSERT_EQUAL(R.strike_calls, 1, "A fully blocked gun hit on a silicon servant did not record exactly one strike")
	TEST_ASSERT_EQUAL(R.last_striker, attacker, "The blocked gun hit recorded the wrong attacker")

/datum/unit_test/clockwork/servant_strike_projectile_override/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/clockwork_strike_test/H = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(H)
	var/mob/living/carbon/human/clockwork_strike_test/attacker = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(attacker)
	TEST_ASSERT(F.add_servant(H, "unit test"), "Could not convert the temperature-test servant")
	var/obj/item/projectile/temp/P = allocate(/obj/item/projectile/temp)
	prepare_projectile_hit(P, attacker, H)
	P.to_bump(H)
	TEST_ASSERT_EQUAL(H.strike_calls, 1, "A temperature projectile hit did not record exactly one strike")
	TEST_ASSERT_EQUAL(H.last_striker, attacker, "The temperature projectile recorded the wrong attacker")

/datum/unit_test/clockwork/servant_strike_projectile_ricochet/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/clockwork_strike_test/H = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(H)
	var/mob/living/carbon/human/clockwork_strike_test/attacker = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(attacker)
	TEST_ASSERT(F.add_servant(H, "unit test"), "Could not convert the ricochet-test servant")
	var/obj/item/projectile/ricochet/P = allocate(/obj/item/projectile/ricochet)
	prepare_projectile_hit(P, attacker, H)
	P.to_bump(H)
	TEST_ASSERT_EQUAL(H.strike_calls, 1, "A ricochet hit did not record exactly one strike")
	TEST_ASSERT_EQUAL(H.last_striker, attacker, "The ricochet hit recorded the wrong attacker")

/datum/unit_test/clockwork/servant_strike_vehicle/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/clockwork_strike_test/H = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(H)
	var/mob/living/carbon/human/clockwork_strike_test/attacker = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(attacker)
	TEST_ASSERT(F.add_servant(H, "unit test"), "Could not convert the vehicle-test servant")
	var/obj/structure/bed/chair/vehicle/V = allocate(/obj/structure/bed/chair/vehicle)
	V.occupant = H
	var/obj/item/projectile/bullet/P = allocate(/obj/item/projectile/bullet)
	prepare_projectile_hit(P, attacker, V)
	var/attempts = 0
	while(!H.strike_calls && attempts < 100)
		attempts++
		V.bullet_act(P)
	TEST_ASSERT_EQUAL(H.strike_calls, 1, "A bullet hitting a servant inside a vehicle did not record exactly one strike")
	TEST_ASSERT_EQUAL(H.last_striker, attacker, "The vehicle hit recorded the wrong attacker")

/datum/unit_test/clockwork/servant_strike_attackby/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/clockwork_strike_test/H = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(H)
	var/mob/living/silicon/robot/clockwork_strike_test/R = allocate(/mob/living/silicon/robot/clockwork_strike_test)
	give_mind(R, "Cyborg")
	var/mob/living/simple_animal/hostile/clockwork/clockwork_strike_test/C = allocate(/mob/living/simple_animal/hostile/clockwork/clockwork_strike_test)
	give_mind(C)
	var/mob/living/carbon/human/clockwork_strike_test/attacker = allocate(/mob/living/carbon/human/clockwork_strike_test)
	give_mind(attacker)
	var/obj/item/weapon/hatchet/I = allocate(/obj/item/weapon/hatchet)
	TEST_ASSERT(F.add_servant(H, "unit test"), "Could not convert the carbon item-test servant")
	TEST_ASSERT(F.add_servant(R, "unit test"), "Could not convert the cyborg item-test servant")
	TEST_ASSERT(F.add_servant(C, "unit test"), "Could not convert the construct item-test servant")
	H.lying = TRUE
	H.attackby(I, attacker, 0, null, "chest")
	TEST_ASSERT_EQUAL(H.strike_calls, 1, "A melee item hit on a carbon servant was counted zero or twice")
	R.attackby(I, attacker)
	TEST_ASSERT_EQUAL(R.strike_calls, 1, "An item hit on a cyborg servant was counted zero or twice")
	C.attackby(I, attacker)
	TEST_ASSERT_EQUAL(C.strike_calls, 1, "An item hit on a construct servant was counted zero or twice")

/datum/unit_test/clockwork/servant_attacked_event/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/H = make_human()
	var/mob/living/carbon/human/attacker = make_human()
	var/obj/item/I = allocate(/obj/item)
	TEST_ASSERT(F.add_servant(H, "unit test"), "Could not convert the test servant")
	var/datum/role/clockwork/servant/R = isclockworkservant(H)
	var/proc_name = nameof(R::on_attacked_by())
	TEST_ASSERT(H.has_event(/event/attacked_by, R, proc_name), "The servant's mob did not register the strike handler")
	TEST_ASSERT_EQUAL(H.registered_events?[/event/attacked_by]?.len, 1, "The servant registered more than one strike handler")
	R.OnPostSetup()
	TEST_ASSERT_EQUAL(H.registered_events?[/event/attacked_by]?.len, 1, "Re-running setup duplicated the strike handler")
	INVOKE_EVENT(H, /event/attacked_by, "attacked" = H, "attacker" = attacker, "item" = I)
#ifdef CLOCKWORK_W8_BODIES
	TEST_ASSERT_EQUAL(attacker.clockwork_servant_strikes, 1, "An attack on a servant did not record a strike")
#endif
	var/datum/mind/servant_mind = H.mind
	var/mob/living/carbon/human/new_body = make_human()
	TEST_ASSERT(servant_mind.has_event(/event/after_mind_transfer, R, nameof(R::on_after_mind_transfer())), "The servant did not register on the mind's transfer event")
	H.mind = null
	servant_mind.current = null
	servant_mind.transfer_to_without_current(new_body)
	TEST_ASSERT(!H.has_event(/event/attacked_by, R, proc_name), "Mind transfer left the strike handler on the old body")
	TEST_ASSERT(new_body.has_event(/event/attacked_by, R, proc_name), "Mind transfer did not move the strike handler to the new body")
	TEST_ASSERT_EQUAL(new_body.registered_events?[/event/attacked_by]?.len, 1, "Mind transfer duplicated the strike handler")
	INVOKE_EVENT(new_body, /event/attacked_by, "attacked" = new_body, "attacker" = H, "item" = I)
#ifdef CLOCKWORK_W8_BODIES
	TEST_ASSERT_EQUAL(H.clockwork_servant_strikes, 1, "An attack on the new servant body did not record a strike")
#endif
	F.remove_servant(servant_mind, "unit test")
	TEST_ASSERT_EQUAL(new_body.registered_events?[/event/attacked_by], null, "Removing the servant role left its strike handler")
	TEST_ASSERT(!servant_mind.has_event(/event/after_mind_transfer, R, nameof(R::on_after_mind_transfer())), "Removing the servant role left its transfer handler on the mind")
	INVOKE_EVENT(new_body, /event/attacked_by, "attacked" = new_body, "attacker" = H, "item" = I)
#ifdef CLOCKWORK_W8_BODIES
	TEST_ASSERT_EQUAL(H.clockwork_servant_strikes, 1, "A removed servant still recorded a strike")
#endif

/datum/unit_test/clockwork/dynamic_pending_delayed/start()
	var/datum/gamemode/dynamic/D = new /datum/gamemode/dynamic
	var/datum/gamemode/old_mode = ticker.mode
	ticker.mode = D
	D.no_stacking = TRUE
	var/datum/dynamic_ruleset/roundstart/delayed/DC = new
	DC.exclusion_group = CLOCK_CULT_EXCLUSION_GROUP
	D.pending_delayed_rules += DC
	var/datum/dynamic_ruleset/roundstart/bloodcult/BC = new
	TEST_ASSERT_NOTNULL(D.excluded_by(BC, D.executed_rules), "A pending delayed clockwork rule did not exclude its group")
	TEST_ASSERT_EQUAL(D.executed_rules.len, 0, "A pending delayed rule was put into executed_rules")
	var/datum/dynamic_ruleset/roundstart/clockwork/HL = new
	var/datum/dynamic_ruleset/roundstart/delayed/revs/DR = new
	D.pending_delayed_rules += DR
	TEST_ASSERT_NULL(D.picking_roundstart_rule(list(HL), list()), "A pending delayed highlander did not block another highlander")
	D.pending_delayed_rules -= DR
	DR.delay = 0
	D.pick_delay(DR)
	TEST_ASSERT(DR in D.pending_delayed_rules, "pick_delay did not queue the delayed revs")
	TEST_ASSERT(!(DR in D.executed_rules), "pick_delay put the delayed revs into executed_rules before execution")
	TEST_ASSERT_EQUAL(D.executed_rules.len, 0, "executed_rules changed before the delayed revs executed")
	sleep(2)
	TEST_ASSERT(DR in D.executed_rules, "The delayed revs did not enter executed_rules on a successful execute")
	TEST_ASSERT(!(DR in D.pending_delayed_rules), "The completed delayed revs stayed pending")
	TEST_ASSERT_EQUAL(D.executed_rules.len, 1, "The delayed revs added extra executed rules")
	var/datum/faction/revolution/RF = find_active_faction_by_type(/datum/faction/revolution)
	if(RF)
		RF.Dismantle()
	ticker.mode = old_mode

/datum/unit_test/clockwork/escape_objective/start()
	var/datum/faction/clockwork/F = make_faction()
	var/list/servants = add_servants(F, 2)
	var/datum/objective/clockwork_escape/E = new
	F.objective_holder.AddObjective(E, null, F)
	TEST_ASSERT_EQUAL(E.enlightened_needed, CLOCK_ESCAPE_MIN, "Escape needed count wrong for 2 servants")

	var/datum/shuttle/escape/clockwork_unit_test/fake = new
	shuttles += fake
	var/old_location = emergency_shuttle.location
	var/old_shuttle = emergency_shuttle.shuttle
	emergency_shuttle.location = map.zCentcomm
	emergency_shuttle.shuttle = fake
	var/turf/base_turf = get_test_turf(4, 4)
	fake.target = get_area(base_turf)

	var/mob/living/carbon/human/H1 = servants[1]
	var/mob/living/carbon/human/H2 = servants[2]
	H1.forceMove(base_turf)
	H2.forceMove(base_turf)
	TEST_ASSERT(H1.escaped_free(), "A living servant on the shuttle is not free")
	TEST_ASSERT_EQUAL(E.count_escaped(), 2, "Escaped servant count wrong")
	TEST_ASSERT(E.IsFulfilled(), "Escape objective did not succeed")

	var/turf/spaced_turf = get_test_turf(8, 8)
	spaced_turf = spaced_turf.ChangeTurf(/turf/space)
	spaced_turf.set_area(new /area)
	spaced_turf.can_border_transition = FALSE
	H2.forceMove(spaced_turf)
	TEST_ASSERT(!H2.escaped_free(), "A servant in space escaped")
	TEST_ASSERT_EQUAL(E.count_escaped(), 1, "Escape count did not drop to one")
	TEST_ASSERT(!E.IsFulfilled(), "Escape objective fulfilled with a partial crew")
	TEST_ASSERT(findtext(F.GetScoreboard(), "Partial"), "Escape objective scoreboard did not show a partial grade")

	H1.forceMove(spaced_turf)
	TEST_ASSERT_EQUAL(E.count_escaped(), 0, "Escape count did not drop to zero")
	TEST_ASSERT(findtext(F.GetScoreboard(), "Fail"), "Escape objective scoreboard did not show a failure")

	H1.forceMove(base_turf)
	H2.forceMove(base_turf)
	var/datum/role/clockwork/servant/R1 = isclockworkservant(H1)
	R1.ascended = TRUE
	TEST_ASSERT_EQUAL(E.count_escaped(), 1, "An ascended servant counted as escaped")
	TEST_ASSERT(!E.IsFulfilled(), "An ascended servant fulfilled escape before descending")
	R1.ascended = FALSE
	TEST_ASSERT(E.IsFulfilled(), "A descended servant on the shuttle did not fulfill escape")

	H1.handcuffed = allocate(/obj/item/weapon/handcuffs, H1)
	var/turf/brig = get_test_turf(0, 0)
	brig = brig.ChangeTurf(/turf/simulated/floor/shuttle/brig)
	H1.forceMove(brig)
	TEST_ASSERT(!H1.escaped_free(), "A restrained servant in the shuttle brig escaped")
	H1.handcuffed = null
	TEST_ASSERT(H1.escaped_free(), "A free servant in the shuttle brig did not escape")

	emergency_shuttle.location = old_location
	emergency_shuttle.shuttle = old_shuttle
	shuttles -= fake

/datum/unit_test/clockwork/harvest_objective/start()
	var/datum/faction/clockwork/F = make_faction()
	var/datum/objective/target/clockwork_harvest/HO = new
	HO.faction = F
	var/mob/living/carbon/human/H1 = make_human()
	var/mob/living/carbon/human/H2 = make_human()
	HO.targets += H1.mind
	HO.targets += H2.mind
	H1.mind.clockwork_harvested = TRUE
	var/mob/living/simple_animal/hostile/clockwork/construct = allocate(/mob/living/simple_animal/hostile/clockwork)
	H1.mind.current = construct
	construct.mind = H1.mind
	H1.mind = null
	TEST_ASSERT(is_held_by_ratvar(construct.mind), "A mind in a clockwork construct is not held by Ratvar")
	TEST_ASSERT_EQUAL(HO.count_harvested(), 1, "Construct-held target was not counted")
	TEST_ASSERT(!HO.IsFulfilled(), "One of two targets fulfilled harvest")

	H2.mind.clockwork_harvested = TRUE
	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = allocate(/obj/item/device/mmi/posibrain/soul_vessel)
	var/mob/living/carbon/brain/brainmob = allocate(/mob/living/carbon/brain)
	brainmob.forceMove(vessel)
	brainmob.mind = H2.mind
	H2.mind.current = brainmob
	H2.mind = null
	TEST_ASSERT(is_held_by_ratvar(brainmob.mind), "A mind in a soul vessel is not held by Ratvar")
	TEST_ASSERT_EQUAL(HO.count_harvested(), 2, "Vessel-held target was not counted")
	TEST_ASSERT(HO.IsFulfilled(), "Both targets harvested did not fulfill harvest")

/datum/unit_test/clockwork/harvest_targets/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/servant = make_human()
	TEST_ASSERT(F.add_servant(servant, "unit test"), "Could not make the servant target")
	var/mob/living/carbon/human/chaplain = make_human("Chaplain")
	var/mob/living/carbon/human/crew_a = make_human("Engineer")
	var/mob/living/carbon/human/crew_b = make_human("Scientist")
	var/list/old_minds = ticker.minds
	var/old_centcomm = map.zCentcomm
	map.zCentcomm = map.zMainStation + 1
	ticker.minds = list()
	ticker.minds += servant.mind
	ticker.minds += chaplain.mind
	ticker.minds += crew_a.mind
	ticker.minds += crew_b.mind
	var/datum/objective/target/clockwork_harvest/HO = new
	var/attached = F.objective_holder.AddObjective(HO, null, F)
	ticker.minds = old_minds
	map.zCentcomm = old_centcomm
	TEST_ASSERT(!attached, "Clientless crew were attached as harvest targets")
	TEST_ASSERT_EQUAL(HO.targets.len, 0, "Clientless crew were picked as harvest targets")

/datum/unit_test/clockwork/scoreboard_and_claims/start()
	var/datum/faction/clockwork/F = make_faction()
	F.ratvar_awoken = TRUE
	TEST_ASSERT(findtext(F.GetScoreboard(), "Ratvar has awoken"), "The awoken headline is missing")
	F.ratvar_awoken = FALSE
	F.stage = FACTION_DEFEATED
	TEST_ASSERT(findtext(F.GetScoreboard(), "destroyed"), "The destroyed Ark headline is missing")
	F.stage = FACTION_DORMANT
	var/area/test_area = get_area(get_test_centre())
	F.on_clockwork_area_claimed(test_area, TRUE)
	TEST_ASSERT_EQUAL(F.claimed_areas.len, 1, "A claimed area was not recorded")
	TEST_ASSERT(findtext(F.GetScoreboard(), "Claimed areas: 1"), "Claimed areas are missing from the scoreboard")
	F.on_clockwork_area_claimed(test_area, FALSE)
	TEST_ASSERT_EQUAL(F.claimed_areas.len, 0, "An unclaimed area was not removed")

/datum/unit_test/clockwork/cogspider_not_servant/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/silicon/robot/mommi/cogspider/clockwork_unit_test/spider = allocate(/mob/living/silicon/robot/mommi/cogspider/clockwork_unit_test)
	give_mind(spider, "Mobile MMI")
	F.register_construct(spider)
	TEST_ASSERT_NULL(F.can_add_servant(spider, "unit test"), "A clockwork cogspider was refused conversion")
	TEST_ASSERT(F.add_servant(spider, "unit test"), "add_servant refused a clockwork cogspider")
	var/datum/role/clockwork/servant/R = isclockworkservant(spider)
	TEST_ASSERT_NOTNULL(R, "The clockwork cogspider did not get the servant role")
	TEST_ASSERT(istype(spider.laws, /datum/ai_laws/ratvar), "The clockwork cogspider did not get the ratvar laws")
	TEST_ASSERT_EQUAL(F.count_servants(), 0, "A clockwork cogspider counted as a servant")
	TEST_ASSERT(F.add_servant(spider, "unit test"), "A second add_servant for the cogspider failed")
	TEST_ASSERT_EQUAL(isclockworkservant(spider), R, "A second add_servant duplicated the cogspider role")
	TEST_ASSERT_EQUAL(F.members.len, 1, "A second add_servant duplicated the cogspider member")
	var/mob/living/silicon/robot/mommi/cogspider/clockwork_unit_test/spider2 = allocate(/mob/living/silicon/robot/mommi/cogspider/clockwork_unit_test)
	give_mind(spider2, "Mobile MMI")
	TEST_ASSERT_NOTNULL(F.can_add_servant(spider2, "unit test"), "A second clockwork cogspider exceeded the construct cap")
	var/mob/living/carbon/human/H = make_human()
	TEST_ASSERT(F.add_servant(H, "unit test"), "A cogspider blocked the first servant slot")
	TEST_ASSERT_EQUAL(F.count_servants(), 1, "The cogspider counted toward the servant cap")

/datum/unit_test/clockwork/mommi_ratvar_law/start()
	TEST_ASSERT_EQUAL(mommi_laws["Ratvar"], /datum/ai_laws/ratvar, "The Ratvar MoMMI module has no lawset entry")
	var/law_path = mommi_laws["Ratvar"]
	var/datum/ai_laws/L = new law_path()
	TEST_ASSERT(istype(L, /datum/ai_laws/ratvar), "The Ratvar MoMMI lawset entry is not the Ratvar lawset")

/datum/unit_test/clockwork/event_source_flag/start()
	var/datum/faction/clockwork/F = make_faction()
	var/datum/clockwork_event_probe/probe = allocate(/datum/clockwork_event_probe)
	F.register_event(/event/clockwork_servant_added, probe, nameof(probe::on_added()))
	var/mob/living/carbon/human/converted = make_human()
	F.add_servant(converted, "Sigil of Submission")
	var/mob/living/carbon/human/admin = make_human()
	F.add_servant(admin, CLOCK_SERVANT_SOURCE_ADMIN)
	var/mob/living/carbon/human/founder = make_human()
	F.add_servant(founder, CLOCK_SERVANT_SOURCE_ROUNDSTART)
	TEST_ASSERT_EQUAL(probe.sources.len, 3, "The servant-added event did not fire for each source")
	TEST_ASSERT_EQUAL(probe.sources[1], CLOCK_SERVANT_SOURCE_CONVERTED, "A conversion did not report the converted source flag")
	TEST_ASSERT_EQUAL(probe.sources[2], CLOCK_SERVANT_SOURCE_ADMIN, "An admin servant did not report the admin source flag")
	TEST_ASSERT_EQUAL(probe.sources[3], CLOCK_SERVANT_SOURCE_ROUNDSTART, "A roundstart servant did not report the roundstart source flag")

/datum/unit_test/clockwork/hierophant_ascended/start()
	var/datum/faction/clockwork/F = make_faction()
	var/mob/living/carbon/human/ascended_holder = make_human()
	var/mob/living/carbon/human/listener = make_human()
	TEST_ASSERT(F.add_servant(ascended_holder, "unit test"), "Could not add the ascending servant")
	TEST_ASSERT(F.add_servant(listener, "unit test"), "Could not add the listener servant")
	var/datum/role/clockwork/servant/R = isclockworkservant(ascended_holder)
	var/mob/camera/eminence/E = allocate(/mob/camera/eminence)
	var/datum/mind/M = ascended_holder.mind
	ascended_holder.mind = null
	E.mind = M
	M.current = E
	R.ascended = TRUE
	var/list/delivered = F.hierophant_send(listener, "relay test")
	TEST_ASSERT(E in delivered, "The ascended servant's Eminence did not receive the Hierophant message")
	TEST_ASSERT(!(ascended_holder in delivered), "The ascended servant's sealed body received the Hierophant message")
	TEST_ASSERT(listener in delivered, "A held slab did not receive the Hierophant message")

/datum/unit_test/clockwork/check_win_and_ark_z/start()
	var/datum/faction/clockwork/F = make_faction()
	TEST_ASSERT_EQUAL(F.check_win(), FALSE, "A fresh faction reported victory")
	clockwork_ratvar_round_end_ready = TRUE
	TEST_ASSERT_EQUAL(F.check_win(), TRUE, "check_win did not see the round-end flag")
	clockwork_ratvar_round_end_ready = FALSE
	F.on_clockwork_ark_state(CLOCK_ARK_STATE_CHARGING, 5)
	TEST_ASSERT_EQUAL(F.ark_state, CLOCK_ARK_STATE_CHARGING, "The Ark state was not stored")
	TEST_ASSERT_EQUAL(F.ark_z, 5, "The Ark z-level was not stored")

/datum/unit_test/clockwork/preference_default_no/start()
	TEST_ASSERT(special_roles[CLOCKWORK_SERVANT], "The clockwork servant role is missing from special_roles")
	TEST_ASSERT(antag_roles[CLOCKWORK_SERVANT], "The clockwork servant role is missing from antag_roles")
	var/datum/preferences/prefs = allocate(/datum/preferences)
	TEST_ASSERT_EQUAL(get_role_desire_str(prefs.roles[CLOCKWORK_SERVANT]), "No", "The clockwork servant preference does not default to No")

/datum/unit_test/clockwork/cult_exclusion/start()
	var/datum/gamemode/dynamic/D = new /datum/gamemode/dynamic
	var/datum/gamemode/old_mode = ticker.mode
	ticker.mode = D
	D.no_stacking = TRUE
	D.threat = 100
	D.threat_level = 100
	var/datum/dynamic_ruleset/roundstart/bloodcult/BC = new
	var/datum/dynamic_ruleset/roundstart/clockwork/CW = new
	TEST_ASSERT_EQUAL(BC.exclusion_group, CW.exclusion_group, "The cult rulesets do not share an exclusion group")

	var/list/drafted = list()
	drafted[BC] = 100
	drafted[CW] = 100
	var/list/candidate_rules = list()
	var/datum/dynamic_ruleset/first = D.picking_roundstart_rule(drafted, candidate_rules)
	TEST_ASSERT_NOTNULL(first, "No cult ruleset was drafted")
	candidate_rules += first
	drafted -= first
	var/datum/dynamic_ruleset/second = D.picking_roundstart_rule(drafted, candidate_rules)
	TEST_ASSERT_NULL(second, "Both cult rulesets were drafted together")

	var/datum/gamemode/dynamic/FD = new /datum/gamemode/dynamic
	ticker.mode = FD
	FD.threat = 100
	FD.threat_level = 100
	var/datum/dynamic_ruleset/roundstart/bloodcult/FBC = new
	var/datum/dynamic_ruleset/roundstart/clockwork/FCW = new
	FD.roundstart_rules += FCW
	FD.executed_rules += FBC
	var/datum/forced_ruleset/forced = new
	forced.name = FCW.name
	var/list/old_forced = forced_roundstart_ruleset
	forced_roundstart_ruleset = list()
	forced_roundstart_ruleset += forced
	FD.rigged_roundstart()
	forced_roundstart_ruleset = old_forced
	TEST_ASSERT(!(FCW in FD.executed_rules), "A forced clockwork ruleset ran alongside the blood cult")
	TEST_ASSERT(FBC in FD.executed_rules, "The pre-existing blood cult ruleset vanished")

	var/datum/gamemode/dynamic/MD = new /datum/gamemode/dynamic
	ticker.mode = MD
	var/datum/dynamic_ruleset/roundstart/clockwork/MCW = new
	MD.executed_rules += MCW
	var/datum/dynamic_ruleset/roundstart/bloodcult/MBC = new
	MD.roundstart_rules += MBC
	TEST_ASSERT_NOTNULL(MD.excluded_by(MBC, MD.executed_rules), "The madness exclusion check missed the conflicting ruleset")
	ticker.mode = old_mode
