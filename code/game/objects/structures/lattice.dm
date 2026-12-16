// Lattice art (icons/obj/structures/smoothlattice.dmi) is from Baystation12, licensed CC BY-SA 3.0.
/obj/structure/lattice
	desc = "A lightweight support lattice."
	name = "lattice"
	icon = 'icons/obj/structures/smoothlattice.dmi'
	icon_state = "lattice0"
	density = 0
	anchored = 1.0
	layer = LATTICE_LAYER
	plane = ABOVE_PLATING_PLANE
	pass_flags_self = PASSGRILLE

	//	flags = CONDUCT

/obj/structure/lattice/canSmoothWith()
	var/static/list/smoothables = list(
		/obj/structure/lattice,
		/obj/structure/catwalk,
		/turf,
	)
	return smoothables

/obj/structure/lattice/relativewall()
	dir = SOUTH //The sprites hold one picture per side, the one that is used is the south one
	icon_state = "lattice[..()]"

/obj/structure/lattice/isSmoothableNeighbor(atom/A)
	if (istype(A, /turf/space) || istype(A, /turf/simulated/open))
		return 0

	return ..()

//Neighbours have to forget about us, the stock relativewall_neighbours needs src to still be on the map
/obj/structure/lattice/Destroy()
	var/turf/old_loc = get_turf(src)
	. = ..()
	if(old_loc)
		for(var/cdir in cardinal)
			for(var/obj/structure/lattice/L in get_step(old_loc, cdir))
				if(L.canSmoothWith()) //Wood foundations do not smooth
					L.relativewall()

/obj/structure/lattice/blob_act()
	qdel(src)

/obj/structure/lattice/ex_act(severity)
	switch(severity)
		if(1.0)
			qdel(src)
		if(2.0)
			qdel(src)

/obj/structure/lattice/attackby(obj/item/C as obj, mob/user as mob)
	if(iswelder(C))
		var/obj/item/tool/weldingtool/WeldingTool = C
		if(WeldingTool.remove_fuel(0, user))
			to_chat(user, "<span class='notice'>Slicing [src] joints...</span>")
			new/obj/item/stack/rods(loc)
			qdel(src)
	else
		var/turf/T = get_turf(src)
		T.attackby(C, user) //Attacking to the lattice will attack to the space turf

/obj/structure/lattice/wood/attackby(obj/item/C as obj, mob/user as mob)
	if(C.sharpness_flags & (CHOPWOOD|SERRATED_BLADE)) // If C is able to cut down a tree
		new/obj/item/stack/sheet/wood(loc)
		to_chat(user, "<span class='notice'>You chop the [src] apart!</span>")
		qdel(src)
	else
		var/turf/T = get_turf(src)
		T.attackby(C, user) //Attacking the wood will attack the turf underneath

/obj/structure/lattice/wood
	name = "wood foundations"
	desc = "It's a foundation, for building on."
	icon = 'icons/obj/structures.dmi'
	icon_state = "lattice-wood"
/obj/structure/lattice/wood/canSmoothWith()
	return null

//Its icon has a single state. Whatever asks it to smooth (the lattices around it, update_near_walls) has to leave it alone
/obj/structure/lattice/wood/relativewall()
	return

/obj/structure/lattice/wood/New()
	return
