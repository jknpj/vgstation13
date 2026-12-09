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

	Action -> player input -> gate enforced (every gate also needs `api_can_act()`):

	api_step           a move key             one tile away
	api_walk_to        repeated move keys     the engine's door, flaps and space rules
	api_walk_beside    repeated move keys     stops when `Adjacent` to the target
	api_use            click, item in hand    active module, `Adjacent(MAX_ITEM_DEPTH)`
	api_use_in_hand    click the held item    the item is in a module slot
	api_dig            walk into rock         active module is a pickaxe, rock `Adjacent`
	api_use_with       select item, click     item in a slot, then `api_use` gates
	api_act            empty-hand click, or   `npc_act` gates: NPC unit, can act, `Adjacent`;
	                   the object's own verb  the default clears the active module
	api_pull           ctrl-click / pull      target `Adjacent`, `can_be_pulled`, no toggle-off
	api_release        stop pulling           -
	api_drag           ctrl-drag onto a turf  destination `Adjacent`, `Move_Pulled` rules
	api_shuttle_send   console UI send        console `Adjacent`, `allow_silicons`, `allowed`
	api_enter          walk into a machine    target `Adjacent`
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
	if(!api_can_act() || !isturf(T))
		return FALSE
	if(get_dist(body, T) != 1)
		return api_refuse("[T] is not one tile away")
	usr = body
	body.glide_size = WORLD_ICON_SIZE / step_ticks
	return body.Move(T) && get_turf(body) == T

/// Walks onto a turf or up to a machine, at any distance (local A*, then the queued
/// engine route). A dense target is approached from the tile beside it.
/datum/npc_actor/proc/api_walk_to(var/atom/target, var/allow_engine = TRUE)
	if(!api_can_act() || !target)
		return FALSE
	usr = body
	if(!allow_engine && isturf(target))
		return walk_to_turf(target, null, FALSE)
	return travel_to(target, owner ? owner:access_key : null)

/// Walks until `Adjacent` to the target, the place a player stands to use it.
/datum/npc_actor/proc/api_walk_beside(var/atom/target)
	if(!api_can_act() || !target)
		return FALSE
	usr = body
	return approach(target)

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
/// ore satchel switches its auto-loader on and off.
/datum/npc_actor/proc/api_use_in_hand(var/obj/item/I)
	if(!api_can_act() || !I)
		return FALSE
	if(!body.activated(I))
		return api_refuse("[I] is not in a module slot")
	usr = body
	I.attack_self(body)
	return TRUE


/// Digs one rock face the way a player does: walk into it with a pickaxe active. The
/// game's `Bumped` runs `attackby`, whose `do_after` sleeps for the dig, so the dig runs in
/// its own coroutine and `digging` holds the body until it ends. The job learns the outcome
/// from `api_dig_result()`. A server-side `Move` into rock does not reach `Bumped`, so the
/// handler is called the way `perform_bump` would call it (`atoms_movable.dm:442`).
/datum/npc_actor/proc/api_dig(var/turf/unsimulated/mineral/rock)
	if(!api_can_act() || digging)
		return FALSE
	if(!istype(rock))
		return api_refuse("not a rock: [rock]")
	if(!istype(body.get_active_hand(), /obj/item/weapon/pickaxe))
		return api_refuse("no drill selected")
	if(!body.Adjacent(rock))
		return api_refuse("not next to the rock")
	digging = TRUE
	dig_cancel = FALSE
	dig_result = NPC_DIG_NONE
	spawn(0)
		dig_run(rock)
		digging = FALSE
	return TRUE

