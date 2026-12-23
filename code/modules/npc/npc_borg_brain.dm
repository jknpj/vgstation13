/*
	NPC borg brain: the think loop.

	One brain per chassis, one think per NPC_THINK_WAIT deciseconds. The brain
	does not use SSai_controllers: that subsystem deliberately skips z-levels with no
	client, which is exactly the lowpop case a working unit has to survive (a miner alone
	on the asteroid). It is written so a behavior-tree adapter can own the decision step
	later without touching the body layer.

	Stop conditions are all game-driven:
	- a client logs into the chassis (the player keeps the shell; the brain stands down);
	- the chassis is emagged (this brain does not simulate a rogue unit);
	- the chassis dies.

	Laws: the chassis is a normal silicon (lawset, AI link, lockdown, emag) and is affected
	by every silicon control exactly like a player borg. This brain does **not** read law
	content: its job policy is fixed (do the job, never attack crew, stop on emag). The AI
	cannot task or drive it; a lockdown or an unconscious chassis makes the brain back off
	without retrying, and an emag halts it.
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
	/// TRUE when paused by an operator console; holds safely until resumed.
	var/paused = FALSE
	/// TRUE when recalled to its dock by an operator console; pauses inside dock after charging.
	var/manual_recall = FALSE
	/// Wall time of the last think, in milliseconds (trace field `ms`).
	var/last_think_ms = 0
	/// Decision time of the last think: total minus walking (`cpu` in the trace).
	var/last_cpu_ms = 0
	/// world.time before which a budget violation is not logged again.
	var/budget_log_until = 0
	/// world.time the dock was first seen not charging, 0 while it charges.
	var/dock_stall_since = 0
	/// Charge fraction seen in the previous dock think.
	var/dock_charge_seen = -1
	/// TRUE once an admin was told the unit has no dock left.
	var/dock_warned = FALSE
	/// Cell charge lost per decisecond, averaged; the return estimate uses it.
	var/drain_per_ds = 0
	/// Cell charge at the previous drain sample.
	var/drain_last_charge = -1
	/// world.time of the previous drain sample.
	var/drain_last_time = 0
	/// Why the unit cannot get to its dock, once reported (null while it can); and the world.time by
	/// which the walk should have arrived (0 while no recharge walk runs).
	var/recharge_blocked = null
	var/recharge_deadline = 0
	/// Where the unit stood at the last think and for how many thinks it has not moved, and the world.time
	/// until which a unit that yielded a passage keeps off it.
	var/turf/still_turf = null
	var/still_thinks = 0
	var/yield_until = 0
	/// TRUE once the damage retreat was reported.
	var/retreat_warned = FALSE
	/// TRUE once the disabled-by-damage admin message was sent.
	var/disabled_warned = FALSE
	/// Set the tick the cell first needs charging: the job's walk and dig are dropped once.
	var/recharge_mode = FALSE
	/// TRUE while a vital component is destroyed; cleared automatically when repaired.
	var/disabled = FALSE
	/// world.time the chassis was first seen not conscious, 0 while conscious.
	var/unconscious_since = 0
	/// TRUE while the unit is in a retreat (hysteresis).
	var/retreating = FALSE
	/// world.time a hostile was last seen in view.
	var/threat_last_seen = 0
	/// Subsystem fires handled, for the status verb and tests.
	var/tick_count = 0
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
	// The subsystem owns the tick: no per-unit sleep loop.
	if(!(src in SSnpc_units.units))
		SSnpc_units.units.Add(src)
	SSnpc_units.refresh_scheduling()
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
	SSnpc_units.units -= src
	SSnpc_units.refresh_scheduling()
	if(actor)
		actor.stop_walk()
	if(SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.release_all(src)
	if(body && !body.gcDestroyed)
		body.unregister_event(/event/living_login, src, nameof(src::on_login()))
		body.unregister_event(/event/death, src, nameof(src::on_death()))
	log_game("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] stopped: [reason]")
	if(body && !body.gcDestroyed)
		to_chat(body, "<span class='notice'>Autonomous controller disengaged ([reason]).</span>")

/// TRUE when a hostile is in view or the chassis is below the damage retreat threshold.
/// Only real threats on the unit's own z-level count: a hostile on another z cannot reach
/// it. `range()` is used, not `view()`: a rockernaut inside an opaque rock face is not in
/// `view()` until it emerges, but it is already a threat (mine_turfs.dm:434-440).
/// Retaliating animals (a goat, a bear in a pen) are no threat until this unit is their
/// enemy.
/datum/npc_borg_brain/proc/should_retreat()
	if(!body)
		return FALSE
	var/low = body.health < body.maxHealth * (retreating ? NPC_RETREAT_RECOVER : NPC_RETREAT_HEALTH)
	var/threat = FALSE
	for(var/mob/living/simple_animal/hostile/H in range(NPC_VIEW_RANGE, body))
		if(H.stat == DEAD || H.z != body.z)
			continue
		// A mob that can do no harm (a goldgrub: no melee damage, no ranged attack) is no reason to run.
		if(!npc_hostile_can_hurt(H))
			continue
		// A retaliating animal (a goat, a bear in a pen) is no threat until this unit is its enemy.
		if(istype(H, /mob/living/simple_animal/hostile/retaliate))
			var/mob/living/simple_animal/hostile/retaliate/R = H
			if(!(body in R.enemies))
				continue
		// Seen, or buried in the rock face it will burst out of (mine_turfs.dm:434-440).
		if(!(H in view(NPC_VIEW_RANGE, body)) && !istype(H.loc, /turf/unsimulated/mineral))
			continue
		threat = TRUE
		break
	if(threat)
		if(!retreating)
			log_game("[NPC_TRACE_PREFIX] threat: unit=[body.name] at=([body.x],[body.y],[body.z])")
		threat_last_seen = world.time
	var/recent = threat_last_seen && (world.time - threat_last_seen) <= NPC_THREAT_CLEAR_TICKS
	retreating = low || recent
	return retreating

/// `goal` when no other mob stands on it, else the nearest tile within `radius` steps that is free, walking over
/// the mover's own crossing rules. Null when there is none.
/proc/npc_free_tile_near(var/turf/goal, var/atom/movable/mover, var/radius)
	if(!goal)
		return null
	var/list/queue = list(goal)
	var/list/depth = list()
	depth[goal] = 0
	var/i = 1
	while(i <= length(queue))
		var/turf/T = queue[i++]
		var/taken = FALSE
		for(var/mob/living/M in T)
			if(M != mover && M.density)
				taken = TRUE
				break
		if(!taken && npc_turf_walkable(T))
			return T
		if(depth[T] >= radius)
			continue
		for(var/dir in cardinal)
			var/turf/N = get_step(T, dir)
			if(!N || !isnull(depth[N]) || !npc_can_step(mover, T, N, mover))
				continue
			depth[N] = depth[T] + 1
			queue.Add(N)
	return null

/// A hostile that can hurt: it has a melee attack, or a ranged one.
/proc/npc_hostile_can_hurt(var/mob/living/simple_animal/hostile/H)
	return H.melee_damage_upper > 0 || H.ranged || H.projectiletype

/// Retreat toward the job's safe turf (the outpost dock for the miner) and stand by there
/// while the threat lasts. No fighting; the damage case tells admins once.
/datum/npc_borg_brain/proc/do_retreat()
	if(!job)
		return
	actor.dig_cancel = TRUE
	var/turf/R = job.retreat_turf()
	if(!R)
		if(!retreat_warned)
			retreat_warned = TRUE
			message_admins("[NPC_TRACE_PREFIX] unit [body.name] has no retreat turf on this level; standing by in place.")
		return
	// Another unit may already stand on the retreat turf: the nearest free tile beside it will do.
	var/turf/stand = npc_free_tile_near(R, body, NPC_RETREAT_SPREAD)
	if(stand && get_turf(body) != stand)
		if(actor.walking && actor.retreat_goal == stand)
			return // the tick steps it; never re-plan a live retreat path
		if(actor.walking)
			actor.stop_walk() // interrupt a job walk for the retreat
		actor.retreat_goal = stand
		actor.api_walk_to(stand)
		if(!actor.walking && !npc_in_reach(body, stand))
			// Unreachable retreat: fall back to any standable turf here, else halt once.
			var/turf/fallback = npc_standable_near(get_turf(body))
			if(fallback && get_turf(body) != fallback)
				actor.api_walk_to(fallback, FALSE)
				return
			if(!retreat_warned)
				retreat_warned = TRUE
				message_admins("[NPC_TRACE_PREFIX] unit [body.name] cannot reach its retreat turf; standing by in place.")
			return
		return
	if(body.health < body.maxHealth * NPC_RETREAT_HEALTH && !retreat_warned)
		retreat_warned = TRUE
		message_admins("[NPC_TRACE_PREFIX] unit [body.name] is damaged ([body.health]/[body.maxHealth]) and standing by at ([R.x],[R.y],[R.z]).")

/// A think in which the unit cannot take a step (stunned, locked down, disabled, off the map).
/// The walk still ages toward its failure limit and the low-cell recharge decision is still taken,
/// so a frozen walk cannot sit at `walking` forever and the unit acts once it can move again.
/datum/npc_borg_brain/proc/frozen_think()
	if(actor.walking)
		actor.note_walk_failure()
	if(halted || recharge_mode)
		return
	// Only when the dock is already there: a frozen unit must not halt on a missing dock.
	if(body && body.npc_dock && !body.npc_dock.gcDestroyed && should_recharge())
	{
		recharge_mode = TRUE
		actor.stop_walk()
		actor.dig_cancel = TRUE
	}

/// One subsystem fire for this unit: guards, incremental movement, the retreat rules,
/// then one job step. Never sleeps.
/datum/npc_borg_brain/proc/tick()
	tick_count++
	actor.in_tick = TRUE
	actor.paths_this_think = 0
	if(body && !body.gcDestroyed && body.get_cell())
		sample_drain()
	var/t0 = REALTIMEOFDAY
	if(!halted)
		if(!body || body.gcDestroyed)
			halt("chassis gone")
		else if(body.client)
			halt("client joined; handing over the shell")
		else if(body.emagged)
			halt("chassis emagged")
		else if(body.stat == DEAD)
			halt("chassis destroyed")
		else if(!body.get_cell())
			halt("chassis has no power cell")
		else if(!isturf(body.loc) && !istype(body.loc, /obj/machinery/recharge_station))
		{
			// Off the map (in a container, a pipe): no step is possible, but the walk ages. A unit
			// inside its dock has loc = the dock machine, which is the recharge flow's own state,
			// not a frozen one: it must fall through to think() so do_recharge() can release it.
			frozen_think()
		}
		else if(body.lockdown || !body.canmove)
		{
			// Lockdown backoff: no work, no spam. A frozen unit still ages its walk and keeps
			// the recharge decision, so it acts the moment it can move again.
			frozen_think()
		}
		else if(!body.is_component_functioning("power cell") || !body.is_component_functioning("actuator"))
		{
			// A destroyed vital component keeps the chassis unconscious every tick
			// (robot/life.dm:48,67-74). Suspend (not halt): a repair at robotics brings the
			// unit back without a respawn, and the SS keeps one cheap check per fire.
			if(!disabled_warned)
			{
				disabled_warned = TRUE
				message_admins("[NPC_TRACE_PREFIX] unit [body.name] is disabled (a vital component is destroyed); needs repair at robotics.")
			}
			disabled = TRUE
			frozen_think()
		}
		else
		{
			if(disabled)
			{
				disabled = FALSE
				disabled_warned = FALSE
				log_game("[NPC_TRACE_PREFIX] unit [body.name] repaired; resuming.")
			}
			if(body.stat != CONSCIOUS)
			{
				// Stunned or knocked down: wait it out, but do not spin forever.
				frozen_think()
				if(!unconscious_since)
					unconscious_since = world.time
				else if(world.time - unconscious_since > NPC_UNCONSCIOUS_LIMIT)
				{
					unconscious_since = 0
					halt("unconscious for too long")
				}
			}
			else
			{
				unconscious_since = 0
				if(paused)
				{
					// Operator-paused via control console: hold position (or stay docked) until resumed.
					if(actor.walking)
						actor.stop_walk()
				}
				else
				{
					// Recharging preempts the job: drop its walk and dig the first tick the cell
					// needs charging, so think() reaches do_recharge() at once.
					if(!recharge_mode && should_recharge())
					{
						recharge_mode = TRUE
						actor.stop_walk()
						actor.dig_cancel = TRUE
					}
					else if(recharge_mode && !should_recharge())
					{
						recharge_mode = FALSE
						clear_recharge_report()
					}
					if(actor.busy && world.time >= actor.busy_deadline)
					{
						actor.busy = FALSE
					}
					// A target requested over a live walk gets this think: the replaced walk is
					// planned inside the think's own path budget.
					if(actor.retarget_target)
					{
						actor.paths_this_think = 0
						actor.apply_retarget()
					}
					// A live retreat path is stepped BEFORE the threat is re-evaluated: otherwise
					// do_retreat() would see `walking` every fire and never move the unit (B2).
					else if(actor.walking && retreating)
					{
						var/w0 = REALTIMEOFDAY
						actor.step_path(NPC_STEPS_PER_TICK)
						actor.last_walk_ms = (REALTIMEOFDAY - w0) * NPC_TICK_TO_MS
						if(!actor.walking)
							actor.retreat_goal = null
					}
					// Retreat interrupts a job walk or dig: a hostile can arrive mid-action.
					else if(should_retreat())
						do_retreat()
					else if(actor.walking)
					{
						var/w1 = REALTIMEOFDAY
						actor.step_path(NPC_STEPS_PER_TICK)
						actor.last_walk_ms = (REALTIMEOFDAY - w1) * NPC_TICK_TO_MS
					}
					else if(actor.digging || actor.busy)
					{
						// A spawned coroutine owns the body until it finishes.
					}
					else if(ticker && ticker.current_state != GAME_STATE_PLAYING)
					{
						// Round not running.
					}
					else
						think()
				}
			}
		}
	last_think_ms = (REALTIMEOFDAY - t0) * NPC_TICK_TO_MS
	actor.in_tick = FALSE

/// The decision step. `tick()` owns every guard (body, client, stat, cell, round state)
/// and calls this only when the unit may act.
/datum/npc_borg_brain/proc/think()
	if(halted)
		return
	actor.paths_this_think = 0
	actor.last_path_ms = 0
	actor.last_walk_ms = 0
	think_count++

	if(maybe_yield())
		trace()
		return
	if(should_recharge())
		do_recharge()
	else if(job)
		job.work()

	// A blocking walk may have handed the chassis over, the round may have stopped the
	// brain, or a despawn may have deleted it: do not touch the body afterwards.
	if(halted || !body || body.gcDestroyed)
		return
	trace()

/// RC4, I7: a unit steps off a tile another unit needs. Two cases:
///  - Direct block: another unit already failed its obstacle wait on `here` (e.g. a hauler trapped
///    in an airlock behind an unencumbered unit standing outside it). Right-of-way goes to a
///    towing unit, then a unit inside a choke, then the higher ref.
///  - Idle on a choke: a unit that has not moved for NPC_YIELD_THINKS on a one-wide passage or
///    line approach steps off before the approaching unit's wait expires.
/// After stepping onto `spot`, the unit holds off for NPC_YIELD_HOLD_DS. TRUE while yielding/holding.
/datum/npc_borg_brain/proc/maybe_yield()
	if(!body || !isturf(body.loc))
		return FALSE
	var/turf/here = get_turf(body)
	if(here != still_turf || actor.walking || actor.digging || actor.busy)
		still_turf = here
		still_thinks = 0
		if(world.time < yield_until && !actor.walking && !actor.digging && !actor.busy)
			return TRUE
		return FALSE
	still_thinks++
	if(world.time < yield_until)
		return TRUE
	var/datum/npc_borg_brain/other = unit_needing_tile(here)
	if(!other)
		return FALSE
	var/here_choke = (job ? job.is_choke(here) : npc_turf_one_wide_passage(here))
	var/direct_block = (other.actor.mover_block_turf == here && world.time - other.actor.mover_block_time <= NPC_MOVER_BLOCK_MEMORY)
	if(direct_block)
		var/i_pull = body.pulling ? TRUE : FALSE
		var/other_pull = (other.body && other.body.pulling) ? TRUE : FALSE
		if(i_pull && !other_pull)
			return FALSE
		if(i_pull == other_pull)
			var/turf/other_turf = other.body ? get_turf(other.body) : null
			var/other_choke = other_turf && (other.job ? other.job.is_choke(other_turf) : npc_turf_one_wide_passage(other_turf))
			if(here_choke && !other_choke)
				return FALSE
			if(here_choke == other_choke && !("\ref[src]" < "\ref[other]"))
				return FALSE
	else
		if(still_thinks < NPC_YIELD_THINKS || !here_choke)
			return FALSE
		var/goal_here = intent && isturf(intent.target) && (job ? job.is_choke(intent.target) : npc_turf_one_wide_passage(intent.target))
		if(goal_here && !("\ref[src]" < "\ref[other]"))
			return FALSE
	var/turf/spot = yield_spot(here, other)
	if(!spot)
		return FALSE
	yield_until = world.time + NPC_YIELD_HOLD_DS
	log_game("[NPC_TRACE_PREFIX] yield: unit=[body.name] to=[other.body ? other.body.name : "?"] from=([here.x],[here.y],[here.z]) onto=([spot.x],[spot.y],[spot.z])")
	actor.api_walk_to(spot, TRUE, TRUE, NPC_ROUTE_WALK)
	return TRUE

/// Another unit whose walk has this tile as its next step, or as the step that keeps failing.
/datum/npc_borg_brain/proc/unit_needing_tile(var/turf/here)
	for(var/datum/npc_borg_brain/B in SSnpc_units.units)
		if(B == src || !B.actor)
			continue
		// A walk that was just held up by a unit standing on this tile counts too: it restarts every think.
		if(B.actor.mover_block_turf == here && world.time - B.actor.mover_block_time <= NPC_MOVER_BLOCK_MEMORY)
			return B
		if(!B.actor.walking || !length(B.actor.path))
			continue
		if(B.actor.path[1] == here || B.actor.failed_step == here)
			return B
	return null

/// The nearest tile off every one-wide passage that the other unit's walk does not need, by a
/// breadth-first walk over this unit's own crossing rules with mobs in the way. Prefers stepping
/// sideways out of `other`'s exit axis rather than backing straight down its path.
/datum/npc_borg_brain/proc/yield_spot(var/turf/here, var/datum/npc_borg_brain/other)
	var/list/queue = list(here)
	var/list/seen = list()
	seen[here] = TRUE
	var/turf/other_turf = (other && other.body) ? get_turf(other.body) : null
	var/avoid_dir = (other_turf && get_dist(other_turf, here) == 1) ? get_dir(other_turf, here) : 0
	var/turf/fallback = null
	var/i = 1
	while(i <= length(queue) && i <= NPC_PARK_SEARCH_NODES)
		var/turf/T = queue[i++]
		if(T != here && !(job ? job.is_choke(T) : npc_turf_one_wide_passage(T)) && !(T in other.actor.path) && T != other.actor.path_goal && T != other_turf)
			if(!avoid_dir || get_dir(here, T) != avoid_dir)
				return T
			if(!fallback)
				fallback = T
		for(var/dir in cardinal)
			var/turf/N = get_step(T, dir)
			if(!N || seen[N] || !npc_can_step(body, T, N, body, TRUE))
				continue
			seen[N] = TRUE
			queue.Add(N)
	return fallback

/datum/npc_borg_brain/proc/should_recharge()
	if(!body)
		return FALSE
	// Inside the dock, stay in the recharge branch until it releases the unit; otherwise
	// the charge crosses the entry threshold and the unit is never let out.
	if(body.npc_dock && body.loc == body.npc_dock)
		return TRUE
	var/obj/item/weapon/cell/C = body.get_cell()
	if(!C)
		return FALSE
	if(!ensure_dock())
		return FALSE
	if(manual_recall)
		return TRUE
	// A job may hold the unit at work it must not walk away from (a patient lying open), down to
	// the cell reserve and no further.
	if(job && C.charge > NPC_CELL_RESERVE && job.defers_recharge())
		return FALSE
	if(body.get_cell_charge_fraction() <= NPC_RECHARGE_FRACTION || C.charge <= NPC_CELL_RESERVE)
		return TRUE
	// Far from the dock, head back while the charge still covers the trip with a margin.
	return job && drain_per_ds > 0 && C.charge <= drain_per_ds * job.return_time_ds() * NPC_RETURN_MARGIN

/// Averages the cell drain while the unit is not charging; the return estimate uses it.
/datum/npc_borg_brain/proc/sample_drain()
	var/obj/item/weapon/cell/C = body ? body.get_cell() : null
	if(!C)
		return
	if(drain_last_charge >= 0 && world.time > drain_last_time)
		var/delta = drain_last_charge - C.charge
		if(delta >= 0) // a rise is charging, not drain
			var/rate = delta / (world.time - drain_last_time)
			drain_per_ds = drain_per_ds ? (drain_per_ds * (1 - NPC_DRAIN_EMA_WEIGHT) + rate * NPC_DRAIN_EMA_WEIGHT) : rate
	drain_last_charge = C.charge
	drain_last_time = world.time

/// Makes sure the unit still has a dock. A deleted dock is replaced by a surviving dock on
/// the job's home z-level; with none left the brain halts and tells admins once. It never
/// builds a dock at the unit's current position: docks are placed at spawn or by an admin.
/datum/npc_borg_brain/proc/ensure_dock()
	if(body.npc_dock && !body.npc_dock.gcDestroyed)
		return TRUE
	body.npc_dock = find_replacement_dock()
	if(body.npc_dock)
		return TRUE
	if(!dock_warned)
		dock_warned = TRUE
		message_admins("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] has no recharge dock left on z[job ? job.home_z() : "?"]; standing by.")
	halt("no recharge dock available")
	return FALSE

/// A surviving dock on the job's home z-level, then the station as a fallback: a destroyed
/// outpost dock must not strand the unit.
/datum/npc_borg_brain/proc/find_replacement_dock()
	var/list/zs = job ? job.home_zs() : list()
	if(!length(zs) && body)
		zs.Add(body.z)
	for(var/z in zs)
		for(var/obj/machinery/recharge_station/npc_dock/D in npc_docks)
			if(D.gcDestroyed || D.z != z)
				continue
			return D
	return null

/datum/npc_borg_brain/proc/do_recharge()
	if(!ensure_dock())
		return
	if(body.loc == body.npc_dock)
		clear_recharge_report()
		var/charge = body.get_cell_charge_fraction()
		if(charge >= NPC_RECHARGED_FRACTION)
			dock_stall_since = 0
			recharge_mode = FALSE
			if(manual_recall)
				manual_recall = FALSE
				paused = TRUE
				return
			body.npc_dock.go_out()
			if(job)
				job.on_recharged()
			return
		// A dock with no power keeps the unit but charges nothing: leave and say so
		// instead of sitting in it until the round ends.
		if(charge != dock_charge_seen)
			dock_charge_seen = charge
			dock_stall_since = 0
		else if(!dock_stall_since)
			dock_stall_since = world.time
		else if(world.time - dock_stall_since > NPC_DOCK_POWER_TIMEOUT)
			dock_stall_since = 0
			body.npc_dock.go_out()
			dock_charge_seen = -1
			message_admins("[NPC_TRACE_PREFIX] unit [body.name] left a dock that is not charging it; check the dock's power.")
			actor.fail("the recharge dock is not charging the unit")
		return
	dock_stall_since = 0
	if(job)
		if(!job.at_recharge_area())
			job.route_to_recharge()
			return
	else if(body.z != body.npc_dock.z)
		report_recharge("cannot travel to its recharge dock on another level without an active job")
		manual_recall = FALSE
		recharge_mode = FALSE
		return
	if(!actor.usable())
		return
	if(!npc_in_reach(body, body.npc_dock))
		if(!recharge_deadline)
			var/trip_ds = job ? job.return_time_ds() : (get_dist(body, body.npc_dock) * NPC_RETURN_DS_PER_TILE)
			recharge_deadline = world.time + trip_ds * NPC_RETURN_MARGIN + NPC_RECHARGE_DEADLINE_SLACK
		// A recharge never digs (I5): with no walking route to the dock the unit reports and stands by.
		if(!actor.api_walk_to(body.npc_dock, TRUE, TRUE, NPC_ROUTE_RECHARGE) && actor.last_walk_result == NPC_WALK_FAILED && actor.last_error_code == NPC_FAIL_NO_ROUTE)
		{
			// Something of the unit's own (a towed box) may be what pins it: free the way and look again.
			if(job && job.on_recharge_blocked())
			{
				actor.forget_plans()
				actor.forget_abandoned(npc_standable_near(get_turf(body.npc_dock)))
			}
			else
				report_recharge("has no walking route to its recharge dock; standing by (a recharge never digs)")
		}
		else if(world.time > recharge_deadline)
			report_recharge("did not reach its recharge dock in time ([actor.last_error])")
		return
	actor.api_enter(body.npc_dock)

/// Tells admins once per recharge why the unit is not getting to its dock.
/datum/npc_borg_brain/proc/report_recharge(var/reason)
	if(recharge_blocked)
		return
	recharge_blocked = reason
	message_admins("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] [reason].")

/// Forgets the recharge walk's deadline and report (the unit docked, or no longer needs the dock).
/datum/npc_borg_brain/proc/clear_recharge_report()
	recharge_blocked = null
	recharge_deadline = 0

/// Called by the actor when a command fails. Rate-limits the round log so a stuck unit
/// does not spam it.
/datum/npc_borg_brain/proc/actor_failed(var/datum/npc_actor/A, var/message)
	last_error = message
	if(world.time < failure_log_until)
		return
	failure_log_until = world.time + NPC_FAILURE_LOG_COOLDOWN
	log_game("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] failure: [message]")

/datum/npc_borg_brain/proc/trace()
	if(!body || body.gcDestroyed)
		return
	last_cpu_ms = max(0, last_think_ms - actor.last_walk_ms)
	// Budgets are enforced on every think, trace or not; the line is rate-limited so a
	// slow unit cannot spam the round log.
	if((last_cpu_ms > NPC_THINK_BUDGET_MS || actor.last_path_ms > NPC_PATH_BUDGET_MS) && world.time >= budget_log_until)
		budget_log_until = world.time + NPC_FAILURE_LOG_COOLDOWN
		log_game("[NPC_TRACE_PREFIX] budget: unit=[body.name] cpu=[last_cpu_ms]ms path=[actor.last_path_ms]ms wait=[actor.last_walk_ms]ms")
#if NPC_TRACE_ENABLED
	var/turf/T = get_turf(body)
	log_game("[NPC_TRACE_PREFIX] unit=[body.name] job=[job ? job.trace_job() : "-"] at=[T ? "([T.x],[T.y],[T.z])" : "nowhere"] cell=[body.get_cell_charge_fraction()] phase=[job ? job.trace_phase() : "-"] goal=\"[intent ? intent.label : "-"]\" last_error=\"[last_error]\" cpu=[last_cpu_ms] wait=[actor.last_walk_ms] pms=[actor.last_path_ms] thinks=[think_count]")
#endif

/// Convenience used by the job to announce a state change in the trace.
/datum/npc_borg_brain/proc/set_intent(var/datum/npc_intent/new_intent)
	intent = new_intent

/datum/npc_borg_brain/proc/clear_intent()
	intent = null

/// Returns one of `NPC_CONSOLE_STATUS_*` describing the unit's operational state.
/datum/npc_borg_brain/proc/status_code()
	if(!body || body.gcDestroyed || body.stat == DEAD)
		return NPC_CONSOLE_STATUS_DEAD
	if(halted)
		return NPC_CONSOLE_STATUS_HALTED
	if(body.lockdown)
		return NPC_CONSOLE_STATUS_LOCKED
	if(disabled || body.stat != CONSCIOUS || !body.canmove)
		return NPC_CONSOLE_STATUS_DISABLED
	if(paused)
		return NPC_CONSOLE_STATUS_PAUSED
	if(manual_recall)
		return NPC_CONSOLE_STATUS_RECALLING
	if(recharge_mode || (body.npc_dock && body.loc == body.npc_dock))
		return NPC_CONSOLE_STATUS_RECHARGING
	if(retreating)
		return NPC_CONSOLE_STATUS_RETREATING
	if(!job)
		return NPC_CONSOLE_STATUS_IDLE
	return NPC_CONSOLE_STATUS_ACTIVE

/// Returns a refusal reason if the chassis cannot accept operator commands, or null.
/datum/npc_borg_brain/proc/control_refusal()
	if(!body || body.gcDestroyed)
		return "unit is gone"
	if(body.client)
		return "a crewmember controls this unit"
	if(body.emagged)
		return "chassis safety protocols are overridden"
	if(body.stat == DEAD)
		return "unit is destroyed"
	if(!body.get_cell())
		return "chassis has no power cell"
	return null

/// Stops any active walk, dig, tow, claim, or queued intent before changing state or job.
/datum/npc_borg_brain/proc/clear_current_work()
	if(actor)
		actor.stop_walk()
		actor.dig_cancel = TRUE
		actor.api_release()
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.release_all(src)
	intent = null

/// Ejects the unit from its dock once charged enough to operate outside.
/datum/npc_borg_brain/proc/exit_dock_if_charged()
	if(!body || !body.npc_dock || body.loc != body.npc_dock)
		return
	if(body.get_cell_charge_fraction() >= NPC_RECHARGED_FRACTION)
		recharge_mode = FALSE
		body.npc_dock.go_out()

/// Pauses the unit safely in place until resumed from the console. Returns null or refusal reason.
/datum/npc_borg_brain/proc/pause(var/reason = "paused by console")
	var/refusal = control_refusal()
	if(refusal)
		return refusal
	if(halted)
		return "unit is halted"
	paused = TRUE
	manual_recall = FALSE
	clear_current_work()
	log_game("[NPC_TRACE_PREFIX] unit [body.name] paused ([reason])")
	return null

/// Resumes a paused or halted unit, exiting its dock if already charged. Returns null or refusal reason.
/datum/npc_borg_brain/proc/resume()
	var/refusal = control_refusal()
	if(refusal)
		return refusal
	paused = FALSE
	manual_recall = FALSE
	unconscious_since = 0
	dock_warned = FALSE
	last_error = "-"
	if(halted)
		halted = FALSE
		halt_reason = null
		start()
	exit_dock_if_charged()
	log_game("[NPC_TRACE_PREFIX] unit [body.name] resumed")
	return null

/// Recalls the unit to its recharge dock, pausing inside once charged. Returns null or refusal reason.
/datum/npc_borg_brain/proc/recall_to_dock()
	var/refusal = control_refusal()
	if(refusal)
		return refusal
	if(!body.npc_dock || body.npc_dock.gcDestroyed)
		body.npc_dock = find_replacement_dock()
	if(!body.npc_dock)
		return "no recharge dock available"
	if(body.loc == body.npc_dock)
		paused = TRUE
		manual_recall = FALSE
		recharge_mode = FALSE
		return null
	if(halted)
		halted = FALSE
		halt_reason = null
		start()
	if(actor)
		actor.stop_walk()
		actor.dig_cancel = TRUE
	intent = null
	paused = FALSE
	manual_recall = TRUE
	recharge_mode = TRUE
	clear_recharge_report()
	log_game("[NPC_TRACE_PREFIX] unit [body.name] recalled to dock")
	return null

/// Assigns `job_type` (or clears the job to Idle when null). Installs the required module only if none
/// is installed yet, and refuses on module mismatch or deploy-check failure. Returns null or refusal reason.
/datum/npc_borg_brain/proc/assign_job(var/job_type, var/skip_deploy_check = FALSE)
	var/refusal = control_refusal()
	if(refusal)
		return refusal
	if(!job_type)
		clear_current_work()
		manual_recall = FALSE
		recharge_mode = FALSE
		paused = FALSE
		last_error = "-"
		QDEL_NULL(job)
		if(halted)
			halted = FALSE
			halt_reason = null
			start()
		log_game("[NPC_TRACE_PREFIX] unit [body.name] set to idle")
		return null
	if(!ispath(job_type, /datum/npc_borg_job) || job_type == /datum/npc_borg_job)
		return "unknown job"
	var/datum/npc_borg_job/probe_path = job_type
	if(!initial(probe_path.job_id))
		return "unknown job"
	var/datum/npc_borg_job/probe = new job_type(null)
	var/req_mod = probe.required_module()
	if(req_mod && body.module && body.modtype != req_mod)
		qdel(probe)
		return "installed module ([body.modtype]) does not match required module ([req_mod])"
	var/turf/T = get_turf(body)
	var/reason = skip_deploy_check ? null : probe.deploy_check(T)
	qdel(probe)
	if(reason)
		return reason
	if(req_mod && !body.module)
		body.pick_module(req_mod)
		if(!body.module)
			return "could not install the required module ([req_mod])"
		if(access_key)
			access_key.access = islist(body.robot_access) ? body.robot_access.Copy() : list()
		body.updateicon()
	clear_current_work()
	manual_recall = FALSE
	paused = FALSE
	last_error = "-"
	QDEL_NULL(job)
	if(!body.npc_dock || body.npc_dock.gcDestroyed)
		body.npc_dock = find_replacement_dock()
	job = new job_type(src)
	if(halted)
		halted = FALSE
		halt_reason = null
		start()
	exit_dock_if_charged()
	job.on_deployed()
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.note_deployment(job)
	log_game("[NPC_TRACE_PREFIX] unit [body.name] assigned job [job.job_name]")
	return null
