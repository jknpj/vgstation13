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
	var/datum/npc_borg_brain/owner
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
	/// Outcome of the last finished dig, read once through `api_dig_result()`.
	var/dig_result = NPC_DIG_NONE
	/// TRUE while an async sleeper/splint/surgery coroutine owns the body, with watchdog deadline.
	var/busy = FALSE
	var/busy_deadline = 0
	/// A path request refused for budget in an earlier think; it is served first next time.
	var/starved_goal = null
	/// TRUE while the brain is inside its subsystem tick (plan-only movement).
	var/in_tick = FALSE
	/// world.time deadline for the incremental walk.
	var/walk_deadline = 0
	/// Outcome of the last walk API call: NPC_WALK_FAILED, ARRIVED or MOVING. A queued engine
	/// route or a retarget is MOVING, never a failure (design-correction I3).
	var/last_walk_result = NPC_WALK_FAILED
	/// Searches run by plan_route (the cheap-planning rules are tested against these).
	var/walk_searches = 0
	var/dig_searches = 0
	/// goal -> list(start, purpose, exclude, mobs_block, map version, world.time) of a plan that found nothing.
	var/list/plan_misses = list()
	/// Rock tiles in the current path, and the purpose the path was planned for.
	var/route_dug = 0
	var/route_purpose = NPC_ROUTE_WALK
	/// Routes begun whose purpose may not dig but whose path held rock (must stay 0, I1).
	var/route_violations = 0
	/// Consecutive thinks without a successful step in the current walk.
	var/pathing_failures = 0
	/// A walk target requested while another walk was active: it replaces the walk next think,
	/// inside that think's path budget.
	var/turf/retarget_target
	var/retarget_mobs_block = TRUE
	var/retarget_purpose = NPC_ROUTE_WALK
	/// Fires spent waiting for a dense obstacle (a mob, a door) to clear.
	var/obstacle_wait = 0
	/// Set by the brain when a retreat must abort the spawned dig.
	var/dig_cancel = FALSE
	/// The turf of the live retreat path, so the brain steps instead of re-planning.
	var/turf/retreat_goal
	/// Goal of the current path, for re-planning around a failed step.
	var/turf/path_goal
	/// What the unit was pulling when the walk began; the walk stops if it comes loose.
	var/atom/movable/walk_tow = null
	/// Set when the walk parked the tow; the job reads and clears it.
	var/tow_released_on_walk = FALSE
	/// Set by the job while mining: release the tow before stepping onto a narrow tile.
	var/park_before_narrow = FALSE
	/// Set by the walk when the tow must be taken to open ground before it can be left.
	var/tow_needs_parking = FALSE
	/// The next step that failed and how many consecutive fires it has failed.
	var/turf/failed_step
	var/failed_step_tries = 0
	/// world.time a unit or a loose box last blocked a step, and the tile it stood on: a wait, never a dead end,
	/// and a unit standing on that tile is asked to give it up.
	var/mover_block_time = -NPC_MOVER_BLOCK_MEMORY
	var/turf/mover_block_turf = null
	/// The goal of the walk that ended there, and the mob that stood in the way. Kept so that the
	/// next walk to the same goal plans round that tile instead of taking the same route again.
	var/turf/mover_block_goal = null
	var/mob/living/mover_block_mob = null
	/// Re-plans spent on the current path after blocked steps.
	var/step_repaths = 0
	/// A goal abandoned after repeated blocked steps, with the retry window.
	var/turf/abandoned_goal
	var/abandoned_until = 0
	/// world.time before which an abandoned goal is not re-checked with a fresh local search.
	var/abandon_recheck_at = 0
	/// An engine-queue goal that exhausted its retries, with the retry window.
	var/turf/queue_giveup_goal
	var/queue_giveup_until = 0
	/// TRUE when the most recent long-search miss hit a transient movable blocker.
	var/last_queue_blocked_by_movable = FALSE
	#if UNIT_TESTS_ENABLED
	/// Test seam: treat every queued engine result as rejected by the body's crossing.
	var/force_path_reject = FALSE
	/// Test seam: run `api_dig` synchronously without `spawn(0)` or `sleep()` in unit tests.
	var/sync_dig = FALSE
	#endif

/datum/npc_actor/New(var/mob/living/silicon/robot/npc_unit/new_body)
	if(new_body)
		body = new_body
	..()

/datum/npc_actor/Destroy()
	body = null
	owner = null
	path = null
	path_exclude_turf = null
	path_exclude_goal = null
	starved_goal = null
	plan_misses = null
	retarget_target = null
	retreat_goal = null
	path_goal = null
	walk_tow = null
	failed_step = null
	mover_block_turf = null
	mover_block_goal = null
	mover_block_mob = null
	abandoned_goal = null
	queue_giveup_goal = null
	return ..()

