/datum/shuttle/escape/clockwork_w09_test
	var/area/target = null

/datum/shuttle/escape/clockwork_w09_test/has_area(var/area/A)
	return A == target

/obj/item/clockwork_slab/w09_test
#ifndef CLOCKWORK_W2_BODIES
	var/list/stored_components = list()
#endif

#ifdef CLOCKWORK_W2_BODIES
/obj/item/clockwork_slab/w09_test/produce()
	return ..()
#else
/obj/item/clockwork_slab/w09_test/proc/produce()
	var/mob/living/holder = loc
	var/datum/role/clockwork/servant/R = isclockworkservant(holder)
	if(!R || !istype(holder) || holder.stat == DEAD || !holder.is_holding_item(src))
		return FALSE
	if(!R.focus)
		return FALSE
	if(stored_components[R.focus] >= CLOCK_SLAB_CAPACITY)
		return FALSE
	stored_components[R.focus] = (stored_components[R.focus] || 0) + 1
	return TRUE
#endif

/datum/role/clockwork/servant/w09_test/on_loyalty_implant(obj/item/weapon/implant/I)
#ifdef CLOCKWORK_API_BODIES
	return ..()
#else
	if(!antag)
		return FALSE
	var/mob/M = antag.current
	if(!M || M.isDead())
		return FALSE
	var/datum/faction/clockwork/F = faction
	if(F)
		F.remove_servant(antag, "loyalty implant")
	return FALSE
#endif

/datum/role/clockwork/servant/w09_test/handle_splashed_reagent(reagent_id, method, volume)
#ifdef CLOCKWORK_API_BODIES
	return ..()
#else
	if(reagent_id != HOLYWATER)
		return
	var/mob/living/H = antag?.current
	if(!istype(H))
		return
	var/doubt_amount = volume * CLOCK_HOLY_DOUBT_PER_UNIT
	doubt = min(CLOCK_HOLY_DOUBT_MAX, doubt + doubt_amount)
	if(doubt >= CLOCK_HOLY_DOUBT_MAX)
		var/datum/faction/clockwork/F = faction
		if(F)
			F.remove_servant(antag, "holy water")
#endif

/datum/faction/clockwork/w09_test
	var/list/w09_messages = list()

/datum/faction/clockwork/w09_test/servant_cap()
	return CLOCK_CAP_MIN

#ifdef CLOCKWORK_API_BODIES
/datum/faction/clockwork/w09_test/count_servants()
	return ..()

/datum/faction/clockwork/w09_test/remove_servant(datum/mind/M, reason)
	return ..()

/datum/faction/clockwork/w09_test/hierophant_send(mob/speaker, message)
	if(message)
		w09_messages += message
	return ..()
#else
/datum/faction/clockwork/w09_test/proc/count_servants()
	var/total = 0
	for(var/datum/role/R in members)
		if(!istype(R, /datum/role/clockwork/servant))
			continue
		var/datum/role/clockwork/servant/S = R
		if(S.ascended)
			total++
			continue
		var/mob/M = S.antag ? S.antag.current : null
		if(isliving(M) && !M.isDead())
			total++
	return total

/datum/faction/clockwork/w09_test/remove_servant(datum/mind/M, reason)
	if(!M)
		return
	var/datum/role/clockwork/servant/R = M.GetRole(CLOCKWORK_SERVANT)
	if(R)
		R.Drop()

/datum/faction/clockwork/w09_test/hierophant_send(mob/speaker, message)
	if(message)
		w09_messages += message
#endif

/datum/objective/clockwork_escape/w09_test
#ifdef CLOCKWORK_API_BODIES
/datum/objective/clockwork_escape/w09_test/count_escaped()
	return ..()

/datum/objective/clockwork_escape/w09_test/IsFulfilled()
	return ..()
#else
/datum/objective/clockwork_escape/w09_test/proc/count_escaped()
	var/count = 0
	var/datum/faction/clockwork/F = faction
	if(!istype(F))
		return 0
	for(var/datum/role/R in F.members)
		if(!istype(R, /datum/role/clockwork/servant))
			continue
		var/datum/role/clockwork/servant/S = R
		if(S.ascended)
			continue
		var/mob/living/M = S.antag ? S.antag.current : null
		if(!ishuman(M) || M.isDead())
			continue
		if(emergency_shuttle.location != map.zCentcomm)
			continue
		var/datum/shuttle/SH = is_on_shuttle(M)
		if(!(emergency_shuttle.shuttle == SH || emergency_shuttle.escape_pods.Find(SH)))
			continue
		var/turf/location = get_turf(M)
		if(!location)
			continue
		if(istype(location, /turf/simulated/floor/shuttle/brig))
			var/mob/living/carbon/human/H = M
			if(H.restrained())
				continue
		count++
	return count

/datum/objective/clockwork_escape/w09_test/IsFulfilled()
	if(..())
		return TRUE
	return count_escaped() >= CLOCK_ESCAPE_MIN
#endif

/obj/structure/clockwork/eminence_spire/w09_test
/obj/structure/clockwork/eminence_spire/w09_test/ghost_can_be_seated(mob/dead/observer/ghost)
	if(!istype(ghost) || QDELETED(ghost) || !ghost.key)
		return FALSE
	if(!ghost.client)
		return TRUE
	return ..()

/datum/unit_test/clockwork_w09
	abstract_type = /datum/unit_test/clockwork_w09
	parent_type = /datum/unit_test/clockwork_w0
	var/w09_serial = 0

/datum/unit_test/clockwork_w09/Destroy()
	cleanup_eminence_test()
	return ..()

/datum/unit_test/clockwork_w09/proc/cleanup_eminence_test()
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

/datum/unit_test/clockwork_w09/proc/make_eminence_faction()
	var/datum/faction/clockwork/w09_test/F = allocate(/datum/faction/clockwork/w09_test)
	if(ticker && ticker.mode)
		ticker.mode.factions += F
	test_factions += F
	factions_with_hud_icons -= F
	return F

/datum/unit_test/clockwork_w09/proc/give_w09_mind(mob/living/M, job = "Assistant")
	M.mind = new /datum/mind("w09_unit_[++w09_serial]")
	M.mind.current = M
	M.mind.assigned_role = job
	return M.mind

/datum/unit_test/clockwork_w09/proc/give_w09_servant_role(mob/living/M, datum/faction/clockwork/F)
	if(!M.mind)
		give_w09_mind(M)
	var/datum/role/clockwork/servant/w09_test/R = allocate(/datum/role/clockwork/servant/w09_test, null, F, CLOCKWORK_SERVANT)
	R.antag = M.mind
	M.mind.antag_roles[CLOCKWORK_SERVANT] = R
	return R

