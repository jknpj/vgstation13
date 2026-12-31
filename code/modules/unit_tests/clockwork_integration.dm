// Cross-stream integration tests for the Clockwork Cult.
// Each test builds its own faction and restores the global state it touches.

/area/clockwork_w14_claim
	name = "Clockwork W14 Claim Area"

/datum/faction/clockwork/w14_offer_faction
	var/next_answer = null

/datum/faction/clockwork/w14_offer_faction/prompt_servitude(mob/living/M, source)
	if(isnull(next_answer))
		return ..()
	return next_answer

/datum/unit_test/clockwork_w14
	abstract_type = /datum/unit_test/clockwork_w14
	var/list/w14_factions = list()
	var/list/w14_turf_restores = list()
	var/list/w14_areas = list()
	var/w14_serial = 0
	var/w14_old_zcentcomm = null

/datum/unit_test/clockwork_w14/proc/w14_allow_station_z()
	if(isnull(w14_old_zcentcomm))
		w14_old_zcentcomm = map.zCentcomm
		map.zCentcomm = 0

/datum/unit_test/clockwork_w14/proc/w14_sanitize()
	if(ticker && ticker.mode)
		for(var/datum/faction/clockwork/stale in ticker.mode.factions.Copy())
			ticker.mode.factions -= stale
			factions_with_hud_icons -= stale
			if(!QDELETED(stale))
				qdel(stale)
	w14_cleanup()

/datum/unit_test/clockwork_w14/proc/w14_make_mind(mob/M, job = "Assistant")
	var/datum/mind/Mind = new /datum/mind("w14_[++w14_serial]")
	Mind.current = M
	M.mind = Mind
	Mind.assigned_role = job
	Mind.name = M.name
	return Mind

/datum/unit_test/clockwork_w14/proc/w14_make_human(turf/T, job = "Assistant")
	if(!T)
		T = get_test_centre()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	w14_make_mind(H, job)
	H.real_name = H.name
	return H

/datum/unit_test/clockwork_w14/proc/w14_make_faction(datum/faction/clockwork/subtype = /datum/faction/clockwork)
	var/datum/faction/clockwork/F = allocate(subtype)
	factions_with_hud_icons -= F
	if(!ticker.mode)
		ticker.mode = new /datum/gamemode
	ticker.mode.factions += F
	w14_factions += F
	F.cap_value = CLOCK_CAP_MIN
	return F

/datum/unit_test/clockwork_w14/proc/w14_make_servant(datum/faction/clockwork/F, turf/T, job = "Assistant")
	var/mob/living/carbon/human/H = w14_make_human(T, job)
	if(!F.add_servant(H, "W14"))
		return null
	return H

/datum/unit_test/clockwork_w14/proc/w14_claim_area(count = 5)
	var/area/clockwork_w14_claim/A = new /area/clockwork_w14_claim()
	w14_areas += A
	areas |= A
	for(var/slot = 0 to count - 1)
		var/turf/T = get_test_turf(slot % 9, floor(slot / 9))
		w14_turf_restores += list(slot % 9, floor(slot / 9), get_area(T))
		T.set_area(A)
	return A

/datum/unit_test/clockwork_w14/proc/w14_turf_for_slot(area/A, slot)
	var/turf/T = get_test_turf(slot % 9, floor(slot / 9))
	if(get_area(T) != A)
		T.set_area(A)
	return T

/datum/unit_test/clockwork_w14/proc/w14_brass_turf(area/A, slot)
	var/turf/T = w14_turf_for_slot(A, slot)
	T.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	T = get_test_turf(slot % 9, floor(slot / 9))
	if(get_area(T) != A)
		T.set_area(A)
	return T

/datum/unit_test/clockwork_w14/proc/w14_make_apc(area/A, slot)
	var/turf/T = w14_turf_for_slot(A, slot)
	var/obj/machinery/power/apc/APC = allocate(/obj/machinery/power/apc, T)
	if(!APC.cell)
		APC.cell = allocate(/obj/item/weapon/cell, T)
	APC.cell.charge = 1000
	APC.operating = TRUE
	APC.equipment = 3
	APC.lighting = 3
	APC.environ = 3
	A.areaapc = APC
	APC.update()
	return APC

/datum/unit_test/clockwork_w14/proc/w14_place_claimer(area/A, slot)
	var/turf/T = w14_turf_for_slot(A, slot)
	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, T)
	return obelisk

/datum/unit_test/clockwork_w14/Destroy()
	w14_cleanup()
	return ..()

