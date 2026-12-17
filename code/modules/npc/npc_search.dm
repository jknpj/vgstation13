/// One cardinal A* search that can be advanced across subsystem fires: a binary heap with
/// a position index, a per-search crossing cache, and ties broken toward the node that has
/// travelled further.
/datum/npc_search
	var/atom/movable/mover
	var/mob/opener
	var/turf/start
	var/turf/goal
	var/mobs_block = FALSE
	var/turf/exclude
	var/max_nodes = NPC_PATH_NODE_LIMIT
	/// Heuristic weight; above 1 trades a slightly longer route for far fewer nodes.
	var/weight = 1
	/// Rock tiles a route may dig; 0 is walk-only (every long search). Set only for a mover that holds a
	/// drill, and then the search is confined to the padded box around start and goal (design 2.4).
	/// The dig count is label-setting: a cheaper path with more digs can shadow one with fewer. The cap
	/// is a safety bound, not an optimisation target, and walking first (plan_route) covers the common case.
	var/dig_cap = 0
	var/obj/item/weapon/pickaxe/drill = null
	var/min_x = 0
	var/max_x = 0
	var/min_y = 0
	var/max_y = 0
	/// Rock tiles dug on the best path to each turf.
	var/list/dug = list()
	var/expanded = 0
	/// advance() calls that did work (for the long-search log line).
	var/slices = 0
	/// TRUE when at least one unvisited statically-walkable tile sat behind a transient movable
	/// (loose box or mob) on the search frontier. A miss that hit a frontier movable does not
	/// prove a static disconnected component.
	var/blocked_by_movable = FALSE
	/// Candidate turfs blocked by a transient movable during this search, checked on miss.
	var/list/movable_blocks = null
	var/done = FALSE
	/// The route (excluding the start), or null when there is none.
	var/list/result = null
	var/list/heap = list()
	var/list/heap_pos = list()
	var/list/g = list()
	var/list/f = list()
	var/list/parent = list()
	var/list/closed = list()
	var/list/pass = list()

/datum/npc_search/New(var/atom/movable/mover, var/turf/goal, var/max_nodes = NPC_PATH_NODE_LIMIT, var/mob/opener = null, var/mobs_block = FALSE, var/turf/exclude = null, var/turf/from = null, var/weight = 1, var/dig_cap = 0)
	src.mover = mover
	src.goal = goal
	src.max_nodes = max_nodes
	src.opener = opener
	src.mobs_block = mobs_block
	src.exclude = exclude
	src.weight = weight
	start = from ? from : get_turf(mover)
	if(!mover || !goal || !start || start.z != goal.z)
		done = TRUE
		return
	if(start == goal)
		result = list()
		done = TRUE
		return
	if(dig_cap && npc_can_dig(mover))
		src.dig_cap = dig_cap
		var/mob/living/silicon/robot/npc_unit/driller = mover
		for(var/obj/item/weapon/pickaxe/P in driller.module.modules)
			drill = P
			break
		min_x = min(start.x, goal.x) - dig_cap
		max_x = max(start.x, goal.x) + dig_cap
		min_y = min(start.y, goal.y) - dig_cap
		max_y = max(start.y, goal.y) + dig_cap
	push(start, null, 0, 0)

/datum/npc_search/Destroy()
	mover = null
	opener = null
	start = null
	goal = null
	exclude = null
	drill = null
	dug = null
	movable_blocks = null
	result = null
	heap = null
	heap_pos = null
	g = null
	f = null
	parent = null
	closed = null
	pass = null
	return ..()

/datum/npc_search/proc/push(var/turf/T, var/turf/from_turf, var/cost, var/dug_count = 0)
	if(closed[T])
		return
	var/old = g[T]
	if(!isnull(old) && cost >= old)
		return
	g[T] = cost
	dug[T] = dug_count
	f[T] = cost + weight * npc_heuristic(T, goal)
	parent[T] = from_turf
	var/i = heap_pos[T]
	if(!i)
		heap.Add(T)
		i = heap.len
		heap_pos[T] = i
	sift_up(i)

/datum/npc_search/proc/sift_up(var/i)
	while(i > 1)
		var/p = i >> 1
		var/turf/a = heap[i]
		var/turf/b = heap[p]
		if(!NPC_SEARCH_BEFORE(a, b))
			break
		heap.Swap(i, p)
		heap_pos[a] = p
		heap_pos[b] = i
		i = p

/datum/npc_search/proc/sift_down(var/i)
	var/last = heap.len
	while(TRUE)
		var/l = i * 2
		if(l > last)
			break
		var/best = l
		if(l + 1 <= last && NPC_SEARCH_BEFORE(heap[l + 1], heap[l]))
			best = l + 1
		if(!NPC_SEARCH_BEFORE(heap[best], heap[i]))
			break
		var/turf/a = heap[i]
		var/turf/b = heap[best]
		heap.Swap(i, best)
		heap_pos[a] = best
		heap_pos[b] = i
		i = best

/datum/npc_search/proc/pop()
	var/turf/top = heap[1]
	heap_pos -= top
	var/turf/last = heap[heap.len]
	heap.len--
	if(heap.len)
		heap[1] = last
		heap_pos[last] = 1
		sift_down(1)
	closed[top] = TRUE
	return top

