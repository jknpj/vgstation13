/*
	NPC action API.

	One layer of actions that mirror what a player's input does to a borg, each enforcing
	the gate the game applies to that input. A job never touches the body, a module item
	or a machine directly: it calls an `api_*` proc here and reads the result.

	Why `usr` is set: a client-driven click or step runs with `usr` = the player's mob, and
	game code reads it (`airlock.dm:378` skips the shock for a silicon `usr`;
	`ore_box.dm:27` hides the storage UI from `usr`). The subsystem has no `usr`, so each
	action that reaches game code sets `usr = body` for its own call chain. That is the
	value a real input would have; no game rule is bypassed.

	Walking (`api_walk_to`, `api_walk_beside`, `api_step`) sits on the door-bump, flaps and
	space-aware engine in npc_actor.dm and npc_path.dm. Gear (`activate_module`,
	`select_module`) is in npc_actor.dm: it is the HUD-less equivalent of the module hotkeys.

	Action -> the player input it mirrors -> the proc it calls -> the gate it enforces. Every
	action first needs `api_can_act()` (`cyborg.dm:18`). A modified input goes to the proc that
	input reaches in click.dm and drag_drop.dm; none of those procs needs a client, so they are
	called directly. Only a client-gated path goes through `npc_act` (npc_act.dm).

	api_step           move key               `Move`                    one tile away
	api_walk_to        move keys              engine walk               door, flaps and space rules
	api_walk_beside    move keys              engine walk               stops `Adjacent`
	api_use            click, item in hand    preattack/attackby/after  active module, `Adjacent(MAX_ITEM_DEPTH)`
	api_use_in_hand    click the held item    `attack_self`             item in a module slot
	api_use_with       module key, click      `api_use`                 item in a slot, then `api_use`'s
	api_dig            walk into rock         `Bumped` -> `attackby`    pickaxe active, rock `Adjacent`
	api_click_empty    empty-hand click       `attack_robot`            target `Adjacent`, hand emptied
	api_pull           ctrl-click             `CtrlClick`               `Adjacent`; never toggles off
	api_release        stop pulling           `stop_pulling`            -
	api_drag           ctrl-drag onto a turf  `CtrlMouseDropFrom`       destination `Adjacent`
	api_flip_switch    empty-hand click on a  `npc_act` (switch)        `npc_act_gate`, hand empty
	                   conveyor switch
	api_send_shuttle   console "send" (tgui)  `npc_act` (console)       `npc_act_gate`, silicons, access
	api_release_stacker stacker release link  `npc_act` (stacker)       `npc_act_gate`, link, typepath
	api_dispatch_mulebot mulebot control/go   `npc_act` (mulebot)       `npc_act_gate`, panel, power, wires
	api_load_mulebot   mousedrop crate->mule  `MouseDropTo`             `Adjacent`, unlocked/empty mulebot
	api_enter          walk into a machine    `Move`, then `Bumped`     target `Adjacent`
*/

/// The gate every player input passes first: conscious, hands free of stuns and restraints
/// (`incapacitated()`), no lockdown (`cyborg.dm:18`), and the actor's own guards.
/datum/npc_actor/proc/api_can_act()
	if(!usable())
		return FALSE
	if(body.incapacitated() || body.lockdown)
		last_error = "the unit is stunned, restrained or locked down"
		last_error_code = NPC_FAIL_GATE
		return FALSE
	return TRUE

/// Fails an action on one of its own gates, with the structured code tests read.
/datum/npc_actor/proc/api_refuse(var/message)
	last_error = message
	last_error_code = NPC_FAIL_GATE
	return FALSE

/*
	Movement.
*/

/// One step onto a neighbouring tile: the move key. A bump into a door or rock runs the
/// engine's own bump handler.
/datum/npc_actor/proc/api_step(var/turf/T)
	clear_walk_error()
	if(!api_can_act() || !isturf(T))
		return FALSE
	if(get_dist(body, T) != 1)
		return api_refuse("[T] is not one tile away")
	if(body.pulling && get_turf(body.pulling) == T)
		return api_refuse("cannot step onto its own towed [body.pulling]")
	var/sdir = get_dir(body, T)
	if((sdir & (sdir - 1)) && !npc_corner_open(get_step(body, sdir & (NORTH|SOUTH))) && !npc_corner_open(get_step(body, sdir & (EAST|WEST))))
		return api_refuse("a diagonal step past two blocked corners")
	usr = body
	body.set_glide_size(DELAY2GLIDESIZE(NPC_WALK_DS_PER_TILE))
	return body.Move(T) && get_turf(body) == T

