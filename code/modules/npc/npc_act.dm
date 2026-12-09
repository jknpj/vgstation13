/*
	npc_act: a compatibility layer for client-gated interactions. Never add behaviour here.

	`/atom/proc/npc_act(user, action, params)` exists only where the path a player's input
	takes is closed to a client-less mob, because a game proc on that path reads `client`.
	Everything a client-less mob can already do through the game's own procs does NOT go
	through here; the API (npc_api.dm) calls those procs directly: walking and bump-opening
	doors, `Bumped` digging, `preattack`/`attackby`/`afterattack` with an explicit user,
	`CtrlClick` (pull), `CtrlMouseDropFrom` (drag), a door's `attack_robot`.

	An implementation here is thin: the gates the client-gated path would have checked
	(an NPC unit, not incapacitated, not locked down, `Adjacent`), then the exact proc that
	path ends in. No decisions, no loops (a switch that needs three clicks is clicked three
	times by the job, one `npc_act` per click), and no copy of what the object does. If an
	override would have to duplicate game code, call the game's proc instead.

	These procs are not verbs and have no `Topic`; `npc_act_check` refuses any caller that is
	not an NPC unit, so a player cannot reach them. Callers: `api_act` only.

	Overrides, each with the client gate it stands in for:

	/obj/machinery            the empty-hand click. `attack_robot` -> `attack_ai` reaches
	                          `attack_hand` for a robot only with `user.client &&
	                          user.client.eye == user` (`machinery.dm:599-603`).
	/obj/machinery/computer/shuttle_control
	                          "send". The console's `ui_act` returns before the action unless
	                          a tgui window is open (`tgui/external.dm:95`), so `select` and
	                          `send` (`shuttle_computers.dm:503-530`) cannot run without a
	                          client.

	Hook for later, not implemented: consoles answer `npc_act(user, "ui", list(action, params))`
	by calling their `ui_act` (tgui) or `Topic` (HTML) with the checks a UI session makes.
*/

/// Records why an `npc_act` was refused and returns the refusal.
/atom/proc/npc_act_refuse(var/mob/living/user, var/reason, var/code = NPC_FAIL_GATE)
	var/mob/living/silicon/robot/npc_unit/U = user
	if(istype(U))
		U.npc_act_reason = reason
		U.npc_act_code = code
	return NPC_ACT_REFUSED

/// The gates every `npc_act` passes: a client-less NPC unit that can act (`cyborg.dm:18`)
/// and stands `Adjacent`. Returns null when the call may go on, else the refusal.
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

/// Default: this atom has no client-gated path, so there is nothing to bridge. Use the
/// game's own proc through the API.
/atom/proc/npc_act(var/mob/living/user, var/action = null, var/list/params = null)
	return npc_act_refuse(user, "[src] has no client-gated interaction; call the game's own proc", NPC_FAIL_UNSUPPORTED)

/// The empty-hand click on a machine, past the client gate at `machinery.dm:599-603`.
/obj/machinery/npc_act(var/mob/living/user, var/action = null, var/list/params = null)
	var/refused = npc_act_check(user)
	if(refused)
		return refused
	var/mob/living/silicon/robot/npc_unit/U = user
	if(U.module_active)
		// An active module sends the click to `attackby` instead (`cyborg.dm:87-89`).
		return npc_act_refuse(U, "a module is active: the click would go to attackby")
	if(is_pulselocked(U)) // `machinery.dm:597`, checked before the client gate
		return npc_act_refuse(U, "[src] is locked against silicons")
	add_hiddenprint(U)
	attack_hand(U)
	return NPC_ACT_DONE

/// "send" on a shuttle console: the `select` and `send` actions (`shuttle_computers.dm:503-530`)
/// with their own gates. `params["port"]` is the destination port.
/obj/machinery/computer/shuttle_control/npc_act(var/mob/living/user, var/action = null, var/list/params = null)
	if(action != "send")
		return ..()
	var/refused = npc_act_check(user)
	if(refused)
		return refused
	var/obj/docking_port/destination/port = params ? params["port"] : null
	if(!allow_silicons) // :496
		return npc_act_refuse(user, "[src] refuses silicons")
	if(!allowed(user)) // :504, :526
		return npc_act_refuse(user, "no access to [src]")
	if(!port || !(port in all_docking_ports)) // :507
		return npc_act_refuse(user, "[port] is not a docking port", NPC_FAIL_UNSUPPORTED)
	selected_port = port // :510
	try_move(user) // :529
	return NPC_ACT_DONE
