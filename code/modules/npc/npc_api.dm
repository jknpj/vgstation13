// A job never touches the body, a module item or a machine directly: it calls an `api_*` proc here and reads the result.

/// The gate every player input passes first: `incapacitated()`, lockdown and the actor's own guards.
/datum/npc_actor/proc/api_can_act()
	if(!usable())
		return FALSE
	if(body.incapacitated() || body.lockdown)
		last_error = "the unit is stunned, restrained or locked down"
		last_error_code = NPC_FAIL_GATE
		return FALSE
	return TRUE

/// What the Say verb does; `say()` reads the channel key off the front of the message.
/datum/npc_actor/proc/api_say(var/message)
	if(!usable() || say_disabled)
		return FALSE
	return body.say(message) ? TRUE : FALSE

/datum/npc_actor/proc/api_refuse(var/message)
	last_error = message
	last_error_code = NPC_FAIL_GATE
	return FALSE

/// `ClickOn` drops a click made before the attack delay is over.
/datum/npc_actor/proc/api_can_click()
	if(!api_can_act())
		return FALSE
	if(body.attack_delayer.blocked())
		return api_refuse("the unit is between attacks")
	return TRUE

/datum/npc_actor/proc/api_step(var/turf/T)
	clear_walk_error()
	if(!api_can_act() || !isturf(T))
		return FALSE
	if(get_dist(body, T) != 1)
		return api_refuse("[T] is not one tile away")
	if(body.area_is_forbidden(T))
		return api_refuse("[T] is in a forbidden area")
	if(body.pulling && !ismob(body.pulling) && get_turf(body.pulling) == T)
		return api_refuse("cannot step onto its own towed [body.pulling]")
	var/sdir = get_dir(body, T)
	if((sdir & (sdir - 1)) && !npc_corner_open(get_step(body, sdir & (NORTH|SOUTH))) && !npc_corner_open(get_step(body, sdir & (EAST|WEST))))
		return api_refuse("a diagonal step past two blocked corners")
	var/mob/old_usr = usr
	usr = body
	body.set_glide_size(DELAY2GLIDESIZE(NPC_WALK_DS_PER_TILE))
	var/moved = body.Move(T) && get_turf(body) == T
	usr = old_usr
	return moved

/datum/npc_actor/proc/api_walk_to(var/atom/target, var/allow_engine = TRUE, var/mobs_block = TRUE, var/purpose = NPC_ROUTE_WALK)
	clear_walk_error()
	if(!api_can_act() || !target)
		return FALSE
	var/mob/old_usr = usr
	usr = body
	var/walk_ok = FALSE
	if(!allow_engine && isturf(target))
		walk_ok = walk_to_turf(target, null, FALSE, mobs_block, TRUE, purpose)
	else
		walk_ok = travel_to(target, owner ? owner:access_key : null, purpose)
	usr = old_usr
	return walk_ok

/datum/npc_actor/proc/api_walk_beside(var/atom/target, var/purpose = NPC_ROUTE_WALK)
	clear_walk_error()
	if(!api_can_act() || !target)
		return FALSE
	var/mob/old_usr = usr
	usr = body
	var/ok = approach(target, null, purpose)
	usr = old_usr
	return ok

/// The tail of `ClickOn`: preattack, then attackby, then afterattack.
/datum/npc_actor/proc/api_use(var/atom/target)
	if(!api_can_click() || !target)
		return FALSE
	var/obj/item/I = body.get_active_hand()
	if(!I)
		return api_refuse("no active module to use on [target]")
	if(!target.Adjacent(body, MAX_ITEM_DEPTH))
		return api_refuse("[target] is out of reach")
	var/mob/old_usr = usr
	usr = body
	body.face_atom(target)
	if(I.preattack(target, body, TRUE))
		usr = old_usr
		return TRUE
	if(target.gcDestroyed)
		usr = old_usr
		return TRUE
	if(target.attackby(I, body, null))
		usr = old_usr
		return TRUE
	if(I && target && !target.gcDestroyed)
		I.afterattack(target, body, TRUE, null)
	usr = old_usr
	return TRUE

