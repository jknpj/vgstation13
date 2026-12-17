/*
	NPC intent: one objective the unit is currently working on.

	A unit picks an intent when it has none and works the current one one step per think.
	The kinds are plain strings owned by the job that creates them; the actor only needs
	to know how to move and act, never what the objective means.
*/

/datum/npc_intent
	/// What to do ("mine", "recharge", "ride", ...). Interpreted by the job.
	var/kind
	/// What to do it to, when the objective has a target.
	var/atom/target
	/// Human-readable line for the trace.
	var/label
	/// Failed attempts on this objective.
	var/failures = 0

/datum/npc_intent/New(var/new_kind, var/atom/new_target, var/new_label)
	if(new_kind)
		kind = new_kind
	if(new_target)
		target = new_target
	if(new_label)
		label = new_label
	..()

/datum/npc_intent/Destroy()
	target = null
	return ..()
