// Stuck bug stickers; multitool.dm's proximity detector scans this list.
var/global/list/active_bug_stickers = list()

/obj/item/device/radio/bug_sticker
	name = "radio"
	desc = "A compact subspace transmitter, no larger than a fingernail."
	w_class = W_CLASS_TINY
	listening = FALSE
	freerange = TRUE
	var/obj/item/weapon/sticker/bug/owner_sticker

/obj/item/device/radio/bug_sticker/New()
	..()
	set_frequency(BUG_FREQ)

// Anchored on a turf while stuck; a trash bag could otherwise scoop it up.
/obj/item/device/radio/bug_sticker/can_be_stored(var/obj/item/weapon/storage/S)
	return FALSE

// Destroying the radio takes the whole bug with it.
/obj/item/device/radio/bug_sticker/ex_act(severity)
	if(owner_sticker)
		qdel(owner_sticker)
	else
		qdel(src)

// Symmetric to the sticker's own Destroy(): if the radio dies some other way, don't leave the sticker
// pointing at a deleted radio.
/obj/item/device/radio/bug_sticker/Destroy()
	if(owner_sticker)
		owner_sticker.internal_radio = null
		owner_sticker = null
	return ..()

// A forged href could otherwise reach the radio's inherited Topic() and flip it into a speaker.
/obj/item/device/radio/bug_sticker/Topic(href, href_list)
	listening = FALSE
	return 1

/obj/item/device/radio/bug_sticker/detective/New()
	..()
	set_frequency(SEC_FREQ)

/obj/item/device/radio/bug_sticker/detective/set_frequency(new_frequency)
	return ..(SEC_FREQ)

var/global/list/bug_sticker_disguises

/proc/get_bug_sticker_disguises()
	if(!bug_sticker_disguises)
		bug_sticker_disguises = list()
		for(var/t in typesof(/obj/item/weapon/sticker/decorative))
			var/obj/item/weapon/sticker/decorative/D = t
			bug_sticker_disguises[initial(D.name)] = t
	return bug_sticker_disguises

/proc/describe_bug_location(atom/A)
	if(ismob(A))
		return key_name(A)
	return "[A] ([formatJumpTo(get_turf(A))])"

/obj/item/weapon/sticker/bug
	name = "gold star sticker"
	desc = "A shiny gold star. Good job!"
	icon_state = "gold_star"
	var/internal_radio_type = /obj/item/device/radio/bug_sticker
	var/obj/item/device/radio/bug_sticker/internal_radio
	var/powered_on = TRUE

/obj/item/weapon/sticker/bug/New()
	..()
	internal_radio = new internal_radio_type(src)
	internal_radio.owner_sticker = src

// Detach first, while the radio still exists for on_unstuck(). Clear the radio's back-reference before qdel-ing
// it, so the two don't keep each other alive via their mutual refs.
/obj/item/weapon/sticker/bug/Destroy()
	detach_from_host()
	if(internal_radio)
		internal_radio.owner_sticker = null
	QDEL_NULL(internal_radio)
	return ..()

// get_turf() can't resolve through the sticker's nullspace loc, so the radio stays anchored on stuck_to's turf instead.
/obj/item/weapon/sticker/bug/on_stuck(mob/user)
	active_bug_stickers += src
	internal_radio.anchored = TRUE
	internal_radio.invisibility = INVISIBILITY_MAXIMUM
	internal_radio.mouse_opacity = 0
	internal_radio.forceMove(get_turf(stuck_to))
	processing_objects += src
	if(ismovable(stuck_to))
		var/atom/movable/host = stuck_to
		host.register_event(/event/moved, src, nameof(src::on_host_moved()))
	update_radio_power()
	if(user)
		log_game("[key_name(user)] placed \a [src] on [describe_bug_location(stuck_to)], broadcasting on [format_frequency(internal_radio.frequency)].")

