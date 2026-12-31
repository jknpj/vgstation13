/datum/clockwork_sevtug_overclock
	var/mob/living/target
	var/timer_id
	var/active = TRUE

/datum/clockwork_sevtug_overclock/New(mob/living/target)
	if(!target)
		qdel(src)
		return
	src.target = target
	target.movement_speed_modifier *= CLOCK_SEVTUG_OVERCLOCK_SLOW
	timer_id = addtimer(new /callback(src, nameof(src::expire())), CLOCK_SEVTUG_OVERCLOCK_TIME, TIMER_STOPPABLE)

/datum/clockwork_sevtug_overclock/proc/expire()
	if(!active)
		return
	active = FALSE
	if(target && !QDELETED(target))
		target.movement_speed_modifier /= CLOCK_SEVTUG_OVERCLOCK_SLOW
	target = null
	qdel(src)

/datum/clockwork_sevtug_overclock/Destroy()
	deltimer(timer_id)
	timer_id = null
	if(active)
		active = FALSE
		if(target && !QDELETED(target))
			target.movement_speed_modifier /= CLOCK_SEVTUG_OVERCLOCK_SLOW
	target = null
	return ..()

/proc/is_clockwork_harvest_target(mob/living/H)
	if(!ishuman(H) || !H.mind)
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction || !faction.objective_holder)
		return FALSE
	for(var/datum/objective/O in faction.objective_holder.objectives)
		if(!istype(O, /datum/objective/target/clockwork_harvest))
			continue
		var/datum/objective/target/clockwork_harvest/harvest = O
		if(islist(harvest.targets) && (H.mind in harvest.targets))
			return TRUE
	return FALSE

/mob/living/simple_animal/hostile/clockwork/general/sevtug
	name = "Sevtug, the Formless Pariah"
	icon_state = "sevtug"
	icon_living = "sevtug"
	icon_dead = "sevtug"
	health = CLOCK_GENERAL_HEALTH_PATHETIC
	maxHealth = CLOCK_GENERAL_HEALTH_PATHETIC
	speed = CLOCK_GENERAL_SPEED_SOLID
	attacktext = "unravels"
	var/haze = FALSE
	var/haze_damage_allowed = FALSE
	var/mob/living/inquisition_target = null
	var/inquisition_timer = null
	var/next_overclock = 0
	var/next_mania = 0

/mob/living/simple_animal/hostile/clockwork/general/sevtug/Destroy()
	if(inquisition_timer)
		deltimer(inquisition_timer)
		inquisition_timer = null
	inquisition_target = null
	if(haze)
		haze = FALSE
		flags &= ~INVULNERABLE
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/sevtug/abilities_blocked()
	if(!haze)
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction && faction.ratvar_awoken)
		return FALSE
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/sevtug/can_ventcrawl()
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/sevtug/verb/ventcrawl()
	set name = "Crawl through Vent"
	set desc = "Enter an air vent and crawl through the pipe system."
	set category = "Object"
	var/pipe = start_ventcrawl()
	if(pipe)
		handle_ventcrawl(pipe)

/mob/living/simple_animal/hostile/clockwork/general/sevtug/ex_act(severity, var/child = null, var/mob/whodunnit)
	if(!haze)
		return ..()
	var/old_flags = flags
	var/old_allow = haze_damage_allowed
	flags &= ~INVULNERABLE
	haze_damage_allowed = TRUE
	..()
	if(!QDELETED(src))
		flags = (flags & ~INVULNERABLE) | (old_flags & INVULNERABLE)
		haze_damage_allowed = old_allow

/mob/living/simple_animal/hostile/clockwork/general/sevtug/reagent_act(id, method, volume)
	if(id == HOLYWATER && volume > 0 && stat != DEAD)
		var/old_allow = haze_damage_allowed
		haze_damage_allowed = TRUE
		adjustBruteLoss(volume * CLOCK_GENERAL_HOLYWATER_DAMAGE)
		haze_damage_allowed = old_allow
		return TRUE
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/sevtug/adjustBruteLoss(damage)
	if(haze && damage > 0 && !haze_damage_allowed)
		return 0
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/sevtug/adjustFireLoss(damage)
	if(haze && damage > 0 && !haze_damage_allowed)
		return 0
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/sevtug/adjustToxLoss(damage)
	if(haze && damage > 0 && !haze_damage_allowed)
		return 0
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/sevtug/adjustOxyLoss(damage)
	if(haze && damage > 0 && !haze_damage_allowed)
		return 0
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/sevtug/adjustBrainLoss(damage)
	if(haze && damage > 0 && !haze_damage_allowed)
		return 0
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/sevtug/attacked_by(obj/item/I, mob/living/user, def_zone, originator = null, crit = FALSE, flavor, force)
	if(haze && user && iscultist(user))
		var/old_allow = haze_damage_allowed
		haze_damage_allowed = TRUE
		var/result = ..()
		haze_damage_allowed = old_allow
		return result
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/sevtug/grant_abilities()
	change_sight(adding = SEE_MOBS)
	add_general_action(new /datum/action/clockwork_general/sevtug_overclock(src))
	add_general_action(new /datum/action/clockwork_general/sevtug_mania(src))
	add_general_action(new /datum/action/clockwork_general/sevtug_haze(src))
	add_general_action(new /datum/action/clockwork_general/sevtug_ventcrawl(src))
	add_general_action(new /datum/action/clockwork_general/sevtug_geis(src))
	add_general_action(new /datum/action/clockwork_general/sevtug_inquisition(src))

