// It never moves the body itself; it asks the actor.

/datum/npc_borg_job
	var/datum/npc_borg_brain/brain
	var/mob/living/silicon/robot/npc_unit/body
	var/job_id = null
	var/job_name = "Idle"
	var/job_desc = "No job assigned."
	var/required_module_name = null

/datum/npc_borg_job/New(var/datum/npc_borg_brain/new_brain)
	brain = new_brain
	if(brain)
		body = brain.body
	..()

/datum/npc_borg_job/Destroy()
	brain = null
	body = null
	return ..()

/datum/npc_borg_job/proc/work()
	return

/datum/npc_borg_job/proc/stopped()
	return !brain || brain.halted || !body || body.gcDestroyed

/datum/npc_borg_job/proc/trace_job()
	return "idle"

/datum/npc_borg_job/proc/trace_phase()
	return "-"

/datum/npc_borg_job/proc/at_recharge_area()
	return TRUE

/datum/npc_borg_job/proc/route_to_recharge()
	return

/// TRUE when a unit standing still on this tile holds a choke other units must pass: a one-wide passage by default.
/datum/npc_borg_job/proc/is_choke(var/turf/T)
	return npc_turf_one_wide_passage(T)

/// Called by the brain when the walk to the dock has no route.
/datum/npc_borg_job/proc/on_recharge_blocked()
	return FALSE

/// TRUE while the job is in the middle of something it must not walk away from to recharge.
/datum/npc_borg_job/proc/defers_recharge()
	return FALSE

/datum/npc_borg_job/proc/on_recharged()
	return

/// Human-readable reason the job cannot run here, or null when it can.
/datum/npc_borg_job/proc/deploy_check(var/turf/T)
	return "no job configured"

/datum/npc_borg_job/proc/retreat_turf()
	return body ? get_turf(body) : null

/datum/npc_borg_job/proc/return_time_ds()
	return 0

/datum/npc_borg_job/proc/home_z()
	return body ? body.z : 0

/datum/npc_borg_job/proc/home_zs()
	var/list/zs = list()
	var/hz = home_z()
	if(hz)
		zs.Add(hz)
	return zs

/datum/npc_borg_job/proc/required_module()
	return required_module_name

/datum/npc_borg_job/proc/station_job_type()
	return null

/// Called once right after the unit is deployed and its brain starts.
/datum/npc_borg_job/proc/on_deployed()
	return

/datum/npc_borg_job/proc/dig_ended(var/turf/rock, var/ok, var/turf/now, var/travel = FALSE)
	return

/datum/npc_borg_job/proc/delivery_input_turf()
	return null

/datum/npc_borg_job/proc/in_delivery_approach(var/turf/T)
	return FALSE

/proc/npc_registered_jobs()
	var/list/jobs = list()
	for(var/J in subtypesof(/datum/npc_borg_job))
		var/datum/npc_borg_job/T = J
		var/id = initial(T.job_id)
		if(!id)
			continue
		jobs[id] = T
	return jobs

/proc/npc_job_type_by_id(var/id)
	if(!istext(id))
		return null
	var/list/jobs = npc_registered_jobs()
	return jobs[id]