/datum/npc_actor/proc/fail(var/message, var/code = null)
	last_error = message
	last_error_code = code
	if(owner)
		owner.actor_failed(src, message)
	return FALSE

/datum/npc_actor/proc/usable()
	if(!body || body.gcDestroyed)
		return fail("body no longer exists")
	// A halted brain owns nothing: no log, no movement, no item use.
	if(owner && owner.halted)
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

/// The local route to a goal for a purpose (design-correction section 2.2). Walking is travel and
/// digging is work, so only NPC_ROUTE_WORK may cross rock, and only when the walk is no answer:
///  1. the walk search (rock impassable) answers when its route is within DETOUR_FACTOR times the
///     straight line plus the slack;
///  2. otherwise the bounded dig search (at most NPC_DIG_ROUTE_CAP rocks, inside the padded box of start
///     and goal) runs, and its route wins when it is cheaper than the walk or no walk exists;
///  3. with neither, the result is null: a definitive miss for the caller to read.
/datum/npc_actor/proc/plan_route(var/turf/goal, var/purpose = NPC_ROUTE_WALK, var/mobs_block = TRUE, var/turf/exclude = null, var/turf/from = null)
	var/turf/origin = from ? from : get_turf(body)
	// A plan that found nothing is not searched again from the same tile for the same goal until its time
	// is up or the map changed: a unit waiting on the engine queue asked this every think.
	var/list/miss = goal ? plan_misses[goal] : null
	if(miss && miss[1] == origin && miss[2] == purpose && miss[3] == exclude && miss[4] == mobs_block && miss[5] == npc_map_version && world.time < miss[6] + NPC_WALK_MISS_TTL)
		return null
	var/list/found = search_route(goal, purpose, mobs_block, exclude, from)
	if(goal && isnull(found))
		plan_misses[goal] = list(origin, purpose, exclude, mobs_block, npc_map_version, world.time)
		if(length(plan_misses) > NPC_WALK_MISS_MAX)
			plan_misses.Cut(1, 2)
	else if(goal)
		plan_misses -= goal
	return found

/// The searches behind plan_route.
/datum/npc_actor/proc/search_route(var/turf/goal, var/purpose, var/mobs_block, var/turf/exclude, var/turf/from)
	walk_searches++
	var/list/walk = npc_find_path(body, goal, NPC_PATH_NODE_LIMIT, null, mobs_block, exclude, from)
	if(purpose != NPC_ROUTE_WORK || !goal || !npc_can_dig(body) || !dig_ready())
		return walk
	var/turf/start = from ? from : get_turf(body)
	if(!start || start.z != goal.z)
		return walk
	if(length(walk) && length(walk) <= NPC_DIG_DETOUR_FACTOR * npc_heuristic(start, goal) + NPC_DIG_DETOUR_SLACK)
		return walk
	// A goal whose padded box holds more tiles than the dig search can expand is not for a dig: it would only
	// be cut off by the node cap.
	var/box_pad = 2 * NPC_DIG_ROUTE_CAP + 1
	if((abs(start.x - goal.x) + box_pad) * (abs(start.y - goal.y) + box_pad) > NPC_DIG_SEARCH_NODES)
		return walk
	dig_searches++
	var/datum/npc_search/S = new /datum/npc_search(body, goal, NPC_DIG_SEARCH_NODES, null, mobs_block, exclude, from, 1, NPC_DIG_ROUTE_CAP)
	S.advance(NPC_DIG_SEARCH_NODES + 1)
	if(!length(S.result))
		return walk
	if(length(walk) && length(walk) <= S.g[goal])
		return walk
	return S.result

/// TRUE unless the unit has seen the whole area it can walk and the goal lies outside it. With `allow_dig`
/// a goal within the dig cap of that area still counts (a short dig into a pocket is work, section 2).
/datum/npc_actor/proc/goal_reachable(var/turf/goal, var/allow_dig = FALSE)
	if(!goal || !SSnpc_units || !SSnpc_units.dispatcher)
		return TRUE
	var/turf/here = get_turf(body)
	var/list/area_walkable = SSnpc_units.dispatcher.component_of(here)
	var/list/pocket = SSnpc_units.dispatcher.pocket_of(goal)
	var/known_blocked = (area_walkable && !area_walkable[goal]) || (pocket && !pocket[here])
	if(!known_blocked)
		return TRUE
	if(!allow_dig || !npc_can_dig(body))
		return FALSE
	// Within the dig cap means through rock a drill opens: a breadth-first walk from the goal over diggable
	// rock, at most NPC_DIG_ROUTE_CAP tiles, that meets the walkable area (or escapes the sealed pocket).
	var/list/queue = list(goal)
	var/list/depth = list()
	depth[goal] = 0
	var/i = 1
	while(i <= length(queue))
		var/turf/T = queue[i++]
		for(var/dir in cardinal)
			var/turf/N = get_step(T, dir)
			if(!N || !isnull(depth[N]))
				continue
			if(area_walkable ? area_walkable[N] : (pocket && !pocket[N] && npc_turf_walkable(N)))
				return TRUE
			if(depth[T] < NPC_DIG_ROUTE_CAP && npc_rock_diggable(N))
				depth[N] = depth[T] + 1
				queue.Add(N)
	return FALSE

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
		body.set_glide_size(DELAY2GLIDESIZE(NPC_WALK_DS_PER_TILE))
		if(body.Move(N) && get_turf(body) == N)
			return TRUE
	return FALSE

