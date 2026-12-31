/obj/structure/clockwork
	var/cv_value = 0
	var/needs_apc_power = FALSE

/obj/structure/clockwork/proc/counts_for_cv()
	var/turf/T = get_turf(src)
	if(!T || T.z != map.zMainStation)
		return FALSE
	var/area/A = get_area(T)
	return A && !isspace(A) && !istype(A, /area/asteroid)

/obj/structure/clockwork/proc/on_ratvar_awakens()
	return
