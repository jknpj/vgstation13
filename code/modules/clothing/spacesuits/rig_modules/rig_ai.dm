// Step 6b: the integrated intelligence module. A pAI card sits in the framework
// pAI slot (can_take_pai / integratedpai), the pAI mob stays inside its card,
// and the slotted pAI gets a small verb holder in its contents to drive the
// hardsuit it rides in.
//
// v1 is the pAI path only: the MMI/posibrain/AIcard half of the design is not
// wired. Two pAI softwares gate the module: Hardsuit Control (SOFT_HC) is
// required to slot and runs the suit verbs; Neural Link (SOFT_NL) plus the
// wearer's neural link implant runs the body (hands, throw, movement, body
// HUD, storage). The AI override starts off; only the wire panel (6c) will
// toggle it, so Release control is the only way back off in v1.
//
// Module damage states do not exist on this branch yet (step 6c), so there is
// no damage >= 2 gate on insertion or use.

#define RIG_AI_VERBS list( \
	/obj/item/rig_module/ai_container/ai_verbs/verb/toggle_seals, \
	/obj/item/rig_module/ai_container/ai_verbs/verb/toggle_module, \
	/obj/item/rig_module/ai_container/ai_verbs/verb/force_rest, \
	/obj/item/rig_module/ai_container/ai_verbs/verb/release_control, \
	/obj/item/rig_module/ai_container/ai_verbs/verb/check_charge)

/obj/item/rig_module/ai_container
	name = "integrated intelligence controller"
	desc = "A cushioned data slot and control bus that lets a personal AI ride along in a rigsuit. The pAI can help with the suit's seals and modules while the wearer is awake, and take the controls when the wearer is unconscious."
	complexity = RIG_MODULE_COST_MAJOR
	toggleable = FALSE //Passive: it has nothing to switch in the radial menu.
	can_take_pai = TRUE
	///Verb holder moved into the slotted pAI's contents.
	var/obj/item/rig_module/ai_container/ai_verbs/verb_holder
	///Mirrored HUD datum while slotted (rig_ai_hud.dm).
	var/datum/pai_rig_hud/pai_hud
	///Who last opened the worn suit's storage.
	var/mob/living/silicon/pai/last_storage_user

///One place where the module talks to a mob (the slotted pAI or the wearer),
///so tests can spy on the text with a module subtype.
/obj/item/rig_module/ai_container/proc/tell_mob(var/mob/target, var/text)
	if(target)
		to_chat(target, text)

// The design's four item slots. Only the paicard path is wired in v1; the MMI,
// posibrain and AIcard half of 6b comes with the AI work later.
/obj/item/rig_module/ai_container/proc/accepts_item(var/obj/item/W)
	return istype(W, /obj/item/device/paicard)

/// Whether the slotted pAI mob is still the one this module holds.
/obj/item/rig_module/ai_container/proc/holds_controller(var/mob/user)
	return !QDELETED(src) && !!user && integratedpai && integratedpai.pai == user && integratedpai.loc == src

/// A pAI can only be inserted if it is alive, connected, running Hardsuit Control,
/// and only into an installed module.
/obj/item/rig_module/ai_container/proc/can_insert_pai(var/obj/item/device/paicard/P, var/mob/user)
	if(QDELETED(src) || !P || QDELETED(P))
		return FALSE
	if(!rig || QDELETED(rig) || !(src in rig.modules))
		tell_mob(user, "<span class='warning'>\The [src] is not installed in a rigsuit.</span>")
		return FALSE
	var/mob/living/silicon/pai/pilot = P.pai
	if(!pilot)
		return FALSE
	if(pilot.stat == DEAD)
		tell_mob(user, "<span class='warning'>\The [pilot] is not responding.</span>")
		return FALSE
	if(!pilot.pai_has_client())
		tell_mob(user, "<span class='warning'>\The [pilot] has no active connection.</span>")
		return FALSE
	if(!(SOFT_HC in pilot.software))
		tell_mob(user, "<span class='warning'>\The [pilot] requires the Hardsuit Control program.</span>")
		return FALSE
	return TRUE

/obj/item/rig_module/ai_container/try_insert_pai(obj/item/W, var/mob/user)
	if(!istype(W, /obj/item/device/paicard))
		return FALSE
	var/obj/item/device/paicard/P = W
	if(!can_take_pai || integratedpai || !P.pai)
		return ..() //Empty card, already full: the framework's messages apply
	if(!can_insert_pai(P, user))
		return TRUE //Handled and refused
	return ..()

