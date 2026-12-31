/obj/item/clockwork_slab
	name = "clockwork slab"
	desc = "A strange metal tablet. A clock in the center turns around and around."
	icon = 'icons/obj/clockwork/items.dmi'
	icon_state = "slab"
	throw_speed = 1
	throw_range = 5
	w_class = W_CLASS_SMALL
	slot_flags = SLOT_BELT
	flags = FPRINT | HEAR
	actions_types = list(/datum/action/item_action/clockwork_holomap)

	var/focus = null
	var/list/stored_components = list()
	var/list/quickbound = list()
	var/next_production = 0
	var/production_interval = CLOCK_SLAB_PRODUCTION_TIME
	var/hierophant_until = 0
	var/hierophant_started = 0
	var/datum/faction/clockwork/listened_faction = null
	var/mob/living/holomap_watcher = null
	var/image/holomap_image = null
	var/image/holomap_cursor = null
	var/holomap_image_z = 0

/obj/item/clockwork_slab/New()
	..()
	for(var/id in CLOCK_COMPONENT_IDS)
		stored_components[id] = 0
	next_production = world.time + CLOCK_SLAB_PRODUCTION_TIME
	processing_objects.Add(src)
	ensure_faction_listener()

/obj/item/clockwork_slab/Destroy()
	processing_objects.Remove(src)
	unregister_faction_listener()
	stop_holomap()
	return ..()

/obj/item/clockwork_slab/proc/ensure_faction_listener()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction || faction == listened_faction)
		return
	unregister_faction_listener()
	listened_faction = faction
	faction.register_event(/event/clockwork_area_claimed, src, nameof(src::on_clockwork_area_claimed()))
	faction.register_event(/event/clockwork_ark_state, src, nameof(src::on_clockwork_ark_state()))

/obj/item/clockwork_slab/proc/unregister_faction_listener()
	if(!listened_faction)
		return
	listened_faction.unregister_event(/event/clockwork_area_claimed, src, nameof(src::on_clockwork_area_claimed()))
	listened_faction.unregister_event(/event/clockwork_ark_state, src, nameof(src::on_clockwork_ark_state()))
	listened_faction = null

/obj/item/clockwork_slab/proc/on_clockwork_area_claimed(area/A, claimed)
	refresh_clockwork_holomap_claims()
	if(holomap_watcher)
		holomap_image_z = 0
		update_holomap()

/obj/item/clockwork_slab/proc/on_clockwork_ark_state(state)
	clockwork_slab_ark_state = state
	SStgui.update_uis(src)

/obj/item/clockwork_slab/proc/get_focus()
	if(focus in CLOCK_COMPONENT_IDS)
		return focus
	var/mob/living/holder = loc
	if(istype(holder) && holder.mind)
		var/datum/role/clockwork/servant/role = holder.mind.GetRole(CLOCKWORK_SERVANT)
		if(istype(role) && (role.focus in CLOCK_COMPONENT_IDS))
			return role.focus
	return null

/obj/item/clockwork_slab/proc/set_focus(new_focus)
	if(!(new_focus in CLOCK_COMPONENT_IDS))
		return FALSE
	focus = new_focus
	var/mob/living/holder = loc
	if(istype(holder) && holder.mind)
		var/datum/role/clockwork/servant/role = holder.mind.GetRole(CLOCKWORK_SERVANT)
		if(istype(role))
			role.focus = new_focus
	update_icon()
	return TRUE

/obj/item/clockwork_slab/proc/produce()
	var/mob/living/holder = loc
	if(!istype(holder) || holder.stat == DEAD || !holder.is_holding_item(src))
		return FALSE
	if(!isclockworkservant(holder))
		return FALSE
	var/focus_id = get_focus()
	if(!focus_id)
		return FALSE
	if(stored_components[focus_id] >= CLOCK_SLAB_CAPACITY)
		return FALSE
	stored_components[focus_id]++
	var/list/info = clockwork_component_info[focus_id]
	to_chat(holder, "<span class='notice'>Your slab ticks as it produces \a [info["name"]].</span>")
	return TRUE

