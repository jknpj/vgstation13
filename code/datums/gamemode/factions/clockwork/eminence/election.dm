/datum/action/clockwork_eminence_vote
	name = "Vote for the Eminence"
	desc = "Vote for who should lead the servants of Ratvar."
	button_icon = CLOCK_EMINENCE_ACTION_ICON
	icon_icon = CLOCK_EMINENCE_ACTION_ICON
	button_icon_state = CLOCK_EMINENCE_VOTE_ICON
	background_icon_state = CLOCK_EMINENCE_ACTION_BG
	var/obj/structure/clockwork/eminence_spire/spire = null

/datum/action/clockwork_eminence_vote/IsAvailable()
	if(!..())
		return FALSE
	return spire && !QDELETED(spire) && spire.election_open && isliving(owner) && isclockworkservant(owner)

/datum/action/clockwork_eminence_vote/Trigger()
	if(!IsAvailable())
		return FALSE
	spire.open_vote_menu(owner)
	return TRUE

/datum/recruiter/eminence
	var/obj/structure/clockwork/eminence_spire/eminence_spire = null

/datum/recruiter/eminence/New(var/atom/_subject)
	..()
	if(istype(_subject, /obj/structure/clockwork/eminence_spire))
		eminence_spire = _subject

/datum/recruiter/eminence/Destroy()
	eminence_spire = null
	return ..()

/datum/recruiter/eminence/request_player()
	if(!eminence_spire)
		return
	currently_querying = list()
	searching = TRUE
	var/list/active_candidates = get_active_candidates(role)
	for(var/mob/dead/observer/O in active_candidates)
		if(!check_observer(O))
			continue
		if(eminence_spire.nominate(O))
			currently_querying |= O
		recruiting_player(O)
	for(var/mob/dead/observer/O in dead_mob_list - active_candidates)
		if(!check_observer(O))
			continue
		nonrecruiting_player(O)

/datum/recruiter/eminence/volunteer(var/mob/dead/observer/O)
	if(!searching || !istype(O) || !eminence_spire)
		return
	if(!check_observer(O))
		to_chat(O, "<span class='warning'>You cannot be [display_name].</span>")
		return
	if(O in currently_querying)
		if(eminence_spire.withdraw_candidate(O))
			currently_querying -= O
			to_chat(O, "<span class='notice'>Removed from registration list.</span>")
	else
		if(eminence_spire.nominate(O))
			currently_querying += O
			to_chat(O, "<span class='notice'>Added to registration list.</span>")

/obj/structure/clockwork/eminence_spire/proc/open_election(mob/living/opener)
	if(QDELETED(src) || QDELETED(opener) || !isliving(opener) || !opener.mind)
		return FALSE
	if(!isclockworkservant(opener) || opener.stat != CONSCIOUS || get_dist(opener, src) > 1)
		return FALSE
	if(election_open || awaiting_ascension || sealed_body || channeling)
		return FALSE
	if(clockwork_eminence && !QDELETED(clockwork_eminence))
		return FALSE
	if(clockwork_eminence)
		clockwork_eminence = null
	if(world.time < next_election_at)
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return FALSE
	if(clockwork_eminence_round_faction != faction)
		clockwork_eminence_round_faction = faction
		clockwork_eminence_elections_used = 0
	if(clockwork_eminence_elections_used >= CLOCK_EMINENCE_ELECTIONS)
		return FALSE
	clockwork_eminence_elections_used++
	election_open = TRUE
	election_opener = opener
	candidates = list()
	votes = list()
	winner_mind = null
	winner_name = ""
	remove_vote_actions()
	for(var/datum/role/R in faction.members)
		if(!istype(R, /datum/role/clockwork/servant))
			continue
		var/mob/M = R.antag ? R.antag.current : null
		if(!isliving(M) || !isclockworkservant(M))
			continue
		var/datum/action/clockwork_eminence_vote/vote_action = new
		vote_action.spire = src
		vote_action.Grant(M)
		vote_actions += vote_action
	recruiter = new /datum/recruiter/eminence(src)
	recruiter.role = ROLE_MINOR
	recruiter.jobban_roles = list(ROLE_MINOR)
	recruiter.display_name = "Eminence"
	recruiter.player_volunteering = new /callback(src, nameof(src::recruiter_volunteering()))
	recruiter.player_not_volunteering = new /callback(src, nameof(src::recruiter_not_volunteering()))
	if(election_timer)
		deltimer(election_timer)
	election_timer = addtimer(new /callback(src, nameof(src::finish_election())), CLOCK_EMINENCE_VOTE_TIME, TIMER_STOPPABLE)
	recruiter.request_player()
	faction.announce_to_servants(opener, "An election for the Eminence has begun! Servants may vote and nominate themselves at the spire.", 'sound/machines/clockcult/eminence_selected.ogg')
	return TRUE

