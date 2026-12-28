var/global/list/npc_console_icon_cache = list()

/obj/machinery/computer/npc_console
	var/tgui_interface = null
	var/last_notice = null
	var/last_notice_is_error = FALSE

/obj/machinery/computer/npc_console/attack_paw(var/mob/user as mob)
	return attack_hand(user)

/obj/machinery/computer/npc_console/attack_hand(var/mob/user as mob)
	if(..())
		return
	if(!allowed(user))
		to_chat(user, "<span class='warning'>Access Denied.</span>")
		return
	tgui_interact(user)

/// An emag shorts the access lock: `emagged` is set, which shows on examine.
/obj/machinery/computer/npc_console/emag_act(mob/user)
	..()
	emagged = TRUE
	if(user)
		to_chat(user, "<span class='warning'>You disable the console's access requirement.</span>")

/obj/machinery/computer/npc_console/allowed(var/atom/A)
	if(emagged)
		return A ? TRUE : FALSE
	return ..()

/obj/machinery/computer/npc_console/examine(mob/user)
	..()
	if(emagged)
		to_chat(user, "<span class='warning'>Its access lock has been shorted out. A multitool in authorized hands would reset it.</span>")

/obj/machinery/computer/npc_console/attackby(var/obj/item/I, var/mob/user)
	if(emagged && ismultitool(I))
		emagged = FALSE
		if(allowed(user))
			to_chat(user, "<span class='notice'>You reset the console's access lock.</span>")
		else
			emagged = TRUE
			to_chat(user, "<span class='warning'>Access Denied.</span>")
		return
	return ..()

/obj/machinery/computer/npc_console/tgui_interact(mob/user, datum/tgui/ui)
	if(!tgui_interface)
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, tgui_interface, name)
		ui.open()

/obj/machinery/computer/npc_console/proc/set_notice(var/mob/user, var/message, var/is_error = FALSE)
	last_notice = message
	last_notice_is_error = is_error
	if(user)
		to_chat(user, "<span class='[is_error ? "warning" : "notice"]'>[message]</span>")

/obj/machinery/computer/npc_console/proc/perform_action(var/mob/user, var/action, var/list/params, var/skip_deploy_check = FALSE)
	return FALSE

/obj/machinery/computer/npc_console/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/user = ui ? ui.user : usr
	if(!allowed(user))
		to_chat(user, "<span class='warning'>Access Denied.</span>")
		return TRUE
	perform_action(user, action, params)
	if(ui)
		SStgui.try_update_ui(user, src, ui)
	return TRUE

/obj/machinery/computer/npc_console/manager
	name = "autonomous unit control"
	desc = "Used to monitor autonomous cyborg units, inspect their health and location, and assign jobs."
	icon = 'icons/obj/computer.dmi'
	icon_state = "robot"
	req_one_access = list(access_robotics, access_rd, access_qm, access_captain)
	circuit = /obj/item/weapon/circuitboard/npc_manager
	light_color = LIGHT_COLOR_PINK
	tgui_interface = "NpcUnitConsole"