/// Walks onto a turf or up to a machine, at any distance (local A*, then the queued
/// engine route). A dense target is approached from the tile beside it.
/datum/npc_actor/proc/api_walk_to(var/atom/target, var/allow_engine = TRUE, var/mobs_block = TRUE, var/purpose = NPC_ROUTE_WALK)
	clear_walk_error()
	if(!api_can_act() || !target)
		return FALSE
	usr = body
	if(!allow_engine && isturf(target))
		return walk_to_turf(target, null, FALSE, mobs_block, TRUE, purpose)
	return travel_to(target, owner ? owner:access_key : null, purpose)

/// Walks until `Adjacent` to the target, the place a player stands to use it.
/datum/npc_actor/proc/api_walk_beside(var/atom/target, var/purpose = NPC_ROUTE_WALK)
	clear_walk_error()
	if(!api_can_act() || !target)
		return FALSE
	usr = body
	return approach(target, null, purpose)

/*
	Using items.
*/

/// Uses the active module item on a target, the tail of `ClickOn` (`cyborg.dm:82-96`):
/// preattack, then attackby, then afterattack.
/datum/npc_actor/proc/api_use(var/atom/target)
	if(!api_can_act() || !target)
		return FALSE
	var/obj/item/I = body.get_active_hand()
	if(!I)
		return api_refuse("no active module to use on [target]")
	if(!target.Adjacent(body, MAX_ITEM_DEPTH))
		return api_refuse("[target] is out of reach")
	usr = body
	body.face_atom(target)
	if(I.preattack(target, body, TRUE))
		return TRUE
	if(target.attackby(I, body, null))
		return TRUE
	if(I && target)
		I.afterattack(target, body, TRUE, null)
	return TRUE

/// Clicks a module item that is in a slot (`cyborg.dm:63`): `attack_self`, which for the
/// ore satchel switches its auto-loader on and off, and for storage bags dumps contents.
/datum/npc_actor/proc/api_use_in_hand(var/obj/item/I)
	if(!api_can_act() || !I)
		return FALSE
	if(!body.activated(I))
		return api_refuse("[I] is not in a module slot")
	var/obj/item/previous = body.module_active
	body.module_active = I
	usr = body
	I.attack_self(body)
	if(!previous || body.activated(previous))
		body.module_active = previous
	return TRUE


/// Digs one rock face the way a player does: walk into it with a pickaxe active. The
/// game's `Bumped` runs `attackby`, whose `do_after` sleeps for the dig, so the dig runs in
/// its own coroutine and `digging` holds the body until it ends. The job learns the outcome
/// from `api_dig_result()`. A server-side `Move` into rock does not reach `Bumped`, so the
/// handler is called the way `perform_bump` would call it (`atoms_movable.dm:442`).
/datum/npc_actor/proc/api_dig(var/turf/unsimulated/mineral/rock, var/travel = FALSE)
	clear_walk_error()
	if(!api_can_act() || digging)
		return FALSE
	if(!istype(rock))
		return api_refuse("not a rock: [rock]")
	if(!body.Adjacent(rock))
		return api_refuse("not next to the rock")
	// The drill is held first, the module key before the click (I6): without it there is no dig.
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

/// The dig coroutine. Always releases the face claim and reports one result.
/datum/npc_actor/proc/dig_run(var/turf/unsimulated/mineral/rock, var/travel = FALSE)
	if(gcDestroyed || !body || body.gcDestroyed || !rock)
		return
	var/datum/npc_borg_brain/dig_owner = owner
	usr = body
	// The dig is outside the brain's think budget.
	paths_this_think = 0
	body.face_atom(rock)
	rock.Bumped(body)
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
		// An opened rock can join walkable areas: the ones it touches are stale, the rest are not.
		if(SSnpc_units && SSnpc_units.dispatcher)
			SSnpc_units.dispatcher.map_changed(rock)
		forget_plans()
	log_game("[NPC_TRACE_PREFIX] dig: unit=[body.name] purpose=[travel ? route_purpose : NPC_ROUTE_WORK] at=([rock.x],[rock.y],[rock.z]) result=[dig_result]")
	if(owner && owner.job)
		owner.job.dig_ended(rock, dig_result == NPC_DIG_DONE, now, travel)

/// Selects a module item and clicks a target with it, then selects the previous module
/// again, like pressing the two module keys around a click. With the satchel on an adjacent
/// turf this gathers everything on it (`storage.dm:739`); on a box it empties the satchel.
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

/// The empty-hand click on something a client-less borg can already reach through the game's
/// own `attack_robot` (a door's `attack_ai` forwards to `attack_hand`, `door.dm:189`). The
/// hand is emptied first: an active module sends the click to `attackby` (`cyborg.dm:87`).
/datum/npc_actor/proc/api_click_empty(var/atom/target)
	if(!api_can_act() || !target)
		return FALSE
	if(!body.Adjacent(target))
		return api_refuse("[target] is out of reach")
	usr = body
	body.module_active = null
	body.face_atom(target)
	target.attack_robot(body)
	return TRUE