/datum/npc_actor/proc/approach(var/atom/target, var/timeout = null, var/purpose = NPC_ROUTE_WALK)
	if(!usable() || !target)
		return FALSE
	if(npc_in_reach(body, target))
		return TRUE
	route_purpose = purpose
	// Long approaches are not local A* work: the 250-node cap cannot cross a station, and
	// the engine path is queued by the subsystem. Short hops stay on the local A*.
	if(get_dist(body, target) > NPC_LONG_PATH_DISTANCE)
		var/key = owner ? owner.access_key : null
		return travel_to(target, key, purpose)
	var/turf/goal = npc_nearest_standable(get_turf(target), body) || get_turf(target)
	if(!path_allowed(goal))
		return fail("path budget spent for this think")
	var/start = REALTIMEOFDAY
	var/list/new_path = plan_route(goal, purpose, TRUE)
	last_path_ms = (REALTIMEOFDAY - start) * NPC_TICK_TO_MS
	if(length(new_path) && target.density && length(new_path) > 1 && goal == get_turf(target))
		new_path.Cut(length(new_path), length(new_path) + 1) // stop beside a dense thing
	if(!length(new_path))
		// The engine queue is still an option: a local miss is a moving route, not a failure
		// (design-correction I3). Only a final NO_ROUTE may give the target up.
		if(owner && owner.access_key)
			return travel_to(target, owner.access_key, purpose)
		if(owner && owner.memory)
			owner.memory.note_unreachable(target)
		return fail("no path to [target] at ([target.x],[target.y],[target.z])", NPC_FAIL_NO_ROUTE)
	path = new_path
	if(in_tick)
		return begin_path(new_path)
	return walk_path(timeout)

/// Walks until standing exactly on the given turf. `definitive` is FALSE while an engine route may
/// still serve the goal: a local miss then leaves the error channel clean instead of reporting a
/// no-route the engine queue is about to disprove (design-correction I3).
/datum/npc_actor/proc/walk_to_turf(var/turf/T, var/timeout = null, var/allow_engine = TRUE, var/mobs_block = TRUE, var/definitive = TRUE, var/purpose = NPC_ROUTE_WALK)
	if(!usable() || !isturf(T))
		return fail("walk_to_turf got a non-turf target: [T]")
	step_off_door()
	if(goal_abandoned(T))
		return fail("goal ([T.x],[T.y],[T.z]) was abandoned after repeated failures", NPC_FAIL_NO_ROUTE)
	if(get_turf(body) == T)
	{
		last_walk_result = NPC_WALK_ARRIVED
		return TRUE
	}
	if(walking)
		// A new target replaces the current walk: the new path is planned on the next think
		// inside that think's budget, never refused for this one.
		if(path_goal == T)
		{
			last_walk_result = NPC_WALK_MOVING
			return FALSE
		}
		retarget_target = T
		retarget_mobs_block = mobs_block
		retarget_purpose = purpose
		stop_walk()
		last_walk_result = NPC_WALK_MOVING
		return FALSE
	if(!path_allowed(T))
		return fail("path budget spent for this think")

	route_purpose = purpose
	var/start = REALTIMEOFDAY
	var/list/new_path = plan_route(T, purpose, mobs_block, standing_block(T))
	last_path_ms = (REALTIMEOFDAY - start) * NPC_TICK_TO_MS

	if(!length(new_path))
		// A goal that is itself dense cannot be entered: walk beside it.
		if(!npc_turf_walkable(T))
			var/turf/beside = npc_standable_near(T)
			if(beside && beside != T)
				new_path = plan_route(beside, purpose, FALSE)
		if(!length(new_path))
			// Local A* failed: try the queued engine path before declaring it unreachable.
			// A near-straight-line target can still be a long route around a hull.
			if(allow_engine && owner && owner.access_key)
				return travel_to(T, owner.access_key, purpose)
			if(!definitive)
			{
				// The engine queue is still an option: this is not a failure, only a wait.
				last_walk_result = NPC_WALK_MOVING
				last_error = "local route pending"
				last_error_code = null
				return FALSE
			}
			if(owner && owner.memory)
				owner.memory.note_unreachable(T)
			return fail("no path to turf ([T.x],[T.y],[T.z])", NPC_FAIL_NO_ROUTE)
	path = new_path
	last_walk_result = NPC_WALK_MOVING
	if(in_tick)
		return begin_path(new_path)
	return walk_path(timeout)