/// A click on a distant tile with a gun in hand: `gun/afterattack` without proximity, which fires. TRUE when a shot left.
/datum/npc_actor/proc/api_fire(var/obj/item/weapon/gun/G, var/atom/target)
	clear_walk_error()
	if(!api_can_click() || busy || !G || !target)
		return FALSE
	if(get_dist(body, target) < NPC_KA_MIN_RANGE)
		return api_refuse("[target] is too close to fire at")
	if(!G.can_discharge())
		return api_refuse("[G] is empty")
	if(!npc_line_of_fire_clear(body, target))
		return api_refuse("the line of fire to [target] is not clear")
	if(!hold_module(G))
		return FALSE
	var/mob/old_usr = usr
	usr = body
	body.face_atom(target)
	var/fired_before = G.last_fired
	pull_trigger(G, target)
	usr = old_usr
	// `ready_to_fire` stamps the gun before the chamber check: `can_discharge()` above is what makes the stamp mean a shot.
	return G.last_fired != fired_before

/// `gun/Fire` sleeps after the shot leaves. The caller gets back at that sleep, so the subsystem's loop is not held, and the unit is busy until the click returns.
/datum/npc_actor/proc/pull_trigger(var/obj/item/weapon/gun/G, var/atom/target)
	set waitfor = FALSE
	busy = TRUE
	busy_deadline = world.time + NPC_FIRE_BUSY_TIMEOUT
	G.afterattack(target, body, FALSE, null)
	if(!gcDestroyed)
		busy = FALSE

/datum/npc_actor/proc/api_use_in_hand(var/obj/item/I)
	if(!api_can_act() || !I)
		return FALSE
	if(!body.activated(I))
		return api_refuse("[I] is not in a module slot")
	var/obj/item/previous = body.module_active
	body.module_active = I
	var/mob/old_usr = usr
	usr = body
	I.attack_self(body)
	usr = old_usr
	if(!previous || body.activated(previous))
		body.module_active = previous
	return TRUE


/// The game's `Bumped` runs `attackby`, whose `do_after` sleeps for the dig.
/datum/npc_actor/proc/api_dig(var/turf/unsimulated/mineral/rock, var/travel = FALSE)
	clear_walk_error()
	if(!api_can_act() || digging)
		return FALSE
	if(!istype(rock))
		return api_refuse("not a rock: [rock]")
	if(!body.Adjacent(rock))
		return api_refuse("not next to the rock")
	// The drill is held before the click: without it there is no dig.
	var/obj/item/weapon/pickaxe/drill = module_item(/obj/item/weapon/pickaxe)
	if(!drill)
		return fail("this module has no drill", NPC_FAIL_NO_TOOL)
	if(!hold_module(drill))
		return FALSE
	digging = TRUE
	dig_cancel = FALSE
	dig_result = NPC_DIG_NONE
	#if UNIT_TESTS_ENABLED
	if(sync_dig)
		dig_run(rock, travel)
		if(!gcDestroyed)
			digging = FALSE
		return TRUE
	#endif
	spawn(0)
		dig_run(rock, travel)
		if(!gcDestroyed)
			digging = FALSE
	return TRUE

