/proc/is_clockwork_pilot(mob/M)
	if(!M || QDELETED(M))
		return FALSE
	if(ishuman(M))
		return isclockworkservant(M) ? TRUE : FALSE
	if(istype(M, /mob/living/carbon/brain))
		var/mob/living/carbon/brain/B = M
		if(!istype(B.loc, /obj/item/device/mmi) || !B.mind)
			return FALSE
		if(isclockworkservant(B))
			return TRUE
		if(B.mind.clockwork_harvested)
			return TRUE
	return FALSE

/obj/mecha
	var/clockwork_plated = FALSE

/obj/mecha/clockwork_convert()
	if(clockwork_plated || !get_clockwork_faction())
		return FALSE
	clockwork_plated = TRUE
	operation_req_access = list()
	add_req_access = FALSE
	overlays += image('icons/mecha/mecha.dmi', src, "brass_plating")
	if(occupant && !occupant_allowed(occupant))
		go_out()
	if(!(src in processing_objects))
		processing_objects += src
	playsound(src, 'sound/misc/timesuit_activate.ogg', 50, TRUE)
	return TRUE

/obj/mecha/process()
	if(!clockwork_plated)
		processing_objects -= src
		return
	if(occupant && !occupant_allowed(occupant))
		go_out()
	if(health > 0 && health < initial(health) && loc && loc.is_clockwork_brass())
		health = min(initial(health), health + CLOCK_BRASS_MECH_REGEN)

/obj/item/projectile/beam/neovgre
	parent_type = /obj/item/projectile/beam/heavylaser
	damage = CLOCK_NEOVGRE_CANNON_DAMAGE

/obj/item/mecha_parts/mecha_equipment/weapon/energy/neovgre
	name = "brass cannon"
	desc = "A fixed cannon of Ratvarian brass."
	icon_state = "mecha_laser"
	equip_cooldown = CLOCK_NEOVGRE_CANNON_COOLDOWN
	energy_drain = 0
	projectile = /obj/item/projectile/beam/neovgre
	fire_sound = 'sound/weapons/lasercannonfire.ogg'

/obj/effect/decal/mecha_wreckage/neovgre
	name = "Neovgre wreckage"
	icon = 'icons/mecha/64x64.dmi'
	icon_state = "neovgre-broken"

/datum/clockwork_suppress
	var/mob/living/target
	var/timer_id
	var/enforce_timer_id

/datum/clockwork_suppress/New(mob/living/target)
	if(!target)
		qdel(src)
		return
	src.target = target
	target.register_event(/event/before_move, src, nameof(src::enforce_walk()))
	enforce_walk()
	timer_id = addtimer(new /callback(src, nameof(src::restore())), CLOCK_NEOVGRE_SUPPRESS_TIME, TIMER_STOPPABLE)
	enforce_timer_id = addtimer(new /callback(src, nameof(src::enforce_walk())), world.tick_lag, TIMER_STOPPABLE | TIMER_LOOP)

/datum/clockwork_suppress/proc/enforce_walk()
	if(!target || QDELETED(target))
		return
	if(target.m_intent != M_INTENT_WALK)
		target.m_intent = M_INTENT_WALK
		if(iscarbon(target))
			var/mob/living/carbon/C = target
			if(C.hud_used && C.hud_used.move_intent)
				C.hud_used.move_intent.icon_state = "walking"

/datum/clockwork_suppress/proc/restore()
	if(timer_id)
		deltimer(timer_id)
		timer_id = null
	if(enforce_timer_id)
		deltimer(enforce_timer_id)
		enforce_timer_id = null
	if(target && !QDELETED(target))
		target.unregister_event(/event/before_move, src, nameof(src::enforce_walk()))
		if(target.m_intent == M_INTENT_WALK)
			target.m_intent = M_INTENT_RUN
			if(iscarbon(target))
				var/mob/living/carbon/C = target
				if(C.hud_used && C.hud_used.move_intent)
					C.hud_used.move_intent.icon_state = "running"
	target = null
	qdel(src)

/datum/clockwork_suppress/Destroy()
	if(timer_id)
		deltimer(timer_id)
		timer_id = null
	if(enforce_timer_id)
		deltimer(enforce_timer_id)
		enforce_timer_id = null
	if(target && !QDELETED(target))
		target.unregister_event(/event/before_move, src, nameof(src::enforce_walk()))
	target = null
	return ..()

/obj/effect/clockwork_oppress_marker
	name = "smite mark"
	icon = 'icons/obj/clockwork/96x96.dmi'
	icon_state = "judgemarker"
	mouse_opacity = 0

/obj/mecha/combat/neovgre
	name = "Neovgre, the Anima Bulwark"
	desc = "The masterpiece of Nezbere, a warmachine of brass and cogs. Only a mortal may wield it."
	icon = 'icons/mecha/64x64.dmi'
	icon_state = "neovgre"
	initial_icon = "neovgre"
	step_in = CLOCK_NEOVGRE_STEP_IN
	step_energy_drain = CLOCK_NEOVGRE_STEP_ENERGY
	health = CLOCK_NEOVGRE_HEALTH
	deflect_chance = CLOCK_NEOVGRE_DEFLECT
	damage_absorption = list("brute"=0.6,"fire"=0.8,"bullet"=0.6,"laser"=0.7,"energy"=0.7,"bomb"=0.7)
	max_temperature = 30000
	operation_req_access = list()
	add_req_access = FALSE
	maint_access = FALSE
	max_equip = 1
	wreckage = /obj/effect/decal/mecha_wreckage/neovgre
	mecha_punch_sound = 'sound/mecha/mechsmash.ogg'