/obj/item/clockwork_slab/process()
	if(!listened_faction)
		ensure_faction_listener()
	if(hierophant_until && world.time >= hierophant_until)
		hierophant_until = 0
		hierophant_started = 0
		update_icon()
	if(holomap_watcher)
		update_holomap()
	if(world.time < next_production)
		update_icon()
		return
	production_interval = CLOCK_SLAB_PRODUCTION_TIME
	var/mob/living/holder = loc
	if(istype(holder) && holder.is_holding_item(src) && isclockworkservant(holder))
		var/datum/faction/clockwork/faction = get_clockwork_faction()
		var/servants = 0
		if(faction)
			for(var/datum/role/clockwork/servant/R in faction.members)
				if(R.antag && R.antag.current)
					servants++
		if(servants > CLOCK_SLAB_SLOWDOWN_FREE)
			production_interval += min((servants - CLOCK_SLAB_SLOWDOWN_FREE) * CLOCK_SLAB_SLOWDOWN_PER_SERVANT, CLOCK_SLAB_SLOWDOWN_MAX)
	next_production = world.time + production_interval
	produce()
	update_icon()

/obj/item/clockwork_slab/update_icon()
	overlays = list()
	if(hierophant_active())
		var/hierophant_left = hierophant_until - world.time
		var/hierophant_total = max(hierophant_until - hierophant_started, 1)
		var/hierophant_stage = clamp(ceil(hierophant_left / hierophant_total * CLOCK_SLAB_OVERLAY_FRAMES), 1, CLOCK_SLAB_OVERLAY_FRAMES)
		overlays += "clock-[hierophant_stage]"
		return
	if(!production_interval || world.time >= next_production)
		return
	var/mob/living/holder = loc
	if(!istype(holder) || !holder.is_holding_item(src) || !isclockworkservant(holder))
		return
	var/progress = clamp(1 - (next_production - world.time) / production_interval, 0, 1)
	var/stage = round(progress * CLOCK_SLAB_OVERLAY_FRAMES)
	overlays += stage ? "clock-[stage]" : CLOCK_SLAB_OVERLAY_IDLE

/obj/item/clockwork_slab/attack_self(mob/living/user)
	if(!istype(user))
		return
	if(!isclockworkservant(user))
		// confused counts down once per mob Life tick, not per decisecond
		user.confused = max(user.confused, round(CLOCK_SLAB_READ_CONFUSION / SSmob.wait))
		if(iscultist(user))
			to_chat(user, "<span class='sinister'>You reek of blood. You've got a lot of nerve to even look at that slab.</span>")
			user.apply_damage(CLOCK_SLAB_CULTIST_BURN, BURN, user.get_active_hand_organ())
			user.visible_message("<span class='warning'>[user] recoils as \the [src] scorches [user]'s hands!</span>", "<span class='danger'>Your hands burn!</span>")
		else
			to_chat(user, "<span class='warning'>The symbols crawl across the slab, but you cannot make sense of any of them.</span>")
		return
	tgui_interact(user)

/obj/item/clockwork_slab/dropped(mob/user)
	stop_holomap()
	return ..()

/obj/item/clockwork_slab/examine(mob/user)
	..()
	if(isclockworkservant(user))
		if(hierophant_active())
			to_chat(user, "<span class='notice'>Its clock face glows with the Hierophant link.</span>")
		if(quickbound.len)
			var/list/bound_names = list()
			for(var/id in quickbound)
				var/datum/clockwork_scripture/S = get_clockwork_scripture(id)
				if(S)
					bound_names += S.name
			if(bound_names.len)
				to_chat(user, "<span class='notice'>Quickbind buttons: [jointext(bound_names, ", ")].</span>")
	else
		to_chat(user, "<span class='warning'>The markings are gibberish to you.</span>")

/obj/item/clockwork_slab/proc/quickbind_scripture(scripture_id)
	var/datum/clockwork_scripture/S = get_clockwork_scripture(scripture_id)
	if(!S || !S.quickbind_allowed)
		return FALSE
	if(scripture_id in quickbound)
		return FALSE
	if(quickbound.len >= CLOCK_QUICKBIND_MAX)
		return FALSE
	quickbound += scripture_id
	update_quickbind()
	return TRUE

/obj/item/clockwork_slab/proc/unbind_scripture(scripture_id)
	if(!(scripture_id in quickbound))
		return FALSE
	quickbound -= scripture_id
	update_quickbind()
	return TRUE

/obj/item/clockwork_slab/proc/update_quickbind()
	for(var/datum/action/item_action/clockwork_quickbind/Q in actions.Copy())
		qdel(Q)
	var/mob/living/holder = loc
	if(!istype(holder))
		holder = null
	for(var/id in quickbound)
		var/datum/clockwork_scripture/S = get_clockwork_scripture(id)
		if(!S)
			continue
		var/datum/action/item_action/clockwork_quickbind/Q = new(src)
		Q.scripture_id = S.id
		Q.name = S.name
		Q.desc = S.desc ? S.desc : S.plain_role
		Q.button_icon_state = S.id
		Q.UpdateButtonIcon()
		if(holder)
			Q.Grant(holder)
