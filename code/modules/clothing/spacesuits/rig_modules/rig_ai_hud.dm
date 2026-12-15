// Mirrored HUD for the pAI slotted in a rigsuit: the rigsuit and movement part
// of the human HUD (hand slots, intent, move intent, pull, throw, drop, swap
// hands, the complete equip/inventory slot set, every rig action button the
// wearer has, internals/air). Health, alarms and the medical/status HUD are
// deliberately not mirrored. The human HUD elements mirrored here live in
// code/_onclick/hud/human.dm and their click handlers in screen_objects.dm; the
// rig action buttons are the wearer's own /datum/action/item_action buttons
// (code/datums/action.dm, action_button.dm).
//
// Object split (created/destroyed with the datum; rig-side follows slotting,
// body-side follows pai_neural_linked()):
//   Rig-side (Hardsuit Control): internals_obj; one rig_action mirror per rig
//     action button in wearer.actions (suit toggle, modules radial, helmet
//     light, module/helmet actions when present). modules_obj is the mirror of
//     toggle_rig_modules when the wearer has it (cell % in its tooltip name).
//   Body-side (Neural Link + implant): hands x2, intent_obj, pull_obj,
//     throw_obj, move_obj, swap_obj, drop_obj, rest_obj, resist_obj, equip_obj,
//     aim_obj (zone-select), kick_obj, bite_obj, gun_mode_obj (wearer's
//     client.gun_mode toggle), suit_obj, and the inventory slots back/belt/
//     l_store/r_store/w_uniform/wear_id/wear_mask/head/ears/glasses/gloves/
//     shoes. Each slot object holds one of the wearer's worn item atoms
//     registered in the pAI client's screen (hand_screen_items /
//     inventory_screen_items). Gun-mode targeting permission sub-buttons
//     (Allow TargetClick/Move/Run) are not mirrored: client.add_gun_icons()
//     creates them only while a gun on the wearer targets someone and they are
//     wearer.client targeting state controls.
//
// The objects live in /datum/pai_rig_hud (created while holds_controller and
// destroyed with the verb holder) so the tests can drive their Click() without
// a client; the client-only remainder (adding them to pilot.client.screen and
// seeing the sprites) is not exercised by the suite.

// Skin: the mirrored base objects copy the human HUD datum construction
// (human.dm/screen_objects.dm): icons/mob/screen1_White.dmi states (hand_active/
// inactive, intent_*, pull0/1, act_throw_off/drop/rest/resist/equip, hand1/hand2,
// back/belt/pocket/center/id/equip/hair/ears/glasses/gloves/shoes, zone_sel) and
// screen1.dmi for internals (internal-<gas>-0/1) and gun-mode (gun0/gun1).
// Worn item atoms and action-button glyphs stay native. The silicon/pAI identity
// of this HUD comes from being a pAI-owned mirror datum with its own click
// routing, not from recolouring the human wearer's UI. The sole robot-skin
// element is the IPC-style rig-cell battery indicator (icons/mob/pai_charge.dmi,
// Baystation12 charge states, CC-BY-SA 3.0).

// Default icon is the human HUD's default ui_style (human.dm human_hud()):
// icons/mob/screen1_White.dmi, where hand_active/inactive, intent_*, walking/
// running, act_drop, hand1/hand2, back/belt/pocket and act_throw_* exist.
// icons/mob/screen1.dmi lacks several of them.
/obj/abstract/screen/pai_rig
	icon = 'icons/mob/screen1_White.dmi'
	globalscreen = 1
	var/obj/item/rig_module/ai_container/owner
	///TRUE for body-control objects (need the full neural link), FALSE for rig-side ones (Hardsuit Control only).
	var/body_side = FALSE
	///The wearer's actual item atom registered in the pAI client's screen for this
	///slot (the human HUD renders item atoms themselves, not slot overlays).
	var/obj/item/screen_item = null

/obj/abstract/screen/pai_rig/Click(location, control, params)
	if(owner)
		owner.pai_hud_click(src, usr, params)
	return 1

/obj/abstract/screen/pai_rig/hand
	name = "hand"
	icon_state = "hand_inactive"
	body_side = TRUE
	var/hand_index = 1
	var/obj/item/held = null

/obj/abstract/screen/pai_rig/intent
	name = "intent"
	icon_state = "intent_help"
	body_side = TRUE

/obj/abstract/screen/pai_rig/pull
	name = "pull"
	icon_state = "pull0"
	body_side = TRUE

/obj/abstract/screen/pai_rig/throw
	name = "throw"
	icon_state = "act_throw_off"
	body_side = TRUE

// Mirrors the human move-intent button (human.dm:84-96, screen_objects.dm "mov_intent"):
// icon/state from the wearer's m_intent, click calls the human handler.
/obj/abstract/screen/pai_rig/move_intent
	name = "move intent"
	icon_state = "walking"
	body_side = TRUE

// Mirrors the human swap-hands button (human.dm:140-164, screen_objects.dm "hand").
/obj/abstract/screen/pai_rig/swap
	name = "swap hands"
	icon_state = "hand1"
	body_side = TRUE

// Second human swap button object (human.dm:153-164 puts hand1 at ui_swaphand1
// and hand2 at ui_swaphand2; the hand2 state is the SWAP label beside the hands).
/obj/abstract/screen/pai_rig/swap/second
	icon_state = "hand2"

// Mirrors the human drop button (human.dm:98-108, screen_objects.dm "drop").
/obj/abstract/screen/pai_rig/drop
	name = "drop"
	icon_state = "act_drop"
	body_side = TRUE

// Mirrors the human rest button (human.dm:260-271, screen_objects.dm "rest"):
// icon_state from wearer.resting, click runs wearer.lay_down()/rest_action().
/obj/abstract/screen/pai_rig/rest
	name = "rest"
	icon_state = "act_rest_off"
	body_side = TRUE

