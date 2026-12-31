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
