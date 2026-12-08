/*
	NPC memory: the little that changes later behaviour.

	- Objects that could not be reached (or kept failing) are blacklisted for a while, so a
	  unit does not retry the same dead end every think.
	- Turfs the unit has already worked are remembered so exploration does not loop.

	Keys are the atoms themselves. Entries are dropped when the atom is gone or the time
	expires, so the lists stay small in a round.
*/

/datum/npc_memory
	/// atom -> world.time after which it may be retried
	var/list/blacklist = list()
	/// turf -> world.time of the last visit
	var/list/visited = list()

/datum/npc_memory/Destroy()
	blacklist = null
	visited = null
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
	// The set is only a "do not explore back here" hint; old entries are not worth the
	// list growth on a multi-hour round.
	if(length(visited) > NPC_VISITED_LIMIT)
		var/drop = round(length(visited) / 2)
		var/i = 0
		for(var/turf/old in visited)
			visited -= old
			if(++i >= drop)
				break