/datum/unit_test/clockwork_w14/proc/w14_cleanup()
	if(ticker && ticker.mode)
		for(var/datum/faction/f in w14_factions)
			ticker.mode.factions -= f
	for(var/datum/faction/f in w14_factions)
		factions_with_hud_icons -= f
	w14_factions.Cut()

	var/mob/camera/eminence/E = clockwork_eminence
	if(E && !QDELETED(E))
		if(E.body && E.spire && !QDELETED(E.spire))
			E.spire.release_body(TRUE)
		else if(!E.body)
			E.end_ghost_eminence("unit test cleanup")
		else
			qdel(E)
	if(clockwork_eminence && !QDELETED(clockwork_eminence))
		qdel(clockwork_eminence)
	clockwork_eminence = null
	for(var/turf/simulated/wall/W in clockwork_superheated_walls)
		if(!QDELETED(W))
			W.set_light(0)
	clockwork_superheated_walls = list()
	clockwork_eminence_round_faction = null
	clockwork_eminence_elections_used = 0

	for(var/datum/clockwork_stopped_moment/moment in clockwork_stopped_moments.Copy())
		if(!QDELETED(moment))
			moment.finish()
	clockwork_timeless_grants.Cut()

	if(clockwork_ark && !QDELETED(clockwork_ark))
		qdel(clockwork_ark)
	if(clockwork_ratvar && !QDELETED(clockwork_ratvar))
		qdel(clockwork_ratvar)
	if(clockwork_ratvar_round_end_timer)
		deltimer(clockwork_ratvar_round_end_timer)
	clockwork_ratvar_round_end_timer = null
	clockwork_ark = null
	clockwork_ratvar = null
	clockwork_ark_attempts = 0
	clockwork_ratvar_round_end_ready = FALSE
	clockwork_ark_stopped_moment_calls = 0

	clockwork_claim_shutdown()
	for(var/list/entry in w14_turf_restores)
		var/turf/T = get_test_turf(entry[1], entry[2])
		if(T && T.loc != entry[3])
			T.set_area(entry[3])
	w14_turf_restores.Cut()
	for(var/area/A in w14_areas)
		if(A.area_turfs)
			for(var/turf/T in A.area_turfs)
				T.clockwork_brass_counted = null
			A.area_turfs.Cut()
		A.clockwork_claim_initialized = FALSE
		A.clockwork_tracked = FALSE
		A.clockwork_brass_turfs = 0
		A.clockwork_total_turfs = 0
		A.clockwork_brass_fraction = 0
		A.clockwork_brass_announced_fraction = 0
		A.clockwork_claimed = FALSE
		A.clockwork_claim_disabled = null
		clockwork_claimed_areas -= A
		clockwork_tracked_areas -= A
		clockwork_growth_counts -= A
		areas -= A
	w14_areas.Cut()

	clockwork_holomap_claim_overlays = list()
	clockwork_holomap_claimed_areas = list()
	clockwork_holomap_watchers = list()
	clockwork_slab_records = list("conversions" = 0, "harvests" = 0)
	clockwork_slab_faction = null
	clockwork_holomap_building = FALSE
	clockwork_holomap_pending = FALSE
	clockwork_objectives_cache = list()
	clockwork_objectives_cache_faction = null
	clockwork_objectives_cache_tick = -1
	if(!isnull(w14_old_zcentcomm))
		map.zCentcomm = w14_old_zcentcomm
		w14_old_zcentcomm = null

/datum/unit_test/clockwork_w14/roundstart_slab_flow/start()
	w14_sanitize()
	var/datum/gamemode/old_mode = ticker.mode
	var/datum/gamemode/dynamic/D = new
	ticker.mode = D
	var/datum/dynamic_ruleset/roundstart/clockwork/CW = new
	var/turf/T = get_test_centre()
	var/mob/new_player/P = allocate(/mob/new_player, T)
	P.mind = new /datum/mind("w14_roundstart")
	P.mind.current = P
	P.mind.assigned_role = "Assistant"
	CW.assigned = list(P)
	var/datum/faction/clockwork/F = D.CreateFaction(/datum/faction/clockwork, null, 1)
	TEST_ASSERT_NOTNULL(F, "The roundstart ruleset made no faction")
	w14_factions += F
	factions_with_hud_icons -= F
	TEST_ASSERT(CW.execute(), "The roundstart ruleset failed to assign the player")
	var/datum/role/clockwork/servant/R = P.mind.GetRole(CLOCKWORK_SERVANT)
	TEST_ASSERT_NOTNULL(R, "The roundstart ruleset gave no servant role")
	var/mob/living/carbon/human/H = w14_make_human(T, "Assistant")
	P.mind.current = H
	H.mind = P.mind
	P.mind = null
	F.OnPostSetup()
	R = isclockworkservant(H)
	TEST_ASSERT_NOTNULL(R, "The roundstart servant lost the role after post-setup")
	TEST_ASSERT_NOTNULL(R.slab, "Roundstart post-setup did not give the servant a slab")
	TEST_ASSERT(H.is_holding_item(R.slab), "The roundstart servant does not hold the slab")
	var/obj/item/clockwork_slab/slab = R.slab
	TEST_ASSERT_EQUAL(slab.ui_data(H)["focus_change_ready"], TRUE, "A fresh servant should be able to pick a focus")
	TEST_ASSERT(slab.set_focus(CLOCK_VANGUARD), "The first focus pick was refused")
	TEST_ASSERT_EQUAL(slab.produce(), TRUE, "The roundstart servant's slab did not produce")
	TEST_ASSERT_EQUAL(slab.stored_components[CLOCK_VANGUARD], 1, "The slab did not store its focus component")
	TEST_ASSERT(!slab.set_focus(CLOCK_REPLICANT), "A focus change during the cooldown was allowed")
	TEST_ASSERT_EQUAL(slab.get_focus(), CLOCK_VANGUARD, "The refused focus change altered the focus")
	R.focus_change_ready_at = world.time - 1
	TEST_ASSERT(slab.set_focus(CLOCK_REPLICANT), "A focus change after the cooldown was refused")
	TEST_ASSERT_EQUAL(slab.get_focus(), CLOCK_REPLICANT, "The focus did not change after the cooldown")
	ticker.mode = old_mode
	D.factions -= F
	qdel(F)
	w14_factions -= F
	qdel(D)

