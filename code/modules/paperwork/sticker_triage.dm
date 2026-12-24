/*
 * Triage tags: a sticky note subtype for marking a patient's priority during mass casualty response.
 * A mob keeps at most one: sticking a second tag onto an already-tagged mob just updates the level of
 * the tag it already has, instead of piling up duplicates.
 */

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

/obj/item/weapon/sticker/note/triage/get_stick_refusal(atom/target, mob/user)
	. = ..()
	if(.)
		return
	if(!isliving(target))
		return "anything but a living creature"

/obj/item/weapon/sticker/note/triage/stick_to(atom/target, mob/user, click_parameters)
	var/obj/item/weapon/sticker/note/triage/existing = locate() in target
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
	log_game("[key_name_admin(user)] marked [key_name(tag.stuck_to)] with a [tag.name].")

// The icon always reflects the triage level, not the written text.
/obj/item/weapon/sticker/note/triage/update_note_icon()
	return

/obj/item/weapon/sticker/note/triage/stamp_note(obj/item/weapon/stamp/S, mob/user)
	to_chat(user, "<span class='warning'>Stamps don't stick to \the [src].</span>")

/obj/item/weapon/sticker/note/triage/examine(mob/user)
	. = ..()
	. += "<span class='notice'>Triage level: [name].</span>"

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
	to_chat(user, "<span class='notice'>You turn \the [src] to [name].</span>")
	add_fingerprint(user)
	log_triage_tag(user, src)

/obj/item/weapon/triage_tagger
	name = "triage tagger"
	desc = "A tool that applies color-coded triage tags to patients. It carries an unlimited supply."
	icon = 'icons/obj/stickers.dmi'
	icon_state = "triage_tagger"
	w_class = W_CLASS_TINY
	throwforce = 0
	starting_materials = list(MAT_CARDBOARD = 2)
	w_type = RECYK_WOOD
	var/selected_level = TRIAGE_MINOR

/obj/item/weapon/triage_tagger/attack_self(mob/user)
	var/choice = show_radial_menu(user, user, list(
		list("Minor", "triage_minor"),
		list("Delayed", "triage_delayed"),
		list("Immediate", "triage_immediate"),
		list("Deceased", "triage_deceased"),
	), 'icons/obj/stickers.dmi')
	if(!choice)
		return
	selected_level = text_to_triage_level(choice)
	to_chat(user, "<span class='notice'>You set \the [src] to mark patients as [choice].</span>")

/obj/item/weapon/triage_tagger/proc/text_to_triage_level(choice)
	switch(choice)
		if("Delayed")
			return TRIAGE_DELAYED
		if("Immediate")
			return TRIAGE_IMMEDIATE
		if("Deceased")
			return TRIAGE_DECEASED
	return TRIAGE_MINOR

// Triage tagging is never a weapon attack: skip the normal combat step entirely, like stickers do.
/obj/item/weapon/triage_tagger/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	afterattack(target, user, proximity_flag, click_parameters)
	return 1

/obj/item/weapon/triage_tagger/afterattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(!proximity_flag || !user.Adjacent(target))
		return
	var/obj/item/weapon/sticker/note/triage/tag = new(user)
	var/refusal = tag.get_stick_refusal(target, user)
	if(refusal)
		to_chat(user, "<span class='warning'>You can't tag [refusal]!</span>")
		qdel(tag)
		return
	tag.set_level(selected_level)
	tag.stick_to(target, user, click_parameters)
