/mob/living/silicon/robot/npc_unit
	var/datum/npc_borg_brain/npc_brain = null
	var/obj/machinery/recharge_station/npc_dock/npc_dock = null
	var/obj/item/device/automaton_circuit/automaton_core = null
	var/npc_act_reason = null
	var/npc_act_code = null
	var/list/forbidden_areas = null
	var/pending_surgery_organ = null

/mob/living/silicon/robot/npc_unit/proc/area_is_forbidden(var/turf/T)
	if(!T || !length(forbidden_areas))
		return FALSE
	var/area/A = get_area(T)
	return A && is_type_in_list(A, forbidden_areas) ? TRUE : FALSE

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

/// The robot rule reads `client.view`, which a unit never has: the default view stands in for it.
/mob/living/silicon/robot/npc_unit/default_can_use_topic(src_object)
	if(client)
		return ..()
	. = shared_ui_interaction(src_object)
	if(. <= UI_DISABLED)
		return
	var/list/view_size = getviewsize(world.view)
	return (get_dist(src, src_object) <= min(view_size[1], view_size[2])) ? UI_INTERACTIVE : UI_DISABLED

/// Deployed by an admin to fill a job, not built by the crew.
/mob/living/silicon/robot/npc_unit/proc/is_filler()
	return !automaton_core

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

/mob/living/silicon/robot/npc_unit/proc/stop_brain()
	if(npc_brain)
		npc_brain.halt("chassis stopped")

/mob/living/silicon/robot/npc_unit/pick_surgery_organ(var/prompt, var/list/choices)
	if(pending_surgery_organ && (pending_surgery_organ in choices))
		return pending_surgery_organ
	return null

/mob/living/silicon/robot/npc_unit/updateicon(var/overlay_layer = ABOVE_LIGHTING_LAYER, var/overlay_plane = ABOVE_LIGHTING_PLANE)
	. = ..()
	if(!stat && get_cell() && eyes && !client)
		overlays -= eyes
		eyes.color = NPC_AUTOMATON_EYE_COLOR
		overlays += eyes
