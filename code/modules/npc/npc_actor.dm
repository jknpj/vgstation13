/*
	NPC actor: the body API for a borg.

	This layer only moves the chassis and uses its modules the way a player would. It
	decides nothing; the brain above it does.

	Client-less rules this file exists to respect:

	- `robot/activate_module()` and `uneq_active()` write the HUD (`inv1`, `hud_used`),
	  which cannot exist without a client. `activate_module()` is reimplemented here
	  without the screen bookkeeping.
	- `robot/ClickOn()` dereferences `client.buildmode`. Item use here calls the same
	  preattack/attackby/afterattack chain with an explicit user instead.
	- Mining is the game's own `Bumped()` path: walking into rock with a drill active runs
	  `attackby()` and its `do_after`, which is client-safe.
*/

/datum/npc_actor
	/// The chassis this actor drives.
	var/mob/living/silicon/robot/npc_unit/body
	/// The brain that owns this actor.
	var/owner // /datum/npc_borg_brain (declared later; kept untyped to allow the cycle)
	/// Current path, from the next tile to the destination.
	var/list/path = list()
	/// Why the last command failed.
	var/last_error = "-"
	/// Structured code for the last failure (never parse the message text).
	var/last_error_code = null
	/// Ticks per tile. Two glides like someone walking; one looks like sliding.
	var/step_ticks = NPC_STEP_TICKS
	/// Path searches used in the current think.
	var/paths_this_think = 0
	/// Wall time of the last path search, in milliseconds (trace field `pms`).
	var/last_path_ms = 0
	/// Wall time spent walking in the current think, in milliseconds (trace field `wait`).
	var/last_walk_ms = 0
	/// Engine-route exclusion remembered across thinks (the gate allows one search per window).
	var/turf/path_exclude_turf = null
	/// Goal the exclusion belongs to.
	var/turf/path_exclude_goal = null
	/// Exclusion attempts spent on the current goal.
	var/path_exclude_tries = 0
	/// TRUE while following `path` across subsystem fires.
	var/walking = FALSE
	/// TRUE while a spawned dig owns the body.
	var/digging = FALSE
	/// A path request refused for budget in an earlier think; it is served first next time.
	var/starved_goal = null
	/// TRUE while the brain is inside its subsystem tick (plan-only movement).
	var/in_tick = FALSE
	/// REALTIMEOFDAY deadline for the incremental walk.
	var/walk_deadline = 0
	/// Fires spent waiting for a dense obstacle (a mob, a door) to clear.
	var/obstacle_wait = 0
	/// Set by the brain when a retreat must abort the spawned dig.
	var/dig_cancel = FALSE
	/// The turf of the live retreat path, so the brain steps instead of re-planning.
	var/turf/retreat_goal
	/// Goal of the current path, for re-planning around a failed step.
	var/turf/path_goal
	/// The next step that failed and how many consecutive fires it has failed.
	var/turf/failed_step
	var/failed_step_tries = 0
	/// Re-plans spent on the current path after blocked steps.
	var/step_repaths = 0
	/// A goal abandoned after repeated blocked steps, with the retry window.
	var/turf/abandoned_goal
	var/abandoned_until = 0
	/// An engine-queue goal that exhausted its retries, with the retry window.
	var/turf/queue_giveup_goal
	var/queue_giveup_until = 0
	#if UNIT_TESTS_ENABLED
	/// Test seam: treat every queued engine result as rejected by the body's crossing.
	var/force_path_reject = FALSE
	#endif

/datum/npc_actor/New(var/mob/living/silicon/robot/npc_unit/new_body)
	if(new_body)
		body = new_body
	..()

/datum/npc_actor/Destroy()
	body = null
	owner = null
	path = null
	return ..()

/datum/npc_actor/proc/fail(var/message, var/code = null)
	last_error = message
	last_error_code = code
	if(owner)
		owner:actor_failed(src, message)
	return FALSE

