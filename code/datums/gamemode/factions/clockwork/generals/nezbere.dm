/obj/item/device/rcd/clockwork/nezbere
	name = "replica foundry"

/obj/item/device/rcd/clockwork/nezbere/New()
	..()
	if(!schematics)
		schematics = list()
	if(!schematics["Clockwork"])
		schematics["Clockwork"] = list()
	var/datum/rcd_schematic/clockwork/convert/C = null
	for(var/datum/rcd_schematic/S in schematics["Clockwork"])
		if(istype(S, /datum/rcd_schematic/clockwork/convert))
			C = S
			break
	if(!C)
		C = new(src)
		schematics["Clockwork"] += C
	selected = C

/obj/item/device/rcd/clockwork/nezbere/get_energy(mob/user)
	return INFINITY

/obj/item/device/rcd/clockwork/nezbere/use_energy(amount, mob/user)
	return TRUE

/proc/clockwork_nezbere_growth_multiplier(area/A)
	if(!A)
		return 1
	for(var/mob/living/simple_animal/hostile/clockwork/general/nezbere/N in living_mob_list)
		if(N.manifested && !QDELETED(N) && get_area(N) == A)
			return CLOCK_NEZBERE_GROWTH_MULT
	return 1

/mob/living/simple_animal/hostile/clockwork/general/nezbere
	name = "Nezbere, the Brass Eidolon"
	icon_state = "nezbere"
	icon_living = "nezbere"
	icon_dead = "nezbere"
	health = CLOCK_GENERAL_HEALTH_INCREDIBLE
	maxHealth = CLOCK_GENERAL_HEALTH_INCREDIBLE
	speed = CLOCK_GENERAL_SPEED_PATHETIC
	attacktext = "hammers"
	var/overwatch = FALSE
	var/foundry_armed = FALSE
	var/obj/item/device/rcd/clockwork/nezbere/foundry = null
	var/datum/action/clockwork_general/nezbere_foundry_action = null

/mob/living/simple_animal/hostile/clockwork/general/nezbere/New()
	..()
	foundry = new(src)

/mob/living/simple_animal/hostile/clockwork/general/nezbere/Destroy()
	unarm_foundry()
	if(overwatch)
		overwatch = FALSE
		processing_objects -= src
	QDEL_NULL(foundry)
	nezbere_foundry_action = null
	. = ..()

/mob/living/simple_animal/hostile/clockwork/general/nezbere/proc/clockwork_growth_cap_lifted()
	return manifested && !departing

/mob/living/simple_animal/hostile/clockwork/general/nezbere/grant_abilities()
	nezbere_foundry_action = add_general_action(new /datum/action/clockwork_general/nezbere_foundry(src))
	add_general_action(new /datum/action/clockwork_general/nezbere_anima(src))
	add_general_action(new /datum/action/clockwork_general/nezbere_soul_vessel(src))
	add_general_action(new /datum/action/clockwork_general/nezbere_mending_motor(src))
	add_general_action(new /datum/action/clockwork_general/nezbere_overwatch(src))

