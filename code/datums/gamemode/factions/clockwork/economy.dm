/obj/item/clockwork_slab
	var/list/stored_components = list()

/datum/clockwork_silicon_record
	var/mob/living/silicon/silicon
	var/is_ai = FALSE
	var/last_servant = FALSE
	var/destroyed = FALSE
	var/died_as_servant = FALSE

/datum/faction/clockwork/proc/get_components(id)
	return pool[id] || 0

/datum/faction/clockwork/proc/cache_count()
	var/count = 0
	for(var/obj/structure/clockwork/S in structures)
		if(!QDELETED(S) && istype(S, /obj/structure/clockwork/cache))
			count++
	return count

/datum/faction/clockwork/proc/pool_capacity()
	return CLOCK_POOL_BASE_CAPACITY + cache_count() * CLOCK_CACHE_STORAGE

/datum/faction/clockwork/proc/add_components(id, amount)
	if(!(id in CLOCK_COMPONENT_IDS) || amount <= 0)
		return 0
	var/current = pool[id] || 0
	var/room = max(0, pool_capacity() - current)
	var/added = min(amount, room)
	if(added > 0)
		pool[id] = current + added
	return added

/datum/faction/clockwork/proc/has_components(list/costs, obj/item/clockwork_slab/S)
	if(!costs)
		return TRUE
	for(var/id in costs)
		var/needed = costs[id]
		if(needed <= 0)
			continue
		var/have = get_components(id)
		if(S && S.stored_components)
			have += S.stored_components[id] || 0
		if(have < needed)
			return FALSE
	return TRUE

/datum/faction/clockwork/proc/spend_components(list/costs, obj/item/clockwork_slab/S)
	if(!has_components(costs, S))
		return FALSE
	if(!costs)
		return TRUE
	for(var/id in costs)
		var/needed = costs[id]
		if(needed <= 0)
			continue
		var/from_slab = 0
		if(S && S.stored_components && S.stored_components[id])
			from_slab = min(S.stored_components[id], needed)
			S.stored_components[id] -= from_slab
			if(S.stored_components[id] <= 0)
				S.stored_components -= id
		var/from_pool = needed - from_slab
		if(from_pool > 0)
			pool[id] = max(0, (pool[id] || 0) - from_pool)
		components_spent[id] = (components_spent[id] || 0) + needed
	return TRUE

/datum/faction/clockwork/proc/register_structure(obj/structure/clockwork/S)
	if(!istype(S) || (S in structures))
		return
	structures += S
	INVOKE_EVENT(src, /event/clockwork_structure_changed, "S" = S, "built" = TRUE)
	station_cv()

/datum/faction/clockwork/proc/unregister_structure(obj/structure/clockwork/S)
	if(!istype(S) || !(S in structures))
		return
	structures -= S
	INVOKE_EVENT(src, /event/clockwork_structure_changed, "S" = S, "built" = FALSE)
	station_cv()

/datum/faction/clockwork/proc/station_cv()
	var/total = 0
	for(var/obj/structure/clockwork/S in structures)
		if(!QDELETED(S) && S.counts_for_cv())
			total += S.cv_value
	if(total > peak_cv)
		peak_cv = total
	if(total != cached_cv)
		cached_cv = total
		INVOKE_EVENT(src, /event/clockwork_cv_changed, "new_cv" = total)
	return total

/datum/faction/clockwork/proc/servant_cap()
	update_cap()
	return max(cap_value, CLOCK_CAP_MIN)

/datum/faction/clockwork/proc/tier_unlocked(tier)
	if(!tier || tier <= CLOCK_TIER_DRIVER)
		return TRUE
	if(tier in unlocked_tiers)
		return TRUE
	var/can_unlock = FALSE
	if(tier == CLOCK_TIER_SCRIPT)
		can_unlock = cache_count() >= CLOCK_SCRIPTS_CACHES && count_servants() >= min(CLOCK_SCRIPTS_SERVANTS, servant_cap())
	else if(tier == CLOCK_TIER_APPLICATION)
		can_unlock = cache_count() >= CLOCK_APPS_CACHES && station_cv() >= CLOCK_APPS_CV && count_servants() >= min(CLOCK_APPS_SERVANTS, servant_cap())
	else if(tier == CLOCK_TIER_REVENANT)
		can_unlock = station_cv() >= CLOCK_REVENANT_CV && count_servants() >= min(CLOCK_REVENANT_SERVANTS, servant_cap())
	else if(tier == CLOCK_TIER_JUDGEMENT)
		can_unlock = station_cv() >= CLOCK_JUDGEMENT_CV || ai_converted || ai_destroyed
	if(!can_unlock)
		return FALSE
	unlocked_tiers += tier
	if(tier > highest_tier)
		highest_tier = tier
	INVOKE_EVENT(src, /event/clockwork_tier_unlocked, "tier" = tier)
	return TRUE

/datum/faction/clockwork/proc/construct_slots_left()
	var/humans = 0
	for(var/datum/role/R in members)
		if(!istype(R, /datum/role/clockwork/servant))
			continue
		var/datum/role/clockwork/servant/S = R
		if(S.ascended)
			humans++
			continue
		var/mob/M = S.antag ? S.antag.current : null
		if(ishuman(M) && !M.isDead())
			humans++
	var/used = 0
	for(var/mob/living/simple_animal/hostile/clockwork/C in living_mob_list)
		if(C.counts_as_construct)
			used++
	var/total = clamp(round(humans / CLOCK_CONSTRUCT_DIVISOR), CLOCK_CONSTRUCT_MIN, CLOCK_CONSTRUCT_MAX)
	return max(0, total - used)
