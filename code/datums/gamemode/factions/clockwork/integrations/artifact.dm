// Brass converted by a claimed clockwork artifact carries this CV scaling.
/atom
	var/clockwork_cv_multiplier = 1

/datum/artifact_effect/proc/on_slab_touch(mob/user, obj/item/clockwork_slab/S)
	return FALSE

#ifdef CLOCKWORK_W6_BODIES
/atom/proc/clockwork_artifact_dormantize()
	return FALSE

/turf/simulated/wall/mineral/clockwork/clockwork_artifact_dormantize()
	dormant = TRUE
	refresh_clockwork_cv()
	return TRUE

/turf/simulated/wall/r_wall/mineral/clockwork/clockwork_artifact_dormantize()
	dormant = TRUE
	refresh_clockwork_cv()
	return TRUE

/turf/simulated/floor/mineral/clockwork/clockwork_artifact_dormantize()
	dormant = TRUE
	refresh_clockwork_cv()
	return TRUE

/obj/structure/window/reinforced/clockwork/clockwork_artifact_dormantize()
	dormant = TRUE
	refresh_clockwork_cv()
	return TRUE

/obj/structure/window/full/reinforced/clockwork/clockwork_artifact_dormantize()
	dormant = TRUE
	refresh_clockwork_cv()
	return TRUE

/obj/structure/table/reinforced/clockwork/clockwork_artifact_dormantize()
	dormant = TRUE
	refresh_clockwork_cv()
	return TRUE

/obj/machinery/door/airlock/clockwork/clockwork_artifact_dormantize()
	dormant = TRUE
	refresh_clockwork_cv()
	return TRUE
#endif
