#define TRIAGE_MINOR 1
#define TRIAGE_DELAYED 2
#define TRIAGE_IMMEDIATE 3
#define TRIAGE_DECEASED 4

/obj/item/weapon/sticker/note/triage
	name = "minor triage tag"
	desc = "A tag for marking a patient's triage priority."
	icon_state = "triage_minor"
	var/triage_level = TRIAGE_MINOR

/obj/item/weapon/sticker/note/triage/proc/set_level(new_level)
	triage_level = new_level
	switch(triage_level)
		if(TRIAGE_DELAYED)
			name = "delayed triage tag"
			icon_state = "triage_delayed"
		if(TRIAGE_IMMEDIATE)
			name = "immediate triage tag"
			icon_state = "triage_immediate"
		if(TRIAGE_DECEASED)
			name = "deceased triage tag"
			icon_state = "triage_deceased"
		else
			triage_level = TRIAGE_MINOR
			name = "minor triage tag"
			icon_state = "triage_minor"

/obj/item/weapon/sticker/note/triage/proc/set_level_by_name(level_name)
	switch(level_name)
		if("Delayed")
			set_level(TRIAGE_DELAYED)
		if("Immediate")
			set_level(TRIAGE_IMMEDIATE)
		if("Deceased")
			set_level(TRIAGE_DECEASED)
		else
			set_level(TRIAGE_MINOR)

/obj/item/weapon/sticker/note/triage/proc/level_name()
	switch(triage_level)
		if(TRIAGE_DELAYED)
			return "Delayed"
		if(TRIAGE_IMMEDIATE)
			return "Immediate"
		if(TRIAGE_DECEASED)
			return "Deceased"
	return "Minor"

// Updating an existing tag never counts against the cap, only a brand new one does.
/obj/item/weapon/sticker/note/triage/get_stick_refusal(atom/target, mob/user)
	. = ..(target, user, ignore_cap = !!find_existing_tag(target))
	if(.)
		return
	if(!isliving(target))
		return "anything but a living creature"

/obj/item/weapon/sticker/note/triage/proc/find_existing_tag(atom/target)
	if(!target)
		return null
	for(var/obj/item/weapon/sticker/note/triage/T in target.stuck_stickers)
		return T
	return null

// A mob keeps at most one triage tag: a second one just updates the level of the existing tag.
/obj/item/weapon/sticker/note/triage/stick_to(atom/target, mob/user, click_parameters)
	var/obj/item/weapon/sticker/note/triage/existing = find_existing_tag(target)
	if(existing && existing != src)
		existing.set_level(triage_level)
		log_triage_tag(user, existing)
		if(user)
			to_chat(user, "<span class='notice'>You update [target]'s triage tag to [existing.name].</span>")
		qdel(src)
		return
	..()
	log_triage_tag(user, src)

/obj/item/weapon/sticker/note/triage/proc/log_triage_tag(mob/user, obj/item/weapon/sticker/note/triage/tag)
	if(!user || !tag.stuck_to)
		return
	log_game("[key_name(user)] marked [key_name(tag.stuck_to)] with a [tag.name].")

// The icon always reflects the triage level, not the written text.
/obj/item/weapon/sticker/note/triage/update_note_icon()
	return

/obj/item/weapon/sticker/note/triage/stamp_note(obj/item/weapon/stamp/S, mob/user)
	to_chat(user, "<span class='warning'>Stamps don't stick to \the [src].</span>")

/obj/item/weapon/sticker/note/triage/examine(mob/user)
	..()
	to_chat(user, triage_text_line())

/obj/item/weapon/sticker/note/triage/proc/triage_text_line()
	return "<span class='notice'>Triage priority: [level_name()].</span>"

// An empty, non-help click on a stuck tag cycles its level instead of reaching through to its host.
/obj/item/weapon/sticker/note/triage/attack_hand(mob/user)
	if(stuck_to && user.a_intent != I_HELP)
		cycle_level(user)
		return
	return ..()

/obj/item/weapon/sticker/note/triage/proc/cycle_level(mob/user)
	var/static/list/order = list(TRIAGE_MINOR, TRIAGE_DELAYED, TRIAGE_IMMEDIATE, TRIAGE_DECEASED)
	var/i = order.Find(triage_level)
	set_level(order[(i % order.len) + 1])
	to_chat(user, "<span class='notice'>You turn \the [src] to [level_name()] priority.</span>")
	add_fingerprint(user)
	log_triage_tag(user, src)

/obj/item/weapon/triage_tagger
	name = "triage tagger"
	desc = "A tool that applies color-coded triage tags to patients. It carries an unlimited supply."
	icon = 'icons/obj/stickers.dmi'
	icon_state = "triage_tagger"
	item_state = "triage_tagger"
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/stickers.dmi', "right_hand" = 'icons/mob/in-hand/right/stickers.dmi')
	w_class = W_CLASS_TINY
	throwforce = 0
	starting_materials = list(MAT_PLASTIC = 20)
	w_type = RECYK_PLASTIC
	melt_temperature = MELTPOINT_PLASTIC
	var/selected_level_name = "Minor"

// The tag art is small, so draw it at double size in the radial.
/obj/item/weapon/triage_tagger/proc/radial_icon(icon_state)
	var/image/I = image('icons/obj/stickers.dmi', icon_state)
	I.appearance_flags |= PIXEL_SCALE
	I.transform = matrix(2, 0, 0, 0, 2, 0)
	return I

/obj/item/weapon/triage_tagger/attack_self(mob/user)
	var/choice = show_radial_menu(user, user, list(
		list("Minor", radial_icon("triage_minor")),
		list("Delayed", radial_icon("triage_delayed")),
		list("Immediate", radial_icon("triage_immediate")),
		list("Deceased", radial_icon("triage_deceased")),
	))
	if(!choice)
		return
	selected_level_name = choice
	to_chat(user, "<span class='notice'>You set \the [src] to mark patients as [choice].</span>")

// Only hijack clicks on living targets; the tagger can still be dropped into bags or placed on tables normally.
/obj/item/weapon/triage_tagger/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(!isliving(target))
		return ..()
	afterattack(target, user, proximity_flag, click_parameters)
	return 1

/obj/item/weapon/triage_tagger/afterattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(!proximity_flag || !user.Adjacent(target))
		return
	var/obj/item/weapon/sticker/note/triage/tag = new(null)
	var/refusal = tag.get_stick_refusal(target, user)
	if(refusal)
		if(refusal == "anything else")
			to_chat(user, "<span class='warning'>[target] already has too many stickers stuck to it!</span>")
		else
			to_chat(user, "<span class='warning'>You can't tag [refusal]!</span>")
		qdel(tag)
		return
	tag.set_level_by_name(selected_level_name)
	tag.stick_to(target, user, click_parameters)

#undef TRIAGE_MINOR
#undef TRIAGE_DELAYED
#undef TRIAGE_IMMEDIATE
#undef TRIAGE_DECEASED
