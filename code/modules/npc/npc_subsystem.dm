/// Bumped when the map changes everywhere at once: every remembered walkable area older than it is stale.
var/global/npc_map_version = 0
/// A variable so a unit test can open it.
var/global/npc_search_slice_pct = NPC_SEARCH_SLICE_TICK_PCT
var/global/list/npc_units = list()
var/global/list/npc_docks = list()
var/global/mob/living/silicon/robot/npc_unit/npc_last_spawned = null

/proc/npc_box_taken(var/atom/A, var/datum/claimant)
	if(!SSnpc_units || !SSnpc_units.dispatcher)
		return FALSE
	return SSnpc_units.dispatcher.taken(A, claimant)

/proc/npc_claim_box(var/atom/A, var/datum/claimant)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.claim(A, claimant)

/proc/npc_release_box(var/atom/A, var/datum/claimant)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.release(A, claimant)

var/datum/subsystem/npc_units/SSnpc_units

/datum/subsystem/npc_units
	name = "NPC Units"
	wait = NPC_THINK_WAIT
	flags = SS_NO_INIT | SS_KEEP_TIMING
	priority = SS_PRIORITY_NPC_UNITS
	display_order = SS_DISPLAY_NPC_UNITS

	var/list/units = list()
	var/list/currentrun = list()
	var/list/path_queue = list()
	var/datum/npc_dispatcher/dispatcher = null
	var/last_fire_ms = 0
	var/top_unit_ms = 0
	var/top_unit_name = "-"

/datum/subsystem/npc_units/New()
	NEW_SS_GLOBAL(SSnpc_units)
	dispatcher = new /datum/npc_dispatcher()

/datum/subsystem/npc_units/stat_entry()
	..("U:[units.len] Q:[path_queue.len] T:[last_fire_ms]ms Top:[top_unit_name] [top_unit_ms]ms")

/datum/subsystem/npc_units/fire(resumed = FALSE)
	var/t0 = REALTIMEOFDAY
	if(!dispatcher)
		dispatcher = new /datum/npc_dispatcher()
	if(!resumed)
		currentrun = units.Copy()
		top_unit_ms = 0
		top_unit_name = "-"
	while(currentrun.len)
		var/datum/npc_borg_brain/B = currentrun[currentrun.len]
		currentrun.len--
		if(!B || B.halted)
			units -= B
			continue
		B.tick()
		if(B.last_think_ms > top_unit_ms)
			top_unit_ms = B.last_think_ms
			top_unit_name = B.body ? B.body.name : "?"
		if(MC_TICK_CHECK)
			break
	serve_path_queue(NPC_PATHS_PER_FIRE)
	dispatcher.think()
	last_fire_ms = (REALTIMEOFDAY - t0) * NPC_TICK_TO_MS
	refresh_scheduling()

/datum/subsystem/npc_units/proc/refresh_scheduling()
	can_fire = length(units) ? TRUE : FALSE

/datum/subsystem/npc_units/proc/queue_path(var/datum/npc_actor/A, var/turf/goal, var/obj/item/weapon/card/id/key)
	if(!A || !goal || !key)
		return FALSE
	if(A.path_queue_given_up(goal))
		return FALSE
	// A goal outside the area an earlier exhaustive search showed this unit can walk has no route.
	if(dispatcher && A.body && dispatcher.known_unreachable(get_turf(A.body), goal))
		return FALSE
	for(var/list/entry in path_queue)
		if(entry[1] == A)
			if(entry[2] != goal)
				entry[2] = goal
				entry[4] = 0
				entry[5] = null
			return TRUE
	path_queue.Add(list(list(A, goal, key, 0, null)))
	return TRUE

/// Queue entries are list(A, goal, key, tries, search).
/datum/subsystem/npc_units/proc/requeue_path(var/datum/npc_actor/A, var/turf/goal, var/obj/item/weapon/card/id/key, var/tries = 0)
	if(!A || !goal || !key)
		return
	path_queue.Add(list(list(A, goal, key, tries, null)))

/datum/subsystem/npc_units/proc/has_pending_path(var/datum/npc_actor/A)
	for(var/list/entry in path_queue)
		if(entry[1] == A)
			return TRUE
	return FALSE