/datum/unit_test/clockwork_w14/tier1_cache_gate/start()
	w14_sanitize()
	var/datum/faction/clockwork/F = w14_make_faction()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = w14_make_servant(F, T)
	TEST_ASSERT_NOTNULL(servant, "Could not make the test servant")
	var/datum/role/clockwork/servant/servant_role = isclockworkservant(servant)
	TEST_ASSERT_NOTNULL(servant_role, "The test servant has no servant role")
	var/obj/item/clockwork_slab/slab = servant_role.slab
	F.add_components(CLOCK_REPLICANT, 5)
	var/datum/clockwork_scripture/tinkerers_cache/C = get_clockwork_scripture(CLOCK_SCRIPTURE_TINKERERS_CACHE)
	C.channel_time = 0
	TEST_ASSERT(C.recite(servant, slab), "The Tinkerer's Cache recital failed")
	var/obj/structure/clockwork/cache/cache = locate(/obj/structure/clockwork/cache) in T
	TEST_ASSERT_NOTNULL(cache, "The Tinkerer's Cache recital built no cache")
	TEST_ASSERT_EQUAL(F.cache_count(), 1, "The faction did not count the cache")
	TEST_ASSERT_EQUAL(F.station_cv(), CLOCK_CV_CACHE, "Only the cache should count for CV so far")
	TEST_ASSERT(!F.tier_unlocked(CLOCK_TIER_SCRIPT), "Scripts unlocked below the CV gate")
	for(var/i in 1 to 2)
		TEST_ASSERT_NOTNULL(w14_make_servant(F, get_test_turf(6 + i, 0)), "Could not make an extra servant")
	TEST_ASSERT(!F.tier_unlocked(CLOCK_TIER_SCRIPT), "Headcount unlocked scripts without machinery")
	var/turf/door_turf = get_test_turf(1, 8)
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, door_turf)
	door.clockworkify()
	var/obj/machinery/door/airlock/clockwork/brass_door = locate() in door_turf
	TEST_ASSERT_NOTNULL(brass_door, "clockworkify() did not make a brass airlock")
	TEST_ASSERT_EQUAL(brass_door.clockwork_cv(), CLOCK_CV_AIRLOCK, "The brass airlock CV is wrong")
	TEST_ASSERT(!F.tier_unlocked(CLOCK_TIER_SCRIPT), "Scripts unlocked before reaching CLOCK_SCRIPTS_CV")
	var/turf/wall_turf = get_test_turf(7, 8)
	wall_turf.ChangeTurf(/turf/simulated/wall/mineral/clockwork)
	TEST_ASSERT_EQUAL(F.station_cv(), CLOCK_SCRIPTS_CV, "The cache and brass did not reach the script CV gate")
	TEST_ASSERT(F.tier_unlocked(CLOCK_TIER_SCRIPT), "Scripts did not unlock with one cache and CLOCK_SCRIPTS_CV")
	qdel(cache)

/datum/unit_test/clockwork_w14/conversion_offer/start()
	w14_sanitize()
	var/datum/faction/clockwork/w14_offer_faction/F = w14_make_faction(/datum/faction/clockwork/w14_offer_faction)
	var/mob/living/carbon/human/offerer = w14_make_servant(F, get_test_centre())
	TEST_ASSERT_NOTNULL(offerer, "Could not make the offerer servant")
	F.next_answer = "Accept"
	var/mob/living/carbon/human/accepted = w14_make_human(get_test_turf(2, 4))
	TEST_ASSERT(F.offer_servitude(accepted, offerer, "W14"), "An accepted offer was refused")
	var/datum/role/clockwork/servant/accepted_role = isclockworkservant(accepted)
	TEST_ASSERT_NOTNULL(accepted_role, "The accepted target did not become a servant")
	TEST_ASSERT_NOTNULL(accepted_role.slab, "The converted servant did not get a slab")
	F.next_answer = "Refuse"
	var/mob/living/carbon/human/refuser = w14_make_human(get_test_turf(3, 4))
	TEST_ASSERT(!F.offer_servitude(refuser, offerer, "W14"), "A refused offer was accepted")
	TEST_ASSERT(!isclockworkservant(refuser), "The refuser became a servant")
	TEST_ASSERT(refuser.stunned >= CLOCK_SUBMISSION_REFUSAL_BIND, "The refuser was not bound")
	F.next_answer = null
	var/mob/living/carbon/human/silent = w14_make_human(get_test_turf(4, 4))
	TEST_ASSERT(F.offer_servitude(silent, offerer, "W14"), "A consent timeout was not accepted")
	TEST_ASSERT(isclockworkservant(silent), "A consent timeout did not make a servant")