/// Follows the engine pathfinder for one long route (deploy). The route is returned by
/// `npc_search_path_blocking`, which yields between slices.
/datum/npc_actor/proc/walk_long_path(var/list/new_path, var/timeout = null)
	if(!length(new_path))
		return fail("no long path")
	path = new_path
	if(in_tick)
		return begin_path(new_path)
	return walk_path(timeout)

/// Walks to an atom, using the engine pathfinder when it is far away and the local A*
/// otherwise. `access_key` is the unit's synthetic ID, used only as a pathfinding key.
/datum/npc_actor/proc/travel_to(var/atom/target, var/obj/item/weapon/card/id/access_key, var/purpose = NPC_ROUTE_WALK)
	if(!usable() || !target)
		return FALSE
	if(!walking)
		route_purpose = purpose
	step_off_door()
	var/turf/T = get_turf(target)
	if(!T)
		return fail("target has no turf: [target]")
	// A machine (the dock is one) makes its own turf unpathable: route to the tile beside it.
	if(target.density || T.density)
		T = npc_standable_near(T) || T
	if(goal_abandoned(T))
		// A fresh local search that finds a route clears the abandonment: the blocker has moved.
		if(world.time >= abandon_recheck_at)
			abandon_recheck_at = world.time + NPC_ABANDON_RECHECK_DS
			if(length(npc_find_path(body, T, NPC_PATH_NODE_LIMIT, body)))
				forget_abandoned(T)
		if(goal_abandoned(T))
			return fail("goal ([T.x],[T.y],[T.z]) was abandoned after repeated failures", NPC_FAIL_NO_ROUTE)
	if(get_turf(body) == T)
	{
		last_walk_result = NPC_WALK_ARRIVED
		return TRUE
	}
	if(in_tick)
		// Local first, always: a straight long route is still within the local budget, and
		// the local search starts correctly on a door tile, unlike the engine border check.
		// A local miss here is not definitive: the engine queue may still serve the goal.
		walk_to_turf(T, null, FALSE, TRUE, FALSE, purpose)
		if(walking)
		{
			last_walk_result = NPC_WALK_MOVING
			return FALSE
		}
		// Somebody stood on the last route to this goal and is still there: the remembered route
		// through that tile is not taken again, and the engine search is told to leave the tile out.
		var/turf/avoid = standing_block(T)
		var/list/cached = SSnpc_units && SSnpc_units.dispatcher ? SSnpc_units.dispatcher.cached_route_from(body, T, body) : null
		if(length(cached) && !(avoid && (avoid in cached)))
			return begin_path(cached)
		if(avoid)
			path_exclude_turf = avoid
			path_exclude_goal = T
		if(goal_abandoned(T) || path_queue_given_up(T))
		{
			last_walk_result = NPC_WALK_FAILED
			return fail("no route to ([T.x],[T.y],[T.z]) after repeated failures", NPC_FAIL_NO_ROUTE)
		}
		if(!SSnpc_units.queue_path(src, T, access_key))
		{
			last_walk_result = NPC_WALK_FAILED
			return fail("no engine path to ([T.x],[T.y],[T.z]): no path key, or outside the area the unit can walk", NPC_FAIL_NO_ROUTE)
		}
		last_error = "engine path queued"
		last_error_code = null
		last_walk_result = NPC_WALK_MOVING
		return FALSE
	// Outside a tick: local try, then the blocking sliced search.
	if(walk_to_turf(T, null, FALSE, TRUE, TRUE, purpose))
		return TRUE
	if(access_key)
		// A search may cross tiles this body cannot (plastic flaps, windows), so validate the
		// route with the body's own crossing.
		if(path_exclude_goal != T)
			path_exclude_goal = T
			path_exclude_turf = null
			path_exclude_tries = 0
		var/list/cached = SSnpc_units && SSnpc_units.dispatcher ? SSnpc_units.dispatcher.cached_route_from(body, T, body) : null
		if(length(cached))
			return walk_long_path(cached)
		var/engine_path = npc_search_path_blocking(body, T, body, path_exclude_turf)
		if(!islist(engine_path))
			last_error = "no engine route to ([T.x],[T.y],[T.z])"
			last_error_code = NPC_FAIL_NO_ROUTE
			return FALSE
		if(length(engine_path))
			var/turf/blocked = npc_path_blocked_turf(body, engine_path)
			if(blocked)
				var/list/fixed = npc_repair_path(body, engine_path, body)
				if(fixed)
					engine_path = fixed
					blocked = null
			if(!blocked)
				path_exclude_turf = null
				path_exclude_tries = 0
				last_path_ms = 0
				if(SSnpc_units && SSnpc_units.dispatcher)
					SSnpc_units.dispatcher.remember_route(T, engine_path)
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
	return walk_to_turf(T, null, FALSE, TRUE, TRUE, purpose)

