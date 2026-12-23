/*
	Autonomous Unit Control console, circuitboard, and R&D design.

	Shows live NPC units (health, damaged components, cell charge, location, current job,
	and phase) and lets authorized operators assign or clear jobs, pause or resume units, and
	recall them to their docks. Authorized means robotics, the RD, the QM or the Captain
	(`req_one_access` below): the departments the units are built by and work for, and the
	station's command. The other heads of staff have no say over them. Kept inside
	code/modules/npc/ without modifying base robotics or station maps.

	Access is checked three times: to open the window (`attack_hand`), on every action
	(`ui_act`, `perform_action`), and in the data (`can_control`), which turns the window
	read-only for an operator who loses access while it is open.
*/

var/global/list/npc_console_icon_cache = list()

/// The flat south-facing picture of `U` for the console, as base64. Flattening and encoding the
/// icon is by far the most expensive part of the telemetry, and the data is rebuilt for every open
/// window on every UI tick: the picture is made again only when the unit's look changes, or after
/// `NPC_CONSOLE_ICON_TTL`.
/proc/npc_console_unit_icon(var/mob/living/silicon/robot/npc_unit/U)
	var/key = ref(U)
	var/look = "[U.icon]/[U.icon_state]/[length(U.overlays)]/[U.stat]"
	var/list/entry = npc_console_icon_cache[key]
	if(entry && entry[1] == look && world.time < entry[3] + NPC_CONSOLE_ICON_TTL)
		return entry[2]
	var/picture = iconsouth2base64(getFlatIconDeluxe(sort_image_datas(get_content_image_datas(U)), override_dir = SOUTH))
	npc_console_icon_cache[key] = list(look, picture, world.time)
	return picture

/obj/machinery/computer/npc_manager
	name = "autonomous unit control"
	desc = "Used to monitor autonomous cyborg units, inspect their health and location, and assign jobs."
	icon = 'icons/obj/computer.dmi'
	icon_state = "robot"
	req_one_access = list(access_robotics, access_rd, access_qm, access_captain)
	circuit = /obj/item/weapon/circuitboard/npc_manager
	light_color = LIGHT_COLOR_PINK

	/// Last feedback line shown inside the UI banner.
	var/last_notice = null
	var/last_notice_is_error = FALSE

/obj/machinery/computer/npc_manager/attack_paw(var/mob/user as mob)
	return attack_hand(user)

/obj/machinery/computer/npc_manager/attack_hand(var/mob/user as mob)
	if(..())
		return
	if(!allowed(user))
		to_chat(user, "<span class='warning'>Access Denied.</span>")
		return
	tgui_interact(user)

/// An emag shorts the access lock: `emagged` is set, which shows on examine, and the access lists
/// themselves are kept so that the lock can be restored.
/obj/machinery/computer/npc_manager/emag_act(mob/user)
	..()
	emagged = TRUE
	if(user)
		to_chat(user, "<span class='warning'>You disable the console's access requirement.</span>")

/obj/machinery/computer/npc_manager/allowed(var/atom/A)
	if(emagged)
		return A ? TRUE : FALSE
	return ..()

/obj/machinery/computer/npc_manager/examine(mob/user)
	..()
	if(emagged)
		to_chat(user, "<span class='warning'>Its access lock has been shorted out. A multitool in authorized hands would reset it.</span>")

/// A multitool resets a shorted access lock, for somebody the restored lock lets in.
/obj/machinery/computer/npc_manager/attackby(var/obj/item/I, var/mob/user)
	if(emagged && ismultitool(I))
		emagged = FALSE
		if(allowed(user))
			to_chat(user, "<span class='notice'>You reset the console's access lock.</span>")
		else
			emagged = TRUE
			to_chat(user, "<span class='warning'>Access Denied.</span>")
		return
	return ..()

/obj/machinery/computer/npc_manager/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "NpcUnitConsole", name)
		ui.open()

/// Resolves a `\ref` string to a live autonomous unit, or returns null.
/obj/machinery/computer/npc_manager/proc/find_unit(var/ref_str)
	if(!istext(ref_str))
		return null
	var/mob/living/silicon/robot/npc_unit/U = locate(ref_str)
	if(!istype(U) || U.gcDestroyed || !(U in npc_units))
		return null
	return U