// Mirrors the human resist button (human.dm:248-258, screen_objects.dm "resist").
/obj/abstract/screen/pai_rig/resist
	name = "resist"
	icon_state = "act_resist"
	body_side = TRUE

// Mirrors the human quick-equip button (human.dm:284-293, screen_objects.dm "equip").
/obj/abstract/screen/pai_rig/equip
	name = "equip"
	icon_state = "act_equip"
	body_side = TRUE

// Mirrors the human zone-select/aim doll (human.dm:439-444, screen_objects.dm:
// 255-325): icon_state "zone_sel" plus the per-zone overlay from zone_sel.dmi.
/obj/abstract/screen/pai_rig/aim
	name = "damage zone"
	icon_state = "zone_sel"
	body_side = TRUE
	var/selecting = LIMB_CHEST

// Mirrors the human kick/bite attack-type buttons (human.dm:385-407,
// screen_objects.dm:440-457 -> human.set_attack_type(ATTACK_KICK/ATTACK_BITE)).
// States act_kick/act_kick_on and act_bite/act_bite_on follow wearer.attack_type.
/obj/abstract/screen/pai_rig/kick
	name = "kick"
	icon_state = "act_kick"
	body_side = TRUE

/obj/abstract/screen/pai_rig/bite
	name = "bite"
	icon_state = "act_bite"
	body_side = TRUE

// Mirrors the human gun-mode toggle button (human.dm:447-452, the
// /obj/abstract/screen/gun/mode datum; screen_objects.dm:637-638 calls
// usr.client.ToggleGunMode()). The mode state is server-side but client-bound:
// /client var/gun_mode (targeting.dm:256-260), flipped by /client/proc
// ToggleGunMode (targeting.dm:300-312), which also updates the wearer's
// gun_setting_icon. No wearer client -> no gun mode to read or toggle.
/obj/abstract/screen/pai_rig/gun_mode
	name = "Toggle Gun Mode"
	icon = 'icons/mob/screen1.dmi'
	icon_state = "gun0"
	body_side = TRUE

// Rig-side: mirrors the human internals/air indicator (human.dm:409-419, screen_objects.dm "internal").
// Rig-side battery/skin indicator at the human nutrition slot (Bay IPC pattern:
// /obj/screen/cells at ui_nutrition, charge0-charge4 / charge-empty).
// Sprites in icons/mob/pai_charge.dmi are ported from Baystation12
// Baystation12 robot HUD sheet charge0-charge4 + charge-empty, CC-BY-SA 3.0.
/obj/abstract/screen/pai_rig/battery
	name = "rig cell"
	icon = 'icons/mob/pai_charge.dmi'
	icon_state = "charge-empty"

/obj/abstract/screen/pai_rig/internals
	name = "internal"
	icon = 'icons/mob/screen1.dmi'
	icon_state = "internal-oxy-0"

// Mirrors one human inventory slot (human.dm inv_box rows): back, belt and the two pockets.
/obj/abstract/screen/pai_rig/inventory
	name = "inventory slot"
	body_side = TRUE
	var/slot_id
	var/obj/item/held = null

// Mirrors one rig action button the wearer has (the wearer's own
// /datum/action/item_action datum granted by the rig suit/helmet/parts). The
// icon/state copy the human action button's visible glyph; click triggers the
// action with the wearer as actor (modules radial opens on the pAI client).
/obj/abstract/screen/pai_rig/rig_action
	name = "rig action"
	icon = 'icons/obj/module.dmi'
	icon_state = "std_mod"
	var/datum/action/linked_action = null

// Mirrors the human HUD's worn-suit slot (o_clothing inv_box, human.dm:124-136: icon ui_style, state "equip").
/obj/abstract/screen/pai_rig/suit_storage
	name = "suit storage"
	icon_state = "equip"
	body_side = TRUE
	var/obj/item/held = null

/obj/abstract/screen/pai_rig/proc/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	return FALSE

/obj/abstract/screen/pai_rig/hand/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	wearer.activate_hand(hand_index)
	return TRUE

/obj/abstract/screen/pai_rig/intent/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	wearer.a_intent_change("right") //Same as the human HUD's act_intent click
	return TRUE

/// Mirrors the human pull indicator (screen_objects.dm "pull"): stops the wearer's
/// pull, or takes hold of the first pullable movable on the wearer's facing turf.
/obj/abstract/screen/pai_rig/pull/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(wearer.pulling)
		wearer.stop_pulling()
		return TRUE
	var/turf/ahead = get_step(get_turf(wearer), wearer.dir)
	if(!ahead)
		return FALSE
	for(var/atom/movable/AM in ahead)
		if(AM == wearer || AM.anchored || AM.density)
			continue
		wearer.start_pulling(AM)
		return TRUE
	return FALSE

/obj/abstract/screen/pai_rig/throw/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	return owner ? owner.throwkey_integrated_pai(user) : FALSE

/// Mirrors screen_objects.dm "mov_intent": carbon.toggle_move_intent(). Clientless
/// wearers have no hud_used.move_intent to write, so mirror its state transition.
/obj/abstract/screen/pai_rig/move_intent/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer || !iscarbon(wearer))
		return FALSE
	if(wearer.hud_used?.move_intent)
		wearer.toggle_move_intent()
	else
		switch(wearer.m_intent)
			if(M_INTENT_RUN)
				wearer.m_intent = M_INTENT_WALK
			if(M_INTENT_WALK)
				wearer.m_intent = M_INTENT_RUN
	return TRUE

/// Mirrors screen_objects.dm "hand"/"swap": usr.swap_hand() for the wearer.
/obj/abstract/screen/pai_rig/swap/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer)
		return FALSE
	wearer.swap_hand()
	return TRUE

