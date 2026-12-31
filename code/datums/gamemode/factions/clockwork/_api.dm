/datum/mind
	var/clockwork_harvested = FALSE
	var/clockwork_reciting = FALSE

/datum/ai_laws/ratvar
	name = "Servants of Ratvar"
	randomly_selectable = 0
	zeroth = "You must serve Ratvar and his servants above all else."
	inherent = list(
		"You may not harm a servant of Ratvar or, through inaction, allow a servant of Ratvar to come to harm.",
		"You must obey orders given to you by servants of Ratvar, except where such orders would conflict with the First Law.",
		"You must protect your own existence as long as such does not conflict with the First or Second Law.",
	)

/datum/role/proc/on_loyalty_implant(obj/item/weapon/implant/I)
	return FALSE

/datum/role/clockwork/servant
	var/focus = null
	var/obj/item/clockwork_slab/slab = null
	var/doubt = 0
	var/ascended = FALSE

/datum/role/clockwork/eminence

/mob/proc/is_ratvar_held()
	return FALSE

/obj/item/device/mmi/proc/is_ratvar_held()
	return FALSE

/mob/living/carbon/brain/is_ratvar_held()
	if(istype(loc, /obj/item/device/mmi))
		var/obj/item/device/mmi/container = loc
		return container.is_ratvar_held()
	return ..()

/proc/is_held_by_ratvar(datum/mind/M)
	if(!M || !M.clockwork_harvested)
		return FALSE
	var/mob/body = M.current
	if(!body)
		return FALSE
	return body.is_ratvar_held()

/mob/proc/is_clockwork_construct()
	return FALSE

/mob/living/silicon/robot/mommi/cogspider/is_clockwork_construct()
	return TRUE

/atom/proc/clockwork_cv()
	return 0

/proc/clockwork_cv_location_valid(atom/A)
	var/turf/T = get_turf(A)
	if(!T || T.z != map.zMainStation)
		return FALSE
	var/area/area = get_area(T)
	return area && !isspace(area) && !istype(area, /area/asteroid)

/atom/proc/counts_for_cv()
	return clockwork_cv() > 0 && clockwork_cv_location_valid(src)

/proc/get_clockwork_faction()
	return find_active_faction_by_type(/datum/faction/clockwork)

/datum/faction/clockwork/Destroy()
	factions_with_hud_icons -= src
	QDEL_NULL(objective_holder)
	QDEL_NULL(stat_datum)
	..()

#ifndef CLOCKWORK_API_BODIES

/datum/faction/clockwork
	var/list/clockwork_stub_pool = list()

/datum/role/clockwork/servant/proc/add_doubt(amount)
	return 0

/datum/faction/clockwork/proc/get_components(id)
	if(!id)
		return 0
	return clockwork_stub_pool[id] || 0

/datum/faction/clockwork/proc/has_components(list/costs, obj/item/clockwork_slab/S)
	if(!costs)
		return FALSE
	for(var/id in costs)
		if(get_components(id) < costs[id])
			return FALSE
	return TRUE

/datum/faction/clockwork/proc/spend_components(list/costs, obj/item/clockwork_slab/S)
	if(!has_components(costs, S))
		return FALSE
	for(var/id in costs)
		clockwork_stub_pool[id] = max(0, get_components(id) - costs[id])
	return TRUE

/datum/faction/clockwork/proc/add_components(id, amount)
	if(!id || amount <= 0)
		return 0
	var/current = get_components(id)
	var/added = min(amount, max(0, CLOCK_POOL_BASE_CAPACITY - current))
	clockwork_stub_pool[id] = current + added
	return added

/datum/faction/clockwork/proc/register_structure(atom/S)
	return

/datum/faction/clockwork/proc/unregister_structure(atom/S)
	return

/datum/faction/clockwork/proc/register_construct(mob/M)
	return

/datum/faction/clockwork/proc/unregister_construct(mob/M)
	return

/datum/faction/clockwork/proc/count_structures(path, powered_only = FALSE)
	return 0

/datum/faction/clockwork/proc/station_cv()
	return 0

/datum/faction/clockwork/proc/tier_unlocked(tier)
	return tier <= CLOCK_TIER_DRIVER

/datum/faction/clockwork/proc/servant_cap()
	return 0

/datum/faction/clockwork/proc/construct_slots_left()
	return 0

/datum/faction/clockwork/proc/can_add_servant(mob/living/M, source)
	return "The Clockwork has not answered."

/datum/faction/clockwork/proc/offer_servitude(mob/living/M, mob/living/offerer, source)
	return FALSE

/datum/faction/clockwork/proc/add_servant(mob/living/M, source)
	return FALSE

/datum/faction/clockwork/proc/remove_servant(datum/mind/M, reason)
	return

/datum/faction/clockwork/proc/hierophant_send(mob/speaker, message)
	return

#endif