/datum/unit_test/clockwork_w09/proc/make_w09_human(turf/T, job = "Assistant")
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T || run_loc_bottom_left)
	give_w09_mind(H, job)
	return H

/datum/unit_test/clockwork_w09/proc/make_w09_servant(turf/T, datum/faction/clockwork/F, job = "Assistant")
	var/mob/living/carbon/human/H = make_w09_human(T, job)
	var/datum/role/clockwork/servant/R = give_w09_servant_role(H, F)
	var/obj/item/clockwork_slab/w09_test/S = allocate(/obj/item/clockwork_slab/w09_test, get_turf(H))
	R.slab = S
	H.put_in_hands(S)
	return H

/datum/unit_test/clockwork_w09/proc/make_w09_ghost(turf/T)
	var/mob/dead/observer/O = allocate(/mob/dead/observer, T)
	O.key = "w09_ghost_[++w09_serial]"
	return O

/datum/unit_test/clockwork_w09/proc/make_w09_spire(turf/T)
	var/obj/structure/clockwork/eminence_spire/w09_test/S = allocate(/obj/structure/clockwork/eminence_spire/w09_test, T)
	S.ascend_channel_time = 0
	S.banish_channel_time = 0
	return S

/datum/unit_test/clockwork_w09/proc/elect_living(obj/structure/clockwork/eminence_spire/S, mob/living/carbon/human/winner, list/voters)
	if(!S.open_election(winner))
		return FALSE
	if(!S.nominate(winner))
		return FALSE
	for(var/mob/V in voters)
		S.cast_vote(V, winner)
	return S.finish_election()

/datum/unit_test/clockwork_w09/proc/ascend_living(obj/structure/clockwork/eminence_spire/S, mob/living/carbon/human/winner, list/voters)
	if(!elect_living(S, winner, voters))
		return null
	if(!S.ascend(winner))
		return null
	return clockwork_eminence

/datum/unit_test/clockwork_w09/proc/has_vote_action(mob/M)
	for(var/datum/action/A in M.actions)
		if(istype(A, /datum/action/clockwork_eminence_vote))
			return TRUE
	return FALSE

/datum/unit_test/clockwork_w09/election_nominees/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/living/carbon/human/C = make_w09_human(get_step(centre, NORTH))
	var/mob/living/silicon/robot/R = allocate(/mob/living/silicon/robot, get_step(centre, SOUTH))
	give_w09_mind(R, "Cyborg")
	give_w09_servant_role(R, F)
	var/mob/living/silicon/ai/AI = allocate(/mob/living/silicon/ai, get_step(get_step(centre, SOUTH), SOUTH))
	give_w09_mind(AI, "AI")
	give_w09_servant_role(AI, F)
	TEST_ASSERT(!S.open_election(C), "A non-servant could open an election.")
	TEST_ASSERT(S.open_election(A), "A servant adjacent to the spire could not open an election.")
	TEST_ASSERT(S.election_open, "The election did not open.")
	TEST_ASSERT_NOTNULL(S.recruiter, "Opening an election did not call the recruiter.")
	TEST_ASSERT_EQUAL(S.recruiter.role, CLOCKWORK_SERVANT, "The recruiter used the wrong preference key.")
	TEST_ASSERT(CLOCKWORK_SERVANT in S.recruiter.jobban_roles, "The recruiter did not check the servant jobban.")
	TEST_ASSERT(has_vote_action(A), "The vote action was not granted to a servant.")
	TEST_ASSERT(!S.open_election(B), "A second election opened while one was running.")
	TEST_ASSERT(!S.nominate(R), "A cyborg servant was allowed to run for Eminence.")
	TEST_ASSERT(!S.nominate(AI), "An AI servant was allowed to run for Eminence.")
	TEST_ASSERT(!S.nominate(C), "A non-servant was allowed to run for Eminence.")
	B.stat = UNCONSCIOUS
	TEST_ASSERT(!S.nominate(B), "An unconscious servant was allowed to run.")
	B.stat = CONSCIOUS
	var/obj/item/weapon/handcuffs/HC = allocate(/obj/item/weapon/handcuffs, get_turf(B))
	B.handcuffed = HC
	TEST_ASSERT(!S.nominate(B), "A restrained servant was allowed to run.")
	B.handcuffed = null
	B.forceMove(get_test_turf(7, 7))
	TEST_ASSERT(!S.nominate(B), "A distant servant was allowed to run.")
	B.forceMove(get_step(centre, WEST))
	TEST_ASSERT(S.nominate(A), "An adjacent living human servant could not nominate themselves.")
	TEST_ASSERT(S.nominate(B), "A second adjacent living human servant could not nominate themselves.")
	var/mob/dead/observer/G = make_w09_ghost(centre)
	TEST_ASSERT(S.nominate(G), "A ghost volunteer could not be nominated.")
	TEST_ASSERT(A in S.candidates, "The first living candidate was not in the pool ([S.candidates.len]).")
	TEST_ASSERT(B in S.candidates, "The second living candidate was not in the pool ([S.candidates.len]).")
	TEST_ASSERT(G in S.candidates, "The ghost candidate was not in the pool ([S.candidates.len]).")
	TEST_ASSERT(!S.nominate(A), "The same servant was nominated twice.")
	TEST_ASSERT(S.withdraw_candidate(G), "A ghost candidate could not withdraw.")
	TEST_ASSERT(!(G in S.candidates), "The withdrawn ghost stayed in the candidate pool.")

/datum/unit_test/clockwork_w09/late_convert_vote/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	TEST_ASSERT(S.open_election(A), "Could not open the election.")
	var/mob/living/carbon/human/C = make_w09_servant(get_step(centre, NORTH), F)
	TEST_ASSERT(!has_vote_action(C), "A late convert was granted a vote action before the event.")
	INVOKE_EVENT(F, /event/clockwork_servant_added, "M" = C.mind, "source" = "unit test")
	TEST_ASSERT(has_vote_action(C), "A late convert was not granted a vote action.")
	TEST_ASSERT(S.nominate(C), "A late convert could not nominate themselves.")
	TEST_ASSERT(S.cast_vote(C, C), "A late convert could not vote.")

