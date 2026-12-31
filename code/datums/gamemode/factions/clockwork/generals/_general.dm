/datum/faction/clockwork
	var/list/clockwork_general_invocations = list()
	var/clockwork_neovgre_forged = 0

/mob/living
	var/clockwork_servant_strikes = 0

#ifndef CLOCKWORK_API_BODIES
/datum/faction/clockwork
	var/ratvar_awoken = FALSE

/datum/objective/target/clockwork_harvest
	var/list/datum/mind/targets = list()
#endif

#ifndef CLOCKWORK_W3_BODIES
/mob/living
	var/datum/clockwork_vanguard/clockwork_vanguard = null
#endif

/proc/clockwork_manifested_general_count()
	var/count = 0
	for(var/mob/living/simple_animal/hostile/clockwork/general/G in living_mob_list)
		if(G.manifested && !QDELETED(G))
			count++
	return count

/datum/action/clockwork_general
	check_flags = AB_CHECK_CONSCIOUS
	button_icon = 'icons/mob/actions_clockwork.dmi'
	icon_icon = 'icons/mob/actions_clockwork.dmi'
	background_icon_state = "clock_spell_base"
	var/next_use = 0
	var/cooldown = 0
	var/ignore_haze = FALSE

/datum/action/clockwork_general/proc/get_general()
	if(owner && istype(owner, /mob/living/simple_animal/hostile/clockwork/general))
		return owner
	return null

/datum/action/clockwork_general/proc/can_continue()
	var/mob/living/simple_animal/hostile/clockwork/general/G = get_general()
	if(!G || QDELETED(G) || !G.manifested)
		return FALSE
	if(!ignore_haze && G.abilities_blocked())
		return FALSE
	return TRUE

/datum/action/clockwork_general/IsAvailable()
	if(!..())
		return FALSE
	if(!can_continue())
		return FALSE
	if(world.time < next_use)
		return FALSE
	return TRUE

/datum/action/clockwork_general/proc/start_cooldown(amount = cooldown)
	if(amount > 0)
		next_use = world.time + amount
	if(owner)
		owner.update_action_buttons_icon()

/datum/action/clockwork_general/proc/begin_use()
	var/previous_use = next_use
	start_cooldown()
	return previous_use

/datum/action/clockwork_general/proc/cancel_use(previous_use)
	next_use = previous_use
	if(owner)
		owner.update_action_buttons_icon()

/datum/action/clockwork_general/Trigger()
	if(!IsAvailable())
		return FALSE
	return activate_action()

/datum/action/clockwork_general/proc/activate_action()
	return FALSE

/mob/living/simple_animal/hostile/clockwork/general
	counts_as_construct = FALSE
	icon = 'icons/mob/clockwork_generals_48.dmi'
	icon_state = "nezbere"
	icon_living = "nezbere"
	icon_dead = "nezbere"
	faction = "clockwork"
	wander = FALSE
	stop_automated_movement = TRUE
	pixel_x = -8 * PIXEL_MULTIPLIER
	pixel_y = -8 * PIXEL_MULTIPLIER
	speed = CLOCK_GENERAL_SPEED_SOLID
	health = CLOCK_GENERAL_HEALTH_SOLID
	maxHealth = CLOCK_GENERAL_HEALTH_SOLID
	melee_damage_lower = CLOCK_GENERAL_MELEE_DAMAGE
	melee_damage_upper = CLOCK_GENERAL_MELEE_DAMAGE
	attacktext = "strikes"
	var/manifested = FALSE
	var/departing = FALSE
	var/manifest_until = 0
	var/timer_id = null
	var/list/general_actions = list()
	var/datum/mind/host_mind = null
	var/obj/item/device/mmi/posibrain/soul_vessel/host_vessel = null
	var/afk_timer_id = null

/mob/living/simple_animal/hostile/clockwork/general/New()
	..()
	move_to_delay = max(1, speed)
	see_invisible = SEE_INVISIBLE_LIVING

/mob/living/simple_animal/hostile/clockwork/general/Destroy()
	if(timer_id)
		deltimer(timer_id)
		timer_id = null
	clear_afk_timer()
	if(!departing)
		release_host()
	clear_general_actions()
	. = ..()

/mob/living/simple_animal/hostile/clockwork/general/Login()
	..()
	clear_afk_timer()

/mob/living/simple_animal/hostile/clockwork/general/Logout()
	..()
	if(manifested && !departing && !afk_timer_id)
		afk_timer_id = addtimer(new /callback(src, nameof(src::afk_depart())), CLOCK_GENERAL_SSD_DEPART, TIMER_STOPPABLE)

/mob/living/simple_animal/hostile/clockwork/general/proc/clear_afk_timer()
	if(afk_timer_id)
		deltimer(afk_timer_id)
		afk_timer_id = null

/mob/living/simple_animal/hostile/clockwork/general/proc/afk_depart()
	afk_timer_id = null
	if(QDELETED(src) || !manifested || departing || client)
		return
	depart()

