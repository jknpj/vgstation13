/obj/structure/clockwork/eminence_spire
	name = "eminence spire"
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "eminence_spire"

/obj/structure/clockwork/eminence_spire/proc/open_election(mob/living/opener)
	return FALSE

/obj/structure/clockwork/eminence_spire/proc/nominate(mob/candidate)
	return FALSE

/obj/structure/clockwork/eminence_spire/proc/ascend(mob/living/carbon/human/H)
	return FALSE

/obj/structure/clockwork/eminence_spire/proc/release_body(forced = FALSE)
	return FALSE
