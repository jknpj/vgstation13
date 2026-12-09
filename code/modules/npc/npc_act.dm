/*
	npc_act exists only on the two types below, each bridging a client gate that a client-less
	unit cannot pass. Anything a client-less mob can do through the game's own procs is called
	directly by the API (npc_api.dm), never from here. Add a type only when its client gate is
	proven and cited, and never add behaviour: gates, then the exact proc the player path ends in.
	Not verbs, no Topic; only `api_flip_switch` and `api_send_shuttle` call them.
*/

/// Bridges the robot empty-hand click, which reaches `attack_hand` only with a client
/// (`machinery.dm:599-603`).
/obj/machinery/conveyor_switch/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && U.module_active)
		reason = "a module is active: the click would go to attackby" // cyborg.dm:87-89
	if(!reason && is_pulselocked(U))
		reason = "[src] is locked against silicons" // machinery.dm:597
	if(reason)
		U.npc_act_reason = reason
		U.npc_act_code = code
		return NPC_ACT_REFUSED
	add_hiddenprint(U)
	attack_hand(U)
	return NPC_ACT_DONE

/// Bridges tgui's `ui_act`, which needs an open window (`tgui/external.dm:95`,
/// `shuttle_computers.dm:503-530`): the "select" and "send" actions with their own gates.
/obj/machinery/computer/shuttle_control/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U, var/obj/docking_port/destination/port)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && !allow_silicons) // :496
		reason = "[src] refuses silicons"
	if(!reason && !allowed(U)) // :504, :526
		reason = "no access to [src]"
	if(!reason && (!port || !(port in all_docking_ports))) // :507
		reason = "[port] is not a docking port"
		code = NPC_FAIL_UNSUPPORTED
	if(reason)
		U.npc_act_reason = reason
		U.npc_act_code = code
		return NPC_ACT_REFUSED
	selected_port = port // :510
	try_move(U) // :529
	return NPC_ACT_DONE