/// Cardinal crossing class, cached per destination: NPC_STEP_BLOCKED, NPC_STEP_WALK, or
/// NPC_STEP_DIG (rock the drill opens, only in a dig search). A tile holding an ore box is
/// not cached: whether it can be pushed depends on the direction of the step.
/datum/npc_search/proc/can_pass(var/turf/cur, var/turf/next)
	var/cached = pass[next]
	if(!isnull(cached))
		return cached
	if(dig_cap && next != exclude && next.density && npc_rock_diggable(next))
		. = NPC_STEP_DIG
	else
		. = npc_can_step(mover, cur, next, opener, mobs_block, exclude) ? NPC_STEP_WALK : NPC_STEP_BLOCKED
		if(!. && next && next != exclude && !next.density && !istype(next, /turf/space) && !istype(next, /turf/unsimulated/wall))
			for(var/atom/movable/AM in next)
				if(!AM.density)
					continue
				if(ismob(AM))
					if(mobs_block)
						if(!movable_blocks)
							movable_blocks = list()
						movable_blocks[next] = TRUE
						break
				else if(!AM.anchored)
					if(!movable_blocks)
						movable_blocks = list()
					movable_blocks[next] = TRUE
					break
	if(!(locate(/obj/structure/ore_box) in next))
		pass[next] = .

/// Extra search cost, in walked tiles, of digging one rock: the drill's dig (a floor of the rock's own
/// minimum, `mine_turfs.dm:347`), the settle after the bump and the think the walk waits to resume.
/datum/npc_search/proc/dig_step_cost(var/turf/unsimulated/mineral/rock)
	var/ds = max(MINE_DURATION * drill.toolspeed, rock.minimum_mine_time) + NPC_OBSTACLE_SETTLE * world.tick_lag + NPC_THINK_WAIT
	return ceil(ds / NPC_WALK_DS_PER_TILE)

/// Expands up to `budget` nodes. TRUE when finished (`result` holds the route or null),
/// FALSE when it needs another call. With `check_tick`, it also stops when the tick is full.
/datum/npc_search/proc/advance(var/budget, var/check_tick = FALSE)
	if(done)
		return TRUE
	slices++
	var/n = 0
	var/usage_at_start = world.tick_usage
	while(heap.len)
		// A slice ends at its node budget, when the tick is full, or when it has spent its share of a tick.
		if(n >= budget || (check_tick && n && (TICK_CHECK || world.tick_usage < usage_at_start || world.tick_usage - usage_at_start > npc_search_slice_pct)))
			return FALSE
		if(expanded >= max_nodes)
			break
		var/turf/cur = pop()
		expanded++
		n++
		if(cur == goal)
			result = rebuild(cur)
			done = TRUE
			return TRUE
		for(var/dir in cardinal)
			var/turf/next = get_step(cur, dir)
			if(!next || closed[next])
				continue
			if(dig_cap && (next.x < min_x || next.x > max_x || next.y < min_y || next.y > max_y))
				continue
			var/step_class = can_pass(cur, next)
			if(step_class == NPC_STEP_BLOCKED)
				continue
			var/dug_count = dug[cur]
			var/step_cost = 1
			if(step_class == NPC_STEP_DIG)
				// A dig costs more than an open step, so an open route of similar length stays preferred.
				dug_count++
				if(dug_count > dig_cap)
					continue
				step_cost += dig_step_cost(next)
			push(next, cur, g[cur] + step_cost, dug_count)
	if(movable_blocks)
		for(var/turf/B in movable_blocks)
			for(var/dir in cardinal)
				var/turf/N = get_step(B, dir)
				if(N && !closed[N] && npc_can_step(mover, B, N, opener, mobs_block, exclude))
					blocked_by_movable = TRUE
					break
			if(blocked_by_movable)
				break
	done = TRUE
	return TRUE

/datum/npc_search/proc/rebuild(var/turf/end)
	var/list/rev = list()
	var/turf/w = end
	while(w && w != start)
		rev.Add(w)
		w = parent[w]
	var/list/out = list()
	for(var/i = rev.len to 1 step -1)
		out.Add(rev[i])
	return out

/// The one long (engine-queue) search: walk-only by construction, whatever the purpose of the walk.
/proc/npc_new_long_search(var/atom/movable/mover, var/turf/goal, var/mob/opener = null, var/turf/exclude = null)
	return new /datum/npc_search(mover, goal, NPC_LONG_SEARCH_NODES, opener, FALSE, exclude, null, NPC_LONG_SEARCH_WEIGHT)

/// Runs a long search to completion outside a subsystem tick, yielding between slices.
/proc/npc_search_path_blocking(var/atom/movable/mover, var/turf/goal, var/mob/opener = null, var/turf/exclude = null)
	var/datum/npc_search/S = npc_new_long_search(mover, goal, opener, exclude)
	while(!S.advance(NPC_SEARCH_NODES_PER_FIRE, TRUE))
		sleep(world.tick_lag)
	return S.result
