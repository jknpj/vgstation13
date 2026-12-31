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
	for(var/atom/S in structures)
		if(QDELETED(S) || !istype(S, /obj/structure/clockwork/cache))
			continue
		if(!clockwork_cv_location_valid(S))
			continue
		count++
	return count

/datum/faction/clockwork/proc/count_structures(path, powered_only = FALSE)
	var/count = 0
	if(!path)
		return 0
	for(var/atom/S in structures)
		if(QDELETED(S) || !istype(S, path))
			continue
		if(!clockwork_cv_location_valid(S))
			continue
		if(powered_only && istype(S, /obj/structure/clockwork))
			var/obj/structure/clockwork/CS = S
			if(!isnull(CS.health) && CS.health <= 0)
				continue
			if(CS.needs_apc_power)
				var/area/A = get_area(CS)
				if(!A || !A.powered(EQUIP))
					continue
		count++
	return count

/datum/faction/clockwork/proc/add_components(id, amount)
	if(!(id in CLOCK_COMPONENT_IDS) || amount <= 0)
		return 0
	var/current = pool[id] || 0
	var/room = max(0, CLOCK_POOL_BASE_CAPACITY + cache_count() * CLOCK_CACHE_STORAGE - current)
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

/datum/faction/clockwork/proc/register_structure(atom/S)
	if(!S || (S in structures))
		return
	structures += S
	INVOKE_EVENT(src, /event/clockwork_structure_changed, "S" = S, "built" = TRUE)
	station_cv()

/datum/faction/clockwork/proc/unregister_structure(atom/S)
	if(!S || !(S in structures))
		return
	structures -= S
	INVOKE_EVENT(src, /event/clockwork_structure_changed, "S" = S, "built" = FALSE)
	station_cv()

/datum/faction/clockwork/proc/station_cv()
	var/total = 0
	for(var/atom/S in structures)
		if(!QDELETED(S) && S.counts_for_cv())
			total += round(S.clockwork_cv() * S.clockwork_cv_multiplier)
	if(total > peak_cv)
		peak_cv = total
	if(total != cached_cv)
		cached_cv = total
		INVOKE_EVENT(src, /event/clockwork_cv_changed, "new_cv" = total)
	return total

/datum/faction/clockwork/proc/register_construct(mob/M)
	if(!M || !M.is_clockwork_construct() || (M in constructs))
		return
	constructs += M

/datum/faction/clockwork/proc/unregister_construct(mob/M)
	constructs -= M

/datum/faction/clockwork/proc/servant_cap()
	return cap_value

/datum/faction/clockwork/proc/tier_unlocked(tier)
	if(!tier || tier <= CLOCK_TIER_DRIVER)
		return TRUE
	if(tier in unlocked_tiers)
		return TRUE
	var/can_unlock = FALSE
	if(tier == CLOCK_TIER_SCRIPT)
		can_unlock = cache_count() >= CLOCK_SCRIPTS_CACHES && station_cv() >= CLOCK_SCRIPTS_CV
	else if(tier == CLOCK_TIER_APPLICATION)
		can_unlock = cache_count() >= CLOCK_APPS_CACHES && station_cv() >= CLOCK_APPS_CV && count_structures(/obj/structure/clockwork/obelisk) >= CLOCK_APPS_OBELISKS
	else if(tier == CLOCK_TIER_REVENANT)
		var/powered_machines = count_structures(/obj/structure/clockwork/mania_motor, TRUE) + count_structures(/obj/structure/clockwork/mending_motor, TRUE) + count_structures(/obj/structure/clockwork/interdiction_lens, TRUE) + count_structures(/obj/structure/clockwork/daemon, TRUE)
		can_unlock = station_cv() >= CLOCK_REVENANT_CV && powered_machines >= CLOCK_REVENANT_MACHINES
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
	var/used = 0
	for(var/mob/M in constructs)
		if(!QDELETED(M) && !M.isDead())
			used++
	var/total = clamp(round(station_cv() / CLOCK_CONSTRUCT_CV_PER_SLOT), CLOCK_CONSTRUCT_MIN, CLOCK_CONSTRUCT_MAX)
	return max(0, total - used)
