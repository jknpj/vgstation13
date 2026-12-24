/*
 * Audio bug sticker: disguised as a random decorative sticker. Its internal radio reuses the station
 * radio's own microphone behaviour (broadcasting + HEAR, see radio.dm's Hear()/talk_into()): once stuck,
 * speech near its host reaches it the same way it would reach a dropped headset, and gets rebroadcast on
 * the chosen frequency. It never listens for incoming traffic, so it can't act as a speaker.
 */

/obj/item/device/radio/bug_sticker
	name = "radio"
	desc = "A tiny radio transmitter."
	w_class = W_CLASS_TINY
	broadcasting = TRUE
	listening = FALSE
	freerange = TRUE

// Sealed inside the sticker: nothing short of destroying the sticker should reach it directly.
/obj/item/device/radio/bug_sticker/attackby(obj/item/W, mob/user)
	return

/obj/item/device/radio/bug_sticker/detective/New()
	..()
	set_frequency(SEC_FREQ)

/obj/item/device/radio/bug_sticker/detective/set_frequency(new_frequency)
	return ..(SEC_FREQ)

var/global/list/bug_sticker_disguises

/proc/get_bug_sticker_disguises()
	if(!bug_sticker_disguises)
		bug_sticker_disguises = list()
		for(var/t in subtypesof(/obj/item/weapon/sticker/decorative))
			var/obj/item/weapon/sticker/decorative/D = t
			bug_sticker_disguises[initial(D.name)] = t
	return bug_sticker_disguises

/obj/item/weapon/sticker/bug
	name = "gold star sticker"
	desc = "A shiny gold star. Good job!"
	icon_state = "gold_star"
	var/internal_radio_type = /obj/item/device/radio/bug_sticker
	var/obj/item/device/radio/bug_sticker/internal_radio

/obj/item/weapon/sticker/bug/New()
	..()
	internal_radio = new internal_radio_type(src)

/obj/item/weapon/sticker/bug/Destroy()
	QDEL_NULL(internal_radio)
	return ..()

/obj/item/weapon/sticker/bug/proc/can_set_frequency()
	return TRUE

/obj/item/weapon/sticker/bug/attack_self(mob/user)
	if(stuck_to)
		return
	configure(user)

/obj/item/weapon/sticker/bug/proc/configure(mob/user)
	while(user.Adjacent(src) && !stuck_to)
		var/list/options = list("Change disguise", "Toggle power ([internal_radio.on ? "on" : "off"])")
		if(can_set_frequency())
			options += "Set frequency"
		options += "Done"
		var/choice = input(user, "Configure \the [src].", "Audio bug") as null|anything in options
		if(!choice || choice == "Done")
			return
		switch(choice)
			if("Change disguise")
				pick_disguise(user)
			if("Set frequency")
				configure_frequency(user)
			else
				toggle_power(user)

/obj/item/weapon/sticker/bug/proc/toggle_power(mob/user)
	internal_radio.on = !internal_radio.on
	to_chat(user, "<span class='notice'>You turn \the [src] [internal_radio.on ? "on" : "off"].</span>")

/obj/item/weapon/sticker/bug/proc/configure_frequency(mob/user)
	var/new_frequency = input(user, "Set the bug's frequency (1200-1600 kHz).", "Audio bug", internal_radio.frequency) as null|num
	if(isnull(new_frequency) || !user.Adjacent(src))
		return
	new_frequency = sanitize_frequency(new_frequency, internal_radio.maxf)
	internal_radio.set_frequency(new_frequency)
	to_chat(user, "<span class='notice'>You set \the [src]'s frequency to [format_frequency(internal_radio.frequency)].</span>")
	log_bug_sticker(user, "set the frequency of [src] to [format_frequency(internal_radio.frequency)]")

/obj/item/weapon/sticker/bug/proc/pick_disguise(mob/user)
	var/list/disguises = get_bug_sticker_disguises()
	var/choice = input(user, "Pick a disguise.", "Audio bug") as null|anything in disguises
	if(!choice || !user.Adjacent(src))
		return
	var/obj/item/weapon/sticker/decorative/D = disguises[choice]
	name = initial(D.name)
	desc = initial(D.desc)
	icon_state = initial(D.icon_state)
	to_chat(user, "<span class='notice'>\The [src] now looks like \a [name].</span>")

/obj/item/weapon/sticker/bug/stick_to(atom/target, mob/user, click_parameters)
	..()
	if(stuck_to)
		log_bug_sticker(user, "placed [src] on [key_name(target)], broadcasting on [format_frequency(internal_radio.frequency)]")

/obj/item/weapon/sticker/bug/proc/log_bug_sticker(mob/user, text)
	if(!user)
		return
	log_game("[key_name_admin(user)] [text].")

/obj/item/weapon/sticker/bug/detective
	internal_radio_type = /obj/item/device/radio/bug_sticker/detective

/obj/item/weapon/sticker/bug/detective/can_set_frequency()
	return FALSE
