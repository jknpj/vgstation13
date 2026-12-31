/obj/effect/clockwork_sigil/submission
	name = "ominous sigil"
	desc = "A luminous golden sigil. Something about it really bothers you."
	icon_state = "submission"
	var/mob/living/target = null
	var/conversion_start = 0
	var/ai_progress_start = 0

/obj/effect/clockwork_sigil/submission/New()
	..()
	if(!(src in processing_objects))
		processing_objects += src

/obj/effect/clockwork_sigil/submission/Destroy()
	processing_objects -= src
	target = null
	. = ..()

/obj/effect/clockwork_sigil/submission/on_trigger(mob/living/L)
	if(!L || isclockworkservant(L) || L.stat == DEAD)
		return FALSE
	if(istype(L, /mob/living/silicon/ai))
		if(!(src in processing_objects))
			processing_objects += src
		return FALSE
	if(target && !QDELETED(target))
		return FALSE
	target = L
	conversion_start = world.time
	color = "#AF0AAF"
	if(!(src in processing_objects))
		processing_objects += src
	L.visible_message("<span class='warning'>[src] begins to glow a piercing magenta!</span>", "<span class='sevtug'>You feel something start to invade your mind...</span>")
	return TRUE

/obj/effect/clockwork_sigil/submission/proc/reset_target()
	target = null
	conversion_start = 0
	if(!ai_progress_start)
		color = null

/obj/effect/clockwork_sigil/submission/process()
	var/turf/T = get_turf(src)
	if(!T)
		processing_objects -= src
		return
	var/find_new_target = !target
	if(target)
		if(QDELETED(target) || target.stat == DEAD || isclockworkservant(target) || get_turf(target) != T)
			if(!QDELETED(target) && !isclockworkservant(target) && get_turf(target) != T)
				target.visible_message("<span class='warning'>[src] slowly stops glowing!</span>")
			reset_target()
			find_new_target = TRUE
		else
			var/mob/living/servant = null
			for(var/mob/living/M in range(1, T))
				if(M != target && M.stat != DEAD && isclockworkservant(M))
					servant = M
					break
			if(!servant)
				conversion_start = world.time
			else if(world.time - conversion_start >= CLOCK_SUBMISSION_TIME)
				var/datum/faction/clockwork/faction = get_clockwork_faction()
				if(faction)
					faction.offer_servitude(target, servant, "Sigil of Submission")
				target.visible_message("<span class='warning'>[src] slowly stops glowing!</span>")
				reset_target()
	if(find_new_target)
		for(var/mob/living/M in T)
			if(M.stat == DEAD || isclockworkservant(M) || istype(M, /mob/living/silicon/ai))
				continue
			if(on_trigger(M))
				break

	var/mob/living/silicon/ai/AI = locate(/mob/living/silicon/ai) in T
	if(!AI || isclockworkservant(AI))
		ai_progress_start = 0
		if(!target)
			processing_objects -= src
		return
	var/servants = 0
	for(var/mob/living/M in range(1, T))
		if(M != AI && M.stat != DEAD && isclockworkservant(M))
			servants++
	if(servants < CLOCK_AI_INVOKERS)
		ai_progress_start = 0
		return
	if(!ai_progress_start)
		ai_progress_start = world.time
	if(world.time - ai_progress_start >= CLOCK_AI_CONVERSION_TIME)
		var/datum/faction/clockwork/faction = get_clockwork_faction()
		if(faction)
			var/refusal = faction.can_add_servant(AI, "Sigil of Submission")
			if(refusal)
				for(var/mob/living/M in range(1, T))
					if(M != AI && M.stat != DEAD && isclockworkservant(M))
						to_chat(M, "<span class='warning'>The sigil cannot bind [AI]: [refusal]</span>")
			else
				faction.add_servant(AI, "Sigil of Submission")
		ai_progress_start = 0
		if(!target && isclockworkservant(AI))
			processing_objects -= src
		color = null

/obj/effect/clockwork_sigil/transgression
	name = "dull sigil"
	desc = "A dull, barely-visible golden sigil. It's as though light was carved into the ground."
	icon_state = "transgression"
	var/mob/living/creator = null

/obj/effect/clockwork_sigil/transgression/on_trigger(mob/living/L)
	if(!L || !iscarbon(L) || isclockworkservant(L) || L.stat == DEAD)
		return FALSE
	L.visible_message("<span class='warning'>[src] appears around [L] in a burst of light!</span>", "<span class='userdanger'>The glowing sigil around you holds you in place!</span>")
	add_logs(creator, L, "stunned with a Sigil of Transgression")
	L.Stun(CLOCK_TRANSGRESSION_STUN / CLOCK_LIFE_TICK)
	if(iscultist(L))
		L.Knockdown(CLOCK_TRANSGRESSION_CULTIST_KNOCKDOWN / CLOCK_LIFE_TICK)
	qdel(src)
	return TRUE
