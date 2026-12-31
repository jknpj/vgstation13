/obj/effect/clockwork_sigil
	name = "clockwork sigil"
	desc = "A glowing sigil of brass light."
	icon = 'icons/obj/clockwork/sigils.dmi'
	icon_state = "active"
	anchored = TRUE
	density = FALSE

/obj/effect/clockwork_sigil/Crossed(atom/movable/AM)
	..()
	if(isliving(AM))
		on_trigger(AM)

/obj/effect/clockwork_sigil/proc/on_trigger(mob/living/L)
	return FALSE
