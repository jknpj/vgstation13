/*
	npc_act exists only on the types below, each bridging a client gate that a client-less
	unit cannot pass. Anything a client-less mob can do through the game's own procs is called
	directly by the API (npc_api.dm), never from here. Add a type only when its client gate is
	proven and cited, and never add behaviour: gates, then the exact proc the player path ends in.
	Not verbs, no other Topics; only `api_flip_switch`, `api_send_shuttle`, `api_toggle_smelter`,
	`api_release_stacker`, `api_dispatch_mulebot`, and `api_npc_act` call them.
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

/// Bridges nano/browser HTML Topic links on the stacking machine console (`machine_stacking.dm:43,64-69`,
/// `machinery.dm:569-596`), which require an open browser window on a client-less unit.
/obj/machinery/computer/stacking_unit/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U, var/typepath)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && (stat & (NOPOWER|BROKEN|FORCEDISABLE))) // machinery.dm:571
		reason = "[src] is unpowered or broken"
	if(!reason && is_pulselocked(U)) // machinery.dm:597
		reason = "[src] is locked against silicons"
	if(!reason && (!frequency || !radio_connection || !stacker_tag)) // machine_stacking.dm:71-81
		reason = "[src] is not linked to a stacking machine"
		code = NPC_FAIL_UNSUPPORTED
	if(!reason && (!istext(typepath) || !length(typepath)))
		reason = "no stack type specified for [src]"
		code = NPC_FAIL_UNSUPPORTED
	if(reason)
		U.npc_act_reason = reason
		U.npc_act_code = code
		return NPC_ACT_REFUSED
	var/mob/old_usr = usr
	usr = U
	Topic("release=[typepath]", list("release" = typepath)) // machine_stacking.dm:64-69
	U.unset_machine()
	usr = old_usr
	return NPC_ACT_DONE

/// Bridges MULEbot HTML Topic controls and interactive `input()` destination selection
/// (`mulebot.dm:373-496`), letting a client-less unit power on, dispatch to a navbeacon, or unload.
/obj/machinery/bot/mulebot/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U, var/action = NPC_MULE_ACT_DISPATCH, var/dest_location = null)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && open) // mulebot.dm:242,287-299
		reason = "[src] has its maintenance hatch open"
	if(!reason && !has_power()) // mulebot.dm:389,507-508
		reason = "[src] has no power"
	if(!reason && is_pulselocked(U)) // machinery.dm:597
		reason = "[src] is locked against silicons"
	if(!reason && (!wires || !(wires.Motor1() || wires.Motor2()) || !wires.BeaconRX())) // mulebot.dm:911
		reason = "[src] has damaged motor or beacon wiring"
		code = NPC_FAIL_UNSUPPORTED
	if(!reason && locked && !allowed(U) && !issilicon(U)) // mulebot.dm:266
		reason = "no access to [src]"
	if(reason)
		U.npc_act_reason = reason
		U.npc_act_code = code
		return NPC_ACT_REFUSED

	switch(action)
		if(NPC_MULE_ACT_POWER)
			if(!on)
				turn_on()
			return NPC_ACT_DONE
		if(NPC_MULE_ACT_DISPATCH)
			var/obj/machinery/navbeacon/dest_beacon = null
			if(istext(dest_location) && length(dest_location))
				for(var/obj/machinery/navbeacon/N in navbeacons)
					if(N.gcDestroyed || !isturf(N.loc) || N.z != src.z || N.freq != beacon_freq)
						continue
					if(N.location == dest_location)
						dest_beacon = N
						break
			if(!dest_beacon)
				U.npc_act_reason = "[dest_location] is not a reachable delivery beacon for [src]"
				U.npc_act_code = NPC_FAIL_UNSUPPORTED
				return NPC_ACT_REFUSED
			if(!on)
				turn_on()
			auto_unload = TRUE
			auto_return = TRUE
			if(mode == MODE_WAITING)
				mode = MODE_IDLE
			set_destination(dest_location) // mulebot.dm:450
			start() // mulebot.dm:426
			return NPC_ACT_DONE
		if(NPC_MULE_ACT_UNLOAD)
			if(return_load() && mode != MODE_LOADING)
				unload(0) // mulebot.dm:482
			return NPC_ACT_DONE
	U.npc_act_reason = "unsupported mulebot action: [action]"
	U.npc_act_code = NPC_FAIL_UNSUPPORTED
	return NPC_ACT_REFUSED

/// The ChemMaster Topic keys a unit may send: move a reagent from the beaker to the buffer
/// ("add" with "amount" or "percent"), make pills, eject. Nothing else: not "remove" (which with
/// the transfer mode off destroys reagents), not "toggle", not bottles.
/proc/npc_chem_master_actions()
	return list("add", "amount", "percent", "createpill_multiple", "eject")

/// Bridges ChemMaster browser Topic actions (`chem_master.dm:192-463`), allowing a client-less
/// NPC unit to move a reagent to the buffer, eject containers or trigger `createpill_multiple`
/// with the client-less defaults. Only the keys in `npc_chem_master_actions()`.
/obj/machinery/chem_master/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U, var/list/href_list)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && (stat & (NOPOWER|BROKEN|FORCEDISABLE))) // machinery.dm:571
		reason = "[src] is unpowered or broken"
	if(!reason && is_pulselocked(U)) // machinery.dm:597
		reason = "[src] is locked against silicons"
	if(!reason && (!islist(href_list) || !length(href_list)))
		reason = "no action given for [src]"
		code = NPC_FAIL_UNSUPPORTED
	if(!reason)
		var/list/known = npc_chem_master_actions()
		for(var/key in href_list)
			if(!(key in known))
				reason = "\"[key]\" is not an action a unit performs on [src]"
				code = NPC_FAIL_UNSUPPORTED
				break
	// The value of "createpill_multiple" is the number of pills: what a player types into the prompt
	// (chem_master.dm:411). A unit always says how many; it never inherits the last chemist's number.
	var/pill_count = 0
	if(!reason && href_list["createpill_multiple"])
		pill_count = text2num(href_list["createpill_multiple"])
		if(!container)
			reason = "[src] has no container loaded"
		else if(!reagents || reagents.total_volume <= 0)
			reason = "[src] buffer is empty"
			code = NPC_FAIL_UNSUPPORTED
		else if(!pill_count || pill_count < 1 || pill_count != round(pill_count))
			reason = "no pill count given for [src]"
			code = NPC_FAIL_UNSUPPORTED
	if(reason)
		U.npc_act_reason = reason
		U.npc_act_code = code
		return NPC_ACT_REFUSED
	var/mob/old_usr = usr
	usr = U
	// The client-less branch reads the count from the prompt's default (chem_master.dm:413); the
	// default the next chemist sees is put back afterwards.
	var/prompt_default = last_pill_amt
	if(pill_count)
		last_pill_amt = pill_count
	Topic(null, href_list)
	if(pill_count)
		last_pill_amt = prompt_default
	U.unset_machine()
	usr = old_usr
	return NPC_ACT_DONE