/// One tile per tick. Deterministic and cheap. Re-checks `usable()` every step, so a
/// client taking the chassis over, an emag or a despawn stops the walk at the next tick.
/datum/npc_actor/proc/begin_path(var/list/new_path)
	path = new_path
	walking = TRUE
	walk_deadline = world.time + NPC_WALK_TIMEOUT
	path_goal = length(new_path) ? new_path[length(new_path)] : null
	walk_tow = body ? body.pulling : null
	failed_step = null
	failed_step_tries = 0
	step_repaths = 0
	pathing_failures = 0
	retarget_target = null
	last_error = "-"
	last_error_code = null
	// I1: only a work route may hold rock. A violation is counted and traced, never silent.
	route_dug = 0
	for(var/turf/T in new_path)
		if(T.density && istype(T, /turf/unsimulated/mineral))
			route_dug++
	if(route_dug && route_purpose != NPC_ROUTE_WORK)
		route_violations++
		log_game("[NPC_TRACE_PREFIX] route violation: unit=[body ? body.name : "?"] purpose=[route_purpose] dug=[route_dug]")
	return FALSE // still walking; the caller acts again when it arrives

/// Every api_* entry starts with a clean error channel: a stale code from an earlier action must
/// never be read as this action's outcome (design-correction I3).
/datum/npc_actor/proc/clear_walk_error()
	last_error = "-"
	last_error_code = null
	last_walk_result = NPC_WALK_FAILED

/// Drops what the actor remembered about plans that found nothing.
/datum/npc_actor/proc/forget_plans()
	plan_misses = list()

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
		if(SSnpc_units && SSnpc_units.dispatcher)
			SSnpc_units.dispatcher.forget_route(goal)
		if(owner && owner.memory)
			owner.memory.note_unreachable(goal)
	stop_walk()

/// Clears the abandonment of a goal once a fresh search proves it reachable again.
/datum/npc_actor/proc/forget_abandoned(var/turf/goal)
	if(!goal)
		return
	if(abandoned_goal == goal)
		abandoned_until = 0
	if(queue_giveup_goal == goal)
		queue_giveup_until = 0
	// npc_memory has no removal proc; the blacklist entry expires on its own window.

/// TRUE when the engine queue gave up on this goal and the retry window has not passed.
/datum/npc_actor/proc/path_queue_given_up(var/turf/goal)
	if(!goal || queue_giveup_goal != goal)
		return FALSE
	return world.time < queue_giveup_until

/// Called by the subsystem when an engine route exhausted its retry cap.
/datum/npc_actor/proc/path_queue_failed(var/turf/goal, var/movable_block = FALSE)
	queue_giveup_goal = goal
	last_queue_blocked_by_movable = movable_block
	queue_giveup_until = world.time + (movable_block ? NPC_PATH_QUEUE_MOVABLE_BACKOFF : NPC_PATH_QUEUE_BACKOFF)
	last_error = "engine route to ([goal.x],[goal.y],[goal.z]) abandoned"
	last_error_code = NPC_FAIL_NO_ROUTE

/datum/npc_actor/proc/stop_walk()
	path = list()
	walking = FALSE
	walk_tow = null
	pathing_failures = 0

/// Counts a think in which the current walk could not take a step. At the limit the walk fails, so
/// the job re-plans instead of holding `walking` forever. The code names why, so a refused tool is
/// not read as a dead end.
/datum/npc_actor/proc/note_walk_failure(var/code = null)
	if(!walking)
		return FALSE
	pathing_failures++
	if(pathing_failures < NPC_MAX_PATHING_FAILURES)
		return FALSE
	var/remaining = length(path)
	stop_walk()
	return fail("walk failed: [remaining] tiles still to go after [NPC_MAX_PATHING_FAILURES] thinks without a step", code)

/// A landed step resets the consecutive failures.
/datum/npc_actor/proc/note_walk_step()
	pathing_failures = 0

/// Starts the walk requested while another was active, on this think's budget. TRUE when one ran.
/datum/npc_actor/proc/apply_retarget()
	if(!retarget_target)
		return FALSE
	var/turf/T = retarget_target
	var/mobs = retarget_mobs_block
	var/purpose = retarget_purpose
	retarget_target = null
	if(!T || T.gcDestroyed)
		return FALSE
	walk_to_turf(T, null, FALSE, mobs, TRUE, purpose)
	return TRUE