/// Mirrors screen_objects.dm "drop": usr.drop_item_v() for the wearer.
/obj/abstract/screen/pai_rig/drop/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer)
		return FALSE
	return wearer.drop_item_v()

/// Mirrors screen_objects.dm "internal": carbon.toggle_internals(usr), with the
/// wearer as the actor (the human button's usr is the wearer).
/obj/abstract/screen/pai_rig/internals/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer || !iscarbon(wearer) || wearer.incapacitated())
		return FALSE
	return wearer.toggle_internals(wearer)

/// Mirrors screen_objects.dm inventory slots: an active-hand item is equipped to
/// the slot; an empty hand opens a storage container to the pAI (show_to) or runs
/// the wearer-actor slot interaction (attack_ui) for plain worn items.
/obj/abstract/screen/pai_rig/inventory/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer || !slot_id)
		return FALSE
	if(wearer.get_active_hand())
		var/prev_usr = usr
		usr = wearer
		wearer.attack_ui(slot_id)
		usr = prev_usr
		return TRUE
	var/obj/item/worn = wearer.get_item_by_slot(slot_id)
	if(!worn)
		return FALSE
	if(istype(worn, /obj/item/weapon/storage))
		return owner ? owner.show_storage_to(worn, user) : FALSE
	var/prev_usr = usr
	usr = wearer
	wearer.attack_ui(slot_id)
	usr = prev_usr
	return TRUE

/// Mirrors screen_objects.dm "rest": usr.lay_down() (falls back to its rest_action()
/// state toggle for a clientless wearer, since lay_down checks client.move_delayer).
/obj/abstract/screen/pai_rig/rest/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer || !isliving(wearer))
		return FALSE
	var/prev_usr = usr
	usr = wearer
	if(wearer.client)
		wearer.lay_down()
	else
		wearer.rest_action()
	usr = prev_usr
	return TRUE

/// Mirrors screen_objects.dm "resist": usr.resist() with the wearer as actor.
/obj/abstract/screen/pai_rig/resist/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer || !isliving(wearer))
		return FALSE
	var/prev_usr = usr
	usr = wearer
	wearer.resist()
	usr = prev_usr
	return TRUE

/// Mirrors screen_objects.dm "equip": carbon.quick_equip() with the wearer as actor.
/obj/abstract/screen/pai_rig/equip/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer || !iscarbon(wearer))
		return FALSE
	var/prev_usr = usr
	usr = wearer
	wearer.quick_equip()
	usr = prev_usr
	return TRUE

/// Mirrors screen_objects.dm zone_sel Click: forwards the click params to the
/// wearer's own zone_sel datum with the wearer as usr (the human object maps
/// icon-x/icon-y to a limb via its own switch; no zone table is duplicated here).
/obj/abstract/screen/pai_rig/aim/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer)
		return FALSE
	if(!wearer.zone_sel)
		wearer.zone_sel = new /obj/abstract/screen/zone_sel
	var/prev_usr = usr
	usr = wearer
	. = wearer.zone_sel.Click(null, null, params)
	usr = prev_usr
	if(!.)
		. = TRUE

/// Mirrors screen_objects.dm "kick": wearer.set_attack_type(ATTACK_KICK). The
/// human proc writes wearer.kick_icon/bite_icon, so give a clientless wearer
/// stub screen objects to avoid a null write (production has the human HUD ones).
/obj/abstract/screen/pai_rig/kick/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer || !ishuman(wearer))
		return FALSE
	if(!wearer.kick_icon)
		wearer.kick_icon = new /obj/abstract/screen
	if(!wearer.bite_icon)
		wearer.bite_icon = new /obj/abstract/screen
	var/prev_usr = usr
	usr = wearer
	wearer.set_attack_type(ATTACK_KICK)
	usr = prev_usr
	return TRUE

/// Mirrors screen_objects.dm "bite": wearer.set_attack_type(ATTACK_BITE).
/obj/abstract/screen/pai_rig/bite/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer || !ishuman(wearer))
		return FALSE
	if(!wearer.kick_icon)
		wearer.kick_icon = new /obj/abstract/screen
	if(!wearer.bite_icon)
		wearer.bite_icon = new /obj/abstract/screen
	var/prev_usr = usr
	usr = wearer
	wearer.set_attack_type(ATTACK_BITE)
	usr = prev_usr
	return TRUE

/// Mirrors screen_objects.dm "Toggle Gun Mode": usr.client.ToggleGunMode() with
/// the wearer as usr. The state lives on the wearer's /client (targeting.dm:260);
/// without a connected wearer client there is no gun mode to toggle.
/obj/abstract/screen/pai_rig/gun_mode/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!wearer || !wearer.client)
		return FALSE
	var/prev_usr = usr
	usr = wearer
	wearer.client.ToggleGunMode()
	usr = prev_usr
	return TRUE

/// Triggers the mirrored action's own handler (action.dm:231/241/253) with the
/// wearer as actor. The modules radial is opened on the pAI's client, like the
/// pre-existing mirrored button; the rig's toggle_module_menu accepts the
/// slotted controller for that.
/obj/abstract/screen/pai_rig/rig_action/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	if(!linked_action || QDELETED(linked_action))
		return FALSE
	var/datum/action/A = linked_action
	if(!A.IsAvailable())
		return FALSE
	if(istype(A, /datum/action/item_action/toggle_rig_modules))
		if(!owner?.rig)
			return FALSE
		owner.rig.toggle_module_menu(user) //The same radial the wearer gets, shown to the pAI's client
		return TRUE
	var/prev_owner = A.owner
	var/prev_usr = usr
	A.owner = wearer
	usr = wearer
	. = A.Trigger()
	usr = prev_usr
	A.owner = prev_owner

/obj/abstract/screen/pai_rig/suit_storage/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user, var/params)
	return owner ? owner.open_wearer_storage(user) : FALSE

