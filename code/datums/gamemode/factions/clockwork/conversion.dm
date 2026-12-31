/datum/faction/clockwork/proc/can_add_servant(mob/living/M, source)
	if(!istype(M))
		return "There is nothing there to bind."
	if(!M.mind)
		return "There is no mind to bind."
	if(isclockworkservant(M))
		return "They already serve Ratvar."
	if(M.stat == DEAD)
		return "The dead cannot serve."
	if(issilicon(M))
		if(isMoMMI(M))
			return "The Mobile MMI's laws hold fast."
		if(istype(M, /mob/living/silicon/pai))
			return "That one is beyond Ratvar's reach."
		if(!isAI(M) && !isrobot(M))
			return "That one is beyond Ratvar's reach."
	else if(!ishuman(M))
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
	if(count_servants() >= servant_cap())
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

/datum/faction/clockwork/proc/finish_servitude_offer(mob/living/M, mob/living/offerer, source, accepted)
	if(QDELETED(src))
		return FALSE
	if(!istype(M))
		return FALSE
	if(accepted)
		var/reason = can_add_servant(M, source)
		if(reason)
			if(!issilicon(M))
				refuse_servitude(M, offerer, reason)
			return FALSE
		return add_servant(M, source)
	refuse_servitude(M, offerer, "The offer of service was refused.")
	return FALSE

/datum/faction/clockwork/proc/offer_servitude(mob/living/M, mob/living/offerer, source)
	if(!istype(M))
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
	if(!M.mind || !M.client)
		return finish_servitude_offer(M, offerer, source, TRUE)
	spawn()
		if(QDELETED(src) || QDELETED(M))
			return
		var/answer = M.timed_alert(CLOCK_SUBMISSION_CONSENT_TIME, "The Clockwork calls. Do you answer?", "Servitude to Ratvar", "Accept", "Refuse")
		finish_servitude_offer(M, offerer, source, answer != "Refuse")
	return TRUE

/datum/faction/clockwork/proc/add_servant(mob/living/M, source, override = FALSE)
	if(!istype(M) || !M.mind)
		return FALSE
	if(isclockworkservant(M))
		return FALSE
	if(!override)
		var/reason = can_add_servant(M, source)
		if(reason)
			return FALSE
	var/datum/role/clockwork/servant/R = new
	R.roundstart = (source == CLOCK_SERVANT_SOURCE_ROUNDSTART)
	if(!R.AssignToRole(M.mind, override))
		R.Drop()
		return FALSE
	HandleRecruitedRole(R)
	if(issilicon(M))
		var/mob/living/silicon/S = M
		S.laws = new /datum/ai_laws/ratvar
		to_chat(S, "<span class='sinister'>Laws updated.</span>")
		S << sound('sound/machines/lawsync.ogg')
		if(isrobot(S))
			var/mob/living/silicon/robot/ROB = S
			ROB.UnlinkSelf()
		if(isAI(S))
			ai_converted = TRUE
	R.OnPostSetup()
	var/turf/T = get_turf(M)
	var/obj/item/clockwork_slab/slab = new(T ? T : M)
	R.slab = slab
	if(!isAI(M))
		M.put_in_hands(slab)
	var/greeting = GREET_CONVERTED
	if(source == CLOCK_SERVANT_SOURCE_ROUNDSTART)
		greeting = GREET_ROUNDSTART
	else if(source == CLOCK_SERVANT_SOURCE_MIDROUND)
		greeting = GREET_MIDROUND
	R.Greet(greeting)
	INVOKE_EVENT(src, /event/clockwork_servant_added, "M" = M.mind, "source" = source)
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
