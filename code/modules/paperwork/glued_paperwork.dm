// Glued paper and photos: clicking a glued sheet onto a mob, object or turf sticks it there instead of
// its normal click behaviour (filing into a folder, an unarmed hit, ...), reusing the generic
// stuck_to/stick_to machinery from stickers.dm. Acetone dissolves the glue instead of destroying the
// paper (unstick_destroys = FALSE); fire still burns it, through the inherited destroy_while_stuck().

/obj/item/weapon/paper
	unstick_destroys = FALSE

/obj/item/weapon/paper/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(proximity_flag && attempt_glue_stick(target, user, click_parameters))
		return 1
	return ..()

// Stuck paper renders at half scale, clipped to its host, instead of at full page size.
/obj/item/weapon/paper/attach_visual(px, py)
	..()
	transform = matrix(0.5, 0, 0, 0, 0.5, 0)
	mouse_opacity = initial(mouse_opacity) // stays clickable for reading, writing and stamping, unlike a plain sticker

/obj/item/weapon/paper/attack_hand(mob/user)
	if(stuck_to)
		if(user.a_intent == I_HELP)
			try_peel_glued(user)
			return
		show_text(user)
		return
	return ..()

/obj/item/weapon/photo
	unstick_destroys = FALSE

/obj/item/weapon/photo/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(proximity_flag && attempt_glue_stick(target, user, click_parameters))
		return 1
	return ..()

/obj/item/weapon/photo/attach_visual(px, py)
	..()
	transform = matrix(0.5, 0, 0, 0, 0.5, 0)
	mouse_opacity = initial(mouse_opacity)

/obj/item/weapon/photo/attack_hand(mob/user)
	if(stuck_to)
		if(user.a_intent == I_HELP)
			try_peel_glued(user)
			return
		show(user)
		return
	return ..()
