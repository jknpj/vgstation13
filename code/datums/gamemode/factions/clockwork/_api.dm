/datum/mind
	var/clockwork_harvested = FALSE

/datum/ai_laws/ratvar

/datum/role/proc/on_loyalty_implant()
	return

/datum/role/clockwork/servant
	var/focus = null
	var/obj/item/clockwork_slab/slab = null
	var/doubt = 0
	var/ascended = FALSE

/datum/role/clockwork/eminence

/mob/proc/is_held_by_ratvar()
	return FALSE

/proc/is_held_by_ratvar(datum/mind/M)
	if(!M || !M.clockwork_harvested)
		return FALSE
	var/mob/body = M.current
	if(!body)
		return FALSE
	return body.is_held_by_ratvar()

/proc/get_clockwork_faction()
	return find_active_faction_by_type(/datum/faction/clockwork)

// W1: define CLOCKWORK_API_BODIES in __DEFINES/clockwork/economy.dm and define these procs in your own files.
#ifndef CLOCKWORK_API_BODIES

/datum/role/clockwork/servant/proc/add_doubt(amount)
	return 0

/datum/faction/clockwork/proc/get_components(id)
	return 0

/datum/faction/clockwork/proc/has_components(list/costs, obj/item/clockwork_slab/S)
	return FALSE

/datum/faction/clockwork/proc/spend_components(list/costs, obj/item/clockwork_slab/S)
	return FALSE

/datum/faction/clockwork/proc/add_components(id, amount)
	return 0

/datum/faction/clockwork/proc/register_structure(obj/structure/clockwork/S)
	return

/datum/faction/clockwork/proc/unregister_structure(obj/structure/clockwork/S)
	return

/datum/faction/clockwork/proc/station_cv()
	return 0

/datum/faction/clockwork/proc/tier_unlocked(tier)
	return FALSE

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
