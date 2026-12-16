// Grated catwalks and lattices, ported from Baystation12 (code/game/objects/structures/catwalk.dm,
// lattice.dm, the corner helper in code/modules/tables/tables.dm and the icons in
// icons/obj/structures/catwalks.dmi and smoothlattice.dmi), licensed CC BY-SA 3.0.
// They are separate types: the stock catwalk and lattice are untouched.
// Art credit: icons/obj/structures/catwalks.dmi and smoothlattice.dmi are from Baystation12 dev at
// 0c2ac8c2823646981e0749d3eecd02a8a1337cd2, CC BY-SA 3.0. The lattice0 state of smoothlattice.dmi is modified
// (redrawn as the closed box shared by Bay's lattice4 and lattice8 end pieces); the rest is unchanged.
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
	mouse_opacity = 2 //Clicks anywhere on the tile hit the lattice, not the turf behind its gaps (so rods never reach the stock catwalk code through the turf)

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

//The stock catwalk and lattice code never refreshes the grated pieces around it when it is built (catwalk diagonals) or
//destroyed (nothing at all), so mixed rows would keep stale connections. The stock procs call this: a grated piece
//refreshes every catwalk and lattice around it, a stock one only the grated ones, so stock-to-stock stays as it was.
/obj/structure/proc/refresh_grated_around(turf/center)
	if(!center)
		return
	var/grated = istype(src, /obj/structure/catwalk/bay) || istype(src, /obj/structure/lattice/bay)
	var/catwalk = istype(src, /obj/structure/catwalk)
	for(var/cdir in alldirs)
		var/turf/T = get_step(center, cdir)
		if(catwalk)
			for(var/obj/structure/catwalk/C in T)
				if(grated || istype(C, /obj/structure/catwalk/bay))
					C.relativewall()
		if(cdir in cardinal)
			for(var/obj/structure/lattice/L in T)
				if(L.canSmoothWith() && (grated || istype(L, /obj/structure/lattice/bay))) //Wood foundations do not smooth
					L.relativewall()

//Called from the stock lattice's attackby: a stock lattice is cut into a grated one with wirecutters (not scissors or clippers).
//Returns TRUE if it took the tool.
/obj/structure/lattice/proc/cut_into_grated(mob/user, obj/item/C)
	if(istype(C, /obj/item/tool/wirecutters/scissors) || istype(C, /obj/item/tool/wirecutters/clippers))
		return FALSE
	var/turf/T = get_turf(src)
	to_chat(user, "<span class='notice'>You begin cutting \the [src] into a grating.</span>")
	C.playtoolsound(src, 50)
	if(do_after(user, src, 1 SECONDS) && T && loc == T && type == /obj/structure/lattice)
		C.playtoolsound(src, 50)
		user.visible_message("<span class='notice'>[user] cuts \the [src] into a grated lattice.</span>", "<span class='notice'>You cut \the [src] into a grated lattice.</span>")
		new /obj/structure/lattice/bay(T)
		qdel(src)
	return TRUE

/obj/structure/lattice/bay/attackby(obj/item/C as obj, mob/user as mob)
	if(istype(C, /obj/item/weapon/pickaxe/plasmacutter))
		to_chat(user, "<span class='notice'>Slicing [src] joints...</span>")
		C.playtoolsound(src, 80)
		new /obj/item/stack/rods(loc)
		qdel(src)
		return
	if(istype(C, /obj/item/stack/rods))
		//Same as the stock rods code, but building a grated catwalk
		var/obj/item/stack/rods/R = C
		var/turf/T = get_turf(src)
		if(!istype(T.canBuildCatwalk(R), /obj/structure/lattice)) //A catwalk is already there
			return 1
		to_chat(user, "<span class='notice'>You begin to build a catwalk.</span>")
		if(do_after(user, src, 15) && T && loc == T && !(locate(/obj/structure/catwalk) in T) && R.use(1))
			playsound(src, 'sound/weapons/Genhit.ogg', 50, 1)
			to_chat(user, "<span class='notice'>You build a catwalk!</span>")
			new /obj/structure/catwalk/bay(T)
			qdel(src)
		return 1 //The rods' afterattack would build a stock catwalk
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
	refresh_grated_around(at || get_turf(src))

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
	if(locate(/obj/structure/catwalk) in T.contents)
		to_chat(user, "There's already a catwalk here!")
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
