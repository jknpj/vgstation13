/datum/faction/clockwork
	name = "Servants of Ratvar"
	ID = CLOCKWORK
	initial_role = CLOCKWORK_SERVANT
	late_role = CLOCKWORK_SERVANT
	required_pref = CLOCKWORK_SERVANT
	desc = "The servants of Ratvar, the Clockwork Justiciar, who build in brass and gather the components of their sleeping god."
	initroletype = /datum/role/clockwork/servant
	roletype = /datum/role/clockwork/servant
	logo_state = "clockwork-logo"
	hud_icons = list("clockwork-logo")
	default_admin_voice = "Ratvar"
	admin_voice_style = "radio"
	stat_datum_type = /datum/stat/faction/clockwork

	var/list/pool = list()
	var/list/structures = list()
	var/list/constructs = list()
	var/list/tracked_silicons = list()
	var/list/components_spent = list()
	var/cached_cv = 0
	var/peak_cv = 0
	var/cap_value = CLOCK_CAP_MIN
	var/peak_servants = 0
	var/list/pending_offers = list()
	var/highest_tier = CLOCK_TIER_DRIVER
	var/list/unlocked_tiers = list(CLOCK_TIER_DRIVER)
	var/ai_converted = FALSE
	var/ai_destroyed = FALSE
	var/ratvar_awoken = FALSE
	var/ark_state = null
	var/ark_z = null
	var/list/claimed_areas = list()

/datum/faction/clockwork/proc/on_clockwork_ratvar_awakens()
	ratvar_awoken = TRUE

/datum/faction/clockwork/proc/on_clockwork_ark_state(state, new_z)
	ark_state = state
	if(!isnull(new_z))
		ark_z = new_z

/datum/faction/clockwork/check_win()
	return clockwork_ratvar_round_end_ready ? TRUE : FALSE

/datum/faction/clockwork/proc/hierophant_send(mob/speaker, message)
	if(!message)
		return
	var/source = "Ratvar"
	if(speaker)
		source = speaker.real_name ? speaker.real_name : speaker.name
	var/rendered = "<span class='brass'><b>[source]</b> transmits over the Hierophant: \"[message]\"</span>"
	var/list/delivered = list()
	for(var/datum/role/R in members)
		var/mob/recipient = null
		if(istype(R, /datum/role/clockwork/servant))
			var/datum/role/clockwork/servant/S = R
			if(S.ascended)
				recipient = S.antag ? S.antag.current : null
			else if(S.slab && isliving(S.slab.loc))
				recipient = S.slab.loc
			else if(S.antag)
				recipient = S.antag.current
		else if(istype(R, /datum/role/clockwork/eminence))
			recipient = R.antag ? R.antag.current : null
		if(recipient)
			to_chat(recipient, rendered)
			delivered += recipient
	return delivered

/datum/faction/clockwork/proc/on_clockwork_area_claimed(var/area/A, var/claimed)
	if(!A)
		return
	if(claimed)
		claimed_areas |= A
	else
		claimed_areas -= A

/datum/faction/clockwork/New()
	..()
	register_event(/event/clockwork_ratvar_awakens, src, nameof(src::on_clockwork_ratvar_awakens()))
	register_event(/event/clockwork_ark_state, src, nameof(src::on_clockwork_ark_state()))
	register_event(/event/clockwork_area_claimed, src, nameof(src::on_clockwork_area_claimed()))
	clockwork_claim_setup(src)

/datum/faction/clockwork/Destroy()
	clockwork_claim_shutdown(src)
	return ..()

/datum/faction/clockwork/OnPostSetup()
	..()
	update_cap()
	update_peak_servants()
	update_silicon_tracking()
	station_cv()
	if(objective_holder.objectives.len)
		AnnounceObjectives()

/datum/faction/clockwork/forgeObjectives()
	AppendObjective(/datum/objective/clockwork_escape)
	AppendObjective(/datum/objective/clockwork_silicons)
	AppendObjective(/datum/objective/target/clockwork_harvest)

/datum/faction/clockwork/process()
	..()
	update_cap()
	update_peak_servants()
	update_silicon_tracking()
	station_cv()
	for(var/tier = CLOCK_TIER_SCRIPT to CLOCK_TIER_JUDGEMENT)
		tier_unlocked(tier)
	clockwork_claim_process()

/datum/faction/clockwork/proc/update_cap()
	var/living = 0
	for(var/mob/M in player_list)
		if(istype(M, /mob/new_player))
			continue
		if(M.stat != DEAD)
			living++
	var/new_cap = clamp(round(living / CLOCK_CAP_DIVISOR), CLOCK_CAP_MIN, CLOCK_CAP_MAX)
	if(new_cap > cap_value)
		cap_value = new_cap

/datum/faction/clockwork/proc/update_peak_servants()
	var/current = count_servants()
	if(current > peak_servants)
		peak_servants = current

/datum/faction/clockwork/proc/count_servants()
	var/total = 0
	for(var/datum/role/R in members)
		if(!istype(R, /datum/role/clockwork/servant))
			continue
		var/datum/role/clockwork/servant/S = R
		if(S.ascended)
			total++
			continue
		var/mob/M = S.antag ? S.antag.current : null
		if(M && M.is_clockwork_construct())
			continue
		if(isliving(M) && !M.isDead())
			total++
	return total

/datum/faction/clockwork/proc/update_silicon_tracking()
	var/list/current = list()
	for(var/mob/living/silicon/ai/AI in ai_list)
		current += AI
	for(var/mob/living/silicon/robot/R in cyborg_list)
		current += R
	for(var/mob/living/silicon/S in current)
		if(!S || QDELETED(S) || S.isDead() || isMoMMI(S) || S.z != map.zMainStation)
			continue
		var/found = FALSE
		for(var/datum/clockwork_silicon_record/rec in tracked_silicons)
			if(rec.silicon == S)
				found = TRUE
				break
		if(found)
			continue
		var/datum/clockwork_silicon_record/rec = new
		rec.silicon = S
		rec.is_ai = isAI(S)
		tracked_silicons += rec
	for(var/datum/clockwork_silicon_record/rec in tracked_silicons)
		var/mob/living/silicon/S = rec.silicon
		if(!S || QDELETED(S))
			if(!rec.destroyed)
				rec.destroyed = TRUE
				rec.died_as_servant = rec.last_servant
				if(rec.is_ai)
					ai_destroyed = TRUE
			continue
		if(S.isDead())
			if(!rec.destroyed)
				rec.destroyed = TRUE
				rec.died_as_servant = isclockworkservant(S) ? TRUE : FALSE
				if(rec.is_ai)
					ai_destroyed = TRUE
			continue
		rec.last_servant = isclockworkservant(S) ? TRUE : FALSE
		if(rec.is_ai && rec.last_servant)
			ai_converted = TRUE

/datum/faction/clockwork/IsSuccessful()
	return ratvar_awoken || stage == FACTION_VICTORY || ..()