/datum/unit_test/clockwork_w14/submission_ai_living_only/start()
	w14_sanitize()
	var/datum/faction/clockwork/F = w14_make_faction()
	var/turf/T = get_test_centre()
	var/mob/living/silicon/ai/AI = allocate(/mob/living/silicon/ai, T, null, null, TRUE)
	w14_make_mind(AI, "AI")
	var/mob/living/carbon/human/caster = w14_make_servant(F, get_step(T, WEST))
	TEST_ASSERT_NOTNULL(caster, "Could not make the caster servant")
	var/datum/role/clockwork/servant/caster_role = isclockworkservant(caster)
	TEST_ASSERT_NOTNULL(caster_role, "The caster has no servant role")
	var/obj/item/clockwork_slab/slab = caster_role.slab
	F.add_components(CLOCK_GEIS, 5)
	var/datum/clockwork_scripture/sigil_of_submission/S = get_clockwork_scripture(CLOCK_SCRIPTURE_SIGIL_OF_SUBMISSION)
	S.channel_time = 0
	TEST_ASSERT(S.recite(caster, slab), "The Submission recital failed")
	var/obj/effect/clockwork_sigil/submission/sigil = locate(/obj/effect/clockwork_sigil/submission) in T
	TEST_ASSERT_NOTNULL(sigil, "The Submission sigil did not form under the AI")
	TEST_ASSERT_EQUAL(sigil.loc, T, "The Submission sigil did not form on the AI core's turf")
	allocate(/mob/living/simple_animal/hostile/clockwork/anima_fragment, get_step(T, SOUTH))
	TEST_ASSERT_NOTNULL(w14_make_servant(F, get_step(T, EAST)), "Could not make the second living servant")
	sigil.process()
	TEST_ASSERT_EQUAL(sigil.ai_progress_start, 0, "AI conversion counted machine weight or too few living servants")
	TEST_ASSERT(!isclockworkservant(AI), "The AI converted with too few living servants")
	TEST_ASSERT_NOTNULL(w14_make_servant(F, get_step(T, NORTH)), "Could not make the third living servant")
	sigil.process()
	TEST_ASSERT_NOTNULL(sigil.ai_progress_start, "AI conversion did not start with three living servants")
	sigil.ai_progress_start = world.time - CLOCK_AI_CONVERSION_TIME
	sigil.process()
	TEST_ASSERT(isclockworkservant(AI), "Submission did not convert the AI after its channel")
	TEST_ASSERT(istype(AI.laws, /datum/ai_laws/ratvar), "The converted AI did not get the Ratvar laws")
	TEST_ASSERT(F.ai_converted, "AI conversion did not flag the faction")
	qdel(sigil)

/datum/unit_test/clockwork_w14/geis_harvest_vessel_construct/start()
	w14_sanitize()
	var/datum/faction/clockwork/F = w14_make_faction()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = w14_make_servant(F, get_step(T, WEST))
	TEST_ASSERT_NOTNULL(servant, "Could not make the harvest servant")
	var/datum/role/clockwork/servant/servant_role = isclockworkservant(servant)
	var/obj/item/clockwork_slab/slab = servant_role.slab
	TEST_ASSERT_NOTNULL(slab, "The harvest servant has no slab")
	var/mob/living/carbon/human/target = w14_make_human(get_step(T, EAST), "Scientist")
	var/datum/mind/target_mind = target.mind
	TEST_ASSERT_NOTNULL(target_mind, "The harvest target has no mind")
	var/datum/objective/target/clockwork_harvest/HO = allocate(/datum/objective/target/clockwork_harvest)
	HO.targets = list(target_mind)
	HO.faction = F
	F.objective_holder.objectives += HO
	TEST_ASSERT(is_clockwork_harvest_target(target), "The harvest target was not recognized")
	var/mob/living/simple_animal/hostile/clockwork/general/sevtug/SG = allocate(/mob/living/simple_animal/hostile/clockwork/general/sevtug, T)
	TEST_ASSERT(SG.manifest(CLOCK_GENERAL_DURATION), "Sevtug could not manifest")
	TEST_ASSERT(SG.sevtug_geis(target), "Sevtug's Geis did not bind the harvest target")
	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = locate(/obj/item/device/mmi/posibrain/soul_vessel) in T
	TEST_ASSERT_NOTNULL(vessel, "The Geis harvest made no soul vessel")
	TEST_ASSERT_EQUAL(vessel.brainmob.mind, target_mind, "The target's mind was not placed in the vessel")
	TEST_ASSERT(target_mind.clockwork_harvested, "The Geis harvest did not flag the mind as harvested")
	TEST_ASSERT(is_held_by_ratvar(target_mind), "A mind in a soul vessel is not held by Ratvar")
	TEST_ASSERT_EQUAL(target.stat, DEAD, "The harvested body was left alive")
	TEST_ASSERT_EQUAL(HO.count_harvested(), 1, "The harvest objective did not count the vessel")
	SG.depart()
	TEST_ASSERT(QDELETED(SG), "Sevtug did not depart")
	F.unlocked_tiers += CLOCK_TIER_SCRIPT
	F.add_components(CLOCK_BELLIGERENT, 1)
	F.add_components(CLOCK_GEIS, 1)
	servant.put_in_hands(vessel)
	TEST_ASSERT(servant.is_holding_item(vessel), "The servant could not hold the soul vessel")
	var/datum/clockwork_scripture/construct/clockwork_beholder/B = get_clockwork_scripture(CLOCK_SCRIPTURE_CLOCKWORK_BEHOLDER)
	B.channel_time = 0
	TEST_ASSERT_NULL(B.can_recite(servant, slab), "The beholder recital refused a held soul vessel")
	TEST_ASSERT(B.invoke(servant, slab, list(servant)), "The beholder recital failed with a vessel")
	var/mob/living/simple_animal/hostile/clockwork/beholder/created = null
	for(var/mob/living/simple_animal/hostile/clockwork/beholder/M in range(2, servant))
		created = M
		break
	TEST_ASSERT_NOTNULL(created, "The beholder recital created no beholder")
	TEST_ASSERT_EQUAL(created.mind, target_mind, "The beholder did not receive the vessel mind")
	TEST_ASSERT(target_mind.clockwork_harvested, "Harvest status was lost in the construct")
	TEST_ASSERT(is_held_by_ratvar(target_mind), "A mind in a clockwork construct is not held by Ratvar")
	TEST_ASSERT(QDELETED(vessel), "The used soul vessel was not consumed")
	TEST_ASSERT(created in F.constructs, "The beholder was not registered as a construct")
	TEST_ASSERT_EQUAL(HO.count_harvested(), 1, "The harvest objective stopped counting the mind in the construct")

