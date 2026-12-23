/*
	NPC borg jobs: the base interface.

	A job turns the world into small objectives and executes one step per think. It never
	moves the body itself; it asks the actor. The brain owns the loop and the recharge
	interrupt, so a job only has to say where it is and how to get back to its dock.
*/

/datum/npc_borg_job
	/// Brain that owns this job.
	var/datum/npc_borg_brain/brain
	/// Chassis, cached for brevity.
	var/mob/living/silicon/robot/npc_unit/body
	/// Stable string identifier for console assignment (null on abstract base types).
	var/job_id = null
	/// Human-readable display name shown in the control console.
	var/job_name = "Idle"
	/// Short summary shown in the control console.
	var/job_desc = "No job assigned."
	/// Robot module constant required when assigning or deploying this job, or null.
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

/// One think worth of work.
/datum/npc_borg_job/proc/work()
	return

/// TRUE when the brain or body is gone or stopped. Every job step returns immediately when
/// this is set, including after a blocking call (walk, dig, drag).
/datum/npc_borg_job/proc/stopped()
	return !brain || brain.halted || !body || body.gcDestroyed

/// Job name for the trace.
/datum/npc_borg_job/proc/trace_job()
	return "idle"

/// Current phase for the trace.
/datum/npc_borg_job/proc/trace_phase()
	return "-"

/// TRUE when the body is on the z-level where its dock lives.
/datum/npc_borg_job/proc/at_recharge_area()
	return TRUE

/// Moves the body toward the dock when it is on another z-level (shuttle rides).
/datum/npc_borg_job/proc/route_to_recharge()
	return

/// TRUE when a unit standing still on this tile holds a choke other units must pass: a one-wide passage by
/// default; a job adds its own (the miner's line approach).
/datum/npc_borg_job/proc/is_choke(var/turf/T)
	return npc_turf_one_wide_passage(T)

/// Called by the brain when the walk to the dock has no route. TRUE when the job freed the way (let go of a
/// box that pins the unit), so the brain looks again instead of reporting.
/datum/npc_borg_job/proc/on_recharge_blocked()
	return FALSE

/// TRUE while the job is in the middle of something it must not walk away from to recharge. The
/// brain honours it only above the cell reserve.
/datum/npc_borg_job/proc/defers_recharge()
	return FALSE

/// Called by the brain when the dock finished charging.
/datum/npc_borg_job/proc/on_recharged()
	return

/// Human-readable reason the job cannot run here, or null when it can.
/datum/npc_borg_job/proc/deploy_check(var/turf/T)
	return "no job configured"

/// The turf a threatened or damaged unit retreats to, or null.
/datum/npc_borg_job/proc/retreat_turf()
	return body ? get_turf(body) : null

/// Rough time to walk (and ride) back to the dock from here, in deciseconds.
/datum/npc_borg_job/proc/return_time_ds()
	return 0

/// The z-level of the job's home station, for dock replacement.
/datum/npc_borg_job/proc/home_z()
	return body ? body.z : 0

/// Ordered z-levels to search when replacing a destroyed recharge dock.
/datum/npc_borg_job/proc/home_zs()
	var/list/zs = list()
	var/hz = home_z()
	if(hz)
		zs.Add(hz)
	return zs

/// Robot module constant required when assigning or deploying this job.
/datum/npc_borg_job/proc/required_module()
	return required_module_name

/// Crew `/datum/job` type this autonomous unit covers, for latejoin notices.
/datum/npc_borg_job/proc/station_job_type()
	return null

/// Called once right after the unit is deployed and its brain starts.
/datum/npc_borg_job/proc/on_deployed()
	return

/// Called by the actor when an asynchronous dig coroutine finishes.
/datum/npc_borg_job/proc/dig_ended(var/turf/rock, var/ok, var/turf/now, var/travel = FALSE)
	return

/// Delivery input turf this job hauls to (for lane-cut and box-push guards), or null.
/datum/npc_borg_job/proc/delivery_input_turf()
	return null

/// TRUE when `T` lies in this job's delivery approach area.
/datum/npc_borg_job/proc/in_delivery_approach(var/turf/T)
	return FALSE

/// Associative list of job_id -> /datum/npc_borg_job subtype for every concrete NPC job.
/proc/npc_registered_jobs()
	var/list/jobs = list()
	for(var/J in subtypesof(/datum/npc_borg_job))
		var/datum/npc_borg_job/T = J
		var/id = initial(T.job_id)
		if(!id)
			continue
		jobs[id] = T
	return jobs

/// Resolves a console job id to its `/datum/npc_borg_job` subtype, or null.
/proc/npc_job_type_by_id(var/id)
	if(!istext(id))
		return null
	var/list/jobs = npc_registered_jobs()
	return jobs[id]