/datum/npc_actor/proc/usable()
	if(!body || body.gcDestroyed)
		return fail("body no longer exists")
	// A halted brain owns nothing: no log, no movement, no item use.
	if(owner && owner:halted)
		last_error = "brain halted"
		return FALSE
	if(body.client)
		return fail("a client took the chassis over")
	if(body.emagged)
		return fail("chassis emagged")
	if(body.stat != CONSCIOUS)
		return fail("body is not conscious (stat [body.stat])")
	if(!isturf(body.loc))
		return fail("body is not on a turf ([body.loc])")
	return TRUE

/// Per-think budget. Local A* is paid by us, but one search per think keeps a crowd from
/// doing a hundred searches at once. A goal refused for budget is remembered and served
/// first on the next think, so a second route requested every think is delayed, never
/// starved: at most NPC_PATHS_PER_THINK + 1 searches in any one think.
/datum/npc_actor/proc/path_allowed(var/goal)
	if(paths_this_think >= NPC_PATHS_PER_THINK && (!goal || goal != starved_goal))
		starved_goal = goal
		return FALSE
	if(goal && goal == starved_goal)
		starved_goal = null
	paths_this_think++
	return TRUE

/*
	Movement.
*/

/// Walks until ADJACENT to the target (what a player does before acting on it).
/datum/npc_actor/proc/step_off_door()
	// A door on the source tile makes some path searches (the engine's border check) and
	// BYOND's step_to() refuse to leave. Step onto a free neighbour first, like a player.
	var/turf/here = get_turf(body)
	if(!npc_turf_has_door(here))
		return FALSE
	for(var/dir in cardinal)
		var/turf/N = get_step(here, dir)
		if(!N || npc_turf_has_door(N) || !npc_turf_walkable(N))
			continue
		if(body.Move(N) && get_turf(body) == N)
			return TRUE
	return FALSE

/datum/npc_actor/proc/approach(var/atom/target, var/timeout = null)
	if(!usable() || !target)
		return FALSE
	if(npc_in_reach(body, target))
		return TRUE
	// Long approaches are not local A* work: the 250-node cap cannot cross a station, and
	// the engine path is queued by the subsystem. Short hops stay on the local A*.
	if(get_dist(body, target) > NPC_LONG_PATH_DISTANCE)
		var/key = owner ? owner:access_key : null
		return travel_to(target, key)
	var/turf/goal = npc_nearest_standable(get_turf(target), body) || get_turf(target)
	if(!path_allowed(goal))
		return fail("path budget spent for this think")
	var/start = REALTIMEOFDAY
	var/list/new_path = npc_find_path(body, goal, NPC_PATH_NODE_LIMIT, null, TRUE)
	last_path_ms = (REALTIMEOFDAY - start) * NPC_TICK_TO_MS
	if(length(new_path) && target.density && length(new_path) > 1 && goal == get_turf(target))
		new_path.Cut(length(new_path), length(new_path) + 1) // stop beside a dense thing
	if(!length(new_path))
		if(owner && owner:memory)
			owner:memory:note_unreachable(target)
		return fail("no path to [target] at ([target.x],[target.y],[target.z])", NPC_FAIL_NO_ROUTE)
	path = new_path
	if(in_tick)
		return begin_path(new_path)
	return walk_path(timeout)