/datum/unit_test/clockwork_w14/general_vessel_host/start()
	w14_sanitize()
	var/datum/faction/clockwork/F = w14_make_faction()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = w14_make_servant(F, T)
	TEST_ASSERT_NOTNULL(servant, "Could not make the summoner servant")
	var/datum/role/clockwork/servant/servant_role = isclockworkservant(servant)
	TEST_ASSERT_NOTNULL(servant_role, "The summoner has no servant role")
	var/obj/item/clockwork_slab/slab = servant_role.slab
	var/mob/living/carbon/human/victim = w14_make_human(get_step(T, EAST), "Scientist")
	var/datum/mind/victim_mind = victim.mind
	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = allocate(/obj/item/device/mmi/posibrain/soul_vessel, get_turf(servant))
	victim.stat = UNCONSCIOUS
	TEST_ASSERT(vessel.extract(victim, servant), "The test vessel did not extract its host")
	TEST_ASSERT(victim_mind.clockwork_harvested, "The test host was not flagged harvested")
	servant.put_in_hands(vessel)
	TEST_ASSERT(servant.is_holding_item(vessel), "The summoner could not hold the vessel")
	TEST_ASSERT_NOTNULL(w14_make_servant(F, get_step(T, NORTH)), "Could not make a chorus servant")
	TEST_ASSERT_NOTNULL(w14_make_servant(F, get_step(T, SOUTH)), "Could not make a chorus servant")
	TEST_ASSERT_NOTNULL(w14_make_servant(F, get_step(T, WEST)), "Could not make a chorus servant")
	for(var/id in CLOCK_COMPONENT_IDS)
		F.add_components(id, 10)
	var/datum/clockwork_scripture/nezbere/S = get_clockwork_scripture(CLOCK_SCRIPTURE_NEZBERE)
	TEST_ASSERT(S.invoke(servant, slab, list(servant)), "The general invocation failed with a vessel")
	var/mob/living/simple_animal/hostile/clockwork/general/nezbere/G = null
	for(var/mob/living/simple_animal/hostile/clockwork/general/nezbere/N in range(2, T))
		G = N
		break
	TEST_ASSERT_NOTNULL(G, "The vessel-hosted general did not manifest")
	TEST_ASSERT_EQUAL(G.mind, victim_mind, "The vessel mind did not move into the general")
	TEST_ASSERT_EQUAL(G.host_vessel, vessel, "The general did not remember its vessel")
	TEST_ASSERT(G.manifested, "The vessel-hosted general did not mark itself manifested")
	G.depart()
	TEST_ASSERT_EQUAL(vessel.brainmob.mind, victim_mind, "The host mind did not return to its vessel after departing")
	TEST_ASSERT_EQUAL(victim_mind.current, vessel.brainmob, "The host mind is not in the vessel brainmob")
	TEST_ASSERT(is_held_by_ratvar(victim_mind), "The returned mind is not held by Ratvar")

/datum/unit_test/clockwork_w14/dominion_claim_ai_lockout_holomap/start()
	w14_sanitize()
	var/datum/faction/clockwork/F = w14_make_faction()
	var/area/A = w14_claim_area(5)
	var/obj/machinery/power/apc/APC = w14_make_apc(A, 4)
	w14_brass_turf(A, 1)
	w14_brass_turf(A, 2)
	w14_brass_turf(A, 3)
	var/obj/machinery/plain_machine = allocate(/obj/machinery, w14_turf_for_slot(A, 2))
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, w14_turf_for_slot(A, 3))
	TEST_ASSERT(!is_clockwork_claimed(A), "An unclaimed area started claimed")
	TEST_ASSERT_NULL(get_clockwork_claim_overlay(get_test_centre().z), "An unclaimed area should not tint the holomap")
	w14_place_claimer(A, 0)
	TEST_ASSERT(is_clockwork_claimed(A), "The area did not claim at the brass threshold with a powered obelisk")
	TEST_ASSERT(A in F.claimed_areas, "The faction did not record the claimed area")
	TEST_ASSERT(plain_machine.stat & NOAICONTROL, "A claimed area did not lock AI control of machinery")
	TEST_ASSERT_EQUAL(door.aiControlDisabled, 1, "A claimed area did not lock AI control of the airlock")
	var/mob/living/silicon/ai/plain_ai = allocate(/mob/living/silicon/ai, get_test_turf(6, 6), null, null, TRUE)
	w14_make_mind(plain_ai, "AI")
	var/mob/living/silicon/ai/servant_ai = allocate(/mob/living/silicon/ai, get_test_turf(7, 6), null, null, TRUE)
	w14_make_mind(servant_ai, "AI")
	TEST_ASSERT(F.add_servant(servant_ai, "unit test"), "The servant AI was not converted")
	TEST_ASSERT(isclockworkservant(servant_ai), "The servant AI has no servant role")
	TEST_ASSERT(!plain_ai.bypasses_clockwork_lockout(), "A non-servant AI bypassed the lockout")
	TEST_ASSERT(servant_ai.bypasses_clockwork_lockout(), "A servant AI did not bypass the lockout")
	TEST_ASSERT(!plain_machine.clockwork_lockout_exempt(plain_ai), "A non-servant AI was exempt on claimed machinery")
	TEST_ASSERT(plain_machine.clockwork_lockout_exempt(servant_ai), "A servant AI was not exempt on claimed machinery")
	TEST_ASSERT(!door.canAIControl(plain_ai), "A non-servant AI kept door control in a claimed area")
	TEST_ASSERT(door.canAIControl(servant_ai), "A servant AI lost door control in a claimed area")
	var/turf/claimed_turf = w14_turf_for_slot(A, 2)
	var/icon/overlay = get_clockwork_claim_overlay(claimed_turf.z)
	TEST_ASSERT_NOTNULL(overlay, "A claimed area did not tint the holomap")
	if(overlay)
		var/px = claimed_turf.x + (map.holomap_offset_x.len >= claimed_turf.z ? map.holomap_offset_x[claimed_turf.z] : 0)
		var/py = claimed_turf.y + (map.holomap_offset_y.len >= claimed_turf.z ? map.holomap_offset_y[claimed_turf.z] : 0)
		var/pixel = overlay.GetPixel(px, py)
		TEST_ASSERT(findtext(lowertext(pixel), "7a560a"), "A claimed area was tinted [pixel] instead of deep gold")
	APC.toggle_breaker()
	TEST_ASSERT(!is_clockwork_claimed(A), "Cutting the APC did not release the claim")
	TEST_ASSERT(!(A in F.claimed_areas), "The faction kept the released area")
	TEST_ASSERT(!(plain_machine.stat & NOAICONTROL), "Cutting the APC did not restore AI control to machinery")
	TEST_ASSERT_EQUAL(door.aiControlDisabled, 0, "Cutting the APC did not restore AI control to the airlock")
	TEST_ASSERT_NULL(get_clockwork_claim_overlay(claimed_turf.z), "Releasing the claim did not clear the holomap tint")

