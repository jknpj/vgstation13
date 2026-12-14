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

/obj/abstract/screen/pai_rig
	icon = 'icons/mob/screen1.dmi'
	globalscreen = 1
	var/obj/item/rig_module/ai_container/owner

/obj/abstract/screen/pai_rig/Click(location, control, params)
	if(owner)
		owner.pai_hud_click(src, usr)
	return 1

/obj/abstract/screen/pai_rig/hand
	name = "hand"
	var/hand_index = 1
	var/obj/item/held = null

/obj/abstract/screen/pai_rig/intent
	name = "intent"

/obj/abstract/screen/pai_rig/pull
	name = "pull"

/obj/abstract/screen/pai_rig/throw
	name = "throw"

/obj/abstract/screen/pai_rig/modules
	name = "rig modules"

/obj/abstract/screen/pai_rig/suit_storage
	name = "suit storage"
	var/obj/item/held = null

/obj/abstract/screen/pai_rig/charge
	name = "rig charge"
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

/datum/pai_rig_hud/New(var/obj/item/rig_module/ai_container/holder, var/mob/living/silicon/pai/slotted)
	owner = holder
	pilot = slotted
	//Rig-side objects: Hardsuit Control (slotted with SOFT_HC).
	modules_obj = new /obj/abstract/screen/pai_rig/modules
	modules_obj.owner = holder
	modules_obj.screen_loc = ui_inventory
	charge_obj = new /obj/abstract/screen/pai_rig/charge
	charge_obj.owner = holder
	charge_obj.screen_loc = "EAST-3,SOUTH:[5*PIXEL_MULTIPLIER]"
	objects = list(modules_obj, charge_obj)
	//Body-side objects: full neural link only (SOFT_NL + wearer implant).
	if(holder.pai_neural_linked(slotted))
		left_hand = new /obj/abstract/screen/pai_rig/hand
		left_hand.owner = holder
		left_hand.hand_index = 1
		left_hand.screen_loc = ui_swaphand1
		right_hand = new /obj/abstract/screen/pai_rig/hand
		right_hand.owner = holder
		right_hand.hand_index = 2
		right_hand.screen_loc = ui_swaphand2
		intent_obj = new /obj/abstract/screen/pai_rig/intent
		intent_obj.owner = holder
		intent_obj.screen_loc = ui_acti
		pull_obj = new /obj/abstract/screen/pai_rig/pull
		pull_obj.owner = holder
		pull_obj.screen_loc = ui_pull_resist
		throw_obj = new /obj/abstract/screen/pai_rig/throw
		throw_obj.owner = holder
		throw_obj.screen_loc = ui_drop_throw
		suit_obj = new /obj/abstract/screen/pai_rig/suit_storage
		suit_obj.owner = holder
		suit_obj.screen_loc = ui_oclothing
		objects += list(left_hand, right_hand, intent_obj, pull_obj, throw_obj, suit_obj)
	if(pilot?.client)
		pilot.client.screen += objects
	update()

/datum/pai_rig_hud/Destroy()
	remove_from_client()
	for(var/obj/abstract/screen/pai_rig/O in objects)
		qdel(O)
	objects.Cut()
	left_hand = null
	right_hand = null
	intent_obj = null
	pull_obj = null
	throw_obj = null
	modules_obj = null
	charge_obj = null
	owner = null
	pilot = null
	return ..()

/datum/pai_rig_hud/proc/remove_from_client()
	if(pilot?.client && pilot.client.screen)
		pilot.client.screen -= objects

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
	//Body-side objects: only exist with the full neural link.
	if(left_hand)
		left_hand.held = wearer ? wearer.get_inactive_hand() : null
		right_hand.held = wearer ? wearer.get_active_hand() : null
		left_hand.icon_state = "hand_inactive"
		right_hand.icon_state = "hand_active"
		var/obj/item/held = wearer ? wearer.get_active_hand() : null
		right_hand.name = "hand: [held ? held.name : "empty"]"
		held = wearer ? wearer.get_inactive_hand() : null
		left_hand.name = "hand: [held ? held.name : "empty"]"
		intent_obj.icon_state = "intent_[wearer ? wearer.a_intent : "help"]"
		pull_obj.icon_state = (wearer && wearer.pulling) ? "pull1" : "pull0"
		throw_obj.icon_state = "act_throw_off"
		suit_obj.held = wearer ? wearer.wear_suit : null

/datum/pai_rig_hud/proc/handle_click(var/obj/abstract/screen/pai_rig/obj, var/mob/user)
	if(!owner || !obj || !(obj in objects))
		return FALSE
	if(!owner.holds_controller(user))
		return FALSE
	var/mob/living/carbon/human/wearer = owner.get_worn_wearer()
	if(!wearer)
		return FALSE
	. = obj.activate(wearer, user)
	update()