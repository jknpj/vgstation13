/datum/shuttle/escape/clockwork_w09_test
	var/area/target = null

/datum/shuttle/escape/clockwork_w09_test/has_area(var/area/A)
	return A == target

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
	var/datum/faction/clockwork/F = make_faction()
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
	var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, F, CLOCKWORK_SERVANT)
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
	var/obj/item/clockwork_slab/S = allocate(/obj/item/clockwork_slab, get_turf(H))
	R.slab = S
	H.put_in_hands(S)
	return H

/datum/unit_test/clockwork_w09/proc/make_w09_ghost(turf/T)
	var/mob/dead/observer/O = allocate(/mob/dead/observer, T)
	O.key = "w09_ghost_[++w09_serial]"
	return O

/datum/unit_test/clockwork_w09/proc/make_w09_spire(turf/T)
	var/obj/structure/clockwork/eminence_spire/S = allocate(/obj/structure/clockwork/eminence_spire, T)
	S.ascend_channel_time = 0
	S.banish_channel_time = 0
	return S

/datum/unit_test/clockwork_w09/proc/count_test_servants(datum/faction/clockwork/F)
	var/total = 0
	for(var/datum/role/clockwork/servant/R in F.members)
		if(R.ascended)
			total++
			continue
		var/mob/M = R.antag ? R.antag.current : null
		if(isliving(M) && !M.isDead())
			total++
	return total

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
	var/datum/faction/clockwork/F = make_eminence_faction()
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

/datum/unit_test/clockwork_w09/election_threshold/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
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
	var/datum/faction/clockwork/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/dead/observer/G = make_w09_ghost(centre)
	var/cap_before = F.servant_cap()
	var/count_before = count_test_servants(F)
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
	TEST_ASSERT_EQUAL(count_test_servants(F), count_before, "A ghost Eminence changed the servant headcount.")
	TEST_ASSERT_EQUAL(F.servant_cap(), cap_before, "A ghost Eminence changed the servant cap.")
	if(hascall(F, "count_servants"))
		TEST_ASSERT_EQUAL(call(F, "count_servants")(), count_before, "A ghost Eminence counted toward the W1 servant count.")
	TEST_ASSERT(!S.open_election(A), "A second Eminence could be elected while one existed.")
	TEST_ASSERT(E.end_ghost_eminence("unit test leave"), "The ghost Eminence could not leave.")
	TEST_ASSERT(isnull(clockwork_eminence), "The ended ghost Eminence stayed current.")
	TEST_ASSERT(QDELETED(E), "The ended ghost Eminence mob was not deleted.")
	TEST_ASSERT(S.open_election(A), "The spire could not hold another election after the ghost Eminence left.")
	TEST_ASSERT(!S.finish_election(), "An election with no votes chose an Eminence.")
	S.next_election_at = 0
	TEST_ASSERT(!S.open_election(A), "More elections ran than CLOCK_EMINENCE_ELECTIONS.")

/datum/unit_test/clockwork_w09/ghost_ssd/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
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
	E.Logout()
	TEST_ASSERT_NOTNULL(E.ssd_timer, "Logging out did not schedule the SSD timeout.")
	E.ssd_timeout()
	TEST_ASSERT(isnull(clockwork_eminence), "A timed-out ghost Eminence stayed current.")
	TEST_ASSERT(QDELETED(E), "A timed-out ghost Eminence mob was not deleted.")
	TEST_ASSERT(isnull(M.GetRole(CLOCKWORK_EMINENCE)), "A timed-out ghost Eminence kept the role.")
	TEST_ASSERT(istype(M.current, /mob/dead/observer), "A timed-out ghost Eminence did not become a ghost.")

