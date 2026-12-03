// AI movement adapters for the behavior tree port.
// A basic pathfinding walker on top of vg's get_path_to() with a per-controller
// path cache. The full tgstation movement/cell-tracker port is still pending.
//
// Short chases in an open room use a cheap straight-line route (a few
// LinkBlockedWithAccess() checks); anything obstructed falls back to A*.
//
// Movement is stepped by SSai_movement (one tile per world tick, at the legacy
// move_to_delay rate) instead of by the 1 s planning tick. Decisions are slow on
// purpose; moving a whole second of steps inside one plan tick made pawns
// visibly teleport.

/// Maximum distance covered by the cheap straight-line route. A short chase in an
/// open room is just a handful of LinkBlockedWithAccess() checks; anything with
/// an obstacle falls back to the real A* search.
#define AI_DIRECT_PATH_RANGE 12

/datum/ai_movement
	/// controller -> list of turfs to walk through.
	var/list/paths = list()

/// Starts (or replaces) a path towards target. Returns FALSE if no path was found.
/datum/ai_movement/proc/start_moving_towards(datum/ai_controller/controller, atom/target, max_distance = AI_DEFAULT_PATH_RANGE)
	return FALSE

/// Returns TRUE when the caller should replace the stored path for this target.
/datum/ai_movement/proc/needs_repath(datum/ai_controller/controller, atom/target)
	return !has_path(controller)

