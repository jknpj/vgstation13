/*
	Automaton control circuit: player-buildable autonomous borg core.

	Inserted into a completed robot endoskeleton (/obj/item/robot_parts/robot_suit) in
	place of an MMI or positronic brain, bringing the chassis online as an idle
	Automaton (/mob/living/silicon/robot/npc_unit) ready for job assignment via the
	Autonomous Unit Control console.
*/

/// Returns the number of live (non-deleted) NPC units currently in the world.
/proc/npc_live_unit_count()
	var/count = 0
	for(var/mob/living/silicon/robot/npc_unit/U in npc_units)
		if(!U.gcDestroyed)
			count++
	return count

/obj/item/device/automaton_circuit
	name = "automaton control circuit"
	desc = "An autonomous logic board that installs into a completed cyborg frame in place of an MMI or positronic brain, activating it as an idle Automaton."
	icon = 'icons/obj/module.dmi'
	icon_state = "id_mod"
	item_state = "circuitboard"
	w_class = W_CLASS_SMALL
	origin_tech = Tc_PROGRAMMING + "=4;" + Tc_MATERIALS + "=4;" + Tc_ENGINEERING + "=3"

/obj/item/device/automaton_circuit/preattack(atom/target, mob/user, proximity_flag)
	if(!proximity_flag || !istype(target, /obj/item/robot_parts/robot_suit))
		return FALSE
	install_into_frame(target, user)
	return TRUE

/// Installs the circuit into a completed `robot_suit`, converting it into an idle Automaton.
/obj/item/device/automaton_circuit/proc/install_into_frame(var/obj/item/robot_parts/robot_suit/suit, var/mob/user)
	if(!suit || suit.gcDestroyed)
		return FALSE
	if(!suit.check_completion())
		to_chat(user, "<span class='notice'>The automaton circuit must go in after everything else!</span>")
		return FALSE
	if(!isturf(suit.loc))
		to_chat(user, "<span class='warning'>You can't put \the [src] in, the frame has to be standing on the ground to be perfectly precise.</span>")
		return FALSE
	if(map && !map.can_have_robots)
		to_chat(user, "<span class='warning'>The station will not allow you to create oppressive mechanical minions!</span>")
		return FALSE
	if(npc_live_unit_count() >= NPC_MAX_PLAYER_UNITS)
		to_chat(user, "<span class='warning'>Station autonomous unit cap reached ([NPC_MAX_PLAYER_UNITS] active units). Decommission an existing unit before activating another.</span>")
		return FALSE
	if(user && loc == user && !user.drop_item(src))
		return FALSE

	var/turf/T = get_turf(suit)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	if(!U)
		return FALSE

	U.invisibility = 0
	U.automaton_core = src
	U.custom_name = suit.created_name
	U.updatename("Default")
	U.job = "Cyborg"
	if(suit.chest && suit.chest.extension)
		U.component_extension = suit.chest.extension
		U.upgrade_components()
	var/datum/robot_component/cell_component = U.components["power cell"]
	if(cell_component && suit.chest && suit.chest.cell)
		QDEL_NULL(cell_component.wrapped)
		cell_component.wrapped = suit.chest.cell
		cell_component.installed = COMPONENT_INSTALLED
		suit.chest.cell.forceMove(U)
		suit.chest.cell = null
	forceMove(U)

	for(var/obj/machinery/recharge_station/npc_dock/D in npc_docks)
		if(!D.gcDestroyed && D.z == U.z)
			U.npc_dock = D
			break

	var/datum/npc_borg_brain/B = new(U, null)
	U.npc_brain = B
	if(!(U in npc_units))
		npc_units.Add(U)
	npc_last_spawned = U
	if(!B.start())
		npc_units -= U
		if(npc_last_spawned == U)
			npc_last_spawned = null
		qdel(U)
		return FALSE

	to_chat(user, "<span class='notice'>You install \the [src] into \the [suit], activating [U.name] in idle mode. Use an Autonomous Unit Control console to assign a job.</span>")
	log_game("[NPC_TRACE_PREFIX] [user ? key_name(user) : "unknown"] assembled Automaton [U.name] at ([U.x],[U.y],[U.z]).")
	qdel(suit)
	return TRUE
