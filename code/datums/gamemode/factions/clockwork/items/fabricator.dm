/obj/item/device/rcd/clockwork
	name = "replica fabricator"
	icon = 'icons/obj/clockwork/items.dmi'
	icon_state = "replicafab"
	schematics = list(
		/datum/rcd_schematic/clockwork/convert,
		/datum/rcd_schematic/clockwork/brass,
		/datum/rcd_schematic/clockwork/repair,
		/datum/rcd_schematic/clockwork/awaken,
		/datum/rcd_schematic/clockwork/trap/skewer,
		/datum/rcd_schematic/clockwork/trap/steam_vent,
		/datum/rcd_schematic/clockwork/trap/pressure_sensor,
		/datum/rcd_schematic/clockwork/trap/lever,
		/datum/rcd_schematic/clockwork/foundry)
	var/metal = 0
	var/metal_capacity = CLOCK_FAB_METAL_CAPACITY

/obj/item/device/rcd/clockwork/attack_self(mob/user)
	if(!user || !isclockworkservant(user))
		to_chat(user, "<span class='warning'>You cannot make sense of [src]'s controls.</span>")
		return
	return ..()

/obj/item/device/rcd/clockwork/afterattack(atom/A, mob/user)
	if(!user || !isclockworkservant(user))
		to_chat(user, "<span class='warning'>[src] refuses to respond to you.</span>")
		return 1
	return ..()

/obj/item/device/rcd/clockwork/attackby(obj/item/W, mob/user)
	if(istype(W, /obj/item/stack/sheet/metal))
		var/obj/item/stack/sheet/metal/M = W
		var/space = metal_capacity - metal
		if(space <= 0)
			to_chat(user, "<span class='warning'>[src] cannot hold any more metal.</span>")
			return TRUE
		var/amount = min(space, M.amount)
		if(amount > 0 && M.use(amount))
			metal += amount
			to_chat(user, "<span class='notice'>You feed metal into [src].</span>")
		return TRUE
	return ..()

/obj/item/device/rcd/clockwork/examine(mob/user)
	..()
	to_chat(user, metal > 0 ? "It has metal loaded." : "It has no metal loaded.")

/obj/item/device/rcd/clockwork/get_energy(mob/user)
	return metal

/obj/item/device/rcd/clockwork/use_energy(amount, mob/user)
	if(amount <= 0)
		return TRUE
	if(metal < amount)
		return FALSE
	metal -= amount
	return TRUE

/datum/rcd_schematic/clockwork
	category = "Clockwork"
	flags = RCD_SELF_COST
	energy_cost = 0

/datum/rcd_schematic/clockwork/convert
	name = "Convert"

/datum/rcd_schematic/clockwork/convert/attack(atom/A, mob/user)
	if(!A)
		return 1
	if(A.is_clockwork_dormant())
		return "it is dormant and must be awakened first."
	if(istype(A, /obj/structure/clockwork) || \
		istype(A, /turf/simulated/floor/mineral/clockwork) || \
		istype(A, /turf/simulated/wall/mineral/clockwork) || \
		istype(A, /turf/simulated/wall/r_wall/mineral/clockwork) || \
		istype(A, /obj/machinery/door/airlock/clockwork) || \
		istype(A, /obj/machinery/door/window/clockwork) || \
		istype(A, /obj/structure/window/reinforced/clockwork) || \
		istype(A, /obj/structure/window/full/reinforced/clockwork) || \
		istype(A, /obj/structure/table/reinforced/clockwork) || \
		istype(A, /obj/structure/girder/clockwork) || \
		istype(A, /obj/structure/grille/replicant) || \
		istype(A, /obj/structure/door_assembly/clockwork) || \
		istype(A, /obj/structure/windoor_assembly/clockwork) || \
		istype(A, /obj/item/weapon/table_parts/clockwork))
		return "it is already clockwork."
	var/cost = CLOCK_FAB_COST_OTHER
	if(istype(A, /obj/mecha))
		cost = CLOCK_FAB_COST_MECH
	else if(istype(A, /turf/simulated/floor))
		cost = CLOCK_FAB_COST_FLOOR
	else if(istype(A, /turf/simulated/wall))
		cost = CLOCK_FAB_COST_WALL
	else if(istype(A, /obj/machinery/door/airlock))
		cost = CLOCK_FAB_COST_AIRLOCK
	else if(istype(A, /obj/structure/window) || istype(A, /obj/machinery/door/window))
		cost = CLOCK_FAB_COST_WINDOW
	else if(!is_type_in_list(A, list(/obj/structure/table, /obj/structure/girder, /obj/structure/grille, /obj/structure/door_assembly, /obj/structure/windoor_assembly, /obj/item/weapon/table_parts, /obj/structure/clock)))
		return "it cannot be converted."
	if(!clockwork_conversion_allowed(A))
		return "it cannot be converted."
	if(master.get_energy(user) < cost)
		return "it needs more metal."
	var/turf/T = get_turf(A)
	var/target_name = A.name
	var/old_type = A.type
	var/converted = FALSE
	if(isturf(A))
		var/turf/TA = A
		var/tx = TA.x
		var/ty = TA.y
		var/tz = TA.z
		TA.clockworkify()
		var/turf/after = locate(tx, ty, tz)
		converted = after && after.type != old_type
	else if(isobj(A))
		var/obj/OA = A
		var/convert_result = OA.clockwork_convert()
		converted = convert_result || QDELETED(OA) || OA.type != old_type
	if(!converted)
		return "it cannot be converted."
	user.visible_message("<span class='notice'>[user] converts [target_name] with [master].</span>", "<span class='notice'>You convert [target_name] with [master].</span>")
	master.use_energy(cost, user)
	playsound(T, 'sound/items/Deconstruct.ogg', 50, TRUE)
	return 0

