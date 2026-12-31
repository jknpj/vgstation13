var/global/list/clockwork_growth_counts = list()

/mob/proc/clockwork_growth_cap_lifted()
	return FALSE

/proc/clockwork_growth_allowed(area/A)
	if(!A)
		return FALSE
	var/multiplier = clockwork_nezbere_growth_multiplier(A)
	if(!multiplier || multiplier < 1)
		multiplier = 1
	if((clockwork_growth_counts[A] || 0) >= CLOCK_GROWTH_MAX_PER_AREA && multiplier <= 1)
		var/lifted = FALSE
		if(A.area_turfs)
			for(var/turf/T in A.area_turfs)
				for(var/mob/M in T)
					if(M.clockwork_growth_cap_lifted())
						lifted = TRUE
						break
				if(lifted)
					break
		if(!lifted)
			return FALSE
#ifdef CLOCKWORK_W6_BODIES
	if(clockwork_hour_active(A))
		multiplier *= CLOCK_HOUR_GROWTH_MULT
#endif
	return multiplier

/proc/clockwork_growth_record(area/A)
	if(!A)
		return
	clockwork_growth_counts[A] = (clockwork_growth_counts[A] || 0) + 1
	if(!A.clockwork_claim_initialized)
		clockwork_claim_init_area(A)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		if(A.clockwork_brass_fraction != A.clockwork_brass_announced_fraction)
			A.clockwork_brass_announced_fraction = A.clockwork_brass_fraction
			INVOKE_EVENT(faction, /event/clockwork_brass_changed, "A" = A)
		clockwork_claim_refresh(A)
