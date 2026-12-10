/*
	NPC unit deployment: the admin verbs and the two procs behind them.

	Phase 1 is admin-only on purpose: no auto-spawn, no config switch. A wrong deployment
	is one verb away from being removed instead of being a balance surprise.

	The unit is a normal cyborg with no MMI. The spawn proc:
	- refuses (with a reason shown to the admin) when the map cannot run the job;
	- installs the job's module;
	- attaches a recharge dock (an existing one nearby, otherwise a new one beside the
	  spawn turf, because map placement is out of scope for this PR);
	- starts the brain.
*/

/// Deploys a unit. Returns null on success, or the refusal reason.
/proc/npc_borg_spawn_unit(var/turf/T, var/job_type = /datum/npc_borg_job/miner, var/skip_deploy_check = FALSE)
	if(!T)
		T = npc_find_deploy_turf()
	if(!T)
		return "no spawn turf"
	var/datum/npc_borg_job/probe = new job_type(null)
	var/reason = skip_deploy_check ? null : probe.deploy_check(T)
	qdel(probe)
	if(reason)
		return reason

	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	if(!U.module)
		qdel(U)
		return "could not install the supply module"
	U.updateicon()

	U.npc_dock = npc_ensure_dock(T)
	var/datum/npc_borg_brain/B = new(U, job_type)
	U.npc_brain = B
	npc_units += U
	npc_last_spawned = U
	if(!B.start())
		npc_units -= U
		npc_last_spawned = null
		qdel(U)
		return "could not start the controller"
	if(SSnpc_units && SSnpc_units.dispatcher && istype(B.job, /datum/npc_borg_job/miner))
		// Prime the long route to the station dock once per map: the first spawn pays the
		// engine search, every unit and trip after it joins the cached route locally.
		// An engine search sleeps (stoplag) and the admin spawn can be driven by an eval,
		// so the priming runs on the next tick instead of inside this call.
		spawn(0)
			var/datum/npc_borg_job/miner/J = B ? B.job : null
			if(!J || J.gcDestroyed || !U || U.gcDestroyed)
				return
			if(!J.resolved)
				J.resolve()
			var/turf/goal = J.station_dock_turf
			if(goal && !length(SSnpc_units.dispatcher.route_cache[goal]))
				var/list/path = npc_get_long_path(U, goal, B.access_key)
				if(islist(path) && length(path))
					var/turf/blocked = npc_path_blocked_turf(U, path)
					if(blocked)
						var/list/fixed = npc_repair_path(U, path, U)
						if(fixed)
							path = fixed
							blocked = null
					if(!blocked)
						SSnpc_units.dispatcher.remember_route(goal, path)
	if(SSnpc_units && SSnpc_units.dispatcher)
		SSnpc_units.dispatcher.note_deployment()
	return null

/// Stops and removes a unit.
/proc/npc_borg_despawn_unit(var/mob/living/silicon/robot/npc_unit/U)
	if(!U || U.gcDestroyed)
		return FALSE
	npc_units -= U
	if(npc_last_spawned == U)
		npc_last_spawned = null
	U.stop_brain()
	qdel(U)
	return TRUE

/// Where a unit is deployed when no turf is given: the "Cyborg" roundstart landmark,
/// otherwise the robotics floor. The cyborg job has no dedicated spawn type on every map,
/// so both are tried.
/proc/npc_find_deploy_turf()
	for(var/obj/effect/landmark/start/S in landmarks_list)
		if(S.name == "Cyborg")
			var/turf/T = npc_standable_near(get_turf(S))
			if(T)
				return T
	for(var/area/A in areas)
		if(!istype(A, /area/science/robotics))
			continue
		for(var/turf/T in A.contents)
			if(npc_turf_free(T))
				return T
	return null

/// Finds an existing dock nearby, otherwise builds one on a free turf beside the unit.
/proc/npc_ensure_dock(var/turf/T)
	if(!T)
		return null
	for(var/obj/machinery/recharge_station/npc_dock/D in range(NPC_DOCK_ATTACH_RADIUS, T))
		if(!D.gcDestroyed)
			return D
	// The four sides first, then a wider ring: a cornered spawn still gets a dock.
	for(var/radius in list(NPC_DOCK_NEAR_RADIUS, NPC_DOCK_WIDE_RADIUS))
		for(var/turf/spot in range(radius, T))
			if(!npc_turf_free(spot))
				continue
			return npc_build_dock(spot)
	return null

