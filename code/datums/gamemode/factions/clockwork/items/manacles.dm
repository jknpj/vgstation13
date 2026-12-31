/obj/item/weapon/handcuffs/clockwork
	name = "brass manacles"
	desc = "Heavy manacles of cold brass, shaped by clockwork hands. They look ready to break apart."
	icon = 'icons/obj/clockwork/items.dmi'
	icon_state = "hateful_manacles"
	gender = PLURAL
	w_class = W_CLASS_SMALL
	restraint_resist_time = CLOCK_MANACLES_RESIST_TIME
	restraint_apply_time = CLOCK_MANACLES_TIME
	toolsounds = list('sound/weapons/handcuffs.ogg')

/obj/item/weapon/handcuffs/clockwork/on_restraint_removal(mob/living/carbon/C)
	if(C)
		C.visible_message("<span class='warning'>\The [C]'s [name] come apart at the seams!</span>", "<span class='warning'>Your [name] break apart as they are removed!</span>")
	playsound(loc, 'sound/weapons/handcuffs.ogg', 30, 1)
	qdel(src)
	return FALSE
