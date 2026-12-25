#define STICKER_ART_HALFSIZE 7

#define STICKER_MAX_PER_HOST 8

/atom/var/list/stuck_stickers

// Lets heat sources skip walking turf contents when nothing anywhere is stuck.
var/global/stuck_sticker_count = 0

// Generic "stickable" layer: any /obj/item/weapon that ends up in stuck_stickers (plain stickers, and
// glued paperwork) uses these vars and procs, so the attach/detach/removal machinery isn't duplicated
// per type. Scoped to /obj/item/weapon rather than /obj/item: /obj/item/stickybomb already has its own,
// unrelated stuck_to/stick_to/unstick under plain /obj/item.
/obj/item/weapon/var/atom/stuck_to

// Whether a destructive removal (acetone, fire/heat) deletes this item outright, like a plain sticker,
// or just frees it. Glued paperwork turns this off: dissolving the glue shouldn't destroy the paper.
/obj/item/weapon/var/unstick_destroys = TRUE

// How far from the clicked pixel a stuck item's art is allowed to drift. Paperwork draws itself at half
// scale, so it needs a tighter clamp than a plain sticker to keep the shrunk art inside the host's icon.
/obj/item/weapon/var/stick_art_halfsize = STICKER_ART_HALFSIZE

// Whether this item stays clickable (mouse_opacity > 0) while stuck, instead of just being decoration.
/obj/item/weapon/proc/stuck_is_clickable()
	return FALSE

// A stuck item is in nullspace, so range checks have to use its host instead.
/obj/item/weapon/Adjacent(atom/neighbor, recurse = 1)
	if(stuck_to)
		return stuck_to.Adjacent(neighbor)
	return ..()

// The temp-glue timer must not silently free a stuck item; it stays stuck until peeled, dissolved, or burned.
/obj/item/weapon/unglue()
	if(stuck_to)
		return 0
	return ..()

/obj/item/weapon/proc/on_stuck(mob/user)
	return

/obj/item/weapon/proc/on_unstuck(atom/host)
	return

// Nullspace, not the host's contents: containers dump contents when opened, and storage would count this as an item.
/obj/item/weapon/proc/detach_from_host()
	if(!stuck_to)
		return
	var/atom/host = stuck_to
	stuck_to = null
	host.sticker_vis_remove(src)
	host.sticker_loses_keep_together(src)
	LAZYREMOVE(host.stuck_stickers, src)
	host.unregister_event(/event/destroyed, src, nameof(src::on_host_destroyed()))
	stuck_sticker_count--
	pixel_x = initial(pixel_x)
	pixel_y = initial(pixel_y)
	blend_mode = initial(blend_mode)
	layer = initial(layer)
	vis_flags = initial(vis_flags)
	mouse_opacity = initial(mouse_opacity)
	invisibility = initial(invisibility)
	transform = null
	on_unstuck(host)

/obj/item/weapon/proc/on_host_destroyed(atom/thing)
	qdel(src)

/obj/item/weapon/proc/unstick(mob/user)
	if(!stuck_to)
		return
	detach_from_host()
	user.put_in_hands(src)

// Only ever applies to temp-glued paperwork; plain stickers use their own note/peel implementation instead.
/obj/item/weapon/proc/try_peel_glued(mob/user)
	if(!stuck_to)
		return FALSE
	if(current_glue_state != GLUE_STATE_TEMP)
		if(user)
			to_chat(user, "<span class='warning'>\The [src] is stuck fast to \the [stuck_to]. Only something that dissolves or burns through the glue will free it.</span>")
		return TRUE
	var/atom/host = stuck_to
	detach_from_host()
	unglue()
	if(user)
		user.put_in_hands(src)
		to_chat(user, "<span class='notice'>You peel \the [src] off \the [host].</span>")
		add_fingerprint(user)
	return TRUE

// Lets a glued item (paperwork) stick itself to whatever gets clicked instead of its normal click behaviour.
/obj/item/weapon/proc/attempt_glue_stick(atom/target, mob/user, click_parameters)
	if(current_glue_state == GLUE_STATE_NONE || stuck_to)
		return FALSE
	var/refusal = get_stick_refusal(target, user)
	if(refusal)
		if(user)
			to_chat(user, "<span class='warning'>\The [src] can't stick to [refusal]!</span>")
		return TRUE
	if(!user || !user.Adjacent(target))
		return TRUE
	stick_to(target, user, click_parameters)
	return TRUE

