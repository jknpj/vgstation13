/*
 * Stickers: small decorations that stick to whatever they're clicked onto.
 * See sticker_notes.dm, sticker_packs.dm and sticker_ribbons.dm for the other sticker types.
 */

// Stickers' own art is roughly 10-14px across inside the 32x32 icon, so clamp the clicked offset to this
// much less than the full half-width: the art itself always stays inside the icon it's clicked onto.
#define STICKER_ART_HALFSIZE 7

/obj/item/weapon/sticker
	name = "sticker"
	desc = "A small adhesive sticker."
	icon = 'icons/obj/stickers.dmi'
	icon_state = "gold_star"
	w_class = W_CLASS_TINY
	throwforce = 0
	throw_speed = 3
	throw_range = 7
	starting_materials = list(MAT_CARDBOARD = 2)
	w_type = RECYK_WOOD
	attack_verb = list("flicks")
	// The atom this sticker is stuck to, or null while it's a loose held/dropped item.
	var/atom/stuck_to
	// The overlay image placed on stuck_to by a plain (non-note) sticker, so it can be removed exactly.
	var/image/stuck_overlay
	var/stick_chance_on_throw = 50

/obj/item/weapon/sticker/Destroy()
	if(stuck_to)
		if(stuck_overlay)
			stuck_to.overlays -= stuck_overlay
			stuck_overlay = null
		stuck_to:vis_contents -= src
		stuck_to.sticker_loses_keep_together(src)
		stuck_to = null
	return ..()

// Whether sticking something onto this atom should give it KEEP_TOGETHER, so a BLEND_INSET_OVERLAY
// sticker clips against the atom's full composited appearance (worn clothes included, for a human),
// not just its bare icon. Left alone if the atom's own type already sets the flag permanently: the
// shared keep_together_sources bookkeeping (see atoms.dm) only knows about sources it was told about,
// so touching it on an atom that already has the flag statically would end up clearing it instead.
/atom/proc/sticker_gains_keep_together(obj/item/weapon/sticker/S)
	if(initial(appearance_flags) & KEEP_TOGETHER)
		return
	ADD_KEEP_TOGETHER(src, "sticker_\ref[S]")

/atom/proc/sticker_loses_keep_together(obj/item/weapon/sticker/S)
	if(initial(appearance_flags) & KEEP_TOGETHER)
		return
	REMOVE_KEEP_TOGETHER(src, "sticker_\ref[S]")

// Stickers never fight, trade or get inserted: every click either sticks them or refuses to.
/obj/item/weapon/sticker/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(istype(target, /obj/item/weapon/storage/fancy/sticker_dispenser))
		var/obj/item/weapon/storage/fancy/sticker_dispenser/D = target
		if(D.can_be_inserted(src, 1))
			return 0
	afterattack(target, user, proximity_flag, click_parameters)
	return 1

/obj/item/weapon/sticker/afterattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(!proximity_flag || stuck_to)
		return
	var/refusal = get_stick_refusal(target, user)
	if(refusal)
		to_chat(user, "<span class='warning'>You can't stick \the [src] onto [refusal]!</span>")
		return
	if(!user.Adjacent(target))
		return
	stick_to(target, user, click_parameters)

// Returns a short description of why target can't be stuck on, or null if it's a valid target.
/obj/item/weapon/sticker/proc/get_stick_refusal(atom/target, mob/user)
	if(!target || isarea(target))
		return "that"
	if(istype(target, /obj/abstract))
		return "that"
	if(target == src)
		return "itself"
	if(istype(target, /obj/item/weapon/storage/fancy/sticker_dispenser))
		return "the dispenser"
	return null

/obj/item/weapon/sticker/proc/stick_to(atom/target, mob/user, click_parameters)
	var/px = 0
	var/py = 0
	if(click_parameters)
		var/list/pl = params2list(click_parameters)
		if(pl["icon-x"] && pl["icon-y"])
			var/max_offset = WORLD_ICON_SIZE/2 - STICKER_ART_HALFSIZE
			px = clamp(text2num(pl["icon-x"]) - WORLD_ICON_SIZE/2, -max_offset, max_offset)
			py = clamp(text2num(pl["icon-y"]) - WORLD_ICON_SIZE/2, -max_offset, max_offset)
	stuck_to = target
	forceMove(target)
	attach_visual(px, py)
	if(user)
		add_fingerprint(user)
	playsound(target, 'sound/items/poster_being_created.ogg', 25, 1)
	announce_stick(target, user)
	log_stick(target, user)