/mob/living/simple_animal/hostile/clockwork/general/sevtug/proc/overclock(mob/living/target)
	if(!manifested || stat == DEAD || !target || QDELETED(target) || target.stat == DEAD)
		return FALSE
	if(world.time < next_overclock)
		return FALSE
	next_overclock = world.time + CLOCK_SEVTUG_OVERCLOCK_COOLDOWN
	target.confused = max(target.confused, max(1, round(CLOCK_SEVTUG_OVERCLOCK_TIME / SSmob.wait)))
	new /datum/clockwork_sevtug_overclock(target)
	target.visible_message("<span class='sevtug'>[src] floods [target]'s mind with static!</span>", "<span class='userdanger'>Your thoughts stall and your limbs slow!</span>")
	add_logs(src, target, "overclocked")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/sevtug/proc/mania_pulse()
	if(!manifested || stat == DEAD)
		return FALSE
	if(world.time < next_mania)
		return FALSE
	next_mania = world.time + CLOCK_SEVTUG_MANIA_COOLDOWN
	visible_message("<span class='sevtug'>[src] pulses with waves of maddening light!</span>")
	for(var/mob/living/L in range(CLOCK_MANIA_RANGE, src))
		if(L.stat == DEAD || isclockworkservant(L))
			continue
		if(L.brainloss < CLOCK_MANIA_BRAIN_CAP)
			L.adjustBrainLoss(min(CLOCK_MANIA_BRAIN_PER_TICK, CLOCK_MANIA_BRAIN_CAP - L.brainloss))
		L.hallucination = max(L.hallucination, CLOCK_SEVTUG_MANIA_HALLUCINATION)
		add_logs(src, L, "affected with Mania Pulse")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/sevtug/proc/toggle_haze()
	if(!manifested || stat == DEAD)
		return FALSE
	if(haze)
		haze = FALSE
		flags &= ~INVULNERABLE
		incorporeal_move = 0
		setDensity(TRUE)
		icon_state = icon_living
		visible_message("<span class='notice'>[src] condenses back into a solid shape.</span>")
	else
		haze = TRUE
		flags |= INVULNERABLE
		incorporeal_move = INCORPOREAL_ETHEREAL
		setDensity(FALSE)
		icon_state = "sevtug_haze"
		visible_message("<span class='sevtug'>[src] dissolves into a purple fog!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/sevtug/proc/sevtug_geis(mob/living/target)
	if(!manifested || stat == DEAD || !target || QDELETED(target) || target == src || target.stat == DEAD)
		return FALSE
	if(!Adjacent(target) || isclockworkservant(target))
		return FALSE
	if(target.find_held_item_by_type(/obj/item/weapon/nullrod))
		to_chat(src, "<span class='warning'>The null rod wards [target] against the Geis.</span>")
		return FALSE
	new /datum/clockwork_geis(target)
	target.visible_message("<span class='sevtug'>[src] binds [target] in a ring of brass light!</span>", "<span class='userdanger'>You are bound by a ring of brass light!</span>")
	var/extracted = FALSE
	var/turf/T = get_turf(src)
	if(is_clockwork_harvest_target(target) && T)
		var/obj/item/device/mmi/posibrain/soul_vessel/V = new(T)
		if(V)
			if(V.extract(target, src, TRUE))
				extracted = TRUE
				add_attacklogs(src, target, "harvested with Geis", admin_warn = FALSE)
			else
				qdel(V)
	if(extracted)
		return TRUE
	target.adjustBrainLoss(CLOCK_SEVTUG_GEIS_BRAIN)
	add_attacklogs(src, target, "burned with Geis", admin_warn = FALSE)
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/sevtug/proc/inquisition(mob/living/target)
	if(!manifested || stat == DEAD || !target || QDELETED(target))
		return FALSE
	change_sight(adding = SEE_MOBS)
	var/datum/mind/M = target.mind
	var/list/roles = list()
	if(M)
		for(var/role_id in M.antag_roles)
			var/datum/role/R = M.antag_roles[role_id]
			if(R && R.name)
				roles += R.name
			else
				roles += role_id
	if(roles.len)
		to_chat(src, "<span class='brass'>[target] is bound to: [english_list(roles)].</span>")
	else
		to_chat(src, "<span class='brass'>[target] carries no other loyalties.</span>")
	if(inquisition_timer)
		deltimer(inquisition_timer)
	inquisition_target = target
	if(client)
		client.eye = target
	inquisition_timer = addtimer(new /callback(src, nameof(src::end_inquisition())), CLOCK_SEVTUG_INQUISITION_TIME, TIMER_STOPPABLE)
	add_logs(src, target, "entered Inquisition")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/sevtug/proc/end_inquisition()
	inquisition_timer = null
	inquisition_target = null
	if(client)
		reset_view()

/datum/action/clockwork_general/sevtug_overclock
	name = "Overclock"
	desc = "Confuse and slow a target's mind and body."
	button_icon_state = "sevtug_overclock"
	cooldown = CLOCK_SEVTUG_OVERCLOCK_COOLDOWN

/datum/action/clockwork_general/sevtug_overclock/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/sevtug/S = get_general()
	if(!S)
		return FALSE
	var/previous_use = begin_use()
	var/mob/living/target = S.select_target(CLOCK_GENERAL_ABILITY_RANGE, FALSE, FALSE)
	if(!can_continue() || !S.overclock(target))
		cancel_use(previous_use)
		return FALSE
	return TRUE

/datum/action/clockwork_general/sevtug_mania
	name = "Mania Pulse"
	desc = "Burst maddening light, bruising nearby minds."
	button_icon_state = "sevtug_mania"
	cooldown = CLOCK_SEVTUG_MANIA_COOLDOWN

/datum/action/clockwork_general/sevtug_mania/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/sevtug/S = get_general()
	if(!S)
		return FALSE
	if(!S.mania_pulse())
		return FALSE
	start_cooldown()
	return TRUE

/datum/action/clockwork_general/sevtug_haze
	name = "Terror Haze"
	desc = "Dissolve into an intangible purple fog."
	button_icon_state = "sevtug_haze"
	ignore_haze = TRUE

/datum/action/clockwork_general/sevtug_haze/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/sevtug/S = get_general()
	if(!S)
		return FALSE
	return S.toggle_haze()

/datum/action/clockwork_general/sevtug_ventcrawl
	name = "Ventcrawl"
	desc = "Crawl into a nearby air vent."
	button_icon_state = "sevtug_ventcrawl"
	ignore_haze = TRUE

/datum/action/clockwork_general/sevtug_ventcrawl/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/sevtug/S = get_general()
	if(!S)
		return FALSE
	var/pipe = S.start_ventcrawl()
	if(!pipe)
		return FALSE
	S.handle_ventcrawl(pipe)
	return TRUE

/datum/action/clockwork_general/sevtug_geis
	name = "Geis"
	desc = "Bind an adjacent non-servant, harvesting a marked target or burning their mind."
	button_icon_state = "sevtug_geis"
	cooldown = CLOCK_SEVTUG_GEIS_COOLDOWN

/datum/action/clockwork_general/sevtug_geis/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/sevtug/S = get_general()
	if(!S)
		return FALSE
	var/previous_use = begin_use()
	var/mob/living/target = S.select_target(1, FALSE, FALSE)
	if(!can_continue() || !S.sevtug_geis(target))
		cancel_use(previous_use)
		return FALSE
	return TRUE

/datum/action/clockwork_general/sevtug_inquisition
	name = "Inquisition"
	desc = "Look through a target's eyes and learn their loyalties."
	button_icon_state = "sevtug_inquisition"
	cooldown = CLOCK_SEVTUG_INQUISITION_TIME

/datum/action/clockwork_general/sevtug_inquisition/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/sevtug/S = get_general()
	if(!S)
		return FALSE
	var/previous_use = begin_use()
	var/mob/living/target = S.select_target(CLOCK_GENERAL_ABILITY_RANGE, FALSE, FALSE)
	if(!can_continue() || !S.inquisition(target))
		cancel_use(previous_use)
		return FALSE
	return TRUE
