// Grated catwalks and lattices, ported from Baystation12 (code/game/objects/structures/catwalk.dm,
// lattice.dm, the corner helper in code/modules/tables/tables.dm and the icons in
// icons/obj/structures/catwalks.dmi and smoothlattice.dmi), licensed CC BY-SA 3.0.
// They are separate types: the stock catwalk and lattice are untouched.
//
// They subtype the stock ones so that everything that looks for a catwalk or a lattice (building plating, laying
// cable, space movement, support checks) treats them the same, and only what differs is overridden here.
// Grated and stock catwalks connect to each other visually, and so do the lattices.
// Players get a grated lattice by cutting a stock one with wirecutters, and a grated catwalk by using rods on it.

// The corner overlays of the catwalk sprite sheet are stored as the four dirs of a state, in this order.
var/global/list/catwalk_corner_dirs = list(NORTHWEST, SOUTHEAST, NORTHEAST, SOUTHWEST) //The corner each overlay covers
var/global/list/catwalk_overlay_dirs = list(NORTH, SOUTH, EAST, WEST) //The icon dir that holds the art for that corner

/*
 * Grated lattice
 */
/obj/structure/lattice/bay
	name = "grated lattice"
	desc = "A lightweight support lattice of open grating. A plain lattice can be cut into one with wirecutters."
	icon = 'icons/obj/structures/smoothlattice.dmi'
	icon_state = "lattice0"

/obj/structure/lattice/bay/New(loc)
	..(loc)
	icon = 'icons/obj/structures/smoothlattice.dmi' //The stock lattice sets its own icon in New

// The sprites hold one picture per side, the one that is used is the south one
/obj/structure/lattice/bay/relativewall()
	dir = SOUTH
	icon_state = "lattice[findSmoothingNeighbors()]"

/obj/structure/lattice/bay/isSmoothableNeighbor(atom/A)
	if(istype(A, /turf/space) || istype(A, /turf/simulated/open) || istype(A, /obj/structure/lattice/wood))
		return 0
	return ..()

/obj/structure/lattice/bay/Destroy()
	var/turf/old_loc = get_turf(src)
	. = ..()
	if(old_loc)
		//Rods used on a grated lattice run the stock code, which builds a stock catwalk and then deletes the lattice. Swap that catwalk for a grated one.
		var/obj/structure/catwalk/C = locate(/obj/structure/catwalk) in old_loc
		if(C && C.type == /obj/structure/catwalk)
			qdel(C)
			new /obj/structure/catwalk/bay(old_loc)

//The stock lattice and catwalk code does not refresh grated neighbours when one of them goes away (it never refreshes
//diagonals and does nothing on destroy), so mixed rows would keep stale connections. These add only that:
//stock-to-stock behaviour is unchanged.
/obj/structure/lattice/Destroy()
	var/turf/old_loc = get_turf(src)
	. = ..()
	if(!old_loc)
		return
	var/grated = istype(src, /obj/structure/lattice/bay)
	for(var/cdir in cardinal)
		for(var/obj/structure/lattice/L in get_step(old_loc, cdir))
			if(L.canSmoothWith() && (grated || istype(L, /obj/structure/lattice/bay))) //Wood foundations do not smooth
				L.relativewall()

/obj/structure/catwalk/proc/refresh_grated_around(turf/center)
	for(var/cdir in alldirs)
		var/turf/T = get_step(center, cdir)
		for(var/obj/structure/catwalk/bay/C in T)
			C.relativewall()
		if(cdir in cardinal)
			for(var/obj/structure/lattice/bay/L in T)
				L.relativewall()

/obj/structure/catwalk/relativewall_neighbours(var/at = null)
	..()
	var/turf/center = at || get_turf(src)
	if(center)
		refresh_grated_around(center)

/obj/structure/catwalk/Destroy()
	var/turf/old_loc = get_turf(src)
	. = ..()
	if(old_loc)
		refresh_grated_around(old_loc)

