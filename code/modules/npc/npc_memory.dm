/*
	NPC memory: the little that changes later behaviour.

	- Objects that could not be reached (or kept failing) are blacklisted for a while, so a
	  unit does not retry the same dead end every think.
	- Turfs that hurt the unit are remembered, so a patrol does not walk back into them.

	Keys are the atoms themselves. Entries are dropped when the atom is gone or the time
	expires, so the lists stay small in a round.
*/

/datum/npc_memory
	/// atom -> world.time after which it may be retried
	var/list/blacklist = list()
	/// turf -> world.time of the last visit
	var/list/visited = list()
	/// turf -> accumulated damage suffered there
	var/list/danger = list()

/datum/npc_memory/Destroy()
	blacklist = null
	visited = null
	danger = null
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

/datum/npc_memory/proc/note_unreachable(var/atom/A)
	if(!A)
		return
	blacklist[A] = world.time + NPC_BLACKLIST_TIME

/datum/npc_memory/proc/clear_blacklist(var/atom/A)
	blacklist -= A

/datum/npc_memory/proc/note_visited(var/turf/T)
	if(!T)
		return
	visited[T] = world.time

/datum/npc_memory/proc/note_damage(var/turf/T, var/amount)
	if(!T || amount <= 0)
		return
	danger[T] = (danger[T] || 0) + amount

/datum/npc_memory/proc/is_dangerous(var/turf/T)
	if(!T)
		return FALSE
	var/damage = danger[T]
	if(!damage)
		return FALSE
	// Danger fades: a turf that hurt someone ten minutes ago is not condemned forever.
	if(world.time - (visited[T] || 0) > NPC_BLACKLIST_TIME)
		danger -= T
		return FALSE
	return damage >= NPC_DANGER_THRESHOLD
