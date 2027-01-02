/obj/structure/nesting_box
	name = "nesting box"
	desc = "A wooden box lined with straw. Hens like to lay in these."
	icon = 'goon/icons/obj/ranch/ranch_obj.dmi'
	icon_state = "box"
	density = FALSE
	anchored = FALSE

/obj/structure/nesting_box/proc/is_full()
	var/turf/T = get_turf(src)
	if(T.contents.len > RANCH_NEST_MAX_CONTENTS)
		return TRUE
	var/egg_count = 0
	for(var/obj/item/weapon/reagent_containers/food/snacks/egg/E in T)
		egg_count++
	return egg_count >= RANCH_NEST_MAX_EGGS

/obj/structure/nesting_box/attackby(obj/item/W, mob/user)
	if(W.is_screwdriver(user))
		W.playtoolsound(src, RANCH_SFX_VOLUME)
		anchored = !anchored
		to_chat(user, "<span class='notice'>You [anchored ? "fasten" : "unfasten"] \the [src] [anchored ? "to" : "from"] the floor.</span>")
		return TRUE
	return ..()

/obj/machinery/feed_grinder
	name = "feed grinder"
	desc = "Grinds crops, meat and seeds into bags of animal feed."
	icon = 'goon/icons/obj/ranch/ranch_obj.dmi'
	icon_state = "feed_grinder-off"
	density = TRUE
	anchored = TRUE
	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = RANCH_GRINDER_IDLE_POWER
	active_power_usage = RANCH_GRINDER_ACTIVE_POWER
	machine_flags = SCREWTOGGLE | CROWDESTROY | WRENCHMOVE | EMAGGABLE
	var/list/queue = list()
	var/datum/ranch_feed/grinding
	var/cycles = 0

/obj/machinery/feed_grinder/New()
	. = ..()
	component_parts = newlist(
		/obj/item/weapon/circuitboard/feed_grinder,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/matter_bin
	)
	RefreshParts()

/obj/machinery/feed_grinder/Destroy()
	queue = null
	grinding = null
	return ..()

/obj/machinery/feed_grinder/power_change()
	..()
	update_icon()

/obj/machinery/feed_grinder/update_icon()
	overlays.Cut()
	if(grinding && !(stat & (NOPOWER|BROKEN)))
		icon_state = "feed_grinder-on"
		var/image/tint = image(icon, src, "feed_grinder_overlay")
		tint.color = grinding.color
		overlays += tint
	else
		icon_state = "feed_grinder-off"

/obj/machinery/feed_grinder/emag_act(mob/user)
	..()
	emagged = TRUE
	to_chat(user, "<span class='warning'>You short out the hopper's filter. \The [src] will grind anything now.</span>")

/obj/machinery/feed_grinder/proc/grind(obj/item/I)
	if(queue.len >= RANCH_GRINDER_MAX_QUEUE)
		return FALSE
	queue.Add(ranch_feed_from_item(I))
	if(istype(I, /obj/item/stack))
		var/obj/item/stack/S = I
		S.use(1)
	else
		qdel(I)
	return TRUE

