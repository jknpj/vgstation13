var/global/datum/clockwork_strike_tracker/clockwork_strike_tracker = new

/datum/clockwork_strike_tracker
	var/datum/faction/clockwork/tracked_faction = null
	var/list/datum/weakref/tracked_servants = list()

/datum/clockwork_strike_tracker/New()
	spawn(1)
		addtimer(new /callback(src, nameof(src::sync())), CLOCK_STRIKE_TRACKER_SYNC, TIMER_LOOP)

/proc/get_clockwork_strike_tracker()
	clockwork_strike_tracker.sync()
	return clockwork_strike_tracker

/datum/clockwork_strike_tracker/proc/sync()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction == tracked_faction)
		return
	if(tracked_faction && !QDELETED(tracked_faction))
		tracked_faction.unregister_event(/event/clockwork_servant_added, src, nameof(src::on_servant_added()))
		tracked_faction.unregister_event(/event/clockwork_servant_removed, src, nameof(src::on_servant_removed()))
	for(var/datum/weakref/W in tracked_servants)
		var/mob/M = W.get()
		if(M)
			M.unregister_event(/event/attacked_by, src, nameof(src::on_attacked_by()))
	tracked_servants.Cut()
	tracked_faction = faction
	if(!tracked_faction)
		return
	tracked_faction.register_event(/event/clockwork_servant_added, src, nameof(src::on_servant_added()))
	tracked_faction.register_event(/event/clockwork_servant_removed, src, nameof(src::on_servant_removed()))
	for(var/mob/living/M in living_mob_list)
		if(isclockworkservant(M))
			track_mob(M)

/datum/clockwork_strike_tracker/proc/track_mob(mob/living/M)
	if(!M || QDELETED(M))
		return
	for(var/datum/weakref/W in tracked_servants)
		if(W.get() == M)
			return
	tracked_servants += makeweakref(M)
	M.register_event(/event/attacked_by, src, nameof(src::on_attacked_by()))

/datum/clockwork_strike_tracker/proc/on_servant_added(datum/mind/M, source)
	if(M && M.current && isliving(M.current))
		track_mob(M.current)

/datum/clockwork_strike_tracker/proc/on_servant_removed(datum/mind/M, reason)
	if(M && M.current)
		M.current.unregister_event(/event/attacked_by, src, nameof(src::on_attacked_by()))

/datum/clockwork_strike_tracker/proc/on_attacked_by(mob/attacked, mob/living/attacker, obj/item/item)
	if(!isliving(attacker))
		return
	if(isclockworkservant(attacker))
		return
	if(isclockworkservant(attacked))
		attacker.clockwork_servant_strikes++

/datum/clockwork_judgement_ray
	var/mob/living/simple_animal/hostile/clockwork/general/inath_neq/caster
	var/mob/living/target
	var/damage_per_tick = 0
	var/end_time = 0
	var/next_tick = 0

/datum/clockwork_judgement_ray/New(mob/living/simple_animal/hostile/clockwork/general/inath_neq/caster, mob/living/target, strikes)
	src.caster = caster
	src.target = target
	refresh(strikes)
	if(caster)
		caster.judgement_rays += src
	processing_objects += src

/datum/clockwork_judgement_ray/proc/refresh(strikes)
	damage_per_tick = min(strikes, CLOCK_INATH_RAY_STRIKE_CAP) * CLOCK_INATH_RAY_DAMAGE_PER_STRIKE
	end_time = world.time + CLOCK_INATH_RAY_DURATION
	next_tick = world.time + CLOCK_INATH_RAY_TICK

/datum/clockwork_judgement_ray/Destroy()
	processing_objects -= src
	if(caster)
		caster.judgement_rays -= src
		caster = null
	target = null
	return ..()

/datum/clockwork_judgement_ray/proc/process()
	if(QDELETED(src) || QDELETED(target) || !isliving(target) || target.stat == DEAD || world.time >= end_time)
		qdel(src)
		return
	if(world.time < next_tick)
		return
	next_tick = world.time + CLOCK_INATH_RAY_TICK
	if(damage_per_tick <= 0)
		return
	target.adjustFireLoss(damage_per_tick)

/mob/living/simple_animal/hostile/clockwork/general/inath_neq
	name = "Inath-Neq, the Resonant Cogwheel"
	icon_state = "inath_neq"
	icon_living = "inath_neq"
	icon_dead = "inath_neq"
	health = CLOCK_GENERAL_HEALTH_SOLID
	maxHealth = CLOCK_GENERAL_HEALTH_SOLID
	speed = CLOCK_GENERAL_SPEED_SOLID
	attacktext = "strikes"
	var/next_stopped_moment = 0
	var/next_life_rip = 0
	var/next_ray = 0
	var/mob/living/resonator_target = null
	var/resonator_until = 0
	var/next_resonator_tick = 0
	var/list/datum/clockwork_judgement_ray/judgement_rays = list()