//A stock lattice is turned into a grated one by cutting it with wirecutters. The stock lattice does nothing with
//wirecutters (the turf below ignores them too), so this hooks the click from the tool's side.
/obj/item/tool/wirecutters/afterattack(atom/target, mob/user, proximity_flag, click_parameters)
	. = ..()
	if(proximity_flag && target && target.type == /obj/structure/lattice) //Exactly the stock one: not wood, not grated
		var/obj/structure/lattice/L = target
		var/turf/T = get_turf(L)
		to_chat(user, "<span class='notice'>You begin cutting \the [L] into a grating.</span>")
		playtoolsound(L, 50)
		if(do_after(user, L, 1 SECONDS) && L && L.loc == T && T)
			playtoolsound(L, 50)
			user.visible_message("<span class='notice'>[user] cuts \the [L] into a grated lattice.</span>", "<span class='notice'>You cut \the [L] into a grated lattice.</span>")
			new /obj/structure/lattice/bay(T)
			qdel(L)

/obj/structure/lattice/bay/attackby(obj/item/C as obj, mob/user as mob)
	if(istype(C, /obj/item/weapon/pickaxe/plasmacutter))
		to_chat(user, "<span class='notice'>Slicing [src] joints...</span>")
		C.playtoolsound(src, 80)
		new /obj/item/stack/rods(loc)
		qdel(src)
		return
	return ..() //Welders slice it, anything else goes to the turf below

/*
 * Grated catwalk
 */
/obj/structure/catwalk/bay
	name = "grated catwalk"
	desc = "A catwalk of open grating. You can see through it. Cats really don't like these things."
	icon = 'icons/obj/structures/catwalks.dmi'
	icon_state = "catwalk"

	var/hatch_open = FALSE //With a plating, the hatch hides the grate so what is below can be reached
	var/plated_tile_type //Path of the floor tile used to plate the catwalk, also what is given back
	var/plating_color //Tint of the plating frame
	var/list/connections = list("0", "0", "0", "0") //Corner states, see catwalk_corner_states()

/obj/structure/catwalk/bay/isSmoothableNeighbor(atom/A)
	return istype(A, /obj/structure/catwalk)

// Bay's connections are per corner (a corner looks at both of its sides and the diagonal), so this replaces
// the cardinal-only junction bitmask of relativewall. The neighbour test is still isSmoothableNeighbor.
/obj/structure/catwalk/bay/relativewall()
	var/list/connected_dirs = list()
	for(var/cdir in alldirs)
		var/turf/T = get_step(src, cdir)
		if(!T)
			continue
		if(isSmoothableNeighbor(T))
			connected_dirs += cdir
			continue
		for(var/atom/A in T)
			if(isSmoothableNeighbor(A))
				connected_dirs += cdir
				break
	connections = catwalk_corner_states(connected_dirs)
	update_icon()

// The stock one only wakes the four cardinal neighbours, but a corner depends on the diagonals too.
/obj/structure/catwalk/bay/relativewall_neighbours(var/at = null)
	if(!at)
		at = get_turf(src)
	if(at)
		resmooth_around(at)

//Catwalks around the turf look at it through their corners, lattices only through their sides
/obj/structure/catwalk/bay/proc/resmooth_around(turf/center)
	for(var/cdir in alldirs)
		var/turf/T = get_step(center, cdir)
		for(var/obj/structure/catwalk/C in T)
			C.relativewall()
		if(cdir in cardinal)
			for(var/obj/structure/lattice/L in T)
				if(L.canSmoothWith()) //Wood foundations do not smooth
					L.relativewall()

/obj/structure/catwalk/bay/Destroy()
	var/turf/old_loc = get_turf(src)
	. = ..()
	if(old_loc)
		resmooth_around(old_loc)

//Overlays are append-only, so the whole set is rebuilt from the state vars on each update
/obj/structure/catwalk/bay/update_icon()
	overlays.Cut()
	icon_state = ""
	dir = SOUTH //The overlays pick their art by their own dir. A rotated catwalk (map rotation, map dir edits) would turn them all
	if(!hatch_open)
		for(var/i = 1 to 4)
			overlays += image(icon = icon, icon_state = "catwalk[connections[i]]", dir = catwalk_overlay_dirs[i])
	if(plated_tile_type)
		for(var/i = 1 to 4)
			var/image/frame = image(icon = icon, icon_state = "plated[connections[i]]", dir = catwalk_overlay_dirs[i])
			frame.color = plating_color
			overlays += frame

