// Mirrored HUD for the pAI slotted in a rigsuit: the rigsuit and movement part
// of the human HUD (hand slots, intent selector, pull, throw, rig module menu,
// rig cell charge). Health, alarms, internals and the rest of the human HUD are
// deliberately not mirrored. The human HUD elements mirrored here live in
// code/_onclick/hud/human.dm and their click handlers in screen_objects.dm.
//
// The objects live in /datum/pai_rig_hud (created while holds_controller and
// destroyed with the verb holder) so the tests can drive their Click() without
// a client; the client-only remainder (adding them to pilot.client.screen and
// seeing the sprites) is not exercised by the suite.

// Default icon is the human HUD's default ui_style (human.dm human_hud()):
// icons/mob/screen1_White.dmi, where hand_active/inactive, intent_* and
// act_throw_* actually exist. icons/mob/screen1.dmi lacks several of them.
/obj/abstract/screen/pai_rig
	icon = 'icons/mob/screen1_White.dmi'
	globalscreen = 1
	var/obj/item/rig_module/ai_container/owner
	///TRUE for body-control objects (need the full neural link), FALSE for rig-side ones (Hardsuit Control only).
	var/body_side = FALSE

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
	///The wearer's actual held item atom while it is registered in the pAI client's
	///screen for this slot (the human HUD renders the item atom itself, not an overlay).
	var/obj/item/screen_item = null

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

// Mirrors the rig module radial button: the toggle_rig_modules action button
// (datum/action/item_action/toggle_rig_modules, action.dm:248-251).
/obj/abstract/screen/pai_rig/modules
	name = "rig modules"
	icon = 'icons/obj/module.dmi'
	icon_state = "std_mod"

// Mirrors the human HUD's worn-suit slot (o_clothing inv_box, human.dm:126-135: icon ui_style, state "equip").
/obj/abstract/screen/pai_rig/suit_storage
	name = "suit storage"
	icon_state = "equip"
	body_side = TRUE
	var/obj/item/held = null

/obj/abstract/screen/pai_rig/charge
	name = "rig charge"
	icon_state = "blank" //maptext readout over an invisible base state
	mouse_opacity = 0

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
	var/obj/abstract/screen/pai_rig/modules/modules_obj
	var/obj/abstract/screen/pai_rig/suit_storage/suit_obj
	var/obj/abstract/screen/pai_rig/charge/charge_obj
	var/list/obj/abstract/screen/pai_rig/objects = list()
	///The wearer's held item atoms currently registered in the pAI client's screen,
	///one per mirrored hand slot (the human HUD mechanism: the item atom itself).
	var/list/obj/item/hand_screen_items = list()

/// Adds every mirrored object and the registered held item atoms to a client screen
/// list (idempotent, works on a null list too, e.g. after Login's reset_screen()
/// empties client.screen).
/datum/pai_rig_hud/proc/add_to_screen(var/list/screen_list)
	if(!islist(screen_list))
		return FALSE
	screen_list |= objects
	screen_list |= hand_screen_items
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

/// Mirrors the human HUD's hand slot rendering: the wearer's held item atom itself is
/// put in the pAI client's screen (human put_in_hand adds it to the wearer's client
/// screen and human/update_inv_hand sets its screen_loc to get_held_item_ui_location).
/// The atom is shared between both clients; the wearer's own screen entry is untouched.
/datum/pai_rig_hud/proc/sync_hand_item(var/obj/abstract/screen/pai_rig/hand/hand, var/obj/item/I, var/mob/living/carbon/human/wearer, var/hand_slot)
	if(!hand)
		return
	if(hand.screen_item == I)
		return
	clear_hand_item(hand)
	if(!I || !wearer || !hand_slot)
		return
	hand.screen_item = I
	hand_screen_items |= I
	if(pilot?.client)
		pilot.client.screen |= I

/// Drops one hand's item atom from the pAI client's screen (never from the wearer's).
/datum/pai_rig_hud/proc/clear_hand_item(var/obj/abstract/screen/pai_rig/hand/hand)
	if(!hand?.screen_item)
		return
	var/obj/item/I = hand.screen_item
	hand.screen_item = null
	hand_screen_items -= I
	if(pilot?.client && !(I in hand_screen_items))
		pilot.client.screen -= I