/datum/unit_test/clockwork_w09/election_threshold/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/living/carbon/human/C = make_w09_servant(get_step(centre, SOUTH), F)
	var/mob/living/carbon/human/N = make_w09_human(get_step(centre, NORTH))
	var/mob/dead/observer/G = make_w09_ghost(centre)
	TEST_ASSERT(S.open_election(A), "Could not open the first election.")
	TEST_ASSERT(S.nominate(A), "Could not nominate the living candidate.")
	TEST_ASSERT(S.nominate(G), "Could not nominate the ghost candidate.")
	TEST_ASSERT(A in S.candidates, "The living candidate was not on the ballot ([S.candidates.len]).")
	TEST_ASSERT(G in S.candidates, "The ghost candidate was not on the ballot ([S.candidates.len]).")
	TEST_ASSERT(!S.cast_vote(N, A), "A non-servant voted.")
	TEST_ASSERT(S.cast_vote(A, A), "A living candidate could not vote.")
	TEST_ASSERT(!S.cast_vote(A, N), "A vote for a non-candidate was accepted.")
	TEST_ASSERT(!S.finish_election(), "A candidate below the vote threshold won.")
	TEST_ASSERT_NULL(clockwork_eminence, "A below-threshold election made an Eminence.")
	TEST_ASSERT(!S.awaiting_ascension, "A below-threshold election left a winner waiting.")
	TEST_ASSERT(S.next_election_at > world.time, "A failed election did not start the re-elect cooldown.")
	TEST_ASSERT(!S.open_election(A), "An election opened during the re-elect cooldown.")
	S.next_election_at = 0
	TEST_ASSERT(S.open_election(A), "Could not open the second election.")
	TEST_ASSERT(S.nominate(A), "Could not nominate the living candidate again.")
	TEST_ASSERT(S.nominate(G), "Could not nominate the ghost candidate again.")
	TEST_ASSERT(S.cast_vote(A, A), "The living candidate vote was not recorded.")
	TEST_ASSERT(S.cast_vote(B, A), "The second living candidate vote was not recorded.")
	TEST_ASSERT(S.cast_vote(C, G), "The ghost candidate vote was not recorded.")
	TEST_ASSERT(S.finish_election(), "A candidate at the vote threshold did not win.")
	TEST_ASSERT(S.awaiting_ascension, "The living winner was not left waiting to ascend.")
	TEST_ASSERT_EQUAL(S.winner_mind, A.mind, "The wrong candidate won the election.")
	TEST_ASSERT_NULL(clockwork_eminence, "A living winner became Eminence before ascending.")
	TEST_ASSERT(!has_vote_action(A), "The vote action was not removed when the election ended.")
	TEST_ASSERT_EQUAL(S.candidates.len, 0, "The candidate list was not cleared.")
	TEST_ASSERT_EQUAL(S.votes.len, 0, "The vote list was not cleared.")

/datum/unit_test/clockwork_w09/election_limits_ghost/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/dead/observer/G = make_w09_ghost(centre)
	var/cap_before = F.servant_cap()
	var/count_before = F.count_servants()
	TEST_ASSERT(S.open_election(A), "Could not open the election.")
	TEST_ASSERT(S.nominate(G), "Could not nominate the ghost.")
	TEST_ASSERT(S.cast_vote(A, G), "A vote for the ghost was not recorded.")
	TEST_ASSERT(S.cast_vote(B, G), "A second vote for the ghost was not recorded.")
	TEST_ASSERT(S.finish_election(), "The ghost candidate did not win.")
	TEST_ASSERT_NOTNULL(clockwork_eminence, "A ghost election did not make an Eminence.")
	var/mob/camera/eminence/E = clockwork_eminence
	TEST_ASSERT_NULL(E.body, "A ghost Eminence has a body.")
	TEST_ASSERT(isnull(E.mind.GetRole(CLOCKWORK_SERVANT)), "A ghost Eminence is a servant.")
	TEST_ASSERT_NOTNULL(E.mind.GetRole(CLOCKWORK_EMINENCE), "A ghost Eminence lacks the Eminence role.")
	TEST_ASSERT(!isclockworkservant(E), "A ghost Eminence counts as a servant.")
	TEST_ASSERT_EQUAL(F.count_servants(), count_before, "A ghost Eminence changed the servant headcount.")
	TEST_ASSERT_EQUAL(F.servant_cap(), cap_before, "A ghost Eminence changed the servant cap.")
	TEST_ASSERT(QDELETED(G), "The old observer was not deleted when the ghost became Eminence.")
	TEST_ASSERT(!S.open_election(A), "A second Eminence could be elected while one existed.")
	TEST_ASSERT(E.end_ghost_eminence("unit test leave"), "The ghost Eminence could not leave.")
	TEST_ASSERT(isnull(clockwork_eminence), "The ended ghost Eminence stayed current.")
	TEST_ASSERT(QDELETED(E), "The ended ghost Eminence mob was not deleted.")
	TEST_ASSERT(S.open_election(A), "The spire could not hold another election after the ghost Eminence left.")
	TEST_ASSERT(!S.finish_election(), "An election with no votes chose an Eminence.")
	S.next_election_at = 0
	TEST_ASSERT(!S.open_election(A), "More elections ran than CLOCK_EMINENCE_ELECTIONS.")

/datum/unit_test/clockwork_w09/ghost_ssd/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/dead/observer/G = make_w09_ghost(centre)
	TEST_ASSERT(S.open_election(A), "Could not open the election.")
	TEST_ASSERT(S.nominate(G), "Could not nominate the ghost.")
	TEST_ASSERT(S.cast_vote(A, G), "Could not vote for the ghost.")
	TEST_ASSERT(S.finish_election(), "The ghost did not win the election.")
	var/mob/camera/eminence/E = clockwork_eminence
	var/datum/mind/M = E.mind
	TEST_ASSERT_NOTNULL(E.ssd_timer, "An Eminence created without a client did not start the SSD timer.")
	E.Logout()
	TEST_ASSERT_NOTNULL(E.ssd_timer, "Logging out did not schedule the SSD timeout.")
	E.ssd_timeout()
	TEST_ASSERT(isnull(clockwork_eminence), "A timed-out ghost Eminence stayed current.")
	TEST_ASSERT(QDELETED(E), "A timed-out ghost Eminence mob was not deleted.")
	TEST_ASSERT(isnull(M.GetRole(CLOCKWORK_EMINENCE)), "A timed-out ghost Eminence kept the role.")
	TEST_ASSERT(istype(M.current, /mob/dead/observer), "A timed-out ghost Eminence did not become a ghost.")

/datum/unit_test/clockwork_w09/ghost_winner_recheck/start()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/base = allocate(/obj/structure/clockwork/eminence_spire, centre)
	var/mob/dead/observer/G = make_w09_ghost(centre)
	TEST_ASSERT(!base.ghost_can_be_seated(G), "The base spire seated a clientless ghost.")
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	TEST_ASSERT(!S.create_ghost_eminence(G), "The spire seated a ghost without a client.")
	var/mob/dead/observer/dead_ghost = make_w09_ghost(centre)
	qdel(dead_ghost)
	TEST_ASSERT(!S.create_ghost_eminence(dead_ghost), "The spire seated a deleted ghost.")