// Atoms whose type already has KEEP_TOGETHER are skipped, since removing our source would clear a flag we never added.
// Turfs are skipped entirely: KEEP_TOGETHER on a turf makes BYOND drop its vis_contents children from rendering
// outright (confirmed live, isolated from FLOAT_LAYER/blend_mode/plane - a bare color+transform marker added to a
// stuck sticker was fully invisible with KEEP_TOGETHER on the turf and rendered correctly with it off). A turf's own
// layer never changes at runtime the way a movable's does (doors opening, items being picked up), so it doesn't need
// the grouping FLOAT_LAYER normally relies on to float above a host whose layer shifts.
/atom/proc/sticker_gains_keep_together(obj/item/S)
	if(isturf(src))
		return
	if(initial(appearance_flags) & KEEP_TOGETHER)
		return
	ADD_KEEP_TOGETHER(src, "sticker_\ref[S]")

/atom/proc/sticker_loses_keep_together(obj/item/S)
	if(isturf(src))
		return
	if(initial(appearance_flags) & KEEP_TOGETHER)
		return
	REMOVE_KEEP_TOGETHER(src, "sticker_\ref[S]")

/atom/proc/sticker_vis_add(obj/item/S)
	if(ismovable(src))
		var/atom/movable/AM = src
		AM.vis_contents += S
	else if(isturf(src))
		var/turf/T = src
		T.vis_contents += S

/atom/proc/sticker_vis_remove(obj/item/S)
	if(ismovable(src))
		var/atom/movable/AM = src
		AM.vis_contents -= S
	else if(isturf(src))
		var/turf/T = src
		T.vis_contents -= S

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
	var/stick_chance_on_throw = 50

/obj/item/weapon/sticker/Destroy()
	detach_from_host()
	return ..()

/obj/item/weapon/sticker/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(istype(target, /obj/item/weapon/storage/fancy/sticker_dispenser))
		var/obj/item/weapon/storage/fancy/sticker_dispenser/D = target
		if(D.can_be_inserted(src, 1))
			return 0
		D.can_be_inserted(src, 0) // show the dispenser's own refusal (full, wrong type, ...) instead of a sticking one
		return 1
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

/obj/item/weapon/proc/get_stick_refusal(atom/target, mob/user, ignore_cap = FALSE)
	if(!target || isarea(target))
		return "that"
	if(istype(target, /obj/abstract))
		return "that"
	if(target == src)
		return "itself"
	if(istype(target, /obj/item/weapon/sticker))
		return "a sticker"
	if(istype(target, /obj/item/weapon/storage/fancy/sticker_dispenser))
		return "the dispenser"
	if(!ignore_cap && length(target.stuck_stickers) >= STICKER_MAX_PER_HOST)
		return "any more stickers"
	return null

/obj/item/weapon/proc/stick_to(atom/target, mob/user, click_parameters)
	var/px = 0
	var/py = 0
	if(click_parameters)
		var/list/pl = params2list(click_parameters)
		if(pl["icon-x"] && pl["icon-y"])
			var/max_offset = WORLD_ICON_SIZE/2 - stick_art_halfsize
			px = clamp(text2num(pl["icon-x"]) - WORLD_ICON_SIZE/2, -max_offset, max_offset)
			py = clamp(text2num(pl["icon-y"]) - WORLD_ICON_SIZE/2, -max_offset, max_offset)
	if(user && loc == user)
		cant_drop = FALSE // whatever got us stuck (e.g. glue) no longer applies once we're off in nullspace
		if(!user.drop_item(src, null, force_drop = FALSE, failmsg = TRUE))
			return
	stuck_to = target
	forceMove(null)
	LAZYADD(target.stuck_stickers, src)
	target.register_event(/event/destroyed, src, nameof(src::on_host_destroyed()))
	stuck_sticker_count++
	attach_visual(px, py)
	if(user)
		add_fingerprint(user)
	playsound(target, 'sound/items/poster_being_created.ogg', 25, 1)
	announce_stick(target, user)
	log_stick(target, user)
	on_stuck(user)

// vis_contents, not overlays: stuck_to's own update_icon() (closets, lockers, ...) wipes overlays but not vis_contents.
// FLOAT_LAYER on a vis_contents child floats it above its parent's layer rather than inheriting it outright, so it
// stays on top inside the KEEP_TOGETHER group even as stuck_to's own layer changes (doors opening, items picked up).
// Turfs don't get that KEEP_TOGETHER grouping (see sticker_gains_keep_together) but still render fine under
// FLOAT_LAYER, since a turf's own layer is never reassigned at runtime the way a movable's is.
/obj/item/weapon/proc/attach_visual(px, py)
	pixel_x = px
	pixel_y = py
	if(stuck_is_clickable())
		// BLEND_INSET_OVERLAY isn't hit-tested by the client at all (confirmed live), regardless of
		// mouse_opacity, so anything that needs to stay clickable while stuck can't use it.
		blend_mode = BLEND_DEFAULT
		mouse_opacity = initial(mouse_opacity)
	else
		blend_mode = BLEND_INSET_OVERLAY
		mouse_opacity = 0
	vis_flags |= VIS_INHERIT_PLANE
	layer = FLOAT_LAYER
	stuck_to.sticker_vis_add(src)
	stuck_to.sticker_gains_keep_together(src)