/// Walks until standing exactly on the given turf.
/datum/npc_actor/proc/walk_to_turf(var/turf/T, var/timeout = null, var/allow_engine = TRUE)
	if(!usable() || !isturf(T))
		return fail("walk_to_turf got a non-turf target: [T]")
	step_off_door()
	if(goal_abandoned(T))
		return fail("goal ([T.x],[T.y],[T.z]) was abandoned after repeated failures", NPC_FAIL_NO_ROUTE)
	if(get_turf(body) == T)
		return TRUE
	if(!path_allowed(T))
		return fail("path budget spent for this think")

	var/start = REALTIMEOFDAY
	var/list/new_path = npc_find_path(body, T, NPC_PATH_NODE_LIMIT, null, TRUE)
	last_path_ms = (REALTIMEOFDAY - start) * NPC_TICK_TO_MS

	if(!length(new_path))
		// A goal that is itself dense cannot be entered: walk beside it.
		if(!npc_turf_walkable(T))
			var/turf/beside = npc_standable_near(T)
			if(beside && beside != T)
				new_path = npc_find_path(body, beside)
		if(!length(new_path))
			// Local A* failed: try the queued engine path before declaring it unreachable.
			// A near-straight-line target can still be a long route around a hull.
			if(allow_engine && owner && owner:access_key)
				return travel_to(T, owner:access_key)
			if(owner && owner:memory)
				owner:memory:note_unreachable(T)
			return fail("no path to turf ([T.x],[T.y],[T.z])", NPC_FAIL_NO_ROUTE)
	path = new_path
	if(in_tick)
		return begin_path(new_path)
	return walk_path(timeout)

/// Follows the engine pathfinder for one long route (deploy). The route is returned by
/// `npc_get_long_path`, which owns the global gate.
/datum/npc_actor/proc/walk_long_path(var/list/new_path, var/timeout = null)
	if(!length(new_path))
		return fail("no long path")
	path = new_path
	if(in_tick)
		return begin_path(new_path)
	return walk_path(timeout)

/// Walks to an atom, using the engine pathfinder when it is far away and the local A*
/// otherwise. `access_key` is the unit's synthetic ID, used only as a pathfinding key.
/datum/npc_actor/proc/travel_to(var/atom/target, var/obj/item/weapon/card/id/access_key)
	if(!usable() || !target)
		return FALSE
	step_off_door()
	var/turf/T = get_turf(target)
	if(!T)
		return fail("target has no turf: [target]")
	// A machine (the dock is one) makes its own turf unpathable: route to the tile beside it.
	if(target.density || T.density)
		T = npc_standable_near(T) || T
	if(goal_abandoned(T))
		return fail("goal ([T.x],[T.y],[T.z]) was abandoned after repeated failures", NPC_FAIL_NO_ROUTE)
	if(get_turf(body) == T)
		return TRUE
	if(in_tick)
		// Local first, always: a straight long route is still within the local budget, and
		// the local search starts correctly on a door tile, unlike the engine border check.
		walk_to_turf(T, null, FALSE)
		if(walking)
			return FALSE
		if(goal_abandoned(T) || path_queue_given_up(T))
			return fail("no route to ([T.x],[T.y],[T.z]) after repeated failures", NPC_FAIL_NO_ROUTE)
		if(!SSnpc_units.queue_path(src, T, access_key))
			return fail("no engine path key for ([T.x],[T.y],[T.z])", NPC_FAIL_NO_ROUTE)
		last_error = "engine path queued"
		return FALSE
	// Outside a tick: local try, then the blocking engine search.
	if(walk_to_turf(T, null, FALSE))
		return TRUE
	if(access_key)
		// The engine search ignores Cross() rules (plastic flaps, windows), so validate the
		// route with the body's own crossing.
		if(path_exclude_goal != T)
			path_exclude_goal = T
			path_exclude_turf = null
			path_exclude_tries = 0
		var/engine_path = npc_get_long_path(body, T, access_key, path_exclude_turf)
		if(!islist(engine_path))
			last_error = "no engine route to ([T.x],[T.y],[T.z])"
			last_error_code = NPC_FAIL_NO_ROUTE
			return FALSE
		if(length(engine_path))
			var/turf/blocked = npc_path_blocked_turf(body, engine_path)
			if(!blocked)
				path_exclude_turf = null
				path_exclude_tries = 0
				last_path_ms = 0
				return walk_long_path(engine_path)
			path_exclude_tries++
			if(path_exclude_turf == blocked || path_exclude_tries > NPC_PATH_EXCLUDES)
				// No crossable engine route: the local A* below honours Cross() and may detour.
				path_exclude_turf = null
				path_exclude_tries = 0
			else
				path_exclude_turf = blocked
				last_error = "engine route crosses [blocked]; re-searching"
				return FALSE
		else
			path_exclude_turf = null
			path_exclude_tries = 0
	return walk_to_turf(T, null, FALSE)

