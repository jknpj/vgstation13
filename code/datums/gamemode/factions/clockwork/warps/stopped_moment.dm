var/global/list/clockwork_stopped_moments = list()
var/global/list/clockwork_timeless_grants = list()

/datum/clockwork_stopped_moment
	var/list/granted_timeless = list()
	var/finished = FALSE

/datum/clockwork_stopped_moment/New(list/mobs)
	if(mobs)
		granted_timeless = mobs
		for(var/mob/living/L in granted_timeless)
			L.register_event(/event/destroyed, src, nameof(src::on_granted_destroyed()))
			var/count = clockwork_timeless_grants[L] || 0
			clockwork_timeless_grants[L] = count + 1
			if(!count)
				L.flags |= TIMELESS
	clockwork_stopped_moments += src

/datum/clockwork_stopped_moment/Destroy()
	finish()
	granted_timeless = null
	return ..()

/datum/clockwork_stopped_moment/proc/on_granted_destroyed(datum/thing)
	if(granted_timeless)
		granted_timeless -= thing
	clockwork_timeless_grants -= thing

/datum/clockwork_stopped_moment/proc/finish()
	if(finished)
		return
	finished = TRUE
	if(granted_timeless)
		for(var/mob/living/L in granted_timeless)
			if(QDELETED(L))
				continue
			L.unregister_event(/event/destroyed, src, nameof(src::on_granted_destroyed()))
			var/count = clockwork_timeless_grants[L] || 0
			if(count <= 1)
				clockwork_timeless_grants -= L
				L.flags &= ~TIMELESS
			else
				clockwork_timeless_grants[L] = count - 1
		granted_timeless.Cut()
	clockwork_stopped_moments -= src

/proc/clockwork_stopped_moment(atom/centre)
	var/turf/centre_turf = get_turf(centre)
	if(!centre_turf)
		return FALSE
	var/list/bestowed = list()
	for(var/turf/T in circlerangeturfs(centre_turf, CLOCK_STOPPED_MOMENT_RANGE))
		for(var/mob/living/L in T)
			if(!isclockworkservant(L) && !L.is_clockwork_construct())
				continue
			if((L.flags & TIMELESS) && !(L in clockwork_timeless_grants))
				continue
			bestowed += L
	timestop(centre, CLOCK_STOPPED_MOMENT_TIME, CLOCK_STOPPED_MOMENT_RANGE)
	var/datum/clockwork_stopped_moment/moment = new(bestowed)
	var/area/moment_area = get_area(centre_turf)
	var/area_name = moment_area ? moment_area.name : "unknown area"
	log_game("Clockwork Stopped Moment at ([centre_turf.x], [centre_turf.y], [centre_turf.z]) ([area_name]).")
	message_admins("Clockwork Stopped Moment at ([centre_turf.x], [centre_turf.y], [centre_turf.z]) [formatJumpTo(centre_turf)].")
	spawn()
		sleep(world.tick_lag)
		if(QDELETED(moment) || moment.finished)
			return
		sleep(CLOCK_STOPPED_MOMENT_TIME)
		if(!QDELETED(moment))
			moment.finish()
	return TRUE