/obj/structure/clockwork/eminence_spire/proc/recruiter_volunteering(mob/dead/observer/player, controls)
	if(player)
		to_chat(player, "<span class='recruit'>You are on the ballot for the Eminence. ([controls])</span>")

/obj/structure/clockwork/eminence_spire/proc/recruiter_not_volunteering(mob/dead/observer/player, controls)
	if(player)
		to_chat(player, "<span class='recruit'>The servants of Ratvar are electing an Eminence. ([controls])</span>")

/obj/structure/clockwork/eminence_spire/proc/nominate(mob/candidate)
	if(QDELETED(src) || !election_open || !candidate)
		return FALSE
	if(candidate in candidates)
		return FALSE
	if(istype(candidate, /mob/dead/observer))
		if(!candidate.key)
			return FALSE
		candidates += candidate
		return TRUE
	if(!ishuman(candidate))
		return FALSE
	if(!isclockworkservant(candidate))
		return FALSE
	if(candidate.stat != CONSCIOUS || candidate.restrained())
		return FALSE
	if(get_dist(candidate, src) > 1)
		return FALSE
	candidates += candidate
	return TRUE

/obj/structure/clockwork/eminence_spire/proc/withdraw_candidate(mob/candidate)
	if(!(candidate in candidates))
		return FALSE
	candidates -= candidate
	for(var/datum/mind/voter_mind in votes)
		if(votes[voter_mind] == candidate)
			votes -= voter_mind
	return TRUE

/obj/structure/clockwork/eminence_spire/proc/cast_vote(mob/living/voter, mob/candidate)
	if(QDELETED(src) || !election_open || !isliving(voter) || !voter.mind)
		return FALSE
	if(voter.stat != CONSCIOUS || !isclockworkservant(voter))
		return FALSE
	if(!(candidate in candidates))
		return FALSE
	votes[voter.mind] = candidate
	return TRUE

/obj/structure/clockwork/eminence_spire/proc/open_vote_menu(mob/living/voter)
	if(QDELETED(src) || !election_open || !isliving(voter) || !voter.mind)
		return FALSE
	if(!isclockworkservant(voter) || !candidates.len)
		return FALSE
	var/list/options = candidates.Copy()
	var/mob/chosen = input(voter, "Who should lead the servants of Ratvar?", "Eminence Election") as null|anything in options
	if(QDELETED(src) || !election_open || !chosen || !(chosen in candidates))
		return FALSE
	return cast_vote(voter, chosen)

/obj/structure/clockwork/eminence_spire/proc/remove_vote_actions()
	if(vote_actions)
		for(var/datum/action/A in vote_actions)
			if(!QDELETED(A))
				qdel(A)
	vote_actions = list()