/// One tile per tick. Deterministic and cheap. Re-checks `usable()` every step, so a
/// client taking the chassis over, an emag or a despawn stops the walk at the next tick.
/datum/npc_actor/proc/begin_path(var/list/new_path)
	path = new_path
	walking = TRUE
	walk_deadline = REALTIMEOFDAY + NPC_WALK_TIMEOUT
	path_goal = length(new_path) ? new_path[length(new_path)] : null
	failed_step = null
	failed_step_tries = 0
	step_repaths = 0
	last_error = "-"
	last_error_code = null
	return FALSE // still walking; the caller acts again when it arrives

/// TRUE when a goal was given up after repeated failures and is still in its retry window.
/datum/npc_actor/proc/goal_abandoned(var/turf/goal)
	if(!goal)
		return FALSE
	if(abandoned_goal == goal && world.time < abandoned_until)
		return TRUE
	if(queue_giveup_goal == goal && world.time < queue_giveup_until)
		return TRUE
	return FALSE

/// Gives up on a goal for a named window and remembers it as a dead end.
/datum/npc_actor/proc/abandon_goal(var/turf/goal, var/reason = null)
	if(goal)
		abandoned_goal = goal
		abandoned_until = world.time + NPC_GOAL_ABANDON_TIME
		last_error = reason ? reason : "goal ([goal.x],[goal.y],[goal.z]) abandoned after repeated blocked steps"
		last_error_code = NPC_FAIL_NO_ROUTE
		if(owner && owner:memory)
			owner:memory:note_unreachable(goal)
	stop_walk()

/// TRUE when the engine queue gave up on this goal and the retry window has not passed.
/datum/npc_actor/proc/path_queue_given_up(var/turf/goal)
	if(!goal || queue_giveup_goal != goal)
		return FALSE
	return world.time < queue_giveup_until

/// Called by the subsystem when an engine route exhausted its retry cap.
/datum/npc_actor/proc/path_queue_failed(var/turf/goal)
	queue_giveup_goal = goal
	queue_giveup_until = world.time + NPC_PATH_QUEUE_BACKOFF
	last_error = "engine route to ([goal.x],[goal.y],[goal.z]) abandoned"
	last_error_code = NPC_FAIL_NO_ROUTE

/datum/npc_actor/proc/stop_walk()
	path = list()
	walking = FALSE

/// Advances an incremental walk by up to `steps` tiles, without sleeping. Called by the
/// subsystem once per fire; the job runs only when the walk is finished.
/datum/npc_actor/proc/step_path(var/steps = NPC_STEPS_PER_TICK)
	if(!walking)
		return TRUE
	if(!usable())
		stop_walk()
		return FALSE
	if(REALTIMEOFDAY > walk_deadline)
		var/remaining = length(path)
		stop_walk()
		return fail("walk timed out: [remaining] tiles still to go")
	var/moved = 0
	while(length(path) && moved < steps)
		if(!usable())
			stop_walk()
			return FALSE
		var/turf/next_turf = path[1]
		if(istype(next_turf, /turf/space))
			stop_walk()
			return fail("refusing to step into space")
		if(get_turf(body) == next_turf)
			path.Cut(1, 2)
			continue
		body.glide_size = WORLD_ICON_SIZE / step_ticks
		// Clear a blocking atom BEFORE stepping: a failed step can delay the next Move, so the
		// bump would be swallowed. A clearing obstacle waits one fire (no sleep in the tick).
		var/atom/blocker = npc_blocking_atom(next_turf, body)
		if(blocker)
			var/cleared = clear_obstacle(next_turf)
			if(cleared == NPC_OBSTACLE_WAIT)
				obstacle_wait++
				if(obstacle_wait > NPC_OBSTACLE_WAIT_LIMIT)
					obstacle_wait = 0
					stop_walk()
					return fail("an obstacle did not clear at ([next_turf.x],[next_turf.y],[next_turf.z])")
				break
			if(!cleared)
				step_failed(next_turf)
				return FALSE
			if(get_turf(body) == next_turf)
				obstacle_wait = 0
				path.Cut(1, 2)
				moved++
				continue
		// `Move`, not `step_to`: step_to() refuses to move a mob whose *source* tile is
		// dense (a door or a rock that appeared under it), which is exactly the frozen
		// case. Move() is the player's step and still performs the engine bump. A client's
		// step runs with `usr` = the mob, and game code reads it (an electrified airlock
		// shocks a bump only when `usr` is not a silicon, `airlock.dm:378`).
		usr = body
		if(!body.Move(next_turf) || get_turf(body) != next_turf)
			step_failed(next_turf)
			return FALSE // wait a fire, re-path, or abandon; never spin on one tile
		obstacle_wait = 0
		failed_step = null
		failed_step_tries = 0
		path.Cut(1, 2)
		moved++
	if(!length(path))
		walking = FALSE
		return TRUE
	return FALSE

