/*
	npc_act exists only on the three types below, each bridging a client gate that a client-less
	unit cannot pass. Anything a client-less mob can do through the game's own procs is called
	directly by the API (npc_api.dm), never from here. Add a type only when its client gate is
	proven and cited, and never add behaviour: gates, then the exact proc the player path ends in.
	Not verbs, no other Topics; only `api_flip_switch`, `api_send_shuttle`, and `api_toggle_smelter` call them.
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
/// `shuttle_computers.dm:561-605`): the "select" and "send" actions with their own gates.
/obj/machinery/computer/shuttle_control/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U, var/obj/docking_port/destination/port)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && (stat & (NOPOWER|BROKEN|FORCEDISABLE))) // computer.dm:45, tgui/states/default.dm:51
		reason = "[src] is unpowered or broken"
	if(!reason && is_pulselocked(U)) // machinery.dm:597
		reason = "[src] is locked against silicons"
	if(!reason && !allow_silicons) // shuttle_computers.dm:565
		reason = "[src] refuses silicons"
	if(!reason && !allowed(U)) // shuttle_computers.dm:576, :600
		reason = "no access to [src]"
	if(!reason && (!port || !(port in all_docking_ports))) // shuttle_computers.dm:579
		reason = "[port] is not a docking port"
		code = NPC_FAIL_UNSUPPORTED
	if(reason)
		U.npc_act_reason = reason
		U.npc_act_code = code
		return NPC_ACT_REFUSED
	selected_port = port // shuttle_computers.dm:582
	procgen_target = null // shuttle_computers.dm:583
	try_move(U) // shuttle_computers.dm:603
	return NPC_ACT_DONE

/// Bridges nano/browser HTML Topic links on the ore processing console (`machine_processing.dm:68,158-161`,
/// `machinery.dm:569-596`), which have no client window on an autonomous unit.
/obj/machinery/computer/smelting/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && (stat & (NOPOWER|BROKEN|FORCEDISABLE))) // machinery.dm:571
		reason = "[src] is unpowered or broken"
	if(!reason && is_pulselocked(U)) // machinery.dm:597
		reason = "[src] is locked against silicons"
	if(!reason && (!frequency || !radio_connection || !smelter_tag)) // machine_processing.dm:242-251
		reason = "[src] is not linked to a smelter"
		code = NPC_FAIL_UNSUPPORTED
	if(reason)
		U.npc_act_reason = reason
		U.npc_act_code = code
		return NPC_ACT_REFUSED
	var/mob/old_usr = usr
	usr = U
	Topic("toggle_power=1", list("toggle_power" = "1")) // machine_processing.dm:158-161
	U.unset_machine()
	usr = old_usr
	return NPC_ACT_DONE