/// One click of a conveyor switch through its `npc_act` (npc_act.dm), hand emptied first like
/// `api_click_empty`. Returns NPC_ACT_DONE or NPC_ACT_REFUSED; a refusal puts the reason in
/// `last_error` and its code in `last_error_code`.
/datum/npc_actor/proc/api_flip_switch(var/obj/machinery/conveyor_switch/S)
	if(!api_can_act() || !S)
		return NPC_ACT_REFUSED
	usr = body
	body.module_active = null
	return act_result(S.npc_act(body))

/// The console's "send" through its `npc_act` (npc_act.dm), hand emptied first. Same results.
/datum/npc_actor/proc/api_send_shuttle(var/obj/machinery/computer/shuttle_control/C, var/obj/docking_port/destination/port)
	if(!api_can_act() || !C)
		return NPC_ACT_REFUSED
	usr = body
	body.module_active = null
	return act_result(C.npc_act(body, port))

/// Toggles an ore processing console's smelter power through its `npc_act` (npc_act.dm), hand emptied first.
/datum/npc_actor/proc/api_toggle_smelter(var/obj/machinery/computer/smelting/C)
	if(!api_can_act() || !C)
		return NPC_ACT_REFUSED
	usr = body
	body.module_active = null
	return act_result(C.npc_act(body))

/// Releases a material stack type from a stacking machine console through its `npc_act` (npc_act.dm).
/datum/npc_actor/proc/api_release_stacker(var/obj/machinery/computer/stacking_unit/C, var/typepath)
	if(!api_can_act() || !C)
		return NPC_ACT_REFUSED
	usr = body
	body.module_active = null
	return act_result(C.npc_act(body, typepath))

/// Controls a MULEbot (power on, set destination + start, or unload) through its `npc_act` (npc_act.dm).
/datum/npc_actor/proc/api_dispatch_mulebot(var/obj/machinery/bot/mulebot/M, var/action = NPC_MULE_ACT_DISPATCH, var/dest_location = null)
	if(!api_can_act() || !M)
		return NPC_ACT_REFUSED
	usr = body
	body.module_active = null
	return act_result(M.npc_act(body, action, dest_location))

/// Loads a crate or movable onto a MULEbot via `MouseDropTo` (`mulebot.dm:542-570`).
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
	usr = body
	M.MouseDropTo(C, body)
	return (M.return_load() == C) ? TRUE : FALSE

/datum/npc_actor/proc/act_result(var/result)
	if(result == NPC_ACT_REFUSED)
		last_error = body.npc_act_reason
		last_error_code = body.npc_act_code
	return result

/*
	Pulling.
*/

/// Takes hold of something with the ctrl-click (`CtrlClick`, `click.dm:317`): `Adjacent`, then
/// `start_pulling`. Pulling what is already pulled toggles it off for a client-less mob
/// (`mob.dm:1027`), so a held thing is never pulled again.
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
	usr = body
	AM.CtrlClick(body)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.forget_component_at(get_turf(body))
	return body.pulling == AM

/// Lets go of whatever is pulled.
/datum/npc_actor/proc/api_release()
	if(!body || !body.pulling)
		return TRUE
	// A box that moves changes what the walkable area is: what was remembered of it is stale.
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.forget_component_at(get_turf(body))
	body.stop_pulling()
	return !body.pulling

/// Ctrl-drags a movable onto a neighbouring turf: the proc the drag reaches
/// (`CtrlMouseDropFrom`, `drag_drop.dm:54-83`), dropped on the middle of the tile. It needs
/// the user able to act and `Adjacent` to the destination, then `Move_Pulled` applies its own
/// checks. TRUE when the movable moved.
/datum/npc_actor/proc/api_drag(var/atom/movable/AM, var/turf/dest)
	clear_walk_error()
	if(!api_can_act() || !AM || !isturf(dest))
		return FALSE
	if(!body.Adjacent(dest))
		return api_refuse("the destination is out of reach")
	var/turf/before = get_turf(AM)
	usr = body
	AM.CtrlMouseDropFrom(dest, null, null, null, null, NPC_CTRL_DROP_PARAMS)
	return get_turf(AM) != before

/*
	Docks.
*/

/// Walks into a machine, the way a player boards a dock: `Move` onto its turf. A server-side
/// `Move` does not always deliver the bump (as with a rock, `api_dig`), so a step that did
/// not board calls the machine's `Bumped` the way the engine would.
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
		usr = body
		body.set_glide_size(DELAY2GLIDESIZE(NPC_WALK_DS_PER_TILE))
		body.Move(spot)
		if(body.loc != A)
			A.Bumped(body)
	return body.loc == A