/// Formats damaged, broken, or disabled robot components for console display.
/obj/machinery/computer/npc_manager/proc/unit_damaged_components(var/mob/living/silicon/robot/npc_unit/U)
	var/list/out = list()
	for(var/datum/robot_component/C in U.get_damaged_components(TRUE, TRUE, TRUE))
		if(C.installed == COMPONENT_BROKEN)
			out.Add("[C.name] (broken)")
		else if(C.brute_damage || C.electronics_damage)
			out.Add("[C.name] ([round(C.brute_damage)]B/[round(C.electronics_damage)]E)")
		else
			out.Add("[C.name] (disabled)")
	return out

/// Builds the TGUI payload entry for a single autonomous unit.
/obj/machinery/computer/npc_manager/proc/serialize_unit(var/mob/living/silicon/robot/npc_unit/U)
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
		"damaged_components" = unit_damaged_components(U),
		"charge" = charge,
		"locked_down" = U.lockdown ? TRUE : FALSE,
		"emagged" = U.emagged ? TRUE : FALSE,
		"has_dock" = has_dock,
		"paused" = (B && B.paused) ? TRUE : FALSE,
		"halted" = (B && B.halted) ? TRUE : FALSE,
		"can_resume" = can_resume,
		"borgimage" = npc_console_unit_icon(U),
	)

/// Serializes all registered job definitions for the assignment selector.
/obj/machinery/computer/npc_manager/proc/build_jobs_list()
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
	return jobs_data

/// Serializes unfilled station crew positions from the shared dispatcher.
/obj/machinery/computer/npc_manager/proc/build_needs_list()
	var/list/needs_data = list()
	if(!SSnpc_units || !SSnpc_units.dispatcher)
		return needs_data
	var/list/needs = SSnpc_units.dispatcher.department_needs()
	for(var/title in needs)
		needs_data.Add(list(list(
			"job" = title,
			"count" = needs[title],
		)))
	return needs_data

/obj/machinery/computer/npc_manager/ui_data(mob/user)
	var/list/data = list()
	data["can_control"] = allowed(user) ? TRUE : FALSE
	data["last_notice"] = last_notice
	data["last_notice_is_error"] = last_notice_is_error ? TRUE : FALSE
	data["jobs"] = build_jobs_list()
	data["department_needs"] = build_needs_list()

	var/list/units_data = list()
	var/list/shown = list()
	for(var/mob/living/silicon/robot/npc_unit/U in npc_units)
		if(QDELETED(U))
			continue
		units_data.Add(list(serialize_unit(U)))
		shown += ref(U)
	// Pictures of units that are gone are dropped.
	for(var/key in npc_console_icon_cache)
		if(!(key in shown))
			npc_console_icon_cache -= key
	data["units"] = units_data
	return data

/// Records a notice banner message and notifies the acting user in chat.
/obj/machinery/computer/npc_manager/proc/set_notice(var/mob/user, var/message, var/is_error = FALSE)
	last_notice = message
	last_notice_is_error = is_error
	if(user)
		to_chat(user, "<span class='[is_error ? "warning" : "notice"]'>[message]</span>")

/// Executes an operator console command against an NPC unit, enforcing access and machine state.
/obj/machinery/computer/npc_manager/proc/perform_action(var/mob/user, var/action, var/list/params, var/skip_deploy_check = FALSE)
	if(!user || (stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		return FALSE
	if(action == "dismiss_notice")
		if(!allowed(user))
			return FALSE
		last_notice = null
		last_notice_is_error = FALSE
		return TRUE
	if(!(action in list("assign_job", "pause", "resume", "recall")))
		return FALSE
	if(!allowed(user))
		to_chat(user, "<span class='warning'>Access Denied.</span>")
		return FALSE
	var/mob/living/silicon/robot/npc_unit/U = params ? find_unit(params["ref"]) : null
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
	return FALSE

/obj/machinery/computer/npc_manager/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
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

/obj/item/weapon/circuitboard/npc_manager
	name = "Circuit board (Autonomous Unit Control)"
	desc = "A circuit board for running a computer used to monitor autonomous cyborg units and assign jobs."
	build_path = /obj/machinery/computer/npc_manager
	origin_tech = Tc_PROGRAMMING + "=4"
