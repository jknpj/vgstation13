/*
	NPC borg brain: the think loop.

	One brain per chassis, one think per NPC_THINK_TICKS with a startup stagger. The brain
	does not use SSai_controllers: that subsystem deliberately skips z-levels with no
	client, which is exactly the lowpop case a working unit has to survive (a miner alone
	on the asteroid). It is written so a behavior-tree adapter can own the decision step
	later without touching the body layer.

	Stop conditions are all game-driven:
	- a client logs into the chassis (the player keeps the shell; the brain stands down);
	- the chassis is emagged (this brain does not simulate a rogue unit);
	- the chassis dies.
*/

/datum/npc_borg_brain
	/// The chassis.
	var/mob/living/silicon/robot/npc_unit/body
	/// Movement and module facade.
	var/datum/npc_actor/actor
	/// Small memory of dead ends.
	var/datum/npc_memory/memory
	/// The job the unit performs.
	var/datum/npc_borg_job/job
	/// Current objective, if any.
	var/datum/npc_intent/intent
	/// Set once; the loop exits on the next wake.
	var/halted = FALSE
	/// Why the brain stopped, for the trace and the round log.
	var/halt_reason = null
	/// Wall time of the last think, in milliseconds (trace field `ms`).
	var/last_think_ms = 0
	/// Ticks spent in the loop.
	var/think_count = 0
	/// Last failure line from the body layer.
	var/last_error = "-"
	/// world.time before which the same failure line is not logged again.
	var/failure_log_until = 0
	/// Synthetic access card used only as a pathfinding key (the chassis already has
	/// every access; this is the list the engine's A* asks for).
	var/obj/item/weapon/card/id/access_key = null

/datum/npc_borg_brain/New(var/mob/living/silicon/robot/npc_unit/new_body, var/job_type)
	body = new_body
	actor = new /datum/npc_actor(body)
	actor.owner = src
	memory = new /datum/npc_memory()
	if(job_type)
		job = new job_type(src)
	if(body)
		access_key = new /obj/item/weapon/card/id(null)
		access_key.access = islist(body.robot_access) ? body.robot_access.Copy() : list()
	..()

/datum/npc_borg_brain/Destroy()
	halt("brain deleted")
	QDEL_NULL(job)
	QDEL_NULL(actor)
	QDEL_NULL(memory)
	QDEL_NULL(access_key)
	body = null
	intent = null
	return ..()

/// Attaches the brain to the chassis and starts the loop.
/datum/npc_borg_brain/proc/start()
	if(!body || body.gcDestroyed || halted)
		return FALSE
	body.npc_brain = src
	body.register_event(/event/living_login, src, nameof(src::on_login()))
	body.register_event(/event/death, src, nameof(src::on_death()))
	spawn(rand(0, NPC_STAGGER_TICKS))
		loop()
	return TRUE

/datum/npc_borg_brain/proc/on_login(mob/user)
	halt("client joined; handing over the shell")

/datum/npc_borg_brain/proc/on_death(mob/user, body_destroyed)
	halt("chassis destroyed")

/datum/npc_borg_brain/proc/halt(var/reason)
	if(halted)
		return
	halted = TRUE
	halt_reason = reason
	if(body && !body.gcDestroyed)
		body.unregister_event(/event/living_login, src, nameof(src::on_login()))
		body.unregister_event(/event/death, src, nameof(src::on_death()))
	log_game("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] stopped: [reason]")
	if(body && !body.gcDestroyed)
		to_chat(body, "<span class='notice'>Autonomous controller disengaged ([reason]).</span>")

/datum/npc_borg_brain/proc/loop()
	while(!halted)
		sleep(NPC_THINK_TICKS)
		if(halted)
			break
		if(!body || body.gcDestroyed)
			halt("chassis gone")
			break
		think()

/datum/npc_borg_brain/proc/think()
	if(halted)
		return
	if(body.client)
		halt("client joined; handing over the shell")
		return
	if(body.emagged)
		halt("chassis emagged")
		return
	if(body.stat == DEAD)
		halt("chassis destroyed")
		return
	// Stunned, paralysed or knocked down: the game is in charge, wait it out.
	if(body.stat != CONSCIOUS)
		return
	if(ticker && ticker.current_state != GAME_STATE_PLAYING)
		return

	var/t0 = REALTIMEOFDAY
	actor.paths_this_think = 0
	actor.last_path_ms = 0
	think_count++

	if(should_recharge())
		do_recharge()
	else if(job)
		job.work()

	last_think_ms = (REALTIMEOFDAY - t0) * 100
	trace()

/datum/npc_borg_brain/proc/should_recharge()
	if(!body)
		return FALSE
	// Inside the dock, stay in the recharge branch until it releases the unit; otherwise
	// the charge crosses the entry threshold and the unit is never let out.
	if(body.npc_dock && body.loc == body.npc_dock)
		return TRUE
	if(!body.get_cell())
		return FALSE
	if(!body.npc_dock || body.npc_dock.gcDestroyed)
		return FALSE
	return body.get_cell_charge_fraction() <= NPC_RECHARGE_FRACTION

/datum/npc_borg_brain/proc/do_recharge()
	if(!job)
		return
	if(body.loc == body.npc_dock)
		if(body.get_cell_charge_fraction() >= NPC_RECHARGED_FRACTION)
			body.npc_dock.go_out()
			job.on_recharged()
		return
	if(!job.at_recharge_area())
		job.route_to_recharge()
		return
	if(!actor.usable())
		return
	if(!actor.enter_atom(body.npc_dock) && !actor.last_error)
		actor.fail("could not enter the dock")
	return

/// Called by the actor when a command fails. Rate-limits the round log so a stuck unit
/// does not spam it.
/datum/npc_borg_brain/proc/actor_failed(var/datum/npc_actor/A, var/message)
	last_error = message
	if(world.time < failure_log_until)
		return
	failure_log_until = world.time + NPC_FAILURE_LOG_COOLDOWN
	log_game("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] failure: [message]")

/datum/npc_borg_brain/proc/trace()
	if(!NPC_TRACE_ENABLED || !body || body.gcDestroyed)
		return
	var/turf/T = get_turf(body)
	log_game("[NPC_TRACE_PREFIX] unit=[body.name] job=[job ? job.trace_job() : "-"] at=[T ? "([T.x],[T.y],[T.z])" : "nowhere"] cell=[body.get_cell_charge_fraction()] phase=[job ? job.trace_phase() : "-"] goal=\"[intent ? intent.label : "-"]\" last_error=\"[last_error]\" ms=[last_think_ms] pms=[actor.last_path_ms] thinks=[think_count]")

/// Convenience used by the job to announce a state change in the trace.
/datum/npc_borg_brain/proc/set_intent(var/datum/npc_intent/new_intent)
	intent = new_intent

/datum/npc_borg_brain/proc/clear_intent()
	intent = null