/datum/subsystem/npc_units/proc/serve_path_queue(var/n = 1)
	var/served = 0
	while(path_queue.len && served < n)
		var/list/entry = path_queue[1]
		var/datum/npc_actor/A = entry[1]
		if(!A || !A.body || A.body.gcDestroyed || (A.owner && A.owner.halted))
			path_queue.Cut(1, 2)
			continue
		if(MC_TICK_CHECK)
			break
		var/list/cached = dispatcher ? dispatcher.cached_route_from(A.body, entry[2], A.body) : null
		// A remembered route through the tile somebody is standing on is not handed out again.
		var/turf/avoid = A.standing_block(entry[2])
		if(avoid && (avoid in cached))
			cached = null
		if(length(cached))
			path_queue.Cut(1, 2)
			served++
			A.begin_path(cached)
			continue
		var/datum/npc_search/S = entry[5]
		if(!S && dispatcher && dispatcher.known_unreachable(get_turf(A.body), entry[2]))
		{
			// Another search proved the goal is outside the area this unit can walk: no second flood.
			path_queue.Cut(1, 2)
			served++
			A.path_queue_failed(entry[2])
			continue
		}
		if(!S)
			S = npc_new_long_search(A.body, entry[2], A.body, A.path_exclude_turf)
			entry[5] = S
		if(!S.advance(NPC_SEARCH_NODES_PER_FIRE, TRUE))
			break // stays at the head of the queue; the search resumes next fire
		path_queue.Cut(1, 2)
		served++
		var/turf/goal = entry[2]
		var/obj/item/weapon/card/id/key = entry[3]
		var/tries = entry[4]
		var/list/path = S.result
		log_game("[NPC_TRACE_PREFIX] long search: unit=[A.body.name] goal=([goal.x],[goal.y],[goal.z]) nodes=[S.expanded] slices=[S.slices] found=[path ? length(path) : "no"]")
		// The unit may have moved while the search ran: join its new tile to the start.
		if(length(path) && get_turf(A.body) != S.start)
			var/list/join = npc_find_path(A.body, S.start, NPC_PATH_NODE_LIMIT, A.body)
			path = join ? join + path : null
		if(!A || !A.body || A.body.gcDestroyed || (A.owner && A.owner.halted))
			continue
		if(islist(path) && length(path))
			// A sliced search may cross tiles this body cannot: validate here, exactly as the non-tick branch does.
			var/turf/blocked = npc_path_blocked_turf(A.body, path)
			if(blocked)
				var/list/fixed = npc_repair_path(A.body, path, A.body)
				if(fixed)
					path = fixed
					blocked = null
			#if UNIT_TESTS_ENABLED
			if(!blocked && A.force_path_reject)
				blocked = goal
			#endif
			if(blocked)
				A.last_error = "engine route crosses [blocked]"
				A.path_exclude_turf = blocked
				A.path_exclude_goal = goal
				A.path_exclude_tries++
				tries++
				if(tries <= NPC_PATH_QUEUE_RETRIES && A.path_exclude_tries <= NPC_PATH_EXCLUDES)
					requeue_path(A, goal, key, tries)
				else
					A.path_exclude_turf = null
					A.path_exclude_tries = 0
					A.path_queue_failed(goal)
				continue
			if(dispatcher)
				dispatcher.remember_route(goal, path)
			A.begin_path(path)
		else
			// A search that ran out of tiles, not of budget, has seen every tile the unit can walk to.
			var/mob/mover_mob = ismob(S.mover) ? S.mover : null
			var/pinned_on_start = (S.expanded <= 1 && mover_mob && mover_mob.pulling)
			if(dispatcher && isnull(S.result) && !S.exclude && !S.blocked_by_movable && !pinned_on_start && S.expanded < S.max_nodes)
				dispatcher.remember_component(S.closed)
				dispatcher.remember_pocket(goal, A.body)
			A.last_error = "no engine route to ([goal.x],[goal.y],[goal.z])"
			A.last_path_ms = 0
			A.path_queue_failed(goal, S.blocked_by_movable)