// Plain stickers become an invisible marker in stuck_to's contents, with the art shown as an overlay.
/obj/item/weapon/sticker/proc/attach_visual(px, py)
	var/image/I = image(icon, stuck_to, icon_state)
	I.pixel_x = px
	I.pixel_y = py
	I.blend_mode = BLEND_INSET_OVERLAY
	stuck_overlay = I
	stuck_to.overlays += I
	stuck_to.sticker_gains_keep_together(src)
	invisibility = INVISIBILITY_MAXIMUM

/obj/item/weapon/sticker/proc/announce_stick(atom/target, mob/user)
	if(!user)
		return
	if(ismob(target))
		var/mob/M = target
		M.visible_message("<span class='notice'>[user] sticks \a [src] onto [M].</span>", "<span class='notice'>[user] sticks \a [src] onto you!</span>")
		if(M != user)
			to_chat(user, "<span class='notice'>You stick \the [src] onto [M].</span>")
	else
		user.visible_message("<span class='notice'>[user] sticks \a [src] onto [target].</span>", "<span class='notice'>You stick \the [src] onto [target].</span>")

/obj/item/weapon/sticker/proc/log_stick(atom/target, mob/user)
	if(!user || !ismob(target))
		return
	add_logs(user, target, "stuck a sticker onto", object = name)

// Thrown stickers have a chance to stick to whatever they hit. throw_impact can run more than once per
// throw, so stuck_to (set only on a successful stick) guards against sticking twice.
/obj/item/weapon/sticker/throw_impact(atom/hit_atom, speed, mob/user)
	. = ..()
	if(QDELETED(src) || stuck_to)
		return
	if(get_stick_refusal(hit_atom, user))
		return
	if(!prob(stick_chance_on_throw))
		return
	stick_to(hit_atom, user)

// Destructive removal: fire or acetone. Plain stickers can't be hand-peeled, so this always destroys them.
/obj/item/weapon/sticker/proc/fall_off()
	if(!stuck_to)
		return
	qdel(src)

/obj/item/weapon/sticker/fire_act(datum/gas_mixture/air, exposed_temperature, exposed_volume)
	if(stuck_to && exposed_temperature > T0C + 120)
		fall_off()
		return TRUE
	return ..()

// A burning mob destroys whatever stickers are stuck to it.
/mob/living/ignite()
	. = ..()
	if(.)
		clear_stuck_stickers()

/mob/living/proc/clear_stuck_stickers()
	for(var/obj/item/weapon/sticker/S in src)
		S.fall_off()

// Shared dispenser base for the sticky note pad, the decorative sticker pack and the ribbon box.
/obj/item/weapon/storage/fancy/sticker_dispenser
	name = "sticker dispenser"
	icon = 'icons/obj/stickers.dmi'
	w_type = RECYK_MISC
	starting_materials = list(MAT_CARDBOARD = 50)
	var/full_icon_state = "postit_pad"
	var/empty_icon_state = "postit_pad_empty"

/obj/item/weapon/storage/fancy/sticker_dispenser/update_icon()
	icon_state = contents.len ? full_icon_state : empty_icon_state

/obj/item/weapon/storage/fancy/sticker_dispenser/attack_self(mob/user)
	take_one(user)

/obj/item/weapon/storage/fancy/sticker_dispenser/attack_hand(mob/user)
	if(user.get_inactive_hand() == src)
		take_one(user)
		return
	..()

/obj/item/weapon/storage/fancy/sticker_dispenser/proc/take_one(mob/user)
	var/obj/item/weapon/sticker/S = locate() in contents
	if(!S)
		to_chat(user, "<span class='notice'>\The [src] is empty.</span>")
		return
	user.put_in_hands(S)
	to_chat(user, "<span class='notice'>You take \a [S] from \the [src].</span>")
	update_icon()

// Decorative stickers: cosmetic flavour, no mechanical effect beyond being stuck somewhere.
/obj/item/weapon/sticker/decorative
	name = "gold star sticker"
	desc = "A shiny gold star. Good job!"
	icon_state = "gold_star"