/// Advances an incremental walk by up to `steps` tiles, without sleeping. Called by the
/// subsystem once per fire; the job runs only when the walk is finished.
/datum/npc_actor/proc/step_path(var/steps = NPC_STEPS_PER_TICK)
	if(!walking)
		return TRUE
	if(!usable())
		stop_walk()
		return FALSE
	if(world.time > walk_deadline)
		var/remaining = length(path)
		stop_walk()
		return fail("walk timed out: [remaining] tiles still to go")
	// A stun is a wait, not a blocked step: the walk resumes when it wears off.
	if(body.incapacitated())
		return FALSE
	var/moved = 0
	while(length(path) && moved < steps)
		if(!usable())
			stop_walk()
			return FALSE
		if(walk_tow && body.pulling != walk_tow && !tow_released_on_walk)
			var/atom/movable/lost = walk_tow
			stop_walk()
			return fail("the towed [lost] came loose")
		var/turf/next_turf = path[1]
		if(istype(next_turf, /turf/space))
			stop_walk()
			return fail("refusing to step into space")
		// Rock in the way is dug, not given up on: open it the player's way, then step next think.
		if(npc_turf_diggable(body, next_turf))
		{
			// Only a work route may dig (I1): any other purpose that meets rock is refused.
			if(route_purpose != NPC_ROUTE_WORK)
			{
				stop_walk()
				return fail("a [route_purpose] route may not dig the rock at ([next_turf.x],[next_turf.y],[next_turf.z])", NPC_FAIL_GATE)
			}
			if(!module_item(/obj/item/weapon/pickaxe))
			{
				stop_walk()
				return fail("no drill to open the rock at ([next_turf.x],[next_turf.y],[next_turf.z])", NPC_FAIL_NO_TOOL)
			}
			if(api_dig(next_turf, TRUE))
			{
				// The dig is progress: a long tunnel must not feed the pathing-failure counter.
				note_walk_step()
				return FALSE
			}
			// The drill could not be held (a module lock, too little charge): a failed step, counted, so the
			// walk fails inside NPC_MAX_PATHING_FAILURES instead of waiting out the wall timeout (I6).
			if(last_error_code == NPC_FAIL_NO_TOOL)
			{
				note_walk_failure(NPC_FAIL_NO_TOOL)
				return FALSE
			}
			break // out of reach for the drill: step closer first
		}
		if(get_turf(body) == next_turf)
			obstacle_wait = 0
			failed_step = null
			failed_step_tries = 0
			note_walk_step()
			path.Cut(1, 2)
			continue
		// Another mob in the way (often a second unit on the same route) is a wait, not a
		// blocked tile: only after the named wait does it count as a failed step.
		var/mob/living/in_way = locate(/mob/living) in next_turf
		if(in_way && in_way != body && in_way.density)
			if(in_way == body.pulling)
				var/turf/side = find_tow_sidestep(in_way, next_turf)
				if(side && api_drag(in_way, side) && get_turf(in_way) != next_turf)
					obstacle_wait = 0
					in_way = locate(/mob/living) in next_turf
				else if(obstacle_wait == 0)
					// Trapped in a 1-wide dead end behind our own towed mob: nudge forward
					// via the chassis's native bump-push (`robot.dm:64`, `living.dm:1441`).
					api_step(next_turf)
		if(in_way && in_way != body && in_way.density)
			obstacle_wait++
			if(obstacle_wait > NPC_OBSTACLE_WAIT_LIMIT)
				obstacle_wait = 0
				// Somebody is standing there and has not moved on. Another unit gives way by its
				// own rule (`maybe_yield`). Anybody else: go round them when there is a way round;
				// when there is none, walk into them as a player would, and the game swaps the two
				// places or pushes them on (`living.dm:1300-1395`). The step is still counted as
				// failed, so a mob that cannot be passed either way ends the walk.
				if(!istype(in_way, /mob/living/silicon/robot/npc_unit) && in_way != body.pulling)
					if(detour_round(next_turf))
						return FALSE
					// Only with free floor behind them: a push must never put somebody into a
					// machine that takes in whoever is pushed against it, or off the station.
					if(npc_turf_free(get_step(next_turf, get_dir(body, next_turf))))
						api_step(next_turf)
				step_failed(next_turf)
				return FALSE
			break
		// Tow only on open ground (the user's rule): leave the box on this open tile before a
		// one-tile passage, so it can never end up between the unit and the way back. Never
		// drop it where the release rule refuses (the line approach, a lane cut, a running belt).
		if(park_before_narrow && body.pulling && !npc_open_ground(next_turf))
			var/turf/tow_turf = get_turf(body.pulling)
			if(npc_open_ground(tow_turf) && npc_can_release_box(body, get_turf(body), tow_turf))
				api_release()
				tow_released_on_walk = TRUE
			else
				// The box is not on releasable open ground: take it there before it is left.
				stop_walk()
				tow_needs_parking = TRUE
				return FALSE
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
				note_walk_failure()
				return FALSE
			if(get_turf(body) == next_turf)
				obstacle_wait = 0
				path.Cut(1, 2)
				moved++
				continue
		// `Move`, not `step_to`: step_to() refuses to move a mob whose *source* tile is
		// dense (a door or a rock that appeared under it), which is exactly the frozen
		// case. Move() is the player's step and still performs the engine bump.
		if(!api_step(next_turf))
			step_failed(next_turf)
			note_walk_failure()
			return FALSE // wait a fire, re-path, or abandon; never spin on one tile
		obstacle_wait = 0
		failed_step = null
		failed_step_tries = 0
		note_walk_step()
		path.Cut(1, 2)
		moved++
	if(!length(path))
		walking = FALSE
		return TRUE
	return FALSE