/datum/npc_hauler_rule
	var/id = 0
	var/material_type = null
	var/material_label = "All Other Materials"
	var/location = null
	var/method = NPC_HAULER_METHOD_AUTO
	var/limit = NPC_HAULER_LIMIT_UNLIMITED
	var/delivered = 0

/datum/npc_cargo_delivery
	var/id = 0
	var/atom/movable/target = null
	var/target_name = ""
	var/destination = null
	var/destination_label = ""
	var/method = NPC_HAULER_METHOD_AUTO
	var/status = NPC_CARGO_DELIV_QUEUED
	var/status_detail = null
	var/ordered_by = null
	var/mob/living/silicon/robot/npc_unit/assigned_unit = null
	var/created_at = 0
	var/finished_at = 0

/datum/npc_dispatcher
	var/list/claims = list()
	var/list/claim_deadline = list()
	var/list/map_cache = list()
	var/list/components = list()
	/// Retired only by digs touching the pocket itself, not by mining elsewhere on the main asteroid.
	var/list/sealed_pockets = list()
	var/list/route_cache = list()
	var/next_latejoin_time = 0
	var/next_prune_time = 0
	/// A transient failure is one unit's, never the whole line's.
	var/list/bad_endpoints = list()
	var/list/deployed_positions = null
	var/list/recalled_fillers = null
	var/list/med_crit_holds = list()
	var/list/med_doctor_calls = list()
	var/list/surgery_orders = list()
	var/next_surgery_order_id = 1
	var/list/hauler_rules = list()
	var/next_hauler_rule_id = 1
	var/list/cargo_deliveries = list()
	var/next_cargo_delivery_id = 1
	var/hauler_unload_shuttle = TRUE
	var/hauler_sync_mode = NPC_HAULER_SYNC_AUTO
	var/hauler_min_pickup_sheets = NPC_HAULER_MIN_PICKUP_DEFAULT
	var/list/miner_unload_signal = list()
	var/list/miner_unload_count = list()
	var/med_surgeon_handoff = TRUE
	var/med_referral_auto_sedate = TRUE
	#if UNIT_TESTS_ENABLED
	/// Test seam: lets a fixture line count without building map areas.
	var/allow_any_line_area = FALSE
	#endif

/datum/npc_dispatcher/New()
	..()
	reset_hauler_rules()

/datum/npc_dispatcher/Destroy()
	claims = null
	claim_deadline = null
	map_cache = null
	components = null
	sealed_pockets = null
	route_cache = null
	bad_endpoints = null
	deployed_positions = null
	recalled_fillers = null
	med_crit_holds = null
	med_doctor_calls = null
	surgery_orders = null
	miner_unload_signal = null
	miner_unload_count = null
	QDEL_LIST_NULL(hauler_rules)
	QDEL_LIST_NULL(cargo_deliveries)
	return ..()

/datum/npc_dispatcher/proc/reset_hauler_rules()
	QDEL_LIST(hauler_rules)
	hauler_rules = list()
	next_hauler_rule_id = 1
	var/list/defaults = list(
		list(/obj/item/stack/sheet/mineral/plasma, "Plasma", NPC_HAULER_LOC_MEDICAL, NPC_HAULER_PLASMA_DEFAULT_MEDICAL),
		list(/obj/item/stack/sheet/mineral/plasma, "Plasma", NPC_HAULER_LOC_SCIENCE, NPC_HAULER_PLASMA_DEFAULT_SCIENCE),
		list(/obj/item/stack/sheet/mineral/plasma, "Plasma", NPC_HAULER_LOC_MECHANICS, NPC_HAULER_PLASMA_DEFAULT_MECHANICS),
		list(null, "All Other Materials", NPC_HAULER_LOC_SCIENCE, NPC_HAULER_LIMIT_UNLIMITED),
		list(null, "All Other Materials", NPC_HAULER_LOC_MECHANICS, NPC_HAULER_LIMIT_UNLIMITED),
	)
	for(var/list/entry in defaults)
		var/datum/npc_hauler_rule/R = new()
		R.id = next_hauler_rule_id++
		R.material_type = entry[1]
		R.material_label = entry[2]
		R.location = entry[3]
		R.method = NPC_HAULER_METHOD_AUTO
		R.limit = entry[4]
		hauler_rules.Add(R)

