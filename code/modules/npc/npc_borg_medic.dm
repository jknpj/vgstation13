/datum/npc_borg_job/medic
	job_id = "medic"
	job_name = "Medical Officer"
	job_desc = "Triages and treats injured crew in Medbay with medical kits, hypospray, sleepers, and IV drips (strictly excluding Virology)."
	required_module_name = MEDICAL_MODULE
	station_job_path = /datum/job/doctor

	var/turf/home_turf = null
	var/obj/machinery/sleeper/sleeper = null
	var/obj/machinery/bodyscanner/bodyscanner = null
	var/obj/machinery/iv_drip/iv_drip = null
	var/obj/machinery/chem_dispenser/chem_dispenser = null
	var/obj/machinery/chem_master/chem_master = null
	var/obj/structure/table/pill_table = null
	var/obj/machinery/atmospherics/unary/cryo_cell/cryo_cell = null
	var/obj/machinery/reagentgrinder/reagent_grinder = null
	var/atom/optable = null
	var/obj/machinery/computer/cloning/cloning_console = null
	var/obj/machinery/dna_scannernew/clone_scanner = null
	var/obj/machinery/cloning/clonepod/clone_pod = null
	var/obj/structure/morgue/target_morgue = null

	var/mob/living/carbon/human/patient = null
	var/mob/living/carbon/human/corpse = null
	var/mob/living/carbon/human/post_clone_patient = null
	var/obj/item/weapon/reagent_containers/blood_container = null

	var/obj/item/weapon/reagent_containers/glass/beaker/pill_beaker = null
	var/pill_target = null
	var/list/pill_steps = null
	var/pill_yield = 0
	var/pill_step_idx = 0
	var/energy_wait_ticks = 0
	var/energy_timeouts = 0
	var/turf/pill_made_turf = null
	var/pill_backoff_until = 0

	var/obj/item/weapon/reagent_containers/glass/beaker/cryo_beaker = null
	var/obj/machinery/atmospherics/unary/cryo_cell/cryo_stock_target = null
	var/obj/item/stack/sheet/mineral/plasma/cryo_plasma_sheet = null
	var/cryo_stage = null
	var/list/cryo_steps = null
	var/cryo_step_idx = 0
	var/cryo_backoff_until = 0
	var/cryo_patient_start_time = 0
	var/cryo_patient_last_dmg = -1
	var/cryo_eject_tries = 0
	var/cryo_eject_pending = FALSE
	var/cryo_refused_for_patient = FALSE

	var/surgery_zone = null
	var/surgery_steps_done = 0
	var/surgery_fails = 0
	var/surgery_closing_only = FALSE
	var/surgery_step_active = FALSE
	var/surgery_step_is_clamp = FALSE
	var/surgery_prev_sig = null
	var/surgery_refused_for_patient = FALSE
	var/surgery_retry_time = 0

	var/clone_scan_tries = 0
	var/clone_next_scan_time = 0
	var/clone_scan_waiting = FALSE
	var/clone_wait_start = 0
	var/mob/living/carbon/human/clone_growing = null
	var/corpse_step = null
	var/corpse_step_tries = 0
	var/clone_rejoin_time = 0
	var/clone_target_ckey = null
	var/clone_target_name = null

	var/state = MED_STATE_RESOLVE
	var/resolved = FALSE
	var/next_resolve_time = 0
	var/standby_until = 0
	var/next_patient_scan = 0
	var/iv_backoff_until = 0
	var/pipeline_tries = 0
	var/pipeline_first_fail = 0
	var/walk_blocked_since = 0
	var/walk_block_last = 0
	var/sleeper_wait_since = 0
	var/patient_scanned = FALSE
	var/patient_infected = FALSE
	var/sleeper_crit_refused = FALSE
	var/care_refused_sig = null
	var/care_refused_health = 0
	var/list/warned = list()
	/// Only these may be taken back out of a machine with something in them; anything else is somebody's chemistry.
	var/list/own_beakers = list()
	var/list/deferred = list()
	var/list/crit_holds = list()
	var/list/doctor_calls = list()
	var/list/bed_state = list("bed" = null, "patient" = null)

	var/return_route_len = 0
	var/return_route_time = 0
	var/obj/machinery/recharge_station/npc_dock/return_route_dock = null

/// What the unit knew of a critical patient when it could do no more for them.
/datum/npc_med_crit_hold
	var/next_check = 0
	var/health = 0
	var/care_sig = null
	var/sleeper_refused = FALSE
	var/cryo_refused = FALSE
	var/doctor_called = FALSE

/datum/npc_borg_job/medic/New(var/datum/npc_borg_brain/new_brain)
	..()
	if(new_brain && SSnpc_units && SSnpc_units.dispatcher)
		crit_holds = SSnpc_units.dispatcher.med_crit_holds
		doctor_calls = SSnpc_units.dispatcher.med_doctor_calls

/datum/npc_borg_job/medic/Destroy()
	if(body && !body.gcDestroyed && patient && body.pulling == patient)
		body.stop_pulling()
	if(body && !body.gcDestroyed && bed_state && bed_state["bed"] && body.pulling == bed_state["bed"])
		body.stop_pulling()
	if(bed_state && bed_state["bed"])
		npc_release_box(bed_state["bed"], brain)
	bed_state = null
	if(patient)
		npc_release_box(patient, brain)
	if(iv_drip)
		npc_release_box(iv_drip, brain)
	if(blood_container)
		npc_release_box(blood_container, brain)
	reset_pill_batch()
	reset_cryo_batch()
	release_corpse()
	if(body && !body.gcDestroyed)
		body.forbidden_areas = null
	home_turf = null
	sleeper = null
	bodyscanner = null
	iv_drip = null
	chem_dispenser = null
	chem_master = null
	pill_table = null
	cryo_cell = null
	reagent_grinder = null
	optable = null
	cloning_console = null
	clone_scanner = null
	clone_pod = null
	clone_growing = null
	deferred = null
	crit_holds = null
	doctor_calls = null
	target_morgue = null
	patient = null
	post_clone_patient = null
	blood_container = null
	warned = null
	own_beakers = null
	return_route_dock = null
	return ..()

/datum/npc_borg_job/medic/trace_job()
	return job_id

/datum/npc_borg_job/medic/trace_phase()
	return state

/datum/npc_borg_job/medic/on_deployed()
	if(!body || body.gcDestroyed)
		return
	body.forbidden_areas = npc_med_forbidden_areas()
	body.a_intent = I_HELP
	if(brain && brain.actor)
		brain.actor.api_set_zone(LIMB_CHEST)

/datum/npc_borg_job/medic/proc/set_state(var/new_state)
	state = new_state

/datum/npc_borg_job/medic/proc/warn_once(var/key, var/message)
	if(warned[key])
		return
	warned[key] = TRUE
	message_admins("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] [message]")

/datum/npc_borg_job/medic/proc/adopt_beaker(var/obj/item/weapon/reagent_containers/B)
	if(!B)
		return
	if(!(B in own_beakers))
		own_beakers += B
	npc_claim_box(B, brain)

/datum/npc_borg_job/medic/proc/container_in_use(var/obj/item/weapon/reagent_containers/container, var/obj/item/mine = null)
	if(!container || container == mine || (container in own_beakers))
		return FALSE
	return (container.reagents && container.reagents.total_volume) ? TRUE : FALSE

/datum/npc_borg_job/medic/proc/chemistry_in_use(var/obj/item/mine = null)
	if(chem_dispenser && container_in_use(chem_dispenser.container, mine))
		return TRUE
	if(chem_master && container_in_use(chem_master.container, mine))
		return TRUE
	if(chem_master && chem_master.reagents && chem_master.reagents.total_volume)
		return TRUE
	return FALSE


/datum/npc_borg_job/medic/proc/walk_has_no_route()
	return brain && brain.actor && brain.actor.last_walk_result == NPC_WALK_FAILED && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE

/datum/npc_borg_job/medic/proc/walk_to_interact(var/atom/target)
	if(!target || !brain || !brain.actor)
		return FALSE
	var/turf/stand = npc_med_standable_for(target, body)
	if(stand)
		return brain.actor.api_walk_to(stand, TRUE, TRUE, NPC_ROUTE_WALK)
	return brain.actor.api_walk_beside(target, NPC_ROUTE_WALK)

/datum/npc_borg_job/medic/proc/open_incision()
	if(!patient || patient.gcDestroyed || patient.stat == DEAD || !surgery_zone)
		return null
	var/datum/organ/external/O = patient.get_organ(surgery_zone)
	return (O && O.open > 0) ? O : null

/datum/npc_borg_job/medic/proc/hold_open_incision(var/reason)
	warn_once("surg_open_[ref(patient)]", "CANNOT CLOSE the open [surgery_zone] incision on [patient ? patient.name : "its patient"] ([reason]); staying with the patient. A surgeon is needed.")
	surgery_retry_time = world.time + NPC_MED_SURGERY_RETRY
	pipeline_tries = 0

/datum/npc_borg_job/medic/proc/release_patient()
	if(open_incision())
		warn_once("surg_left_[ref(patient)]", "is letting go of [patient.name] with the [surgery_zone] incision still OPEN. A surgeon is needed.")
	if(body && !body.gcDestroyed && patient && body.pulling == patient && brain && brain.actor)
		brain.actor.api_release()
	if(patient)
		npc_release_box(patient, brain)
	if(iv_drip)
		if(!iv_drip.gcDestroyed && iv_drip.attached && (!patient || iv_drip.attached == patient) && brain && brain.actor && body && body.Adjacent(iv_drip))
			brain.actor.api_iv_attach(iv_drip, null)
		npc_release_box(iv_drip, brain)
	if(blood_container)
		npc_release_box(blood_container, brain)
	patient = null
	iv_drip = null
	blood_container = null
	patient_scanned = FALSE
	patient_infected = FALSE
	sleeper_crit_refused = FALSE
	care_refused_sig = null
	sleeper_wait_since = 0
	pipeline_tries = 0
	cryo_patient_start_time = 0
	cryo_patient_last_dmg = -1
	cryo_eject_tries = 0
	cryo_eject_pending = FALSE
	cryo_refused_for_patient = FALSE
	surgery_zone = null
	surgery_steps_done = 0
	surgery_fails = 0
	surgery_closing_only = FALSE
	surgery_step_active = FALSE
	surgery_step_is_clamp = FALSE
	surgery_prev_sig = null
	surgery_refused_for_patient = FALSE
	surgery_retry_time = 0
	iv_backoff_until = 0

/datum/npc_borg_job/medic/proc/find_preempting_crit()
	if(world.time < next_patient_scan)
		return null
	next_patient_scan = world.time + NPC_MED_SCAN_INTERVAL
	var/mob/living/carbon/human/crit = npc_med_find_patient(body.z, brain, null, deferred, waiting_holds())
	return (crit && crit.health <= NPC_MED_CRIT_HEALTH) ? crit : null

/// A "no" stands for `NPC_MED_CHORE_RECHECK`: the check plans a recipe and scans the room.
/datum/npc_borg_job/medic/proc/cryo_stock_due()
	if(world.time < cryo_backoff_until)
		return FALSE
	if(can_stock_cryo())
		return TRUE
	cryo_backoff_until = world.time + NPC_MED_CHORE_RECHECK
	return FALSE

/datum/npc_borg_job/medic/proc/pill_batch_due()
	if(world.time < pill_backoff_until)
		return null
	var/target_chem = next_pill_target()
	if(!target_chem)
		pill_backoff_until = world.time + NPC_MED_CHORE_RECHECK
	return target_chem

/datum/npc_borg_job/medic/proc/set_patient(var/mob/living/carbon/human/H)
	if(H == patient)
		return
	release_patient()
	patient = H
	if(patient)
		npc_claim_box(patient, brain)
		var/datum/npc_med_crit_hold/hold = crit_holds[patient]
		if(hold)
			sleeper_crit_refused = hold.sleeper_refused
			cryo_refused_for_patient = hold.cryo_refused
			care_refused_sig = hold.care_sig
			care_refused_health = hold.health

/// Needs both the failure count and `NPC_MED_PIPELINE_FAIL_TIME`: three thinks alone are no wait at all.
/datum/npc_borg_job/medic/proc/pipeline_fail(var/reason, var/blocked_by_mover = FALSE)
	if(!pipeline_tries)
		pipeline_first_fail = world.time
	pipeline_tries++
	var/spent = blocked_by_mover || (pipeline_tries >= NPC_MED_MAX_PIPELINE_TRIES && world.time - pipeline_first_fail >= NPC_MED_PIPELINE_FAIL_TIME)
	if(!spent)
		return FALSE
	if(open_incision())
		// Never stand by or blacklist a patient who is lying open.
		hold_open_incision(reason)
		return FALSE
	var/datum/npc_actor/A = brain ? brain.actor : null
	var/mover = blocked_by_mover || (A && (A.last_queue_blocked_by_movable || world.time - A.mover_block_time <= NPC_MOVER_BLOCK_MEMORY))
	var/leave_alone = mover ? NPC_MED_MOVER_BLACKLIST_TIME : NPC_BLACKLIST_TIME
	warn_once("pipe_[state]", "medical pipeline [state] stalled ([reason]); entering standby.")
	if(patient)
		if(brain && brain.memory)
			brain.memory.note_unreachable(patient, leave_alone)
		release_patient()
	else
		// Only a job that was about the corpse gives the corpse up.
		give_up_corpse(leave_alone)
	pipeline_tries = 0
	standby_until = world.time + NPC_MED_STANDBY_TIME
	set_state(MED_STATE_STANDBY)
	return TRUE

/datum/npc_borg_job/medic/proc/route_blocked_too_long()
	var/datum/npc_actor/A = brain ? brain.actor : null
	if(!A || A.mover_block_time <= walk_block_last)
		return FALSE
	if(!walk_blocked_since || A.mover_block_time - walk_block_last > NPC_MED_WALK_BLOCKED_WAIT)
		walk_blocked_since = A.mover_block_time
	walk_block_last = A.mover_block_time
	if(walk_block_last - walk_blocked_since < NPC_MED_WALK_BLOCKED_WAIT)
		return FALSE
	walk_blocked_since = 0
	return TRUE

/datum/npc_borg_job/medic/proc/route_blocked()
	var/datum/npc_actor/A = brain.actor
	var/reason = "the way is blocked by [A.mover_block_mob ? A.mover_block_mob.name : "somebody"] standing in it"
	if(state in list(MED_STATE_CRYO_PREP, MED_STATE_CRYO_GRIND, MED_STATE_CRYO_DISPENSE, MED_STATE_CRYO_MIX, MED_STATE_CRYO_LOAD))
		abort_cryo_batch(reason)
	else if(state in list(MED_STATE_PILL_PREP, MED_STATE_PILL_DISPENSE, MED_STATE_PILL_MIX, MED_STATE_PILL_MAKE, MED_STATE_PILL_GATHER, MED_STATE_PILL_DELIVER))
		abort_pill_batch(reason)
	else
		pipeline_fail(reason, TRUE)

/datum/npc_borg_job/medic/deploy_check(var/turf/T)
	if(!T)
		return "no spawn turf"
	var/turf/med_floor = npc_med_find_home_turf(T.z)
	if(!med_floor)
		return "no non-virology medbay floor on z[T.z]"
	var/has_machine = npc_med_find_machine(/obj/machinery/sleeper, T.z) || npc_med_find_machine(/obj/machinery/bodyscanner, T.z) || npc_med_find_machine(/obj/machinery/chem_dispenser, T.z) || npc_med_find_machine(/obj/machinery/optable, T.z) || npc_med_find_machine(/obj/machinery/iv_drip, T.z, null, null, FALSE) || npc_med_find_cryo_cell(T.z) || npc_med_find_cloning_console(T.z)
	if(!has_machine)
		return "no usable medbay machinery on z[T.z]"
	return null