/obj/item/rig_module/ai_container/install_pai(var/obj/item/device/paicard/P)
	..()
	if(integratedpai != P || !P.pai)
		return
	if(!(SOFT_HC in P.pai.software))
		eject_integratedpai_if_present() //Defence in depth: no Hardsuit Control, no slot
		return
	grant_ai_verbs(P.pai)

/obj/item/rig_module/ai_container/state_controls_pai(var/obj/item/device/paicard/P)
	if(!..())
		return
	tell_mob(P.pai, "<span class='info'><b>Hardsuit link established.</b> You are slotted into \the [rig ? rig : src] ([cell_charge_text()]). Use the Hardsuit verbs to toggle the seals, switch a module, steady the wearer, release control or check the charge.</span>")

///Human-readable cell charge, shared by the insert message and the Check charge verb.
/obj/item/rig_module/ai_container/proc/cell_charge_text()
	var/obj/item/weapon/cell/C = rig?.get_cell()
	if(!C)
		return "no power cell"
	return "[C.charge] / [C.maxcharge] ([C.percent()]%)"

/obj/item/rig_module/ai_container/proc/grant_ai_verbs(var/mob/living/silicon/pai/pilot)
	if(!pilot || QDELETED(pilot))
		return
	//Drop any holder left behind by a host that lost the card without an eject.
	for(var/obj/item/rig_module/ai_container/ai_verbs/stale in pilot)
		qdel(stale)
	pilot.verbs -= RIG_AI_VERBS
	if(!verb_holder || QDELETED(verb_holder))
		verb_holder = new /obj/item/rig_module/ai_container/ai_verbs(src)
		verb_holder.holder = src
	verb_holder.forceMove(pilot)
	pilot.verbs |= RIG_AI_VERBS
	grant_pai_hud(pilot)

/obj/item/rig_module/ai_container/proc/revoke_ai_verbs(var/mob/living/silicon/pai/pilot)
	if(pilot && !QDELETED(pilot))
		pilot.verbs -= RIG_AI_VERBS
	if(verb_holder && !QDELETED(verb_holder))
		qdel(verb_holder)
	verb_holder = null
	revoke_pai_hud()

///Puts the card back on the turf alive. The framework slot removes its own verb and delayer,
///and the eject_integratedpai_if_present() override below revokes the verb holder.
/obj/item/rig_module/ai_container/proc/eject_pai()
	return !!eject_integratedpai_if_present()

///Every teardown goes through here, including the framework's Remove pAI verb.
/obj/item/rig_module/ai_container/eject_integratedpai_if_present()
	var/mob/living/silicon/pai/pilot = integratedpai?.pai
	var/obj/item/device/paicard/P = ..()
	if(P)
		revoke_ai_verbs(pilot)
	return P

/obj/item/rig_module/ai_container/uninstalled(var/obj/item/clothing/suit/space/rig/former, var/mob/user)
	..()
	eject_pai()

/obj/item/rig_module/ai_container/Destroy()
	eject_pai()
	return ..()

/obj/item/rig_module/ai_container/on_pai_card_destroyed(var/obj/item/device/paicard/P)
	revoke_ai_verbs(P?.pai)
	return ..()

///A slotted pAI died: free the slot for a new card (the empty card stays inside the module)
///instead of leaving integratedpai pointing at a dead pAI. Gib and qdel both end here via pai/Destroy().
/obj/item/rig_module/ai_container/on_pai_death(var/obj/item/device/paicard/P)
	if(P && integratedpai == P)
		revoke_ai_verbs(P.pai)
		integratedpai = null
		QDEL_NULL(pAImove_delayer)
		verbs -= /atom/movable/proc/remove_pai

/obj/item/rig_module/ai_container/emp_act(severity)
	if(rig)
		//An active EMP shield will abort the rig's module loop; don't hit the pAI before it is consulted.
		for(var/obj/item/rig_module/emp_shield/shield in rig.modules)
			if(!QDELETED(shield) && shield.activated)
				return ..()
	if(integratedpai)
		integratedpai.emp_act(severity)
	return ..()

// Movement: the pAI's relaymove() calls pAImove() on the card's loc when the card
// is the integrated one. The framework delayer rate-limits; the suit decides
// whether the wearer may be driven.
/obj/item/rig_module/ai_container/getpAIMovementDelay()
	return RIG_AI_MOVE_DELAY