/datum/npc_dispatcher/proc/hauler_material_group(var/sheet_type)
	if(!sheet_type)
		return NPC_HAULER_MAT_OTHER
	for(var/datum/npc_hauler_rule/R in hauler_rules)
		if(R.material_type && ispath(sheet_type, R.material_type))
			return R.material_type
	return NPC_HAULER_MAT_OTHER

/datum/npc_dispatcher/proc/hauler_rule_remaining(var/datum/npc_hauler_rule/R)
	if(!R || R.limit == 0)
		return 0
	if(R.limit == NPC_HAULER_LIMIT_UNLIMITED)
		return NPC_HAULER_LIMIT_UNLIMITED
	return max(0, R.limit - R.delivered)

/datum/npc_dispatcher/proc/hauler_next_finite_rule(var/mat_group)
	for(var/datum/npc_hauler_rule/R in hauler_rules)
		var/matches = (mat_group == NPC_HAULER_MAT_OTHER) ? isnull(R.material_type) : (R.material_type == mat_group)
		if(matches && hauler_rule_remaining(R) > 0)
			return R
	return null

/datum/npc_dispatcher/proc/record_hauler_rule_delivery(var/rule_id, var/sheets)
	if(sheets <= 0 || !rule_id)
		return
	for(var/datum/npc_hauler_rule/R in hauler_rules)
		if(R.id == rule_id)
			R.delivered += sheets
			return

/datum/npc_dispatcher/proc/active_surgeon_count(var/z)
	if(!z || !SSnpc_units)
		return 0
	var/count = 0
	for(var/datum/npc_borg_brain/B in SSnpc_units.units)
		if(!B || B.halted || B.paused || QDELETED(B.body) || B.body.stat == DEAD || B.body.z != z)
			continue
		if(istype(B.job, /datum/npc_borg_job/surgeon))
			count++
	return count

/datum/npc_dispatcher/proc/has_active_surgery_order(var/mob/living/carbon/human/H, var/include_waiting = TRUE)
	if(!H)
		return null
	for(var/datum/npc_surgery_order/O in surgery_orders)
		if(!O || O.gcDestroyed || O.patient != H)
			continue
		if(O.status == NPC_SURG_ORDER_QUEUED || O.status == NPC_SURG_ORDER_ACTIVE)
			return O
		if(include_waiting && O.status == NPC_SURG_ORDER_WAITING)
			return O
	return null

/datum/npc_dispatcher/proc/queue_surgery_order(var/mob/living/carbon/human/H, var/op_id, var/zone = null, var/auto_sedate = FALSE, var/ordered_by = null, var/list/err_out = null)
	if(!istype(H) || H.gcDestroyed)
		if(islist(err_out))
			err_out["error"] = "patient is gone"
		return null
	var/err = npc_surg_validate_order(H, op_id, zone)
	if(err)
		if(islist(err_out))
			err_out["error"] = err
		return null
	var/resolved_zone = npc_surg_order_zone(op_id, zone)
	var/active_count = 0
	for(var/datum/npc_surgery_order/existing in surgery_orders)
		if(!existing || existing.gcDestroyed)
			continue
		if(existing.status in list(NPC_SURG_ORDER_DONE, NPC_SURG_ORDER_FAILED, NPC_SURG_ORDER_CANCELED))
			continue
		active_count++
		if(existing.patient == H && existing.op_id == op_id && existing.zone == resolved_zone)
			if(islist(err_out))
				err_out["error"] = "that operation is already queued for [H.real_name]"
			return null
	if(active_count >= NPC_SURG_MAX_ORDERS)
		if(islist(err_out))
			err_out["error"] = "surgical queue is full ([NPC_SURG_MAX_ORDERS] active orders)"
		return null
	var/datum/npc_surgery_order/order = new()
	order.id = next_surgery_order_id++
	order.patient = H
	order.patient_name = H.real_name
	order.op_id = op_id
	order.zone = resolved_zone
	order.auto_sedate = auto_sedate ? TRUE : FALSE
	order.ordered_by = ordered_by
	order.created_at = world.time
	surgery_orders.Add(order)
	while(length(surgery_orders) > NPC_SURG_MAX_ORDERS)
		var/removed = FALSE
		for(var/i = 1 to length(surgery_orders))
			var/datum/npc_surgery_order/old = surgery_orders[i]
			if(old && (old.status in list(NPC_SURG_ORDER_DONE, NPC_SURG_ORDER_FAILED, NPC_SURG_ORDER_CANCELED)))
				surgery_orders.Cut(i, i + 1)
				qdel(old)
				removed = TRUE
				break
		if(!removed)
			break
	return order