/datum/unit_test/clockwork_w09/living_ascension/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/datum/role/clockwork/servant/AR = A.mind.GetRole(CLOCKWORK_SERVANT)
	AR.focus = CLOCK_REPLICANT
	var/obj/item/clockwork_slab/slab = AR.slab
	var/cap_before = F.servant_cap()
	var/count_before = count_test_servants(F)
	TEST_ASSERT(elect_living(S, A, list(A, B)), "The living candidate did not win the election.")
	TEST_ASSERT(S.awaiting_ascension, "The election winner was not awaiting ascension.")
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
	TEST_ASSERT_EQUAL(count_test_servants(F), count_before, "Ascending changed the servant headcount.")
	if(hascall(F, "count_servants"))
		TEST_ASSERT_EQUAL(call(F, "count_servants")(), count_before, "The W1 servant count changed when a servant ascended.")
	TEST_ASSERT(A.is_holding_item(slab), "The slab did not stay with the sealed body.")
	if(hascall(slab, "produce"))
		var/list/stored = slab.vars["stored_components"]
		TEST_ASSERT_NOTNULL(stored, "The slab has no component store.")
		var/before = stored[CLOCK_REPLICANT] || 0
		var/produced = call(slab, "produce")()
		TEST_ASSERT(produced, "The slab in the cradle did not keep producing.")
		TEST_ASSERT_EQUAL(stored[CLOCK_REPLICANT], before + 1, "The cradled slab did not add its focus component.")
	var/health_before = A.health
	var/nutrition_before = A.nutrition
	A.Life()
	TEST_ASSERT_EQUAL(A.health, health_before, "A sealed body processed damage.")
	TEST_ASSERT_EQUAL(A.nutrition, nutrition_before, "A sealed body processed hunger.")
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
	if(hascall(F, "count_servants"))
		call(AR, "handle_splashed_reagent")(HOLYWATER, TOUCH, CLOCK_HOLY_DOUBT_MAX / CLOCK_HOLY_DOUBT_PER_UNIT)
		TEST_ASSERT(!isclockworkservant(A), "Holy water did not deconvert the body once it left the spire.")

/datum/unit_test/clockwork_w09/ascension_retry_limit/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	TEST_ASSERT(elect_living(S, A, list(A, B)), "The election did not choose the living candidate.")
	A.stunned = 1
	TEST_ASSERT(!S.ascend(A), "A stunned winner ascended.")
	TEST_ASSERT(S.awaiting_ascension, "The first failed channel discarded the vote.")
	TEST_ASSERT_EQUAL(S.ascend_retries_left, 0, "The first failed channel did not use the retry.")
	TEST_ASSERT(!S.ascend(A), "A second failed channel still ascended.")
	TEST_ASSERT(!S.awaiting_ascension, "The second failed channel kept the winner waiting.")
	TEST_ASSERT_NULL(S.winner_mind, "The second failed channel kept the winner mind.")
	TEST_ASSERT(S.next_election_at > world.time, "The second failed channel did not start the cooldown.")
	TEST_ASSERT_NULL(clockwork_eminence, "A failed channel made an Eminence.")

/datum/unit_test/clockwork_w09/descent_once_and_ratvar_free/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The first living ascension failed.")
	TEST_ASSERT(E.descend(FALSE), "The first voluntary descent failed.")
	A.stunned = 0
	S.next_election_at = 0
	E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The second living ascension failed.")
	TEST_ASSERT(!E.descend(FALSE), "A second voluntary descent was allowed in the same round.")
	TEST_ASSERT_EQUAL(clockwork_eminence, E, "A refused descent removed the Eminence.")
	INVOKE_EVENT(F, /event/clockwork_ratvar_awakens)
	TEST_ASSERT(E.ratvar_awoken, "The Eminence did not hear that Ratvar awoke.")
	TEST_ASSERT(E.descend(FALSE), "Ratvar awakening did not allow a free descent.")
	TEST_ASSERT(QDELETED(E), "The free descent did not delete the Eminence.")
	TEST_ASSERT(isnull(clockwork_eminence), "The free descent left the Eminence current.")
	TEST_ASSERT_EQUAL(A.mind.clockwork_descends_used, 1, "The free descent consumed a normal descent.")

/datum/unit_test/clockwork_w09/descended_body_loyalty/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/datum/role/clockwork/servant/AR = A.mind.GetRole(CLOCKWORK_SERVANT)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	TEST_ASSERT(E.descend(FALSE), "The descent failed.")
	var/obj/item/weapon/implant/loyalty/I = allocate(/obj/item/weapon/implant/loyalty, get_turf(A))
	if(hascall(F, "count_servants"))
		TEST_ASSERT(!AR.on_loyalty_implant(I), "A loyalty implant reported resisting on a converted descended body.")
		TEST_ASSERT(!isclockworkservant(A), "A loyalty implant left the descended body a servant.")

/datum/unit_test/clockwork_w09/spire_destroyed_eject/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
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
	TEST_ASSERT_EQUAL(A.mind.clockwork_descends_used, 0, "A forced ejection used a voluntary descent.")

/datum/unit_test/clockwork_w09/body_destroyed_with_spire/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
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
	if(hascall(F, "count_servants"))
		TEST_ASSERT(isnull(M.GetRole(CLOCKWORK_SERVANT)), "The destroyed body kept its servant role.")
		TEST_ASSERT_EQUAL(count_test_servants(F), 1, "The other servant was lost with the body.")