/obj/item/rig_module/ai_container/pAImove(mob/living/user, dir)
	if(!..())
		return FALSE
	if(!rig || !pai_neural_linked(user))
		return FALSE
	. = rig.forced_move(dir, user)
	refresh_pai_hud()
	return .

// Verb bodies. The verbs live on the holder in the pAI's contents.

/obj/item/rig_module/ai_container/proc/ai_toggle_choices()
	var/list/choices = list()
	if(!rig)
		return choices
	for(var/obj/item/rig_module/M in rig.modules)
		if(QDELETED(M) || !M.toggleable)
			continue
		var/state = M.activated ? "active" : (M.manual_disabled ? "disabled" : "inactive")
		choices["[M.name] - [state]"] = M
	return choices

/obj/item/rig_module/ai_container/proc/ai_toggle_module(var/obj/item/rig_module/target, var/mob/user)
	if(!rig || !holds_controller(user) || !target || !(target in rig.modules))
		return FALSE
	var/was_activated = target.activated
	rig.toggle_module(target, user) //The same proc the wearer's radial calls
	if(target.activated == was_activated)
		return FALSE //The rig refused: inactive suit, no charge, not toggleable
	if(rig.wearer && rig.wearer != user)
		tell_mob(rig.wearer, "<span class='notice'>Your suit's [target.name] was toggled by the integrated pAI.</span>")
	return TRUE

///Seals stay usable on a conscious wearer (the pAI is a helper as much as a pilot),
///but the wearer is told when the pAI changed them.
/obj/item/rig_module/ai_container/proc/ai_toggle_seals(var/mob/user)
	if(!rig || !holds_controller(user))
		return FALSE
	var/was_activated = rig.activated
	rig.toggle_suit()
	if(rig.activated == was_activated)
		return FALSE //Nothing changed: unpowered or not worn
	if(rig.wearer && rig.wearer != user)
		tell_mob(rig.wearer, "<span class='notice'>Your suit's seals were toggled by the integrated pAI.</span>")
	return TRUE

/obj/item/rig_module/ai_container/proc/ai_release_control(var/mob/user)
	if(!rig || !holds_controller(user))
		return FALSE
	if(!rig.ai_override_enabled)
		tell_mob(user, "<span class='notice'>\The [rig] is not under AI override.</span>")
		return FALSE
	if(!rig.wearer || rig.wearer.stat != CONSCIOUS)
		tell_mob(user, "<span class='warning'>The wearer is in no state to take control back.</span>")
		return FALSE
	rig.ai_override_enabled = FALSE
	tell_mob(user, "<span class='notice'>You release control of \the [rig] back to its wearer.</span>")
	return TRUE

/obj/item/rig_module/ai_container/proc/ai_check_charge(var/mob/user)
	if(!rig || !holds_controller(user))
		return FALSE
	tell_mob(user, "<span class='notice'>Hardsuit cell: [cell_charge_text()].</span>")
	return TRUE

/obj/item/rig_module/ai_container/ai_verbs
	name = "hardsuit control link"
	var/obj/item/rig_module/ai_container/holder

/obj/item/rig_module/ai_container/ai_verbs/proc/get_holder()
	return holder && !QDELETED(holder) ? holder : null

/obj/item/rig_module/ai_container/ai_verbs/verb/toggle_seals()
	set name = "Hardsuit: Toggle seals"
	set category = "Hardsuit"

	var/obj/item/rig_module/ai_container/ai_verbs/V = locate() in usr
	var/obj/item/rig_module/ai_container/A = V?.get_holder()
	if(A)
		A.ai_toggle_seals(usr)

/obj/item/rig_module/ai_container/ai_verbs/verb/toggle_module()
	set name = "Hardsuit: Toggle module"
	set category = "Hardsuit"

	var/obj/item/rig_module/ai_container/ai_verbs/V = locate() in usr
	var/obj/item/rig_module/ai_container/A = V?.get_holder()
	if(!A?.rig || !A.holds_controller(usr))
		return
	var/list/choices = A.ai_toggle_choices()
	if(!choices.len)
		A.tell_mob(usr, "<span class='warning'>\The [A.rig] has no switchable modules installed.</span>")
		return
	var/choice = input(usr, "Choose a module to toggle.", "Hardsuit modules") as null|anything in choices
	if(!choice)
		return
	A.ai_toggle_module(choices[choice], usr)

