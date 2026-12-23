/*
	NPC memory: the little that changes later behaviour.

	- Objects that could not be reached (or kept failing) are blacklisted for a while, so a
	  unit does not retry the same dead end every think.

	Keys are the atoms themselves. Entries are dropped when the atom is gone or the time
	expires, so the list stays small in a round.
*/

/datum/npc_memory
	/// atom -> world.time after which it may be retried
	var/list/blacklist = list()

/datum/npc_memory/Destroy()
	blacklist = null
	return ..()

/datum/npc_memory/proc/is_blacklisted(var/atom/A)
	if(!A || A.gcDestroyed)
		return TRUE
	var/until = blacklist[A]
	if(!until)
		return FALSE
	if(world.time >= until)
		blacklist -= A
		return FALSE
	return TRUE

/// `duration` is for a caller that knows the cause will pass sooner than a dead end does.
/datum/npc_memory/proc/note_unreachable(var/atom/A, var/duration = NPC_BLACKLIST_TIME)
	if(!A)
		return
	blacklist[A] = world.time + duration