/datum/unit_test/clockwork_w09/body_destroyed_process/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	var/datum/mind/M = A.mind
	TEST_ASSERT(S in processing_objects, "The occupied spire was not processing.")
	qdel(A)
	S.process()
	TEST_ASSERT(isnull(clockwork_eminence), "The Eminence stayed after its body was destroyed.")
	TEST_ASSERT(QDELETED(E), "The Eminence mob stayed after its body was destroyed.")
	TEST_ASSERT_NULL(S.sealed_body, "The spire kept a destroyed body.")
	TEST_ASSERT_EQUAL(S.icon_state, initial(S.icon_state), "The spire kept its occupied icon.")
	TEST_ASSERT(!(S in processing_objects), "The spire kept processing an empty cradle.")
	TEST_ASSERT(istype(M.current, /mob/dead/observer), "The mind did not become a ghost.")
	if(hascall(F, "count_servants"))
		TEST_ASSERT(isnull(M.GetRole(CLOCKWORK_SERVANT)), "The destroyed body kept its servant role.")

/datum/unit_test/clockwork_w09/ssd_forced_descend/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	E.Logout()
	TEST_ASSERT_NOTNULL(E.ssd_timer, "Logging out did not schedule the ESS timeout.")
	E.ssd_timeout()
	TEST_ASSERT_NULL(clockwork_eminence, "A timed-out Eminence stayed current.")
	TEST_ASSERT(QDELETED(E), "A timed-out Eminence mob was not deleted.")
	TEST_ASSERT_EQUAL(A.mind.current, A, "A timed-out Eminence did not return to its body.")
	TEST_ASSERT(A.stunned >= CLOCK_EMINENCE_DESCEND_STUN, "A timed-out body was not stunned.")
	TEST_ASSERT_EQUAL(A.mind.clockwork_descends_used, 0, "A forced SSD descent used a voluntary descent.")

/datum/unit_test/clockwork_w09/chaplain_banish/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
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

/datum/unit_test/clockwork_w09/recall_once_with_ark/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	E.recall_delay = 0
	TEST_ASSERT(!E.mass_recall(), "A mass recall succeeded without an Ark.")
	var/obj/structure/clockwork/ark/ark = allocate(/obj/structure/clockwork/ark, centre)
	if(get_clockwork_ark())
		TEST_ASSERT(E.can_mass_recall(), "The Eminence could not recall with an Ark.")
		TEST_ASSERT(E.mass_recall(), "The mass recall failed.")
		TEST_ASSERT_EQUAL(E.recalls_used, CLOCK_EMINENCE_RECALLS, "The mass recall count is wrong.")
		TEST_ASSERT_EQUAL(get_turf(B), get_turf(ark), "The servant was not recalled to the Ark.")
		TEST_ASSERT_EQUAL(A.loc, null, "The Eminence's own sealed body was recalled.")
		TEST_ASSERT(!E.mass_recall(), "The Eminence recalled more than CLOCK_EMINENCE_RECALLS times.")

/datum/unit_test/clockwork_w09/escape_objective_after_descent/start()
	var/datum/faction/clockwork/F = make_eminence_faction()
	var/turf/centre = get_test_centre()
	var/obj/structure/clockwork/eminence_spire/S = make_w09_spire(centre)
	var/mob/living/carbon/human/A = make_w09_servant(get_step(centre, EAST), F)
	var/mob/living/carbon/human/B = make_w09_servant(get_step(centre, WEST), F)
	var/mob/camera/eminence/E = ascend_living(S, A, list(A, B))
	TEST_ASSERT_NOTNULL(E, "The living ascension failed.")
	var/datum/objective/clockwork_escape/objective = new
	F.objective_holder.AddObjective(objective, null, F)
	if(hascall(objective, "count_escaped"))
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
		TEST_ASSERT_EQUAL(call(objective, "count_escaped")(), 1, "An ascended servant counted for escape.")
		TEST_ASSERT(E.descend(FALSE), "The Eminence could not descend.")
		TEST_ASSERT_EQUAL(call(objective, "count_escaped")(), 1, "A descended servant outside the shuttle counted for escape.")
		TEST_ASSERT(!objective.IsFulfilled(), "Escape was fulfilled before the descended servant reached the shuttle.")
		A.forceMove(shuttle_turf)
		TEST_ASSERT_EQUAL(call(objective, "count_escaped")(), 2, "A descended servant on the shuttle did not count for escape.")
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