/datum/rcd_schematic/clockwork/brass
	name = "Brass from Metal"

/datum/rcd_schematic/clockwork/brass/attack(atom/A, mob/user)
	if(master.get_energy(user) < CLOCK_FAB_METAL_PER_BRASS)
		return "it needs more metal."
	if(!master.use_energy(CLOCK_FAB_METAL_PER_BRASS, user))
		return "it needs more metal."
	var/turf/T = get_turf(user) || get_turf(A)
	new /obj/item/stack/sheet/brass(T)
	playsound(T, 'sound/items/Deconstruct.ogg', 50, TRUE)
	return 0

/datum/rcd_schematic/clockwork/repair
	name = "Repair"

/datum/rcd_schematic/clockwork/repair/attack(atom/A, mob/user)
	var/healed = FALSE
	if(istype(A, /obj/structure/clockwork))
		var/obj/structure/clockwork/C = A
		if(C.health >= C.maxHealth)
			return "it is already at full strength."
		if(master.get_energy(user) < CLOCK_FAB_REPAIR_COST)
			return "it needs more metal."
		C.health = min(C.maxHealth, C.health + CLOCK_FAB_REPAIR_AMOUNT)
		healed = TRUE
	else if(istype(A, /mob/living/simple_animal/hostile/clockwork))
		var/mob/living/simple_animal/hostile/clockwork/M = A
		if(M.health >= M.maxHealth)
			return "it is already at full strength."
		if(master.get_energy(user) < CLOCK_FAB_REPAIR_COST)
			return "it needs more metal."
		M.health = min(M.maxHealth, M.health + CLOCK_FAB_REPAIR_AMOUNT)
		healed = TRUE
	else
		return "it cannot be repaired."
	if(!healed)
		return 1
	master.use_energy(CLOCK_FAB_REPAIR_COST, user)
	playsound(get_turf(A), 'sound/machines/click.ogg', 50, TRUE)
	return 0

/datum/rcd_schematic/clockwork/awaken
	name = "Awaken Brass"

/datum/rcd_schematic/clockwork/awaken/attack(atom/A, mob/user)
	if(!A || !A.is_clockwork_dormant())
		return "there is nothing dormant here."
	if(master.get_energy(user) < CLOCK_FAB_COST_AWAKEN)
		return "it needs more metal."
	if(!A.clockwork_awaken())
		return "there is nothing dormant here."
	master.use_energy(CLOCK_FAB_COST_AWAKEN, user)
	playsound(get_turf(A), 'sound/machines/click.ogg', 50, TRUE)
	user.visible_message("<span class='notice'>[user] awakens [A] with [master].</span>", "<span class='notice'>You awaken [A] with [master].</span>")
	return 0

/datum/rcd_schematic/clockwork/trap
	name = "Brass Trap"
	var/trap_type = /obj/structure/clockwork/trap/brass_skewer

/datum/rcd_schematic/clockwork/trap/attack(atom/A, mob/user)
	if(!isturf(A))
		return "it can only be placed on a floor."
	var/reason = clockwork_structure_placement_reason(trap_type, A)
	if(reason)
		return reason
	if(master.get_energy(user) < CLOCK_FAB_COST_TRAP)
		return "it needs more metal."
	var/obj/structure/clockwork/trap/placed = new trap_type(A)
	if(!placed)
		return "it cannot be placed here."
	master.use_energy(CLOCK_FAB_COST_TRAP, user)
	playsound(A, 'sound/machines/click.ogg', 50, TRUE)
	return 0

/datum/rcd_schematic/clockwork/trap/skewer
	name = "Brass Skewer"
	trap_type = /obj/structure/clockwork/trap/brass_skewer

/datum/rcd_schematic/clockwork/trap/steam_vent
	name = "Steam Vent"
	trap_type = /obj/structure/clockwork/trap/steam_vent

/datum/rcd_schematic/clockwork/trap/pressure_sensor
	name = "Pressure Sensor"
	trap_type = /obj/structure/clockwork/trap/trigger/pressure_sensor

/datum/rcd_schematic/clockwork/trap/lever
	name = "Lever"
	trap_type = /obj/structure/clockwork/trap/trigger/lever

/datum/rcd_schematic/clockwork/foundry
	name = "Cogspider Foundry"

/datum/rcd_schematic/clockwork/foundry/attack(atom/A, mob/user)
	if(!isturf(A))
		return "it can only be placed on a floor."
	var/reason = clockwork_structure_placement_reason(/obj/machinery/mommi_spawner/clockwork, A)
	if(reason)
		return reason
	if(master.get_energy(user) < CLOCK_FOUNDRY_COST)
		return "it needs more metal."
	var/obj/machinery/mommi_spawner/clockwork/F = new(A)
	if(!F)
		return "it cannot be placed here."
	master.use_energy(CLOCK_FOUNDRY_COST, user)
	playsound(A, 'sound/machines/click.ogg', 50, TRUE)
	return 0
