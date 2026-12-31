/mob/living/proc/call_revenant()
	set name = "Call Revenant"
	set desc = "Call your bound warrior revenant to your side, or send it back to your soul."
	set category = "Abilities"
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R = clockwork_revenant_for_host(src)
	if(!R)
		return
	R.toggle_manifest()

var/global/list/clockwork_revenants = list()
var/global/list/clockwork_revenant_pacts = list()

/proc/clockwork_revenant_pact_limit()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	var/cv = faction ? faction.station_cv() : 0
	return clamp(round(cv / CLOCK_REVENANT_PACT_CV), CLOCK_REVENANT_PACT_MIN, CLOCK_REVENANT_PACT_MAX)

/proc/clockwork_revenant_pact_count()
	for(var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R in clockwork_revenants)
		if(QDELETED(R) || !R.host_mind)
			clockwork_revenants -= R
	return clockwork_revenants.len

/proc/clockwork_revenant_recent_pact_count()
	var/cutoff = world.time - CLOCK_REVENANT_RECENT_PACT_WINDOW
	for(var/i = clockwork_revenant_pacts.len to 1 step -1)
		if(clockwork_revenant_pacts[i] <= cutoff)
			clockwork_revenant_pacts.Cut(i, i + 1)
	return clockwork_revenant_pacts.len

/proc/clockwork_revenant_recital_penalty()
	return clockwork_revenant_recent_pact_count() * CLOCK_REVENANT_RECENT_PENALTY

/proc/clockwork_revenant_for_host(mob/living/H)
	if(!H)
		return null
	for(var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R in clockwork_revenants)
		if(QDELETED(R))
			clockwork_revenants -= R
			continue
		if(R.host_mind && H.mind && R.host_mind == H.mind)
			return R
		if(R.get_host() == H)
			return R
	return null

