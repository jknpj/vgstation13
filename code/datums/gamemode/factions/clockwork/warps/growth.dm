var/global/list/clockwork_growth_counts = list()

/mob/proc/clockwork_growth_cap_lifted()
	return FALSE

/proc/clockwork_growth_allowed(area/A)
	if(!A)
		return FALSE
	if((clockwork_growth_counts[A] || 0) < CLOCK_GROWTH_MAX_PER_AREA)
		return TRUE
	if(A.area_turfs)
		for(var/turf/T in A.area_turfs)
			for(var/mob/M in T)
				if(M.clockwork_growth_cap_lifted())
					return TRUE
	return FALSE

/proc/clockwork_growth_record(area/A)
	if(!A)
		return
	clockwork_growth_counts[A] = (clockwork_growth_counts[A] || 0) + 1
	clockwork_brass_fraction(A)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.ensure_clockwork_claim_listener()
		update_clockwork_claim(A)
