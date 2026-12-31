/obj/structure/clockwork
	var/cv_value = 0
	var/needs_apc_power = FALSE

/obj/structure/clockwork/clockwork_cv()
	return cv_value

/obj/structure/clockwork/proc/invoker_weight()
	return 0

/obj/structure/clockwork/proc/on_ratvar_awakens()
	return