/datum/unit_test/clockwork_w09/living_ascension/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/datum/role/clockwork/servant/AR = A.mind.GetRole(CLOCKWORK_SERVANT)
	AR.focus = CLOCK_REPLICANT
	var/obj/item/clockwork_slab/w09_test/slab = AR.slab
	var/cap_before = F.servant_cap()
	var/count_before = F.count_servants()
	A.adjustBruteLoss(15)
	A.nutrition = 1
	var/health_before = A.health
	var/nutrition_before = A.nutrition
	TEST_ASSERT(elect_living(S, A, list(A, B)), "The living candidate did not win the election.")
	TEST_ASSERT(S.awaiting_ascension, "The election winner was not awaiting ascension.")
	TEST_ASSERT_NOTNULL(S.ascend_timeout_timer, "The ascension wait had no timeout.")
	TEST_ASSERT_EQUAL(S.ascend_retries_left, CLOCK_EMINENCE_ASCEND_RETRIES, "The ascend retry count was not set.")
	var/turf/start_turf = get_turf(A)
	S.channeling = TRUE
	A.forceMove(get_test_turf(0, 0))
	TEST_ASSERT(!S.ascend_check(A, A, TRUE, start_turf, S, S.loc, FALSE, null, null), "Moving did not break the ascension channel.")
	A.forceMove(start_turf)
	A.stunned = 1
	TEST_ASSERT(!S.ascend_check(A, A, TRUE, start_turf, S, S.loc, FALSE, null, null), "A stun did not break the ascension channel.")
	A.stunned = 0
	S.ascend_damage = CLOCK_EMINENCE_ASCEND_BREAK_DAMAGE
	TEST_ASSERT(!S.ascend_check(A, A, TRUE, start_turf, S, S.loc, FALSE, null, null), "Damage above the threshold did not break the ascension channel.")
	S.ascend_damage = 0
	S.on_ascend_damaged(BRUTE, CLOCK_EMINENCE_ASCEND_BREAK_DAMAGE)
	TEST_ASSERT(S.ascend_damage >= CLOCK_EMINENCE_ASCEND_BREAK_DAMAGE, "The damage event did not accumulate on the ascension channel.")
	S.ascend_damage = 0
	S.channeling = FALSE
	A.stunned = 1
	TEST_ASSERT(!S.ascend(A), "The ascension channel started while the winner was stunned.")
	TEST_ASSERT(S.awaiting_ascension, "The first interrupted channel discarded the vote.")
	TEST_ASSERT_EQUAL(S.winner_mind, A.mind, "The first interrupted channel changed the winner.")
	TEST_ASSERT_EQUAL(S.ascend_retries_left, CLOCK_EMINENCE_ASCEND_RETRIES, "A failed pre-check consumed the retry.")
	A.stunned = 0
	TEST_ASSERT(S.ascend(A), "The winner could not ascend after the channel.")
	TEST_ASSERT_NOTNULL(clockwork_eminence, "Ascension did not create the Eminence.")
	var/mob/camera/eminence/E = clockwork_eminence
	TEST_ASSERT_EQUAL(E.body, A, "The Eminence does not hold the ascended body.")
	TEST_ASSERT_EQUAL(E.spire, S, "The Eminence does not point at its spire.")
	TEST_ASSERT_EQUAL(S.sealed_body, A, "The spire did not seal the body.")
	TEST_ASSERT_EQUAL(A.loc, null, "The sealed body is still in the world.")
	TEST_ASSERT_EQUAL(A.mind, E.mind, "The ascended body kept a different mind than the Eminence.")
	TEST_ASSERT_EQUAL(A.mind.current, E, "The servant mind did not move to the Eminence.")
	TEST_ASSERT(AR.ascended, "The servant role was not marked ascended.")
	TEST_ASSERT(isclockworkservant(A), "The sealed body is not still a servant for its slab.")
	TEST_ASSERT_EQUAL(S.icon_state, "eminence_spire-occupied", "The spire did not show its occupied state.")
	TEST_ASSERT_EQUAL(F.servant_cap(), cap_before, "Ascending changed the servant cap.")
	TEST_ASSERT_EQUAL(F.count_servants(), count_before, "Ascending changed the servant headcount.")
	TEST_ASSERT(A.is_holding_item(slab), "The slab did not stay with the sealed body.")
	TEST_ASSERT_NOTNULL(slab.stored_components, "The slab has no component store.")
	var/before = slab.stored_components[CLOCK_REPLICANT] || 0
	var/produced = slab.produce()
	TEST_ASSERT(produced, "The slab in the cradle did not keep producing.")
	TEST_ASSERT_EQUAL(slab.stored_components[CLOCK_REPLICANT], before + 1, "The cradled slab did not add its focus component.")
	var/life_tick_before = A.life_tick
	for(var/i = 1 to 5)
		A.Life()
	TEST_ASSERT_EQUAL(A.health, health_before, "A sealed body processed damage.")
	TEST_ASSERT_EQUAL(A.nutrition, nutrition_before, "A sealed body processed hunger.")
	TEST_ASSERT_EQUAL(A.life_tick, life_tick_before, "A sealed body processed life ticks.")
	TEST_ASSERT_EQUAL(A.loc, null, "A sealed body left the stasis.")
	TEST_ASSERT(E.descend(FALSE), "The Eminence could not descend at will.")
	TEST_ASSERT(QDELETED(E), "The descended Eminence mob was not deleted.")
	TEST_ASSERT(isnull(clockwork_eminence), "The descended Eminence stayed current.")
	TEST_ASSERT_EQUAL(get_turf(A), get_turf(S), "Descending did not return the body to the spire turf.")
	TEST_ASSERT_EQUAL(A.mind.current, A, "Descending did not return the mind to the body.")
	TEST_ASSERT(!AR.ascended, "Descending did not clear the ascended flag.")
	TEST_ASSERT(A.stunned >= CLOCK_EMINENCE_DESCEND_STUN, "Descending did not stun the body.")
	TEST_ASSERT_EQUAL(A.mind.clockwork_descends_used, 1, "A voluntary descent was not counted.")
	TEST_ASSERT(S.next_election_at > world.time, "Descending did not start the spire re-elect cooldown.")
	TEST_ASSERT_EQUAL(S.icon_state, initial(S.icon_state), "Descending did not restore the spire icon.")
	TEST_ASSERT(A.is_holding_item(slab), "Descending lost the slab.")
	TEST_ASSERT_EQUAL(A.health, health_before, "Descending did not restore the body's health.")
	TEST_ASSERT_EQUAL(A.nutrition, nutrition_before, "Descending did not restore the body's nutrition.")
	AR.handle_splashed_reagent(HOLYWATER, TOUCH, CLOCK_HOLY_DOUBT_MAX / CLOCK_HOLY_DOUBT_PER_UNIT)
	TEST_ASSERT(!isclockworkservant(A), "Holy water did not deconvert the body once it left the spire.")

