// Mirrored HUD for the pAI slotted in a rigsuit: the rigsuit and movement part
// of the human HUD (hand slots, intent, move intent, pull, throw, drop, swap
// hands, inventory slots, rig module menu, internals/air). Health, alarms and
// the medical/status HUD are deliberately not mirrored. The human HUD elements
// mirrored here live in code/_onclick/hud/human.dm and their click handlers in
// screen_objects.dm.
//
// The objects live in /datum/pai_rig_hud (created while holds_controller and
// destroyed with the verb holder) so the tests can drive their Click() without
// a client; the client-only remainder (adding them to pilot.client.screen and
// seeing the sprites) is not exercised by the suite.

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
		owner.pai_hud_click(src, usr)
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

// Mirrors the human drop button (human.dm:98-108, screen_objects.dm "drop").
/obj/abstract/screen/pai_rig/drop
	name = "drop"
	icon_state = "act_drop"
	body_side = TRUE

// Rig-side: mirrors the human internals/air indicator (human.dm:409-419, screen_objects.dm "internal").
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

// Mirrors the rig module radial button: the toggle_rig_modules action button
// (datum/action/item_action/toggle_rig_modules, action.dm:248-251).
/obj/abstract/screen/pai_rig/modules
	name = "rig modules"
	icon = 'icons/obj/module.dmi'
	icon_state = "std_mod"

// Mirrors the human HUD's worn-suit slot (o_clothing inv_box, human.dm:124-136: icon ui_style, state "equip").
/obj/abstract/screen/pai_rig/suit_storage
	name = "suit storage"
	icon_state = "equip"
	body_side = TRUE
	var/obj/item/held = null

/obj/abstract/screen/pai_rig/proc/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
	return FALSE

/obj/abstract/screen/pai_rig/hand/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
	wearer.activate_hand(hand_index)
	return TRUE

/obj/abstract/screen/pai_rig/intent/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
	wearer.a_intent_change("right") //Same as the human HUD's act_intent click
	return TRUE

/// Mirrors the human pull indicator (screen_objects.dm "pull"): stops the wearer's
/// pull, or takes hold of the first pullable movable on the wearer's facing turf.
/obj/abstract/screen/pai_rig/pull/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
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

/obj/abstract/screen/pai_rig/throw/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
	return owner ? owner.throwkey_integrated_pai(user) : FALSE

/// Mirrors screen_objects.dm "mov_intent": carbon.toggle_move_intent(). Clientless
/// wearers have no hud_used.move_intent to write, so mirror its state transition.
/obj/abstract/screen/pai_rig/move_intent/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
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
/obj/abstract/screen/pai_rig/swap/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
	if(!wearer)
		return FALSE
	wearer.swap_hand()
	return TRUE

/// Mirrors screen_objects.dm "drop": usr.drop_item_v() for the wearer.
/obj/abstract/screen/pai_rig/drop/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
	if(!wearer)
		return FALSE
	return wearer.drop_item_v()

/// Mirrors screen_objects.dm "internal": carbon.toggle_internals(usr), with the
/// wearer as the actor (the human button's usr is the wearer).
/obj/abstract/screen/pai_rig/internals/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
	if(!wearer || !iscarbon(wearer) || wearer.incapacitated())
		return FALSE
	return wearer.toggle_internals(wearer)

/// Mirrors screen_objects.dm inventory slots: an active-hand item is equipped to
/// the slot; an empty hand opens a storage container to the pAI (show_to) or runs
/// the wearer-actor slot interaction (attack_ui) for plain worn items.
/obj/abstract/screen/pai_rig/inventory/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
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

/obj/abstract/screen/pai_rig/modules/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
	if(!owner?.rig)
		return FALSE
	owner.rig.toggle_module_menu(user) //The same radial the wearer gets, shown to the pAI's client
	return TRUE

/obj/abstract/screen/pai_rig/suit_storage/activate(var/mob/living/carbon/human/wearer, var/mob/living/silicon/pai/user)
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
	var/obj/abstract/screen/pai_rig/drop/drop_obj
	var/obj/abstract/screen/pai_rig/modules/modules_obj
	var/obj/abstract/screen/pai_rig/internals/internals_obj
	var/obj/abstract/screen/pai_rig/suit_storage/suit_obj
	var/obj/abstract/screen/pai_rig/inventory/back_slot
	var/obj/abstract/screen/pai_rig/inventory/belt_slot
	var/obj/abstract/screen/pai_rig/inventory/l_store_slot
	var/obj/abstract/screen/pai_rig/inventory/r_store_slot
	var/list/obj/abstract/screen/pai_rig/objects = list()
	///The wearer's held/worn item atoms currently registered in the pAI client's
	///screen (the human HUD mechanism: the item atom itself, one per slot).
	var/list/obj/item/screen_items = list()

/// Adds every mirrored object and the registered item atoms to a client screen
/// list (idempotent, works on a null list too, e.g. after Login's reset_screen()
/// empties client.screen).
/datum/pai_rig_hud/proc/add_to_screen(var/list/screen_list)
	if(!islist(screen_list))
		return FALSE
	screen_list |= objects
	screen_list |= screen_items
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