/datum/pai_rig_hud/New(var/obj/item/rig_module/ai_container/holder, var/mob/living/silicon/pai/slotted)
	owner = holder
	pilot = slotted
	//Rig-side objects: Hardsuit Control (slotted with SOFT_HC). Always present while slotted.
	modules_obj = new /obj/abstract/screen/pai_rig/modules
	modules_obj.owner = holder
	modules_obj.screen_loc = ui_inventory
	charge_obj = new /obj/abstract/screen/pai_rig/charge
	charge_obj.owner = holder
	charge_obj.screen_loc = "EAST-3,SOUTH:[5*PIXEL_MULTIPLIER]"
	objects = list(modules_obj, charge_obj)
	add_to_client(pilot?.client)
	update() //Creates the body-side objects if the full neural link is already there

/// Body-control objects (hands, intent, pull, throw, suit storage): only while pai_neural_linked().
/datum/pai_rig_hud/proc/add_body_objects()
	if(left_hand || !owner || !pilot)
		return
	var/mob/living/silicon/pai/slotted = pilot
	if(!owner.pai_neural_linked(slotted))
		return
	//Same location the human HUD gives its hand slot objects (init_hand_icons uses
	//get_held_item_ui_location), so the held item atom registered by sync_hand_item()
	//lines up on top of the slot.
	var/mob/living/carbon/human/wearer = owner.get_worn_wearer()
	//Hand objects are held_items slots, like the human HUD: right_hand is hand index 1
	//(GRASP_RIGHT_HAND) and left_hand is index 2, at the same get_held_item_ui_location
	//the human HUD uses, so the registered item atom lines up on top of its slot.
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
	suit_obj = new /obj/abstract/screen/pai_rig/suit_storage
	suit_obj.owner = owner
	suit_obj.screen_loc = ui_oclothing
	var/list/added = list(left_hand, right_hand, intent_obj, pull_obj, throw_obj, suit_obj)
	objects += added
	sync_client()

/// Drops the body-side objects when the neural link goes away (implant removed mid-session).
/datum/pai_rig_hud/proc/remove_body_objects()
	if(!left_hand)
		return
	clear_hand_item(left_hand)
	clear_hand_item(right_hand)
	var/list/removed = list(left_hand, right_hand, intent_obj, pull_obj, throw_obj, suit_obj)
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
	suit_obj = null

/datum/pai_rig_hud/Destroy()
	remove_from_client()
	for(var/obj/abstract/screen/pai_rig/O in objects)
		qdel(O)
	objects.Cut()
	hand_screen_items.Cut()
	left_hand = null
	right_hand = null
	intent_obj = null
	pull_obj = null
	throw_obj = null
	suit_obj = null
	modules_obj = null
	charge_obj = null
	owner = null
	pilot = null
	return ..()

/datum/pai_rig_hud/proc/remove_from_client()
	if(pilot?.client && pilot.client.screen)
		pilot.client.screen -= objects
		pilot.client.screen -= hand_screen_items

/// Refreshes the mirrored state from the wearer and the rig.
/datum/pai_rig_hud/proc/update()
	if(!owner)
		return
	var/mob/living/carbon/human/wearer = owner.get_worn_wearer()
	//Rig-side objects (Hardsuit Control): always present while slotted.
	var/obj/item/weapon/cell/C = owner.rig?.get_cell()
	charge_obj.maptext = C ? "[C.percent()]%" : "--"
	charge_obj.maptext_width = 64
	charge_obj.maptext_height = 16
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
		sync_hand_item(right_hand, right_item, wearer, 1)
		sync_hand_item(left_hand, left_item, wearer, 2)
		intent_obj.icon_state = "intent_[wearer ? wearer.a_intent : "help"]"
		pull_obj.icon_state = (wearer && wearer.pulling) ? "pull1" : "pull0"
		throw_obj.icon_state = "act_throw_off"
		suit_obj.held = wearer ? wearer.wear_suit : null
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