/datum/npc_dispatcher/proc/remember_component(var/list/reached)
	if(!length(reached))
		return
	var/min_x = world.maxx
	var/max_x = 0
	var/min_y = world.maxy
	var/max_y = 0
	var/zed = 0
	for(var/turf/T in reached)
		min_x = min(min_x, T.x)
		max_x = max(max_x, T.x)
		min_y = min(min_y, T.y)
		max_y = max(max_y, T.y)
		zed = T.z
	components.Add(list(list(reached, npc_map_version, world.time, min_x, max_x, min_y, max_y, zed)))
	while(length(components) > NPC_REACH_CACHE_MAX)
		components.Cut(1, 2)

/datum/npc_dispatcher/proc/component_of(var/turf/T)
	if(!T)
		return null
	for(var/i = length(components) to 1 step -1)
		var/list/entry = components[i]
		if(entry[2] != npc_map_version || world.time > entry[3] + NPC_REACH_CACHE_TTL)
			components.Cut(i, i + 1)
			continue
		var/list/turfs = entry[1]
		if(turfs[T])
			return turfs
	return null

/// A bounded pocket is cached with its bounding box, so digging elsewhere does not force a fresh flood of it.
/datum/npc_dispatcher/proc/remember_pocket(var/turf/goal, var/atom/movable/mover)
	if(!goal || !mover)
		return
	var/list/queue = list(goal)
	var/list/seen = list()
	seen[goal] = TRUE
	var/i = 1
	while(i <= length(queue))
		if(length(seen) > NPC_POCKET_FLOOD_NODES)
			return // not a small pocket; rely on the main component cache instead
		var/turf/cur = queue[i++]
		for(var/dir in cardinal)
			var/turf/N = get_step(cur, dir)
			if(!N || seen[N] || !npc_can_step(mover, cur, N, mover))
				continue
			seen[N] = TRUE
			queue.Add(N)
	var/min_x = world.maxx
	var/max_x = 0
	var/min_y = world.maxy
	var/max_y = 0
	var/zed = goal.z
	for(var/turf/T in seen)
		min_x = min(min_x, T.x)
		max_x = max(max_x, T.x)
		min_y = min(min_y, T.y)
		max_y = max(max_y, T.y)
	sealed_pockets.Add(list(list(seen, npc_map_version, world.time, min_x, max_x, min_y, max_y, zed)))
	while(length(sealed_pockets) > NPC_POCKET_CACHE_MAX)
		sealed_pockets.Cut(1, 2)

/datum/npc_dispatcher/proc/pocket_of(var/turf/goal)
	if(!goal)
		return null
	for(var/i = length(sealed_pockets) to 1 step -1)
		var/list/entry = sealed_pockets[i]
		if(entry[2] != npc_map_version || world.time > entry[3] + NPC_REACH_CACHE_TTL)
			sealed_pockets.Cut(i, i + 1)
			continue
		var/list/turfs = entry[1]
		if(turfs[goal])
			return turfs
	return null

/// Areas elsewhere are untouched, so one unit's digging does not blind the other.
/datum/npc_dispatcher/proc/map_changed(var/turf/T)
	if(!T)
		return
	for(var/i = length(components) to 1 step -1)
		var/list/entry = components[i]
		if(T.z == entry[8] && T.x >= entry[4] - 1 && T.x <= entry[5] + 1 && T.y >= entry[6] - 1 && T.y <= entry[7] + 1)
			components.Cut(i, i + 1)
	for(var/i = length(sealed_pockets) to 1 step -1)
		var/list/entry = sealed_pockets[i]
		if(T.z == entry[8] && T.x >= entry[4] - 1 && T.x <= entry[5] + 1 && T.y >= entry[6] - 1 && T.y <= entry[7] + 1)
			sealed_pockets.Cut(i, i + 1)