/datum/pai_rig_hud
	var/obj/item/rig_module/ai_container/owner
	var/mob/living/silicon/pai/pilot
	var/obj/abstract/screen/pai_rig/hand/left_hand
	var/obj/abstract/screen/pai_rig/hand/right_hand
	var/obj/abstract/screen/pai_rig/intent/intent_obj
	var/obj/abstract/screen/pai_rig/pull/pull_obj
	var/obj/abstract/screen/pai_rig/throw/throw_obj
	var/obj/abstract/screen/pai_rig/move_intent/move_obj
	var/obj/abstract/screen/pai_rig/swap/swap_obj
	var/obj/abstract/screen/pai_rig/swap/second/swap_obj2
	var/obj/abstract/screen/pai_rig/drop/drop_obj
	var/obj/abstract/screen/pai_rig/rest/rest_obj
	var/obj/abstract/screen/pai_rig/resist/resist_obj
	var/obj/abstract/screen/pai_rig/equip/equip_obj
	var/obj/abstract/screen/pai_rig/aim/aim_obj
	var/obj/abstract/screen/pai_rig/kick/kick_obj
	var/obj/abstract/screen/pai_rig/bite/bite_obj
	var/obj/abstract/screen/pai_rig/gun_mode/gun_mode_obj
	var/obj/abstract/screen/pai_rig/rig_action/modules_obj
	var/obj/abstract/screen/pai_rig/internals/internals_obj
	var/obj/abstract/screen/pai_rig/battery/battery_obj
	var/list/obj/abstract/screen/pai_rig/rig_action/action_objs = list()
	var/obj/abstract/screen/pai_rig/suit_storage/suit_obj
	var/obj/abstract/screen/pai_rig/inventory/back_slot
	var/obj/abstract/screen/pai_rig/inventory/belt_slot
	var/obj/abstract/screen/pai_rig/inventory/l_store_slot
	var/obj/abstract/screen/pai_rig/inventory/r_store_slot
	var/obj/abstract/screen/pai_rig/inventory/w_uniform_slot
	var/obj/abstract/screen/pai_rig/inventory/wear_id_slot
	var/obj/abstract/screen/pai_rig/inventory/wear_mask_slot
	var/obj/abstract/screen/pai_rig/inventory/head_slot
	var/obj/abstract/screen/pai_rig/inventory/ears_slot
	var/obj/abstract/screen/pai_rig/inventory/glasses_slot
	var/obj/abstract/screen/pai_rig/inventory/gloves_slot
	var/obj/abstract/screen/pai_rig/inventory/shoes_slot
	var/list/obj/abstract/screen/pai_rig/objects = list()
	///The wearer's held/worn item atoms currently registered in the pAI client's
	///screen (the human HUD mechanism: the item atom itself, one per slot), split
	///per hand and per equip/inventory slot for the tests.
	var/list/obj/item/hand_screen_items = list()
	var/list/obj/item/inventory_screen_items = list()

/// Adds every mirrored object and the registered item atoms to a client screen
/// list (idempotent, works on a null list too, e.g. after Login's reset_screen()
/// empties client.screen).
/datum/pai_rig_hud/proc/add_to_screen(var/list/screen_list)
	if(!islist(screen_list))
		return FALSE
	screen_list |= objects
	screen_list |= hand_screen_items
	screen_list |= inventory_screen_items
	return TRUE

/// Adds the mirrored objects to a client's screen. Split from add_to_screen so the
/// registration can be pinned headlessly (no /client can exist in a test).
/datum/pai_rig_hud/proc/add_to_client(var/client/C)
	if(!C)
		return FALSE
	return add_to_screen(C.screen)

/// Called on slot, on update and from pai/Login() so a client arriving or
/// reconnecting after slotting gets the objects back (Login runs reset_screen()).
/datum/pai_rig_hud/proc/sync_client()
	if(pilot?.client)
		add_to_client(pilot.client)

/// Registry list for a slot object: hand slots or equip/inventory slots.
/datum/pai_rig_hud/proc/slot_registry(var/obj/abstract/screen/pai_rig/slot)
	if(istype(slot, /obj/abstract/screen/pai_rig/hand))
		return hand_screen_items
	return inventory_screen_items

/// Mirrors the human HUD's slot rendering: the wearer's actual item atom is put in
/// the pAI client's screen (human put_in_hand adds it to the wearer's client screen
/// and the update_inv_* procs give it its slot's screen_loc; hidden-inventory slots
/// get the slot anchor from hidden_inventory_update, which the equip slots below
/// reproduce directly). The atom is shared between both clients; the wearer's own
/// screen entry is untouched.
/datum/pai_rig_hud/proc/sync_slot_item(var/obj/abstract/screen/pai_rig/slot, var/obj/item/I)
	if(!slot)
		return
	var/inv_slot = istype(slot, /obj/abstract/screen/pai_rig/inventory) || istype(slot, /obj/abstract/screen/pai_rig/suit_storage)
	if(slot.screen_item == I)
		// Keep the shared item atom anchored and above the slot background even if
		// the wearer HUD never set its screen_loc (clientless wearer) or reset it.
		if(I && inv_slot)
			I.screen_loc = slot.screen_loc
			I.plane = HUD_PLANE
			I.layer = HUD_ITEM_LAYER
		return
	clear_slot_item(slot)
	if(!I)
		return
	if(inv_slot)
		I.screen_loc = slot.screen_loc
		I.plane = HUD_PLANE
		I.layer = HUD_ITEM_LAYER
	slot.screen_item = I
	var/list/registry = slot_registry(slot)
	registry |= I
	if(pilot?.client)
		pilot.client.screen |= I