// Fallback for a host riding inside a moved container, where stuck_to itself never fires /event/moved.
/obj/item/weapon/sticker/bug/process()
	if(QDELETED(internal_radio))
		qdel(src)
		return
	if(!stuck_to)
		return
	resync_radio()

/obj/item/weapon/sticker/bug/proc/resync_radio()
	var/turf/T = get_turf(stuck_to)
	if(T && internal_radio.loc != T)
		internal_radio.forceMove(T)

/obj/item/weapon/sticker/bug/proc/on_host_moved(atom/movable/mover)
	resync_radio()

/obj/item/weapon/sticker/bug/on_unstuck(atom/host)
	active_bug_stickers -= src
	processing_objects -= src
	if(ismovable(host))
		var/atom/movable/AM = host
		AM.unregister_event(/event/moved, src, nameof(src::on_host_moved()))
	update_radio_power()

/obj/item/weapon/sticker/bug/proc/can_set_frequency()
	return TRUE

/obj/item/weapon/sticker/bug/proc/update_radio_power()
	// Null if the radio was destroyed out from under the sticker (e.g. qdel'd directly); on_unstuck() still
	// calls this while the sticker itself tears down in that case.
	if(!internal_radio)
		return
	internal_radio.broadcasting = stuck_to && powered_on

/obj/item/weapon/sticker/bug/attack_self(mob/user)
	if(stuck_to)
		return
	configure(user)

/obj/item/weapon/sticker/bug/proc/can_configure(mob/user)
	if(stuck_to || user.incapacitated())
		return FALSE
	if(user.get_active_hand() != src && user.get_inactive_hand() != src)
		return FALSE
	return user.Adjacent(src)

/obj/item/weapon/sticker/bug/proc/configure(mob/user)
	while(can_configure(user))
		var/list/options = list("Change disguise", "Toggle power ([powered_on ? "on" : "off"])")
		if(can_set_frequency())
			options += "Set frequency"
		options += "Done"
		var/choice = input(user, "Configure \the [src].", "Audio bug") as null|anything in options
		if(!can_configure(user) || !choice || choice == "Done")
			return
		switch(choice)
			if("Change disguise")
				pick_disguise(user)
			if("Set frequency")
				configure_frequency(user)
			else
				toggle_power(user)

/obj/item/weapon/sticker/bug/proc/toggle_power(mob/user)
	powered_on = !powered_on
	update_radio_power()
	to_chat(user, "<span class='notice'>You turn \the [src] [powered_on ? "on" : "off"].</span>")

/obj/item/weapon/sticker/bug/proc/configure_frequency(mob/user)
	var/new_frequency = input(user, "Set the bug's frequency (1200-1600 kHz).", "Audio bug", internal_radio.frequency) as null|num
	if(isnull(new_frequency) || !can_configure(user))
		return
	new_frequency = sanitize_frequency(new_frequency)
	internal_radio.set_frequency(new_frequency)
	to_chat(user, "<span class='notice'>You set \the [src]'s frequency to [format_frequency(internal_radio.frequency)].</span>")
	log_game("[key_name(user)] set the frequency of [src] to [format_frequency(internal_radio.frequency)].")

/obj/item/weapon/sticker/bug/proc/pick_disguise(mob/user)
	var/list/disguises = get_bug_sticker_disguises()
	var/choice = input(user, "Pick a disguise.", "Audio bug") as null|anything in disguises
	if(!choice || !can_configure(user))
		return
	var/obj/item/weapon/sticker/decorative/D = disguises[choice]
	name = initial(D.name)
	desc = initial(D.desc)
	icon_state = initial(D.icon_state)
	to_chat(user, "<span class='notice'>\The [src] now looks like \a [name].</span>")

/obj/item/weapon/sticker/bug/detective
	internal_radio_type = /obj/item/device/radio/bug_sticker/detective

/obj/item/weapon/sticker/bug/detective/can_set_frequency()
	return FALSE
