// A unit picks an intent when it has none and works the current one one step per think.

/datum/npc_intent
	var/kind
	var/atom/target
	var/label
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