/mob/living/simple_animal/hostile/clockwork/general/inath_neq/Destroy()
	for(var/datum/clockwork_judgement_ray/R in judgement_rays)
		qdel(R)
	judgement_rays.Cut()
	resonator_target = null
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/inath_neq/attacked_by(obj/item/I, mob/living/user, def_zone, originator = null, crit = FALSE, flavor, force)
	if(I && user && iscultist(user))
		var/base_force = isnull(force) ? I.force : force
		force = base_force * CLOCK_INATH_CULTIST_MULT
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/inath_neq/grant_abilities()
	get_clockwork_strike_tracker()
	add_general_action(new /datum/action/clockwork_general/inath_vanguard(src))
	add_general_action(new /datum/action/clockwork_general/inath_resonator(src))
	add_general_action(new /datum/action/clockwork_general/inath_ray(src))
	add_general_action(new /datum/action/clockwork_general/inath_life_rip(src))
	add_general_action(new /datum/action/clockwork_general/inath_stopped_moment(src))

/mob/living/simple_animal/hostile/clockwork/general/inath_neq/proc/cast_vanguard(mob/living/target)
	if(!manifested || stat == DEAD || !target || QDELETED(target) || target.stat == DEAD || !isclockworkservant(target))
		return FALSE
	var/datum/clockwork_vanguard/vanguard = new /datum/clockwork_vanguard(target)
	if(!vanguard)
		return FALSE
	if(target.clockwork_vanguard != vanguard)
		target.clockwork_vanguard = vanguard
	add_logs(src, target, "blessed with Vanguard")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/inath_neq/proc/start_vitality_resonator(mob/living/target)
	if(!manifested || stat == DEAD || !target || target.stat == DEAD)
		return FALSE
	resonator_target = target
	resonator_until = world.time + CLOCK_INATH_RESONATOR_DURATION
	next_resonator_tick = world.time + CLOCK_INATH_RESONATOR_TICK
	visible_message("<span class='warning'>[src] opens a resonant link to [target]!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/inath_neq/Life()
	. = ..()
	if(stat == DEAD || !manifested || !resonator_target)
		return .
	if(QDELETED(resonator_target) || resonator_target.stat == DEAD || world.time >= resonator_until || !(resonator_target in view(src)))
		resonator_target = null
		return .
	if(world.time < next_resonator_tick)
		return .
	next_resonator_tick = world.time + CLOCK_INATH_RESONATOR_TICK
	var/amount = CLOCK_INATH_RESONATOR_DRAIN
	if(resonator_target == src)
		heal_overall_damage(amount, 0)
		return .
	resonator_target.adjustBruteLoss(amount)
	add_attacklogs(src, resonator_target, "drained with Vitality Resonator", admin_warn = FALSE)
	var/list/mob/living/servants = list()
	for(var/mob/living/L in range(CLOCK_INATH_RESONATOR_RANGE, src))
		if(L.stat == DEAD || !isclockworkservant(L))
			continue
		servants += L
	if(servants.len)
		var/portion = amount / servants.len
		for(var/mob/living/L in servants)
			var/brute_heal = min(portion, L.getBruteLoss())
			var/burn_heal = min(portion - brute_heal, L.getFireLoss())
			L.heal_overall_damage(brute_heal, burn_heal)
	return .

/mob/living/simple_animal/hostile/clockwork/general/inath_neq/proc/judgement_ray(mob/living/target)
	if(!manifested || stat == DEAD || !target || QDELETED(target) || target.stat == DEAD || target == src || isclockworkservant(target))
		return FALSE
	if(world.time < next_ray)
		return FALSE
	get_clockwork_strike_tracker()
	next_ray = world.time + CLOCK_INATH_RAY_COOLDOWN
	var/strikes = target.clockwork_servant_strikes
	var/datum/clockwork_judgement_ray/existing = null
	for(var/datum/clockwork_judgement_ray/R in judgement_rays)
		if(R.target == target && !QDELETED(R))
			existing = R
			break
	if(existing)
		existing.refresh(strikes)
	else
		new /datum/clockwork_judgement_ray(src, target, strikes)
	target.visible_message("<span class='warning'>[src] aims a burning blue ray at [target]!</span>", "<span class='danger'>A burning blue ray fixes on you!</span>")
	add_attacklogs(src, target, "doomed with Judgement Ray", admin_warn = FALSE)
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/inath_neq/proc/life_rip(mob/living/target)
	if(!manifested || stat == DEAD || !target || QDELETED(target) || target.stat == DEAD || target == src || isclockworkservant(target))
		return FALSE
	if(world.time < next_life_rip)
		return FALSE
	if(get_dist(src, target) > 1)
		to_chat(src, "<span class='warning'>You must be adjacent to [target].</span>")
		return FALSE
	next_life_rip = world.time + CLOCK_INATH_LIFE_RIP_COOLDOWN
	target.adjustBruteLoss(CLOCK_INATH_LIFE_RIP)
	add_attacklogs(src, target, "rip lifeforce from", admin_warn = FALSE)
	heal_overall_damage(CLOCK_INATH_LIFE_RIP, 0)
	visible_message("<span class='warning'>[src] draws the life out of [target]!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/inath_neq/proc/use_stopped_moment()
	if(!manifested || stat == DEAD)
		return FALSE
	if(world.time < next_stopped_moment)
		return FALSE
	next_stopped_moment = world.time + CLOCK_STOPPED_MOMENT_COOLDOWN
	var/result = clockwork_stopped_moment(src)
	if(result)
		visible_message("<span class='warning'>The world around [src] halts with a heavy clock strike!</span>")
		playsound(src, 'sound/machines/clockcult/stopped_moment.ogg', 75, TRUE)
	return result

/datum/action/clockwork_general/inath_vanguard
	name = "Vanguard"
	desc = "Grant a servant a golden ward that absorbs stuns."
	button_icon_state = "inath_vanguard"
	cooldown = CLOCK_INATH_VANGUARD_COOLDOWN

/datum/action/clockwork_general/inath_vanguard/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/inath_neq/I = get_general()
	if(!I)
		return FALSE
	var/previous_use = begin_use()
	var/mob/living/target = I.select_target(CLOCK_GENERAL_ABILITY_RANGE, TRUE, TRUE)
	if(!can_continue() || !I.cast_vanguard(target))
		cancel_use(previous_use)
		return FALSE
	return TRUE

/datum/action/clockwork_general/inath_resonator
	name = "Vitality Resonator"
	desc = "Drain life from a target and gift it to nearby servants."
	button_icon_state = "inath_resonator"
	cooldown = CLOCK_INATH_RESONATOR_DURATION

/datum/action/clockwork_general/inath_resonator/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/inath_neq/I = get_general()
	if(!I)
		return FALSE
	var/previous_use = begin_use()
	var/mob/living/target = I.select_target(CLOCK_GENERAL_ABILITY_RANGE, TRUE, FALSE)
	if(!can_continue() || !I.start_vitality_resonator(target))
		cancel_use(previous_use)
		return FALSE
	return TRUE

/datum/action/clockwork_general/inath_ray
	name = "Judgement Ray"
	desc = "Doom a target to burn for the harm they dealt to servants."
	button_icon_state = "inath_ray"
	cooldown = CLOCK_INATH_RAY_COOLDOWN

/datum/action/clockwork_general/inath_ray/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/inath_neq/I = get_general()
	if(!I)
		return FALSE
	var/previous_use = begin_use()
	var/mob/living/target = I.select_target(CLOCK_GENERAL_ABILITY_RANGE, FALSE, FALSE)
	if(!can_continue() || !I.judgement_ray(target))
		cancel_use(previous_use)
		return FALSE
	return TRUE

/datum/action/clockwork_general/inath_life_rip
	name = "Life Rip"
	desc = "Steal a chunk of life from an adjacent target."
	button_icon_state = "inath_life_rip"
	cooldown = CLOCK_INATH_LIFE_RIP_COOLDOWN

/datum/action/clockwork_general/inath_life_rip/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/inath_neq/I = get_general()
	if(!I)
		return FALSE
	var/previous_use = begin_use()
	var/mob/living/target = I.select_target(1, FALSE, FALSE)
	if(!can_continue() || !I.life_rip(target))
		cancel_use(previous_use)
		return FALSE
	return TRUE

/datum/action/clockwork_general/inath_stopped_moment
	name = "Stopped Moment"
	desc = "Stop time around you while servants and constructs keep moving."
	button_icon_state = "inath_stopped_moment"
	cooldown = CLOCK_STOPPED_MOMENT_COOLDOWN

/datum/action/clockwork_general/inath_stopped_moment/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/inath_neq/I = get_general()
	if(!I)
		return FALSE
	if(!I.use_stopped_moment())
		return FALSE
	start_cooldown()
	return TRUE