/datum/npc_dispatcher/proc/forget_component_at(var/turf/T)
	for(var/i = length(components) to 1 step -1)
		var/list/entry = components[i]
		var/list/turfs = entry[1]
		if(turfs[T])
			components.Cut(i, i + 1)

/datum/npc_dispatcher/proc/known_unreachable(var/turf/start, var/turf/goal)
	if(!start || !goal)
		return FALSE
	var/list/area_walkable = component_of(start)
	if(area_walkable && !area_walkable[goal])
		return TRUE
	var/list/pocket = pocket_of(goal)
	return pocket && !pocket[start]

/datum/npc_dispatcher/proc/claim(var/atom/A, var/datum/owner, var/stale = null)
	if(!A || !owner)
		return FALSE
	prune()
	var/datum/current = claims[A]
	if(current && current != owner)
		return FALSE
	claims[A] = owner
	// A stale window makes the claim a lease: the holder renews it every think.
	if(stale)
		claim_deadline[A] = world.time + stale
	else
		claim_deadline -= A
	return TRUE

/datum/npc_dispatcher/proc/release(var/atom/A, var/datum/owner)
	if(!A)
		return
	if(claims[A] == owner)
		claims -= A
		claim_deadline -= A

/// Timed: claims are released explicitly when a dig or a halt ends, so a per-face sweep is wasted work.
/datum/npc_dispatcher/proc/prune()
	if(world.time < next_prune_time)
		return
	next_prune_time = world.time + NPC_CLAIM_PRUNE_TICKS
	for(var/atom/A in claims)
		var/datum/owner = claims[A]
		if(!A || A.gcDestroyed || !owner || owner.gcDestroyed)
			claims -= A
			claim_deadline -= A
			continue
		var/deadline = claim_deadline[A]
		if(deadline && world.time > deadline)
			claims -= A
			claim_deadline -= A

/datum/npc_dispatcher/proc/release_all(var/datum/owner)
	if(!owner)
		return
	for(var/atom/A in claims)
		if(claims[A] == owner)
			claims -= A
			claim_deadline -= A

/datum/npc_dispatcher/proc/claim_holder(var/atom/A)
	prune()
	return A ? claims[A] : null

/datum/npc_dispatcher/proc/taken(var/atom/A, var/datum/owner)
	prune()
	var/datum/current = claims[A]
	return (current && current != owner) ? TRUE : FALSE

/datum/npc_dispatcher/proc/cache_get(var/key, var/z)
	var/list/entry = map_cache[key]
	if(!entry || entry[2] != z)
		return null
	var/atom/value = entry[1]
	if(!value || value.gcDestroyed)
		map_cache -= key
		return null
	return value

/datum/npc_dispatcher/proc/cache_set(var/key, var/z, var/atom/value)
	if(value)
		map_cache[key] = list(value, z)
	else
		map_cache -= key

/datum/npc_dispatcher/proc/cached_route_from(var/mob/living/mover, var/turf/goal, var/mob/opener = null)
	var/list/route = route_cache[goal]
	if(!length(route))
		return null
	var/turf/start = get_turf(mover)
	if(!start || start.z != goal.z)
		return null
	var/best = 0
	var/best_d = NPC_ROUTE_JOIN_RADIUS + 1
	for(var/i = 1 to length(route))
		var/d = get_dist(start, route[i])
		if(d < best_d)
			best = i
			best_d = d
	if(!best)
		return null
	var/list/out
	if(route[best] == start)
		out = list()
	else
		out = npc_find_path(mover, route[best], NPC_PATH_NODE_LIMIT, opener)
		if(!length(out))
			return null
	out += route.Copy(best + 1)
	if(npc_path_blocked_turf(mover, out))
		var/list/fixed = npc_repair_path(mover, out, opener)
		if(!fixed)
			route_cache -= goal
			return null
		out = fixed
	return out

/datum/npc_dispatcher/proc/remember_route(var/turf/goal, var/list/route)
	if(goal && length(route) && route[length(route)] == goal)
		route_cache[goal] = route.Copy()