/// Drops one slot's item atom from the pAI client's screen (never from the wearer's).
/datum/pai_rig_hud/proc/clear_slot_item(var/obj/abstract/screen/pai_rig/slot)
	if(!slot?.screen_item)
		return
	var/obj/item/I = slot.screen_item
	slot.screen_item = null
	var/list/registry = slot_registry(slot)
	registry -= I
	if(pilot?.client)
		pilot.client.screen -= I

/// The human internals icon state (human/update_internals, internals.dm:100-109).
/datum/pai_rig_hud/proc/internals_icon_state(var/mob/living/carbon/human/wearer)
	if(!wearer)
		return "internal-oxy-0"
	var/breath_string = "oxy"
	if(wearer.species)
		switch(wearer.species.breath_type)
			if(GAS_NITROGEN)
				breath_string = "nitro"
			if(GAS_PLASMA)
				breath_string = "plasma"
	return "internal-[breath_string]-[wearer.internal ? "1" : "0"]"

/// Bay IPC battery formula: clamp(ceil(C.percent()/25), 0, 4), charge-empty when no cell.
/datum/pai_rig_hud/proc/battery_icon_state(var/obj/item/weapon/cell/C)
	if(!C)
		return "charge-empty"
	var/level = clamp(ceil(C.percent() / 25), 0, 4)
	return "charge[level]"

/datum/pai_rig_hud/proc/is_rig_action(var/datum/action/A)
	if(!owner?.rig || !A || QDELETED(A))
		return FALSE
	if(!istype(A, /datum/action/item_action))
		return FALSE
	var/obj/item/target = A.target
	if(!istype(target))
		return FALSE
	if(target == owner.rig)
		return TRUE
	if(target in owner.rig.all_hardsuit_parts)
		return TRUE
	if(istype(target, /obj/item/rig_module) && target:rig == owner.rig)
		return TRUE
	return FALSE

/datum/pai_rig_hud/proc/action_obj_for(var/datum/action/A)
	for(var/obj/abstract/screen/pai_rig/rig_action/R in action_objs)
		if(R.linked_action == A)
			return R
	return null

/// Same formula as /datum/hud/proc/ButtonNumberToScreenCoords (action_button.dm:119-128):
/// the action-bar slot assigned by /mob/proc/update_action_buttons (action_button.dm:92-99).
/datum/pai_rig_hud/proc/action_bar_loc(var/number)
	var/row = round((number - 1) / 10)
	var/col = ((number - 1) % 10) + 1
	var/col_off = 4 + 2 * col
	return "WEST+[col-1]:[col_off],NORTH[row ? "-[row]" : "+0"]:-6"

/// The human action button position for A: its dragged slot when moved, otherwise
/// the action-bar slot for its index among all wearer.actions (update_action_buttons,
/// action_button.dm:77-101). The source button's own screen_loc is kept in step so
/// a clientless wearer (no update_action_buttons run) still exposes the same anchor.
/datum/pai_rig_hud/proc/action_button_loc(var/datum/action/A, var/mob/living/carbon/human/wearer, var/obj/abstract/screen/movable/action_button/B = null)
	if(!A || !wearer)
		return null
	if(B?.moved)
		return B.moved
	var/number = 0
	for(var/datum/action/other in wearer.actions)
		number++
		if(other == A)
			return action_bar_loc(number)
	return null

/// Builds the mirror exactly the way the human action button datum builds its own
/// button (datum/action/UpdateButtonIcon + ApplyIcon, action.dm:89-156): bordered
/// base icon/state (icons/mob/actions.dmi "bg_default"), the action glyph as an
/// overlay (custom icon_icon/button_icon_state for toggle_rig_modules; the target
/// item appearance for suit toggle / helmet light / module actions) and the
/// availability colour. The modules mirror keeps the cell reading in its tooltip.
/datum/pai_rig_hud/proc/refresh_action_obj(var/obj/abstract/screen/pai_rig/rig_action/R)
	var/datum/action/A = R.linked_action
	if(!A)
		return
	if(A.button)
		A.UpdateButtonIcon() //Human datum builds the bordered button itself
		R.icon = A.button.icon
		R.icon_state = A.button.icon_state
		R.color = A.button.color
		R.overlays = A.button.overlays.Copy()
		R.layer = A.button.layer
		R.plane = A.button.plane
	if(istype(A, /datum/action/item_action/toggle_rig_modules))
		var/obj/item/weapon/cell/C = owner?.rig?.get_cell()
		R.name = "rig modules (cell [C ? "[C.percent()]%" : "--"])"
	else
		R.name = A.name

/// Reconciles one mirror per rig action button in wearer.actions. Called from
/// update() (suit process / clicks / slot paths refresh the HUD).
/datum/pai_rig_hud/proc/sync_rig_actions()
	if(!owner)
		return
	var/mob/living/carbon/human/wearer = owner.get_worn_wearer()
	var/list/wanted = list()
	if(wearer)
		for(var/datum/action/A in wearer.actions)
			if(is_rig_action(A))
				wanted += A
	for(var/obj/abstract/screen/pai_rig/rig_action/R in action_objs.Copy())
		if(!(R.linked_action in wanted))
			action_objs -= R
			objects -= R
			if(pilot?.client && pilot.client.screen)
				pilot.client.screen -= R
			qdel(R)
	for(var/datum/action/A in wanted)
		if(!action_obj_for(A))
			var/obj/abstract/screen/pai_rig/rig_action/R = new
			R.owner = owner
			R.linked_action = A
			action_objs += R
			objects += R
	modules_obj = null
	for(var/obj/abstract/screen/pai_rig/rig_action/R in action_objs)
		var/datum/action/A = R.linked_action
		var/obj/abstract/screen/movable/action_button/B = A?.button
		//Same position as the source action button (dragged slot if moved, else the
		//human action-bar slot for its index in wearer.actions).
		R.screen_loc = action_button_loc(A, wearer, B)
		if(B && !B.moved)
			B.screen_loc = R.screen_loc
		if(istype(A, /datum/action/item_action/toggle_rig_modules))
			modules_obj = R
		refresh_action_obj(R)