/// Handles a step that did not land: retry a named number of fires, then re-path with the
/// tile excluded, then abandon the goal. No sleeping and no endless retry of one tile.
/datum/npc_actor/proc/step_failed(var/turf/blocked_turf)
	if(!blocked_turf)
		return FALSE
	if(blocked_turf == failed_step)
		failed_step_tries++
	else
		failed_step = blocked_turf
		failed_step_tries = 1
	if(failed_step_tries < NPC_STEP_RETRY_EXCLUDE)
		return FALSE
	failed_step = null
	failed_step_tries = 0
	step_repaths++
	if(step_repaths <= NPC_STEP_REPATH_LIMIT)
		var/list/fresh = npc_find_path(body, path_goal, NPC_PATH_NODE_LIMIT, null, TRUE, blocked_turf)
		if(length(fresh))
			path = fresh
			return FALSE
	abandon_goal(path_goal, "step blocked at ([blocked_turf.x],[blocked_turf.y],[blocked_turf.z]) by [npc_blocking_atom(blocked_turf, body)]; goal abandoned")
	return FALSE

/// Drives the same incremental walk to completion outside a subsystem tick. Used by the
/// deploy path and by tests; the production brain never calls this (it steps per fire).
/datum/npc_actor/proc/walk_path(var/timeout = null)
	if(!timeout)
		timeout = NPC_WALK_TIMEOUT
	if(!walking)
		begin_path(path)
	var/deadline = REALTIMEOFDAY + timeout
	var/walk_start = REALTIMEOFDAY
	while(walking)
		if(REALTIMEOFDAY > deadline)
			var/remaining = length(path)
			stop_walk()
			last_walk_ms += (REALTIMEOFDAY - walk_start) * NPC_TICK_TO_MS
			return fail("walk timed out: [remaining] tiles still to go")
		step_path(NPC_STEPS_PER_TICK)
		if(walking)
			sleep(step_ticks)
	last_walk_ms += (REALTIMEOFDAY - walk_start) * NPC_TICK_TO_MS
	return last_error == "-"

/// A door or mob the unit just bumped and could not pass. Never sleeps: a clearing
/// obstacle returns NPC_OBSTACLE_WAIT so the next fire retries.
///
/// A borg's player path for an airlock is walking into it (`door.dm:115` -> `bump_open` ->
/// `allowed` -> `open()`); `step_to` does not run that bump, so `Move` is used adjacent.
/// Other doors toggle on the adjacent click (`door.dm:196`).
/datum/npc_actor/proc/clear_obstacle(var/turf/T)
	var/atom/blocker = npc_dense_atom(T)
	if(!blocker)
		return FALSE
	if(ismob(blocker))
		return NPC_OBSTACLE_WAIT
	if(!istype(blocker, /obj/machinery/door))
		return FALSE

	var/obj/machinery/door/D = blocker
	if(D.operating)
		return TRUE // opening or closing: the caller waits, it does not fail
	if(!D.density)
		return TRUE

	if(istype(D, /obj/machinery/door/airlock))
		// The real player path for a borg: Move into the airlock, which performs the bump
		// (`door.dm:115 Bumped -> bump_open -> allowed(user) -> open()`).
		usr = body
		body.Move(T)
		if(D.density && !D.operating)
			D.Bumped(body) // adjacent bump: the handler the engine calls when a step is blocked
		return !D.density || D.operating
	D.attack_hand(body)
	return NPC_OBSTACLE_WAIT

