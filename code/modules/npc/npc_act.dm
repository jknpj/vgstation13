// npc_act exists only on the types below, each bridging a client gate that a client-less unit cannot pass.

/// The robot empty-hand click reaches `attack_hand` only with a client.
/obj/machinery/conveyor_switch/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && U.module_active)
		reason = "a module is active: the click would go to attackby"
	if(!reason && is_pulselocked(U))
		reason = "[src] is locked against silicons"
	if(reason)
		U.npc_act_reason = reason
		U.npc_act_code = code
		return NPC_ACT_REFUSED
	add_hiddenprint(U)
	attack_hand(U)
	return NPC_ACT_DONE

/// tgui's `ui_act` needs an open window.
/obj/machinery/computer/shuttle_control/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U, var/obj/docking_port/destination/port)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && (stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		reason = "[src] is unpowered or broken"
	if(!reason && is_pulselocked(U))
		reason = "[src] is locked against silicons"
	if(!reason && !allow_silicons)
		reason = "[src] refuses silicons"
	if(!reason && !allowed(U))
		reason = "no access to [src]"
	if(!reason && (!port || !(port in all_docking_ports)))
		reason = "[port] is not a docking port"
		code = NPC_FAIL_UNSUPPORTED
	if(reason)
		U.npc_act_reason = reason
		U.npc_act_code = code
		return NPC_ACT_REFUSED
	selected_port = port
	procgen_target = null
	try_move(U)
	return NPC_ACT_DONE

/// The console's Topic links need a client window.
/obj/machinery/computer/smelting/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && (stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		reason = "[src] is unpowered or broken"
	if(!reason && is_pulselocked(U))
		reason = "[src] is locked against silicons"
	if(!reason && (!frequency || !radio_connection || !smelter_tag))
		reason = "[src] is not linked to a smelter"
		code = NPC_FAIL_UNSUPPORTED
	if(reason)
		U.npc_act_reason = reason
		U.npc_act_code = code
		return NPC_ACT_REFUSED
	var/mob/old_usr = usr
	usr = U
	Topic("toggle_power=1", list("toggle_power" = "1"))
	U.unset_machine()
	usr = old_usr
	return NPC_ACT_DONE

/// The console's Topic links need a client window.
/obj/machinery/computer/stacking_unit/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U, var/typepath)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && (stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		reason = "[src] is unpowered or broken"
	if(!reason && is_pulselocked(U))
		reason = "[src] is locked against silicons"
	if(!reason && (!frequency || !radio_connection || !stacker_tag))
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
	Topic("release=[typepath]", list("release" = typepath))
	U.unset_machine()
	usr = old_usr
	return NPC_ACT_DONE

/// MULEbot controls are Topic links and an `input()` prompt, both client-only.
/obj/machinery/bot/mulebot/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U, var/action = NPC_MULE_ACT_DISPATCH, var/dest_location = null)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && open)
		reason = "[src] has its maintenance hatch open"
	if(!reason && !has_power())
		reason = "[src] has no power"
	if(!reason && is_pulselocked(U))
		reason = "[src] is locked against silicons"
	if(!reason && (!wires || !(wires.Motor1() || wires.Motor2()) || !wires.BeaconRX()))
		reason = "[src] has damaged motor or beacon wiring"
		code = NPC_FAIL_UNSUPPORTED
	if(!reason && locked && !allowed(U) && !issilicon(U))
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
			var/obj/machinery/navbeacon/cargo_home = null
			var/obj/machinery/navbeacon/fallback_home = null
			var/home_valid = FALSE
			if(istext(dest_location) && length(dest_location))
				for(var/obj/machinery/navbeacon/N in navbeacons)
					if(N.gcDestroyed || !isturf(N.loc) || N.z != src.z || N.freq != beacon_freq)
						continue
					if(N.location == dest_location)
						dest_beacon = N
						continue
					if(istext(home_destination) && length(home_destination) && home_destination != dest_location && N.location == home_destination)
						home_valid = TRUE
					if(N.codes && N.codes["delivery"] && istext(N.location) && length(N.location))
						var/area/home_area = get_area(N)
						var/is_cargo_home = istype(home_area, /area/supply/storage) || istype(home_area, /area/supply/office) || findtext(N.location, "qm") || findtext(N.location, "cargo")
						if(is_cargo_home)
							if(!cargo_home || get_dist(src, N) < get_dist(src, cargo_home))
								cargo_home = N
						else if(!fallback_home || get_dist(src, N) < get_dist(src, fallback_home))
							fallback_home = N
			if(!dest_beacon)
				U.npc_act_reason = "[dest_location] is not a reachable delivery beacon for [src]"
				U.npc_act_code = NPC_FAIL_UNSUPPORTED
				return NPC_ACT_REFUSED
			if(!on)
				turn_on()
			// Set before set_destination because receive_signal snapshots home/auto flags into the order.
			if(!home_valid)
				var/obj/machinery/navbeacon/chosen_home = cargo_home || fallback_home
				if(chosen_home)
					home_destination = chosen_home.location
			auto_unload = TRUE
			auto_return = TRUE
			if(mode == MODE_WAITING)
				mode = MODE_IDLE
			set_destination(dest_location)
			start()
			return NPC_ACT_DONE
		if(NPC_MULE_ACT_UNLOAD)
			if(return_load() && mode != MODE_LOADING)
				unload(0)
			return NPC_ACT_DONE
	U.npc_act_reason = "unsupported mulebot action: [action]"
	U.npc_act_code = NPC_FAIL_UNSUPPORTED
	return NPC_ACT_REFUSED

/// ChemMaster actions are browser Topic links, client-only.
/obj/machinery/chem_master/proc/npc_act(var/mob/living/silicon/robot/npc_unit/U, var/list/href_list)
	if(!istype(U)) // only NPC units, never a player's mob
		return NPC_ACT_REFUSED
	var/reason = U.npc_act_gate(src)
	var/code = NPC_FAIL_GATE
	if(!reason && (stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		reason = "[src] is unpowered or broken"
	if(!reason && is_pulselocked(U))
		reason = "[src] is locked against silicons"
	if(!reason && (!islist(href_list) || !length(href_list)))
		reason = "no action given for [src]"
		code = NPC_FAIL_UNSUPPORTED
	if(!reason)
		// Nothing else: not "remove" (which with the transfer mode off destroys reagents), not "toggle", not bottles.
		var/list/known = list("add", "amount", "percent", "createpill_multiple", "eject")
		for(var/key in href_list)
			if(!(key in known))
				reason = "\"[key]\" is not an action a unit performs on [src]"
				code = NPC_FAIL_UNSUPPORTED
				break
	// The value of "createpill_multiple" is the number of pills a player types into the prompt.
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
	// The client-less branch reads the count from the prompt's default; the default the next chemist sees is put back afterwards.
	var/prompt_default = last_pill_amt
	if(pill_count)
		last_pill_amt = pill_count
	Topic(null, href_list)
	if(pill_count)
		last_pill_amt = prompt_default
	U.unset_machine()
	usr = old_usr
	return NPC_ACT_DONE
