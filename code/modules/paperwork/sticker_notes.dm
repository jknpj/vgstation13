/*
 * Sticky notes: stay visible and clickable once stuck, via vis_contents instead of an overlay, so they
 * can be written on, stamped, read and peeled off after they're stuck somewhere.
 */

/obj/item/weapon/sticker/note
	name = "sticky note"
	desc = "A small yellow sticky note."
	icon_state = "postit"
	var/info

/obj/item/weapon/sticker/note/examine(mob/user)
	. = ..()
	. += info ? "<span class='notice'>It reads: \"[info]\"</span>" : "<span class='notice'>It's blank.</span>"

// Unlike a plain sticker, a note stays a real, visible, clickable object via vis_contents. Its own
// blend_mode clips it the same way a plain sticker's overlay does; see stickers.dm's attach_visual().
/obj/item/weapon/sticker/note/attach_visual(px, py)
	pixel_x = px
	pixel_y = py
	blend_mode = BLEND_INSET_OVERLAY
	stuck_to:vis_contents += src
	stuck_to.sticker_gains_keep_together(src)

// If something moves the note away from stuck_to without going through peel() or Destroy(), such as it
// getting scattered by an explosion, clean up the same way peeling does.
/obj/item/weapon/sticker/note/forceMove(atom/destination, step_x = 0, step_y = 0, no_tp = FALSE, harderforce = FALSE, glide_size_override = 0)
	var/atom/old_host = stuck_to
	. = ..()
	if(old_host && loc != old_host)
		old_host:vis_contents -= src
		old_host.sticker_loses_keep_together(src)
		stuck_to = null
		pixel_x = 0
		pixel_y = 0

/obj/item/weapon/sticker/note/attack_hand(mob/user)
	if(stuck_to && user.a_intent == I_HELP)
		peel(user)
		return
	if(stuck_to)
		return stuck_to.attack_hand(user)
	return ..()

/obj/item/weapon/sticker/note/proc/peel(mob/user)
	to_chat(user, "<span class='notice'>You peel \the [src] off of [stuck_to].</span>")
	user.put_in_hands(src)
	add_fingerprint(user)

/obj/item/weapon/sticker/note/attackby(obj/item/W, mob/user)
	if(istype(W, /obj/item/weapon/pen))
		write_note(W, user)
		return
	if(istype(W, /obj/item/weapon/stamp))
		stamp_note(W, user)
		return
	if(stuck_to)
		return stuck_to.attackby(W, user)
	return ..()

/obj/item/weapon/sticker/note/proc/write_note(obj/item/weapon/pen/P, mob/user)
	if(!user.Adjacent(src))
		return
	if(!user.can_read())
		to_chat(user, "<span class='warning'>You can't make out how to write anything coherent!</span>")
		return
	var/new_text = stripped_input(user, "Write a note:", "Sticky note", info, 128)
	if(isnull(new_text) || !user.Adjacent(src))
		return
	set_note_text(new_text)
	to_chat(user, "<span class='notice'>You write on \the [src].</span>")
	add_fingerprint(user)

/obj/item/weapon/sticker/note/proc/set_note_text(text)
	info = copytext(sanitize(text), 1, 129)
	update_note_icon()

/obj/item/weapon/sticker/note/proc/update_note_icon()
	if(!length(info))
		icon_state = "postit"
		return
	switch(copytext(info, length(info)))
		if("?")
			icon_state = "postit_question"
		if("!")
			icon_state = "postit_exclaim"
		else
			icon_state = "postit_writing"

/obj/item/weapon/sticker/note/proc/stamp_note(obj/item/weapon/stamp/S, mob/user)
	if(istype(S, /obj/item/weapon/stamp/denied))
		icon_state = "postit_denied"
	else if(istype(S, /obj/item/weapon/stamp/clown))
		icon_state = "postit_clown"
	else
		icon_state = "postit_approved"
	info = "[info]\[STAMPED: [S.name]\]"
	to_chat(user, "<span class='notice'>You stamp \the [src] with \the [S].</span>")
	add_fingerprint(user)

/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad
	name = "sticky note pad"
	desc = "A pad of blank sticky notes."
	icon_state = "postit_pad"
	full_icon_state = "postit_pad"
	empty_icon_state = "postit_pad_empty"
	storage_slots = 20
	can_only_hold = list("/obj/item/weapon/sticker/note")

/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad/New()
	..()
	for(var/i in 1 to storage_slots)
		new /obj/item/weapon/sticker/note(src)
	update_icon()