/obj/machinery/computer/npc_console/manager/proc/serialize_unit(var/mob/living/silicon/robot/npc_unit/U)
	var/datum/npc_borg_brain/B = U.npc_brain
	var/turf/A = get_turf(U)
	var/borg_location = "Unknown"
	if(!isnull(A))
		var/area_name = get_area_name(A)
		var/borg_x = A.x - get_world_x_offset(A.vz())
		var/borg_y = A.y - get_world_y_offset(A.vz())
		borg_location = "[area_name || "Unknown"] ([borg_x], [borg_y], [A.z])"

	var/obj/item/weapon/cell/Rcell = U.get_cell()
	var/charge = Rcell ? round(U.get_cell_charge_fraction() * NPC_PERCENT) : null
	var/health_pct = U.maxHealth > 0 ? round((max(U.health, 0) / U.maxHealth) * NPC_PERCENT) : 0
	var/status = B ? B.status_code() : (U.stat == DEAD ? NPC_CONSOLE_STATUS_DEAD : NPC_CONSOLE_STATUS_HALTED)
	var/in_dock = (U.npc_dock && !U.npc_dock.gcDestroyed && U.loc == U.npc_dock) ? TRUE : FALSE
	var/has_dock = ((U.npc_dock && !U.npc_dock.gcDestroyed) || (B && B.find_replacement_dock())) ? TRUE : FALSE
	var/can_resume = (B && (B.paused || B.halted) && !B.control_refusal()) ? TRUE : FALSE

	var/list/damaged = list()
	for(var/datum/robot_component/C in U.get_damaged_components(TRUE, TRUE, TRUE))
		if(C.installed == COMPONENT_BROKEN)
			damaged.Add("[C.name] (broken)")
		else if(C.brute_damage || C.electronics_damage)
			damaged.Add("[C.name] ([round(C.brute_damage)]B/[round(C.electronics_damage)]E)")
		else
			damaged.Add("[C.name] (disabled)")

	// Flattening and encoding the icon is by far the most expensive part of the telemetry.
	var/icon_key = ref(U)
	var/icon_look = "[U.icon]/[U.icon_state]/[length(U.overlays)]/[U.stat]"
	var/list/icon_entry = npc_console_icon_cache[icon_key]
	var/borgimage = null
	if(icon_entry && icon_entry[1] == icon_look && world.time < icon_entry[3] + NPC_CONSOLE_ICON_TTL)
		borgimage = icon_entry[2]
	else
		borgimage = iconsouth2base64(getFlatIconDeluxe(sort_image_datas(get_content_image_datas(U)), override_dir = SOUTH))
		npc_console_icon_cache[icon_key] = list(icon_look, borgimage, world.time)

	return list(
		"ref" = ref(U),
		"name" = U.name,
		"module" = U.module ? "[U.modtype] Module" : "No Module Installed",
		"modtype" = U.module ? U.modtype : null,
		"status" = status,
		"halt_reason" = (B && B.halted) ? B.halt_reason : null,
		"job_id" = (B && B.job && B.job.job_id) ? B.job.job_id : NPC_JOB_IDLE,
		"job_name" = (B && B.job) ? B.job.job_name : "Idle",
		"phase" = (B && B.job) ? B.job.trace_phase() : "idle",
		"goal" = (B && B.intent && B.intent.label) ? B.intent.label : null,
		"last_error" = (B && B.last_error && B.last_error != "-") ? B.last_error : null,
		"location" = borg_location,
		"in_dock" = in_dock,
		"health" = round(U.health),
		"max_health" = U.maxHealth,
		"health_pct" = health_pct,
		"brute" = round(U.getBruteLoss()),
		"burn" = round(U.getFireLoss()),
		"damaged_components" = damaged,
		"charge" = charge,
		"locked_down" = U.lockdown ? TRUE : FALSE,
		"emagged" = U.emagged ? TRUE : FALSE,
		"has_dock" = has_dock,
		"paused" = (B && B.paused) ? TRUE : FALSE,
		"hold_fire" = (B && B.hold_fire) ? TRUE : FALSE,
		"halted" = (B && B.halted) ? TRUE : FALSE,
		"can_resume" = can_resume,
		"borgimage" = borgimage,
	)