/// The first atom on a turf that refuses this body: a dense atom, or a non-dense atom whose
/// own Cross() returns 0 (plastic flaps, windows, shields). Used in walk error messages.
/proc/npc_blocking_atom(var/turf/T, var/atom/movable/mover)
	if(!T)
		return null
	for(var/atom/A in T)
		if(ismob(A))
			continue
		if(A.density)
			return A
		if(!A.Cross(mover, T))
			return A
	return null

/// The first dense mover on a turf, for error messages.
/proc/npc_dense_atom(var/turf/T)
	if(!T)
		return null
	if(T.density)
		return T
	for(var/atom/A in T)
		if(A.density)
			return A
	return null

/*
	Modules. Same state transitions the game's activate_module() performs, minus the HUD.
*/

/// The first module item of the given type, active or not.
/datum/npc_actor/proc/module_item(var/typepath)
	if(!body || !body.module || !body.module.modules)
		return null
	for(var/obj/item/I in body.module.modules)
		if(istype(I, typepath))
			return I
	return null

/// Puts a module item in a slot and makes it the active one.
/datum/npc_actor/proc/activate_module(var/obj/item/I)
	if(!body || !I || !body.module)
		return fail("no module to activate [I]")
	if(body.activated(I))
		return TRUE
	if(!(locate(I) in body.module.modules))
		return fail("[I] is not part of this module")

	I.equipped(body)
	I.mouse_opacity = initial(I.mouse_opacity)
	if(!body.module_state_1)
		body.module_state_1 = I
	else if(!body.module_state_2)
		body.module_state_2 = I
	else if(!body.module_state_3)
		body.module_state_3 = I
	else
		return fail("all module slots are in use")
	I.forceMove(body)
	body.updateicon()
	return TRUE

/// Makes an already-activated module the active hand.
/datum/npc_actor/proc/select_module(var/obj/item/I)
	if(!body || !I || !body.activated(I))
		return fail("cannot select [I]")
	body.module_active = I
	return TRUE

/// TRUE when the module item is activated (in a slot).
/datum/npc_actor/proc/module_active(var/obj/item/I)
	return body && I && body.activated(I)

/*
	Actions. Each mirrors the tail of the game's click path with an explicit user.
*/

/// Uses the active module item on a target: preattack -> attackby -> afterattack.
/datum/npc_actor/proc/use_module_on(var/atom/target)
	if(!usable() || !target)
		return FALSE
	if(!npc_in_reach(body, target) && !approach(target))
		return FALSE
	if(!npc_in_reach(body, target))
		return fail("stopped [get_dist(body, target)] tiles away from [target]")

	var/obj/item/I = body.module_active
	if(!I)
		return fail("no active module to use on [target]")

	if(I.preattack(target, body, TRUE))
		return TRUE
	if(target.attackby(I, body, null))
		return TRUE
	if(I && target)
		I.afterattack(target, body, TRUE, null)
	return TRUE

/*
	Mining. The game already handles a borg bumping rock: `/turf/unsimulated/mineral/
	Bumped()` calls `attackby(R.module_active, R)` when the active module is a pickaxe,
	and `attackby()` runs its own `do_after` (client-safe).
*/

/// Spawns the blocking dig so the subsystem tick is not held by do_after. The guard stops
/// a second dig while one runs; bump_mine re-checks usable() after every block.
/datum/npc_actor/proc/start_dig(var/turf/rock)
	if(digging)
		return FALSE
	digging = TRUE
	spawn(0)
		bump_mine(rock)
		// Release the face when the dig ends, success or abort: a claim is per dig, not
		// per unit for the round. `rock` may already have been replaced by floor.
		if(owner && SSnpc_units && SSnpc_units.dispatcher)
			SSnpc_units.dispatcher.release(rock, owner)
		digging = FALSE
	return TRUE

