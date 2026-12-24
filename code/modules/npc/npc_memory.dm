// NPC memory: the little that changes later behaviour.  - Objects that could not be reached are blacklisted for a while.

/datum/npc_memory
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

/datum/npc_memory/proc/note_unreachable(var/atom/A, var/duration = NPC_BLACKLIST_TIME)
	if(!A)
		return
	blacklist[A] = world.time + duration