/// Finds an adjacent free turf beside `towed` (preferring a cardinal step from `towed`) so
/// `api_drag` can slide a towed mob off `blocked_turf` without breaking the pull.
/datum/npc_actor/proc/find_tow_sidestep(var/atom/movable/towed, var/turf/blocked_turf)
	if(!body || !towed)
		return null
	var/turf/here = get_turf(body)
	var/turf/towed_turf = get_turf(towed)
	if(!here || !towed_turf)
		return null
	for(var/dir in cardinal)
		var/turf/S = get_step(towed_turf, dir)
		if(!S || S == blocked_turf || S == here || S == towed_turf)
			continue
		if(!body.Adjacent(S) || body.area_is_forbidden(S) || !npc_turf_free(S))
			continue
		return S
	for(var/dir in cardinal)
		var/turf/S = get_step(here, dir)
		if(!S || S == blocked_turf || S == towed_turf)
			continue
		if(!body.Adjacent(S) || !towed.Adjacent(S) || body.area_is_forbidden(S) || !npc_turf_free(S))
			continue
		return S
	return null

/// Goes round a mob standing on the next tile of the path: a short local search, with that tile left
/// out and mobs counted as blocking, to one of the tiles the path reaches after it. The rest of the
/// path is kept. A long route cannot be planned afresh by the local search, so without this a mob
/// on a cached station-long route stopped the unit although the way round was two tiles long.
/// TRUE when the path was changed.
/datum/npc_actor/proc/detour_round(var/turf/blocked_turf)
	if(!body || length(path) < 2 || path[1] != blocked_turf)
		return FALSE
	var/nodes_left = NPC_PATH_REPAIR_NODES
	var/last = min(length(path), 1 + NPC_PATH_REPAIR_LOOKAHEAD)
	for(var/j = 2 to last)
		if(nodes_left <= 0)
			break
		var/turf/rejoin = path[j]
		if(!npc_turf_free(rejoin))
			continue
		var/datum/npc_search/S = new(body, rejoin, nodes_left, null, TRUE, blocked_turf)
		S.advance(nodes_left + 1)
		nodes_left -= S.expanded
		if(!length(S.result))
			continue
		var/list/fresh = S.result
		if(j < length(path))
			fresh += path.Copy(j + 1)
		path = fresh
		failed_step = null
		failed_step_tries = 0
		return TRUE
	return FALSE

/// The tile on which a mob stood in the way of the last walk to `goal`, while that mob is still
/// standing there and the memory is fresh (`NPC_MOVER_BLOCK_MEMORY`); null otherwise. Another unit
/// is never remembered this way: units give way to each other.
/datum/npc_actor/proc/standing_block(var/turf/goal)
	if(!goal || mover_block_goal != goal || !mover_block_turf)
		return null
	if(world.time - mover_block_time > NPC_MOVER_BLOCK_MEMORY)
		return null
	var/mob/living/M = mover_block_mob
	if(!M || M.gcDestroyed || !M.density || istype(M, /mob/living/silicon/robot/npc_unit) || get_turf(M) != mover_block_turf)
		return null
	return mover_block_turf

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
		var/list/fresh = plan_route(path_goal, route_purpose, TRUE, blocked_turf)
		if(length(fresh))
			path = fresh
			return FALSE
	var/atom/blocker = npc_blocking_atom(blocked_turf, body)
	// npc_blocking_atom skips mobs: a unit standing on the tile is the commonest mover of all.
	var/mob/living/in_way = null
	for(var/mob/living/M in blocked_turf)
		if(M != body && M.density)
			in_way = M
			break
	// Something that can move (a loose ore box, a unit) is not a wall: wait and plan again later
	// instead of marking the goal a dead end for every unit's next try.
	var/atom/movable/blocker_movable = istype(blocker, /atom/movable) ? blocker : null
	if(in_way || (blocker_movable && !blocker_movable.anchored))
		step_repaths = 0
		mover_block_time = world.time
		mover_block_turf = blocked_turf
		mover_block_goal = path_goal
		mover_block_mob = in_way
		stop_walk()
		return fail("waiting for \the [in_way ? in_way : blocker] at ([blocked_turf.x],[blocked_turf.y],[blocked_turf.z]) to move", NPC_FAIL_BLOCKED)
	abandon_goal(path_goal, "step blocked at ([blocked_turf.x],[blocked_turf.y],[blocked_turf.z]) by [blocker]; goal abandoned")
	return FALSE