/// Mirrors the human HUD's slot rendering: the wearer's actual item atom is put in
/// the pAI client's screen (human put_in_hand adds it to the wearer's client screen
/// and the update_inv_* procs give it its slot's screen_loc). The atom is shared
/// between both clients; the wearer's own screen entry is untouched.
/datum/pai_rig_hud/proc/sync_slot_item(var/obj/abstract/screen/pai_rig/slot, var/obj/item/I)
	if(!slot)
		return
	if(slot.screen_item == I)
		return
	clear_slot_item(slot)
	if(!I)
		return
	slot.screen_item = I
	screen_items |= I
	if(pilot?.client)
		pilot.client.screen |= I

/// Drops one slot's item atom from the pAI client's screen (never from the wearer's).
/datum/pai_rig_hud/proc/clear_slot_item(var/obj/abstract/screen/pai_rig/slot)
	if(!slot?.screen_item)
		return
	var/obj/item/I = slot.screen_item
	slot.screen_item = null
	screen_items -= I
	if(pilot?.client && !(I in screen_items))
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

/datum/pai_rig_hud/New(var/obj/item/rig_module/ai_container/holder, var/mob/living/silicon/pai/slotted)
	owner = holder
	pilot = slotted
	//Rig-side objects: Hardsuit Control (slotted with SOFT_HC). Always present while slotted.
	modules_obj = new /obj/abstract/screen/pai_rig/modules
	modules_obj.owner = holder
	//Inventory-row anchor (ui_sstore1, _defines.dm:23): WEST+2 tile offset with the
	//row's SOUTH:[5*PIXEL_MULTIPLIER] baseline, matching ui_back/ui_belt/ui_storage1/2.
	//ui_inventory is WEST:[6*PIXEL_MULTIPLIER] (pixel offset from the screen edge),
	//which the pAI client's skin clips under the bottom status bar.
	modules_obj.screen_loc = ui_sstore1
	internals_obj = new /obj/abstract/screen/pai_rig/internals
	internals_obj.owner = holder
	internals_obj.screen_loc = ui_internal
	objects = list(modules_obj, internals_obj)
	add_to_client(pilot?.client)
	update() //Creates the body-side objects if the full neural link is already there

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
	drop_obj = new /obj/abstract/screen/pai_rig/drop
	drop_obj.owner = owner
	drop_obj.screen_loc = ui_dropbutton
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
	var/list/added = list(left_hand, right_hand, intent_obj, pull_obj, throw_obj, move_obj, swap_obj, drop_obj, suit_obj, back_slot, belt_slot, l_store_slot, r_store_slot)
	objects += added
	sync_client()

/// Drops the body-side objects when the neural link goes away (implant removed mid-session).
/datum/pai_rig_hud/proc/remove_body_objects()
	if(!left_hand)
		return
	var/list/removed = list(left_hand, right_hand, intent_obj, pull_obj, throw_obj, move_obj, swap_obj, drop_obj, suit_obj, back_slot, belt_slot, l_store_slot, r_store_slot)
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
	drop_obj = null
	suit_obj = null
	back_slot = null
	belt_slot = null
	l_store_slot = null
	r_store_slot = null

/datum/pai_rig_hud/Destroy()
	remove_from_client()
	for(var/obj/abstract/screen/pai_rig/O in objects)
		qdel(O)
	objects.Cut()
	screen_items.Cut()
	left_hand = null
	right_hand = null
	intent_obj = null
	pull_obj = null
	throw_obj = null
	move_obj = null
	swap_obj = null
	drop_obj = null
	suit_obj = null
	back_slot = null
	belt_slot = null
	l_store_slot = null
	r_store_slot = null
	modules_obj = null
	internals_obj = null
	owner = null
	pilot = null
	return ..()

/datum/pai_rig_hud/proc/remove_from_client()
	if(pilot?.client && pilot.client.screen)
		pilot.client.screen -= objects
		pilot.client.screen -= screen_items

/// Refreshes the mirrored state from the wearer and the rig.
/datum/pai_rig_hud/proc/update()
	if(!owner)
		return
	var/mob/living/carbon/human/wearer = owner.get_worn_wearer()
	//Rig-side objects (Hardsuit Control): always present while slotted. The cell
	//reading lives in the modules button tooltip; there is no floating maptext.
	var/obj/item/weapon/cell/C = owner.rig?.get_cell()
	modules_obj.name = "rig modules (cell [C ? "[C.percent()]%" : "--"])"
	internals_obj.icon_state = internals_icon_state(wearer)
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
		move_obj.icon_state = (wearer && wearer.m_intent == M_INTENT_RUN) ? "running" : "walking"
		suit_obj.held = wearer ? wearer.wear_suit : null
		//Inventory row: back, belt and both pockets, showing the atom the human HUD
		//puts in that slot (items are already positioned by human update_inv_*).
		back_slot.held = wearer ? wearer.get_item_by_slot(slot_back) : null
		belt_slot.held = wearer ? wearer.get_item_by_slot(slot_belt) : null
		l_store_slot.held = wearer ? wearer.get_item_by_slot(slot_l_store) : null
		r_store_slot.held = wearer ? wearer.get_item_by_slot(slot_r_store) : null
		sync_slot_item(back_slot, back_slot.held)
		sync_slot_item(belt_slot, belt_slot.held)
		sync_slot_item(l_store_slot, l_store_slot.held)
		sync_slot_item(r_store_slot, r_store_slot.held)
	sync_client() //Picks up a client that connected or reconnected after slotting

/datum/pai_rig_hud/proc/handle_click(var/obj/abstract/screen/pai_rig/obj, var/mob/user)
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
	. = obj.activate(wearer, user)
	update()