/datum/unit_test/clockwork_w09/ascend_requires_held_slab/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/datum/role/clockwork/servant/AR = A.mind.GetRole(CLOCKWORK_SERVANT)
	var/obj/item/clockwork_slab/w09_test/slab = AR.slab
	TEST_ASSERT(elect_living(S, A, list(A, B)), "The living candidate did not win.")
	A.drop_from_inventory(slab)
	A.equip_to_slot(slab, slot_belt)
	TEST_ASSERT(!A.is_holding_item(slab), "The slab is still in hand.")
	var/obj/item/weapon/nullrod/one = allocate(/obj/item/weapon/nullrod, get_turf(A))
	var/obj/item/weapon/nullrod/two = allocate(/obj/item/weapon/nullrod, get_turf(A))
	TEST_ASSERT(A.put_in_hands(one), "The first hand could not be filled.")
	TEST_ASSERT(A.put_in_hands(two), "The second hand could not be filled.")
	TEST_ASSERT(!S.ascend(A), "Ascension succeeded with full hands and the slab on the belt.")
	TEST_ASSERT(S.awaiting_ascension, "The held-slab pre-check discarded the vote.")
	TEST_ASSERT_EQUAL(S.ascend_retries_left, CLOCK_EMINENCE_ASCEND_RETRIES, "The held-slab pre-check consumed the retry.")
	A.drop_from_inventory(one)
	A.drop_from_inventory(slab)
	TEST_ASSERT(A.put_in_hands(slab), "The slab could not be returned to hand.")
	TEST_ASSERT(S.ascend(A), "Ascension failed with the slab held.")
	TEST_ASSERT_EQUAL(S.sealed_body, A, "The spire did not seal the body.")

/datum/unit_test/clockwork_w09/ascend_refuses_buckled/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	TEST_ASSERT(elect_living(S, A, list(A, B)), "The living candidate did not win.")
	var/obj/structure/bed/chair/C = allocate(/obj/structure/bed/chair, get_turf(A))
	TEST_ASSERT(C.lock_atom(A, C.mob_lock_type), "Could not buckle the winner to a chair.")
	var/turf/start_turf = get_turf(A)
	S.channeling = TRUE
	TEST_ASSERT(!S.ascend_check(A, A, TRUE, start_turf, S, S.loc, FALSE, null, null), "A buckled candidate passed the ascension check.")
	S.channeling = FALSE
	TEST_ASSERT(!S.ascend(A), "A buckled winner could ascend.")
	TEST_ASSERT(S.awaiting_ascension, "A buckled winner lost the vote.")
	TEST_ASSERT_EQUAL(S.ascend_retries_left, CLOCK_EMINENCE_ASCEND_RETRIES, "A buckled pre-check consumed the retry.")
	TEST_ASSERT(A.unlock_from(), "The winner could not be unbuckled.")
	TEST_ASSERT(isnull(A.locked_to), "The winner stayed locked to the chair.")
	B.forceMove(get_step(get_turf(A), NORTH))
	B.start_pulling(A)
	TEST_ASSERT_EQUAL(A.pulledby, B, "Could not set up the pull test.")
	TEST_ASSERT(S.ascend(A), "The unbuckled winner could not ascend.")
	TEST_ASSERT(isnull(A.pulledby), "The sealed body stayed pulled.")
	TEST_ASSERT(isnull(B.pulling), "The puller kept pulling the sealed body.")
	TEST_ASSERT(isnull(A.locked_to), "The sealed body stayed locked.")

/datum/unit_test/clockwork_w09/ascension_retry_limit/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	TEST_ASSERT(elect_living(S, A, list(A, B)), "The election did not choose the living candidate.")
	A.stunned = 1
	TEST_ASSERT(!S.ascend(A), "A stunned winner ascended.")
	TEST_ASSERT(S.awaiting_ascension, "The first failed pre-check discarded the vote.")
	TEST_ASSERT_EQUAL(S.ascend_retries_left, CLOCK_EMINENCE_ASCEND_RETRIES, "A failed pre-check consumed the retry.")
	A.stunned = 0
	S.ascend_channel_time = 10
	var/turf/start_turf = get_turf(A)
	var/turf/far_turf = get_test_turf(0, 0)
	spawn(1)
		A.forceMove(far_turf)
	TEST_ASSERT(!S.ascend(A), "An interrupted channel ascended.")
	TEST_ASSERT(S.awaiting_ascension, "The first interrupted channel discarded the vote.")
	TEST_ASSERT_EQUAL(S.ascend_retries_left, 0, "The first interrupted channel did not use the retry.")
	A.forceMove(start_turf)
	spawn(1)
		A.forceMove(far_turf)
	TEST_ASSERT(!S.ascend(A), "A second interrupted channel ascended.")
	TEST_ASSERT(!S.awaiting_ascension, "The second interrupted channel kept the winner waiting.")
	TEST_ASSERT_NULL(S.winner_mind, "The second interrupted channel kept the winner mind.")
	TEST_ASSERT(S.next_election_at > world.time, "The second interrupted channel did not start the cooldown.")
	TEST_ASSERT_NULL(clockwork_eminence, "A failed channel made an Eminence.")

/datum/unit_test/clockwork_w09/descent_once_and_ratvar_free/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The first living ascension failed.")
	TEST_ASSERT(E.descend(FALSE), "The first voluntary descent failed.")
	A.stunned = 0
	S.next_election_at = 0
	TEST_ASSERT(S.open_election(B), "The spire could not hold a second election.")
	TEST_ASSERT(!S.nominate(A), "A servant who spent all descents could run again.")
	TEST_ASSERT(S.nominate(B), "The second servant could not run.")
	TEST_ASSERT(S.cast_vote(B, B), "The second servant could not vote.")
	TEST_ASSERT(S.finish_election(), "The second servant did not win.")
	TEST_ASSERT(S.ascend(B), "The second servant could not ascend.")
	E = clockwork_eminence
	TEST_ASSERT_NOTNULL(E, "The second living ascension failed.")
	INVOKE_EVENT(F, /event/clockwork_ratvar_awakens)
	TEST_ASSERT(E.descend(FALSE), "Ratvar awakening did not allow a free descent.")
	TEST_ASSERT(QDELETED(E), "The free descent did not delete the Eminence.")
	TEST_ASSERT(isnull(clockwork_eminence), "The free descent left the Eminence current.")
	TEST_ASSERT_EQUAL(B.mind.clockwork_descends_used, 0, "The free descent consumed a normal descent.")