/// Builds and prepares a dock on a free turf.
/proc/npc_build_dock(var/turf/spot)
	var/obj/machinery/recharge_station/npc_dock/D = new NPC_DOCK_TYPE(spot)
	D.prepare()
	D.spawned_by_npc = TRUE
	return D

/*
	Admin verbs. Registered in code/modules/admin/admin_verbs.dm.
*/

/client/proc/npc_borg_spawn()
	set name = "Spawn NPC Miner Unit"
	set category = "Admin"
	set desc = "Deploys an autonomous mining chassis on your turf. It refuses maps with no mining loop."
	if(!check_rights(R_ADMIN))
		return
	var/turf/T = get_turf(src.mob)
	var/reason = npc_borg_spawn_unit(T, /datum/npc_borg_job/miner)
	if(reason)
		to_chat(src, "<span class='warning'>Deployment refused: [reason]</span>")
		log_admin("[key_name(src)] tried to spawn an NPC miner unit and was refused: [reason]")
		return
	// From the lobby the admin has no turf: report the unit's actual tile, never a null T.
	var/turf/UT = npc_last_spawned ? get_turf(npc_last_spawned) : null
	var/where = UT ? "([UT.x],[UT.y],[UT.z])" : "an unknown tile"
	message_admins("[key_name(src)] deployed an NPC mining unit on [where].")
	log_admin("[key_name(src)] deployed an NPC mining unit on [where].")

/client/proc/npc_borg_despawn()
	set name = "Despawn NPC Unit"
	set category = "Admin"
	set desc = "Stops and removes an NPC unit."
	if(!check_rights(R_ADMIN))
		return
	if(!length(npc_units))
		to_chat(src, "<span class='warning'>There are no NPC units in the world.</span>")
		return
	var/mob/living/silicon/robot/npc_unit/target = npc_units[1]
	if(length(npc_units) > 1)
		target = input(src, "Which unit?", "NPC units") as null|anything in npc_units
	if(!target || target.gcDestroyed)
		return
	message_admins("[key_name(src)] removed the NPC unit [target.name].")
	log_admin("[key_name(src)] removed the NPC unit [target.name].")
	npc_borg_despawn_unit(target)

/client/proc/npc_borg_status()
	set name = "List NPC Units"
	set category = "Admin"
	set desc = "Lists live NPC units, their job, phase and cell."
	if(!check_rights(R_ADMIN))
		return
	if(!length(npc_units))
		to_chat(src, "<span class='notice'>No NPC units are live.</span>")
		return
	var/datum/browser/popup = new(src, "npc_units", "NPC Units", 520, 320)
	var/list/dat = list("<table><tr><th>Unit</th><th>Job</th><th>Phase</th><th>Cell</th><th>Location</th></tr>")
	for(var/mob/living/silicon/robot/npc_unit/U in npc_units)
		var/datum/npc_borg_brain/B = U.npc_brain
		dat += "<tr><td>[U.name]</td><td>[B && B.job ? B.job.trace_job() : "-"]</td><td>[B && B.job ? B.job.trace_phase() : "-"]</td><td>[round(U.get_cell_charge_fraction() * NPC_PERCENT)]%</td><td>([U.x],[U.y],[U.z])</td></tr>"
	dat += "</table>"
	if(SSnpc_units)
		var/datum/npc_dispatcher/D = SSnpc_units.dispatcher
		dat += "<br>Subsystem: [SSnpc_units.last_fire_ms]ms, path queue [SSnpc_units.path_queue.len], claims [D ? length(D.claims) : 0]"
		var/list/needs = D ? D.department_needs() : null
		if(length(needs))
			dat += "<br>Unfilled jobs:"
			for(var/job_title in needs)
				dat += " [job_title] x[needs[job_title]]"
	popup.set_content(jointext(dat, ""))
	popup.open()

/client/proc/npc_borg_spawn_dock()
	set name = "Spawn NPC Recharge Dock"
	set category = "Admin"
	set desc = "Builds an autonomous unit dock on your turf."
	if(!check_rights(R_ADMIN))
		return
	var/turf/T = get_turf(src.mob)
	if(!T)
		return
	npc_build_dock(T)
	message_admins("[key_name(src)] built an NPC recharge dock on ([T.x],[T.y],[T.z]).")
	log_admin("[key_name(src)] built an NPC recharge dock on ([T.x],[T.y],[T.z]).")