/obj/item/weapon/sticker/decorative/heart
	name = "heart sticker"
	desc = "A little red heart sticker."
	icon_state = "heart"

/obj/item/weapon/sticker/decorative/heart_blue
	name = "blue heart sticker"
	desc = "A little blue heart sticker."
	icon_state = "heart_blue"

/obj/item/weapon/sticker/decorative/heart_purple
	name = "purple heart sticker"
	desc = "A little purple heart sticker."
	icon_state = "heart_purple"

/obj/item/weapon/sticker/decorative/smile
	name = "smiley sticker"
	desc = "A cheerful smiling face."
	icon_state = "smile"

/obj/item/weapon/sticker/decorative/frown
	name = "frowny sticker"
	desc = "A disappointed little face."
	icon_state = "frown"

/obj/item/weapon/sticker/decorative/skull
	name = "skull sticker"
	desc = "A grinning skull. Spooky."
	icon_state = "skull"

/obj/item/weapon/sticker/decorative/no
	name = "no sticker"
	desc = "A big red circle-slash. Means no."
	icon_state = "no"

/obj/item/weapon/sticker/decorative/arrow_left
	name = "left arrow sticker"
	desc = "An arrow, pointing left."
	icon_state = "arrow_left"

/obj/item/weapon/sticker/decorative/arrow_right
	name = "right arrow sticker"
	desc = "An arrow, pointing right."
	icon_state = "arrow_right"

/obj/item/weapon/sticker/decorative/moon
	name = "moon sticker"
	desc = "A pale crescent moon."
	icon_state = "moon"

/obj/item/weapon/sticker/decorative/sun
	name = "sun sticker"
	desc = "A bright little sun."
	icon_state = "sun"

/obj/item/weapon/sticker/decorative/cloud
	name = "cloud sticker"
	desc = "A soft fluffy cloud."
	icon_state = "cloud"

/obj/item/weapon/sticker/decorative/lightning
	name = "lightning bolt sticker"
	desc = "A jagged bolt of lightning."
	icon_state = "lightning"

/obj/item/weapon/sticker/decorative/rainbow
	name = "rainbow sticker"
	desc = "A cheerful little rainbow."
	icon_state = "rainbow"

/obj/item/weapon/sticker/decorative/banana
	name = "banana sticker"
	desc = "A curved yellow banana."
	icon_state = "banana"

/obj/item/weapon/sticker/decorative/clover
	name = "clover sticker"
	desc = "A four-leaf clover, for luck."
	icon_state = "clover"

/obj/item/weapon/sticker/decorative/bee
	name = "bee sticker"
	desc = "A fuzzy little bee."
	icon_state = "bee"

/obj/item/weapon/sticker/decorative/butterfly
	name = "butterfly sticker"
	desc = "A butterfly with colourful wings."
	icon_state = "butterfly"

/obj/item/weapon/sticker/decorative/fish
	name = "fish sticker"
	desc = "A little blue fish."
	icon_state = "fish"

/obj/item/weapon/sticker/decorative/flower
	name = "flower sticker"
	desc = "A five-petaled flower."
	icon_state = "flower"

/obj/item/weapon/sticker/decorative/flame
	name = "flame sticker"
	desc = "A flickering little flame."
	icon_state = "flame"

/obj/item/weapon/sticker/decorative/rocket
	name = "rocket sticker"
	desc = "A rocket, blasting off."
	icon_state = "rocket"

/obj/item/weapon/sticker/decorative/music
	name = "music note sticker"
	desc = "A single musical note."
	icon_state = "music"

/obj/item/weapon/sticker/decorative/nt
	name = "NT logo sticker"
	desc = "A small Nanotrasen logo sticker."
	icon_state = "nt"

/obj/item/weapon/sticker/decorative/googly
	name = "googly eye sticker"
	desc = "A single googly eye. Put it on everything."
	icon_state = "googly"

/obj/item/weapon/sticker/decorative/googly_angry
	name = "angry googly eye sticker"
	desc = "A googly eye with an angry red tint."
	icon_state = "googly_angry"

/obj/item/weapon/sticker/decorative/sparkle
	name = "sparkle sticker"
	desc = "A small glittering sparkle."
	icon_state = "sparkle"