/obj/item/rig_module/ai_container/ai_verbs/verb/force_rest()
	set name = "Hardsuit: Force wearer to rest"
	set category = "Hardsuit"

	var/obj/item/rig_module/ai_container/ai_verbs/V = locate() in usr
	var/obj/item/rig_module/ai_container/A = V?.get_holder()
	if(A?.rig && A.holds_controller(usr))
		A.rig.force_rest(usr)

/obj/item/rig_module/ai_container/ai_verbs/verb/release_control()
	set name = "Hardsuit: Release control"
	set category = "Hardsuit"

	var/obj/item/rig_module/ai_container/ai_verbs/V = locate() in usr
	var/obj/item/rig_module/ai_container/A = V?.get_holder()
	if(A && A.holds_controller(usr))
		A.ai_release_control(usr)

/obj/item/rig_module/ai_container/ai_verbs/verb/check_charge()
	set name = "Hardsuit: Check charge"
	set category = "Hardsuit"

	var/obj/item/rig_module/ai_container/ai_verbs/V = locate() in usr
	var/obj/item/rig_module/ai_container/A = V?.get_holder()
	if(A && A.holds_controller(usr))
		A.ai_check_charge(usr)

#undef RIG_AI_VERBS

// Suit side: who is allowed to drive the suit, and the movement itself.

/obj/item/clothing/suit/space/rig
	var/ai_override_enabled = FALSE //Set by the AI wire (6c); starts off in 6b.
	var/wearer_move_delay = 0 //world.time before which the wearer cannot be driven again

/obj/item/clothing/suit/space/rig/proc/get_ai_container()
	for(var/obj/item/rig_module/ai_container/A in modules)
		if(!QDELETED(A))
			return A
	return null

/obj/item/clothing/suit/space/rig/proc/is_ai_controller(var/mob/user)
	var/obj/item/rig_module/ai_container/A = get_ai_container()
	return A ? A.holds_controller(user) : FALSE

/// Unconscious wearers may be driven; conscious and dead ones keep control unless the override is on.
/obj/item/clothing/suit/space/rig/proc/ai_can_move_suit(var/mob/user, var/check_module = FALSE)
	if(!wearer || wearer.wear_suit != src)
		return FALSE
	if(!has_cell_charge())
		return FALSE
	if(check_module && !is_ai_controller(user)) //Holds-level: a slotted controller (Hardsuit Control) passes
		return FALSE
	if(!ai_override_enabled && wearer.stat != UNCONSCIOUS)
		return FALSE
	return TRUE

/// Mirrors the wearer-client movement gates the pAI bypasses (mob_movement.dm Client/Move):
/// pinned, grabbed, locked, restrained, and needing Process_Spacemove() on a no-gravity turf.
/obj/item/clothing/suit/space/rig/proc/wearer_can_be_driven()
	if(!ishuman(wearer))
		return FALSE
	var/mob/living/carbon/human/H = wearer
	if(H.pinned.len)
		return FALSE
	if(H.grabbed_by.len)
		return FALSE
	if(H.restrained())
		return FALSE
	if(H.locked_to)
		return FALSE
	var/turf/T = get_turf(H)
	if(istype(T) && !T.has_gravity())
		var/can_move_without_gravity = FALSE
		if(istype(H.loc, /atom/movable))
			var/atom/movable/AM = H.loc
			if(AM.internal_gravity)
				can_move_without_gravity = TRUE
		if(!can_move_without_gravity && !H.Process_Spacemove(0))
			return FALSE
	return TRUE

/obj/item/clothing/suit/space/rig/proc/forced_move(var/direction, var/mob/user)
	if(!ai_can_move_suit(user, TRUE))
		return FALSE
	if(is_ai_controller(user) || istype(user, /mob/living/silicon/pai)) //Driving the body also needs the neural link
		var/obj/item/rig_module/ai_container/A = get_ai_container()
		if(!A || !A.pai_neural_linked(user))
			return FALSE
	if(world.time < wearer_move_delay)
		return FALSE
	if(!wearer_can_be_driven())
		return FALSE
	var/obj/item/weapon/cell/C = get_cell()
	if(!C || C.charge < RIG_AI_MOVE_POWER)
		return FALSE
	if(!step(wearer, direction))
		return FALSE //Blocked: no charge, no cooldown
	C.use(RIG_AI_MOVE_POWER)
	wearer_move_delay = world.time + RIG_AI_MOVE_DELAY
	return TRUE

/obj/item/clothing/suit/space/rig/proc/force_rest(var/mob/user)
	if(!ai_can_move_suit(user, TRUE))
		return FALSE
	if(!wearer.resting)
		wearer.rest_action()
	return TRUE