/mob/living/simple_animal/hostile/clockwork/general/nezbere/proc/toggle_foundry()
	if(foundry_armed)
		unarm_foundry()
		to_chat(src, "<span class='brass'>You fold the Replica Foundry away.</span>")
		return TRUE
	if(!manifested || stat == DEAD)
		return FALSE
	foundry_armed = TRUE
	register_event(/event/clickon, src, nameof(src::on_foundry_click()))
	to_chat(src, "<span class='brass'>The Replica Foundry whirs to life. Choose something to reshape.</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nezbere/proc/unarm_foundry()
	if(!foundry_armed)
		return
	foundry_armed = FALSE
	unregister_event(/event/clickon, src, nameof(src::on_foundry_click()))

/mob/living/simple_animal/hostile/clockwork/general/nezbere/proc/on_foundry_click(mob/user, list/modifiers, atom/target)
	if(QDELETED(src) || !foundry_armed || user != src)
		return FALSE
	if(!manifested || stat == DEAD || !target)
		unarm_foundry()
		return FALSE
	unarm_foundry()
	use_foundry_on(target)
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nezbere/proc/use_foundry_on(atom/target)
	if(!foundry || !target)
		return FALSE
	foundry.afterattack(target, src)
	if(nezbere_foundry_action)
		nezbere_foundry_action.start_cooldown(CLOCK_NEZBERE_FOUNDRY_COOLDOWN / CLOCK_FOUNDRY_SPEED_MULT)
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nezbere/proc/forge_pattern(list/costs, path, message)
	if(!manifested || stat == DEAD)
		return FALSE
	var/turf/T = get_turf(src)
	if(!T || !path)
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction || !faction.spend_components(costs, null))
		to_chat(src, "<span class='warning'>The Replica Foundry lacks the components.</span>")
		return FALSE
	var/atom/A = new path(T)
	if(!A)
		return FALSE
	visible_message("<span class='warning'>[src] shapes [A] from brass light!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nezbere/proc/forge_anima_fragment()
	return forge_pattern(CLOCK_COST_ANIMA, /mob/living/simple_animal/hostile/clockwork/anima_fragment, "forged an anima fragment")

/mob/living/simple_animal/hostile/clockwork/general/nezbere/proc/forge_soul_vessel()
	return forge_pattern(CLOCK_COST_SOUL_VESSEL, /obj/item/device/mmi/posibrain/soul_vessel, "forged a soul vessel")

/mob/living/simple_animal/hostile/clockwork/general/nezbere/proc/erect_mending_motor()
	return forge_pattern(CLOCK_COST_MENDING, /obj/structure/clockwork/mending_motor, "erected a mending motor")

/mob/living/simple_animal/hostile/clockwork/general/nezbere/proc/toggle_overwatch()
	if(!manifested || stat == DEAD)
		return FALSE
	overwatch = !overwatch
	if(overwatch)
		if(!(src in processing_objects))
			processing_objects += src
		visible_message("<span class='warning'>[src] settles into a defensive stance.</span>")
	else
		processing_objects -= src
		visible_message("<span class='notice'>[src] rises from its defensive stance.</span>")
	update_icon()
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nezbere/base_movement_tally()
	. = ..()
	if(overwatch)
		. *= CLOCK_NEZBERE_OVERWATCH_SLOW

/mob/living/simple_animal/hostile/clockwork/general/nezbere/adjustBruteLoss(damage)
	if(overwatch && damage > 0)
		damage *= (100 - CLOCK_NEZBERE_OVERWATCH_ARMOR) / 100
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/nezbere/adjustFireLoss(damage)
	if(overwatch && damage > 0)
		damage *= (100 - CLOCK_NEZBERE_OVERWATCH_ARMOR) / 100
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/nezbere/proc/process()
	if(!manifested || !overwatch || stat == DEAD)
		processing_objects -= src
		return
	var/list/candidates = list()
	for(var/mob/living/L in view(CLOCK_WARDEN_RANGE, src))
		if(L == src || L.stat == DEAD || isclockworkservant(L))
			continue
		if(L.sdisabilities & BLIND || L.blinded)
			continue
		candidates += L
	if(!candidates.len)
		return
	var/mob/living/target = pick(candidates)
	var/damage = CLOCK_WARDEN_DAMAGE
	if(iscultist(target))
		damage *= CLOCK_WARDEN_CULTIST_MULT
	target.adjustFireLoss(damage)
	add_attacklogs(src, target, "shot with Overwatch", admin_warn = FALSE)
	playsound(src, pick(list('sound/machines/clockcult/ocularwarden-dot1.ogg', 'sound/machines/clockcult/ocularwarden-dot2.ogg')), 50, TRUE)

/datum/action/clockwork_general/nezbere_foundry
	name = "Replica Foundry"
	desc = "Reshape a nearby object with the built-in Replica Foundry."
	button_icon_state = "nezbere_foundry"

/datum/action/clockwork_general/nezbere_foundry/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/nezbere/N = get_general()
	if(!N)
		return FALSE
	return N.toggle_foundry()

/datum/action/clockwork_general/nezbere_anima
	name = "Forge Anima Fragment"
	desc = "Spend components to forge an anima fragment."
	button_icon_state = "nezbere_anima_fragment"

/datum/action/clockwork_general/nezbere_anima/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/nezbere/N = get_general()
	if(!N)
		return FALSE
	return N.forge_anima_fragment()

/datum/action/clockwork_general/nezbere_soul_vessel
	name = "Forge Soul Vessel"
	desc = "Spend components to forge a soul vessel."
	button_icon_state = "nezbere_soul_vessel"

/datum/action/clockwork_general/nezbere_soul_vessel/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/nezbere/N = get_general()
	if(!N)
		return FALSE
	return N.forge_soul_vessel()

/datum/action/clockwork_general/nezbere_mending_motor
	name = "Erect Mending Motor"
	desc = "Spend components to erect a mending motor."
	button_icon_state = "nezbere_mending_motor"

/datum/action/clockwork_general/nezbere_mending_motor/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/nezbere/N = get_general()
	if(!N)
		return FALSE
	return N.erect_mending_motor()

/datum/action/clockwork_general/nezbere_overwatch
	name = "Overwatch"
	desc = "Slow down, reinforce your alloys and fire on nearby enemies."
	button_icon_state = "nezbere_overwatch"

/datum/action/clockwork_general/nezbere_overwatch/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/nezbere/N = get_general()
	if(!N)
		return FALSE
	return N.toggle_overwatch()