/// The dig coroutine. Always releases the face claim and reports one result.
/datum/npc_actor/proc/dig_run(var/turf/unsimulated/mineral/rock)
	usr = body
	// The dig is outside the brain's think budget.
	paths_this_think = 0
	body.face_atom(rock)
	rock.Bumped(body)
	sleep(NPC_OBSTACLE_SETTLE)
	if(owner && SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.release(rock, owner)
	if(dig_cancel)
		dig_cancel = FALSE
		dig_result = NPC_DIG_NONE
		return
	var/turf/now = locate(rock.x, rock.y, rock.z)
	dig_result = (istype(now, /turf/unsimulated/mineral) && now.density) ? NPC_DIG_FAILED : NPC_DIG_DONE
	if(owner && owner:job)
		owner:job:dig_ended(rock, dig_result == NPC_DIG_DONE, now)

/// Selects a module item and clicks a target with it, then selects the previous module
/// again, like pressing the two module keys around a click. With the satchel on an adjacent
/// turf this gathers everything on it (`storage.dm:739`); on a box it empties the satchel.
/datum/npc_actor/proc/api_use_with(var/obj/item/I, var/atom/target)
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

/// Asks an object to do something, through its `npc_act` (npc_act.dm). The default is the
/// empty-hand click a client-less borg can give a machine; an object type may offer more
/// ("forward" on a conveyor switch). Returns NPC_ACT_DONE, NPC_ACT_REFUSED or NPC_ACT_BUSY;
/// a refusal puts the object's reason in `last_error`.
/datum/npc_actor/proc/api_act(var/atom/target, var/action = null, var/list/params = null)
	if(!api_can_act() || !target)
		return NPC_ACT_REFUSED
	usr = body
	var/result = target.npc_act(body, action, params)
	if(result == NPC_ACT_REFUSED)
		last_error = body.npc_act_reason
		last_error_code = body.npc_act_code
	return result

/*
	Pulling.
*/

/// Takes hold of something. Pulling what is already pulled toggles it off for a client-less
/// mob (`mob.dm:1027`), so a held thing is never pulled again.
/datum/npc_actor/proc/api_pull(var/atom/movable/AM)
	if(!api_can_act() || !AM)
		return FALSE
	if(body.pulling == AM)
		return TRUE
	if(!body.Adjacent(AM))
		return api_refuse("[AM] is out of reach")
	if(!isturf(AM.loc) || !AM.can_be_pulled(body))
		return api_refuse("[AM] cannot be pulled")
	usr = body
	body.start_pulling(AM)
	return body.pulling == AM

/// Lets go of whatever is pulled.
/datum/npc_actor/proc/api_release()
	if(!body || !body.pulling)
		return TRUE
	body.stop_pulling()
	return !body.pulling

/// Ctrl-drags a movable onto a neighbouring turf (`CtrlMouseDropFrom`, `drag_drop.dm:80`):
/// the user must be able to act and stand `Adjacent` to the destination; `Move_Pulled`
/// then applies its own checks. TRUE when the movable moved.
/datum/npc_actor/proc/api_drag(var/atom/movable/AM, var/turf/dest)
	if(!api_can_act() || !AM || !isturf(dest))
		return FALSE
	if(!body.Adjacent(dest))
		return api_refuse("the destination is out of reach")
	var/turf/before = get_turf(AM)
	usr = body
	body.Move_Pulled(dest, AM)
	body.face_atom(dest)
	return get_turf(AM) != before

/*
	Machines.
*/

/// The shuttle console's two UI actions, select then send (`shuttle_computers.dm:503-530`).
/// tgui needs a client, so the action procs are called directly with the same gates.
/// `try_move` returns nothing: the caller reads the shuttle's state for success.
/datum/npc_actor/proc/api_shuttle_send(var/obj/machinery/computer/shuttle_control/C, var/obj/docking_port/destination/port)
	if(!api_can_act() || !C || !port)
		return FALSE
	if(!body.Adjacent(C))
		return api_refuse("the shuttle console is out of reach")
	if(!C.allow_silicons)
		return api_refuse("this console refuses silicons")
	if(!C.allowed(body))
		return api_refuse("no access to the shuttle console")
	usr = body
	C.selected_port = port
	C.try_move(body)
	return TRUE

/// Walks into a machine, the way a player boards a dock: `Move` onto its turf. A server-side
/// `Move` does not always deliver the bump (as with a rock, `api_dig`), so a step that did
/// not board calls the machine's `Bumped` the way the engine would.
/datum/npc_actor/proc/api_enter(var/atom/A)
	if(!api_can_act() || !A)
		return FALSE
	if(body.loc == A)
		return TRUE
	if(!body.Adjacent(A))
		return api_refuse("[A] is out of reach")
	var/turf/spot = get_turf(A)
	if(spot)
		usr = body
		body.Move(spot)
		if(body.loc != A)
			A.Bumped(body)
	return body.loc == A