// Using a pAI card on the suit puts it into the module's framework pAI slot.
/obj/item/clothing/suit/space/rig/attackby(var/obj/item/I, var/mob/user)
	if(istype(I, /obj/item/device/paicard))
		var/obj/item/rig_module/ai_container/A = get_ai_container()
		if(A)
			return A.try_insert_pai(I, user)
	return ..()

// pAI side: access is neutered while the card is slotted in this module (the
// machinery branch's C1 generalises this check later; kept local for now).

/mob/living/silicon/pai/proc/pai_has_client()
	return !!client

/mob/living/silicon/pai/proc/get_rig_ai_container()
	if(!card)
		return null
	if(istype(card.loc, /obj/item/rig_module/ai_container))
		var/obj/item/rig_module/ai_container/A = card.loc
		if(A.integratedpai == card)
			return A
	return null

/mob/living/silicon/pai/GetAccess()
	if(get_rig_ai_container())
		return list()
	return ..()

/mob/living/silicon/pai/hasFullAccess()
	if(get_rig_ai_container())
		return FALSE
	return ..()

// Copilot hands, throw and mirrored HUD (see rig_ai_hud.dm for the HUD datum).

///The wearer currently wearing this module's suit, or null.
/obj/item/rig_module/ai_container/proc/get_worn_wearer()
	if(!rig || !rig.wearer || rig.wearer.wear_suit != rig)
		return null
	return rig.wearer

/obj/item/rig_module/ai_container/proc/grant_pai_hud(var/mob/living/silicon/pai/pilot)
	if(!pilot || QDELETED(pilot))
		return
	revoke_pai_hud()
	pai_hud = new /datum/pai_rig_hud(src, pilot)

/obj/item/rig_module/ai_container/proc/revoke_pai_hud()
	if(pai_hud)
		qdel(pai_hud)
		pai_hud = null

/obj/item/rig_module/ai_container/proc/refresh_pai_hud()
	if(pai_hud)
		pai_hud.update()

/obj/item/rig_module/ai_container/proc/pai_hud_click(var/obj/abstract/screen/pai_rig/obj, var/mob/user, var/params)
	if(!pai_hud)
		return FALSE
	return pai_hud.handle_click(obj, user, params)

///Shows a storage container to the pAI's own client (the suit accessory path and the
///mirrored inventory slots both use this). pAI callers need the neural link; the
///wearer's own direct call is unaffected. show_to() returns early without a client,
///so last_storage_user is the headless pin for the call having happened.
/obj/item/rig_module/ai_container/proc/show_storage_to(var/obj/item/weapon/storage/S, var/mob/living/silicon/pai/user)
	if(!S)
		return FALSE
	if(user != get_worn_wearer() && !pai_neural_linked(user))
		return FALSE
	last_storage_user = user
	S.show_to(user) //The storage UI is negotiated against the pAI, not the wearer
	return TRUE

///Opens the worn suit's storage (a storage accessory on the suit) on the pAI's own client.
/obj/item/rig_module/ai_container/proc/open_wearer_storage(var/mob/living/silicon/pai/user)
	if(!rig)
		return FALSE
	var/obj/item/clothing/accessory/storage/S = locate() in rig.accessories
	if(!S || !S.hold)
		return FALSE
	return show_storage_to(S.hold, user)

///Cell must be able to pay the per-action neural-link cost before the action is
///forwarded (same use() failure semantics as the passive drain).
/obj/item/rig_module/ai_container/proc/can_pay_nl_action(var/mob/living/silicon/pai/user)
	if(!pai_neural_linked(user))
		return null
	var/obj/item/weapon/cell/C = rig?.get_cell()
	if(!C || C.charge < RIG_NL_ACTION_POWER)
		return null
	return C

