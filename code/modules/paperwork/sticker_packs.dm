/*
 * Sticker pack: a dispenser of assorted decorative stickers.
 */

/obj/item/weapon/storage/fancy/sticker_dispenser/sticker_pack
	name = "sticker pack"
	desc = "A pack of assorted decorative stickers."
	icon_state = "sticker_pack"
	full_icon_state = "sticker_pack"
	empty_icon_state = "sticker_pack_empty"
	storage_slots = 10
	can_only_hold = list("/obj/item/weapon/sticker/decorative")

/obj/item/weapon/storage/fancy/sticker_dispenser/sticker_pack/New()
	..()
	for(var/i in 1 to storage_slots)
		var/sticker_type = pick(subtypesof(/obj/item/weapon/sticker/decorative))
		new sticker_type(src)
	update_icon()
