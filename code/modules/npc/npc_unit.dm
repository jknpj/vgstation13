/*
	The NPC unit body: a regular cyborg chassis with no client and no MMI.

	Everything about it is a normal borg: laws, AI link, module, components, damage,
	robotics console, emag. The only additions are the brain reference, the recharge dock
	it was assigned, and one examine line that says what it is.
*/

/mob/living/silicon/robot/npc_unit
	/// Brain driving this chassis.
	var/npc_brain = null // /datum/npc_borg_brain (declared later; kept untyped to allow the cycle)
	/// Recharge dock assigned at spawn.
	var/obj/machinery/recharge_station/npc_dock/npc_dock = null
	/// Why the last `npc_act` on an object was refused, and its structured code.
	var/npc_act_reason = null
	var/npc_act_code = null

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
	npc_dock = null
	npc_units -= src
	return ..()

/// Stops the brain without touching the chassis. Used by despawn and by the brain itself.
/mob/living/silicon/robot/npc_unit/proc/stop_brain()
	if(npc_brain)
		npc_brain:halt("chassis stopped")