/datum/unit_test/clockwork_w14/dominion_apc_cut_releases/start()
	w14_sanitize()
	var/datum/faction/clockwork/F = w14_make_faction()
	var/area/A = w14_claim_area(5)
	var/obj/machinery/power/apc/APC = w14_make_apc(A, 4)
	w14_brass_turf(A, 1)
	w14_brass_turf(A, 2)
	w14_brass_turf(A, 3)
	w14_place_claimer(A, 0)
	TEST_ASSERT(is_clockwork_claimed(A), "The area did not claim before the APC cut")
	var/turf/claimed_turf = w14_turf_for_slot(A, 2)
	TEST_ASSERT_NOTNULL(get_clockwork_claim_overlay(claimed_turf.z), "The claimed area had no holomap tint")
	APC.toggle_breaker()
	TEST_ASSERT(!is_clockwork_claimed(A), "Cutting the APC did not release the claim")
	TEST_ASSERT(!(A in F.claimed_areas), "The faction kept the area after the APC cut")
	TEST_ASSERT_NULL(get_clockwork_claim_overlay(claimed_turf.z), "The holomap tint stayed after the APC cut")
	APC.toggle_breaker()
	TEST_ASSERT(is_clockwork_claimed(A), "Restoring the APC did not claim the area again")
	TEST_ASSERT_NOTNULL(get_clockwork_claim_overlay(claimed_turf.z), "The restored claim did not tint the holomap again")

