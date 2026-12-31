/mob/living
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/clockwork_revenant = null

/mob/living/proc/call_revenant()
	set name = "Call Revenant"
	set desc = "Call your bound warrior revenant to your side, or send it back to your soul."
	set category = "Abilities"
	if(!clockwork_revenant)
		return
	clockwork_revenant.toggle_manifest()

var/global/list/clockwork_revenants = list()
var/global/list/clockwork_revenant_pacts = list()

/proc/clockwork_revenant_pact_limit()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	var/cv = faction ? faction.station_cv() : 0
	return clamp(round(cv / CLOCK_REVENANT_PACT_CV), CLOCK_REVENANT_PACT_MIN, CLOCK_REVENANT_PACT_MAX)

/proc/clockwork_revenant_pact_count()
	for(var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R in clockwork_revenants)
		if(QDELETED(R) || QDELETED(R.host))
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
	var/mob/living/host = null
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
	unbind_host()
	clockwork_revenants -= src
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_construct(src)
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/unbind_host()
	if(!host)
		return
	if(host.clockwork_revenant == src)
		host.clockwork_revenant = null
		host.verbs -= /mob/living/proc/call_revenant
	host = null

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/bind_host(mob/living/H)
	if(!istype(H))
		return FALSE
	if(host == H)
		return TRUE
	unbind_host()
	host = H
	H.clockwork_revenant = src
	H.verbs |= /mob/living/proc/call_revenant
	clockwork_revenants |= src
	clockwork_revenant_pacts += world.time
	become_inactive()
	return TRUE

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/become_inactive()
	manifested = FALSE
	invisibility = INVISIBILITY_MAXIMUM
	density = FALSE
	stop_automated_movement = TRUE
	target = null
	stance = HOSTILE_STANCE_IDLE
	walk(src, 0)
	stop_chase()
	if(host)
		forceMove(get_turf(host))

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/manifest()
	if(!host)
		return FALSE
	if(manifested)
		return FALSE
	if(world.time < recall_until)
		return FALSE
	if(health < maxHealth)
		return FALSE
	if(host.stat == DEAD)
		return FALSE
	manifested = TRUE
	invisibility = 0
	density = TRUE
	stop_automated_movement = FALSE
	var/turf/T = get_turf(host)
	if(T)
		forceMove(T)
	visible_message("<span class='warning'>[src] rises from [host]'s shadow!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/recall(forced = FALSE)
	if(!manifested)
		return FALSE
	become_inactive()
	recall_until = world.time + CLOCK_REVENANT_RECALL_COOLDOWN
	if(health <= 0)
		health = 0
	visible_message("<span class='warning'>[src] sinks back into [host ? host : "its pact"]!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/toggle_manifest()
	if(manifested)
		return recall()
	return manifest()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/is_out_of_bounds()
	if(!manifested || !host)
		return FALSE
	if(host.z != z)
		return TRUE
	return get_dist(src, host) > CLOCK_REVENANT_LEASH

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/Life()
	if(!host)
		return ..()
	if(manifested)
		var/drain = (is_out_of_bounds() ? CLOCK_REVENANT_OOB_DRAIN : CLOCK_REVENANT_MANIFEST_DRAIN) * (SSmob.wait / (1 SECONDS))
		health = max(0, health - drain)
		if(health <= 0)
			recall(TRUE)
	if(!manifested)
		health = min(maxHealth, health + CLOCK_REVENANT_INACTIVE_REGEN * (SSmob.wait / (1 SECONDS)))
		if(host)
			forceMove(get_turf(host))
			if(host.stat != DEAD && host.health < CLOCK_REVENANT_AUTO_MANIFEST_HEALTH)
				manifest()
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/death(gibbed)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_construct(src)
	if(host)
		health = 0
		if(manifested)
			recall(TRUE)
		return FALSE
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/invoker_weight()
	return CLOCK_MACHINE_INVOKER_WEIGHT

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/get_unarmed_damage()
	if(is_out_of_bounds())
		return CLOCK_REVENANT_OOB_DAMAGE
	return ..()

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/after_unarmed_attack(mob/living/target, damage, damage_type, organ, armor)
	..()
	if(defensive_stance || is_out_of_bounds() || !isliving(target))
		return
	if(prob(bash_chance_pct))
		target.Stun(CLOCK_REVENANT_BASH_STUN)
		bash_chance_pct = CLOCK_REVENANT_PROC_BASE_PCT
		visible_message("<span class='warning'>[src] bashes [target] off balance!</span>")
		add_attacklogs(src, target, "bash-stunned")
	else
		bash_chance_pct = min(100, bash_chance_pct + CLOCK_REVENANT_PROC_STEP_PCT)

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/apply_damage(var/damage = 0, var/damagetype = BRUTE, var/def_zone = null, var/blocked = 0, var/sharp, var/edge, var/used_weapon = null, var/ignore_events = 0)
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
	if(counter_pending)
		counter_pending = FALSE
		if(attacker && isliving(attacker) && !is_out_of_bounds())
			add_attacklogs(src, attacker, "counterattacked")
			unarmed_attack_mob(attacker)

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/attacked_by(var/obj/item/I, var/mob/living/user, var/def_zone, var/originator = null, var/crit = FALSE, var/flavor, var/force)
	if(user && isliving(user) && defensive_stance && !is_out_of_bounds())
		if(prob(counter_chance_pct))
			counter_chance_pct = CLOCK_REVENANT_PROC_BASE_PCT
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
	defensive_stance = !defensive_stance
	to_chat(src, "<span class='notice'>[defensive_stance ? "You shift to a defensive Counter stance." : "You shift to an offensive Bash stance."]</span>")
	return defensive_stance

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/CanAttack(atom/the_target)
	if(isliving(the_target))
		var/mob/living/L = the_target
		if(isclockworkservant(L) || istype(L, /mob/living/simple_animal/hostile/clockwork) || L.is_clockwork_construct())
			return FALSE
	return ..()