/// Drives the same incremental walk to completion outside a subsystem tick. Used by the
/// deploy path and by tests; the production brain never calls this (it steps per fire).
/datum/npc_actor/proc/walk_path(var/timeout = null)
	if(!timeout)
		timeout = NPC_WALK_TIMEOUT
	if(!walking)
		begin_path(path)
	var/deadline = world.time + timeout
	var/walk_start = REALTIMEOFDAY
	while(walking)
		if(world.time > deadline)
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
	// Walking into a loose ore box pushes it one tile on (living.dm:1429-1446); the step
	// lands on the next fire.
	if(npc_pushable(blocker, get_turf(body), T, body))
		api_step(T)
		return NPC_OBSTACLE_WAIT
	if(!istype(blocker, /obj/machinery/door))
		return FALSE

	var/obj/machinery/door/D = blocker
	if(D.operating)
		return NPC_OBSTACLE_WAIT // opening or closing: wait for it, never count it as a failed step
	if(!D.density)
		return TRUE

	if(istype(D, /obj/machinery/door/airlock))
		// The real player path for a borg: Move into the airlock, which performs the bump
		// (`door.dm:115 Bumped -> bump_open -> allowed(user) -> open()`).
		api_step(T)
		if(D.density && !D.operating)
			usr = body
			D.Bumped(body) // adjacent bump: the handler the engine calls when a step is blocked
		if(!D.density)
			return TRUE
		if(D.operating)
			return NPC_OBSTACLE_WAIT
		return FALSE // bolted, unpowered or refused: a real block
	api_click_empty(D)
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

/// TRUE when the unit could hold a module now: the game refuses the module key under a module lock,
/// and strips every module at or below ROBOT_LOW_POWER on each Life tick (`robot/life.dm:52-53`).
/datum/npc_actor/proc/dig_ready()
	return body && !body.modulelock && body.get_cell_charge(body) > ROBOT_LOW_POWER

/// The module key (design-correction section 3): put the module in a slot when it is not in one, then
/// select it. Every dig site holds the drill this way, so a strip by low power, a tip or a lock that
/// lifted is undone the way a player would: by pressing the key again. Multi-tool jobs (like Medic)
/// can swap out an unused non-wrapping slot when all 3 slots are occupied. A refusal carries NPC_FAIL_NO_TOOL.
/datum/npc_actor/proc/hold_module(var/obj/item/I)
	if(!body || !I)
		return fail("no module to hold", NPC_FAIL_NO_TOOL)
	if(body.modulelock)
		return fail("modules are locked", NPC_FAIL_NO_TOOL)
	if(body.get_cell_charge(body) <= ROBOT_LOW_POWER)
		return fail("too little charge to hold [I]", NPC_FAIL_NO_TOOL)
	if(!body.activated(I) && body.module_state_1 && body.module_state_2 && body.module_state_3)
		var/obj/item/victim = null
		for(var/obj/item/slot_item in list(body.module_state_1, body.module_state_2, body.module_state_3))
			if(isgripper(slot_item))
				var/obj/item/weapon/gripper/G = slot_item
				if(G.wrapped)
					continue
			if(slot_item != body.module_active)
				victim = slot_item
				break
			if(!victim)
				victim = slot_item
		if(victim)
			deactivate_module(victim)
	if(!body.activated(I) && !activate_module(I))
		return fail("no free module slot for [I]", NPC_FAIL_NO_TOOL)
	body.module_active = I
	return TRUE

/// Returns `I` from its active module slot to `body.module` without touching HUD screen objects.
/datum/npc_actor/proc/deactivate_module(var/obj/item/I)
	if(!body || !I)
		return FALSE
	if(!body.activated(I))
		return TRUE
	body.uneq_module(I)
	if(body.module_state_1 == I)
		body.module_state_1 = null
	else if(body.module_state_2 == I)
		body.module_state_2 = null
	else if(body.module_state_3 == I)
		body.module_state_3 = null
	if(body.module_active == I)
		body.module_active = null
	body.updateicon()
	return TRUE

/// Puts a module item in a slot and makes it the active one.
/datum/npc_actor/proc/activate_module(var/obj/item/I)
	if(!body || !I || !body.module)
		return fail("no module to activate [I]")
	if(body.modulelock)
		return fail("modules are locked", NPC_FAIL_NO_TOOL) // the game refuses the module key under a lock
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

/datum/npc_actor/proc/say(var/message)
	if(!body || body.gcDestroyed || !message)
		return FALSE
	body.say(message)
	return TRUE
