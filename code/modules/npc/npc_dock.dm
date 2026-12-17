/*
	Recharge dock for NPC units.

	The station's recharge station deliberately ejects a cyborg with no client
	(`process_occupant()`: "no more borgs suiciding in recharge stations to ruin them"),
	so a client-less unit can never charge there. This subtype adds a dock that charges
	NPC units and keeps the base station's behaviour for everyone else -- including
	ejecting a client-less borg that is not an NPC unit, exactly like upstream.

	Nothing in the base station is patched: only `process_occupant()` is overridden here.
*/

/obj/machinery/recharge_station/npc_dock
	name = "autonomous unit dock"
	desc = "A recharging cradle with a service port for autonomous units. It will charge a unit with no crewmember wired in."
	icon_state = "borgcharger0"
	/// TRUE when the dock was created by the NPC spawn proc rather than placed by an admin.
	var/spawned_by_npc = FALSE

/obj/machinery/recharge_station/npc_dock/New()
	. = ..()
	for(var/obj/item/weapon/circuitboard/CB in component_parts)
		component_parts -= CB
		qdel(CB)
	component_parts.Add(new /obj/item/weapon/circuitboard/npc_dock(src))
	RefreshParts()
	if(!(src in npc_docks))
		npc_docks.Add(src)

/obj/machinery/recharge_station/npc_dock/Destroy()
	npc_docks -= src
	return ..()

/obj/machinery/recharge_station/npc_dock/process_occupant()
	if(istype(occupant, /mob/living/silicon/robot/npc_unit))
		var/mob/living/silicon/robot/npc_unit/R = occupant
		if(R.stat)
			go_out()
			return
		restock_modules()
		charge_cell(occupant.get_cell())
		return
	// Everyone else keeps the upstream behaviour: humans go to the autoborger, a
	// client-less borg is ejected.
	return ..()

/// Ensures the dock is anchored and ready for a unit.
/obj/machinery/recharge_station/npc_dock/proc/prepare()
	anchored = TRUE
	state = NPC_DOCK_STATE_WELDED
	return TRUE

/obj/item/weapon/circuitboard/npc_dock
	name = "Circuit Board (Autonomous Unit Dock)"
	desc = "A circuit board used to run a recharging cradle for autonomous cyborg units."
	build_path = /obj/machinery/recharge_station/npc_dock
	board_type = MACHINE
	origin_tech = Tc_POWERSTORAGE + "=4;" + Tc_PROGRAMMING + "=4"
	req_components = list(
		/obj/item/weapon/stock_parts/capacitor = 2,
		/obj/item/weapon/stock_parts/manipulator = 1,
		/obj/item/weapon/stock_parts/matter_bin = 1,
	)