/// Builds a cardinal straight-line route to the target and stops at the pawn's
/// own minimum distance. Returns null when anything blocks the line (wall, closed
/// airlock, window, space) so the caller can fall back to get_path_to().
/datum/ai_movement/basic/proc/try_direct_path(datum/ai_controller/controller, atom/target)
	var/mob/living/pawn = controller.pawn
	var/turf/current = get_turf(pawn)
	var/turf/goal = get_turf(target)
	if(!current || !goal || current.z != goal.z)
		return null
	if(get_dist(current, goal) > AI_DIRECT_PATH_RANGE)
		return null

	// Ranged mobs keep their spacing from a prey; melee closes to adjacency. A
	// turf goal (flee/escort) always uses adjacency so the pawn reaches it.
	var/stop_distance = 1
	if(isliving(target) && istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		if(hostile_pawn.ranged_mode() && hostile_pawn.minimum_distance > stop_distance)
			stop_distance = round(hostile_pawn.minimum_distance)

	var/list/path = list()
	var/guard = 0
	while(get_dist(current, goal) > stop_distance && guard++ < AI_DIRECT_PATH_RANGE)
		var/dx = goal.x - current.x
		var/dy = goal.y - current.y
		var/turf/next
		if(abs(dx) >= abs(dy) && dx)
			next = get_step(current, dx > 0 ? EAST : WEST)
		else if(dy)
			next = get_step(current, dy > 0 ? NORTH : SOUTH)
		if(!next || next.density)
			return null
		if(SSpathfinder && SSpathfinder.space_type_cache && (next.type in SSpathfinder.space_type_cache))
			return null
		if(current.LinkBlockedWithAccess(next, pawn))
			return null
		path += next
		current = next
	if(get_dist(current, goal) > stop_distance)
		return null
	return path

/// Advances at most one step if enough world time elapsed. Returns TRUE if the
/// pawn moved. Called by SSai_movement every world tick; leaves never call it.
/datum/ai_movement/proc/process(datum/ai_controller/controller)
	return FALSE

/// Stops moving and drops the stored path.
/datum/ai_movement/proc/stop_moving_towards(datum/ai_controller/controller)
	paths -= controller

/// TRUE when the last step attempt failed. Consuming it clears the flag so the
/// plan tick can retry after the tree tried another branch (smashing, fleeing).
/datum/ai_movement/proc/take_blocked(datum/ai_controller/controller)
	return FALSE

/// Returns TRUE while there are queued steps for this controller.
/datum/ai_movement/proc/has_path(datum/ai_controller/controller)
	var/list/path = paths[controller]
	return !!path && length(path) > 0

/datum/ai_movement/Destroy()
	paths = null
	return ..()

/datum/ai_movement/basic
	/// controller -> world.time of the next allowed step.
	var/list/next_step_time = list()
	/// controller -> TRUE when the last step could not be taken.
	var/list/step_blocked = list()
	/// controller -> target of an in-flight async path request.
	var/list/pending_paths = list()
	/// controller -> target the cached path was built for.
	var/list/path_targets = list()
	/// controller -> turf the cached path ends on. A path stays valid while the
	/// target is still there; re-pathing on a step count alone made a crowd
	/// recompute A* every second even against a target that had not moved.
	var/list/path_goal = list()

/datum/ai_movement/basic/Destroy()
	path_targets = null
	path_goal = null
	next_step_time = null
	step_blocked = null
	pending_paths = null
	return ..()

/// Delay between steps in deciseconds. move_to_delay is in world ticks, exactly
/// like the Lag walk_to()/Goto() used before the port, so the adapter scales the
/// tick count by world.tick_lag. The floor is one world tick: a faster step than
/// the ticker can deliver would just bunch up again.
/datum/ai_movement/basic/proc/get_step_interval(datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	var/lag = AI_DEFAULT_MOVE_DELAY
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		if(hostile_pawn.move_to_delay > 0)
			lag = hostile_pawn.move_to_delay
	else if(istype(pawn, /mob/living/simple_animal/complex))
		// Complex animals use movespeed instead of move_to_delay; same tick units
		// as the walk_to() they used before the port.
		var/mob/living/simple_animal/complex/complex_pawn = pawn
		if(complex_pawn.movespeed > 0)
			lag = complex_pawn.movespeed
	return max(1, lag) * world.tick_lag

/datum/ai_movement/basic/stop_moving_towards(datum/ai_controller/controller)
	path_targets -= controller
	path_goal -= controller
	next_step_time -= controller
	step_blocked -= controller
	pending_paths -= controller
	ai_movement_active -= controller
	return ..()

/// True when the last step could not be taken; consuming it lets the tree fall
/// through to a branch that can clear the way instead of retrying forever.
/datum/ai_movement/basic/take_blocked(datum/ai_controller/controller)
	var/blocked = step_blocked[controller]
	step_blocked -= controller
	return !!blocked

/// Queues a real path on the pathfinder subsystem while it is saturated. The
/// greedy fallback keeps the pawn moving; on_async_path() swaps in the real path
/// if the pawn is still close enough to its start.
/datum/ai_movement/basic/proc/queue_async_path(datum/ai_controller/controller, atom/target, max_distance)
	if(pending_paths[controller] == target)
		return
	pending_paths[controller] = target
	var/datum/path_request/request = new
	request.caller = controller.pawn
	request.target = target
	request.max_distance = max_distance
	request.diagonally = FALSE
	request.cardinalize = TRUE
	request.on_finish = new /callback(src, nameof(src::on_async_path()), controller, target)
	SSpathfinder.queue_path(request)

/// Callback for a finished async path request: adopt the path when the pawn is
/// still chasing the same target and can reach its first step.
/datum/ai_movement/basic/proc/on_async_path(datum/ai_controller/controller, atom/target, list/path)
	pending_paths -= controller
	if(!controller || QDELETED(controller) || !controller.pawn)
		return
	if(!path || !length(path))
		return
	if(path_targets[controller] != target)
		return
	var/turf/first_step = path[1]
	if(!first_step || get_dist(controller.pawn, first_step) > 1)
		return // the greedy fallback moved us past the request's start
	paths[controller] = path
	path_targets[controller] = target
	path_goal[controller] = get_turf(target)
	if(!(controller in ai_movement_active))
		ai_movement_active.Add(controller)

/datum/ai_movement/basic/needs_repath(datum/ai_controller/controller, atom/target)
	if(!has_path(controller))
		return TRUE
	// A different target always invalidates the cached path.
	if(!target || path_targets[controller] != target)
		return TRUE
	// The cached path still ends where the target is standing. Step-count based
	// repathing used to recompute A* twice a second in a crowd even when the
	// target had not moved a tile; a failed step still reports through
	// take_blocked() and rebuilds the route when the world changed.
	return get_turf(target) != path_goal[controller]

/datum/ai_movement/basic/start_moving_towards(datum/ai_controller/controller, atom/target, max_distance = 30)
	var/mob/living/pawn = controller.pawn
	if(!pawn || !target || QDELETED(target) || QDELETED(pawn))
		return FALSE
	if(!get_turf(pawn) || !get_turf(target))
		return FALSE
	// Legacy MoveToTarget() gated the chase on canmove && space_check(): a
	// stunned or stranded pawn did not start walking. Keep the same entry gate
	// so external MoveToTarget() callers cannot bypass it either.
	if(!pawn.canmove || !isturf(pawn.loc))
		return FALSE
	if(istype(pawn, /mob/living/simple_animal))
		var/mob/living/simple_animal/animal = pawn
		if(!animal.space_check())
			return FALSE
	// One movement system per mob: a legacy Goto() chase loop must not walk the
	// pawn at the same time as the ticker (wave rallies, goliath lures).
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		hostile_pawn.stop_chase()

	// Pathfinding can be unavailable while the pathfinder subsystem is still
	// starting; fall back to one greedy step instead of runtiming.
	var/list/path = try_direct_path(controller, target)
	var/datum/flowcache/slots = SSpathfinder ? SSpathfinder.mobs : null
	// get_path_to() stoplag()s until a pathfinder slot frees up, and a planning
	// tick must never sleep. If the cache is full, queue the real path on the
	// pathfinder subsystem and take the greedy fallback below meanwhile.
	if(!path || !length(path))
		if(slots && slots.run < slots.lcount)
			path = get_path_to(
				pawn,
				target,
				max_distance = max_distance,
				mintargetdist = 0,
				simulated_only = TRUE,
				skip_first = TRUE,
				diagonally = FALSE,
				cardinalize = TRUE,
			)
		else if(SSpathfinder)
			queue_async_path(controller, target, max_distance)

	if(!path || !length(path))
		var/turf/fallback_step = get_step_towards(pawn, target)
		if(!fallback_step)
			paths -= controller
			ai_movement_active -= controller
			return FALSE
		paths[controller] = list(fallback_step)
		path_targets[controller] = target
		path_goal[controller] = get_turf(target)
		if(!(controller in ai_movement_active))
			ai_movement_active.Add(controller)
		return TRUE

	paths[controller] = path
	path_targets[controller] = target
	path_goal[controller] = get_turf(target)
	if(!(controller in ai_movement_active))
		ai_movement_active.Add(controller)
	return TRUE

/datum/ai_movement/basic/process(datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	var/list/path = paths[controller]
	if(!pawn || QDELETED(pawn) || !path || !length(path))
		paths -= controller
		ai_movement_active -= controller
		return FALSE

	// One step per due interval: the ticker fires every world tick, so this keeps
	// the legacy walk rate without moving a second of steps in a single tick.
	if(world.time < (next_step_time[controller] || 0))
		return FALSE
	// Legacy Goto() refused to step while the pawn could not move (stun,
	// paralysis, buckle) or was no longer on a turf. The ticker must obey the
	// same gate, otherwise a stunned chase keeps sliding forward.
	if(!pawn.canmove || !isturf(pawn.loc))
		paths -= controller
		ai_movement_active -= controller
		return FALSE
	// Small epsilon so a tick-quantised world.time cannot land one ulp below the
	// scheduled time and delay the step by a whole extra tick.
	next_step_time[controller] = world.time + get_step_interval(controller) - AI_STEP_TIME_EPSILON

	var/turf/next_step = path[1]
	path.Cut(1, 2)
	// Do not trust Move()'s return value: on a living mob vg's Move() can return
	// null while still moving it, which used to make the adapter drop the path
	// after every single step (one tile per planning tick, a slow-motion crawl).
	var/turf/from_turf = get_turf(pawn)
	if(!next_step)
		paths -= controller
		ai_movement_active -= controller
		step_blocked[controller] = TRUE
		return FALSE
	pawn.Move(next_step)
	if(get_turf(pawn) == from_turf)
		// The route is stale or blocked: drop it. The plan tick rebuilds it, and
		// take_blocked() lets the tree try a branch that can clear the way.
		paths -= controller
		ai_movement_active -= controller
		step_blocked[controller] = TRUE
		return FALSE

	if(!length(path))
		// Path spent. The plan tick asks for a new one if the chase is still on.
		ai_movement_active -= controller
	return TRUE
