// Brass converted by a claimed clockwork artifact carries this CV scaling.
/atom
	var/clockwork_cv_multiplier = 1

/datum/artifact_effect/proc/on_slab_touch(mob/user, obj/item/clockwork_slab/S)
	return FALSE