/obj/structure/clockwork/eminence_spire/proc/finish_election()
	if(QDELETED(src))
		return FALSE
	if(election_timer)
		deltimer(election_timer)
		election_timer = null
	if(!election_open)
		return FALSE
	election_open = FALSE
	QDEL_NULL(recruiter)
	remove_vote_actions()
	for(var/mob/M in candidates.Copy())
		if(QDELETED(M))
			candidates -= M
		else if(istype(M, /mob/dead/observer))
			if(!M.key)
				candidates -= M
		else if(istype(M, /mob/living/carbon/human))
			if(!isclockworkservant(M) || M.stat == DEAD)
				candidates -= M
		else
			candidates -= M
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	var/total = 0
	if(faction)
		for(var/datum/role/clockwork/servant/R in faction.members)
			if(R.ascended)
				total++
				continue
			var/mob/SM = R.antag ? R.antag.current : null
			if(isliving(SM) && !SM.isDead())
				total++
	var/mob/winner = null
	if(faction && total > 0 && candidates.len)
		var/needed = ceil(total * CLOCK_EMINENCE_VOTE_PCT / 100)
		var/list/tally = list()
		for(var/datum/mind/voter_mind in votes)
			if(!voter_mind)
				continue
			var/mob/voter_mob = voter_mind.current
			if(!isliving(voter_mob) || voter_mob.isDead() || !isclockworkservant(voter_mob))
				continue
			var/mob/chosen = votes[voter_mind]
			if(!(chosen in candidates))
				continue
			tally[chosen] = (tally[chosen] || 0) + 1
		var/highest = 0
		var/tied = FALSE
		for(var/mob/C in tally)
			var/count = tally[C]
			if(count > highest)
				highest = count
				winner = C
				tied = FALSE
			else if(count == highest && count > 0)
				tied = TRUE
		if(highest < needed || tied)
			winner = null
	if(winner && istype(winner, /mob/dead/observer))
		if(create_ghost_eminence(winner))
			candidates = list()
			votes = list()
			election_opener = null
			return TRUE
		winner = null
	if(winner && istype(winner, /mob/living/carbon/human))
		winner_mind = winner.mind
		winner_name = winner.real_name || winner.name
		awaiting_ascension = TRUE
		ascend_retries_left = CLOCK_EMINENCE_ASCEND_RETRIES
		candidates = list()
		votes = list()
		if(faction)
			faction.announce_to_servants(election_opener, "[winner_name] has been chosen as the Eminence! They must now channel at the spire.", 'sound/machines/clockcult/eminence_selected.ogg')
		return TRUE
	winner_mind = null
	winner_name = ""
	awaiting_ascension = FALSE
	next_election_at = world.time + CLOCK_EMINENCE_REELECT_COOLDOWN
	candidates = list()
	votes = list()
	if(faction)
		faction.announce_to_servants(election_opener, "The servants did not choose an Eminence.")
	election_opener = null
	return FALSE

/obj/structure/clockwork/eminence_spire/proc/create_ghost_eminence(mob/dead/observer/ghost)
	if(QDELETED(src) || !istype(ghost) || QDELETED(ghost) || !ghost.key)
		return FALSE
	if(clockwork_eminence && !QDELETED(clockwork_eminence))
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return FALSE
	var/turf/T = get_turf(src)
	if(!T)
		return FALSE
	var/ghost_key = ghost.key
	var/mob/camera/eminence/E = new(T)
	E.body = null
	E.spire = src
	E.clockwork_faction = faction
	E.release_turf = T
	var/datum/mind/M = new /datum/mind(ghost_key)
	M.name = ghost.real_name || ghost.name || "Eminence"
	M.current = E
	E.mind = M
	var/datum/role/clockwork/eminence/R = new(M, faction, CLOCKWORK_EMINENCE)
	if(!R || QDELETED(R) || R.antag != M)
		if(R && !QDELETED(R))
			R.Drop()
		E.mind = null
		M.current = null
		qdel(E)
		return FALSE
	R.eminence = E
	clockwork_eminence = E
	E.setup_eminence()
	E.key = ghost_key
	INVOKE_EVENT(faction, /event/clockwork_eminence_changed, E, FALSE)
	faction.announce_to_servants(E, "[M.name] has ascended into the Eminence!", 'sound/machines/clockcult/eminence_selected.ogg')
	log_game("[ghost_key] became the Eminence.")
	message_admins("[ghost_key] became the Eminence.")
	return TRUE
