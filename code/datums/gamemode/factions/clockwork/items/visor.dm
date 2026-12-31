/obj/item/clothing/glasses/judicial_visor
	name = "judicial visor"
	desc = "A strange purple-lensed visor. Looking at it inspires an odd sense of guilt."
	icon = 'icons/obj/clothing/glasses.dmi'
	icon_state = "judicial_visor"
	item_state = "judicial_visor"
	actions_types = list(/datum/action/item_action/judicial_visor)
	var/next_use = 0
	var/armed = FALSE
	var/mob/living/armed_user = null

/obj/item/clothing/glasses/judicial_visor/Destroy()
	disarm_targeting()
	..()

/obj/item/clothing/glasses/judicial_visor/item_action_slot_check(slot, mob/user)
	return slot == slot_glasses

/obj/item/clothing/glasses/judicial_visor/equipped(mob/living/user, slot)
	..()
	if(slot != slot_glasses)
		disarm_targeting()
		set_worn_state(FALSE, user)
		return
	if(isclockworkservant(user))
		set_worn_state(TRUE, user)
		to_chat(user, "<span class='brass'>Judicial visor active. Use the action button to gain the ability to smite the unworthy.</span>")
	else
		set_worn_state(FALSE, user)

/obj/item/clothing/glasses/judicial_visor/unequipped(mob/user, from_slot)
	..()
	disarm_targeting()
	set_worn_state(FALSE, user)

/obj/item/clothing/glasses/judicial_visor/dropped(mob/user)
	..()
	disarm_targeting()
	set_worn_state(FALSE, user)

/obj/item/clothing/glasses/judicial_visor/proc/set_worn_state(active, mob/living/user)
	icon_state = active ? "judicial_visor-on" : "judicial_visor"
	item_state = active ? "judicial_visor-on" : "judicial_visor"
	if(ishuman(user))
		var/mob/living/carbon/human/H = user
		H.update_inv_glasses()

/obj/item/clothing/glasses/judicial_visor/attack_self(mob/living/user)
	if(!isclockworkservant(user) || user.get_item_by_slot(slot_glasses) != src)
		return FALSE
	toggle_targeting(user)

/obj/item/clothing/glasses/judicial_visor/proc/toggle_targeting(mob/living/user)
	if(!user || !isclockworkservant(user) || user.get_item_by_slot(slot_glasses) != src)
		return FALSE
	if(world.time < next_use)
		to_chat(user, "<span class='warning'>The visor's lens is still dark and recharging.</span>")
		return FALSE
	if(armed)
		disarm_targeting()
		to_chat(user, "<span class='brass'>You dispel the power of \the [src].</span>")
		return FALSE
	armed = TRUE
	armed_user = user
	user.register_event(/event/uattack, src, nameof(src::visor_click()))
	to_chat(user, "<span class='brass'><i>You harness \the [src]'s power.</i> <b>Left-click a turf to place a judicial marker!</b></span>")
	return TRUE

/obj/item/clothing/glasses/judicial_visor/proc/disarm_targeting()
	if(armed && armed_user)
		armed_user.unregister_event(/event/uattack, src, nameof(src::visor_click()))
	armed = FALSE
	armed_user = null

/obj/item/clothing/glasses/judicial_visor/proc/visor_click(var/atom/atom)
	if(!armed || !armed_user)
		return FALSE
	var/mob/living/user = armed_user
	if(user.get_item_by_slot(slot_glasses) != src || !isclockworkservant(user) || user.stat != CONSCIOUS || world.time < next_use)
		disarm_targeting()
		return TRUE
	var/turf/T = get_turf(atom)
	if(!T || !(T in view(CLOCK_VISOR_RANGE, user)))
		disarm_targeting()
		to_chat(user, "<span class='warning'>That is beyond the visor's reach.</span>")
		return TRUE
	disarm_targeting()
	next_use = world.time + CLOCK_VISOR_COOLDOWN
	user.visible_message("<span class='warning'>[user]'s judicial visor fires a stream of energy at [T], creating a strange mark!</span>",
		"<span class='heavy_brass'>You direct \the [src]'s power to [T]. You must wait for some time before doing this again.</span>")
	user.whisper("Kneel, heathens!")
	new /obj/effect/clockwork/judicial_marker(T, user)
	if(ishuman(user))
		var/mob/living/carbon/human/H = user
		H.update_action_buttons_icon()
	return TRUE

/obj/effect/clockwork/judicial_marker
	name = "judicial marker"
	desc = "You get the feeling that you shouldn't be standing here."
	icon = 'icons/obj/clockwork/96x96.dmi'
	icon_state = "judgemarker"
	layer = BELOW_OBJ_LAYER
	pixel_x = -CLOCK_VISOR_MARKER_OFFSET
	pixel_y = -CLOCK_VISOR_MARKER_OFFSET
	var/mob/living/caster = null
	var/fired = FALSE
	var/smite_timer = null

/obj/effect/clockwork/judicial_marker/New(turf/loc, mob/living/caster)
	..()
	src.caster = caster
	for(var/mob/living/L in range(CLOCK_VISOR_RADIUS, src))
		if(isclockworkservant(L))
			continue
		L.Stun(CLOCK_VISOR_STUN)
	smite_timer = addtimer(new /callback(src, nameof(src::smite())), CLOCK_VISOR_DELAY, TIMER_STOPPABLE)

/obj/effect/clockwork/judicial_marker/Destroy()
	if(smite_timer)
		deltimer(smite_timer)
		smite_timer = null
	caster = null
	..()

/obj/effect/clockwork/judicial_marker/proc/smite()
	if(fired || gcDestroyed)
		return
	fired = TRUE
	icon_state = "judgeblast"
	name = "judicial blast"
	for(var/mob/living/L in range(CLOCK_VISOR_RADIUS, src))
		if(L.gcDestroyed || isclockworkservant(L))
			continue
		if(iscultist(L))
			L.adjust_fire_stacks(CLOCK_VISOR_CULTIST_FIRE_STACKS)
			L.ignite()
		L.visible_message("<span class='warning'>[L] is struck by a judicial explosion!</span>",
			"<span class='userdanger'>[issilicon(L) ? "ERROR: Motor servos disabled by external source!" : "An unseen force slams you into the ground!"]</span>")
		L.apply_damage(CLOCK_VISOR_DAMAGE, BRUTE)
	if(caster)
		to_chat(caster, "<span class='brass'><b>The visor's judgement falls.</b></span>")
	qdel(src)

/datum/action/item_action/judicial_visor
	name = "Judicial Visor"
	desc = "Call down judgement on a marked area."
	button_icon = 'icons/mob/actions_clockwork.dmi'
	icon_icon = 'icons/mob/actions_clockwork.dmi'
	button_icon_state = "scripture_judicial_visor"
	background_icon_state = "clock_spell_base"

/datum/action/item_action/judicial_visor/IsAvailable()
	if(!owner || !istype(target, /obj/item/clothing/glasses/judicial_visor))
		return FALSE
	var/mob/living/L = owner
	if(L.get_item_by_slot(slot_glasses) != target)
		return FALSE
	if(!isclockworkservant(owner))
		return FALSE
	return ..()

/datum/action/item_action/judicial_visor/Trigger()
	if(!IsAvailable())
		return FALSE
	var/obj/item/clothing/glasses/judicial_visor/V = target
	V.toggle_targeting(owner)
	return TRUE