/datum/unit_test/clockwork_w09/descended_body_loyalty/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/datum/role/clockwork/servant/AR = A.mind.GetRole(CLOCKWORK_SERVANT)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	TEST_ASSERT(E.descend(FALSE), "The descent failed.")
	var/obj/item/weapon/implant/loyalty/I = allocate(/obj/item/weapon/implant/loyalty, get_turf(A))
	TEST_ASSERT(!AR.on_loyalty_implant(I), "A loyalty implant reported resisting on a converted descended body.")
	TEST_ASSERT(!isclockworkservant(A), "A loyalty implant left the descended body a servant.")

/datum/unit_test/clockwork_w09/spire_destroyed_eject/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/datum/role/clockwork/servant/AR = A.mind.GetRole(CLOCKWORK_SERVANT)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	var/turf/spire_turf = get_turf(S)
	S.take_damage(CLOCK_SPIRE_HEALTH)
	TEST_ASSERT(QDELETED(S), "The spire did not break at CLOCK_SPIRE_HEALTH.")
	TEST_ASSERT_NULL(clockwork_eminence, "Destroying the spire did not end the Eminence.")
	TEST_ASSERT(QDELETED(E), "Destroying the spire did not delete the Eminence mob.")
	TEST_ASSERT_EQUAL(get_turf(A), spire_turf, "The sealed body was not ejected onto the spire turf.")
	TEST_ASSERT_EQUAL(A.mind.current, A, "The ejected mind did not return to its body.")
	TEST_ASSERT(!AR.ascended, "The ejected servant stayed marked ascended.")
	TEST_ASSERT(A.stunned >= CLOCK_EMINENCE_DESCEND_STUN, "The ejected body was not stunned.")
	TEST_ASSERT_EQUAL(A.mind.clockwork_descends_used, 1, "A forced ejection was not counted as a descent.")

/datum/unit_test/clockwork_w09/body_destroyed_with_spire/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	var/datum/mind/M = A.mind
	qdel(A)
	qdel(S)
	TEST_ASSERT(QDELETED(S), "The spire was not deleted.")
	TEST_ASSERT_NULL(clockwork_eminence, "The Eminence stayed after its body and spire were destroyed.")
	TEST_ASSERT(QDELETED(E), "The Eminence mob stayed after its body and spire were destroyed.")
	TEST_ASSERT(istype(M.current, /mob/dead/observer), "The mind did not become a ghost.")
	TEST_ASSERT(isnull(M.GetRole(CLOCKWORK_SERVANT)), "The destroyed body kept its servant role.")
	TEST_ASSERT_EQUAL(F.count_servants(), 1, "The other servant was lost with the body.")

/datum/unit_test/clockwork_w09/body_destroyed_event/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	var/datum/mind/M = A.mind
	TEST_ASSERT(!(S in processing_objects), "The occupied spire is still polling.")
	qdel(A)
	TEST_ASSERT(isnull(clockwork_eminence), "The Eminence stayed after its body was destroyed.")
	TEST_ASSERT(QDELETED(E), "The Eminence mob stayed after its body was destroyed.")
	TEST_ASSERT_NULL(S.sealed_body, "The spire kept a destroyed body.")
	TEST_ASSERT_EQUAL(S.icon_state, initial(S.icon_state), "The spire kept its occupied icon.")
	TEST_ASSERT(istype(M.current, /mob/dead/observer), "The mind did not become a ghost.")
	TEST_ASSERT(isnull(M.GetRole(CLOCKWORK_SERVANT)), "The destroyed body kept its servant role.")

/datum/unit_test/clockwork_w09/body_moved_forces_descend/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	A.forceMove(get_test_turf(1, 1))
	TEST_ASSERT(QDELETED(E), "Moving the sealed body out of the spire did not end the Eminence.")
	TEST_ASSERT(isnull(clockwork_eminence), "The Eminence stayed current after the body escaped.")
	TEST_ASSERT_EQUAL(get_turf(A), get_turf(S), "The escaped body was not returned to the spire.")
	TEST_ASSERT_EQUAL(A.mind.current, A, "The escaped mind did not return to the body.")
	TEST_ASSERT_EQUAL(A.mind.clockwork_descends_used, 1, "The forced escape descent was not counted.")

/datum/unit_test/clockwork_w09/body_destroyed_by_explosion/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	var/datum/mind/M = A.mind
	S.ex_act(BLOB_ACT_STRONG)
	TEST_ASSERT(QDELETED(S), "A strong explosion did not destroy the spire.")
	TEST_ASSERT_NULL(clockwork_eminence, "The Eminence stayed after the explosion.")
	TEST_ASSERT(QDELETED(E), "The Eminence mob stayed after the explosion.")
	TEST_ASSERT(istype(M.current, /mob/dead/observer), "The exploded body's mind did not become a ghost.")
	TEST_ASSERT(isnull(M.GetRole(CLOCKWORK_SERVANT)), "The exploded body kept its servant role.")

/datum/unit_test/clockwork_w09/ssd_forced_descend/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	E.Logout()
	TEST_ASSERT_NOTNULL(E.ssd_timer, "Logging out did not schedule the SSD timeout.")
	E.ssd_timeout()
	TEST_ASSERT_NULL(clockwork_eminence, "A timed-out Eminence stayed current.")
	TEST_ASSERT(QDELETED(E), "A timed-out Eminence mob was not deleted.")
	TEST_ASSERT_EQUAL(A.mind.current, A, "A timed-out Eminence did not return to its body.")
	TEST_ASSERT(A.stunned >= CLOCK_EMINENCE_DESCEND_STUN, "A timed-out body was not stunned.")
	TEST_ASSERT_EQUAL(A.mind.clockwork_descends_used, 1, "A forced SSD descent was not counted.")
	S.next_election_at = 0
	TEST_ASSERT(S.open_election(B), "The spire could not hold another election after the SSD descent.")
	TEST_ASSERT(!S.nominate(A), "A servant who spent all descents could run again.")
	TEST_ASSERT(S.nominate(B), "The other servant could not run.")
	TEST_ASSERT(S.cast_vote(B, B), "The other servant could not vote.")
	TEST_ASSERT(S.finish_election(), "The other servant did not win.")
	TEST_ASSERT(S.ascend(B), "The other servant could not ascend.")
	TEST_ASSERT_EQUAL(S.sealed_body, B, "The other servant was not sealed.")

/datum/unit_test/clockwork_w09/awaiting_timeout/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	TEST_ASSERT(elect_living(S, A, list(A, B)), "The living candidate did not win.")
	TEST_ASSERT(S.awaiting_ascension, "The election winner was not awaiting ascension.")
	TEST_ASSERT_NOTNULL(S.ascend_timeout_timer, "The ascension wait had no timeout.")
	S.on_ascend_timeout()
	TEST_ASSERT(!S.awaiting_ascension, "The ascension timeout left the winner waiting.")
	TEST_ASSERT_NULL(S.winner_mind, "The ascension timeout kept the winner mind.")
	TEST_ASSERT(S.open_election(B), "A new election could not start after the ascension timeout.")