/datum/npc_actor/proc/bump_mine(var/turf/rock)
	if(!usable() || !rock)
		return FALSE
	// The dig runs in its own spawned proc, outside the brain's think budget.
	paths_this_think = 0
	if(!istype(rock, /turf/unsimulated/mineral))
		return fail("not a rock: [rock]")
	if(!istype(body.module_active, /obj/item/weapon/pickaxe))
		return fail("no drill selected")
	if(!npc_in_reach(body, rock))
		if(!approach(rock))
			return FALSE
	if(!npc_in_reach(body, rock))
		return fail("not next to the rock")

	var/turf/before = get_turf(body)
	body.glide_size = WORLD_ICON_SIZE / step_ticks
	// The game's own bump handler: it calls attackby() with the active drill, and that
	// runs the do_after. Client-driven bumps reach it through Move(); a server-side step
	// does not, so the handler is called the way the engine would call it.
	rock.Bumped(body)
	sleep(NPC_OBSTACLE_SETTLE)
	if(dig_cancel)
	{
		dig_cancel = FALSE
		return FALSE
	}
	// A halt, takeover or despawn during the dig must stop the action here.
	if(!usable())
		return FALSE

	if(get_turf(body) == before && istype(rock, /turf/unsimulated/mineral) && rock.density)
		// Someone else is digging (busy) or the drill is on its own cooldown. Not an
		// error; the job tries again next think.
		var/turf/unsimulated/mineral/M = rock
		if(M.busy)
			return TRUE
		// A face that refuses the drill (gibtonite is the game's own example) is a dead
		// end: remember it so the brain stops selecting it every think.
		if(owner && owner:memory)
			owner:memory:note_unreachable(rock)
		return fail("the rock did not give way")

	// The rock is gone; the ore is on the turf that used to hold it. A player borg can
	// gather a neighbouring turf with the satchel itself, so do not step onto it: stay on
	// this tile, gather all ore on the cleared turf, and fill the pulled box.
	var/turf/after = locate(rock.x, rock.y, rock.z)
	if(after)
		var/obj/item/weapon/storage/bag/ore/auto/B = module_item(/obj/item/weapon/storage/bag/ore/auto)
		if(B && npc_in_reach(body, after))
			// The satchel's own adjacent-turf use (storage.dm:739): collection_mode gathers
			// every insertable item on the turf in one call. Select it like a player would,
			// then put the drill back.
			if(body.module_active != B)
				body.module_active = B
			B.preattack(after, body, TRUE)
			B.auto_fill(body) // bags.dm:191: the pulled box receives the bag's ore
			var/obj/item/weapon/pickaxe/P = module_item(/obj/item/weapon/pickaxe)
			if(P)
				body.module_active = P
		else if(B)
			B.auto_collect(after)
	return TRUE

/// Steps into an atom (the recharge dock). Uses the engine bump a player's step uses:
/// `Move` onto the dock's turf; never a hand-called `Bumped`, never a sleep.
/datum/npc_actor/proc/enter_atom(var/atom/A)
	if(!usable() || !A)
		return FALSE
	if(body.loc == A)
		return TRUE
	if(!npc_in_reach(body, A))
		var/key = owner ? owner:access_key : null
		if(!travel_to(A, key))
			return FALSE
		if(!usable())
			return FALSE
	if(!npc_in_reach(body, A))
		return fail("stopped [get_dist(body, A)] tiles away from [A]")
	var/turf/spot = get_turf(A)
	if(spot)
		body.Move(spot) // the engine bump the player's step uses; the dock's Bumped boards it
	return body.loc == A

/datum/npc_actor/proc/say(var/message)
	if(!body || body.gcDestroyed || !message)
		return FALSE
	body.say(message)
	return TRUE