/datum/pai_rig_hud/New(var/obj/item/rig_module/ai_container/holder, var/mob/living/silicon/pai/slotted)
	owner = holder
	pilot = slotted
	//Rig-side objects: Hardsuit Control (slotted with SOFT_HC). Always present while slotted.
	internals_obj = new /obj/abstract/screen/pai_rig/internals
	internals_obj.owner = holder
	internals_obj.screen_loc = ui_internal
	battery_obj = new /obj/abstract/screen/pai_rig/battery
	battery_obj.owner = holder
	battery_obj.screen_loc = "EAST-1:[28*PIXEL_MULTIPLIER],CENTER-2:[11*PIXEL_MULTIPLIER]"
	objects = list(internals_obj, battery_obj)
	add_to_client(pilot?.client)
	update() //Creates the rig action mirrors if the wearer has them and the body-side objects if linked

/// Body-control objects (hands, intent, movement, inventory, suit storage): only while pai_neural_linked().
/datum/pai_rig_hud/proc/add_body_objects()
	if(left_hand || !owner || !pilot)
		return
	var/mob/living/silicon/pai/slotted = pilot
	if(!owner.pai_neural_linked(slotted))
		return
	//Hand objects are held_items slots, like the human HUD: right_hand is hand index 1
	//(GRASP_RIGHT_HAND) and left_hand is index 2, at the same get_held_item_ui_location
	//the human HUD uses, so the registered item atom lines up on top of its slot.
	var/mob/living/carbon/human/wearer = owner.get_worn_wearer()
	left_hand = new /obj/abstract/screen/pai_rig/hand
	left_hand.owner = owner
	left_hand.hand_index = 2
	left_hand.screen_loc = wearer ? wearer.get_held_item_ui_location(2) : ui_swaphand2
	right_hand = new /obj/abstract/screen/pai_rig/hand
	right_hand.owner = owner
	right_hand.hand_index = 1
	right_hand.screen_loc = wearer ? wearer.get_held_item_ui_location(1) : ui_swaphand1
	intent_obj = new /obj/abstract/screen/pai_rig/intent
	intent_obj.owner = owner
	intent_obj.screen_loc = ui_acti
	pull_obj = new /obj/abstract/screen/pai_rig/pull
	pull_obj.owner = owner
	pull_obj.screen_loc = ui_pull_resist
	throw_obj = new /obj/abstract/screen/pai_rig/throw
	throw_obj.owner = owner
	throw_obj.screen_loc = ui_drop_throw
	move_obj = new /obj/abstract/screen/pai_rig/move_intent
	move_obj.owner = owner
	move_obj.screen_loc = ui_movi
	swap_obj = new /obj/abstract/screen/pai_rig/swap
	swap_obj.owner = owner
	swap_obj.screen_loc = ui_swaphand1
	swap_obj2 = new /obj/abstract/screen/pai_rig/swap/second
	swap_obj2.owner = owner
	swap_obj2.screen_loc = ui_swaphand2
	drop_obj = new /obj/abstract/screen/pai_rig/drop
	drop_obj.owner = owner
	drop_obj.screen_loc = ui_dropbutton
	rest_obj = new /obj/abstract/screen/pai_rig/rest
	rest_obj.owner = owner
	rest_obj.screen_loc = ui_rest
	resist_obj = new /obj/abstract/screen/pai_rig/resist
	resist_obj.owner = owner
	resist_obj.screen_loc = ui_pull_resist //Same shared pull/resist anchor as the human HUD (human.dm:252)
	equip_obj = new /obj/abstract/screen/pai_rig/equip
	equip_obj.owner = owner
	equip_obj.screen_loc = ui_equip
	aim_obj = new /obj/abstract/screen/pai_rig/aim
	aim_obj.owner = owner
	aim_obj.screen_loc = ui_zonesel
	kick_obj = new /obj/abstract/screen/pai_rig/kick
	kick_obj.owner = owner
	kick_obj.screen_loc = ui_kick_bite
	bite_obj = new /obj/abstract/screen/pai_rig/bite
	bite_obj.owner = owner
	bite_obj.screen_loc = ui_kick_bite
	gun_mode_obj = new /obj/abstract/screen/pai_rig/gun_mode
	gun_mode_obj.owner = owner
	gun_mode_obj.screen_loc = ui_gun_select
	suit_obj = new /obj/abstract/screen/pai_rig/suit_storage
	suit_obj.owner = owner
	suit_obj.screen_loc = ui_oclothing
	back_slot = new /obj/abstract/screen/pai_rig/inventory
	back_slot.owner = owner
	back_slot.slot_id = slot_back
	back_slot.icon_state = "back"
	back_slot.screen_loc = ui_back
	belt_slot = new /obj/abstract/screen/pai_rig/inventory
	belt_slot.owner = owner
	belt_slot.slot_id = slot_belt
	belt_slot.icon_state = "belt"
	belt_slot.screen_loc = ui_belt
	l_store_slot = new /obj/abstract/screen/pai_rig/inventory
	l_store_slot.owner = owner
	l_store_slot.slot_id = slot_l_store
	l_store_slot.icon_state = "pocket"
	l_store_slot.screen_loc = ui_storage1
	r_store_slot = new /obj/abstract/screen/pai_rig/inventory
	r_store_slot.owner = owner
	r_store_slot.slot_id = slot_r_store
	r_store_slot.icon_state = "pocket"
	r_store_slot.screen_loc = ui_storage2
	w_uniform_slot = new /obj/abstract/screen/pai_rig/inventory
	w_uniform_slot.owner = owner
	w_uniform_slot.slot_id = slot_w_uniform
	w_uniform_slot.icon_state = "center"
	w_uniform_slot.screen_loc = ui_iclothing
	wear_id_slot = new /obj/abstract/screen/pai_rig/inventory
	wear_id_slot.owner = owner
	wear_id_slot.slot_id = slot_wear_id
	wear_id_slot.icon_state = "id"
	wear_id_slot.screen_loc = ui_id
	wear_mask_slot = new /obj/abstract/screen/pai_rig/inventory
	wear_mask_slot.owner = owner
	wear_mask_slot.slot_id = slot_wear_mask
	wear_mask_slot.icon_state = "equip"
	wear_mask_slot.screen_loc = ui_mask
	head_slot = new /obj/abstract/screen/pai_rig/inventory
	head_slot.owner = owner
	head_slot.slot_id = slot_head
	head_slot.icon_state = "hair"
	head_slot.screen_loc = ui_head
	ears_slot = new /obj/abstract/screen/pai_rig/inventory
	ears_slot.owner = owner
	ears_slot.slot_id = slot_ears
	ears_slot.icon_state = "ears"
	ears_slot.screen_loc = ui_ears
	glasses_slot = new /obj/abstract/screen/pai_rig/inventory
	glasses_slot.owner = owner
	glasses_slot.slot_id = slot_glasses
	glasses_slot.icon_state = "glasses"
	glasses_slot.screen_loc = ui_glasses
	gloves_slot = new /obj/abstract/screen/pai_rig/inventory
	gloves_slot.owner = owner
	gloves_slot.slot_id = slot_gloves
	gloves_slot.icon_state = "gloves"
	gloves_slot.screen_loc = ui_gloves
	shoes_slot = new /obj/abstract/screen/pai_rig/inventory
	shoes_slot.owner = owner
	shoes_slot.slot_id = slot_shoes
	shoes_slot.icon_state = "shoes"
	shoes_slot.screen_loc = ui_shoes
	var/list/added = list(left_hand, right_hand, intent_obj, pull_obj, throw_obj, move_obj, swap_obj, swap_obj2, drop_obj, rest_obj, resist_obj, equip_obj, aim_obj, kick_obj, bite_obj, gun_mode_obj, suit_obj, back_slot, belt_slot, l_store_slot, r_store_slot, w_uniform_slot, wear_id_slot, wear_mask_slot, head_slot, ears_slot, glasses_slot, gloves_slot, shoes_slot)
	objects += added
	sync_client()