/datum/unit_test/clockwork_w14/ark_placement_countdown_win/start()
	w14_sanitize()
	w14_allow_station_z()
	var/datum/faction/clockwork/F = w14_make_faction()
	F.unlocked_tiers += CLOCK_TIER_JUDGEMENT
	F.highest_tier = CLOCK_TIER_JUDGEMENT
	var/turf/T = get_test_centre()
	TEST_ASSERT_NOTNULL(clockwork_ark_location_refusal(T), "The Ark should refuse a bare station tile")
	for(var/dx in -1 to 1)
		for(var/dy in -1 to 1)
			var/turf/B = locate(T.x + dx, T.y + dy, T.z)
			B.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	TEST_ASSERT_NULL(clockwork_ark_location_refusal(T), "The Ark should accept a brass-covered station tile")
	var/mob/living/carbon/human/first = w14_make_servant(F, T)
	TEST_ASSERT_NOTNULL(first, "Could not make the first Ark servant")
	var/datum/role/clockwork/servant/first_role = isclockworkservant(first)
	TEST_ASSERT_NOTNULL(first_role, "The first Ark servant has no servant role")
	var/obj/item/clockwork_slab/slab = first_role.slab
	TEST_ASSERT_NOTNULL(w14_make_servant(F, get_test_turf(5, 4)), "Could not make the second Ark servant")
	var/obj/structure/clockwork/obelisk/O1 = allocate(/obj/structure/clockwork/obelisk, get_test_turf(3, 4))
	var/obj/structure/clockwork/obelisk/O2 = allocate(/obj/structure/clockwork/obelisk, get_test_turf(4, 3))
	TEST_ASSERT_NOTNULL(O1, "Could not place the first weight obelisk")
	TEST_ASSERT_NOTNULL(O2, "Could not place the second weight obelisk")
	for(var/id in CLOCK_COMPONENT_IDS)
		F.add_components(id, 1)
	var/datum/clockwork_scripture/ark_of_the_clockwork_justiciar/S = get_clockwork_scripture(CLOCK_SCRIPTURE_ARK_OF_THE_CLOCKWORK_JUSTICIAR)
	S.channel_time = 0
	S.invocation = null
	TEST_ASSERT(S.recite(first, slab), "The Ark recital failed with two servants and two obelisks")
	var/obj/structure/clockwork/ark/ark = get_clockwork_ark()
	TEST_ASSERT_NOTNULL(ark, "The successful Ark recital made no Ark")
	TEST_ASSERT_EQUAL(ark.state, CLOCK_ARK_STATE_CHARGING, "A new Ark should be charging")
	TEST_ASSERT_EQUAL(clockwork_ark_stopped_moment_calls, 1, "The countdown start should call Stopped Moment once")
	TEST_ASSERT_EQUAL(clockwork_stopped_moments.len, 1, "The countdown start should leave one active Stopped Moment")
	TEST_ASSERT_NOTNULL(ark.countdown_timer, "The Ark should schedule its countdown")
	ark.countdown_finished()
	TEST_ASSERT_EQUAL(ark.state, CLOCK_ARK_STATE_WAITING, "An unfed Ark should wait after the countdown")
	TEST_ASSERT_EQUAL(clockwork_ark_stopped_moment_calls, 1, "The countdown end should not call Stopped Moment again")
	for(var/id in CLOCK_COMPONENT_IDS)
		F.add_components(id, 10)
	ark.attack_hand(first)
	TEST_ASSERT(ark.fed, "The servant did not feed the Ark")
	TEST_ASSERT_EQUAL(ark.state, CLOCK_ARK_STATE_COMPLETE, "Feeding a waiting Ark should complete it")
	TEST_ASSERT_EQUAL(clockwork_ark_stopped_moment_calls, 1, "Later Ark steps should not call Stopped Moment again")
	TEST_ASSERT(F.ratvar_awoken, "Completing the Ark did not mark Ratvar awoken")
	TEST_ASSERT_EQUAL(F.stage, FACTION_VICTORY, "Completing the Ark did not mark the faction victorious")
	TEST_ASSERT_NOTNULL(clockwork_ratvar, "Completing the Ark did not bring Ratvar")
	TEST_ASSERT(istype(clockwork_ratvar, /obj/structure/clockwork/ratvar), "Ratvar has the wrong type")
	TEST_ASSERT_NOTNULL(clockwork_ratvar_round_end_timer, "Completing the Ark did not schedule the round end")
	TEST_ASSERT_EQUAL(F.check_win(), FALSE, "check_win was true before the round-end delay")
	deltimer(clockwork_ratvar_round_end_timer)
	clockwork_ratvar_round_end_timer = null
	clockwork_round_end_manager.finish()
	TEST_ASSERT(clockwork_ratvar_round_end_ready, "The round-end callback did not arm the flag")
	TEST_ASSERT_EQUAL(F.check_win(), TRUE, "check_win did not report victory after the round-end delay")

/datum/unit_test/clockwork_w14/ark_destroyed_defeat/start()
	w14_sanitize()
	var/datum/faction/clockwork/F = w14_make_faction()
	var/turf/T = get_test_centre()
	var/obj/structure/clockwork/ark/ark = allocate(/obj/structure/clockwork/ark, T)
	TEST_ASSERT_EQUAL(get_clockwork_ark(), ark, "The Ark was not registered")
	var/holomap_key = CLOCK_HOLOMAP_MARKER_ARK + "_\ref[ark]"
	TEST_ASSERT_NOTNULL(holomap_markers[holomap_key], "The Ark had no holomap marker")
	TEST_ASSERT_EQUAL(clockwork_ark_stopped_moment_calls, 1, "A new Ark should call Stopped Moment once")
	ark.take_damage(CLOCK_ARK_HEALTH)
	TEST_ASSERT_EQUAL(F.stage, FACTION_DEFEATED, "Destroying the Ark did not defeat the faction")
	TEST_ASSERT_NULL(clockwork_ark, "The destroyed Ark left the global reference")
	TEST_ASSERT_NULL(holomap_markers[holomap_key], "The destroyed Ark kept its holomap marker")
	TEST_ASSERT_EQUAL(F.check_win(), FALSE, "A defeated faction reported victory")