/datum/unit_test/clockwork_w09/awaiting_invalid_winner/start()
	var/turf/centre = get_test_centre()
	var/datum/faction/clockwork/w09_test/F1 = make_eminence_faction()
	var/obj/structure/clockwork/eminence_spire/S1 = make_w09_spire(centre)
	var/mob/living/carbon/human/A1 = make_w09_servant(get_step(centre, EAST), F1)
	var/mob/living/carbon/human/B1 = make_w09_servant(get_step(centre, WEST), F1)
	TEST_ASSERT(elect_living(S1, A1, list(A1, B1)), "The first living candidate did not win.")
	A1.stat = DEAD
	TEST_ASSERT(!S1.check_awaiting_ascension(), "A dead winner stayed eligible.")
	TEST_ASSERT(!S1.awaiting_ascension, "A dead winner stayed waiting.")
	TEST_ASSERT(S1.open_election(B1), "A new election could not start after the winner died.")
	if(ticker && ticker.mode)
		ticker.mode.factions -= F1
	test_factions -= F1

	var/datum/faction/clockwork/w09_test/F2 = make_eminence_faction()
	var/obj/structure/clockwork/eminence_spire/S2 = make_w09_spire(centre)
	var/mob/living/carbon/human/A2 = make_w09_servant(get_step(centre, EAST), F2)
	var/mob/living/carbon/human/B2 = make_w09_servant(get_step(centre, WEST), F2)
	TEST_ASSERT(elect_living(S2, A2, list(A2, B2)), "The second living candidate did not win.")
	var/obj/item/weapon/handcuffs/HC = allocate(/obj/item/weapon/handcuffs, get_turf(A2))
	A2.handcuffed = HC
	TEST_ASSERT(!S2.check_awaiting_ascension(), "A restrained winner stayed eligible.")
	TEST_ASSERT(!S2.awaiting_ascension, "A restrained winner stayed waiting.")
	if(ticker && ticker.mode)
		ticker.mode.factions -= F2
	test_factions -= F2

	var/datum/faction/clockwork/w09_test/F3 = make_eminence_faction()
	var/obj/structure/clockwork/eminence_spire/S3 = make_w09_spire(centre)
	var/mob/living/carbon/human/A3 = make_w09_servant(get_step(centre, EAST), F3)
	var/mob/living/carbon/human/B3 = make_w09_servant(get_step(centre, WEST), F3)
	TEST_ASSERT(elect_living(S3, A3, list(A3, B3)), "The third living candidate did not win.")
	A3.key = "w09_ssd_[++w09_serial]"
	TEST_ASSERT(!S3.check_awaiting_ascension(), "An SSD winner stayed eligible.")
	TEST_ASSERT(!S3.awaiting_ascension, "An SSD winner stayed waiting.")

/datum/unit_test/clockwork_w09/chaplain_banish/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/dead/observer/G = make_w09_ghost(centre)
	TEST_ASSERT(S.open_election(A), "Could not open the election.")
	TEST_ASSERT(S.nominate(G), "Could not nominate the ghost.")
	TEST_ASSERT(S.cast_vote(A, G), "Could not vote for the ghost.")
	TEST_ASSERT(S.finish_election(), "The ghost did not win.")
	var/mob/camera/eminence/E = clockwork_eminence
	TEST_ASSERT_NOTNULL(E, "No ghost Eminence exists.")
	var/datum/mind/M = E.mind
	var/mob/living/carbon/human/non_chaplain = make_w09_human(get_step(centre, SOUTH))
	var/obj/item/weapon/nullrod/bad_rod = allocate(/obj/item/weapon/nullrod, get_turf(non_chaplain))
	non_chaplain.put_in_hands(bad_rod)
	S.attackby(bad_rod, non_chaplain)
	TEST_ASSERT_EQUAL(clockwork_eminence, E, "A non-chaplain with a null rod banished the Eminence.")
	var/mob/living/carbon/human/chaplain = make_w09_human(get_step(centre, NORTH), "Chaplain")
	var/obj/item/weapon/nullrod/rod = allocate(/obj/item/weapon/nullrod, get_turf(chaplain))
	chaplain.put_in_hands(rod)
	TEST_ASSERT(S.attackby(rod, chaplain), "The Chaplain could not banish the ghost Eminence.")
	TEST_ASSERT_NULL(clockwork_eminence, "The banished ghost Eminence stayed current.")
	TEST_ASSERT(QDELETED(E), "The banished ghost Eminence mob was not deleted.")
	TEST_ASSERT(isnull(M.GetRole(CLOCKWORK_EMINENCE)), "The banished ghost Eminence kept the role.")
	TEST_ASSERT(istype(M.current, /mob/dead/observer), "The banished Eminence did not become a ghost.")

/datum/unit_test/clockwork_w09/superheat_cap/start()
	var/turf/centre = get_test_centre()
	var/mob/camera/eminence/E = allocate(/mob/camera/eminence, centre)
	var/list/walls = list()
	for(var/dx in 1 to 7)
		for(var/dy in 1 to 7)
			if(walls.len > CLOCK_EMINENCE_SUPERHEAT_MAX)
				break
			var/turf/T = get_test_turf(dx, dy)
			if(!T || T == centre)
				continue
			var/turf/simulated/wall/W = T.ChangeTurf(/turf/simulated/wall/mineral/clockwork)
			if(W)
				walls += W
		if(walls.len > CLOCK_EMINENCE_SUPERHEAT_MAX)
			break
	TEST_ASSERT(walls.len > CLOCK_EMINENCE_SUPERHEAT_MAX, "Could not build enough test walls.")
	for(var/i in 1 to CLOCK_EMINENCE_SUPERHEAT_MAX)
		TEST_ASSERT(E.toggle_superheated_wall(walls[i]), "Could not superheat wall [i].")
	TEST_ASSERT_EQUAL(clockwork_superheated_walls.len, CLOCK_EMINENCE_SUPERHEAT_MAX, "The superheated wall cap is wrong.")
	TEST_ASSERT(!E.toggle_superheated_wall(walls[CLOCK_EMINENCE_SUPERHEAT_MAX + 1]), "A wall past the superheat cap was heated.")
	TEST_ASSERT(!(walls[CLOCK_EMINENCE_SUPERHEAT_MAX + 1] in clockwork_superheated_walls), "A wall past the cap entered the superheated list.")
	var/turf/simulated/wall/spot = walls[1]
	var/sx = spot.x
	var/sy = spot.y
	var/sz = spot.z
	spot.dismantle_wall()
	TEST_ASSERT(istype(locate(sx, sy, sz), /turf/simulated/wall/mineral/clockwork), "A superheated wall was dismantled.")
	TEST_ASSERT(E.toggle_superheated_wall(spot), "A superheated wall could not be cooled.")
	spot.dismantle_wall()
	TEST_ASSERT(!istype(locate(sx, sy, sz), /turf/simulated/wall/mineral/clockwork), "A cooled wall could not be dismantled.")
	var/turf/simulated/wall/changed = walls[2]
	changed.ChangeTurf(/turf/simulated/floor)
	TEST_ASSERT(!(changed in clockwork_superheated_walls), "A changed superheated wall stayed in the superheated list.")
	clockwork_eminence = E
	TEST_ASSERT(E.end_ghost_eminence("unit test end"), "The Eminence could not end.")
	TEST_ASSERT_EQUAL(clockwork_superheated_walls.len, 0, "Ending the Eminence did not clear superheated walls.")

