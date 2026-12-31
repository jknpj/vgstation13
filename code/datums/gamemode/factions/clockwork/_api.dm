/datum/mind
	var/clockwork_harvested = FALSE
	var/clockwork_reciting = FALSE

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

/mob/proc/is_clockwork_construct()
	return FALSE

/mob/living/silicon/robot/mommi/cogspider/is_clockwork_construct()
	return TRUE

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