/datum/npc_dispatcher/proc/forget_route(var/turf/goal)
	route_cache -= goal

/datum/npc_dispatcher/proc/mark_endpoint_bad(var/atom/M, var/datum/owner, var/until = 0)
	if(!M)
		return
	if(!owner)
		// Test seam: a claimant-less caller keeps the old flat table.
		bad_endpoints[M] = until || (world.time + NPC_ENDPOINT_BAD_TIME)
		return
	var/list/owned = bad_endpoints[owner]
	if(!owned)
		owned = list()
		bad_endpoints[owner] = owned
	owned[M] = until || (world.time + NPC_ENDPOINT_BAD_TIME)

/datum/npc_dispatcher/proc/endpoint_is_bad(var/atom/M, var/datum/owner)
	if(!M)
		return FALSE
	if(!owner)
		var/until_flat = bad_endpoints[M]
		if(isnum(until_flat))
			if(world.time >= until_flat)
				bad_endpoints -= M
				return FALSE
			return TRUE
		return FALSE
	var/list/owned = bad_endpoints[owner]
	if(!owned)
		return FALSE
	var/until = owned[M]
	if(!until)
		return FALSE
	if(world.time >= until)
		owned -= M
		return FALSE
	return TRUE

/datum/npc_dispatcher/proc/department_needs()
	var/list/out = list()
	if(!job_master)
		return out
	var/list/coverable = list()
	var/list/jobs = npc_registered_jobs()
	for(var/id in jobs)
		var/datum/npc_borg_job/T = jobs[id]
		var/job_path = initial(T.station_job_path)
		if(job_path && !(job_path in coverable))
			coverable.Add(job_path)
	if(!length(coverable))
		return out
	for(var/datum/job/J in job_master.occupations)
		var/matched = FALSE
		for(var/job_path in coverable)
			if(istype(J, job_path))
				matched = TRUE
				break
		if(!matched)
			continue
		var/total = J.get_total_positions()
		if(total < 0)
			continue
		if(J.current_positions < total)
			out[J.title] = total - J.current_positions
	return out

/// A player who was already in the job when the unit deployed is not a "latejoin"; only a later increase is.
/// Each deployment starts the count again, so a unit sent out after players joined is not recalled for them.
/datum/npc_dispatcher/proc/note_deployment(var/datum/npc_borg_job/npc_job = null)
	if(!job_master)
		return
	if(npc_job && npc_job.body && !npc_job.body.is_filler())
		return
	var/job_type = npc_job ? npc_job.station_job_type() : /datum/job/mining
	if(!job_type)
		return
	if(!deployed_positions)
		deployed_positions = list()
		recalled_fillers = list()
	for(var/datum/job/J in job_master.occupations)
		if(!istype(J, job_type))
			continue
		deployed_positions[J.title] = J.current_positions
		recalled_fillers[J.title] = 0

/datum/npc_dispatcher/proc/think()
	prune()
	if(world.time < next_latejoin_time)
		return
	next_latejoin_time = world.time + NPC_LATEJOIN_CHECK
	if(!job_master || !deployed_positions)
		return
	for(var/datum/job/J in job_master.occupations)
		var/baseline = deployed_positions[J.title]
		if(isnull(baseline))
			continue
		// One filler per player the job has gained since deployment, however often players come and go.
		while(J.current_positions - baseline > recalled_fillers[J.title] && recall_filler(J))
			recalled_fillers[J.title]++

/// One filler unit covering the job goes back to its dock. A unit the crew built is theirs and stays.
/datum/npc_dispatcher/proc/recall_filler(var/datum/job/J)
	for(var/mob/living/silicon/robot/npc_unit/U in npc_units)
		var/datum/npc_borg_brain/B = U.npc_brain
		if(!U.is_filler() || !B || !B.job || B.manual_recall || B.paused || B.halted)
			continue
		var/job_type = B.job.station_job_type()
		if(!job_type || !istype(J, job_type) || B.recall_to_dock())
			continue
		message_admins("[NPC_TRACE_PREFIX] a player joined as [J.title]; unit [U.name] was recalled to its dock.")
		return TRUE
	return FALSE