/mob/living/simple_animal/hostile/clockwork/general/FindTarget()
	return null

/mob/living/simple_animal/hostile/clockwork/general/Life()
	if(stat == DEAD)
		return 0
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/death(gibbed)
	if(departing)
		return
	visible_message("<span class='warning'>[src] comes apart in a burst of brass light!</span>")
	depart()

/mob/living/simple_animal/hostile/clockwork/general/attacked_by(obj/item/I, mob/living/user, def_zone, originator = null, crit = FALSE, flavor, force)
	if(istype(I, /obj/item/weapon/nullrod))
		var/base_force = isnull(force) ? I.force : force
		force = base_force * CLOCK_GENERAL_NULLROD_MULT
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/reagent_act(id, method, volume)
	. = ..()
	if(id == HOLYWATER && volume > 0 && stat != DEAD)
		adjustBruteLoss(volume * CLOCK_GENERAL_HOLYWATER_DAMAGE)

/mob/living/simple_animal/hostile/clockwork/general/proc/abilities_blocked()
	return FALSE

/mob/living/simple_animal/hostile/clockwork/general/proc/grant_abilities()
	return

/mob/living/simple_animal/hostile/clockwork/general/proc/add_general_action(datum/action/A)
	if(!A)
		return null
	general_actions += A
	A.Grant(src)
	return A

/mob/living/simple_animal/hostile/clockwork/general/proc/clear_general_actions()
	for(var/datum/action/A in general_actions)
		qdel(A)
	general_actions.Cut()

/mob/living/simple_animal/hostile/clockwork/general/proc/select_target(range = CLOCK_GENERAL_ABILITY_RANGE, include_self = FALSE, servant_only = FALSE)
	var/list/candidates = list()
	for(var/mob/living/L in view(range, src))
		if(L.stat == DEAD)
			continue
		if(L == src && !include_self)
			continue
		if(servant_only && !isclockworkservant(L))
			continue
		candidates += L
	if(!candidates.len)
		return null
	if(src.client)
		return input(src, "Choose a target.", name) as null|mob in candidates
	return candidates[1]

/mob/living/simple_animal/hostile/clockwork/general/proc/manifest(duration = CLOCK_GENERAL_DURATION)
	if(manifested || departing || QDELETED(src))
		return FALSE
	if(isnull(duration) || duration <= 0)
		duration = CLOCK_GENERAL_DURATION
	manifested = TRUE
	manifest_until = world.time + duration
	timer_id = addtimer(new /callback(src, nameof(src::duration_expired())), duration, TIMER_STOPPABLE)
	playsound(src, 'sound/magic/clockwork/invoke_general.ogg', 75, TRUE)
	visible_message("<span class='warning'>[src] manifests in a shimmer of brass!</span>")
	log_game("CLOCKWORK: [key_name(src)] manifested as [name] at ([x],[y],[z]).")
	message_admins("CLOCKWORK: [key_name(src)] manifested as [name]. [formatJumpTo(src)]")
	grant_abilities()
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/proc/duration_expired()
	if(!QDELETED(src) && manifested && !departing)
		depart()

/mob/living/simple_animal/hostile/clockwork/general/proc/set_host_vessel(obj/item/device/mmi/posibrain/soul_vessel/V)
	if(host_vessel == V)
		return
	if(host_vessel)
		host_vessel.unregister_event(/event/destroyed, src, nameof(src::on_host_vessel_destroyed()))
	host_vessel = V
	if(host_vessel)
		host_vessel.register_event(/event/destroyed, src, nameof(src::on_host_vessel_destroyed()))

/mob/living/simple_animal/hostile/clockwork/general/proc/on_host_vessel_destroyed(datum/thing)
	if(host_vessel == thing)
		host_vessel = null

/mob/living/simple_animal/hostile/clockwork/general/proc/release_host()
	var/datum/mind/M = host_mind
	host_mind = null
	var/obj/item/device/mmi/posibrain/soul_vessel/V = host_vessel
	set_host_vessel(null)
	if(V && !QDELETED(V) && V.brainmob)
		if(!M)
			M = V.brainmob.mind
		if(M)
			M.transfer_to(V.brainmob)
		if(V.loc && ismob(V.loc))
			var/mob/holder = V.loc
			holder.drop_from_inventory(V)
		var/turf/T = get_turf(src) || get_turf(V)
		if(T)
			V.forceMove(T)
		return
	if(M && M.current == src)
		ghostize()
		return
	if(key && !(copytext(key, 1, 2) == "@"))
		ghostize()

/mob/living/simple_animal/hostile/clockwork/general/proc/depart()
	if(departing)
		return
	departing = TRUE
	manifested = FALSE
	if(timer_id)
		deltimer(timer_id)
		timer_id = null
	clear_afk_timer()
	log_game("CLOCKWORK: [key_name(src)] departed as [name] at ([x],[y],[z]).")
	release_host()
	clear_general_actions()
	if(!QDELETED(src))
		qdel(src)
