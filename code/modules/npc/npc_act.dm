/*
	npc_act: how an NPC interacts with an object.

	`/atom/proc/npc_act(user, action, params)` is the one door jobs use to touch a thing in
	the world. A job never calls `attack_hand`, `attack_robot`, `Topic` or `ui_act` itself:
	it asks the object, through `api_act` in npc_api.dm, and the object routes the request
	to the path a player's input would reach.

	The default implementation enforces the player gates (the user is an NPC unit that can
	act and stands `Adjacent`) and then does what an empty-hand click does for a client-less
	borg: `attack_hand` with no module active. A client-less borg cannot use the click path
	for a machine otherwise: `ClickOn` needs a client (`cyborg.dm:14`), and `attack_ai`
	forwards to `attack_hand` only for a user with a client (`machinery.dm:599`).

	An object type that needs more than one click overrides `npc_act` here, in the NPC
	module, as a new proc only NPCs call. It still reaches the object through the calls a
	player makes. These procs are not verbs and have no `Topic`: a player cannot reach them,
	and `npc_act_check` refuses any caller that is not an NPC unit.

	Hook for later, not implemented: a console type would answer
	`npc_act(user, "ui", list(action, params))` by calling its `ui_act` (tgui) or `Topic`
	(HTML) with the checks a player's UI session makes.
*/


/// Records why an `npc_act` was refused and returns the refusal code.
/atom/proc/npc_act_refuse(var/mob/living/user, var/reason, var/code = NPC_FAIL_GATE)
	var/mob/living/silicon/robot/npc_unit/U = user
	if(istype(U))
		U.npc_act_reason = reason
		U.npc_act_code = code
	return NPC_ACT_REFUSED

/// The gates every `npc_act` passes before it reaches the object: a client-less NPC unit,
/// able to act, standing `Adjacent`. Returns null when the call may go on, else the refusal.
/atom/proc/npc_act_check(var/mob/living/user)
	var/mob/living/silicon/robot/npc_unit/U = user
	if(!istype(U) || U.client)
		return NPC_ACT_REFUSED // not an NPC unit: no reason to record on a player
	if(U.incapacitated())
		return npc_act_refuse(U, "the unit is stunned or restrained")
	if(U.lockdown)
		return npc_act_refuse(U, "the unit is locked down")
	if(!U.Adjacent(src))
		return npc_act_refuse(U, "[src] is out of reach")
	return null

/// Default: the empty-hand click. Returns NPC_ACT_DONE, or the refusal of a failed gate.
/atom/proc/npc_act(var/mob/living/user, var/action = null, var/list/params = null)
	var/refused = npc_act_check(user)
	if(refused)
		return refused
	// An active module sends the click to `attackby`; only an empty hand reaches the machine.
	var/mob/living/silicon/robot/npc_unit/U = user
	U.module_active = null
	U.face_atom(src)
	usr = U
	attack_hand(U)
	return NPC_ACT_DONE

/// A conveyor switch: "forward" clicks until the belt runs forward. A fresh switch needs up
/// to three clicks (`conveyor2.dm:519-545`: off, reverse or forward by its last position);
/// a one-way switch built for reverse (`convdir == -1`) only toggles between off and
/// reverse, so it is refused.
/obj/machinery/conveyor_switch/npc_act(var/mob/living/user, var/action = null, var/list/params = null)
	if(action != "forward")
		return ..()
	var/refused = npc_act_check(user)
	if(refused)
		return refused
	if(position == 1)
		return NPC_ACT_DONE
	if(convdir == -1)
		return npc_act_refuse(user, "[src] only runs backwards", NPC_FAIL_UNSUPPORTED)
	var/mob/living/silicon/robot/npc_unit/U = user
	usr = U
	for(var/click = 1 to NPC_LINE_SWITCH_TRIES)
		U.module_active = null
		attack_hand(U)
		if(position == 1)
			return NPC_ACT_DONE
	return npc_act_refuse(user, "[src] will not stay forward (position [position])", NPC_FAIL_UNSUPPORTED)