/datum/npc_actor/proc/dig_run(var/turf/unsimulated/mineral/rock, var/travel = FALSE)
	if(gcDestroyed || !body || body.gcDestroyed || !rock)
		return
	var/datum/npc_borg_brain/dig_owner = owner
	var/mob/old_usr = usr
	usr = body
	// The dig is outside the brain's think budget.
	paths_this_think = 0
	body.face_atom(rock)
	rock.Bumped(body)
	usr = old_usr
	#if UNIT_TESTS_ENABLED
	if(!sync_dig)
		sleep(NPC_OBSTACLE_SETTLE)
	#else
	sleep(NPC_OBSTACLE_SETTLE)
	#endif
	if(dig_owner && SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.release(rock, dig_owner)
	if(gcDestroyed || !body || body.gcDestroyed)
		return
	if(dig_cancel)
		dig_cancel = FALSE
		dig_result = NPC_DIG_NONE
		return
	var/turf/now = locate(rock.x, rock.y, rock.z)
	dig_result = (istype(now, /turf/unsimulated/mineral) && now.density) ? NPC_DIG_FAILED : NPC_DIG_DONE
	if(dig_result == NPC_DIG_DONE)
		// An opened rock can join walkable areas: the ones it touches are stale.
		if(SSnpc_units && SSnpc_units.dispatcher)
			SSnpc_units.dispatcher.map_changed(rock)
		forget_plans()
	log_game("[NPC_TRACE_PREFIX] dig: unit=[body.name] purpose=[travel ? route_purpose : NPC_ROUTE_WORK] at=([rock.x],[rock.y],[rock.z]) result=[dig_result]")
	if(owner && owner.job)
		owner.job.dig_ended(rock, dig_result == NPC_DIG_DONE, now, travel)

/// With the satchel on an adjacent turf this gathers everything on it; on a box it empties the satchel.
/datum/npc_actor/proc/api_use_with(var/obj/item/I, var/atom/target)
	clear_walk_error()
	if(!api_can_act() || !I || !target)
		return FALSE
	if(!body.activated(I))
		return api_refuse("[I] is not in a module slot")
	var/obj/item/previous = body.module_active
	body.module_active = I
	var/ok = api_use(target)
	if(!previous || body.activated(previous))
		body.module_active = previous
	return ok

/// Through the game's own `attack_robot` (a door's `attack_ai` forwards to `attack_hand`).
/datum/npc_actor/proc/api_click_empty(var/atom/target)
	if(!api_can_act() || !target)
		return FALSE
	if(!body.Adjacent(target))
		return api_refuse("[target] is out of reach")
	var/mob/old_usr = usr
	usr = body
	body.module_active = null
	body.face_atom(target)
	target.attack_robot(body)
	usr = old_usr
	return TRUE

/datum/npc_actor/proc/api_flip_switch(var/obj/machinery/conveyor_switch/S)
	if(!api_can_act() || !S)
		return NPC_ACT_REFUSED
	var/mob/old_usr = usr
	usr = body
	body.module_active = null
	var/res = act_result(S.npc_act(body))
	usr = old_usr
	return res

/datum/npc_actor/proc/api_send_shuttle(var/obj/machinery/computer/shuttle_control/C, var/obj/docking_port/destination/port)
	if(!api_can_act() || !C)
		return NPC_ACT_REFUSED
	var/mob/old_usr = usr
	usr = body
	body.module_active = null
	var/res = act_result(C.npc_act(body, port))
	usr = old_usr
	return res

/datum/npc_actor/proc/api_toggle_smelter(var/obj/machinery/computer/smelting/C)
	if(!api_can_act() || !C)
		return NPC_ACT_REFUSED
	var/mob/old_usr = usr
	usr = body
	body.module_active = null
	var/res = act_result(C.npc_act(body))
	usr = old_usr
	return res

/datum/npc_actor/proc/api_release_stacker(var/obj/machinery/computer/stacking_unit/C, var/typepath)
	if(!api_can_act() || !C)
		return NPC_ACT_REFUSED
	var/mob/old_usr = usr
	usr = body
	body.module_active = null
	var/res = act_result(C.npc_act(body, typepath))
	usr = old_usr
	return res

/datum/npc_actor/proc/api_dispatch_mulebot(var/obj/machinery/bot/mulebot/M, var/action = NPC_MULE_ACT_DISPATCH, var/dest_location = null)
	if(!api_can_act() || !M)
		return NPC_ACT_REFUSED
	var/mob/old_usr = usr
	usr = body
	body.module_active = null
	var/res = act_result(M.npc_act(body, action, dest_location))
	usr = old_usr
	return res

/datum/npc_actor/proc/api_load_mulebot(var/obj/machinery/bot/mulebot/M, var/atom/movable/C)
	clear_walk_error()
	if(!api_can_act() || !M || !C)
		return FALSE
	if(!M.on)
		return api_refuse("[M] is turned off")
	if(C.anchored)
		return api_refuse("[C] is anchored")
	if(get_dist(body, M) > 1)
		return api_refuse("[M] is out of reach")
	if(get_dist(M, C) > 1)
		return api_refuse("[C] is too far from [M]")
	if(M.is_locking(/datum/locking_category/mulebot))
		return api_refuse("[M] is already full")
	if(body.pulling == C)
		api_release()
	var/mob/old_usr = usr
	usr = body
	M.MouseDropTo(C, body)
	usr = old_usr
	return (M.return_load() == C) ? TRUE : FALSE

/datum/npc_actor/proc/act_result(var/result)
	if(result == NPC_ACT_REFUSED)
		last_error = body.npc_act_reason
		last_error_code = body.npc_act_code
	return result

/// The ctrl-click: `Adjacent`, then `start_pulling`.
/datum/npc_actor/proc/api_pull(var/atom/movable/AM)
	clear_walk_error()
	if(!api_can_act() || !AM)
		return FALSE
	if(body.pulling == AM)
		return TRUE
	if(!body.Adjacent(AM))
		return api_refuse("[AM] is out of reach")
	if(!isturf(AM.loc) || !AM.can_be_pulled(body))
		return api_refuse("[AM] cannot be pulled")
	var/mob/old_usr = usr
	usr = body
	AM.CtrlClick(body)
	usr = old_usr
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.forget_component_at(get_turf(body))
	return body.pulling == AM

/datum/npc_actor/proc/api_release()
	if(!body || !body.pulling)
		return TRUE
	// A box that moves changes what the walkable area is: what was remembered of it is stale.
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.forget_component_at(get_turf(body))
	body.stop_pulling()
	return !body.pulling

/// Through the proc a ctrl-drag reaches, `CtrlMouseDropFrom`.
/datum/npc_actor/proc/api_drag(var/atom/movable/AM, var/turf/dest)
	clear_walk_error()
	if(!api_can_act() || !AM || !isturf(dest))
		return FALSE
	if(!body.Adjacent(dest))
		return api_refuse("the destination is out of reach")
	var/turf/before = get_turf(AM)
	var/mob/old_usr = usr
	usr = body
	AM.CtrlMouseDropFrom(dest, null, null, null, null, NPC_CTRL_DROP_PARAMS)
	usr = old_usr
	return get_turf(AM) != before

/// A server-side `Move` does not always deliver the bump (as with a rock, `api_dig`).
/datum/npc_actor/proc/api_enter(var/atom/A)
	clear_walk_error()
	if(!api_can_act() || !A)
		return FALSE
	if(body.loc == A)
		return TRUE
	if(!body.Adjacent(A))
		return api_refuse("[A] is out of reach")
	var/turf/spot = get_turf(A)
	if(spot)
		var/mob/old_usr = usr
		usr = body
		body.set_glide_size(DELAY2GLIDESIZE(NPC_WALK_DS_PER_TILE))
		body.Move(spot)
		if(body.loc != A)
			A.Bumped(body)
		usr = old_usr
	return body.loc == A

/datum/npc_actor/proc/api_set_zone(var/zone_name)
	if(!usable() || !zone_name)
		return FALSE
	if(!body.zone_sel)
		body.zone_sel = new /obj/abstract/screen/zone_sel(null)
	body.zone_sel.selecting = zone_name
	return TRUE

/datum/npc_actor/proc/api_use_gripper(var/atom/target)
	clear_walk_error()
	if(!api_can_act() || !target)
		return FALSE
	var/turf/TT = get_turf(target)
	if(body.area_is_forbidden(TT))
		return api_refuse("[target] is in a forbidden area")
	var/obj/item/weapon/gripper/G = body.get_active_hand()
	if(!istype(G))
		return api_refuse("no gripper active to use on [target]")
	if(!target.Adjacent(body, MAX_ITEM_DEPTH))
		return api_refuse("[target] is out of reach")
	var/mob/old_usr = usr
	usr = body
	body.face_atom(target)
	if(G.wrapped && G.wrapped.loc == G)
		body.GripperClickOn(target, "", G)
		usr = old_usr
		return TRUE
	usr = old_usr
	return api_use(target)

/datum/npc_actor/proc/api_gripper_drop(var/atom/target = null)
	clear_walk_error()
	if(!api_can_act())
		return FALSE
	var/obj/item/weapon/gripper/G = body.get_active_hand()
	if(!istype(G))
		G = module_item(/obj/item/weapon/gripper)
	if(!istype(G) || !G.wrapped)
		return TRUE
	var/atom/drop_at = target ? target : get_turf(body)
	if(body.area_is_forbidden(get_turf(drop_at)))
		return api_refuse("[drop_at] is in a forbidden area")
	var/mob/old_usr = usr
	usr = body
	G.drop_item(null, drop_at, TRUE, TRUE)
	usr = old_usr
	return (!G.wrapped) ? TRUE : FALSE

var/global/list/npc_ui_action_table = null

/// These take the action through tgui's `ui_act`, the rest through `Topic`.
var/global/list/npc_tgui_machine_types = list(/obj/machinery/chem_dispenser, /obj/machinery/atmospherics/unary/cryo_cell)

/datum/npc_actor/proc/api_ui(var/obj/machinery/M, var/list/href_list)
	clear_walk_error()
	if(!api_can_act() || !istype(M) || !islist(href_list))
		return FALSE
	// The only interface actions `api_ui` issues: machine type -> Topic key or tgui action -> null (any value) or the values allowed.
	if(!npc_ui_action_table)
		npc_ui_action_table = list(
			/obj/machinery/sleeper = list("wakeup" = null, "eject" = null, "chemical" = null, "amount" = null),
			/obj/machinery/chem_dispenser = list("ejectBeaker" = null, "amount" = null, "dispense" = null),
			/obj/machinery/reagentgrinder = list("action" = list("detach", "grind")),
			/obj/machinery/atmospherics/unary/cryo_cell = list("ejectBeaker" = null, "switchOn" = null, "ejectOccupant" = null),
			/obj/machinery/computer/cloning = list("lock" = null, "scan" = null, "clone" = null)
		)
	var/refusal = null
	var/list/allowed = null
	for(var/machine_type in npc_ui_action_table)
		if(istype(M, machine_type))
			allowed = npc_ui_action_table[machine_type]
			break
	if(!allowed)
		refusal = "[M] is not a machine a unit operates through its interface"
	else if(!length(href_list))
		refusal = "no action given for [M]"
	else
		for(var/key in href_list)
			if(!(key in allowed))
				refusal = "\"[key]\" is not an action a unit performs on [M]"
				break
			var/list/values = allowed[key]
			if(values && !(href_list[key] in values))
				refusal = "\"[key]=[href_list[key]]\" is not an action a unit performs on [M]"
				break
	if(refusal)
		last_error = refusal
		last_error_code = NPC_FAIL_UNSUPPORTED
		return FALSE
	if(body.area_is_forbidden(get_turf(M)))
		return api_refuse("[M] is in a forbidden area")
	var/gate = body.npc_act_gate(M) // client, incapacitated, lockdown, reach
	if(gate)
		return api_refuse(gate)
	if(M.stat & (NOPOWER|BROKEN|FORCEDISABLE))
		return api_refuse("[M] is unpowered or broken")
	if(M.is_pulselocked(body))
		return api_refuse("[M] is locked against silicons")
	var/mob/old_usr = usr
	usr = body
	if(is_type_in_list(M, npc_tgui_machine_types))
		var/res = tgui_act(M, href_list)
		usr = old_usr
		return res
	M.Topic(null, href_list)
	body.unset_machine()
	usr = old_usr
	return TRUE

/// `ui_act` refuses without a window whose status is interactive: this one is never opened, and gets its status from the machine's own `ui_status`.
/datum/npc_actor/proc/tgui_act(var/obj/machinery/M, var/list/params)
	var/datum/tgui/ui = new(body, M)
	ui.process_status()
	var/interactive = (ui.status == UI_INTERACTIVE)
	var/acted = FALSE
	if(interactive)
		acted = M.ui_act(params[1], params, ui, ui.state) ? TRUE : FALSE
	qdel(ui)
	if(acted && SStgui)
		SStgui.update_uis(M)
	body.unset_machine()
	return interactive ? TRUE : api_refuse("[M]'s interface does not respond to [body]")

/datum/npc_actor/proc/api_drag_into(var/atom/container, var/atom/movable/M)
	clear_walk_error()
	if(!api_can_act() || busy || !container || !M)
		return FALSE
	if(body.area_is_forbidden(get_turf(container)) || body.area_is_forbidden(get_turf(M)))
		return api_refuse("cannot handle targets in a forbidden area")
	if(!body.Adjacent(container) || !body.Adjacent(M))
		return api_refuse("[container] or [M] is out of reach")
	if(istype(container, /obj/machinery/sleeper))
		busy = TRUE
		busy_deadline = world.time + NPC_MED_BUSY_TIMEOUT
		#if UNIT_TESTS_ENABLED
		if(sync_dig)
			var/mob/sync_old_usr = usr
			usr = body
			container.MouseDropTo(M, body)
			usr = sync_old_usr
			if(!gcDestroyed)
				busy = FALSE
			return TRUE
		#endif
		spawn(0)
			if(!gcDestroyed && body && !body.gcDestroyed && container && M)
				var/mob/async_old_usr = usr
				usr = body
				container.MouseDropTo(M, body)
				usr = async_old_usr
			if(!gcDestroyed)
				busy = FALSE
		return TRUE
	var/mob/old_usr = usr
	usr = body
	container.MouseDropTo(M, body)
	usr = old_usr
	return TRUE

/datum/npc_actor/proc/api_drag_out(var/atom/container, var/turf/dest)
	clear_walk_error()
	if(!api_can_act() || !container || !isturf(dest))
		return FALSE
	if(body.area_is_forbidden(get_turf(container)) || body.area_is_forbidden(dest))
		return api_refuse("cannot eject into a forbidden area")
	if(!body.Adjacent(container) || !body.Adjacent(dest))
		return api_refuse("[container] or [dest] is out of reach")
	var/mob/old_usr = usr
	usr = body
	container.MouseDropFrom(dest, get_turf(container), dest)
	usr = old_usr
	return TRUE

/datum/npc_actor/proc/api_iv_attach(var/obj/machinery/iv_drip/IV, var/mob/living/carbon/human/patient = null)
	clear_walk_error()
	if(!api_can_act() || !istype(IV))
		return FALSE
	if(body.area_is_forbidden(get_turf(IV)))
		return api_refuse("[IV] is in a forbidden area")
	if(!body.Adjacent(IV))
		return api_refuse("[IV] is out of reach")
	var/mob/old_usr = usr
	if(!patient)
		if(!IV.attached)
			return TRUE
		usr = body
		IV.MouseDropFrom(null)
		usr = old_usr
		return (!IV.attached) ? TRUE : FALSE
	if(body.area_is_forbidden(get_turf(patient)))
		return api_refuse("[patient] is in a forbidden area")
	if(get_dist(patient, IV) > 1)
		return api_refuse("[patient] is too far from [IV]")
	if(IV.mode != IVDRIP_INJECTING)
		usr = body
		IV.AltClick()
		usr = old_usr
		if(IV.mode != IVDRIP_INJECTING)
			return api_refuse("[IV] stayed in blood-draw mode")
	if(IV.attached == patient)
		return TRUE
	usr = body
	if(IV.attached && IV.attached != patient)
		IV.MouseDropFrom(null)
	IV.MouseDropFrom(patient)
	usr = old_usr
	return (IV.attached == patient) ? TRUE : FALSE

/datum/npc_actor/proc/api_use_async(var/obj/item/I, var/atom/target)
	clear_walk_error()
	if(!api_can_act() || busy || !I || !target)
		return FALSE
	if(body.area_is_forbidden(get_turf(target)))
		return api_refuse("[target] is in a forbidden area")
	if(!target.Adjacent(body, MAX_ITEM_DEPTH))
		return api_refuse("[target] is out of reach")
	if(!hold_module(I))
		return FALSE
	busy = TRUE
	busy_deadline = world.time + NPC_MED_BUSY_TIMEOUT
	#if UNIT_TESTS_ENABLED
	if(sync_dig)
		api_use_with(I, target)
		if(!gcDestroyed)
			busy = FALSE
		return TRUE
	#endif
	spawn(0)
		if(!gcDestroyed && body && !body.gcDestroyed && I && target)
			api_use_with(I, target)
		if(!gcDestroyed)
			busy = FALSE
	return TRUE

/datum/npc_actor/proc/api_npc_act(var/obj/machinery/chem_master/CM, var/list/href_list)
	clear_walk_error()
	if(!api_can_act() || !istype(CM) || !islist(href_list))
		return NPC_ACT_REFUSED
	if(body.area_is_forbidden(get_turf(CM)))
		last_error = "[CM] is in a forbidden area"
		last_error_code = NPC_FAIL_GATE
		return NPC_ACT_REFUSED
	var/mob/old_usr = usr
	usr = body
	var/res = act_result(CM.npc_act(body, href_list))
	usr = old_usr
	return res

/datum/npc_actor/proc/api_empty_bag_to(var/obj/item/weapon/storage/bag, var/obj/structure/table/target)
	clear_walk_error()
	if(!api_can_act() || !istype(bag) || !istype(target))
		return FALSE
	if(body.area_is_forbidden(get_turf(target)))
		return api_refuse("[target] is in a forbidden area")
	if(!body.Adjacent(target))
		return api_refuse("[target] is out of reach")
	if(!hold_module(bag))
		return FALSE
	var/mob/old_usr = usr
	usr = body
	bag.MouseDropFrom(target)
	usr = old_usr
	return TRUE

/datum/npc_actor/proc/api_surgery_step(var/obj/item/tool, var/mob/living/carbon/human/patient, var/zone_name, var/allow_awake = FALSE, var/allow_roller = FALSE, var/surgery_organ = null)
	clear_walk_error()
	if(!api_can_act() || busy || !istype(tool) || !istype(patient) || !zone_name)
		return FALSE
	if(body.area_is_forbidden(get_turf(patient)))
		return api_refuse("[patient] is in a forbidden area")
	if(!patient.Adjacent(body, MAX_ITEM_DEPTH))
		return api_refuse("[patient] is out of reach")
	if(!npc_med_on_surgery_surface(patient, allow_roller))
		return api_refuse("[patient] is not on an operating table or surgery roller")
	if(!allow_awake && !npc_med_patient_anesthetized(patient))
		return api_refuse("[patient] is conscious and not anesthetized")
	var/use_gripper = isgripper(tool)
	if(use_gripper)
		var/obj/item/weapon/gripper/G = tool
		if(!G.wrapped || G.wrapped.loc != G)
			return api_refuse("[G] is not holding an item")
	body.a_intent = I_HELP
	if(!api_set_zone(zone_name))
		return FALSE
	if(!hold_module(tool))
		return FALSE
	busy = TRUE
	busy_deadline = world.time + NPC_MED_SURGERY_STEP_WAIT
	#if UNIT_TESTS_ENABLED
	if(sync_dig)
		body.pending_surgery_organ = surgery_organ
		if(use_gripper)
			var/mob/sync_old_usr = usr
			usr = body
			body.face_atom(patient)
			body.GripperClickOn(patient, "", tool)
			usr = sync_old_usr
		else
			api_use_with(tool, patient)
		if(body && !body.gcDestroyed)
			body.pending_surgery_organ = null
		if(!gcDestroyed)
			busy = FALSE
		return TRUE
	#endif
	spawn(0)
		if(!gcDestroyed && body && !body.gcDestroyed && tool && patient && !patient.gcDestroyed)
			body.pending_surgery_organ = surgery_organ
			if(use_gripper)
				var/mob/async_old_usr = usr
				usr = body
				body.face_atom(patient)
				body.GripperClickOn(patient, "", tool)
				usr = async_old_usr
			else
				api_use_with(tool, patient)
			if(body && !body.gcDestroyed)
				body.pending_surgery_organ = null
		if(!gcDestroyed)
			busy = FALSE
	return TRUE

/datum/npc_actor/proc/api_set_dest_tagger(var/obj/item/device/destTagger/T, var/tag_name)
	clear_walk_error()
	if(!api_can_act() || !istype(T) || !istext(tag_name) || !length(tag_name))
		return FALSE
	if(!body.activated(T) && !hold_module(T))
		return FALSE
	if(!length(T.destinations))
		T.initialize()
	var/target_upper = uppertext(tag_name)
	var/found_idx = 0
	for(var/i = 1 to length(T.destinations))
		if(uppertext(T.destinations[i]) == target_upper)
			found_idx = i
			break
	if(!found_idx)
		return api_refuse("unknown tagger destination: [tag_name]")
	var/mob/old_usr = usr
	usr = body
	T.Topic(null, list("nextTag" = "[found_idx]"))
	usr = old_usr
	return (T.currTag == found_idx) ? TRUE : FALSE