/obj/machinery/computer/npc_console/manager/ui_data(mob/user)
	var/list/data = list()
	data["can_control"] = allowed(user) ? TRUE : FALSE
	data["last_notice"] = last_notice
	data["last_notice_is_error"] = last_notice_is_error ? TRUE : FALSE

	var/list/jobs_data = list()
	var/list/jobs = npc_registered_jobs()
	for(var/id in jobs)
		var/datum/npc_borg_job/T = jobs[id]
		jobs_data.Add(list(list(
			"id" = id,
			"name" = initial(T.job_name),
			"desc" = initial(T.job_desc),
			"required_module" = initial(T.required_module_name),
		)))
	data["jobs"] = jobs_data

	var/list/needs_data = list()
	if(SSnpc_units && SSnpc_units.dispatcher)
		var/list/needs = SSnpc_units.dispatcher.department_needs()
		for(var/title in needs)
			needs_data.Add(list(list(
				"job" = title,
				"count" = needs[title],
			)))
	data["department_needs"] = needs_data

	var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
	var/list/hauler_targets_data = list()
	var/list/hauler_quotas_data = list()
	if(D)
		var/list/target_labels = list(
			NPC_HAULER_DEPT_SCIENCE = "Science",
			NPC_HAULER_DEPT_MECHANICS = "Mechanics",
			NPC_HAULER_DEPT_ENGINEERING = "Engineering",
			NPC_HAULER_DEPT_CARGO = "Cargo",
		)
		for(var/dept in target_labels)
			hauler_targets_data.Add(list(list(
				"id" = dept,
				"label" = target_labels[dept],
				"enabled" = D.hauler_general_targets[dept] ? TRUE : FALSE,
			)))
		var/list/quota_labels = list(
			NPC_HAULER_DEPT_MEDICAL = "Medical",
			NPC_HAULER_DEPT_SCIENCE = "Science",
			NPC_HAULER_DEPT_MECHANICS = "Mechanics",
		)
		for(var/dept in quota_labels)
			var/lim = D.hauler_plasma_limits[dept]
			hauler_quotas_data.Add(list(list(
				"id" = dept,
				"label" = quota_labels[dept],
				"limit" = lim,
				"unlimited" = (lim == NPC_HAULER_PLASMA_UNLIMITED) ? TRUE : FALSE,
				"delivered" = D.hauler_plasma_delivered[dept],
			)))
	data["hauler_general_targets"] = hauler_targets_data
	data["hauler_plasma_quotas"] = hauler_quotas_data
	data["hauler_plasma_max_limit"] = NPC_HAULER_PLASMA_MAX_LIMIT

	var/list/units_data = list()
	var/list/shown = list()
	for(var/mob/living/silicon/robot/npc_unit/U in npc_units)
		if(QDELETED(U))
			continue
		units_data.Add(list(serialize_unit(U)))
		shown += ref(U)
	for(var/key in npc_console_icon_cache)
		if(!(key in shown))
			npc_console_icon_cache -= key
	data["units"] = units_data
	return data

