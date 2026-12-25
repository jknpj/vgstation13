#define PAPERWORK_STICK_HALFSIZE 12

/obj/item/weapon/paper
	unstick_destroys = FALSE
	stick_art_halfsize = PAPERWORK_STICK_HALFSIZE

/obj/item/weapon/paper/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(proximity_flag && attempt_glue_stick(target, user, click_parameters))
		return 1
	return ..()

/obj/item/weapon/paper/stuck_is_clickable()
	return TRUE

/obj/item/weapon/paper/attach_visual(px, py)
	..()
	transform = matrix(0.5, 0, 0, 0, 0.5, 0)

/obj/item/weapon/paper/attack_hand(mob/user)
	if(stuck_to)
		if(user.a_intent == I_HELP && current_glue_state == GLUE_STATE_TEMP)
			try_peel_glued(user)
			return
		show_text(user)
		return
	return ..()

/obj/item/weapon/photo
	unstick_destroys = FALSE
	stick_art_halfsize = PAPERWORK_STICK_HALFSIZE

/obj/item/weapon/photo/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(proximity_flag && attempt_glue_stick(target, user, click_parameters))
		return 1
	return ..()

/obj/item/weapon/photo/stuck_is_clickable()
	return TRUE

/obj/item/weapon/photo/attach_visual(px, py)
	..()
	transform = matrix(0.5, 0, 0, 0, 0.5, 0)

/obj/item/weapon/photo/attack_hand(mob/user)
	if(stuck_to)
		if(user.a_intent == I_HELP && current_glue_state == GLUE_STATE_TEMP)
			try_peel_glued(user)
			return
		show(user)
		return
	return ..()

#undef PAPERWORK_STICK_HALFSIZE