/obj/structure/catwalk/bay/examine(mob/user)
	..()
	if(plated_tile_type)
		to_chat(user, "<span class='info'>It is plated, and its maintenance hatch is [hatch_open ? "open" : "closed"]. A crowbar opens or closes the hatch; on harm intent it pries the open plating off.</span>")

/obj/structure/catwalk/bay/ex_act(severity)
	switch(severity)
		if(1.0)
			qdel(src)
		if(2.0)
			if(prob(75))
				qdel(src)
			else
				new /obj/structure/lattice/bay(src.loc)
				qdel(src)
		if(3.0)
			if(prob(10))
				new /obj/structure/lattice/bay(src.loc)
				qdel(src)

//Gives back the rods and the plating tile. The lattice is only left where it is needed, unless the caller wants it regardless.
/obj/structure/catwalk/bay/proc/deconstruct(var/always_lattice = FALSE)
	var/turf/T = get_turf(src)
	new /obj/item/stack/rods(T, 2)
	if(always_lattice || istype(T, /turf/space) || istype(T, /turf/simulated/open))
		new /obj/structure/lattice/bay(T)
	if(plated_tile_type)
		new plated_tile_type(T)
		plated_tile_type = null
	qdel(src)

//The tint for a plating made of this tile, or null if it cannot be used to plate a catwalk
/obj/structure/catwalk/bay/proc/get_plating_color(obj/item/stack/tile/tile)
	//Most specific types first
	var/static/list/plating_colors = list(
		/obj/item/stack/tile/metal/plasteel = "#8e98a6",
		/obj/item/stack/tile/metal = "#d4d8dc",
		/obj/item/stack/tile/wood = "#a87a48",
		/obj/item/stack/tile/carpet = "#8a3c3c",
	)
	for(var/tile_path in plating_colors)
		if(istype(tile, tile_path))
			return plating_colors[tile_path]
	return null

/obj/structure/catwalk/bay/attackby(obj/item/C as obj, mob/user as mob)
	if(!C || !user)
		return 0
	if(C.is_screwdriver(user))
		to_chat(user, "<span class='notice'>You begin undoing the screws holding the catwalk together.</span>")
		C.playtoolsound(src, 80)
		if(do_after(user, src, 30) && src)
			to_chat(user, "<span class='notice'>You finish taking taking the catwalk apart.</span>")
			deconstruct(TRUE)
		return
	if(iswelder(C))
		var/obj/item/tool/weldingtool/WT = C
		to_chat(user, "<span class='notice'>You begin slicing the joints of \the [src].</span>")
		if(WT.do_weld(user, src, 3 SECONDS, 1) && src)
			to_chat(user, "<span class='notice'>You slice \the [src] apart.</span>")
			deconstruct()
		return
	if(istype(C, /obj/item/weapon/pickaxe/plasmacutter))
		to_chat(user, "<span class='notice'>You begin cutting through \the [src].</span>")
		C.playtoolsound(src, 80)
		if(do_after(user, src, 1 SECONDS) && src)
			to_chat(user, "<span class='notice'>You cut \the [src] apart.</span>")
			deconstruct()
		return
	if(iscrowbar(C))
		if(!plated_tile_type)
			to_chat(user, "<span class='warning'>\The [src] is not plated and has no hatch to open.</span>")
			return
		C.playtoolsound(src, 80)
		if(hatch_open && user.a_intent == I_HURT)
			to_chat(user, "<span class='notice'>You pry the plating off \the [src].</span>")
			new plated_tile_type(get_turf(src))
			plated_tile_type = null
			hatch_open = FALSE
			plating_color = null
			name = initial(name)
			update_icon()
			return
		hatch_open = !hatch_open
		to_chat(user, "<span class='notice'>You [hatch_open ? "open" : "close"] the maintenance hatch of \the [src].</span>")
		update_icon()
		return
	if(istype(C, /obj/item/stack/tile))
		var/obj/item/stack/tile/tile = C
		if(plated_tile_type)
			to_chat(user, "<span class='warning'>\The [src] is already plated.</span>")
			return
		var/new_color = get_plating_color(tile)
		if(!new_color)
			to_chat(user, "<span class='warning'>\The [tile] cannot be used to plate \the [src].</span>")
			return
		to_chat(user, "<span class='notice'>You start plating \the [src] with \the [tile].</span>")
		if(do_after(user, src, 1 SECONDS) && src && !plated_tile_type && tile.use(1))
			plated_tile_type = tile.type
			plating_color = new_color
			hatch_open = FALSE
			name = "plated [initial(name)]"
			playsound(src, 'sound/weapons/Genhit.ogg', 50, 1)
			to_chat(user, "<span class='notice'>You plate \the [src].</span>")
			update_icon()
		return
	if(hatch_open)
		//With the hatch open whatever is below the catwalk can be worked on
		var/turf/T = get_turf(src)
		if(T)
			T.attackby(C, user)
		return
	return ..()