// Click-to-interact: the pAI borrows the wearer's hands through the wearer's own
// click path. Precedent for an actor-parameterised click in this stack is the mech
// occupant: /mob/proc/ClickOn routes to M.click_action(A, src) (click.dm:121).
// No wearer-state gate (user decision: anytime, like mech equipment clicks): whatever
// the wearer's own ClickOn enforces applies, so an unconscious wearer refuses at
// ClickOn's isStunned() check.
// ClickOn has no return value, so the per-action cost is charged per click that
// passes the link, wearer and adjacency gates (a forwarded click; ClickOn's own
// refusal still spent the forwarding attempt).
/obj/item/rig_module/ai_container/on_integrated_pai_click(var/mob/living/silicon/pai/user, var/atom/A, var/params)
	if(!pai_neural_linked(user))
		return FALSE
	var/mob/living/carbon/human/wearer = get_worn_wearer()
	if(!wearer || !A)
		return FALSE
	//Same range rule ClickOn itself uses (click.dm:150): A.Adjacent(wearer), which
	//counts carried and worn items as adjacent.
	if(!A.Adjacent(wearer))
		return FALSE
	var/obj/item/weapon/cell/C = can_pay_nl_action(user)
	if(!C)
		return FALSE
	if(!C.use(RIG_NL_ACTION_POWER))
		return FALSE
	var/prev_usr = usr
	usr = wearer //Act as the wearer, as a player's own click would (src and usr are the wearer)
	wearer.ClickOn(A, params)
	usr = prev_usr
	refresh_pai_hud()
	return TRUE

// Throw: the throw hotkey throws the wearer's active-hand item at the turf the
// pAI faces, through the wearer's own throw_item() path.
/obj/item/rig_module/ai_container/throwkey_integrated_pai(var/mob/living/silicon/pai/user)
	if(!pai_neural_linked(user))
		return FALSE
	var/mob/living/carbon/human/wearer = get_worn_wearer()
	if(!wearer)
		return FALSE
	var/atom/movable/item = wearer.get_active_hand()
	if(!item)
		return FALSE //Empty hand: silent no-op, like a human empty-hand throw
	var/turf/target = get_step(get_turf(wearer), user.dir)
	if(!target)
		return FALSE
	var/obj/item/weapon/cell/C = can_pay_nl_action(user)
	if(!C)
		return FALSE
	var/prev_usr = usr
	usr = wearer
	wearer.throw_item(target) //The wearer's own throw path (human/throw_item has no return value)
	usr = prev_usr
	var/threw = wearer.get_active_hand() != item
	if(threw) //Successful throw: the item left the hand, so charge the action cost once.
		C.use(RIG_NL_ACTION_POWER)
	refresh_pai_hud()
	return threw

// Neural link: the wearer implant is the physical half of the AV-style body link.
// It is inert alone; the paired pAI needs the Neural Link software (SOFT_NL) and the
// Hardsuit Control software (SOFT_HC) to slot, and full body control needs all three.

/obj/item/weapon/implant/rig_neural_link
	name = "neural link implant"
	desc = "A neural interface wired into the spine. Inert on its own: it lets a slotted personal AI running the Neural Link program drive the body it is installed in."

/obj/item/rig_module/ai_container/proc/has_neural_link(var/mob/living/carbon/human/H)
	if(!ishuman(H))
		return FALSE
	for(var/datum/organ/external/O in H.organs)
		for(var/obj/item/weapon/implant/rig_neural_link/I in O.implants)
			if(!QDELETED(I))
				return TRUE
	return FALSE

///Passive neural-link drain: rides rig.dm process_rig_modules() like every other
///module (get_power_usage is called once per 2-second tick for an activated module).
///Only a live neural link draws power; Hardsuit Control alone or an empty slot draws 0.
/obj/item/rig_module/ai_container/get_power_usage()
	var/mob/living/silicon/pai/pilot = integratedpai?.pai
	if(pilot && pai_neural_linked(pilot))
		return RIG_NL_PASSIVE_POWER
	return 0

///Body control needs all three (slotted controller, Neural Link software, wearer
///implant) and a live rig cell: a dead cell drops the link (hands/throw/move and
///the body HUD refuse); rig-side Hardsuit Control verbs keep their own checks.
/obj/item/rig_module/ai_container/proc/pai_neural_linked(var/mob/user)
	if(!holds_controller(user))
		return FALSE
	var/mob/living/silicon/pai/P = user
	if(!istype(P) || !(SOFT_NL in P.software))
		return FALSE
	var/mob/living/carbon/human/wearer = get_worn_wearer()
	if(!wearer || !has_neural_link(wearer))
		return FALSE
	return rig.has_cell_charge()

///Hardsuit Control and Neural Link cannot be uninstalled while slotted in this rig.
/mob/living/silicon/pai/proc/can_uninstall_rig_software(var/target)
	if((target == SOFT_HC || target == SOFT_NL) && get_rig_ai_container())
		to_chat(src, "<span class='warning'>You cannot uninstall \the [target] while you are slotted in a rigsuit.</span>")
		return FALSE
	return TRUE