/mob/living/simple_animal/hostile/clockwork/warrior_revenant
	name = "warrior revenant"
	desc = "A fierce warrior spirit given form by a pact with Ratvar."
	icon = 'icons/mob/clockwork_mobs.dmi'
	icon_state = "warrior_revenant"
	icon_living = "warrior_revenant"
	icon_dead = "warrior_revenant"
	counts_as_construct = FALSE
	maxHealth = CLOCK_REVENANT_HEALTH
	health = CLOCK_REVENANT_HEALTH
	melee_damage_lower = CLOCK_REVENANT_DAMAGE
	melee_damage_upper = CLOCK_REVENANT_DAMAGE
	attacktext = "slashes"
	attack_sound = 'sound/weapons/bladeslice.ogg'
	speed = CLOCK_REVENANT_SPEED
	min_oxy = 0
	max_oxy = 0
	min_tox = 0
	max_tox = 0
	min_co2 = 0
	max_co2 = 0
	min_n2 = 0
	max_n2 = 0
	minbodytemp = 0
	maxbodytemp = INFINITY
	unsuitable_atmos_damage = 0
	blooded = FALSE
	meat_type = null
	mob_property_flags = MOB_CONSTRUCT
	var/datum/mind/host_mind = null
	var/datum/weakref/host_body_ref = null
	var/manifested = FALSE
	var/recall_until = 0
	var/defensive_stance = FALSE
	var/bash_chance_pct = CLOCK_REVENANT_PROC_BASE_PCT
	var/counter_chance_pct = CLOCK_REVENANT_PROC_BASE_PCT
	var/counter_pending = FALSE

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/New()
	..()
	become_inactive()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/Destroy()
	clear_host_binding()
	clockwork_revenants -= src
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/get_host()
	if(!host_mind)
		return null
	var/mob/living/H = host_mind.current
	if(!isliving(H))
		return null
	return H

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/is_withdrawn()
	return !manifested

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/clear_host_binding()
	var/mob/living/old_body = host_body_ref ? host_body_ref.get() : null
	host_body_ref = null
	if(old_body && !QDELETED(old_body))
		old_body.unregister_event(/event/destroyed, src, nameof(src::on_host_destroyed()))
		old_body.unregister_event(/event/death, src, nameof(src::on_host_death()))
		old_body.verbs -= /mob/living/proc/call_revenant
	if(host_mind)
		host_mind.unregister_event(/event/after_mind_transfer, src, nameof(src::on_host_mind_transfer()))
		host_mind = null

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/track_host_body(mob/living/body)
	var/mob/living/old_body = host_body_ref ? host_body_ref.get() : null
	if(old_body == body)
		return body != null
	if(old_body && !QDELETED(old_body))
		old_body.unregister_event(/event/destroyed, src, nameof(src::on_host_destroyed()))
		old_body.unregister_event(/event/death, src, nameof(src::on_host_death()))
		old_body.verbs -= /mob/living/proc/call_revenant
	host_body_ref = null
	if(!body)
		return FALSE
	host_body_ref = makeweakref(body)
	body.verbs |= /mob/living/proc/call_revenant
	body.register_event(/event/destroyed, src, nameof(src::on_host_destroyed()))
	body.register_event(/event/death, src, nameof(src::on_host_death()))
	return TRUE

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/bind_host(mob/living/H)
	if(!istype(H) || !H.mind)
		return FALSE
	if(host_mind == H.mind)
		return TRUE
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/existing = clockwork_revenant_for_host(H)
	if(existing && existing != src)
		return FALSE
	if(!(src in clockwork_revenants) && clockwork_revenant_pact_count() >= clockwork_revenant_pact_limit())
		return FALSE
	clear_host_binding()
	host_mind = H.mind
	host_mind.register_event(/event/after_mind_transfer, src, nameof(src::on_host_mind_transfer()))
	if(!track_host_body(H))
		clear_host_binding()
		return FALSE
	clockwork_revenants |= src
	clockwork_revenant_pacts += world.time
	log_game("[key_name(src)] bound a warrior revenant pact to [key_name(H)].")
	become_inactive()
	return TRUE

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/become_inactive()
	manifested = FALSE
	invisibility = INVISIBILITY_MAXIMUM
	density = FALSE
	stop_automated_movement = TRUE
	target = null
	stance = HOSTILE_STANCE_IDLE
	counter_pending = FALSE
	walk(src, 0)
	stop_chase()
	var/mob/living/H = get_host()
	if(H)
		forceMove(H)

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/manifest()
	if(!host_mind)
		return FALSE
	var/mob/living/H = get_host()
	if(!H || H.stat == DEAD)
		return FALSE
	if(manifested)
		return FALSE
	if(world.time < recall_until)
		return FALSE
	if(health <= 0)
		return FALSE
	manifested = TRUE
	invisibility = 0
	density = TRUE
	stop_automated_movement = FALSE
	var/turf/T = get_turf(H)
	if(T)
		forceMove(T)
	visible_message("<span class='warning'>[src] rises from [H]'s shadow!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/recall()
	if(!manifested)
		return FALSE
	var/mob/living/H = get_host()
	become_inactive()
	recall_until = world.time + CLOCK_REVENANT_RECALL_COOLDOWN
	visible_message("<span class='warning'>[src] sinks back into [H ? H : "its pact"]!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/toggle_manifest()
	if(manifested)
		return recall()
	return manifest()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/is_out_of_bounds()
	if(!manifested || !host_mind)
		return FALSE
	var/mob/living/H = get_host()
	if(!H)
		return TRUE
	if(H.z != z)
		return TRUE
	return get_dist(src, H) > CLOCK_REVENANT_LEASH

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/end_pact(datum/mind/M, reason)
	clear_host_binding()
	clockwork_revenants -= src
	log_game("Clockwork: [key_name(src)]'s warrior revenant pact with [M ? key_name(M) : "an unknown host"] ended ([reason]).")
	if(key)
		ghostize()
	qdel(src)

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/on_host_mind_transfer(datum/mind/mind)
	if(mind != host_mind)
		return
	var/mob/living/new_body = get_host()
	if(!new_body)
		track_host_body(null)
		return
	track_host_body(new_body)
	if(!manifested)
		forceMove(new_body)

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/on_host_death(mob/user, body_destroyed)
	if(manifested)
		recall()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/on_host_destroyed(datum/thing)
	var/mob/living/tracked = host_body_ref ? host_body_ref.get() : null
	if(tracked != thing)
		return
	host_body_ref = null
	var/datum/mind/M = host_mind
	var/mob/living/new_body = M ? M.current : null
	if(new_body && new_body != thing && isliving(new_body))
		track_host_body(new_body)
		if(!manifested)
			become_inactive()
		return
	if(M)
		M.unregister_event(/event/after_mind_transfer, src, nameof(src::on_host_mind_transfer()))
		host_mind = null
	end_pact(M, "host destroyed")

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/Life()
	if(host_mind)
		var/mob/living/H = get_host()
		if(!H && !host_mind.current)
			end_pact(host_mind, "host lost")
			return
		if(manifested)
			var/drain = (is_out_of_bounds() ? CLOCK_REVENANT_OOB_DRAIN : CLOCK_REVENANT_MANIFEST_DRAIN) * (SSmob.wait / (1 SECONDS))
			health = max(0, health - drain)
			if(health <= 0)
				recall()
		if(!manifested)
			health = min(maxHealth, health + CLOCK_REVENANT_INACTIVE_REGEN * (SSmob.wait / (1 SECONDS)))
			if(H)
				forceMove(H)
				if(H.stat != DEAD && H.health < H.maxHealth * CLOCK_REVENANT_AUTO_MANIFEST_HEALTH_PCT / 100)
					manifest()
	else if(!manifested)
		health = min(maxHealth, health + CLOCK_REVENANT_INACTIVE_REGEN * (SSmob.wait / (1 SECONDS)))
	. = ..()
	counter_pending = FALSE
	return .

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/death(gibbed)
	if(host_mind)
		health = 0
		if(manifested)
			recall()
		return FALSE
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/invoker_weight()
	return manifested ? CLOCK_MACHINE_INVOKER_WEIGHT : 0

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/get_unarmed_damage()
	if(is_out_of_bounds())
		return CLOCK_REVENANT_OOB_DAMAGE
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/Move(NewLoc, Dir = 0, step_x = 0, step_y = 0, glide_size_override = 0)
	if(is_withdrawn())
		return FALSE
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/UnarmedAttack(var/atom/A, var/proximity, var/params)
	if(is_withdrawn())
		return FALSE
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/RangedAttack(atom/A, params)
	if(is_withdrawn())
		return FALSE
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/ex_act(severity, var/child = null, var/mob/whodunnit)
	if(is_withdrawn())
		return
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/FindTarget()
	if(!manifested)
		return null
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/CanAttack(atom/the_target)
	if(!manifested)
		return FALSE
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/after_unarmed_attack(mob/living/target, damage, damage_type, organ, armor)
	..()
	if(is_withdrawn() || defensive_stance || is_out_of_bounds() || !isliving(target))
		return
	if(prob(bash_chance_pct))
		target.Stun(CLOCK_REVENANT_BASH_STUN)
		bash_chance_pct = CLOCK_REVENANT_PROC_BASE_PCT
		visible_message("<span class='warning'>[src] bashes [target] off balance!</span>")
		add_attacklogs(src, target, "bash-stunned")
	else
		bash_chance_pct = min(100, bash_chance_pct + CLOCK_REVENANT_PROC_STEP_PCT)

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/apply_damage(var/damage = 0, var/damagetype = BRUTE, var/def_zone = null, var/blocked = 0, var/sharp, var/edge, var/used_weapon = null, var/ignore_events = 0)
	if(is_withdrawn())
		counter_pending = FALSE
		return 0
	if(damage > 0 && defensive_stance && !is_out_of_bounds())
		if(prob(counter_chance_pct))
			counter_chance_pct = CLOCK_REVENANT_PROC_BASE_PCT
			counter_pending = TRUE
			visible_message("<span class='warning'>[src] parries the blow!</span>")
			return 0
		counter_chance_pct = min(100, counter_chance_pct + CLOCK_REVENANT_PROC_STEP_PCT)
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/unarmed_attacked(mob/living/attacker, damage, damage_type, zone)
	..()
	if(is_withdrawn())
		counter_pending = FALSE
		return
	if(counter_pending)
		counter_pending = FALSE
		if(attacker && isliving(attacker) && !is_out_of_bounds())
			add_attacklogs(src, attacker, "counterattacked")
			unarmed_attack_mob(attacker)

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/attacked_by(var/obj/item/I, var/mob/living/user, var/def_zone, var/originator = null, var/crit = FALSE, var/flavor, var/force)
	if(is_withdrawn())
		return FALSE
	if(user && isliving(user) && defensive_stance && !is_out_of_bounds())
		if(prob(counter_chance_pct))
			counter_chance_pct = CLOCK_REVENANT_PROC_BASE_PCT
			counter_pending = FALSE
			visible_message("<span class='warning'>[src] parries [user]'s strike!</span>")
			add_attacklogs(src, user, "counterattacked")
			unarmed_attack_mob(user)
			return FALSE
		counter_chance_pct = min(100, counter_chance_pct + CLOCK_REVENANT_PROC_STEP_PCT)
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/verb/toggle_stance()
	set name = "Toggle Combat Stance"
	set desc = "Switch between Bash and Counter."
	set category = "Abilities"
	if(is_withdrawn())
		return FALSE
	defensive_stance = !defensive_stance
	counter_pending = FALSE
	to_chat(src, "<span class='notice'>[defensive_stance ? "You shift to a defensive Counter stance." : "You shift to an offensive Bash stance."]</span>")
	return defensive_stance