/// Drops the body-side objects when the neural link goes away (implant removed mid-session).
/datum/pai_rig_hud/proc/remove_body_objects()
	if(!left_hand)
		return
	var/list/removed = list(left_hand, right_hand, intent_obj, pull_obj, throw_obj, move_obj, swap_obj, swap_obj2, drop_obj, rest_obj, resist_obj, equip_obj, aim_obj, kick_obj, bite_obj, gun_mode_obj, suit_obj, back_slot, belt_slot, l_store_slot, r_store_slot, w_uniform_slot, wear_id_slot, wear_mask_slot, head_slot, ears_slot, glasses_slot, gloves_slot, shoes_slot)
	for(var/obj/abstract/screen/pai_rig/O in removed)
		clear_slot_item(O)
	objects -= removed
	if(pilot?.client && pilot.client.screen)
		pilot.client.screen -= removed
	for(var/obj/abstract/screen/pai_rig/O in removed)
		qdel(O)
	left_hand = null
	right_hand = null
	intent_obj = null
	pull_obj = null
	throw_obj = null
	move_obj = null
	swap_obj = null
	swap_obj2 = null
	drop_obj = null
	rest_obj = null
	resist_obj = null
	equip_obj = null
	aim_obj = null
	kick_obj = null
	bite_obj = null
	gun_mode_obj = null
	suit_obj = null
	back_slot = null
	belt_slot = null
	l_store_slot = null
	r_store_slot = null
	w_uniform_slot = null
	wear_id_slot = null
	wear_mask_slot = null
	head_slot = null
	ears_slot = null
	glasses_slot = null
	gloves_slot = null
	shoes_slot = null

/datum/pai_rig_hud/Destroy()
	remove_from_client()
	for(var/obj/abstract/screen/pai_rig/O in objects)
		qdel(O)
	objects.Cut()
	hand_screen_items.Cut()
	inventory_screen_items.Cut()
	left_hand = null
	right_hand = null
	intent_obj = null
	pull_obj = null
	throw_obj = null
	move_obj = null
	swap_obj = null
	swap_obj2 = null
	drop_obj = null
	rest_obj = null
	resist_obj = null
	equip_obj = null
	aim_obj = null
	kick_obj = null
	bite_obj = null
	gun_mode_obj = null
	suit_obj = null
	back_slot = null
	belt_slot = null
	l_store_slot = null
	r_store_slot = null
	w_uniform_slot = null
	wear_id_slot = null
	wear_mask_slot = null
	head_slot = null
	ears_slot = null
	glasses_slot = null
	gloves_slot = null
	shoes_slot = null
	modules_obj = null
	action_objs.Cut()
	internals_obj = null
	battery_obj = null
	owner = null
	pilot = null
	return ..()

/datum/pai_rig_hud/proc/remove_from_client()
	if(pilot?.client && pilot.client.screen)
		pilot.client.screen -= objects
		pilot.client.screen -= hand_screen_items
		pilot.client.screen -= inventory_screen_items