/datum/unit_test/clockwork_w14/eminence_ascend_descend_slab/start()
	w14_sanitize()
	var/datum/faction/clockwork/F = w14_make_faction()
	var/turf/T = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = allocate(/obj/structure/clockwork/eminence_spire, T)
	S.ascend_channel_time = 0
	S.banish_channel_time = 0
	var/mob/living/carbon/human/A = w14_make_servant(F, get_step(T, EAST))
	TEST_ASSERT_NOTNULL(A, "Could not make the ascending servant")
	var/datum/role/clockwork/servant/AR = isclockworkservant(A)
	var/obj/item/clockwork_slab/slab = AR.slab
	TEST_ASSERT_NOTNULL(slab, "The ascending servant has no slab")
	TEST_ASSERT(slab.set_focus(CLOCK_REPLICANT), "The servant could not choose a focus")
	var/mob/living/carbon/human/B = w14_make_servant(F, get_step(T, WEST))
	TEST_ASSERT_NOTNULL(B, "Could not make the voter servant")
	TEST_ASSERT(S.open_election(A), "The servant could not open the Eminence election")
	TEST_ASSERT(S.nominate(A), "The servant could not nominate for Eminence")
	TEST_ASSERT(S.cast_vote(A, A), "The servant vote was not recorded")
	TEST_ASSERT(S.cast_vote(B, A), "The second servant vote was not recorded")
	TEST_ASSERT(S.finish_election(), "The Eminence election did not finish")
	TEST_ASSERT(S.awaiting_ascension, "The living winner was not awaiting ascension")
	TEST_ASSERT(S.ascend(A), "The living servant could not ascend")
	var/mob/camera/eminence/E = clockwork_eminence
	TEST_ASSERT_NOTNULL(E, "Ascension created no Eminence")
	TEST_ASSERT_EQUAL(E.body, A, "The Eminence does not hold the ascended body")
	TEST_ASSERT_EQUAL(S.sealed_body, A, "The spire did not seal the body")
	TEST_ASSERT(AR.ascended, "The servant role was not marked ascended")
	TEST_ASSERT_EQUAL(A.loc, null, "The sealed body is still in the world")
	TEST_ASSERT(A.is_holding_item(slab), "The sealed body lost the slab")
	var/before = slab.stored_components[CLOCK_REPLICANT] || 0
	TEST_ASSERT(slab.produce(), "The cradled slab stopped producing")
	TEST_ASSERT_EQUAL(slab.stored_components[CLOCK_REPLICANT], before + 1, "The cradled slab did not add its focus component")
	TEST_ASSERT(E.descend(FALSE), "The Eminence could not descend")
	TEST_ASSERT(QDELETED(E), "The descended Eminence mob was not deleted")
	TEST_ASSERT_NULL(clockwork_eminence, "The descended Eminence stayed current")
	TEST_ASSERT_EQUAL(A.mind.current, A, "Descending did not return the mind to the body")
	TEST_ASSERT(!AR.ascended, "Descending did not clear the ascended flag")
	TEST_ASSERT(A.stunned >= CLOCK_EMINENCE_DESCEND_STUN, "Descending did not stun the body")
	TEST_ASSERT(A.is_holding_item(slab), "Descending lost the slab")
	TEST_ASSERT_EQUAL(get_turf(A), get_turf(S), "Descending did not return the body to the spire turf")

/datum/unit_test/clockwork_w14/no_cult_vanilla/start()
	w14_sanitize()
	TEST_ASSERT_NULL(get_clockwork_faction(), "A clockwork faction was active in the no-cult test")
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/assistant = w14_make_human(T, "Assistant")
	var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, null, CLOCKWORK_SERVANT)
	assistant.mind.antag_roles[CLOCKWORK_SERVANT] = R
	var/obj/item/clockwork_slab/slab = allocate(/obj/item/clockwork_slab, T)
	assistant.put_in_hands(slab)
	TEST_ASSERT(isclockworkservant(assistant), "The no-cult servant role should still read as a servant")
	var/obj/item/weapon/ratvar_relic/relic = allocate(/obj/item/weapon/ratvar_relic, get_test_turf(1, 4))
	TEST_ASSERT(!relic.attune(assistant, slab), "A relic attuned with no clockwork cult")
	TEST_ASSERT(!QDELETED(relic), "An inert relic crumbled")
	var/turf/artifact_turf = get_test_turf(3, 4)
	var/obj/machinery/artifact/artifact = allocate(/obj/machinery/artifact, artifact_turf, null, FALSE)
	artifact.contained = FALSE
	var/datum/artifact_effect/clockwork/effect = allocate(/datum/artifact_effect/clockwork, artifact)
	artifact.primary_effect = effect
	effect.activated = TRUE
	effect.effectrange = 0
	TEST_ASSERT(!effect.on_slab_touch(assistant, slab), "An artifact accepted a claim with no cult")
	TEST_ASSERT(!effect.claimed, "An artifact was claimed with no cult")
	effect.DoEffectPulse()
	var/turf/brassed = get_test_turf(3, 4)
	TEST_ASSERT(istype(brassed, /turf/simulated/floor/mineral/clockwork), "The clockwork artifact lost its vanilla conversion")
	TEST_ASSERT_EQUAL(brassed.clockwork_cv_multiplier, CLOCK_ARTIFACT_CV_MULT_UNCLAIMED, "Unclaimed artifact brass counted for CV")
	var/obj/mecha/M = allocate(/obj/mecha, get_test_turf(4, 6))
	TEST_ASSERT(!M.clockwork_convert(), "A mech plated with no clockwork cult")
	TEST_ASSERT(!M.clockwork_plated, "A mech is plated with no clockwork cult")
	TEST_ASSERT(M.occupant_allowed(assistant), "A mech refused a pilot with no cult")
	var/turf/floor_turf = get_test_turf(5, 4)
	floor_turf.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	var/turf/simulated/floor/mineral/clockwork/brass_floor = get_test_turf(5, 4)
	brass_floor.dormant = FALSE
	var/mob/living/carbon/human/other = w14_make_human(get_test_turf(5, 4), "Engineer")
	TEST_ASSERT_EQUAL(brass_floor.adjust_slowdown(other, 1), 1, "A brass tile slowed a non-servant with no cult")
	var/obj/machinery/door/airlock/plain_door = allocate(/obj/machinery/door/airlock, get_test_turf(6, 4))
	plain_door.req_access = list(access_armory)
	TEST_ASSERT(!plain_door.allowed(assistant), "A plain airlock gave a servant access with no cult")
	var/obj/machinery/door/airlock/clockwork/brass_door = allocate(/obj/machinery/door/airlock/clockwork, get_test_turf(7, 4))
	brass_door.dormant = TRUE
	brass_door.req_access = list(access_armory)
	TEST_ASSERT(!brass_door.allowed(assistant), "A dormant brass airlock gave a servant access with no cult")