/obj/machinery/feed_grinder/attackby(obj/item/O, mob/user)
	if(..())
		return TRUE
	// Tools and anything else a machine normally handles must not end up as feed
	if(panel_open || O.is_screwdriver(user) || O.is_wrench(user) || O.is_multitool(user) || iscrowbar(O) || iswelder(O))
		return
	if(stat & (NOPOWER|BROKEN))
		to_chat(user, "<span class='warning'>\The [src] is dead silent and will not take anything.</span>")
		return TRUE
	if(istype(O, /obj/item/weapon/storage/bag/plants))
		var/ground = FALSE
		for(var/obj/item/weapon/reagent_containers/food/snacks/S in O.contents)
			if(!grind(S))
				break
			ground = TRUE
		if(ground)
			playsound(src, 'sound/effects/rustle3.ogg', RANCH_SFX_VOLUME, FALSE)
			to_chat(user, "<span class='notice'>You tip the contents of \the [O] into \the [src].</span>")
		else
			to_chat(user, "<span class='warning'>\The [src] has nothing to take from \the [O].</span>")
		return TRUE
	if(!emagged && !istype(O, /obj/item/weapon/reagent_containers/food/snacks) && !istype(O, /obj/item/seeds))
		to_chat(user, "<span class='warning'>\The [src] only takes food, crops and seeds.</span>")
		return TRUE
	if(O.contents.len)
		to_chat(user, "<span class='warning'>There is something inside \the [O]. Empty it out before feeding it to \the [src].</span>")
		return TRUE
	if((O.flags & (INVULNERABLE|TIMELESS)) || O.cant_drop)
		to_chat(user, "<span class='warning'>\The [O] will not come apart in \the [src].</span>")
		return TRUE
	if(queue.len >= RANCH_GRINDER_MAX_QUEUE)
		to_chat(user, "<span class='warning'>\The [src] is full. Let it finish first.</span>")
		return TRUE
	if(!istype(O, /obj/item/stack) && !user.drop_item(O, src))
		return TRUE
	user.visible_message("<span class='notice'>[user] feeds \the [O] into \the [src].</span>", "<span class='notice'>You feed \the [O] into \the [src].</span>")
	grind(O)
	return TRUE

/obj/machinery/feed_grinder/process()
	..()
	if(stat & (NOPOWER|BROKEN))
		return
	if(!grinding)
		if(!queue.len)
			use_power = MACHINE_POWER_USE_IDLE
			return
		grinding = queue[1]
		queue.Cut(1, 2)
		cycles = 0
		use_power = MACHINE_POWER_USE_ACTIVE
		update_icon()
	cycles++
	playsound(src, 'sound/machines/juicer.ogg', RANCH_GRINDER_HUM_VOLUME, TRUE)
	if(cycles < RANCH_GRINDER_CYCLES)
		return
	new /obj/item/ranch_feed_bag(get_turf(src), grinding)
	grinding = null
	playsound(src, 'sound/machines/ding.ogg', RANCH_SFX_VOLUME, TRUE)
	update_icon()

/obj/item/ranch_nametag
	name = "name tag"
	desc = "A paper tag on a string. Once a pen has written on it, an animal can wear it for life."
	icon = 'goon/icons/obj/ranch/nametag.dmi'
	icon_state = "nametag"
	w_class = W_CLASS_TINY
	var/tag_name

/obj/item/ranch_nametag/attackby(obj/item/W, mob/user)
	if(istype(W, /obj/item/weapon/pen))
		var/new_name = reject_bad_name(copytext(sanitize(input(user, "What should the tag say?", "Name tag") as text|null), 1, MAX_NAME_LEN), TRUE)
		if(!new_name || user.incapacitated() || !user.Adjacent(src))
			return TRUE
		tag_name = new_name
		name = "name tag ([tag_name])"
		icon_state = "nametag_with_name"
		to_chat(user, "<span class='notice'>You write \"[tag_name]\" on the tag.</span>")
		return TRUE
	return ..()

/obj/item/ranch_nametag/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(!proximity_flag || !istype(target, /mob/living/simple_animal/ranch))
		return FALSE
	var/mob/living/simple_animal/ranch/R = target
	if(R.stat == DEAD)
		to_chat(user, "<span class='warning'>It is too late for that.</span>")
	else if(!tag_name)
		to_chat(user, "<span class='warning'>Nothing is written on the tag yet.</span>")
	else if(R.named)
		to_chat(user, "<span class='warning'>[R] already has a name it is happy with.</span>")
	else
		user.visible_message("<span class='notice'>[user] hangs a name tag on [R].</span>", "<span class='notice'>You hang the tag on [R]. It is now [tag_name].</span>")
		R.name = tag_name
		R.real_name = tag_name
		R.named = TRUE
		R.keep_name = TRUE
		R.show_bubble(RANCH_BUBBLE_HAPPY_PLUS)
		qdel(src)
	return TRUE