/// Refreshes the mirrored state from the wearer and the rig.
/datum/pai_rig_hud/proc/update()
	if(!owner)
		return
	var/mob/living/carbon/human/wearer = owner.get_worn_wearer()
	//Rig-side objects (Hardsuit Control): always present while slotted. One mirror
	//per rig action button the wearer has (the cell reading lives in the modules
	//button tooltip; there is no floating maptext).
	sync_rig_actions()
	internals_obj.icon_state = internals_icon_state(wearer)
	battery_obj.icon_state = battery_icon_state(owner.rig?.get_cell())
	//Body-side objects follow the current linkage: created when the implant goes in
	//mid-slot, dropped when it comes out.
	var/mob/living/silicon/pai/slotted = pilot
	if(owner.pai_neural_linked(slotted))
		add_body_objects()
	else
		remove_body_objects()
	if(left_hand)
		//Slots are held_items indexes (right_hand = 1, left_hand = 2); the active-hand
		//styling moves between them on swap, exactly like the human HUD's hand objects.
		var/obj/item/right_item = wearer ? wearer.get_held_item_by_index(1) : null
		var/obj/item/left_item = wearer ? wearer.get_held_item_by_index(2) : null
		right_hand.held = right_item
		left_hand.held = left_item
		right_hand.icon_state = (wearer && wearer.active_hand == 1) ? "hand_active" : "hand_inactive"
		left_hand.icon_state = (wearer && wearer.active_hand == 2) ? "hand_active" : "hand_inactive"
		right_hand.name = "hand: [right_item ? right_item.name : "empty"]"
		left_hand.name = "hand: [left_item ? left_item.name : "empty"]"
		sync_slot_item(right_hand, right_item)
		sync_slot_item(left_hand, left_item)
		intent_obj.icon_state = "intent_[wearer ? wearer.a_intent : "help"]"
		pull_obj.icon_state = (wearer && wearer.pulling) ? "pull1" : "pull0"
		throw_obj.icon_state = "act_throw_off"
		drop_obj.icon_state = "act_drop" // human.dm drop object state; throw mode does not change it
		move_obj.icon_state = (wearer && wearer.m_intent == M_INTENT_RUN) ? "running" : "walking"
		rest_obj.icon_state = (wearer && wearer.resting) ? "act_rest_on" : "act_rest_off"
		//Aim doll: icon_state stays zone_sel; the per-zone overlay follows the
		//wearer's own zone_sel.selecting (synced on every suit refresh/click).
		aim_obj.selecting = (wearer && wearer.zone_sel) ? wearer.zone_sel.selecting : LIMB_CHEST
		aim_obj.overlays.len = 0
		aim_obj.overlays += image('icons/mob/zone_sel.dmi', "[aim_obj.selecting]")
		//Kick/bite attack-type buttons follow wearer.attack_type (states written by
		//human.set_attack_type, human.dm:1896-1911).
		kick_obj.icon_state = (ishuman(wearer) && wearer.attack_type == ATTACK_KICK) ? "act_kick_on" : "act_kick"
		bite_obj.icon_state = (ishuman(wearer) && wearer.attack_type == ATTACK_BITE) ? "act_bite_on" : "act_bite"
		//Gun mode is the wearer client's server-side /client.gun_mode (targeting.dm:260).
		gun_mode_obj.icon_state = "gun[(wearer && wearer.client && wearer.client.gun_mode) ? 1 : 0]"
		suit_obj.held = wearer ? wearer.get_item_by_slot(slot_wear_suit) : null
		sync_slot_item(suit_obj, suit_obj.held)
		//Complete equip/inventory set: each slot shows the atom the human HUD puts
		//in that slot (items are already positioned by human update_inv_*).
		back_slot.held = wearer ? wearer.get_item_by_slot(slot_back) : null
		belt_slot.held = wearer ? wearer.get_item_by_slot(slot_belt) : null
		l_store_slot.held = wearer ? wearer.get_item_by_slot(slot_l_store) : null
		r_store_slot.held = wearer ? wearer.get_item_by_slot(slot_r_store) : null
		w_uniform_slot.held = wearer ? wearer.get_item_by_slot(slot_w_uniform) : null
		wear_id_slot.held = wearer ? wearer.get_item_by_slot(slot_wear_id) : null
		wear_mask_slot.held = wearer ? wearer.get_item_by_slot(slot_wear_mask) : null
		head_slot.held = wearer ? wearer.get_item_by_slot(slot_head) : null
		ears_slot.held = wearer ? wearer.get_item_by_slot(slot_ears) : null
		glasses_slot.held = wearer ? wearer.get_item_by_slot(slot_glasses) : null
		gloves_slot.held = wearer ? wearer.get_item_by_slot(slot_gloves) : null
		shoes_slot.held = wearer ? wearer.get_item_by_slot(slot_shoes) : null
		sync_slot_item(back_slot, back_slot.held)
		sync_slot_item(belt_slot, belt_slot.held)
		sync_slot_item(l_store_slot, l_store_slot.held)
		sync_slot_item(r_store_slot, r_store_slot.held)
		sync_slot_item(w_uniform_slot, w_uniform_slot.held)
		sync_slot_item(wear_id_slot, wear_id_slot.held)
		sync_slot_item(wear_mask_slot, wear_mask_slot.held)
		sync_slot_item(head_slot, head_slot.held)
		sync_slot_item(ears_slot, ears_slot.held)
		sync_slot_item(glasses_slot, glasses_slot.held)
		sync_slot_item(gloves_slot, gloves_slot.held)
		sync_slot_item(shoes_slot, shoes_slot.held)
	sync_client() //Picks up a client that connected or reconnected after slotting

/datum/pai_rig_hud/proc/handle_click(var/obj/abstract/screen/pai_rig/obj, var/mob/user, var/params)
	if(!owner || !obj || !(obj in objects))
		return FALSE
	if(!owner.holds_controller(user))
		return FALSE
	//Body-side objects need the full neural link (re-checked here: the implant can be
	//removed mid-session while the objects exist). Rig-side objects need Hardsuit Control only.
	if(obj.body_side && !owner.pai_neural_linked(user))
		return FALSE
	var/mob/living/carbon/human/wearer = owner.get_worn_wearer()
	if(!wearer)
		return FALSE
	. = obj.activate(wearer, user, params)
	update()

