/*
 * Award ribbons: stick to a mob or an object and add a name prefix until the ribbon comes off.
 * vg has no existing name-prefix system (only the label suffix in handlabeler.dm), so this is a small,
 * self-contained one: sticker_name_prefix is cut back out of name before being replaced or cleared, the
 * same way /atom/proc/remove_label() cuts its suffix back out in handlabeler.dm. It lives on /atom (like
 * labeled) rather than /mob/living, since a ribbon can stick to a plain object too; a prefix and a label
 * suffix don't collide since one is glued to the front of name and the other to the back.
 */

/atom/var/sticker_name_prefix = ""
/atom/var/obj/item/weapon/sticker/ribbon/sticker_ribbon

/atom/proc/set_sticker_name_prefix(prefix)
	if(sticker_name_prefix)
		name = replacetext(name, sticker_name_prefix, "")
	sticker_name_prefix = prefix
	if(prefix)
		name = "[prefix][name]"

/atom/proc/clear_sticker_name_prefix()
	if(sticker_name_prefix)
		name = replacetext(name, sticker_name_prefix, "")
		sticker_name_prefix = ""

/obj/item/weapon/sticker/ribbon
	name = "ribbon"
	desc = "A small award ribbon with a pin backing."
	icon_state = "ribbon"
	var/prefix = "Decorated "

/obj/item/weapon/sticker/ribbon/get_stick_refusal(atom/target, mob/user)
	. = ..()
	if(.)
		return
	if(!isliving(target) && !isobj(target))
		return "anything but a living creature or an object"

/obj/item/weapon/sticker/ribbon/stick_to(atom/target, mob/user, click_parameters)
	..()
	if(!stuck_to)
		return
	if(stuck_to.sticker_ribbon && stuck_to.sticker_ribbon != src)
		stuck_to.sticker_ribbon.fall_off()
	stuck_to.sticker_ribbon = src
	stuck_to.set_sticker_name_prefix(prefix)

/obj/item/weapon/sticker/ribbon/Destroy()
	if(stuck_to && stuck_to.sticker_ribbon == src)
		stuck_to.clear_sticker_name_prefix()
		stuck_to.sticker_ribbon = null
	return ..()

/obj/item/weapon/sticker/ribbon/first_place
	name = "1st place ribbon"
	desc = "A blue ribbon for first place."
	icon_state = "ribbon_1st"
	prefix = "1st-Place "

/obj/item/weapon/sticker/ribbon/second_place
	name = "2nd place ribbon"
	desc = "A red ribbon for second place."
	icon_state = "ribbon_2nd"
	prefix = "2nd-Place "

/obj/item/weapon/sticker/ribbon/third_place
	name = "3rd place ribbon"
	desc = "A white ribbon for third place."
	icon_state = "ribbon_3rd"
	prefix = "3rd-Place "

/obj/item/weapon/sticker/ribbon/participant
	name = "participation ribbon"
	desc = "A ribbon for showing up, which is most of the battle."
	icon_state = "ribbon_participant"
	prefix = "Participant "

/obj/item/weapon/sticker/ribbon/voted
	name = "\"I Voted!\" sticker"
	desc = "A small sticker for exercising your democratic rights."
	icon_state = "voted"
	prefix = "I Voted! "

/obj/item/weapon/storage/fancy/sticker_dispenser/ribbon_box
	name = "ribbon box"
	desc = "A box of assorted award ribbons."
	icon_state = "ribbon_box"
	full_icon_state = "ribbon_box"
	empty_icon_state = "ribbon_box"
	storage_slots = 12
	can_only_hold = list("/obj/item/weapon/sticker/ribbon")

/obj/item/weapon/storage/fancy/sticker_dispenser/ribbon_box/New()
	..()
	for(var/i in 1 to storage_slots)
		var/ribbon_type = pick(subtypesof(/obj/item/weapon/sticker/ribbon))
		new ribbon_type(src)
	update_icon()
