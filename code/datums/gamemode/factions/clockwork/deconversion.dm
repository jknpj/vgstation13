/datum/role/clockwork/servant/proc/add_doubt(amount)
	if(amount <= 0)
		return 0
	var/added = min(amount, max(0, CLOCK_HOLY_DOUBT_MAX - doubt))
	doubt += added
	if(doubt >= CLOCK_HOLY_DOUBT_MAX && !roundstart)
		var/datum/faction/clockwork/F = faction
		if(F)
			F.remove_servant(antag, "holy water")
	return added

/datum/role/clockwork/servant/on_loyalty_implant(obj/item/weapon/implant/I)
	if(!antag)
		return FALSE
	if(roundstart)
		return TRUE
	var/mob/M = antag.current
	if(!M || M.isDead())
		return FALSE
	to_chat(M, "<span class='danger'>The implant burns the brass song out of your mind.</span>")
	var/datum/faction/clockwork/F = faction
	if(F)
		F.remove_servant(antag, "loyalty implant")
	return FALSE

/datum/role/clockwork/servant/handle_splashed_reagent(reagent_id, method, volume)
	if(reagent_id != HOLYWATER)
		return
	var/mob/living/H = antag?.current
	if(!istype(H))
		return
	if(doubt < CLOCK_HOLY_DOUBT_MAX)
		H.eye_blurry = max(H.eye_blurry, CLOCK_HOLY_WEAKEN_TIME)
		H.Dizzy(CLOCK_HOLY_WEAKEN_TIME)
		H.stuttering = max(H.stuttering, CLOCK_HOLY_WEAKEN_TIME)
		H.Jitter(CLOCK_HOLY_WEAKEN_TIME)
		to_chat(H, "<span class='danger'>The cold touch of holy water makes your head spin.</span>")
	var/doubt_amount = volume * CLOCK_HOLY_DOUBT_PER_UNIT
	var/datum/religion/religion = get_clockwork_religion()
	if(religion)
		doubt_amount = religion.on_clockwork_doubt(H, doubt_amount)
	add_doubt(doubt_amount)

/datum/role/clockwork/servant/process()
	if(!antag)
		return
	var/mob/living/M = antag.current
	if(issilicon(M))
		var/mob/living/silicon/S = M
		var/datum/faction/clockwork/F = faction
		if(S.laws && !istype(S.laws, /datum/ai_laws/ratvar) && F)
			F.remove_servant(antag, "laws changed")
