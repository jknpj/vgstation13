/obj/item/weapon/melee/clockwork_spear
	name = "ratvarian spear"
	desc = "A razor-sharp spear made of brass. It thrums with barely-contained energy."
	icon = 'icons/obj/weapons.dmi'
	icon_state = "spearclock0"
	item_state = "spearclock0"
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/swords_axes.dmi', "right_hand" = 'icons/mob/in-hand/right/swords_axes.dmi')
	force = CLOCK_SPEAR_FORCE
	throwforce = CLOCK_SPEAR_THROW_FORCE
	armor_penetration = CLOCK_SPEAR_ARMOUR_PENETRATION
	w_class = W_CLASS_LARGE
	sharpness_flags = SHARP_BLADE
	attack_verb = list("stabs", "jabs", "slashes")
	hitsound = 'sound/weapons/bladeslice.ogg'
	var/datum/action/function_call/action = null
	var/expire_timer = null

/obj/item/weapon/melee/clockwork_spear/New(turf/loc, datum/action/function_call/action)
	..()
	if(action)
		src.action = action
		action.summoned_spear = src
	expire_timer = addtimer(new /callback(src, nameof(src::expire_spear())), CLOCK_SPEAR_DURATION, TIMER_STOPPABLE)

/obj/item/weapon/melee/clockwork_spear/Destroy()
	if(expire_timer)
		deltimer(expire_timer)
		expire_timer = null
	if(action)
		if(action.summoned_spear == src)
			action.summoned_spear = null
		action = null
	..()

/obj/item/weapon/melee/clockwork_spear/modify_attack_power(power, mob/attackee, mob/attacker)
	if(issilicon(attackee))
		power += CLOCK_SPEAR_BONUS_SILICON
	else if(iscultist(attackee))
		power += CLOCK_SPEAR_BONUS_CULTIST
	return power

/obj/item/weapon/melee/clockwork_spear/throw_impact(atom/hit_atom, speed, mob/user, list/impact_whitelist)
	if(gcDestroyed)
		return
	if(isliving(hit_atom))
		var/mob/living/L = hit_atom
		if(isclockworkservant(L))
			if(L.put_in_active_hand(src))
				L.visible_message("<span class='warning'>[L] catches [src] out of the air!</span>")
			else
				forceMove(get_turf(L))
				L.visible_message("<span class='warning'>[src] bounces off of [L], as if repelled by an unseen force!</span>")
			return
		..()
		if(gcDestroyed)
			return
		L.Stun(CLOCK_SPEAR_THROW_STUN)
		L.visible_message("<span class='warning'>[L] is struck by [src] and reels!</span>",
			"<span class='userdanger'>Something strikes you and pins your limbs in place!</span>")
		var/turf/T = get_turf(src)
		if(T)
			T.visible_message("<span class='warning'>[src] [pick("cracks in two and fades away", "snaps in two and dematerializes")]!</span>")
		if(action)
			action.start_cooldown()
		qdel(src)
		return
	..()

/obj/item/weapon/melee/clockwork_spear/proc/expire_spear()
	if(gcDestroyed)
		return
	visible_message("<span class='warning'>[src] flickers and fades away!</span>")
	if(action)
		action.start_cooldown()
	qdel(src)

/datum/action/function_call
	name = "Function Call"
	desc = "Call a Ratvarian spear into your hands."
	button_icon = 'icons/mob/actions_clockwork.dmi'
	icon_icon = 'icons/mob/actions_clockwork.dmi'
	button_icon_state = "scripture_function_call"
	background_icon_state = "clock_spell_base"
	check_flags = AB_CHECK_RESTRAINED|AB_CHECK_STUNNED|AB_CHECK_CONSCIOUS
	var/obj/item/weapon/melee/clockwork_spear/summoned_spear = null
	var/next_use = 0
	var/datum/faction/clockwork/registered_faction = null

/datum/action/function_call/Grant(mob/M)
	..()
	if(owner && !registered_faction)
		registered_faction = get_clockwork_faction()
		if(registered_faction)
			registered_faction.register_event(/event/clockwork_servant_removed, src, nameof(src::on_servant_removed()))

/datum/action/function_call/Remove(mob/M)
	unregister_servant_removed()
	return ..()

/datum/action/function_call/proc/unregister_servant_removed()
	if(registered_faction)
		registered_faction.unregister_event(/event/clockwork_servant_removed, src, nameof(src::on_servant_removed()))
		registered_faction = null

/datum/action/function_call/proc/on_servant_removed(datum/mind/M, reason)
	if(!owner || !M || owner.mind != M)
		return
	Remove(owner)
	qdel(src)

/datum/action/function_call/Destroy()
	unregister_servant_removed()
	if(summoned_spear)
		var/obj/item/weapon/melee/clockwork_spear/S = summoned_spear
		summoned_spear = null
		qdel(S)
	..()

/datum/action/function_call/IsAvailable()
	if(!owner || !isclockworkservant(owner))
		return FALSE
	if(world.time < next_use)
		return FALSE
	return ..()

/datum/action/function_call/proc/start_cooldown()
	next_use = world.time + CLOCK_SPEAR_COOLDOWN
	if(owner)
		owner.update_action_buttons_icon()

/datum/action/function_call/Trigger()
	if(!IsAvailable())
		return FALSE
	if(summoned_spear)
		if(summoned_spear.loc == owner || owner.is_holding_item(summoned_spear))
			owner.visible_message("<span class='danger'>[owner]'s [summoned_spear.name] flickers and disappears!</span>")
			to_chat(owner, "<span class='brass'>You dismiss [summoned_spear].</span>")
			var/obj/item/weapon/melee/clockwork_spear/S = summoned_spear
			summoned_spear = null
			start_cooldown()
			qdel(S)
			return TRUE
		if(owner.put_in_hands(summoned_spear))
			owner.visible_message("<span class='danger'>A [summoned_spear.name] suddenly flickers into [owner]'s hands!</span>",
				"<span class='brass'>You recall [summoned_spear] to you.</span>")
			owner.update_action_buttons_icon()
		else
			to_chat(owner, "<span class='warning'>You need an empty hand to recall your [summoned_spear.name]!</span>")
		return TRUE
	if(!owner.find_empty_hand_index())
		to_chat(owner, "<span class='warning'>You need an empty hand to call forth your Ratvarian spear!</span>")
		return TRUE
	var/obj/item/weapon/melee/clockwork_spear/S = new(get_turf(owner), src)
	if(!owner.put_in_hands(S))
		qdel(S)
		return TRUE
	owner.visible_message("<span class='warning'>A [S.name] materializes in [owner]'s hands!</span>",
		"<span class='brass'>You call forth your [S.name]!</span>")
	owner.update_action_buttons_icon()
	return TRUE