/obj/item/weapon/proc/announce_stick(atom/target, mob/user)
	if(!user)
		return
	if(ismob(target))
		var/mob/M = target
		M.visible_message("<span class='notice'>[user] sticks \a [src] onto [M].</span>", "<span class='notice'>[user] sticks \a [src] onto you!</span>")
		if(M != user)
			to_chat(user, "<span class='notice'>You stick \the [src] onto [M].</span>")
	else
		user.visible_message("<span class='notice'>[user] sticks \a [src] onto [target].</span>", "<span class='notice'>You stick \the [src] onto [target].</span>")

/obj/item/weapon/proc/log_stick(atom/target, mob/user)
	if(!user || !ismob(target))
		return
	add_logs(user, target, "stuck a sticker onto", object = name)

// throw_impact can run more than once per throw; stuck_to guards against sticking twice.
/obj/item/weapon/sticker/throw_impact(atom/hit_atom, speed, mob/user)
	. = ..()
	if(QDELETED(src) || stuck_to)
		return
	if(get_stick_refusal(hit_atom, user))
		return
	if(!prob(stick_chance_on_throw))
		return
	stick_to(hit_atom, user)

/obj/item/weapon/proc/destroy_while_stuck()
	if(!stuck_to)
		return
	qdel(src)

// Acetone splashes dissolve glue instead of deleting outright, unless unstick_destroys says otherwise
// (plain stickers, ribbons, triage tags: dissolving removes them just like fire does).
// Resets current_glue_state directly rather than going through unglue(), since that only ever clears
// GLUE_STATE_TEMP on its own - acetone has to strip GLUE_STATE_PERMA too.
/obj/item/weapon/proc/dissolve_while_stuck()
	if(unstick_destroys)
		destroy_while_stuck()
		return
	var/atom/host = stuck_to
	if(!host)
		return
	detach_from_host()
	forceMove(get_turf(host))
	current_glue_state = GLUE_STATE_NONE
	cant_drop = FALSE

/mob/living/proc/clear_stuck_stickers()
	if(!stuck_stickers)
		return
	for(var/obj/item/weapon/S in stuck_stickers.Copy())
		S.destroy_while_stuck()

// Acetone equivalent of clear_stuck_stickers(): dissolves instead of destroying.
/mob/living/proc/dissolve_stuck_stickers()
	if(!stuck_stickers)
		return
	for(var/obj/item/weapon/S in stuck_stickers.Copy())
		S.dissolve_while_stuck()

// Called every fire tick; stuck_sticker_count lets it skip walking the turf's contents when nothing anywhere is stuck.
/turf/proc/destroy_heat_stuck_stickers(temperature)
	if(!stuck_sticker_count || temperature <= T0C + 120)
		return
	if(length(stuck_stickers))
		for(var/obj/item/weapon/S in stuck_stickers.Copy())
			S.destroy_while_stuck()
	for(var/atom/movable/AM in src)
		if(length(AM.stuck_stickers))
			for(var/obj/item/weapon/S in AM.stuck_stickers.Copy())
				S.destroy_while_stuck()

/obj/item/weapon/storage/fancy/sticker_dispenser
	name = "sticker dispenser"
	icon = 'icons/obj/stickers.dmi'
	w_type = RECYK_MISC
	starting_materials = list(MAT_CARDBOARD = 50)
	var/full_icon_state = "postit_pad"
	var/empty_icon_state = "postit_pad_empty"

// Every item a dispenser holds is W_CLASS_TINY, so its weight cap just needs to match its slot count
// (the storage base default of 14 was refusing refills on a near-full 20-slot pad).
/obj/item/weapon/storage/fancy/sticker_dispenser/New()
	..()
	max_combined_w_class = storage_slots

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
	remove_from_storage(S, null)
	if(user.put_in_hands(S))
		to_chat(user, "<span class='notice'>You take \a [S] from \the [src].</span>")
	else
		to_chat(user, "<span class='notice'>\The [S] falls out of \the [src] since your hands are full.</span>")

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

#undef STICKER_ART_HALFSIZE
#undef STICKER_MAX_PER_HOST
