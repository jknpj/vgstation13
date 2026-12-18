/*
	The NPC unit body: a regular cyborg chassis with no client and no MMI.

	Everything about it is a normal borg: laws, AI link, module, components, damage,
	robotics console, emag. The only additions are the brain reference, the recharge dock
	it was assigned, and one examine line that says what it is.
*/

/mob/living/silicon/robot/npc_unit
	/// Brain driving this chassis.
	var/datum/npc_borg_brain/npc_brain = null
	/// Recharge dock assigned at spawn.
	var/obj/machinery/recharge_station/npc_dock/npc_dock = null
	/// Automaton control circuit installed during player robotics assembly, if any.
	var/obj/item/device/automaton_circuit/automaton_core = null
	/// Why the last `npc_act` on an object was refused, and its structured code.
	var/npc_act_reason = null
	var/npc_act_code = null
	/// Area types this unit may never enter (e.g. virology for a Medic Automaton).
	var/list/forbidden_areas = null

/// TRUE when `T` lies inside an area type listed in `forbidden_areas`.
/mob/living/silicon/robot/npc_unit/proc/area_is_forbidden(var/turf/T)
	if(!T || !length(forbidden_areas))
		return FALSE
	var/area/A = get_area(T)
	return A && is_type_in_list(A, forbidden_areas) ? TRUE : FALSE

/// The gates a client-gated interaction would have checked. Returns a refusal reason, or null.
/mob/living/silicon/robot/npc_unit/proc/npc_act_gate(var/atom/A)
	if(client)
		return "a client controls this unit"
	if(incapacitated())
		return "the unit is stunned or restrained"
	if(lockdown)
		return "the unit is locked down"
	if(!Adjacent(A))
		return "[A] is out of reach"
	return null

/mob/living/silicon/robot/npc_unit/examine(mob/user)
	. = ..()
	to_chat(user, "<span class='notice'>Its chassis carries an [NPC_UNIT_SERVICE_TAG] service tag. No crewmember is wired in.</span>")

/mob/living/silicon/robot/npc_unit/Destroy()
	QDEL_NULL(npc_brain)
	QDEL_NULL(automaton_core)
	if(!client && zone_sel)
		QDEL_NULL(zone_sel)
	forbidden_areas = null
	npc_dock = null
	npc_units -= src
	return ..()

/mob/living/silicon/robot/npc_unit/updatename(var/prefix as text)
	if(prefix)
		modtype = prefix
	braintype = "Automaton"
	var/changed_name = ""
	if(custom_name)
		custom_name = replacetext(custom_name, "{AINAME}", (connected_ai ? connected_ai.name : "AI"))
		custom_name = replacetext(custom_name, "{###}", num2text(ident))
		changed_name = custom_name
	else
		changed_name = "[modtype] [braintype]-[num2text(ident)]"
	if(connected_ai)
		to_chat(connected_ai, "<span class='notice' style=\"font-family:Courier\">Notice: unit [name] renamed to [changed_name].</span>")
	real_name = changed_name
	name = real_name
	setup_PDA()

/// Stops the brain without touching the chassis. Used by despawn and by the brain itself.
/mob/living/silicon/robot/npc_unit/proc/stop_brain()
	if(npc_brain)
		npc_brain.halt("chassis stopped")