// Same corner scheme as Baystation12's dirs_to_corner_states: for each of the four corners, bit 1 is set if the
// neighbour counter-clockwise of it is connected, 2 for the diagonal and 4 for the clockwise one.
/proc/catwalk_corner_states(list/dirs)
	var/list/ret = list()
	for(var/corner in catwalk_corner_dirs)
		var/state = 0
		if(corner in dirs)
			state |= 2
		if(turn(corner, 45) in dirs)
			state |= 1
		if(turn(corner, -45) in dirs)
			state |= 4
		ret += "[state]"
	return ret


/*
 * RCD schematics. Same rules and costs as the stock lattice and catwalk ones (engineering_rcd.dm), placing the grated types.
 */
/datum/rcd_grouped_schematic/lattice/bay
	name = "grated lattice"
	cost = 1

/datum/rcd_grouped_schematic/lattice/bay/build(var/atom/A, var/mob/user)
	var/turf/T = get_turf(A)
	if(!istype(T, /turf/space) && !istype(T, /turf/unsimulated/floor))
		to_chat(user, "You can only build this in space!")
		return 0
	if(linked_rcd.get_energy(user) < cost)
		to_chat(user, "The [linked_rcd] doesn't have enough charge to build a [name]!")
		return 0
	if(locate(/obj/structure/lattice) in T.contents)
		to_chat(user, "There's already a [name] here!")
		return 0
	new /obj/structure/lattice/bay(T)
	playsound(linked_rcd, 'sound/items/Deconstruct.ogg', 50, 1)
	return cost

/datum/rcd_grouped_schematic/lattice/bay/generate_html()
	var/a = "<a href='?src=\ref[linked_rcd.interface];set_schematic=[name];'>"
	return "<tr class='[linked_rcd.selected_schem==src ? "schem_selected" : "schem"]'><td>[a]<img src='grated_lattice_RCD.png'></a></td><td>[a][cost]</a></td><td>[a]0</a></td><td>[a]&emsp;</a></td></tr>"

/datum/rcd_grouped_schematic/catwalk/bay
	name = "grated catwalk"
	cost = 2

/datum/rcd_grouped_schematic/catwalk/bay/build(var/atom/A, var/mob/user)
	var/turf/T = get_turf(A)
	if(!istype(T, /turf/space) && !istype(T, /turf/unsimulated/floor))
		to_chat(user, "You can only build this in space!")
		return 0
	if(linked_rcd.get_energy(user) < cost)
		to_chat(user, "The [linked_rcd] doesn't have enough charge to build a [name]!")
		return 0
	if(locate(/obj/structure/catwalk) in T.contents)
		to_chat(user, "There's already a [name] here!")
		return 0
	var/refund = 0
	for(var/obj/structure/lattice/L in T.contents)
		qdel(L)
		refund = 1
	new /obj/structure/catwalk/bay(T)
	playsound(linked_rcd, 'sound/items/Deconstruct.ogg', 50, 1)
	return cost - refund

/datum/rcd_grouped_schematic/catwalk/bay/generate_html()
	var/a = "<a href='?src=\ref[linked_rcd.interface];set_schematic=[name];'>"
	return "<tr class='[linked_rcd.selected_schem==src ? "schem_selected" : "schem"]'><td>[a]<img src='grated_catwalk_RCD.png'></a></td><td>[a][cost]</a></td><td>[a]0</a></td><td>[a]<img src='grated_lattice_RCD.png'></a></td></tr>"