/datum/npc_borg_job/medic/proc/resolve()
	var/z = body ? body.z : 0
	if(!z)
		return FALSE
	if(resolved && home_turf && !home_turf.gcDestroyed && !npc_med_is_forbidden_area(get_area(home_turf)))
		if(!sleeper || sleeper.gcDestroyed || (sleeper.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
			sleeper = npc_med_find_machine(/obj/machinery/sleeper, z, get_turf(body), brain, TRUE)
		if(!bodyscanner || bodyscanner.gcDestroyed || (bodyscanner.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
			bodyscanner = npc_med_find_machine(/obj/machinery/bodyscanner, z, get_turf(body), brain, FALSE)
		if(!chem_dispenser || chem_dispenser.gcDestroyed || (chem_dispenser.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
			chem_dispenser = npc_med_find_machine(/obj/machinery/chem_dispenser, z, get_turf(body), brain, FALSE)
		if(!chem_master || chem_master.gcDestroyed || (chem_master.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
			chem_master = npc_med_find_machine(/obj/machinery/chem_master, z, get_turf(body), brain, FALSE)
		if(!pill_table || pill_table.gcDestroyed)
			pill_table = npc_med_find_pill_table(z, get_turf(chem_master) || home_turf, brain)
		if(!cryo_cell || cryo_cell.gcDestroyed || (cryo_cell.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
			cryo_cell = npc_med_find_cryo_cell(z, get_turf(body), brain, patient)
		if(!reagent_grinder || reagent_grinder.gcDestroyed || (reagent_grinder.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
			reagent_grinder = npc_med_find_machine(/obj/machinery/reagentgrinder, z, get_turf(body), brain, FALSE)
		if(!optable || optable.gcDestroyed)
			optable = npc_med_find_optable(z, get_turf(body), brain, patient)
		if(!cloning_console || cloning_console.gcDestroyed || (cloning_console.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
			cloning_console = npc_med_find_cloning_console(z, get_turf(body), brain)
		if(cloning_console && (!clone_scanner || clone_scanner.gcDestroyed))
			clone_scanner = npc_med_find_clone_scanner(cloning_console, corpse)
		// Without this an idle unit past its first retry interval re-entered RESOLVE every cycle.
		next_resolve_time = world.time + NPC_MED_RESOLVE_RETRY
		return TRUE
	if(resolved && world.time < next_resolve_time)
		return FALSE
	resolved = TRUE
	next_resolve_time = world.time + NPC_MED_RESOLVE_RETRY
	body.forbidden_areas = npc_med_forbidden_areas()
	home_turf = npc_med_find_home_turf(z)
	sleeper = npc_med_find_machine(/obj/machinery/sleeper, z, get_turf(body), brain, TRUE)
	bodyscanner = npc_med_find_machine(/obj/machinery/bodyscanner, z, get_turf(body), brain, FALSE)
	chem_dispenser = npc_med_find_machine(/obj/machinery/chem_dispenser, z, get_turf(body), brain, FALSE)
	chem_master = npc_med_find_machine(/obj/machinery/chem_master, z, get_turf(body), brain, FALSE)
	pill_table = npc_med_find_pill_table(z, get_turf(chem_master) || home_turf, brain)
	cryo_cell = npc_med_find_cryo_cell(z, get_turf(body), brain, patient)
	reagent_grinder = npc_med_find_machine(/obj/machinery/reagentgrinder, z, get_turf(body), brain, FALSE)
	optable = npc_med_find_optable(z, get_turf(body), brain, patient)
	cloning_console = npc_med_find_cloning_console(z, get_turf(body), brain)
	clone_scanner = cloning_console ? npc_med_find_clone_scanner(cloning_console, corpse) : null
	if(!sleeper)
		warn_once("no_sleeper", "found no powered non-virology sleeper on z[z]; falling back to manual/IV care.")
	return home_turf ? TRUE : FALSE

/datum/npc_borg_job/medic/work()
	if(stopped() || !brain.actor)
		return
	// Never hold virology targets or stay inside a forbidden area.
	if(body.forbidden_areas != npc_med_forbidden_areas() && !length(body.forbidden_areas))
		body.forbidden_areas = npc_med_forbidden_areas()
	if(patient && npc_med_is_forbidden_atom(patient))
		release_patient()
		set_state(MED_STATE_TRIAGE)
	if(route_blocked_too_long())
		route_blocked()
		return
	// A critical patient preempts pill and cryomix synthesis in the same think.
	if(state in list(MED_STATE_PILL_PREP, MED_STATE_PILL_DISPENSE, MED_STATE_PILL_MIX, MED_STATE_PILL_MAKE, MED_STATE_PILL_GATHER, MED_STATE_PILL_DELIVER))
		var/mob/living/carbon/human/crit = find_preempting_crit()
		if(crit)
			reset_pill_batch()
			set_patient(crit)
			set_state(MED_STATE_TRIAGE)
			return
	if(state in list(MED_STATE_CRYO_PREP, MED_STATE_CRYO_GRIND, MED_STATE_CRYO_DISPENSE, MED_STATE_CRYO_MIX, MED_STATE_CRYO_LOAD))
		var/mob/living/carbon/human/crit = find_preempting_crit()
		if(crit)
			reset_cryo_batch()
			set_patient(crit)
			set_state(MED_STATE_TRIAGE)
			return
	// Standing by a growing clone is for when nobody needs the unit.
	if(state == MED_STATE_CLONE_WAIT)
		if(clone_came_out())
			end_clone_wait()
			set_state(MED_STATE_POST_CLONE)
			return
		if(world.time >= next_patient_scan)
			next_patient_scan = world.time + NPC_MED_SCAN_INTERVAL
			var/mob/living/carbon/human/waiting = npc_med_find_patient(body.z, brain, null, deferred, waiting_holds())
			if(waiting)
				end_clone_wait()
				set_patient(waiting)
				set_state(MED_STATE_TRIAGE)
				return
	// The dead and a fresh clone can wait; somebody dying cannot.
	if(state in list(MED_STATE_CLONE_SCAN, MED_STATE_CLONE_START, MED_STATE_POST_CLONE))
		var/mob/living/carbon/human/crit = find_preempting_crit()
		if(crit)
			release_corpse()
			post_clone_patient = null
			end_clone_wait()
			set_patient(crit)
			set_state(MED_STATE_TRIAGE)
			return
	if(state == MED_STATE_MORGUE)
		var/mob/living/carbon/human/crit = find_preempting_crit()
		if(crit)
			leave_tray()
			release_corpse()
			set_patient(crit)
			set_state(MED_STATE_TRIAGE)
			return
	switch(state)
		if(MED_STATE_RESOLVE)
			st_resolve()
		if(MED_STATE_TRIAGE)
			st_triage()
		if(MED_STATE_STABILIZE)
			st_stabilize()
		if(MED_STATE_SCAN)
			st_scan()
		if(MED_STATE_SLEEPER)
			st_sleeper()
		if(MED_STATE_IV)
			st_iv()
		if(MED_STATE_MANUAL)
			st_manual()
		if(MED_STATE_PILL_PREP)
			st_pill_prep()
		if(MED_STATE_PILL_DISPENSE)
			st_pill_dispense()
		if(MED_STATE_PILL_MIX)
			st_pill_mix()
		if(MED_STATE_PILL_MAKE)
			st_pill_make()
		if(MED_STATE_PILL_GATHER)
			st_pill_gather()
		if(MED_STATE_PILL_DELIVER)
			st_pill_deliver()
		if(MED_STATE_CRYO_PREP)
			st_cryo_prep()
		if(MED_STATE_CRYO_GRIND)
			st_cryo_grind()
		if(MED_STATE_CRYO_DISPENSE)
			st_cryo_dispense()
		if(MED_STATE_CRYO_MIX)
			st_cryo_mix()
		if(MED_STATE_CRYO_LOAD)
			st_cryo_load()
		if(MED_STATE_CRYO_ON)
			st_cryo_on()
		if(MED_STATE_SURGERY_SETUP)
			st_surgery_setup()
		if(MED_STATE_SURGERY_STEP)
			st_surgery_step()
		if(MED_STATE_CLONE_SCAN)
			st_clone_scan()
		if(MED_STATE_CLONE_START)
			st_clone_start()
		if(MED_STATE_CLONE_WAIT)
			st_clone_wait()
		if(MED_STATE_POST_CLONE)
			st_post_clone()
		if(MED_STATE_MORGUE)
			st_morgue()
		if(MED_STATE_STANDBY)
			st_standby()

/datum/npc_borg_job/medic/proc/st_resolve()
	if(resolve())
		set_state(MED_STATE_TRIAGE)
	else
		set_state(MED_STATE_STANDBY)

/datum/npc_borg_job/medic/proc/validate_patient()
	if(!patient || patient.gcDestroyed || patient.stat == DEAD || npc_med_is_forbidden_area(get_area(patient)))
		release_patient()
		return FALSE
	var/inside_ours = (sleeper && patient.loc == sleeper) || (bodyscanner && patient.loc == bodyscanner) || (cryo_cell && patient.loc == cryo_cell)
	if(!isturf(patient.loc) && !inside_ours)
		release_patient()
		return FALSE
	if(!npc_med_human_needs_care(patient))
		if(!inside_ours)
			release_patient()
			return FALSE
	return TRUE

/datum/npc_borg_job/medic/proc/held_corpse()
	if(!corpse)
		return null
	if(corpse.gcDestroyed || corpse.stat != DEAD || istype(corpse.loc, /obj/structure/morgue) || npc_med_is_forbidden_atom(corpse) || npc_med_corpse_in_use(corpse, body))
		release_corpse()
		return null
	return corpse

/datum/npc_borg_job/medic/proc/st_triage()
	if(!resolved && !resolve())
		set_state(MED_STATE_STANDBY)
		return
	if(world.time < standby_until)
		set_state(MED_STATE_STANDBY)
		return

	validate_patient()
	// Continue an active machine cycle before picking someone else.
	if(patient && sleeper && patient.loc == sleeper)
		set_state(MED_STATE_SLEEPER)
		return
	if(patient && cryo_cell && patient.loc == cryo_cell)
		set_state(MED_STATE_CRYO_ON)
		return
	if(patient && bodyscanner && patient.loc == bodyscanner)
		set_state(MED_STATE_SCAN)
		return
	// An incision this unit opened comes before everything else, awake patient or not.
	if(open_incision())
		set_state(MED_STATE_SURGERY_SETUP)
		return
	if(patient && npc_med_on_surgery_surface(patient) && npc_med_patient_anesthetized(patient))
		var/datum/organ/external/open_limb = npc_med_find_surgery_limb(patient)
		if(open_limb && open_limb.open > 0)
			surgery_zone = open_limb.name
			set_state(MED_STATE_SURGERY_SETUP)
			return

	// Looking round the room walks every mob in the world, so it is not done every think.
	var/fresh_look = (world.time >= next_patient_scan) ? TRUE : FALSE
	if(fresh_look)
		next_patient_scan = world.time + NPC_MED_SCAN_INTERVAL
	var/mob/living/carbon/human/best = fresh_look ? npc_med_find_patient(body.z, brain, patient, deferred, waiting_holds()) : patient
	if(best && best.health <= NPC_MED_CRIT_HEALTH)
		if(!patient || best != patient)
			set_patient(best)
	else
		// A clone that has just come out of the pod comes before non-critical care.
		if(clone_came_out())
			release_patient()
			set_state(MED_STATE_POST_CLONE)
			return
		// A clonable corpse beats non-critical treatment.
		if(cloning_console && !cloning_console.gcDestroyed && !(cloning_console.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
			// Records already in the console are not a reason to act: only a corpse this unit scanned is cloned.
			if(clone_scanner && !clone_scanner.gcDestroyed)
				var/mob/living/carbon/human/cand_corpse = fresh_look ? npc_med_find_corpse(body.z, brain, corpse, clone_scanner) : held_corpse()
				if(cand_corpse && npc_med_corpse_clonable_state(cand_corpse) != NPC_MED_CORPSE_INELIGIBLE)
					release_patient()
					set_corpse(cand_corpse)
					set_state(MED_STATE_CLONE_SCAN)
					return

	if(!best)
		release_patient()
		if(!fresh_look)
			// Nobody in hand is not nobody in the room.
			if(held_corpse())
				set_state(MED_STATE_MORGUE)
			else
				set_state(MED_STATE_STANDBY)
			return
		var/mob/living/carbon/human/dead_body = npc_med_find_corpse(body.z, brain, corpse, clone_scanner)
		if(dead_body)
			set_corpse(dead_body)
			set_state(MED_STATE_MORGUE)
			return
		if(cryo_stock_due())
			cryo_stock_target = cryo_cell
			npc_claim_box(cryo_stock_target, brain)
			set_state(MED_STATE_CRYO_PREP)
			return
		var/target_chem = pill_batch_due()
		if(target_chem)
			pill_target = target_chem
			set_state(MED_STATE_PILL_PREP)
			return
		if(clone_pod_to_wait_at())
			set_state(MED_STATE_CLONE_WAIT)
			return
		if(bed_state["bed"])
			if(!npc_med_stow_roller_bed(brain, bed_state["bed"]))
				return
			bed_state["bed"] = null
			bed_state["patient"] = null
		if(npc_med_restock_roller_bed(brain, bed_state))
			return
		set_state(MED_STATE_STANDBY)
		return
	if(!patient || (best != patient && best.health <= NPC_MED_CRIT_HEALTH && patient.health > NPC_MED_CRIT_HEALTH))
		set_patient(best)

	if(!patient_scanned)
		diagnose_patient()
		if(state == MED_STATE_SCAN)
			return

	// CRIT -> clone/cryo -> surgery -> manual care -> IV -> sleeper -> cryo fallback -> tricord fallback.
	if(patient.health <= NPC_MED_CRIT_HEALTH)
		set_state(MED_STATE_STABILIZE)
		return
	if(patient.getCloneLoss() > NPC_MED_CRYO_CLONE_DONE && !cryo_refused_for_patient && cryo_cell && !cryo_cell.gcDestroyed)
		if(!npc_med_cryo_is_cold(cryo_cell))
			warn_once("cryo_warm_[ref(cryo_cell)]", "refused warm cryo cell [cryo_cell.name] (freezer/gas setup out of scope).")
			cryo_refused_for_patient = TRUE
		else if(npc_med_cryo_mix_volume(cryo_cell) > 0 && (!cryo_cell.panel_open || cryo_cell.on || cryo_cell.occupant == patient) && (!cryo_cell.occupant || cryo_cell.occupant == patient) && npc_med_patient_can_be_moved(patient))
			set_state(MED_STATE_CRYO_ON)
			return
		else if(!cryo_cell.occupant && npc_med_cryo_mix_volume(cryo_cell) <= 0 && cryo_stock_due())
			// Cryo is the care this patient needs and the cell is dry: restocking it comes first.
			release_patient()
			cryo_stock_target = cryo_cell
			npc_claim_box(cryo_stock_target, brain)
			set_state(MED_STATE_CRYO_PREP)
			return
	var/datum/organ/external/surg_limb = npc_med_find_surgery_limb(patient)
	var/refer_op = null
	var/refer_zone = null
	if(locate(/obj/item/alien_embryo) in patient)
		refer_op = NPC_SURG_OP_REMOVE_EMBRYO
		refer_zone = LIMB_CHEST
	else if(surg_limb)
		refer_op = NPC_SURG_OP_TRAUMA
		refer_zone = surg_limb.name
	else
		var/datum/organ/internal/p_eyes = patient.internal_organs_by_name ? patient.internal_organs_by_name["eyes"] : null
		if(p_eyes && (p_eyes.damage > 0 || (patient.disabilities & NEARSIGHTED) || (patient.sdisabilities & BLIND)))
			refer_op = NPC_SURG_OP_EYES
			refer_zone = NPC_SURG_ZONE_EYES
		else
			var/datum/organ/external/head/p_head = patient.get_organ(LIMB_HEAD)
			if(istype(p_head) && p_head.disfigured)
				refer_op = NPC_SURG_OP_FACE
				refer_zone = NPC_SURG_ZONE_MOUTH
	if(refer_op)
		var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
		if(D && D.med_surgeon_handoff && D.active_surgeon_count(body.z) > 0)
			var/datum/npc_surgery_order/existing_order = D.has_active_surgery_order(patient, TRUE)
			if(!existing_order)
				existing_order = D.queue_surgery_order(patient, refer_op, refer_zone, D.med_referral_auto_sedate, "[body.name] (referral)")
				if(existing_order)
					log_game("[NPC_TRACE_PREFIX] medic_referral: unit=[body.name] patient=[patient.real_name] op=[refer_op] zone=[refer_zone] auto_sedate=[D.med_referral_auto_sedate]")
			if(existing_order && existing_order.status != NPC_SURG_ORDER_WAITING)
				defer_patient(patient)
				release_patient()
				set_state(MED_STATE_STANDBY)
				return
		else if(!surgery_refused_for_patient && surg_limb)
			if(!npc_med_patient_anesthetized(patient))
				warn_once("surg_awake_[ref(patient)]", "[patient.name] needs surgical repair but is conscious; anaesthesia required.")
				surgery_refused_for_patient = TRUE
			else if(optable && !optable.gcDestroyed)
				set_state(MED_STATE_SURGERY_SETUP)
				return
	if(needs_manual_care(patient))
		set_state(MED_STATE_MANUAL)
		return
	if(!patient_infected && patient.vessel && patient.vessel.get_reagent_amount(BLOOD) < BLOOD_VOLUME_SAFE)
		if(can_start_iv())
			set_state(MED_STATE_IV)
			return
	if(sleeper && !sleeper.gcDestroyed && !(sleeper.stat & (NOPOWER|BROKEN|FORCEDISABLE)) && (!sleeper.occupant || sleeper.occupant == patient) && (!sleeper_crit_refused || patient.health >= NPC_MED_CRIT_HEALTH) && npc_med_total_damage(patient) >= NPC_MED_SLEEPER_DONE_DAMAGE && npc_med_patient_can_be_moved(patient) && (sleeper.occupant == patient || pick_sleeper_chem()))
		set_state(MED_STATE_SLEEPER)
		return
	if(!cryo_refused_for_patient && cryo_cell && !cryo_cell.gcDestroyed && npc_med_cryo_is_cold(cryo_cell) && npc_med_cryo_mix_volume(cryo_cell) > 0 && (!cryo_cell.panel_open || cryo_cell.on || cryo_cell.occupant == patient) && (!cryo_cell.occupant || cryo_cell.occupant == patient) && npc_med_total_damage(patient) >= NPC_MED_TREAT_DAMAGE && npc_med_patient_can_be_moved(patient))
		set_state(MED_STATE_CRYO_ON)
		return
	// Somebody up and about is treated where they stand, never hauled into a machine.
	if(!npc_med_patient_can_be_moved(patient) && npc_med_total_damage(patient) >= NPC_MED_TREAT_DAMAGE)
		warn_once("awake_[ref(patient)]", "[patient.name] is up and about; treating on the spot (machine care needs the patient lying down).")
	if(npc_med_total_damage(patient) >= NPC_MED_TREAT_DAMAGE && (!patient.reagents || patient.reagents.get_reagent_amount(TRICORDRAZINE) < NPC_MED_HYPO_TRICORD_TARGET))
		set_state(MED_STATE_MANUAL)
		return
	defer_patient(patient)
	release_patient()
	set_state(MED_STATE_STANDBY)

/datum/npc_borg_job/medic/proc/defer_patient(var/mob/living/carbon/human/H)
	if(!H)
		return
	for(var/mob/living/carbon/human/old in deferred)
		if(old.gcDestroyed || world.time >= deferred[old])
			deferred -= old
	deferred[H] = world.time + NPC_MED_CHORE_RECHECK

/datum/npc_borg_job/medic/proc/diagnose_patient()
	if(!patient)
		return
	var/obj/item/device/healthanalyzer/H = brain.actor.module_item(/obj/item/device/healthanalyzer)
	if(H && npc_in_reach(body, patient) && brain.actor.hold_module(H))
		brain.actor.api_use_with(H, patient)
	var/list/data = get_occupant_data(patient)
	if(islist(data) && data["virus_present"])
		patient_infected = TRUE
		warn_once("virus_[ref(patient)]", "detected blood-borne pathogen on [patient.name]; virology required (damage-only care).")
	else
		patient_infected = FALSE
	patient_scanned = TRUE

/datum/npc_borg_job/medic/proc/needs_manual_care(var/mob/living/carbon/human/H)
	if(!istype(H))
		return FALSE
	if(npc_med_find_bandagable_limb(H) || npc_med_find_salvable_limb(H) || npc_med_find_splintable_limb(H))
		return TRUE
	if(H.germ_level >= INFECTION_LEVEL_ONE && (!H.reagents || H.reagents.get_reagent_amount(SPACEACILLIN) < NPC_MED_HYPO_SPACEACILLIN_TARGET))
		return TRUE
	return FALSE

/datum/npc_borg_job/medic/proc/use_hypospray(var/reagent_id, var/mob/living/carbon/human/target)
	if(!target || !reagent_id)
		return FALSE
	var/obj/item/weapon/reagent_containers/borghypo/H = brain.actor.module_item(/obj/item/weapon/reagent_containers/borghypo)
	if(!H || !(reagent_id in H.reagent_ids))
		return FALSE
	if(!brain.actor.hold_module(H))
		return FALSE
	var/steps = length(H.reagent_ids)
	for(var/i = 1 to steps)
		if(H.reagent_ids[H.mode] == reagent_id)
			break
		brain.actor.api_use_in_hand(H)
	if(H.reagent_ids[H.mode] != reagent_id)
		return FALSE
	var/datum/reagents/R = H.reagent_list[H.mode]
	if(!R || R.total_volume < NPC_MED_HYPO_SHOT_MIN)
		return FALSE
	return brain.actor.api_use_with(H, target)

/datum/npc_borg_job/medic/proc/st_stabilize()
	if(!validate_patient())
		set_state(MED_STATE_TRIAGE)
		return
	if(patient.health > NPC_MED_CRIT_HEALTH)
		set_state(MED_STATE_TRIAGE)
		return
	if(!npc_in_reach(body, patient))
		if(!brain.actor.api_walk_beside(patient, NPC_ROUTE_WALK) && walk_has_no_route())
			pipeline_fail("no route to critical patient")
		return

	if(!patient_scanned)
		// The analyzer is a click of its own: the hypospray waits for the next think.
		diagnose_patient()
		return

	// Inaprovaline from the hypospray comes before the sleeper or anything else.
	if(!patient.reagents || patient.reagents.get_reagent_amount(INAPROVALINE) < NPC_MED_HYPO_INAPROVALINE_TARGET)
		if(use_hypospray(INAPROVALINE, patient))
			pipeline_tries = 0
			return

	var/datum/organ/external/bleed = npc_med_find_bandagable_limb(patient)
	var/obj/item/stack/medical/advanced/bruise_pack/BP = brain.actor.module_item(/obj/item/stack/medical/advanced/bruise_pack)
	if(bleed && BP && BP.amount > 0)
		brain.actor.api_set_zone(bleed.name)
		if(brain.actor.hold_module(BP) && brain.actor.api_use_with(BP, patient))
			pipeline_tries = 0
		else
			pipeline_fail("failed to bandage critical patient")
		return

	if(!patient_infected && patient.vessel && patient.vessel.get_reagent_amount(BLOOD) < BLOOD_VOLUME_SAFE && can_start_iv())
		set_state(MED_STATE_IV)
		return

	retry_refused_care()
	// Only when the sleeper has something to give.
	if(!sleeper_crit_refused && sleeper && !sleeper.gcDestroyed && !(sleeper.stat & (NOPOWER|BROKEN|FORCEDISABLE)) && (sleeper.occupant == patient || (!sleeper.occupant && pick_sleeper_chem())) && npc_med_patient_can_be_moved(patient))
		set_state(MED_STATE_SLEEPER)
		return

	if(!cryo_refused_for_patient && cryo_cell && !cryo_cell.gcDestroyed && npc_med_cryo_is_cold(cryo_cell) && npc_med_cryo_mix_volume(cryo_cell) > 0 && (!cryo_cell.panel_open || cryo_cell.on || cryo_cell.occupant == patient) && (!cryo_cell.occupant || cryo_cell.occupant == patient) && npc_med_patient_can_be_moved(patient))
		set_state(MED_STATE_CRYO_ON)
		return

	if(!surgery_refused_for_patient && npc_med_patient_anesthetized(patient) && optable && !optable.gcDestroyed)
		var/datum/organ/external/SL = npc_med_find_surgery_limb(patient)
		if(SL && (SL.open > 0 || npc_med_limb_has_internal_bleed(SL) || npc_med_limb_has_damaged_organ(SL)))
			set_state(MED_STATE_SURGERY_SETUP)
			return

	if(!patient.reagents || patient.reagents.get_reagent_amount(TRICORDRAZINE) < NPC_MED_HYPO_TRICORD_TARGET)
		if(use_hypospray(TRICORDRAZINE, patient))
			pipeline_tries = 0
			return

	hold_critical()

/datum/npc_borg_job/medic/proc/care_sig()
	return "[sleeper ? "[jointext(sleeper.available_options, ",")]/[sleeper.works_in_crit]" : ""]|[cryo_cell ? "[npc_med_cryo_is_cold(cryo_cell)]/[ref(cryo_cell.beaker)]/[npc_med_cryo_mix_volume(cryo_cell) > 0]/[cryo_cell.panel_open ? TRUE : FALSE]" : ""]"

/// Nothing more can be done for a critical patient: the unit says so, sees to others and comes back.
/datum/npc_borg_job/medic/proc/hold_critical()
	var/datum/npc_med_crit_hold/hold = crit_holds[patient]
	if(!hold)
		hold = new
		crit_holds[patient] = hold
	hold.next_check = world.time + NPC_MED_CRIT_CHECK_INTERVAL
	hold.health = patient.health
	hold.care_sig = care_sig()
	hold.sleeper_refused = sleeper_crit_refused
	hold.cryo_refused = cryo_refused_for_patient
	if(!hold.doctor_called)
		hold.doctor_called = call_doctor()
	release_patient()
	set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/call_doctor()
	var/last_call = doctor_calls[patient]
	if(last_call && world.time < last_call + NPC_MED_DOCTOR_CALL_INTERVAL)
		return TRUE
	if(!brain.actor.api_say("[NPC_RADIO_KEY_MEDICAL] [patient.name] in [get_area_name(patient, TRUE)] is in critical condition and I can do no more for them. A doctor is needed."))
		warn_once("crit_hold_[ref(patient)]", "can do no more for critical patient [patient.name] and could not say so on the radio.")
		return FALSE
	doctor_calls[patient] = world.time
	return TRUE

/// The held patients left alone for now: not due a check-back, not getting worse, and no machine has changed.
/datum/npc_borg_job/medic/proc/waiting_holds()
	var/list/waiting = list()
	for(var/key in doctor_calls)
		var/mob/living/carbon/human/H = key
		if(!istype(H) || H.gcDestroyed || H.stat == DEAD)
			doctor_calls -= key
	if(!length(crit_holds))
		return waiting
	var/sig = care_sig()
	for(var/key in crit_holds)
		var/mob/living/carbon/human/H = key
		if(!istype(H) || H.gcDestroyed || H.stat == DEAD || H.health > NPC_MED_CRIT_HEALTH)
			crit_holds -= key
			continue
		var/datum/npc_med_crit_hold/hold = crit_holds[key]
		if(world.time >= hold.next_check || hold.care_sig != sig || hold.health - H.health >= NPC_MED_CRIT_RETRY_HEALTH)
			continue
		waiting[H] = TRUE
	return waiting

/// A machine that did nothing for a critical patient is tried again only when something changed.
/datum/npc_borg_job/medic/proc/retry_refused_care()
	if(!sleeper_crit_refused && !cryo_refused_for_patient)
		care_refused_sig = null
		return
	var/sig = care_sig()
	if(isnull(care_refused_sig))
		care_refused_sig = sig
		care_refused_health = patient.health
		return
	if(sig == care_refused_sig && abs(patient.health - care_refused_health) < NPC_MED_CRIT_RETRY_HEALTH)
		return
	sleeper_crit_refused = FALSE
	cryo_refused_for_patient = FALSE
	care_refused_sig = null

/datum/npc_borg_job/medic/proc/st_manual()
	if(!validate_patient())
		set_state(MED_STATE_TRIAGE)
		return
	if(!npc_in_reach(body, patient))
		if(!brain.actor.api_walk_beside(patient, NPC_ROUTE_WALK) && walk_has_no_route())
			pipeline_fail("no route to patient")
		return

	var/datum/organ/external/brute_limb = npc_med_find_bandagable_limb(patient)
	var/obj/item/stack/medical/advanced/bruise_pack/BP = brain.actor.module_item(/obj/item/stack/medical/advanced/bruise_pack)
	if(brute_limb && BP && BP.amount > 0)
		brain.actor.api_set_zone(brute_limb.name)
		if(brain.actor.hold_module(BP) && brain.actor.api_use_with(BP, patient))
			pipeline_tries = 0
		else
			pipeline_fail("failed to bandage limb")
		return

	var/datum/organ/external/burn_limb = npc_med_find_salvable_limb(patient)
	var/obj/item/stack/medical/advanced/ointment/OM = brain.actor.module_item(/obj/item/stack/medical/advanced/ointment)
	if(burn_limb && OM && OM.amount > 0)
		brain.actor.api_set_zone(burn_limb.name)
		if(brain.actor.hold_module(OM) && brain.actor.api_use_with(OM, patient))
			pipeline_tries = 0
		else
			pipeline_fail("failed to salve limb")
		return

	var/datum/organ/external/broken_limb = npc_med_find_splintable_limb(patient)
	var/obj/item/stack/medical/splint/SP = brain.actor.module_item(/obj/item/stack/medical/splint)
	if(broken_limb && SP && SP.amount > 0)
		brain.actor.api_set_zone(broken_limb.name)
		if(brain.actor.api_use_async(SP, patient))
			pipeline_tries = 0
		else
			pipeline_fail("failed to splint limb")
		return

	if(patient.germ_level >= INFECTION_LEVEL_ONE && (!patient.reagents || patient.reagents.get_reagent_amount(SPACEACILLIN) < NPC_MED_HYPO_SPACEACILLIN_TARGET))
		if(use_hypospray(SPACEACILLIN, patient))
			pipeline_tries = 0
			return

	if(npc_med_total_damage(patient) >= NPC_MED_TREAT_DAMAGE && (!patient.reagents || patient.reagents.get_reagent_amount(TRICORDRAZINE) < NPC_MED_HYPO_TRICORD_TARGET))
		if(use_hypospray(TRICORDRAZINE, patient))
			pipeline_tries = 0
			return

	set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/st_scan()
	if(!bodyscanner || bodyscanner.gcDestroyed || (bodyscanner.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		set_state(MED_STATE_TRIAGE)
		return
	if(patient && bodyscanner.occupant == patient)
		if(!npc_in_reach(body, bodyscanner))
			if(!brain.actor.api_walk_beside(bodyscanner, NPC_ROUTE_WALK) && walk_has_no_route())
				pipeline_fail("no route to body scanner")
			return
		var/list/data = get_occupant_data(patient)
		if(islist(data) && data["virus_present"])
			patient_infected = TRUE
			warn_once("virus_[ref(patient)]", "detected blood-borne pathogen on [patient.name]; virology required (damage-only care).")
		patient_scanned = TRUE
		var/turf/eject_turf = npc_standable_near(get_turf(bodyscanner)) || get_turf(body)
		if(eject_turf && !npc_med_is_forbidden_area(get_area(eject_turf)))
			brain.actor.api_drag_out(bodyscanner, eject_turf)
		set_state(MED_STATE_TRIAGE)
		return
	set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/pick_sleeper_chem()
	if(!sleeper || !patient)
		return null
	if(!sleeper.works_in_crit && patient.health < NPC_MED_CRIT_HEALTH)
		if((INAPROVALINE in sleeper.crit_injectables) && (INAPROVALINE in sleeper.available_options))
			if(!patient.reagents || patient.reagents.get_reagent_amount(INAPROVALINE) + NPC_MED_SLEEPER_DOSE <= NPC_MED_SLEEPER_CHEM_CAP)
				return INAPROVALINE
		return null
	var/list/prefs = list()
	if(patient.getFireLoss() >= NPC_MED_TREAT_DAMAGE)
		prefs += list(KELOTANE, DERMALINE, TRICORDRAZINE)
	if(patient.getBruteLoss() >= NPC_MED_TREAT_DAMAGE)
		prefs += list(BICARIDINE, TRICORDRAZINE)
	if(patient.getOxyLoss() >= NPC_MED_TREAT_DAMAGE)
		prefs += list(DEXALIN, INAPROVALINE, TRICORDRAZINE)
	if(patient.getToxLoss() >= NPC_MED_TREAT_DAMAGE)
		prefs += list(TRICORDRAZINE, ANTI_TOXIN)
	if(patient.getBrainLoss() >= NPC_MED_TREAT_DAMAGE)
		prefs += list(ALKYSINE)
	for(var/chem in prefs)
		if(!(chem in sleeper.available_options))
			continue
		if(patient.reagents && patient.reagents.get_reagent_amount(chem) + NPC_MED_SLEEPER_DOSE > NPC_MED_SLEEPER_CHEM_CAP)
			continue
		return chem
	return null

/datum/npc_borg_job/medic/proc/st_sleeper()
	if(!validate_patient() || !sleeper || sleeper.gcDestroyed || (sleeper.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		sleeper_wait_since = 0
		set_state(MED_STATE_TRIAGE)
		return

	if(sleeper.occupant && sleeper.occupant != patient)
		sleeper_wait_since = 0
		set_state(MED_STATE_TRIAGE)
		return

	if(sleeper.occupant != patient)
		// A patient who got up on the way is let go of, not put in.
		if(!npc_med_patient_can_be_moved(patient))
			if(body.pulling == patient)
				brain.actor.api_release()
			sleeper_wait_since = 0
			set_state(MED_STATE_TRIAGE)
			return
		var/sl_move = npc_med_move_patient_to(brain, patient, sleeper, bed_state)
		if(sl_move == NPC_MED_MOVE_FAILED)
			pipeline_fail("could not move patient to sleeper")
		else if(sl_move == NPC_MED_MOVE_DELIVERED)
			sleeper_wait_since = 0
		return

	if(bed_state["bed"])
		if(!npc_med_stow_roller_bed(brain, bed_state["bed"]))
			return
		bed_state["bed"] = null
		bed_state["patient"] = null

	if(!npc_in_reach(body, sleeper))
		if(!brain.actor.api_walk_beside(sleeper, NPC_ROUTE_WALK) && walk_has_no_route())
			pipeline_fail("no route back to sleeper")
		return

	var/done_dmg = npc_med_total_damage(patient) < NPC_MED_SLEEPER_DONE_DAMAGE
	var/crit_blocked = (!sleeper.works_in_crit && patient.health < NPC_MED_CRIT_HEALTH)
	if(done_dmg)
		brain.actor.api_ui(sleeper, list("wakeup" = NPC_HREF_ON, "eject" = NPC_HREF_ON))
		sleeper_wait_since = 0
		// Still critical with nothing left for the sleeper to mend (genetic damage): kept in care.
		if(patient.health <= NPC_MED_CRIT_HEALTH)
			sleeper_crit_refused = TRUE
		else
			release_patient()
		set_state(MED_STATE_TRIAGE)
		return

	var/chem = pick_sleeper_chem()
	if(chem)
		if(brain.actor.api_ui(sleeper, list("chemical" = chem, "amount" = "[NPC_MED_SLEEPER_DOSE]")))
			pipeline_tries = 0
			sleeper_wait_since = 0
			return

	// Below 0 HP with only non-crit chems left: eject cleanly, not a failure.
	if(crit_blocked)
		sleeper_crit_refused = TRUE
		brain.actor.api_ui(sleeper, list("eject" = NPC_HREF_ON))
		sleeper_wait_since = 0
		set_state(MED_STATE_TRIAGE)
		return

	// Nothing more can be given: wait, in real time, for the chemicals to work.
	if(!sleeper_wait_since)
		sleeper_wait_since = world.time
	if(world.time >= sleeper_wait_since + NPC_MED_SLEEPER_WAIT)
		brain.actor.api_ui(sleeper, list("wakeup" = NPC_HREF_ON, "eject" = NPC_HREF_ON))
		sleeper_wait_since = 0
		set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/can_start_iv()
	if(!patient || patient_infected)
		return FALSE
	if(world.time < iv_backoff_until)
		return FALSE
	if(!iv_drip || iv_drip.gcDestroyed || npc_med_is_forbidden_atom(iv_drip) || (iv_drip.attached && iv_drip.attached != patient))
		var/obj/machinery/iv_drip/best_iv = null
		var/turf/iv_anchor = get_turf(patient) || home_turf || get_turf(body)
		for(var/obj/machinery/iv_drip/IV in npc_med_machines())
			if(IV.gcDestroyed || !isturf(IV.loc) || IV.z != body.z)
				continue
			if(npc_med_is_forbidden_atom(IV) || !npc_med_is_medbay_area(get_area(IV)))
				continue
			if(IV.attached && IV.attached != patient)
				continue
			if(npc_box_taken(IV, brain))
				continue
			if(brain && brain.memory && brain.memory.is_blacklisted(IV))
				continue
			if(!npc_med_standable_for(IV, iv_anchor))
				continue
			if(!best_iv || (iv_anchor && get_dist(iv_anchor, IV) < get_dist(iv_anchor, best_iv)))
				best_iv = IV
		iv_drip = best_iv
	if(!iv_drip)
		iv_backoff_until = world.time + NPC_MED_CHORE_RECHECK
		return FALSE
	if(iv_drip.beaker)
		return npc_med_container_compatible_blood(iv_drip.beaker, patient)
	if(blood_container && (blood_container.gcDestroyed || !npc_med_container_compatible_blood(blood_container, patient)))
		npc_release_box(blood_container, brain)
		blood_container = null
	if(!blood_container)
		blood_container = npc_med_find_blood_container(patient, get_turf(iv_drip), body.z, brain)
	var/obj/item/weapon/gripper/chemistry/G = brain.actor.module_item(/obj/item/weapon/gripper/chemistry)
	if(!blood_container && G && G.wrapped && npc_med_container_compatible_blood(G.wrapped, patient))
		blood_container = G.wrapped
	if(!blood_container)
		iv_backoff_until = world.time + NPC_MED_CHORE_RECHECK
		return FALSE
	return TRUE

/datum/npc_borg_job/medic/proc/st_iv()
	if(!validate_patient() || patient_infected || !patient.vessel || patient.vessel.get_reagent_amount(BLOOD) >= BLOOD_VOLUME_SAFE)
		release_patient()
		set_state(MED_STATE_TRIAGE)
		return
	if(!can_start_iv())
		if(iv_drip)
			npc_release_box(iv_drip, brain)
			iv_drip = null
		if(blood_container)
			npc_release_box(blood_container, brain)
			blood_container = null
		set_state(MED_STATE_TRIAGE)
		return

	npc_claim_box(iv_drip, brain)
	if(blood_container)
		npc_claim_box(blood_container, brain)

	var/obj/item/weapon/gripper/chemistry/G = brain.actor.module_item(/obj/item/weapon/gripper/chemistry)
	if(!G)
		pipeline_fail("missing chemistry gripper")
		return

	if(!iv_drip.beaker)
		if(!brain.actor.hold_module(G))
			pipeline_fail("cannot hold chemistry gripper")
			return
		if(G.wrapped && G.wrapped != blood_container)
			if(!npc_med_container_compatible_blood(G.wrapped, patient))
				brain.actor.api_gripper_drop()
				return
			blood_container = G.wrapped
		if(G.wrapped != blood_container)
			if(!npc_in_reach(body, blood_container))
				if(!brain.actor.api_walk_beside(blood_container, NPC_ROUTE_WALK) && walk_has_no_route())
					pipeline_fail("no route to blood pack")
				return
			if(!brain.actor.api_use_gripper(blood_container))
				pipeline_fail("failed to pick up blood pack")
			return
		if(!npc_in_reach(body, iv_drip))
			if(!brain.actor.api_walk_beside(iv_drip, NPC_ROUTE_WALK) && walk_has_no_route())
				pipeline_fail("no route to IV drip")
			return
		if(!brain.actor.api_use_gripper(iv_drip) || !iv_drip.beaker)
			pipeline_fail("failed to load blood pack into IV drip")
			return
		blood_container = null
	else if(!npc_med_container_compatible_blood(iv_drip.beaker, patient))
		// An incompatible or infected container in the IV is never attached.
		warn_once("iv_incompatible_[ref(patient)]", "refused incompatible or infected IV container for [patient.name].")
		set_state(MED_STATE_TRIAGE)
		return

	if(get_dist(iv_drip, patient) > 1)
		if(!npc_in_reach(body, iv_drip))
			if(!brain.actor.api_walk_beside(iv_drip, NPC_ROUTE_WALK) && walk_has_no_route())
				pipeline_fail("no route to move IV drip")
			return
		if(body.pulling != iv_drip && !brain.actor.api_pull(iv_drip))
			pipeline_fail("could not pull IV drip")
			return
		if(!brain.actor.api_walk_beside(patient, NPC_ROUTE_WALK) && walk_has_no_route())
			pipeline_fail("no route bringing IV drip to patient")
		return

	if(body.pulling == iv_drip)
		brain.actor.api_release()

	if(iv_drip.attached != patient)
		if(!npc_in_reach(body, iv_drip))
			if(!brain.actor.api_walk_beside(iv_drip, NPC_ROUTE_WALK) && walk_has_no_route())
				pipeline_fail("no route to attach IV drip")
			return
		if(!brain.actor.api_iv_attach(iv_drip, patient))
			pipeline_fail("could not attach IV drip")
		return

	if(iv_drip.beaker.is_empty())
		if(npc_in_reach(body, iv_drip))
			brain.actor.api_iv_attach(iv_drip, null)
		set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/st_standby()
	if(world.time >= standby_until && world.time >= next_patient_scan)
		next_patient_scan = world.time + NPC_MED_SCAN_INTERVAL
		var/mob/living/carbon/human/cand = npc_med_find_patient(body.z, brain, null, deferred, waiting_holds())
		if(cand)
			set_patient(cand)
			set_state(MED_STATE_TRIAGE)
			return
		if(clone_came_out())
			set_state(MED_STATE_POST_CLONE)
			return
		// Triage will not look again within the interval: it is handed the corpse found here.
		var/mob/living/carbon/human/found_corpse = npc_med_find_corpse(body.z, brain, corpse, clone_scanner)
		if(found_corpse)
			set_corpse(found_corpse)
			set_state(MED_STATE_TRIAGE)
			return
		if(cryo_stock_due())
			cryo_stock_target = cryo_cell
			npc_claim_box(cryo_stock_target, brain)
			set_state(MED_STATE_CRYO_PREP)
			return
		var/target_chem = pill_batch_due()
		if(target_chem)
			pill_target = target_chem
			set_state(MED_STATE_PILL_PREP)
			return
		if(clone_pod_to_wait_at())
			set_state(MED_STATE_CLONE_WAIT)
			return
	if(world.time >= next_resolve_time)
		set_state(MED_STATE_RESOLVE)
		return
	if(!bed_state["bed"] && npc_med_restock_roller_bed(brain, bed_state))
		return
	if(home_turf && get_dist(body, home_turf) > NPC_RESUME_RADIUS && !npc_med_is_forbidden_area(get_area(home_turf)))
		brain.actor.api_walk_to(home_turf, TRUE, TRUE, NPC_ROUTE_WALK)

/datum/npc_borg_job/medic/proc/reset_pill_batch()
	if(pill_beaker)
		npc_release_box(pill_beaker, brain)
	pill_beaker = null
	pill_target = null
	pill_steps = null
	pill_yield = 0
	pill_step_idx = 0
	energy_wait_ticks = 0
	energy_timeouts = 0
	pill_made_turf = null

/datum/npc_borg_job/medic/proc/abort_pill_batch(var/reason)
	warn_once("pill_[pill_target ? pill_target : state]", "pill batch aborted ([reason]).")
	reset_pill_batch()
	pill_backoff_until = world.time + NPC_MED_PILL_BACKOFF_TIME
	set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/next_pill_target()
	if(!chem_dispenser || chem_dispenser.gcDestroyed || (chem_dispenser.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		return null
	if(!chem_master || chem_master.gcDestroyed || (chem_master.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		return null
	if(chemistry_in_use(pill_beaker))
		return null
	var/obj/item/weapon/storage/bag/chem/bag = brain.actor.module_item(/obj/item/weapon/storage/bag/chem)
	var/turf/anchor = get_turf(pill_table) || get_turf(chem_master) || home_turf
	var/list/targets = npc_med_pill_targets()
	var/list/stock = null
	for(var/chem_id in targets)
		if(!npc_med_plan_recipe(chem_id, chem_dispenser.dispensable_reagents, NPC_MED_PILL_BATCH_VOLUME, FALSE, NPC_MED_PILL_UNITS))
			continue
		if(!stock)
			stock = list()
			for(var/id in targets)
				stock[id] = 0
			if(length(stock))
				if(body.z && anchor)
					for(var/obj/item/weapon/W in range(NPC_MED_PILL_STOCK_RADIUS, anchor))
						if(W.gcDestroyed || W.z != body.z)
							continue
						if(istype(W, /obj/item/weapon/reagent_containers/pill))
							_npc_med_tally_pill(W, stock)
						else if(istype(W, /obj/item/weapon/storage/pill_bottle))
							for(var/obj/item/weapon/reagent_containers/pill/P in W.contents)
								_npc_med_tally_pill(P, stock)
				if(chem_master && !chem_master.gcDestroyed && chem_master.loaded_pill_bottle)
					for(var/obj/item/weapon/reagent_containers/pill/P in chem_master.loaded_pill_bottle.contents)
						_npc_med_tally_pill(P, stock)
				if(bag && !bag.gcDestroyed)
					for(var/obj/item/weapon/reagent_containers/pill/P in bag.contents)
						_npc_med_tally_pill(P, stock)
		if(stock[chem_id] < NPC_MED_PILL_TARGET)
			return chem_id
	return null

/datum/npc_borg_job/medic/proc/st_pill_prep()
	if(!chem_dispenser || chem_dispenser.gcDestroyed || (chem_dispenser.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || !chem_master || chem_master.gcDestroyed || (chem_master.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		abort_pill_batch("chemistry machines unavailable")
		return
	if(!pill_target)
		pill_target = next_pill_target()
	if(!pill_target)
		reset_pill_batch()
		set_state(MED_STATE_TRIAGE)
		return
	var/obj/item/weapon/gripper/chemistry/G = brain.actor.module_item(/obj/item/weapon/gripper/chemistry)
	if(!G)
		abort_pill_batch("missing chemistry gripper")
		return

	// Somebody's loaded beaker or buffer means the machines are in use: leave them as found.
	if(chemistry_in_use(pill_beaker))
		abort_pill_batch("chemistry machines are in use")
		return
	// A batch only ever starts in a verified-empty beaker: whatever a beaker already holds would end up in the pills.
	if(pill_beaker && (pill_beaker.gcDestroyed || !npc_med_beaker_empty(pill_beaker)))
		npc_release_box(pill_beaker, brain)
		pill_beaker = null
	if(!pill_beaker && chem_dispenser.container && npc_med_beaker_empty(chem_dispenser.container))
		pill_beaker = chem_dispenser.container
		adopt_beaker(pill_beaker)
	if(!pill_beaker && G.wrapped && npc_med_beaker_empty(G.wrapped))
		pill_beaker = G.wrapped
		adopt_beaker(pill_beaker)
	if(!pill_beaker && chem_master.container && npc_med_beaker_empty(chem_master.container))
		if(!npc_in_reach(body, chem_master))
			if(!walk_to_interact(chem_master) && walk_has_no_route())
				abort_pill_batch("no route to ChemMaster for beaker")
			return
		brain.actor.api_npc_act(chem_master, list("eject" = NPC_HREF_ON))
		return
	if(!pill_beaker || pill_beaker.gcDestroyed)
		pill_beaker = npc_med_find_beaker(body.z, get_turf(chem_dispenser) || home_turf, brain)
		if(!pill_beaker)
			abort_pill_batch("no usable beaker found")
			return
		adopt_beaker(pill_beaker)

	if(chem_dispenser.container != pill_beaker)
		if(!brain.actor.hold_module(G))
			abort_pill_batch("cannot hold chemistry gripper")
			return
		if(G.wrapped && G.wrapped != pill_beaker)
			brain.actor.api_gripper_drop()
			return
		if(G.wrapped != pill_beaker)
			if(!npc_in_reach(body, pill_beaker))
				if(!walk_to_interact(pill_beaker) && walk_has_no_route())
					abort_pill_batch("no route to beaker")
				return
			if(!brain.actor.api_use_gripper(pill_beaker))
				abort_pill_batch("failed to grip beaker")
			return
		if(!npc_in_reach(body, chem_dispenser))
			if(!walk_to_interact(chem_dispenser) && walk_has_no_route())
				abort_pill_batch("no route to chem dispenser")
			return
		if(chem_dispenser.container)
			brain.actor.api_ui(chem_dispenser, list("ejectBeaker" = NPC_HREF_ON))
			return
		if(!brain.actor.api_use_gripper(chem_dispenser) || chem_dispenser.container != pill_beaker)
			abort_pill_batch("failed to insert beaker into chem dispenser")
			return

	var/list/plan = npc_med_plan_recipe(pill_target, chem_dispenser.dispensable_reagents, pill_beaker.volume, FALSE, NPC_MED_PILL_UNITS)
	if(!plan || !length(plan["steps"]))
		abort_pill_batch("no dispensable recipe for [pill_target]")
		return
	pill_steps = plan["steps"]
	pill_yield = plan["yield"]
	pill_step_idx = 1
	energy_wait_ticks = 0
	energy_timeouts = 0
	set_state(MED_STATE_PILL_DISPENSE)

/datum/npc_borg_job/medic/proc/st_pill_dispense()
	if(!chem_dispenser || chem_dispenser.gcDestroyed || (chem_dispenser.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || !pill_beaker || chem_dispenser.container != pill_beaker)
		abort_pill_batch("dispenser or beaker lost during dispense")
		return
	if(pill_step_idx > length(pill_steps))
		set_state(MED_STATE_PILL_MIX)
		return
	if(!npc_in_reach(body, chem_dispenser))
		if(!walk_to_interact(chem_dispenser) && walk_has_no_route())
			abort_pill_batch("no route back to chem dispenser")
		return
	var/list/step = pill_steps[pill_step_idx]
	var/req_amt = step["amount"]
	var/req_energy = req_amt / NPC_MED_DISPENSER_ENERGY_RATIO
	if(chem_dispenser.energy < req_energy)
		if(++energy_wait_ticks >= NPC_MED_ENERGY_WAIT)
			energy_wait_ticks = 0
			if(++energy_timeouts >= NPC_MED_ENERGY_TIMEOUTS)
				brain.actor.api_ui(chem_dispenser, list("ejectBeaker" = NPC_HREF_ON))
				abort_pill_batch("chem dispenser energy stalled")
		return
	energy_wait_ticks = 0
	energy_timeouts = 0
	if(chem_dispenser.amount != req_amt)
		brain.actor.api_ui(chem_dispenser, list("amount" = "[req_amt]"))
	if(brain.actor.api_ui(chem_dispenser, list("dispense" = step["id"])))
		pill_step_idx++

/datum/npc_borg_job/medic/proc/st_pill_mix()
	if(!chem_master || chem_master.gcDestroyed || (chem_master.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || !pill_beaker)
		abort_pill_batch("ChemMaster or beaker unavailable")
		return
	var/obj/item/weapon/gripper/chemistry/G = brain.actor.module_item(/obj/item/weapon/gripper/chemistry)
	if(!G)
		abort_pill_batch("missing chemistry gripper")
		return

	if(chem_dispenser && chem_dispenser.container == pill_beaker)
		if(!npc_in_reach(body, chem_dispenser))
			if(!walk_to_interact(chem_dispenser) && walk_has_no_route())
				abort_pill_batch("no route to eject beaker")
			return
		brain.actor.api_ui(chem_dispenser, list("ejectBeaker" = NPC_HREF_ON))
		return

	if(chem_master.container != pill_beaker)
		if(!brain.actor.hold_module(G))
			abort_pill_batch("cannot hold chemistry gripper")
			return
		if(G.wrapped && G.wrapped != pill_beaker)
			brain.actor.api_gripper_drop()
			return
		if(G.wrapped != pill_beaker)
			if(!npc_in_reach(body, pill_beaker))
				if(!walk_to_interact(pill_beaker) && walk_has_no_route())
					abort_pill_batch("no route to reacted beaker")
				return
			if(!brain.actor.api_use_gripper(pill_beaker))
				abort_pill_batch("failed to grip reacted beaker")
			return
		if(!npc_in_reach(body, chem_master))
			if(!walk_to_interact(chem_master) && walk_has_no_route())
				abort_pill_batch("no route to ChemMaster")
			return
		if(chemistry_in_use(pill_beaker))
			abort_pill_batch("ChemMaster is in use")
			return
		if(chem_master.container)
			brain.actor.api_npc_act(chem_master, list("eject" = NPC_HREF_ON))
			return
		if(!brain.actor.api_use_gripper(chem_master) || chem_master.container != pill_beaker)
			abort_pill_batch("failed to insert beaker into ChemMaster")
			return

	if(!npc_in_reach(body, chem_master))
		if(!walk_to_interact(chem_master) && walk_has_no_route())
			abort_pill_batch("no route to ChemMaster")
		return


	// Only the target reagent goes into the buffer; anything else stays behind in the beaker.
	if(pill_beaker.reagents && pill_beaker.reagents.total_volume > 0)
		brain.actor.api_npc_act(chem_master, list("add" = pill_target, "percent" = "[NPC_PERCENT]"))

	// The pills are pressed from the buffer: it must hold the target and nothing else.
	if(!npc_med_holder_only(chem_master.reagents, list(pill_target)))
		abort_pill_batch("ChemMaster buffer is not pure [pill_target]")
		return
	set_state(MED_STATE_PILL_MAKE)

/datum/npc_borg_job/medic/proc/st_pill_make()
	if(!chem_master || chem_master.gcDestroyed || (chem_master.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		abort_pill_batch("ChemMaster lost before creating pills")
		return
	if(!npc_in_reach(body, chem_master))
		if(!walk_to_interact(chem_master) && walk_has_no_route())
			abort_pill_batch("no route to ChemMaster")
		return
	// The machine caps the pill count, never the unit's dose.
	var/buffered = chem_master.reagents ? chem_master.reagents.total_volume : 0
	if(pill_yield && abs(buffered - pill_yield) > NPC_MED_RECIPE_EPSILON)
		warn_once("pill_yield_[pill_target]", "the [pill_target] batch came to [buffered]u, not the [pill_yield]u planned; the pills will not be [NPC_MED_PILL_UNITS]u each.")
	var/pill_count = max(1, min(chem_master.max_pill_count, Ceiling(buffered / NPC_MED_PILL_UNITS)))
	if(buffered / pill_count > NPC_MED_PILL_MAX_UNITS)
		abort_pill_batch("[buffered]u would make pills over [NPC_MED_PILL_MAX_UNITS]u")
		return
	if(brain.actor.api_npc_act(chem_master, list("createpill_multiple" = "[pill_count]")) != NPC_ACT_DONE)
		abort_pill_batch(brain.actor.last_error)
		return
	pipeline_tries = 0
	pill_made_turf = get_turf(chem_master)
	set_state(MED_STATE_PILL_GATHER)

/datum/npc_borg_job/medic/proc/st_pill_gather()
	if(pill_beaker && chem_master && !chem_master.gcDestroyed && chem_master.container == pill_beaker)
		if(!npc_in_reach(body, chem_master))
			if(!walk_to_interact(chem_master) && walk_has_no_route())
				abort_pill_batch("no route to eject beaker")
			return
		brain.actor.api_npc_act(chem_master, list("eject" = NPC_HREF_ON))
		return
	var/turf/T = pill_made_turf || get_turf(chem_master)
	var/obj/item/weapon/storage/bag/chem/bag = brain.actor.module_item(/obj/item/weapon/storage/bag/chem)
	if(T && bag)
		var/obj/item/weapon/reagent_containers/pill/loose = locate(/obj/item/weapon/reagent_containers/pill) in T
		if(loose)
			if(!npc_in_reach(body, T))
				if(!walk_to_interact(T) && walk_has_no_route())
					abort_pill_batch("no route to gather pills")
				return
			if(brain.actor.hold_module(bag))
				brain.actor.api_use_with(bag, T)
	set_state(MED_STATE_PILL_DELIVER)

/datum/npc_borg_job/medic/proc/st_pill_deliver()
	var/obj/item/weapon/storage/bag/chem/bag = brain.actor.module_item(/obj/item/weapon/storage/bag/chem)
	if(bag && length(bag.contents) && pill_table && !pill_table.gcDestroyed)
		if(!npc_in_reach(body, pill_table))
			if(!walk_to_interact(pill_table) && walk_has_no_route())
				reset_pill_batch()
				set_state(MED_STATE_TRIAGE)
			return
		brain.actor.api_empty_bag_to(bag, pill_table)
	reset_pill_batch()
	set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/reset_cryo_batch()
	if(cryo_stock_target)
		npc_release_box(cryo_stock_target, brain)
	if(cryo_beaker)
		npc_release_box(cryo_beaker, brain)
	if(cryo_plasma_sheet)
		npc_release_box(cryo_plasma_sheet, brain)
	cryo_stock_target = null
	cryo_beaker = null
	cryo_plasma_sheet = null
	cryo_stage = null
	cryo_steps = null
	cryo_step_idx = 0
	energy_wait_ticks = 0
	energy_timeouts = 0

/datum/npc_borg_job/medic/proc/abort_cryo_batch(var/reason)
	warn_once("cryo_batch_[state]", "cryomix batch aborted ([reason]).")
	reset_cryo_batch()
	cryo_backoff_until = world.time + NPC_MED_CRYO_BACKOFF_TIME
	set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/can_stock_cryo()
	if(!cryo_cell || cryo_cell.gcDestroyed || (cryo_cell.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || !cryo_cell.node1)
		return FALSE
	if(npc_med_cryo_mix_volume(cryo_cell) >= NPC_MED_CRYO_LOW_VOLUME)
		return FALSE
	if(npc_box_taken(cryo_cell, brain))
		return FALSE
	if(!chem_dispenser || chem_dispenser.gcDestroyed || (chem_dispenser.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		return FALSE
	if(!chem_master || chem_master.gcDestroyed || (chem_master.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		return FALSE
	// The cell's beaker is somebody else's and not empty: it is theirs to top up or swap.
	if(container_in_use(cryo_cell.beaker, cryo_beaker))
		warn_once("cryo_foreign_[ref(cryo_cell)]", "cryo cell [cryo_cell.name] is low on cryomix but its beaker is not this unit's; leaving it for the crew.")
		return FALSE
	if(chemistry_in_use(cryo_beaker))
		return FALSE
	if(!npc_med_plan_recipe(CRYOXADONE, chem_dispenser.dispensable_reagents, NPC_MED_CRYO_VOLUME, TRUE))
		return FALSE
	if(PLASMA in chem_dispenser.dispensable_reagents)
		return TRUE
	var/turf/anchor = get_turf(chem_dispenser) || home_turf
	if(npc_med_find_plasma_beaker(body.z, anchor, brain))
		return TRUE
	if(reagent_grinder && !reagent_grinder.gcDestroyed && !(reagent_grinder.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		if(container_in_use(reagent_grinder.beaker, cryo_beaker))
			return FALSE
		if(reagent_grinder.beaker && (reagent_grinder.beaker in own_beakers) && reagent_grinder.beaker.reagents && reagent_grinder.beaker.reagents.get_reagent_amount(PLASMA) >= NPC_MED_CRYO_PLASMA_CATALYST)
			return TRUE
		if(locate(/obj/item/stack/sheet/mineral/plasma) in reagent_grinder.holdingitems)
			return TRUE
		var/obj/item/weapon/gripper/chemistry/G = brain.actor.module_item(/obj/item/weapon/gripper/chemistry)
		if(G && istype(G.wrapped, /obj/item/stack/sheet/mineral/plasma))
			return TRUE
		if(npc_med_find_plasma_sheet(body.z, get_turf(reagent_grinder) || anchor, brain))
			return TRUE
	return FALSE

/datum/npc_borg_job/medic/proc/build_cryo_dispense_steps(var/list/requests)
	var/list/steps = list()
	for(var/reagent_id in requests)
		var/rem = requests[reagent_id]
		while(rem > 0)
			var/chunk = min(rem, NPC_MED_DISPENSE_AMOUNT)
			steps += list(list("id" = reagent_id, "amount" = chunk))
			rem -= chunk
	return steps

/datum/npc_borg_job/medic/proc/st_cryo_prep()
	if(!cryo_cell || cryo_cell.gcDestroyed || !chem_dispenser || chem_dispenser.gcDestroyed || (chem_dispenser.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || !chem_master || chem_master.gcDestroyed || (chem_master.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		abort_cryo_batch("cryo or chemistry machines unavailable")
		return
	if(npc_box_taken(cryo_cell, brain))
		abort_cryo_batch("cryo cell is already being stocked")
		return
	cryo_stock_target = cryo_cell
	npc_claim_box(cryo_stock_target, brain)
	var/obj/item/weapon/gripper/chemistry/G = brain.actor.module_item(/obj/item/weapon/gripper/chemistry)
	if(!G)
		abort_cryo_batch("missing chemistry gripper")
		return

	if(chemistry_in_use(cryo_beaker))
		abort_cryo_batch("chemistry machines are in use")
		return
	if(!cryo_beaker || cryo_beaker.gcDestroyed)
		// A batch only ever starts in a verified-empty beaker (or a plasma-only catalyst beaker).
		if(chem_dispenser.container && npc_med_beaker_empty(chem_dispenser.container))
			cryo_beaker = chem_dispenser.container
		else if(G.wrapped && npc_med_beaker_empty(G.wrapped))
			cryo_beaker = G.wrapped
		else if(chem_master.container && npc_med_beaker_empty(chem_master.container))
			if(!npc_in_reach(body, chem_master))
				if(!walk_to_interact(chem_master) && walk_has_no_route())
					abort_cryo_batch("no route to ChemMaster for beaker")
				return
			brain.actor.api_npc_act(chem_master, list("eject" = NPC_HREF_ON))
			return
		else
			cryo_beaker = npc_med_find_plasma_beaker(body.z, get_turf(chem_dispenser) || home_turf, brain) || npc_med_find_beaker(body.z, get_turf(chem_dispenser) || home_turf, brain)
		if(!cryo_beaker && reagent_grinder && !reagent_grinder.gcDestroyed && reagent_grinder.beaker && npc_med_beaker_empty(reagent_grinder.beaker))
			if(!npc_in_reach(body, reagent_grinder))
				if(!walk_to_interact(reagent_grinder) && walk_has_no_route())
					abort_cryo_batch("no route to grinder for beaker")
				return
			brain.actor.api_ui(reagent_grinder, list("action" = "detach"))
			return
		if(!cryo_beaker)
			abort_cryo_batch("no usable beaker found")
			return
		adopt_beaker(cryo_beaker)

	var/has_cryo = cryo_beaker.reagents ? cryo_beaker.reagents.get_reagent_amount(CRYOXADONE) : 0
	var/has_dex = cryo_beaker.reagents ? cryo_beaker.reagents.get_reagent_amount(DEXALIN) : 0
	var/has_plasma = cryo_beaker.reagents ? cryo_beaker.reagents.get_reagent_amount(PLASMA) : 0
	var/total_vol = cryo_beaker.reagents ? cryo_beaker.reagents.total_volume : 0

	if(has_cryo >= NPC_MED_CRYO_LOW_VOLUME && has_plasma <= 0)
		set_state(MED_STATE_CRYO_LOAD)
		return

	if(cryo_stage == NPC_MED_CRYO_STAGE_CRYOXADONE || (has_dex > 0 && has_plasma <= 0))
		cryo_stage = NPC_MED_CRYO_STAGE_CRYOXADONE
	else if(has_plasma >= NPC_MED_CRYO_PLASMA_CATALYST)
		// Too much plasma from the grinder: the excess is trimmed in the ChemMaster, keeping the catalyst.
		if(cryo_beaker.volume - total_vol < NPC_MED_CRYO_DEXALIN_OXY_RATIO * 2)
			cryo_stage = NPC_MED_CRYO_STAGE_TRIM_PLASMA
			set_state(MED_STATE_CRYO_MIX)
			return
		cryo_stage = NPC_MED_CRYO_STAGE_DEXALIN
	else
		if(PLASMA in chem_dispenser.dispensable_reagents)
			cryo_stage = NPC_MED_CRYO_STAGE_DEXALIN
		else if(reagent_grinder && !reagent_grinder.gcDestroyed && !(reagent_grinder.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
			set_state(MED_STATE_CRYO_GRIND)
			return
		else
			abort_cryo_batch("no plasma catalyst source available")
			return

	if(chem_dispenser.container != cryo_beaker)
		if(!brain.actor.hold_module(G))
			abort_cryo_batch("cannot hold chemistry gripper")
			return
		if(G.wrapped && G.wrapped != cryo_beaker)
			brain.actor.api_gripper_drop()
			return
		if(G.wrapped != cryo_beaker)
			if(!npc_in_reach(body, cryo_beaker))
				if(!walk_to_interact(cryo_beaker) && walk_has_no_route())
					abort_cryo_batch("no route to cryomix beaker")
				return
			if(!brain.actor.api_use_gripper(cryo_beaker))
				abort_cryo_batch("failed to grip cryomix beaker")
			return
		if(!npc_in_reach(body, chem_dispenser))
			if(!walk_to_interact(chem_dispenser) && walk_has_no_route())
				abort_cryo_batch("no route to chem dispenser")
			return
		if(chem_dispenser.container)
			brain.actor.api_ui(chem_dispenser, list("ejectBeaker" = NPC_HREF_ON))
			return
		if(!brain.actor.api_use_gripper(chem_dispenser) || chem_dispenser.container != cryo_beaker)
			abort_cryo_batch("failed to insert cryomix beaker into dispenser")
			return

	if(cryo_stage == NPC_MED_CRYO_STAGE_DEXALIN)
		var/target_dex = min(NPC_MED_CRYO_DEXALIN_MAX_STAGE, round((cryo_beaker.volume - NPC_MED_CRYO_PLASMA_CATALYST) / NPC_MED_CRYO_REAGENT_DIVISOR))
		if(target_dex < 1)
			abort_cryo_batch("cryomix beaker too small")
			return
		var/list/reqs = list()
		if(has_plasma < NPC_MED_CRYO_PLASMA_CATALYST)
			reqs[PLASMA] = NPC_MED_CRYO_PLASMA_CATALYST - has_plasma
		reqs[OXYGEN] = target_dex * NPC_MED_CRYO_DEXALIN_OXY_RATIO
		cryo_steps = build_cryo_dispense_steps(reqs)
	else
		var/dex_have = round(has_dex)
		var/free_half = round((cryo_beaker.volume - total_vol) / 2)
		var/use_dex = min(dex_have, free_half)
		if(use_dex < 1)
			abort_cryo_batch("no dexalin or beaker space for cryoxadone")
			return
		cryo_steps = build_cryo_dispense_steps(list(WATER = use_dex, OXYGEN = use_dex))

	cryo_step_idx = 1
	energy_wait_ticks = 0
	energy_timeouts = 0
	set_state(MED_STATE_CRYO_DISPENSE)

/datum/npc_borg_job/medic/proc/st_cryo_grind()
	if(!reagent_grinder || reagent_grinder.gcDestroyed || (reagent_grinder.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || !cryo_beaker)
		abort_cryo_batch("reagent grinder unavailable")
		return
	var/obj/item/weapon/gripper/chemistry/G = brain.actor.module_item(/obj/item/weapon/gripper/chemistry)
	if(!G)
		abort_cryo_batch("missing chemistry gripper")
		return

	if(reagent_grinder.inuse)
		return

	if(cryo_beaker.reagents && cryo_beaker.reagents.get_reagent_amount(PLASMA) >= NPC_MED_CRYO_PLASMA_CATALYST)
		if(reagent_grinder.beaker == cryo_beaker)
			if(!npc_in_reach(body, reagent_grinder))
				if(!walk_to_interact(reagent_grinder) && walk_has_no_route())
					abort_cryo_batch("no route to detach grinder beaker")
				return
			brain.actor.api_ui(reagent_grinder, list("action" = "detach"))
			return
		set_state(MED_STATE_CRYO_PREP)
		return

	if(reagent_grinder.beaker != cryo_beaker)
		if(!brain.actor.hold_module(G))
			abort_cryo_batch("cannot hold chemistry gripper")
			return
		if(G.wrapped && G.wrapped != cryo_beaker)
			brain.actor.api_gripper_drop()
			return
		if(G.wrapped != cryo_beaker)
			if(!npc_in_reach(body, cryo_beaker))
				if(!walk_to_interact(cryo_beaker) && walk_has_no_route())
					abort_cryo_batch("no route to beaker for grinder")
				return
			if(!brain.actor.api_use_gripper(cryo_beaker))
				abort_cryo_batch("failed to grip beaker for grinder")
			return
		if(!npc_in_reach(body, reagent_grinder))
			if(!walk_to_interact(reagent_grinder) && walk_has_no_route())
				abort_cryo_batch("no route to reagent grinder")
			return
		if(container_in_use(reagent_grinder.beaker, cryo_beaker))
			abort_cryo_batch("reagent grinder is in use")
			return
		if(reagent_grinder.beaker)
			brain.actor.api_ui(reagent_grinder, list("action" = "detach"))
			return
		if(!brain.actor.api_use_gripper(reagent_grinder) || reagent_grinder.beaker != cryo_beaker)
			abort_cryo_batch("failed to insert beaker into grinder")
			return

	// Grinding pours everything loaded into the beaker: somebody else's items mean the grinder is in use.
	for(var/obj/item/loaded in reagent_grinder.holdingitems)
		if(!istype(loaded, /obj/item/stack/sheet/mineral/plasma))
			abort_cryo_batch("reagent grinder is in use")
			return
	var/obj/item/stack/sheet/mineral/plasma/in_grinder = locate(/obj/item/stack/sheet/mineral/plasma) in reagent_grinder.holdingitems
	if(!in_grinder)
		if(!cryo_plasma_sheet || cryo_plasma_sheet.gcDestroyed)
			if(istype(G.wrapped, /obj/item/stack/sheet/mineral/plasma))
				cryo_plasma_sheet = G.wrapped
			else
				cryo_plasma_sheet = npc_med_find_plasma_sheet(body.z, get_turf(reagent_grinder) || home_turf, brain)
		if(!cryo_plasma_sheet)
			abort_cryo_batch("no plasma sheet found for grinder")
			return
		npc_claim_box(cryo_plasma_sheet, brain)
		if(!brain.actor.hold_module(G))
			abort_cryo_batch("cannot hold chemistry gripper")
			return
		if(G.wrapped && G.wrapped != cryo_plasma_sheet)
			brain.actor.api_gripper_drop()
			return
		if(G.wrapped != cryo_plasma_sheet)
			if(!npc_in_reach(body, cryo_plasma_sheet))
				if(!walk_to_interact(cryo_plasma_sheet) && walk_has_no_route())
					abort_cryo_batch("no route to plasma sheet")
				return
			if(!brain.actor.api_use_gripper(cryo_plasma_sheet))
				abort_cryo_batch("failed to grip plasma sheet")
			return
		if(!npc_in_reach(body, reagent_grinder))
			if(!walk_to_interact(reagent_grinder) && walk_has_no_route())
				abort_cryo_batch("no route to reagent grinder")
			return
		// `reagentgrinder/attackby` returns 0 even when the sheet is inserted.
		brain.actor.api_use_gripper(reagent_grinder)
		in_grinder = locate(/obj/item/stack/sheet/mineral/plasma) in reagent_grinder.holdingitems
		if(!in_grinder && G.wrapped)
			abort_cryo_batch("failed to load plasma sheet into grinder")
		return

	if(!npc_in_reach(body, reagent_grinder))
		if(!walk_to_interact(reagent_grinder) && walk_has_no_route())
			abort_cryo_batch("no route to grind plasma")
		return
	brain.actor.api_ui(reagent_grinder, list("action" = "grind"))

/datum/npc_borg_job/medic/proc/st_cryo_dispense()
	if(!chem_dispenser || chem_dispenser.gcDestroyed || (chem_dispenser.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || !cryo_beaker || chem_dispenser.container != cryo_beaker)
		abort_cryo_batch("dispenser or beaker lost during cryomix dispense")
		return
	if(cryo_step_idx > length(cryo_steps))
		if(cryo_stage == NPC_MED_CRYO_STAGE_DEXALIN)
			cryo_stage = NPC_MED_CRYO_STAGE_STRIP_PLASMA
			set_state(MED_STATE_CRYO_MIX)
		else
			set_state(MED_STATE_CRYO_LOAD)
		return
	if(!npc_in_reach(body, chem_dispenser))
		if(!walk_to_interact(chem_dispenser) && walk_has_no_route())
			abort_cryo_batch("no route back to chem dispenser")
		return
	var/list/step = cryo_steps[cryo_step_idx]
	var/req_amt = step["amount"]
	var/req_energy = req_amt / NPC_MED_DISPENSER_ENERGY_RATIO
	if(chem_dispenser.energy < req_energy)
		if(++energy_wait_ticks >= NPC_MED_ENERGY_WAIT)
			energy_wait_ticks = 0
			if(++energy_timeouts >= NPC_MED_ENERGY_TIMEOUTS)
				brain.actor.api_ui(chem_dispenser, list("ejectBeaker" = NPC_HREF_ON))
				abort_cryo_batch("chem dispenser energy stalled")
		return
	energy_wait_ticks = 0
	energy_timeouts = 0
	if(chem_dispenser.amount != req_amt)
		brain.actor.api_ui(chem_dispenser, list("amount" = "[req_amt]"))
	if(brain.actor.api_ui(chem_dispenser, list("dispense" = step["id"])))
		cryo_step_idx++

/datum/npc_borg_job/medic/proc/st_cryo_mix()
	if(!chem_master || chem_master.gcDestroyed || (chem_master.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || !cryo_beaker)
		abort_cryo_batch("ChemMaster or beaker unavailable")
		return
	var/obj/item/weapon/gripper/chemistry/G = brain.actor.module_item(/obj/item/weapon/gripper/chemistry)
	if(!G)
		abort_cryo_batch("missing chemistry gripper")
		return

	if(chem_dispenser && chem_dispenser.container == cryo_beaker)
		if(!npc_in_reach(body, chem_dispenser))
			if(!walk_to_interact(chem_dispenser) && walk_has_no_route())
				abort_cryo_batch("no route to eject cryomix beaker")
			return
		brain.actor.api_ui(chem_dispenser, list("ejectBeaker" = NPC_HREF_ON))
		return

	if(chem_master.container != cryo_beaker)
		if(!brain.actor.hold_module(G))
			abort_cryo_batch("cannot hold chemistry gripper")
			return
		if(G.wrapped && G.wrapped != cryo_beaker)
			brain.actor.api_gripper_drop()
			return
		if(G.wrapped != cryo_beaker)
			if(!npc_in_reach(body, cryo_beaker))
				if(!walk_to_interact(cryo_beaker) && walk_has_no_route())
					abort_cryo_batch("no route to cryomix beaker")
				return
			if(!brain.actor.api_use_gripper(cryo_beaker))
				abort_cryo_batch("failed to grip cryomix beaker")
			return
		if(!npc_in_reach(body, chem_master))
			if(!walk_to_interact(chem_master) && walk_has_no_route())
				abort_cryo_batch("no route to ChemMaster")
			return
		if(chemistry_in_use(cryo_beaker))
			abort_cryo_batch("ChemMaster is in use")
			return
		if(chem_master.container)
			brain.actor.api_npc_act(chem_master, list("eject" = NPC_HREF_ON))
			return
		if(!brain.actor.api_use_gripper(chem_master) || chem_master.container != cryo_beaker)
			abort_cryo_batch("failed to insert cryomix beaker into ChemMaster")
			return

	if(!npc_in_reach(body, chem_master))
		if(!walk_to_interact(chem_master) && walk_has_no_route())
			abort_cryo_batch("no route to ChemMaster")
		return

	// Ejecting the beaker clears the ChemMaster buffer again.
	if(cryo_stage == NPC_MED_CRYO_STAGE_TRIM_PLASMA)
		var/excess = cryo_beaker.reagents.get_reagent_amount(PLASMA) - NPC_MED_CRYO_PLASMA_CATALYST
		if(excess > 0)
			brain.actor.api_npc_act(chem_master, list("add" = PLASMA, "amount" = "[excess]"))
		brain.actor.api_npc_act(chem_master, list("eject" = NPC_HREF_ON))
		cryo_stage = NPC_MED_CRYO_STAGE_DEXALIN
		set_state(MED_STATE_CRYO_PREP)
		return

	// The plasma catalyst is taken out through the empty buffer so the cryoxadone is pure.
	if(cryo_beaker.reagents && cryo_beaker.reagents.has_reagent(PLASMA))
		brain.actor.api_npc_act(chem_master, list("add" = PLASMA, "percent" = "[NPC_PERCENT]"))
	brain.actor.api_npc_act(chem_master, list("eject" = NPC_HREF_ON))
	cryo_stage = NPC_MED_CRYO_STAGE_CRYOXADONE
	set_state(MED_STATE_CRYO_PREP)

/datum/npc_borg_job/medic/proc/st_cryo_load()
	if(!cryo_cell || cryo_cell.gcDestroyed || (cryo_cell.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || !cryo_beaker)
		abort_cryo_batch("cryo cell or beaker unavailable")
		return
	var/obj/item/weapon/gripper/chemistry/G = brain.actor.module_item(/obj/item/weapon/gripper/chemistry)
	if(!G)
		abort_cryo_batch("missing chemistry gripper")
		return
	// The cell doses its beaker into the patient: it gets cryoxadone and nothing else.
	if(cryo_cell.beaker != cryo_beaker && !npc_med_holder_only(cryo_beaker.reagents, list(CRYOXADONE)))
		abort_cryo_batch("cryomix beaker is not pure cryoxadone")
		return

	if(chem_dispenser && chem_dispenser.container == cryo_beaker)
		if(!npc_in_reach(body, chem_dispenser))
			if(!walk_to_interact(chem_dispenser) && walk_has_no_route())
				abort_cryo_batch("no route to eject cryomix beaker")
			return
		brain.actor.api_ui(chem_dispenser, list("ejectBeaker" = NPC_HREF_ON))
		return

	if(cryo_cell.beaker != cryo_beaker)
		if(!brain.actor.hold_module(G))
			abort_cryo_batch("cannot hold chemistry gripper")
			return
		if(G.wrapped && G.wrapped != cryo_beaker)
			brain.actor.api_gripper_drop()
			return
		if(G.wrapped != cryo_beaker)
			if(!npc_in_reach(body, cryo_beaker))
				if(!walk_to_interact(cryo_beaker) && walk_has_no_route())
					abort_cryo_batch("no route to finished cryomix beaker")
				return
			if(!brain.actor.api_use_gripper(cryo_beaker))
				abort_cryo_batch("failed to grip finished cryomix beaker")
			return
		if(!npc_in_reach(body, cryo_cell))
			if(!walk_to_interact(cryo_cell) && walk_has_no_route())
				abort_cryo_batch("no route to cryo cell")
			return
		if(container_in_use(cryo_cell.beaker, cryo_beaker))
			abort_cryo_batch("cryo cell beaker is not this unit's")
			return
		if(cryo_cell.beaker)
			brain.actor.api_ui(cryo_cell, list("ejectBeaker" = NPC_HREF_ON))
			return
		if(!brain.actor.api_use_gripper(cryo_cell) || cryo_cell.beaker != cryo_beaker)
			abort_cryo_batch("failed to insert beaker into cryo cell")
			return

	if(!npc_in_reach(body, cryo_cell))
		if(!walk_to_interact(cryo_cell) && walk_has_no_route())
			abort_cryo_batch("no route to cryo cell")
		return

	if(!npc_med_cryo_is_cold(cryo_cell))
		warn_once("cryo_warm_[ref(cryo_cell)]", "refused to start warm cryo cell [cryo_cell.name] (freezer/gas setup out of scope).")
	else if(!cryo_cell.on && !cryo_cell.panel_open)
		brain.actor.api_ui(cryo_cell, list("switchOn" = NPC_HREF_ON))

	reset_cryo_batch()
	set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/st_cryo_on()
	if(cryo_eject_pending && (!cryo_cell || cryo_cell.gcDestroyed || cryo_cell.occupant != patient))
		cryo_eject_pending = FALSE
		if(!cryo_refused_for_patient)
			release_patient()
		set_state(MED_STATE_TRIAGE)
		return
	if(!validate_patient() || !cryo_cell || cryo_cell.gcDestroyed || (cryo_cell.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		set_state(MED_STATE_TRIAGE)
		return
	if(cryo_cell.occupant && cryo_cell.occupant != patient)
		set_state(MED_STATE_TRIAGE)
		return

	if(cryo_cell.occupant != patient)
		if(!npc_med_cryo_is_cold(cryo_cell))
			warn_once("cryo_warm_[ref(cryo_cell)]", "refused warm cryo cell [cryo_cell.name] (freezer/gas setup out of scope).")
			cryo_refused_for_patient = TRUE
			set_state(MED_STATE_TRIAGE)
			return
		if(cryo_cell.panel_open && !cryo_cell.on)
			warn_once("cryo_panel_[ref(cryo_cell)]", "refused cryo cell [cryo_cell.name] with open maintenance panel.")
			cryo_refused_for_patient = TRUE
			set_state(MED_STATE_TRIAGE)
			return
		if(!npc_med_patient_can_be_moved(patient))
			if(body.pulling == patient)
				brain.actor.api_release()
			set_state(MED_STATE_TRIAGE)
			return
		var/cryo_move = npc_med_move_patient_to(brain, patient, cryo_cell, bed_state)
		if(cryo_move == NPC_MED_MOVE_FAILED)
			pipeline_fail("could not move patient to cryo cell")
			return
		if(cryo_move != NPC_MED_MOVE_DELIVERED)
			return
		if(cryo_cell.occupant != patient)
			warn_once("cryo_unplumbed_[ref(cryo_cell)]", "cryo cell [cryo_cell.name] refused patient (unplumbed or blocked).")
			cryo_refused_for_patient = TRUE
			set_state(MED_STATE_TRIAGE)
			return
		cryo_patient_start_time = world.time
		cryo_patient_last_dmg = npc_med_total_damage(patient) + patient.getCloneLoss()
		cryo_eject_tries = 0
		cryo_eject_pending = FALSE
		return

	if(bed_state["bed"])
		if(!npc_med_stow_roller_bed(brain, bed_state["bed"]))
			return
		bed_state["bed"] = null
		bed_state["patient"] = null

	if(!npc_in_reach(body, cryo_cell))
		if(!walk_to_interact(cryo_cell) && walk_has_no_route())
			pipeline_fail("no route back to cryo cell")
		return

	// Never call ejectOccupant while `ejecting` is already active.
	if(cryo_cell.ejecting)
		return

	if(!cryo_cell.on)
		if(cryo_cell.panel_open)
			warn_once("cryo_panel_[ref(cryo_cell)]", "cryo cell [cryo_cell.name] has its maintenance panel open; ejecting [patient.name].")
			if(patient.health <= NPC_MED_CRIT_HEALTH)
				cryo_refused_for_patient = TRUE
			if(cryo_eject("panel open"))
				if(!cryo_refused_for_patient)
					release_patient()
				set_state(MED_STATE_TRIAGE)
			return
		if(!npc_med_cryo_is_cold(cryo_cell))
			warn_once("cryo_warm_[ref(cryo_cell)]", "refused to start warm cryo cell [cryo_cell.name] (freezer/gas setup out of scope).")
			cryo_refused_for_patient = TRUE
			set_state(MED_STATE_TRIAGE)
			return
		brain.actor.api_ui(cryo_cell, list("switchOn" = NPC_HREF_ON))
		if(cryo_cell.on)
			return

	var/cur_dmg = npc_med_total_damage(patient) + patient.getCloneLoss()
	if(cryo_patient_last_dmg < 0 || cur_dmg < cryo_patient_last_dmg)
		cryo_patient_last_dmg = cur_dmg
		cryo_patient_start_time = world.time

	if(patient.getCloneLoss() <= NPC_MED_CRYO_CLONE_DONE && npc_med_total_damage(patient) <= NPC_MED_CRYO_DAMAGE_DONE)
		if(cryo_eject("healed"))
			release_patient()
			set_state(MED_STATE_TRIAGE)
		return

	if(cryo_patient_start_time && world.time >= cryo_patient_start_time + NPC_MED_CRYO_TIMEOUT)
		if(npc_med_cryo_mix_volume(cryo_cell) <= 0)
			warn_once("cryo_dry_[ref(patient)]", "cryo cell [cryo_cell.name] ran out of cryomix with [patient.name] inside; ejecting the patient to restock.")
			cryo_backoff_until = 0
		else
			warn_once("cryo_timeout_[ref(patient)]", "cryo care for [patient.name] stalled without improvement; ejecting the patient.")
			// Somebody critical is never blacklisted: they stay in care.
			if(patient.health <= NPC_MED_CRIT_HEALTH)
				cryo_refused_for_patient = TRUE
			else if(brain && brain.memory)
				brain.memory.note_unreachable(patient)
		if(cryo_eject("no improvement"))
			if(!cryo_refused_for_patient)
				release_patient()
			set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/cryo_eject(var/why)
	if(cryo_eject_tries >= NPC_MED_EJECT_TRIES)
		warn_once("cryo_eject_[ref(patient)]", "COULD NOT EJECT [patient.name] from cryo cell [cryo_cell.name] ([why]); the patient is still inside and somebody must let them out.")
		if(brain && brain.memory)
			brain.memory.note_unreachable(patient)
		release_patient()
		set_state(MED_STATE_TRIAGE)
		return FALSE
	cryo_eject_tries++
	brain.actor.api_ui(cryo_cell, list("ejectOccupant" = NPC_HREF_ON))
	if(cryo_cell.occupant != patient)
		return TRUE
	if(cryo_cell.ejecting)
		cryo_eject_pending = TRUE
	return FALSE

/datum/npc_borg_job/medic/proc/st_surgery_setup()
	if(!validate_patient())
		set_state(MED_STATE_TRIAGE)
		return
	if(!optable || optable.gcDestroyed)
		if(open_incision())
			hold_open_incision("no operating table")
			return
		set_state(MED_STATE_TRIAGE)
		return
	if(world.time < surgery_retry_time)
		return

	var/datum/organ/external/O = surgery_zone ? patient.get_organ(surgery_zone) : null
	if(!O || (!npc_med_limb_needs_surgery(patient, O) && O.open <= 0))
		O = npc_med_find_surgery_limb(patient)
		surgery_zone = O ? O.name : null
	if(!O || !surgery_zone)
		set_state(MED_STATE_TRIAGE)
		return

	if(!npc_med_patient_anesthetized(patient))
		if(O.open <= 0)
			warn_once("surg_awake_[ref(patient)]", "[patient.name] is conscious; refusing surgery without anaesthesia.")
			surgery_refused_for_patient = TRUE
			set_state(MED_STATE_TRIAGE)
			return
		// The patient woke on the table with the incision open: nothing new is started, but the wound is closed.
		warn_once("surg_woke_[ref(patient)]", "[patient.name] woke with the [surgery_zone] incision open; closing it without anaesthesia.")
		surgery_closing_only = TRUE

	// Preempt if another critical patient arrives and the current limb is not incised.
	if(O.open <= 0)
		var/mob/living/carbon/human/crit = npc_med_find_patient(body.z, brain, null, deferred, waiting_holds())
		if(crit && crit != patient && crit.health <= NPC_MED_CRIT_HEALTH)
			set_patient(crit)
			set_state(MED_STATE_TRIAGE)
			return

	if(!npc_med_on_surgery_surface(patient))
		var/surg_move = npc_med_move_patient_to(brain, patient, optable, bed_state)
		if(surg_move == NPC_MED_MOVE_FAILED)
			pipeline_fail("could not move patient to operating table")
		else if(surg_move == NPC_MED_MOVE_DELIVERED && !npc_med_on_surgery_surface(patient))
			pipeline_fail("could not place patient on operating table")
		return

	if(bed_state["bed"])
		if(!npc_med_stow_roller_bed(brain, bed_state["bed"]))
			return
		bed_state["bed"] = null
		bed_state["patient"] = null

	if(!npc_in_reach(body, patient))
		if(!brain.actor.api_walk_beside(patient, NPC_ROUTE_WALK) && walk_has_no_route())
			pipeline_fail("no route beside operating table")
		return

	if(surgery_steps_done >= NPC_MED_SURGERY_MAX_STEPS || surgery_fails >= NPC_MED_SURGERY_FAIL_LIMIT)
		surgery_closing_only = TRUE
		if(O.open <= 0)
			warn_once("surg_cap_[ref(patient)]", "stopped surgery on [patient.name] after safety cap (steps=[surgery_steps_done], fails=[surgery_fails]).")
			surgery_refused_for_patient = TRUE
			set_state(MED_STATE_TRIAGE)
			return

	var/list/plan = npc_med_plan_surgery_step(body, patient, surgery_zone, surgery_closing_only)
	if(!plan)
		if(O.open > 0 && !surgery_closing_only)
			surgery_closing_only = TRUE
			plan = npc_med_plan_surgery_step(body, patient, surgery_zone, TRUE)
		if(!plan)
			if(O.open > 0)
				hold_open_incision("no closing step available")
				return
			surgery_refused_for_patient = TRUE
			set_state(MED_STATE_TRIAGE)
			return
	// A close that keeps failing is reported and retried at intervals, never abandoned.
	if(O.open > 0 && surgery_fails >= NPC_MED_SURGERY_FAIL_LIMIT)
		hold_open_incision("closing the wound keeps failing")

	surgery_prev_sig = npc_med_limb_surgery_sig(patient, surgery_zone)
	surgery_step_is_clamp = istype(plan["step"], /datum/surgery_step/generic/clamp_bleeders) ? TRUE : FALSE
	surgery_step_active = TRUE
	if(!brain.actor.api_surgery_step(plan["tool"], patient, plan["zone"], surgery_closing_only && O.open > 0))
		surgery_step_active = FALSE
		surgery_fails++
		if(surgery_fails >= NPC_MED_SURGERY_FAIL_LIMIT)
			surgery_closing_only = TRUE
		return
	set_state(MED_STATE_SURGERY_STEP)

/datum/npc_borg_job/medic/proc/st_surgery_step()
	if(brain.actor.busy)
		return
	surgery_step_active = FALSE
	if(!patient || patient.gcDestroyed)
		release_patient()
		set_state(MED_STATE_TRIAGE)
		return
	var/cur_sig = npc_med_limb_surgery_sig(patient, surgery_zone)
	var/progressed = (cur_sig != surgery_prev_sig) ? TRUE : FALSE
	if(!progressed && surgery_step_is_clamp && !npc_med_limb_is_bleeding(patient, surgery_zone))
		progressed = TRUE
	if(progressed)
		surgery_steps_done++
	else
		surgery_fails++
		if(surgery_fails >= NPC_MED_SURGERY_FAIL_LIMIT)
			warn_once("surg_fail_[ref(patient)]", "surgery on [patient.name] hit failure limit ([surgery_fails]); switching to cauterize/close.")
			surgery_closing_only = TRUE
	set_state(MED_STATE_SURGERY_SETUP)

/datum/npc_borg_job/medic/proc/release_corpse()
	if(body && !body.gcDestroyed && corpse && body.pulling == corpse && brain && brain.actor)
		brain.actor.api_release()
	if(corpse)
		npc_release_box(corpse, brain)
	corpse = null
	target_morgue = null
	corpse_step = null
	corpse_step_tries = 0
	clone_scan_tries = 0
	clone_next_scan_time = 0
	clone_scan_waiting = FALSE
	clone_target_ckey = null
	clone_target_name = null

/datum/npc_borg_job/medic/proc/set_corpse(var/mob/living/carbon/human/H)
	if(H == corpse)
		return
	release_corpse()
	corpse = H
	if(corpse)
		pipeline_tries = 0
		npc_claim_box(corpse, brain)

/// The effect of a corpse-handling action only shows on the next think.
/datum/npc_borg_job/medic/proc/corpse_step_spent(var/step)
	if(corpse_step != step)
		corpse_step = step
		corpse_step_tries = 0
	corpse_step_tries++
	if(corpse_step_tries <= NPC_MED_CORPSE_STEP_TRIES)
		return FALSE
	warn_once("corpse_step_[ref(corpse)]", "could not [step] in [NPC_MED_CORPSE_STEP_TRIES] attempts; leaving [corpse.name] where it is.")
	leave_tray()
	give_up_corpse()
	standby_until = world.time + NPC_MED_STANDBY_TIME
	set_state(MED_STATE_STANDBY)
	return TRUE

/// A tray with any mob on it, the given-up corpse included, stays out; an empty one is pushed back, since it blocks the way.
/datum/npc_borg_job/medic/proc/leave_tray()
	if(!target_morgue || target_morgue.gcDestroyed || !target_morgue.connected)
		return
	var/obj/structure/m_tray/tray = target_morgue.connected
	if(!npc_in_reach(body, tray) || (locate(/mob/living) in tray.loc))
		return
	brain.actor.api_click_empty(tray)

/datum/npc_borg_job/medic/proc/give_up_corpse(var/leave_alone = NPC_BLACKLIST_TIME)
	if(!corpse)
		return
	if(brain && brain.memory)
		brain.memory.note_unreachable(corpse, leave_alone)
	release_corpse()

/datum/npc_borg_job/medic/proc/st_clone_scan()
	if(!corpse || corpse.gcDestroyed || corpse.stat != DEAD || npc_med_is_forbidden_atom(corpse) || npc_med_corpse_in_use(corpse, body))
		release_corpse()
		set_state(MED_STATE_TRIAGE)
		return
	if(!cloning_console || cloning_console.gcDestroyed || (cloning_console.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || !clone_scanner || clone_scanner.gcDestroyed || (clone_scanner.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		set_state(MED_STATE_MORGUE)
		return

	if(npc_med_corpse_clonable_state(corpse) == NPC_MED_CORPSE_INELIGIBLE)
		set_state(MED_STATE_MORGUE)
		return

	if(corpse.ckey && cloning_console.find_record(corpse.ckey))
		clone_target_ckey = corpse.ckey
		clone_target_name = corpse.real_name
		set_state(MED_STATE_CLONE_START)
		return

	if(clone_scanner.occupant && clone_scanner.occupant != corpse)
		release_corpse()
		set_state(MED_STATE_TRIAGE)
		return

	if(clone_scanner.occupant != corpse)
		var/clone_move = npc_med_move_patient_to(brain, corpse, clone_scanner, bed_state)
		if(clone_move == NPC_MED_MOVE_FAILED)
			pipeline_fail("could not move corpse to DNA scanner")
		else if(clone_move == NPC_MED_MOVE_DELIVERED)
			corpse_step_spent("put the corpse into the DNA scanner")
		return

	if(bed_state["bed"])
		if(!npc_med_stow_roller_bed(brain, bed_state["bed"]))
			return
		bed_state["bed"] = null
		bed_state["patient"] = null

	if(!npc_in_reach(body, cloning_console))
		if(!walk_to_interact(cloning_console) && walk_has_no_route())
			pipeline_fail("no route to cloning console")
		return

	if(cloning_console.loading)
		return

	if(clone_scan_waiting)
		clone_scan_waiting = FALSE
		if(corpse.ckey && cloning_console.find_record(corpse.ckey))
			clone_target_ckey = corpse.ckey
			clone_target_name = corpse.real_name
			set_state(MED_STATE_CLONE_START)
			return
		clone_scan_tries++
		clone_next_scan_time = world.time + NPC_MED_CLONE_RETRY
		if(clone_scan_tries >= NPC_MED_CLONE_RETRY_LIMIT)
			warn_once("clone_retry_[ref(corpse)]", "could not scan [corpse.name] after [NPC_MED_CLONE_RETRY_LIMIT] attempts (no client/ghost in body); moving corpse to morgue.")
			set_state(MED_STATE_MORGUE)
		return

	if(world.time < clone_next_scan_time)
		return

	// The scan does not need the scanner locked.
	if(brain.actor.api_ui(cloning_console, list("scan" = "\ref[clone_scanner]")))
		clone_scan_waiting = TRUE

/// Only a corpse this unit brought in is cloned, never a record already stored in the console.
/datum/npc_borg_job/medic/proc/st_clone_start()
	if(!corpse || corpse.gcDestroyed || corpse.stat != DEAD)
		release_corpse()
		set_state(MED_STATE_TRIAGE)
		return
	if(!cloning_console || cloning_console.gcDestroyed || (cloning_console.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		set_state(MED_STATE_MORGUE)
		return
	if(!npc_in_reach(body, cloning_console))
		if(!walk_to_interact(cloning_console) && walk_has_no_route())
			pipeline_fail("no route to cloning console")
		return

	var/datum/dna2/record/R = clone_target_ckey ? cloning_console.find_record(clone_target_ckey) : null
	if(!R)
		set_state(MED_STATE_MORGUE)
		return

	var/obj/machinery/cloning/clonepod/ready_pod = npc_med_find_clone_pod(cloning_console, TRUE, TRUE)
	if(!ready_pod)
		if(npc_med_find_clone_pod(cloning_console, FALSE, TRUE))
			warn_once("clone_biomass_[ref(cloning_console)]", "cloning pod has insufficient biomass (< [NPC_MED_CLONE_BIOMASS]); human restock required.")
		set_state(MED_STATE_MORGUE)
		return

	// The pod would refuse this record: asking anyway only wears the console out.
	if(!npc_med_record_clonable(R, corpse))
		warn_once("clone_record_[ref(corpse)]", "the stored record of [corpse.name] cannot be cloned (its mind is not this body's, or is in a living body); moving the corpse to the morgue.")
		set_state(MED_STATE_MORGUE)
		return

	// The "clone" link carries the record itself.
	var/list/busy_before = list()
	for(var/obj/machinery/cloning/clonepod/P in cloning_console.pods)
		if(P && !P.gcDestroyed && (length(P.occupants) || P.working))
			busy_before[P] = TRUE
	clone_target_name = R.dna ? R.dna.real_name : clone_target_name
	brain.actor.api_ui(cloning_console, list("clone" = "\ref[R]"))

	var/obj/machinery/cloning/clonepod/active_pod = npc_med_find_active_clone_pod(cloning_console, busy_before)
	if(active_pod)
		clone_pod = active_pod
		clone_wait_start = world.time
		if(corpse && clone_scanner && corpse.loc == clone_scanner)
			set_state(MED_STATE_CLONE_WAIT)
			return
		release_corpse()
		set_state(MED_STATE_CLONE_WAIT)
		return

	warn_once("clone_start_[ref(R)]", "cloning console refused to start clone for [clone_target_name ? clone_target_name : "record"].")
	set_state(MED_STATE_MORGUE)

/datum/npc_borg_job/medic/proc/end_clone_wait(var/leave_pod_alone = FALSE)
	clone_wait_start = 0
	if(leave_pod_alone)
		clone_rejoin_time = world.time + NPC_MED_CLONE_TIMEOUT

/datum/npc_borg_job/medic/proc/forget_clone_pod()
	clone_pod = null
	clone_growing = null

/// No walking, no mob list.
/datum/npc_borg_job/medic/proc/clone_came_out()
	if(!cloning_console || cloning_console.gcDestroyed || (clone_pod && clone_pod.gcDestroyed))
		forget_clone_pod()
		return FALSE
	if(!clone_pod)
		clone_pod = npc_med_find_active_clone_pod(cloning_console)
	if(!clone_pod)
		return FALSE
	if(length(clone_pod.occupants))
		var/mob/living/carbon/human/O = clone_pod.occupants[1]
		if(istype(O))
			clone_growing = O
		return FALSE
	if(clone_pod.working)
		return FALSE
	var/mob/living/carbon/human/found_clone = clone_growing
	forget_clone_pod()
	if(!found_clone || found_clone.gcDestroyed || found_clone.stat == DEAD || !isturf(found_clone.loc) || found_clone.z != body.z || npc_med_is_forbidden_atom(found_clone))
		return FALSE
	post_clone_patient = found_clone
	return TRUE

/datum/npc_borg_job/medic/proc/clone_pod_to_wait_at()
	if(world.time < clone_rejoin_time || !clone_pod || clone_pod.gcDestroyed)
		return null
	return (length(clone_pod.occupants) || clone_pod.working) ? clone_pod : null

/// Never early-ejects a locked or working pod.
/datum/npc_borg_job/medic/proc/st_clone_wait()
	if(clone_came_out())
		end_clone_wait()
		set_state(MED_STATE_POST_CLONE)
		return
	if(!clone_pod)
		end_clone_wait()
		set_state(MED_STATE_TRIAGE)
		return
	if(!clone_wait_start)
		clone_wait_start = world.time

	var/turf/watch_turf = clone_pod.output_turf() || get_turf(clone_pod)
	if(watch_turf && !npc_in_reach(body, watch_turf))
		walk_to_interact(watch_turf)

	if(world.time >= clone_wait_start + NPC_MED_CLONE_TIMEOUT)
		warn_once("clone_timeout_[ref(clone_pod)]", "clone pod wait timed out; pod will finish on its own.")
		end_clone_wait(TRUE)
		set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/st_post_clone()
	if(!post_clone_patient || post_clone_patient.gcDestroyed)
		post_clone_patient = null
		clone_pod = null
		set_state(MED_STATE_TRIAGE)
		return
	if(post_clone_patient.stat == DEAD)
		set_corpse(post_clone_patient)
		post_clone_patient = null
		clone_pod = null
		set_state(MED_STATE_MORGUE)
		return
	if(post_clone_patient.lying && (post_clone_patient.sleeping > 0 || post_clone_patient.paralysis > 0))
		if(!npc_in_reach(body, post_clone_patient))
			if(!brain.actor.api_walk_beside(post_clone_patient, NPC_ROUTE_WALK) && walk_has_no_route())
				set_patient(post_clone_patient)
				post_clone_patient = null
				clone_pod = null
				set_state(MED_STATE_TRIAGE)
			return
		var/obj/item/weapon/revivalprod/RP = brain.actor.module_item(/obj/item/weapon/revivalprod)
		if(RP && brain.actor.hold_module(RP))
			brain.actor.api_use_with(RP, post_clone_patient)
			return

	set_patient(post_clone_patient)
	post_clone_patient = null
	clone_pod = null
	set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/st_morgue()
	if(!corpse || corpse.gcDestroyed || corpse.stat != DEAD || npc_med_is_forbidden_atom(corpse) || npc_med_corpse_in_use(corpse, body))
		release_corpse()
		set_state(MED_STATE_TRIAGE)
		return
	if(istype(corpse.loc, /obj/structure/morgue))
		release_corpse()
		set_state(MED_STATE_TRIAGE)
		return

	if(clone_scanner && corpse.loc == clone_scanner)
		if(clone_scanner.locked && cloning_console && !cloning_console.gcDestroyed)
			if(!npc_in_reach(body, cloning_console))
				if(!walk_to_interact(cloning_console) && walk_has_no_route())
					pipeline_fail("no route to unlock DNA scanner")
				return
			if(corpse_step_spent("unlock the DNA scanner"))
				return
			brain.actor.api_ui(cloning_console, list("lock" = "\ref[clone_scanner]"))
			return
		if(!npc_in_reach(body, clone_scanner))
			if(!walk_to_interact(clone_scanner) && walk_has_no_route())
				pipeline_fail("no route to eject corpse from DNA scanner")
			return
		if(corpse_step_spent("take the corpse out of the DNA scanner"))
			return
		var/turf/eject_turf = npc_med_standable_for(clone_scanner, body) || get_turf(body)
		if(eject_turf && !npc_med_is_forbidden_area(get_area(eject_turf)))
			brain.actor.api_drag_out(clone_scanner, eject_turf)
		return

	if(!target_morgue || target_morgue.gcDestroyed || length(target_morgue.contents))
		var/obj/structure/morgue/best_morgue = null
		var/best_in_morgue = FALSE
		var/turf/from_turf = get_turf(body)
		for(var/obj/structure/morgue/M in morgue_list)
			if(!M || M.gcDestroyed || !isturf(M.loc) || M.z != body.z)
				continue
			if(npc_med_is_forbidden_atom(M) || !npc_med_is_medbay_area(get_area(M)))
				continue
			if(brain && brain.memory && brain.memory.is_blacklisted(M))
				continue
			if(length(M.contents))
				continue
			var/turf/tray_turf = get_step(M, M.dir)
			if(!tray_turf || npc_med_is_forbidden_area(get_area(tray_turf)))
				continue
			if(M.connected)
				var/mob/occ = locate(/mob) in M.connected.loc
				if(occ && occ != corpse)
					continue
			else if(!npc_turf_walkable(tray_turf))
				continue
			if(!npc_med_morgue_stand_turf(M, from_turf) || !npc_med_standable_for(M.connected ? M.connected : tray_turf, from_turf))
				continue
			var/in_morgue = istype(get_area(M), /area/medical/morgue) ? TRUE : FALSE
			var/better = FALSE
			if(!best_morgue || (in_morgue && !best_in_morgue))
				better = TRUE
			else if(in_morgue == best_in_morgue && from_turf)
				var/cd = get_dist(from_turf, M)
				var/bd = get_dist(from_turf, best_morgue)
				if(cd < bd || (cd == bd && (M.y < best_morgue.y || (M.y == best_morgue.y && M.x < best_morgue.x))))
					better = TRUE
			if(better)
				best_morgue = M
				best_in_morgue = in_morgue
		target_morgue = best_morgue
	if(!target_morgue)
		warn_once("no_morgue_[body.z]", "no empty morgue tray available on z[body.z]; leaving [corpse.name] in place.")
		if(brain && brain.memory)
			brain.memory.note_unreachable(corpse)
		release_corpse()
		set_state(MED_STATE_TRIAGE)
		return

	if(!target_morgue.connected)
		// A unit standing where the tray slides out blocks it, and the morgue deletes the tray.
		var/turf/tray_turf = get_step(target_morgue, target_morgue.dir)
		if(get_turf(body) == tray_turf || !npc_in_reach(body, target_morgue))
			var/turf/stand = npc_med_morgue_stand_turf(target_morgue, body)
			if(!stand)
				if(brain && brain.memory)
					brain.memory.note_unreachable(target_morgue)
				target_morgue = null
				return
			if(!brain.actor.api_walk_to(stand, TRUE, TRUE, NPC_ROUTE_WALK) && walk_has_no_route())
				pipeline_fail("no route to morgue")
			return
		brain.actor.api_click_empty(target_morgue)
		if(!target_morgue.connected)
			if(brain && brain.memory)
				brain.memory.note_unreachable(target_morgue)
			target_morgue = null
		return

	if(corpse.loc != target_morgue.connected.loc)
		var/morgue_move = npc_med_move_patient_to(brain, corpse, target_morgue.connected, bed_state)
		if(morgue_move == NPC_MED_MOVE_FAILED)
			pipeline_fail("could not move corpse to morgue tray")
		else if(morgue_move == NPC_MED_MOVE_DELIVERED)
			corpse_step_spent("put the corpse on the morgue tray")
		return

	if(!npc_in_reach(body, target_morgue.connected))
		if(!walk_to_interact(target_morgue.connected) && walk_has_no_route())
			pipeline_fail("no route to close morgue tray")
		return

	// Closing takes in everything loose on the tray's tile, and leaves out a corpse that is anchored.
	if(corpse_step_spent("close the morgue tray on the corpse"))
		return
	for(var/mob/living/other in target_morgue.connected.loc)
		if(other != corpse)
			return // somebody is lying on the tray: they are not to be shut in with the corpse
	brain.actor.api_click_empty(target_morgue.connected)
	if(corpse.loc == target_morgue)
		release_corpse()
		set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/at_recharge_area()
	return body && home_z() && body.z == home_z()

/datum/npc_borg_job/medic/home_z()
	if(body && body.npc_dock && !body.npc_dock.gcDestroyed)
		return body.npc_dock.z
	return body ? body.z : 0

/datum/npc_borg_job/medic/retreat_turf()
	return home_turf

/datum/npc_borg_job/medic/return_time_ds()
	if(!body || !body.npc_dock)
		return 0
	if(body.z == body.npc_dock.z)
		var/obj/machinery/recharge_station/npc_dock/dock = body.npc_dock
		if(return_route_dock != dock || world.time >= return_route_time + NPC_RETURN_ROUTE_REFRESH)
			return_route_dock = dock
			return_route_time = world.time
			var/turf/stand = npc_standable_near(get_turf(dock))
			var/list/route = (stand && isturf(body.loc)) ? npc_find_path(body, stand, NPC_PATH_NODE_LIMIT, body) : null
			return_route_len = length(route)
		var/tiles = return_route_len ? return_route_len : get_dist(body, dock) * NPC_DIG_DETOUR_FACTOR
		return tiles * NPC_RETURN_DS_PER_TILE
	return 0

/// A unit with a patient lying open finishes closing before it leaves to recharge; the brain still sends it at the cell reserve.
/datum/npc_borg_job/medic/defers_recharge()
	return open_incision() ? TRUE : FALSE

/datum/npc_borg_job/medic/route_to_recharge()
	// Out of charge with the incision still open: the claim is kept so the unit comes straight back.
	if(open_incision())
		warn_once("surg_recharge_[ref(patient)]", "must recharge with the [surgery_zone] incision on [patient.name] still OPEN. A surgeon is needed.")
		if(body.pulling == patient)
			brain.actor.api_release()
	else
		release_patient()
	var/obj/machinery/recharge_station/npc_dock/dock = body ? body.npc_dock : null
	if(dock && !dock.gcDestroyed)
		var/turf/stand = npc_standable_near(get_turf(dock))
		if(stand && !npc_med_is_forbidden_area(get_area(stand)))
			brain.actor.api_walk_to(stand, TRUE, TRUE, NPC_ROUTE_RECHARGE)

/datum/npc_borg_job/medic/on_recharge_blocked()
	if(!body || !body.pulling)
		return FALSE
	if(!open_incision())
		release_patient()
	brain.actor.api_release()
	return TRUE

/datum/npc_borg_job/medic/on_recharged()
	set_state(MED_STATE_RESOLVE)
