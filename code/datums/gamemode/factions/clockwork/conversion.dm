/datum/faction/clockwork/proc/can_add_servant(mob/living/M, source)
	if(!istype(M))
		return "There is nothing there to bind."
	if(!M.mind)
		return "There is no mind to bind."
	if(isclockworkservant(M))
		return "They already serve Ratvar."
	if(M.stat == DEAD)
		return "The dead cannot serve."
	var/is_construct = M.is_clockwork_construct()
	if(issilicon(M))
		if(!is_construct)
			if(isMoMMI(M))
				return "The Mobile MMI's laws hold fast."
			if(istype(M, /mob/living/silicon/pai))
				return "That one is beyond Ratvar's reach."
			if(!isAI(M) && !isrobot(M))
				return "That one is beyond Ratvar's reach."
	else if(!ishuman(M) && !is_construct)
		return "Only the crew and their machines may serve Ratvar."
	if(iscultist(M))
		return "Nar-Sie's blood marks them."
	if(M.mind.assigned_role == "Chaplain" || M.mind.role_alt_title == "Chaplain")
		return "The Chaplain's faith shields them."
	if(M.is_loyalty_implanted())
		return "A loyalty implant drowns out the Clockwork's call."
	if(jobban_isbanned(M, CLOCKWORK_SERVANT) || isantagbanned(M))
		return "They are barred from serving Ratvar."
	if(M.mind.GetRole(MALF))
		return "A malfunctioning intelligence cannot serve."
	if(isrevhead(M))
		return "A revolutionary leader cannot serve."
	if(is_construct)
		if(!(M in constructs) && construct_slots_left() <= 0)
			return "There is no room for another construct."
	else if(count_servants() >= servant_cap())
		return "There is no room among the Enlightened."
	return null

/datum/faction/clockwork/proc/refuse_servitude(mob/living/M, mob/living/offerer, reason)
	if(!istype(M))
		return
	if(offerer && offerer != M)
		to_chat(offerer, "<span class='warning'>[reason]</span>")
	if(!iscarbon(M) || M.isDead() || isclockworkservant(M))
		return
	M.Stun(CLOCK_SUBMISSION_REFUSAL_BIND)
	M.Knockdown(CLOCK_SUBMISSION_REFUSAL_BIND)
	M.Silent(CLOCK_SUBMISSION_REFUSAL_BIND)
	M.visible_message("<span class='warning'>Brass light closes around [M]!</span>", "<span class='danger'>The brass light closes around you and holds you fast.</span>")

/datum/faction/clockwork/proc/prompt_servitude(mob/living/M, source)
	return tgui_alert(M, "The Clockwork calls. Do you answer?", "Servitude to Ratvar", list("Accept", "Refuse"), CLOCK_SUBMISSION_CONSENT_TIME)

/datum/faction/clockwork/proc/resolve_servitude_offer(mob/living/M, answer)
	if(QDELETED(src) || !istype(M))
		return FALSE
	var/list/offer = pending_offers[M]
	if(!offer)
		return FALSE
	pending_offers -= M
	var/source = offer["source"]
	var/mob/living/offerer = offer["offerer"]
	var/turf/start_turf = offer["turf"]
	var/turf/now_turf = get_turf(M)
	if(start_turf && (!now_turf || now_turf.z != start_turf.z || get_dist(now_turf, start_turf) > 1))
		if(offerer && offerer != M)
			to_chat(offerer, "<span class='warning'>They have left the sigil.</span>")
		return FALSE
	if(answer == "Refuse")
		refuse_servitude(M, offerer, "The offer of service was refused.")
		return FALSE
	var/reason = can_add_servant(M, source)
	if(reason)
		if(!issilicon(M))
			refuse_servitude(M, offerer, reason)
		else if(offerer)
			to_chat(offerer, "<span class='warning'>[reason]</span>")
		return FALSE
	return add_servant(M, source)

/datum/faction/clockwork/proc/offer_servitude(mob/living/M, mob/living/offerer, source)
	if(!istype(M))
		return FALSE
	if(pending_offers[M])
		return FALSE
	var/reason = can_add_servant(M, source)
	if(reason)
		if(!issilicon(M))
			refuse_servitude(M, offerer, reason)
		else if(offerer)
			to_chat(offerer, "<span class='warning'>[reason]</span>")
		return FALSE
	if(issilicon(M))
		return add_servant(M, source)
	if(!M.mind)
		return FALSE
	pending_offers[M] = list("offerer" = offerer, "source" = source, "turf" = get_turf(M))
	if(!M.client)
		return resolve_servitude_offer(M, prompt_servitude(M, source))
	spawn()
		if(QDELETED(src))
			return
		if(QDELETED(M))
			pending_offers -= M
			return
		var/answer = prompt_servitude(M, source)
		if(QDELETED(src))
			return
		if(QDELETED(M))
			pending_offers -= M
			return
		resolve_servitude_offer(M, answer)
	return TRUE

/datum/faction/clockwork/proc/add_servant(mob/living/M, source, override = FALSE)
	if(!istype(M) || !M.mind)
		return FALSE
	if(isclockworkservant(M))
		return TRUE
	if(!override)
		var/reason = can_add_servant(M, source)
		if(reason)
			return FALSE
	var/datum/role/clockwork/servant/R = new
	R.roundstart = (source == CLOCK_SERVANT_SOURCE_ROUNDSTART)
	R.greeting = GREET_CONVERTED
	if(source == CLOCK_SERVANT_SOURCE_ROUNDSTART)
		R.greeting = GREET_ROUNDSTART
	else if(source == CLOCK_SERVANT_SOURCE_MIDROUND)
		R.greeting = GREET_MIDROUND
	if(!R.AssignToRole(M.mind, override))
		R.Drop()
		return FALSE
	HandleRecruitedRole(R)
	R.OnPostSetup()
	var/event_source = CLOCK_SERVANT_SOURCE_CONVERTED
	if(override || source == CLOCK_SERVANT_SOURCE_ADMIN)
		event_source = CLOCK_SERVANT_SOURCE_ADMIN
	else if(source == CLOCK_SERVANT_SOURCE_ROUNDSTART)
		event_source = CLOCK_SERVANT_SOURCE_ROUNDSTART
	INVOKE_EVENT(src, /event/clockwork_servant_added, "M" = M.mind, "source" = event_source)
	update_peak_servants()
	if(isAI(M))
		var/mob/living/silicon/ai/AI = M
		for(var/mob/living/silicon/robot/ROB in AI.connected_robots.Copy())
			if(!add_servant(ROB, source))
				ROB.UnlinkSelf()
	return TRUE

/datum/faction/clockwork/proc/remove_servant(datum/mind/M, reason)
	if(!M)
		return
	var/datum/role/clockwork/servant/R = M.GetRole(CLOCKWORK_SERVANT)
	if(!R)
		return
	INVOKE_EVENT(src, /event/clockwork_servant_removed, "M" = M, "reason" = reason)
	R.Drop()
