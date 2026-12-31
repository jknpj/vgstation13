var/global/list/clockwork_stopped_moments = list()

/datum/clockwork_stopped_moment
	var/list/granted_timeless = list()
	var/finished = FALSE

/datum/clockwork_stopped_moment/New(list/mobs)
	if(mobs)
		granted_timeless = mobs
		for(var/mob/living/L in granted_timeless)
			L.register_event(/event/destroyed, src, nameof(src::on_granted_destroyed()))
			L.register_event(/event/logout, src, nameof(src::on_granted_logout()))
	clockwork_stopped_moments += src

/datum/clockwork_stopped_moment/Destroy()
	finish()
	granted_timeless = null
	return ..()

/datum/clockwork_stopped_moment/proc/on_granted_destroyed(datum/thing)
	if(granted_timeless)
		granted_timeless -= thing

/datum/clockwork_stopped_moment/proc/on_granted_logout(mob/user)
	if(!user)
		return
	user.unregister_event(/event/destroyed, src, nameof(src::on_granted_destroyed()))
	user.unregister_event(/event/logout, src, nameof(src::on_granted_logout()))
	if(user.flags & TIMELESS)
		user.flags &= ~TIMELESS
	if(granted_timeless)
		granted_timeless -= user

/datum/clockwork_stopped_moment/proc/finish()
	if(finished)
		return
	finished = TRUE
	if(granted_timeless)
		for(var/mob/living/L in granted_timeless)
			if(QDELETED(L))
				continue
			L.unregister_event(/event/destroyed, src, nameof(src::on_granted_destroyed()))
			L.unregister_event(/event/logout, src, nameof(src::on_granted_logout()))
			L.flags &= ~TIMELESS
		granted_timeless.Cut()
	clockwork_stopped_moments -= src

/proc/clockwork_stopped_moment(atom/centre)
	var/turf/centre_turf = get_turf(centre)
	if(!centre_turf)
		return FALSE
	var/list/bestowed = list()
	for(var/turf/T in circlerangeturfs(centre_turf, CLOCK_STOPPED_MOMENT_RANGE))
		for(var/mob/living/L in T)
			if(L.flags & TIMELESS)
				continue
			if(!isclockworkservant(L) && !L.is_clockwork_construct())
				continue
			L.flags |= TIMELESS
			bestowed += L
	timestop(centre, CLOCK_STOPPED_MOMENT_TIME, CLOCK_STOPPED_MOMENT_RANGE)
	var/datum/clockwork_stopped_moment/moment = new(bestowed)
	spawn(CLOCK_STOPPED_MOMENT_TIME)
		if(!QDELETED(moment))
			moment.finish()
	return TRUE
