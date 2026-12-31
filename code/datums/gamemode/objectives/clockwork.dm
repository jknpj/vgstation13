/datum/objective/clockwork_escape
	name = "Enlightened Escape"
	explanation_text = "Make sure enough of the Enlightened escape aboard the emergency shuttle or an escape pod."
	flags = FACTION_OBJECTIVE
	var/enlightened_needed = CLOCK_ESCAPE_MIN

/datum/objective/clockwork_escape/PostAppend()
	var/datum/faction/clockwork/F = faction
	if(istype(F))
		enlightened_needed = clamp(max(CLOCK_ESCAPE_MIN, round(F.count_servants() * CLOCK_ESCAPE_PCT / 100)), CLOCK_ESCAPE_MIN, CLOCK_ESCAPE_MAX)
	return TRUE

/datum/objective/clockwork_escape/proc/update_needed()
	var/datum/faction/clockwork/F = faction
	if(!istype(F))
		return
	var/wanted = clamp(round(F.peak_servants * CLOCK_ESCAPE_PCT / 100), CLOCK_ESCAPE_MIN, CLOCK_ESCAPE_MAX)
	if(wanted > enlightened_needed)
		enlightened_needed = wanted

/datum/objective/clockwork_escape/proc/count_escaped()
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
		if(M.escaped_free())
			count++
	return count

/datum/objective/clockwork_escape/IsFulfilled()
	if(..())
		return TRUE
	update_needed()
	return count_escaped() >= enlightened_needed

/datum/objective/clockwork_silicons
	name = "Conversion of Silicons"
	explanation_text = "Convert every silicon on the station to Ratvar's cause."
	flags = FACTION_OBJECTIVE

/datum/objective/clockwork_silicons/proc/count_silicons()
	var/converted = 0
	var/tracked = 0
	var/datum/faction/clockwork/F = faction
	if(!istype(F))
		return list(converted, tracked)
	for(var/datum/clockwork_silicon_record/rec in F.tracked_silicons)
		tracked++
		var/ok = FALSE
		if(rec.destroyed)
			ok = rec.died_as_servant
		else
			var/mob/living/silicon/S = rec.silicon
			if(S && !QDELETED(S))
				ok = isclockworkservant(S) ? TRUE : FALSE
			else
				ok = rec.died_as_servant
		if(ok)
			converted++
	return list(converted, tracked)

/datum/objective/clockwork_silicons/IsFulfilled()
	if(..())
		return TRUE
	var/list/results = count_silicons()
	return results[2] == 0 || results[1] >= results[2]

/datum/objective/target/clockwork_harvest
	name = "Harvest <targets>"
	flags = FACTION_OBJECTIVE
	auto_target = FALSE
	var/list/datum/mind/targets = list()

/datum/objective/target/clockwork_harvest/PostAppend()
	var/list/possible = list()
	for(var/datum/mind/M in ticker.minds)
		if(!M || !M.current || M.current.stat == DEAD)
			continue
		if(!M.current.client)
			continue
		if(!ishuman(M.current))
			continue
		if(M.current.z == map.zCentcomm)
			continue
		if(!M.assigned_role || M.assigned_role == "MODE" || M.assigned_role == "Chaplain")
			continue
		if(M.GetRole(CLOCKWORK_SERVANT))
			continue
		possible += M
	for(var/i = 1 to CLOCK_HARVEST_TARGETS)
		if(!possible.len)
			break
		var/datum/mind/M = pick(possible)
		possible -= M
		targets += M
	if(!targets.len)
		return FALSE
	format_explanation()
	return TRUE

/datum/objective/target/clockwork_harvest/format_explanation()
	var/list/names = list()
	for(var/datum/mind/M in targets)
		var/mob/Mmob = M.current
		names += "[Mmob ? Mmob.real_name : M.name], the [M.assigned_role]"
	explanation_text = "Harvest the minds of [english_list(names)] for Ratvar."

/datum/objective/target/clockwork_harvest/proc/count_harvested()
	var/count = 0
	for(var/datum/mind/M in targets)
		if(is_held_by_ratvar(M))
			count++
	return count

/datum/objective/target/clockwork_harvest/IsFulfilled()
	if(..())
		return TRUE
	if(!targets.len)
		return FALSE
	return count_harvested() >= targets.len