/obj/mecha/combat/neovgre/New()
	..()
	clockwork_plated = TRUE
	operation_req_access = list()
	add_req_access = FALSE
	maint_access = FALSE
	intrinsic_spells = list(
		new /spell/mech/neovgre/suppress(src),
		new /spell/mech/neovgre/oppress(src)
	)
	new /obj/item/mecha_parts/mecha_equipment/weapon/energy/neovgre(src)
	if(!(src in processing_objects))
		processing_objects += src

/obj/mecha/combat/neovgre/process()
	if(occupant && !occupant_allowed(occupant))
		go_out()
	if(health <= 0)
		return
	var/brass_turfs = 0
	var/enemy_turfs = FALSE
	for(var/turf/T in view(world.view, src))
		if(T.is_clockwork_brass())
			brass_turfs++
		else if(istype(T, /turf/simulated/floor/engine/cult) || istype(T, /turf/simulated/wall/cult))
			enemy_turfs = TRUE
	var/regen = CLOCK_NEOVGRE_REGEN
	if(brass_turfs >= CLOCK_NEOVGRE_CONQUEROR_BRASS_MIN)
		regen *= CLOCK_NEOVGRE_CONQUEROR_BRASS_MULT
	if(enemy_turfs)
		regen *= CLOCK_NEOVGRE_CONQUEROR_ENEMY_MULT
	if(health < initial(health))
		health = min(initial(health), health + regen)
	if(occupant && isliving(occupant))
		occupant.adjustToxLoss(CLOCK_NEOVGRE_PILOT_TOX)

/obj/mecha/combat/neovgre/click_action(atom/target, mob/user)
	if(occupant && !occupant_allowed(occupant))
		return
	return ..()

/spell/mech/neovgre
	override_icon = 'icons/mob/actions_clockwork.dmi'
	charge_cooldown_max = CLOCK_NEOVGRE_SUPPRESS_TIME
	charge_counter = CLOCK_NEOVGRE_SUPPRESS_TIME

/spell/mech/neovgre/choose_targets(mob/user = usr)
	return list(user)

/spell/mech/neovgre/suppress
	name = "Suppress"
	desc = "Mark a target, forcing them to walk."
	hud_state = "neovgre_suppress"

/spell/mech/neovgre/suppress/cast(list/targets, mob/user)
	if(!linked_mech)
		return
	var/mob/living/mech_pilot = linked_mech.occupant || user
	var/list/candidates = list()
	for(var/mob/living/L in view(CLOCK_GENERAL_ABILITY_RANGE, linked_mech))
		if(L == mech_pilot || L.stat == DEAD || isclockworkservant(L))
			continue
		candidates += L
	if(!candidates.len)
		linked_mech.occupant_message("<span class='warning'>No target to suppress.</span>")
		return
	var/mob/living/target = null
	if(user && user.client)
		target = input(user, "Choose a target to suppress.", name) as null|mob in candidates
	else
		target = candidates[1]
	if(!target || QDELETED(target) || target.stat == DEAD)
		return
	new /datum/clockwork_suppress(target)
	linked_mech.occupant_message("<span class='warning'>You mark [target] with Suppress.</span>")
	if(mech_pilot)
		add_attacklogs(mech_pilot, target, "suppressed")
	return

/spell/mech/neovgre/oppress
	name = "Oppress"
	desc = "Mark nearby turfs for a violent smite."
	hud_state = "neovgre_oppress"
	charge_cooldown_max = CLOCK_NEOVGRE_OPPRESS_COOLDOWN
	charge_counter = CLOCK_NEOVGRE_OPPRESS_COOLDOWN
	var/list/marked_turfs = list()
	var/timer_id = null

/spell/mech/neovgre/oppress/proc/clear_markers()
	for(var/obj/effect/clockwork_oppress_marker/M in marked_turfs)
		if(!QDELETED(M))
			qdel(M)
	marked_turfs.Cut()

/spell/mech/neovgre/oppress/Destroy()
	if(timer_id)
		deltimer(timer_id)
		timer_id = null
	clear_markers()
	return ..()

/spell/mech/neovgre/oppress/cast(list/targets, mob/user)
	if(!linked_mech)
		return
	var/turf/centre = get_turf(linked_mech)
	if(!centre)
		return
	var/list/turfs = circlerangeturfs(centre, CLOCK_GENERAL_ABILITY_RANGE)
	if(!turfs.len)
		return
	clear_markers()
	for(var/i = 1 to CLOCK_NEOVGRE_OPPRESS_TURFS)
		if(!turfs.len)
			break
		var/turf/T = pick(turfs)
		turfs -= T
		marked_turfs += new /obj/effect/clockwork_oppress_marker(T)
	if(timer_id)
		deltimer(timer_id)
	timer_id = addtimer(new /callback(src, nameof(src::detonate())), CLOCK_NEOVGRE_OPPRESS_DELAY, TIMER_STOPPABLE)
	linked_mech.occupant_message("<span class='warning'>You mark the ground for Oppress.</span>")

/spell/mech/neovgre/oppress/proc/detonate()
	timer_id = null
	if(!linked_mech || QDELETED(linked_mech))
		clear_markers()
		return
	var/mob/living/mech_pilot = linked_mech.occupant
	for(var/obj/effect/clockwork_oppress_marker/M in marked_turfs)
		if(QDELETED(M))
			continue
		var/turf/T = get_turf(M)
		for(var/mob/living/L in T)
			if(L.stat == DEAD || isclockworkservant(L))
				continue
			L.adjustBrainLoss(CLOCK_GAVEL_BRAIN)
			L.hallucination = max(L.hallucination, CLOCK_NEOVGRE_OPPRESS_HALLUCINATION)
			if(mech_pilot)
				add_attacklogs(mech_pilot, L, "smited with Oppress")
	clear_markers()