/obj/machinery/computer/npc_console/manager/perform_action(var/mob/user, var/action, var/list/params, var/skip_deploy_check = FALSE)
	if(!user || (stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		return FALSE
	if(action == "dismiss_notice")
		if(!allowed(user))
			return FALSE
		last_notice = null
		last_notice_is_error = FALSE
		return TRUE
	if(action in list("hauler_toggle_target", "hauler_set_plasma_limit", "hauler_reset_plasma"))
		if(!allowed(user))
			to_chat(user, "<span class='warning'>Access Denied.</span>")
			return FALSE
		var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
		if(!D)
			set_notice(user, "NPC dispatcher is unavailable.", TRUE)
			return FALSE
		switch(action)
			if("hauler_toggle_target")
				var/dept = params ? params["dept"] : null
				if(!istext(dept) || !(dept in D.hauler_general_targets))
					set_notice(user, "Unknown hauler target: [dept].", TRUE)
					return FALSE
				var/next_state = !D.hauler_general_targets[dept]
				D.hauler_general_targets[dept] = next_state
				set_notice(user, "Hauler general deliveries to [capitalize(dept)] [next_state ? "enabled" : "disabled"].", FALSE)
				log_game("[NPC_TRACE_PREFIX] [key_name(user)] set hauler general target [dept]=[next_state] via console.")
				return TRUE
			if("hauler_set_plasma_limit")
				var/dept = params ? params["dept"] : null
				if(!istext(dept) || !(dept in D.hauler_plasma_limits))
					set_notice(user, "Unknown plasma quota department: [dept].", TRUE)
					return FALSE
				if(params["unlimited"])
					D.hauler_plasma_limits[dept] = NPC_HAULER_PLASMA_UNLIMITED
					set_notice(user, "Set plasma quota for [capitalize(dept)] to Unlimited.", FALSE)
					log_game("[NPC_TRACE_PREFIX] [key_name(user)] set plasma quota [dept]=unlimited via console.")
					return TRUE
				var/raw_limit = text2num("[params["limit"]]")
				if(isnull(raw_limit))
					switch(dept)
						if(NPC_HAULER_DEPT_MEDICAL)
							raw_limit = NPC_HAULER_PLASMA_DEFAULT_MEDICAL
						if(NPC_HAULER_DEPT_SCIENCE)
							raw_limit = NPC_HAULER_PLASMA_DEFAULT_SCIENCE
						if(NPC_HAULER_DEPT_MECHANICS)
							raw_limit = NPC_HAULER_PLASMA_DEFAULT_MECHANICS
						else
							raw_limit = 0
				var/clamped = clamp(round(raw_limit), 0, NPC_HAULER_PLASMA_MAX_LIMIT)
				D.hauler_plasma_limits[dept] = clamped
				set_notice(user, "Set plasma quota for [capitalize(dept)] to [clamped] sheets.", FALSE)
				log_game("[NPC_TRACE_PREFIX] [key_name(user)] set plasma quota [dept]=[clamped] via console.")
				return TRUE
			if("hauler_reset_plasma")
				for(var/dept in D.hauler_plasma_delivered)
					D.hauler_plasma_delivered[dept] = 0
				set_notice(user, "Reset plasma delivery counts.", FALSE)
				log_game("[NPC_TRACE_PREFIX] [key_name(user)] reset hauler plasma counts via console.")
				return TRUE
	if(!(action in list("assign_job", "pause", "resume", "recall", "hold_fire")))
		return FALSE
	if(!allowed(user))
		to_chat(user, "<span class='warning'>Access Denied.</span>")
		return FALSE
	var/ref_str = params ? params["ref"] : null
	var/mob/living/silicon/robot/npc_unit/U = istext(ref_str) ? locate(ref_str) : null
	if(!istype(U) || U.gcDestroyed || !(U in npc_units))
		U = null
	if(!U || !U.npc_brain)
		set_notice(user, "Selected unit could not be found.", TRUE)
		return FALSE

	switch(action)
		if("assign_job")
			var/job_id = params["job_id"]
			var/job_type = null
			if(job_id != NPC_JOB_IDLE)
				job_type = npc_job_type_by_id(job_id)
				if(!job_type)
					set_notice(user, "Unknown job: [job_id].", TRUE)
					return FALSE
			var/err = U.npc_brain.assign_job(job_type, skip_deploy_check)
			if(err)
				set_notice(user, "Could not assign job to [U.name]: [err].", TRUE)
				return FALSE
			var/assigned_label = U.npc_brain.job ? U.npc_brain.job.job_name : "Idle"
			set_notice(user, "Assigned [U.name] to [assigned_label].", FALSE)
			log_game("[NPC_TRACE_PREFIX] [key_name(user)] assigned [U.name] to [assigned_label] via console.")
			return TRUE
		if("pause")
			var/err = U.npc_brain.pause("paused by [key_name(user)]")
			if(err)
				set_notice(user, "Could not pause [U.name]: [err].", TRUE)
				return FALSE
			set_notice(user, "Paused [U.name].", FALSE)
			log_game("[NPC_TRACE_PREFIX] [key_name(user)] paused [U.name] via console.")
			return TRUE
		if("resume")
			var/err = U.npc_brain.resume()
			if(err)
				set_notice(user, "Could not resume [U.name]: [err].", TRUE)
				return FALSE
			set_notice(user, "Resumed [U.name].", FALSE)
			log_game("[NPC_TRACE_PREFIX] [key_name(user)] resumed [U.name] via console.")
			return TRUE
		if("recall")
			var/err = U.npc_brain.recall_to_dock()
			if(err)
				set_notice(user, "Could not recall [U.name]: [err].", TRUE)
				return FALSE
			set_notice(user, "Recalled [U.name] to its dock.", FALSE)
			log_game("[NPC_TRACE_PREFIX] [key_name(user)] recalled [U.name] to dock via console.")
			return TRUE
		if("hold_fire")
			var/on = params["hold_fire"] ? TRUE : FALSE
			var/err = U.npc_brain.set_hold_fire(on)
			if(err)
				set_notice(user, "Could not change the hold fire order of [U.name]: [err].", TRUE)
				return FALSE
			set_notice(user, "[U.name] [on ? "holds fire and only retreats" : "may defend itself"].", FALSE)
			log_game("[NPC_TRACE_PREFIX] [key_name(user)] set hold fire [on ? "on" : "off"] for [U.name] via console.")
			return TRUE
	return FALSE

/obj/item/weapon/circuitboard/npc_manager
	name = "Circuit board (Autonomous Unit Control)"
	desc = "A circuit board for running a computer used to monitor autonomous cyborg units and assign jobs."
	build_path = /obj/machinery/computer/npc_console/manager
	origin_tech = Tc_PROGRAMMING + "=4"
