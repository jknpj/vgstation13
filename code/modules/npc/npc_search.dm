/// One cardinal A* search that can be advanced across subsystem fires. Modelled on tg's
/// navmap DM search: a binary heap with a position index, a per-search crossing cache, and
/// ties broken toward the node that has travelled further.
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
	var/expanded = 0
	/// advance() calls that did work (for the long-search log line).
	var/slices = 0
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

#define NPC_SEARCH_BEFORE(A, B) (f[A] < f[B] || (f[A] == f[B] && g[A] > g[B]))

/datum/npc_search/New(var/atom/movable/mover, var/turf/goal, var/max_nodes = NPC_PATH_NODE_LIMIT, var/mob/opener = null, var/mobs_block = FALSE, var/turf/exclude = null, var/turf/from = null, var/weight = 1)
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
	push(start, null, 0)

/datum/npc_search/proc/push(var/turf/T, var/turf/from_turf, var/cost)
	if(closed[T])
		return
	var/old = g[T]
	if(!isnull(old) && cost >= old)
		return
	g[T] = cost
	f[T] = cost + weight * npc_heuristic(T, goal)
	parent[T] = from_turf
	var/i = heap_pos[T]
	if(!i)
		heap += T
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

/// Cardinal crossing, cached per destination. A tile holding an ore box is not cached:
/// whether it can be pushed depends on the direction of the step.
/datum/npc_search/proc/can_pass(var/turf/cur, var/turf/next)
	var/cached = pass[next]
	if(!isnull(cached))
		return cached
	. = npc_can_step(mover, cur, next, opener, mobs_block, exclude)
	if(!(locate(/obj/structure/ore_box) in next))
		pass[next] = .

/// Expands up to `budget` nodes. TRUE when finished (`result` holds the route or null),
/// FALSE when it needs another call. With `check_tick`, it also stops when the tick is full.
/datum/npc_search/proc/advance(var/budget, var/check_tick = FALSE)
	if(done)
		return TRUE
	slices++
	var/n = 0
	while(heap.len)
		if(n >= budget || (check_tick && n && TICK_CHECK))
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
			if(!can_pass(cur, next))
				continue
			// A dig through rock costs more than an open step, so open routes stay preferred.
			push(next, cur, g[cur] + 1 + (npc_turf_diggable(mover, next) ? NPC_DIG_STEP_COST : 0))
	done = TRUE
	return TRUE

/datum/npc_search/proc/rebuild(var/turf/end)
	var/list/rev = list()
	var/turf/w = end
	while(w && w != start)
		rev += w
		w = parent[w]
	var/list/out = list()
	for(var/i = rev.len to 1 step -1)
		out += rev[i]
	return out

#undef NPC_SEARCH_BEFORE

/// Runs a long search to completion outside a subsystem tick, yielding between slices.
/proc/npc_search_path_blocking(var/atom/movable/mover, var/turf/goal, var/mob/opener = null, var/turf/exclude = null)
	var/datum/npc_search/S = new(mover, goal, NPC_LONG_SEARCH_NODES, opener, FALSE, exclude, null, NPC_LONG_SEARCH_WEIGHT)
	while(!S.advance(NPC_SEARCH_NODES_PER_FIRE, TRUE))
		sleep(world.tick_lag)
	return S.result