/datum/unit_test/clockwork_w09/recall_once_with_ark/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	E.recall_delay = 0
	TEST_ASSERT(!E.mass_recall(), "A mass recall succeeded without an Ark.")
	var/obj/structure/clockwork/ark/ark = allocate(/obj/structure/clockwork/ark, centre)
#ifdef CLOCKWORK_W10_BODIES
	TEST_ASSERT_NOTNULL(get_clockwork_ark(), "The Ark did not register.")
	TEST_ASSERT(E.can_mass_recall(), "The Eminence could not recall with an Ark.")
	var/turf/ark_turf = get_turf(ark)
	var/mob/living/carbon/human/C = make_w09_servant(get_test_turf(3, 3), F)
	var/obj/mecha/mech = allocate(/obj/mecha, get_test_turf(4, 4))
	mech.occupant = C
	C.forceMove(mech)
	var/mob/living/carbon/human/D = make_w09_servant(get_test_turf(5, 5), F)
	var/obj/structure/bed/chair/chair = allocate(/obj/structure/bed/chair, get_test_turf(5, 5))
	chair.lock_atom(D, chair.mob_lock_type)
	var/mob/living/silicon/ai/AI = allocate(/mob/living/silicon/ai, get_test_turf(2, 2))
	give_w09_mind(AI, "AI")
	give_w09_servant_role(AI, F)
	var/turf/ai_turf = get_turf(AI)
	TEST_ASSERT(E.mass_recall(), "The mass recall failed.")
	TEST_ASSERT_EQUAL(E.recalls_used, CLOCK_EMINENCE_RECALLS, "The mass recall count is wrong.")
	TEST_ASSERT_EQUAL(get_turf(B), ark_turf, "The servant was not recalled to the Ark.")
	TEST_ASSERT_EQUAL(A.loc, null, "The Eminence's own sealed body was recalled.")
	TEST_ASSERT(isnull(mech.occupant), "The mech pilot was not ejected.")
	TEST_ASSERT_EQUAL(get_turf(C), ark_turf, "The mech pilot was not recalled.")
	TEST_ASSERT(isnull(D.locked_to), "The recalled servant stayed buckled.")
	TEST_ASSERT_EQUAL(get_turf(D), ark_turf, "The buckled servant was not recalled.")
	TEST_ASSERT_EQUAL(get_turf(AI), ai_turf, "The AI was recalled.")
	TEST_ASSERT(!E.mass_recall(), "The Eminence recalled more than CLOCK_EMINENCE_RECALLS times.")
#else
	TEST_ASSERT_NOTNULL(ark, "The Ark stub could not be allocated.")
	TEST_ASSERT_NULL(get_clockwork_ark(), "The Ark stub unexpectedly returned an Ark.")
	TEST_ASSERT(!E.can_mass_recall(), "The Eminence could recall with the Ark stub.")
#endif

/datum/unit_test/clockwork_w09/command_cooldown/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	var/turf/marker_turf = get_test_turf(1, 1)
	var/contents_before = marker_turf.contents.len
	TEST_ASSERT(E.send_command("Rally Here", marker_turf), "The Eminence could not issue a command.")
	TEST_ASSERT_EQUAL(marker_turf.contents.len, contents_before, "A command marker became a world object.")
	TEST_ASSERT(!E.send_command("Rally Here", marker_turf), "The command cooldown did not block a second command.")
	E.next_command_at = 0
	TEST_ASSERT(E.send_command("Defend the Ark", null), "The Eminence could not issue a second command after the cooldown.")

/datum/unit_test/clockwork_w09/escape_objective_after_descent/start()
	var/datum/faction/clockwork/w09_test/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	var/datum/objective/clockwork_escape/w09_test/objective = new
	F.objective_holder.AddObjective(objective, null, F)
	var/datum/shuttle/escape/clockwork_w09_test/fake = new
	shuttles += fake
	var/old_location = emergency_shuttle.location
	var/old_shuttle = emergency_shuttle.shuttle
	emergency_shuttle.location = map.zCentcomm
	emergency_shuttle.shuttle = fake
	var/turf/shuttle_turf = get_test_turf(6, 6)
	var/area/shuttle_area = new /area
	shuttle_turf.set_area(shuttle_area)
	fake.target = shuttle_area
	B.forceMove(shuttle_turf)
	TEST_ASSERT_EQUAL(objective.count_escaped(), 1, "An ascended servant counted for escape.")
	TEST_ASSERT(E.descend(FALSE), "The Eminence could not descend.")
	TEST_ASSERT_EQUAL(objective.count_escaped(), 1, "A descended servant outside the shuttle counted for escape.")
	TEST_ASSERT(!objective.IsFulfilled(), "Escape was fulfilled before the descended servant reached the shuttle.")
	A.forceMove(shuttle_turf)
	TEST_ASSERT_EQUAL(objective.count_escaped(), 2, "A descended servant on the shuttle did not count for escape.")
	TEST_ASSERT(objective.IsFulfilled(), "Escape was not fulfilled after the descended servant reached the shuttle.")
	emergency_shuttle.location = old_location
	emergency_shuttle.shuttle = old_shuttle
	shuttles -= fake

/datum/unit_test/clockwork_w09/chapel_block/start()
	var/turf/normal = get_test_turf(1, 1)
	var/turf/chapel = get_test_turf(2, 2)
	var/mob/camera/eminence/E = allocate(/mob/camera/eminence, normal)
	TEST_ASSERT(E.Move(get_step(normal, EAST)), "The Eminence could not cross a normal turf.")
	chapel.set_area(new /area/chapel)
	TEST_ASSERT(!E.Move(chapel), "The Eminence entered the chapel area.")
	TEST_ASSERT(E.loc != chapel, "The Eminence moved into the chapel area.")
