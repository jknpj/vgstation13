/*
	Medic Automaton job (Phase 1): skeleton, hard virology exclusion, medbay resolution,
	triage, diagnosis, basic trauma/burn/splint/hypospray care, sleeper, and IV blood
	transfusion with compatibility and viral checks.

	Every action runs strictly through `npc_api.dm` player-equivalent procs (no client
	shortcuts, no map coordinates). Virology areas, machines, dishes, vials, vaccines, and
	virus-bearing blood are excluded everywhere.
*/

/datum/npc_borg_job/medic
	job_id = "medic"
	job_name = "Medical Officer"
	job_desc = "Triages and treats injured crew in Medbay with medical kits, hypospray, sleepers, and IV drips (strictly excluding Virology)."
	required_module_name = MEDICAL_MODULE

	/// Resolved medbay anchor turf and treatment/chemistry machines on the unit's home z-level.
	var/turf/home_turf = null
	var/obj/machinery/sleeper/sleeper = null
	var/obj/machinery/bodyscanner/bodyscanner = null
	var/obj/machinery/iv_drip/iv_drip = null
	var/obj/machinery/chem_dispenser/chem_dispenser = null
	var/obj/machinery/chem_master/chem_master = null
	var/obj/structure/table/pill_table = null

	/// Claimed patient and active blood transfusion container.
	var/mob/living/carbon/human/patient = null
	var/obj/item/weapon/reagent_containers/blood_container = null

	/// Pill synthesis batch state (Phase 2).
	var/obj/item/weapon/reagent_containers/glass/beaker/pill_beaker = null
	var/pill_target = null
	var/list/pill_steps = null
	var/pill_step_idx = 0
	var/energy_wait_ticks = 0
	var/energy_timeouts = 0
	var/turf/pill_made_turf = null
	var/pill_backoff_until = 0

	/// State machine, retry/backoff timers, and per-patient diagnostic flags.
	var/state = MED_STATE_RESOLVE
	var/resolved = FALSE
	var/next_resolve_time = 0
	var/standby_until = 0
	var/pipeline_tries = 0
	var/sleeper_waits = 0
	var/patient_scanned = FALSE
	var/patient_infected = FALSE
	var/sleeper_crit_refused = FALSE
	var/list/warned = list()

	/// Cached home-route measurement for brain recharge preemption.
	var/return_route_len = 0
	var/return_route_time = 0
	var/obj/machinery/recharge_station/npc_dock/return_route_dock = null

/datum/npc_borg_job/medic/Destroy()
	if(body && !body.gcDestroyed && patient && body.pulling == patient)
		body.stop_pulling()
	if(patient)
		npc_release_box(patient, brain)
	if(iv_drip)
		npc_release_box(iv_drip, brain)
	if(blood_container)
		npc_release_box(blood_container, brain)
	reset_pill_batch()
	if(body && !body.gcDestroyed)
		body.forbidden_areas = null
	home_turf = null
	sleeper = null
	bodyscanner = null
	iv_drip = null
	chem_dispenser = null
	chem_master = null
	pill_table = null
	patient = null
	blood_container = null
	warned = null
	return_route_dock = null
	return ..()

/datum/npc_borg_job/medic/trace_job()
	return job_id

/datum/npc_borg_job/medic/trace_phase()
	return state

/datum/npc_borg_job/medic/station_job_type()
	return /datum/job/doctor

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

/datum/npc_borg_job/medic/proc/walk_has_no_route()
	return brain && brain.actor && brain.actor.last_walk_result == NPC_WALK_FAILED && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE

/datum/npc_borg_job/medic/proc/walk_to_interact(var/atom/target)
	if(!target || !brain || !brain.actor)
		return FALSE
	var/turf/stand = npc_med_standable_for(target, body)
	if(stand)
		return brain.actor.api_walk_to(stand, TRUE, TRUE, NPC_ROUTE_WALK)
	return brain.actor.api_walk_beside(target, NPC_ROUTE_WALK)

/datum/npc_borg_job/medic/proc/release_patient()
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
	sleeper_waits = 0
	pipeline_tries = 0

/datum/npc_borg_job/medic/proc/set_patient(var/mob/living/carbon/human/H)
	if(H == patient)
		return
	release_patient()
	patient = H
	if(patient)
		npc_claim_box(patient, brain)

/datum/npc_borg_job/medic/proc/pipeline_fail(var/reason)
	pipeline_tries++
	if(pipeline_tries >= NPC_MED_MAX_PIPELINE_TRIES)
		warn_once("pipe_[state]", "medical pipeline [state] stalled ([reason]); entering standby.")
		if(patient && brain && brain.memory)
			brain.memory.note_unreachable(patient)
		release_patient()
		standby_until = world.time + NPC_MED_STANDBY_TIME
		set_state(MED_STATE_STANDBY)
		return TRUE
	return FALSE

/datum/npc_borg_job/medic/deploy_check(var/turf/T)
	if(!T)
		return "no spawn turf"
	var/turf/med_floor = npc_med_find_home_turf(T.z)
	if(!med_floor)
		return "no non-virology medbay floor on z[T.z]"
	var/has_machine = npc_med_find_machine(/obj/machinery/sleeper, T.z) || npc_med_find_machine(/obj/machinery/bodyscanner, T.z) || npc_med_find_machine(/obj/machinery/chem_dispenser, T.z) || npc_med_find_machine(/obj/machinery/optable, T.z) || npc_med_find_machine(/obj/machinery/iv_drip, T.z, null, null, FALSE)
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
	if(!sleeper)
		warn_once("no_sleeper", "found no powered non-virology sleeper on z[z]; falling back to manual/IV care.")
	return home_turf ? TRUE : FALSE

/datum/npc_borg_job/medic/work()
	if(stopped() || !brain.actor)
		return
	// Safety invariant: never hold virology targets or stay inside a forbidden area.
	if(body.forbidden_areas != npc_med_forbidden_areas() && !length(body.forbidden_areas))
		body.forbidden_areas = npc_med_forbidden_areas()
	if(patient && npc_med_is_forbidden_atom(patient))
		release_patient()
		set_state(MED_STATE_TRIAGE)
	// Priority (§5): a critical patient preempts pill synthesis in the same think.
	if(state in list(MED_STATE_PILL_PREP, MED_STATE_PILL_DISPENSE, MED_STATE_PILL_MIX, MED_STATE_PILL_MAKE, MED_STATE_PILL_GATHER, MED_STATE_PILL_DELIVER))
		var/mob/living/carbon/human/crit = npc_med_find_patient(body.z, brain, null)
		if(crit && crit.health <= NPC_MED_CRIT_HEALTH)
			reset_pill_batch()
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
	var/inside_ours = (sleeper && patient.loc == sleeper) || (bodyscanner && patient.loc == bodyscanner)
	if(!isturf(patient.loc) && !inside_ours)
		release_patient()
		return FALSE
	if(!npc_med_human_needs_care(patient))
		if(!inside_ours)
			release_patient()
			return FALSE
	return TRUE

/// Evaluates patient priority and routes to stabilization, manual care, IV transfusion, or sleeper.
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
	if(patient && bodyscanner && patient.loc == bodyscanner)
		set_state(MED_STATE_SCAN)
		return

	var/mob/living/carbon/human/best = npc_med_find_patient(body.z, brain, patient)
	if(!best)
		release_patient()
		if(world.time >= pill_backoff_until)
			var/target_chem = next_pill_target()
			if(target_chem)
				pill_target = target_chem
				set_state(MED_STATE_PILL_PREP)
				return
		set_state(MED_STATE_STANDBY)
		return
	if(!patient || (best != patient && best.health <= NPC_MED_CRIT_HEALTH && patient.health > NPC_MED_CRIT_HEALTH))
		set_patient(best)

	if(!patient_scanned)
		diagnose_patient()
		if(state == MED_STATE_SCAN)
			return

	// Priority order: CRIT -> wound/infection manual care -> IV blood loss -> Sleeper -> Tricord fallback.
	if(patient.health <= NPC_MED_CRIT_HEALTH)
		set_state(MED_STATE_STABILIZE)
		return
	if(needs_manual_care(patient))
		set_state(MED_STATE_MANUAL)
		return
	if(!patient_infected && patient.vessel && patient.vessel.get_reagent_amount(BLOOD) < BLOOD_VOLUME_SAFE)
		if(can_start_iv())
			set_state(MED_STATE_IV)
			return
	if(sleeper && !sleeper.gcDestroyed && !(sleeper.stat & (NOPOWER|BROKEN|FORCEDISABLE)) && (!sleeper.occupant || sleeper.occupant == patient) && (!sleeper_crit_refused || patient.health >= NPC_MED_CRIT_HEALTH) && npc_med_total_damage(patient) >= NPC_MED_SLEEPER_DONE_DAMAGE)
		set_state(MED_STATE_SLEEPER)
		return
	if(npc_med_total_damage(patient) >= NPC_MED_TREAT_DAMAGE && (!patient.reagents || patient.reagents.get_reagent_amount(TRICORDRAZINE) < NPC_MED_HYPO_TRICORD_TARGET))
		set_state(MED_STATE_MANUAL)
		return
	release_patient()
	set_state(MED_STATE_STANDBY)

/// Reads `get_occupant_data` (`adv_med.dm:361`) and logs once if the patient carries a virus.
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

/// Selects `reagent_id` on the cyborg hypospray and injects `target`, or FALSE if empty/unavailable.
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

/// Stabilizes a critical patient: Inaprovaline hypospray first, then bleeding bandages, then Sleeper handoff.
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
		diagnose_patient()

	// Decision (§7.7): Inaprovaline from the hypospray comes before Sleeper or anything else.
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

	// Blood loss check for critical patients without viral load.
	if(!patient_infected && patient.vessel && patient.vessel.get_reagent_amount(BLOOD) < BLOOD_VOLUME_SAFE && can_start_iv())
		set_state(MED_STATE_IV)
		return

	// Sleeper crit handoff (only Inaprovaline unless high-tier `works_in_crit`).
	if(!sleeper_crit_refused && sleeper && !sleeper.gcDestroyed && !(sleeper.stat & (NOPOWER|BROKEN|FORCEDISABLE)) && (!sleeper.occupant || sleeper.occupant == patient))
		set_state(MED_STATE_SLEEPER)
		return

	if(!patient.reagents || patient.reagents.get_reagent_amount(TRICORDRAZINE) < NPC_MED_HYPO_TRICORD_TARGET)
		if(use_hypospray(TRICORDRAZINE, patient))
			pipeline_tries = 0
			return

	set_state(MED_STATE_TRIAGE)

/// Applies trauma kits, burn kits, splints, Spaceacillin, and Tricordrazine directly on `patient`.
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

/// Handles bodyscanner loading, occupant diagnosis, and safe ejection.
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

/// Picks the best available chemical in `sleeper.available_options` respecting overdose cap and crit policy.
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

/// Loads `patient` into the sleeper, injects needed available chems, and ejects when treated or crit-blocked.
/datum/npc_borg_job/medic/proc/st_sleeper()
	if(!validate_patient() || !sleeper || sleeper.gcDestroyed || (sleeper.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		sleeper_waits = 0
		set_state(MED_STATE_TRIAGE)
		return

	if(sleeper.occupant && sleeper.occupant != patient)
		sleeper_waits = 0
		set_state(MED_STATE_TRIAGE)
		return

	if(sleeper.occupant != patient)
		// Move beside patient, take hold, bring beside sleeper, then drag in via async coroutine.
		if(!body.Adjacent(patient))
			if(body.pulling == patient)
				brain.actor.api_release()
			if(!brain.actor.api_walk_beside(patient, NPC_ROUTE_WALK) && walk_has_no_route())
				pipeline_fail("no route to patient for sleeper")
			return
		if(!body.Adjacent(sleeper))
			if(body.pulling != patient && !brain.actor.api_pull(patient))
				pipeline_fail("could not pull patient to sleeper")
				return
			if(!brain.actor.api_walk_beside(sleeper, NPC_ROUTE_WALK) && walk_has_no_route())
				pipeline_fail("no route to sleeper")
			return
		if(!brain.actor.api_drag_into(sleeper, patient))
			pipeline_fail("could not place patient in sleeper")
		sleeper_waits = 0
		return

	if(!npc_in_reach(body, sleeper))
		if(!brain.actor.api_walk_beside(sleeper, NPC_ROUTE_WALK) && walk_has_no_route())
			pipeline_fail("no route back to sleeper")
		return

	var/done_dmg = npc_med_total_damage(patient) < NPC_MED_SLEEPER_DONE_DAMAGE
	var/crit_blocked = (!sleeper.works_in_crit && patient.health < NPC_MED_CRIT_HEALTH)
	if(done_dmg)
		brain.actor.api_ui(sleeper, list("wakeup" = "1", "eject" = "1"))
		sleeper_waits = 0
		release_patient()
		set_state(MED_STATE_TRIAGE)
		return

	var/chem = pick_sleeper_chem()
	if(chem)
		if(brain.actor.api_ui(sleeper, list("chemical" = chem, "amount" = "[NPC_MED_SLEEPER_DOSE]")))
			pipeline_tries = 0
			sleeper_waits = 0
			return

	// Decision (§7.7): when below 0 HP and only non-crit chems remain, eject cleanly (not a failure).
	if(crit_blocked)
		sleeper_crit_refused = TRUE
		brain.actor.api_ui(sleeper, list("eject" = "1"))
		sleeper_waits = 0
		set_state(MED_STATE_TRIAGE)
		return

	if(++sleeper_waits >= NPC_MED_SLEEPER_WAIT_THINKS)
		brain.actor.api_ui(sleeper, list("wakeup" = "1", "eject" = "1"))
		sleeper_waits = 0
		set_state(MED_STATE_TRIAGE)

/// Returns TRUE if IV transfusion has an accessible drip and a compatible virus-free blood pack.
/datum/npc_borg_job/medic/proc/can_start_iv()
	if(!patient || patient_infected)
		return FALSE
	if(!iv_drip || iv_drip.gcDestroyed || npc_med_is_forbidden_atom(iv_drip) || (iv_drip.attached && iv_drip.attached != patient))
		iv_drip = npc_med_find_iv_drip(body.z, get_turf(patient) || home_turf, brain, patient)
	if(!iv_drip)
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
	return (iv_drip && blood_container) ? TRUE : FALSE

/// Loads a compatible virus-free blood container, ensures `IVDRIP_INJECTING`, and transfuses `patient`.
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

	// Step 1: Load a compatible, virus-free blood container if the IV does not already hold one.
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
		// Incompatible or viral beaker in IV: never attach! Report once and move on.
		warn_once("iv_incompatible_[ref(patient)]", "refused incompatible or infected IV container for [patient.name].")
		set_state(MED_STATE_TRIAGE)
		return

	// Step 2: Bring IV drip beside patient (`get_dist <= 1`, `iv_drip.dm:65`).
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

	// Step 3: Attach and monitor in IVDRIP_INJECTING mode.
	if(iv_drip.attached != patient)
		if(!npc_in_reach(body, iv_drip))
			if(!brain.actor.api_walk_beside(iv_drip, NPC_ROUTE_WALK) && walk_has_no_route())
				pipeline_fail("no route to attach IV drip")
			return
		if(!brain.actor.api_iv_attach(iv_drip, patient))
			pipeline_fail("could not attach IV drip")
		return

	// Wait while transfusing until BLOOD_VOLUME_SAFE is reached.
	if(iv_drip.beaker.is_empty())
		if(npc_in_reach(body, iv_drip))
			brain.actor.api_iv_attach(iv_drip, null)
		set_state(MED_STATE_TRIAGE)

/datum/npc_borg_job/medic/proc/st_standby()
	if(world.time >= standby_until)
		var/mob/living/carbon/human/cand = npc_med_find_patient(body.z, brain, null)
		if(cand)
			set_patient(cand)
			set_state(MED_STATE_TRIAGE)
			return
		if(world.time >= pill_backoff_until)
			var/target_chem = next_pill_target()
			if(target_chem)
				pill_target = target_chem
				set_state(MED_STATE_PILL_PREP)
				return
	if(world.time >= next_resolve_time)
		set_state(MED_STATE_RESOLVE)
		return
	if(home_turf && get_dist(body, home_turf) > NPC_RESUME_RADIUS && !npc_med_is_forbidden_area(get_area(home_turf)))
		brain.actor.api_walk_to(home_turf, TRUE, TRUE, NPC_ROUTE_WALK)

/*
	Phase 2: Pill synthesis pipeline (Chem dispenser -> ChemMaster -> Pill Collector -> Table).
*/

/datum/npc_borg_job/medic/proc/reset_pill_batch()
	if(pill_beaker)
		npc_release_box(pill_beaker, brain)
	pill_beaker = null
	pill_target = null
	pill_steps = null
	pill_step_idx = 0
	energy_wait_ticks = 0
	energy_timeouts = 0
	pill_made_turf = null

/datum/npc_borg_job/medic/proc/abort_pill_batch(var/reason)
	warn_once("pill_[pill_target ? pill_target : state]", "pill batch aborted ([reason]).")
	reset_pill_batch()
	pill_backoff_until = world.time + NPC_MED_PILL_BACKOFF_TIME
	set_state(MED_STATE_TRIAGE)

/// Returns the first target medicine below `NPC_MED_PILL_TARGET` whose recipe can be dispensed.
/datum/npc_borg_job/medic/proc/next_pill_target()
	if(!chem_dispenser || chem_dispenser.gcDestroyed || (chem_dispenser.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		return null
	if(!chem_master || chem_master.gcDestroyed || (chem_master.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		return null
	var/obj/item/weapon/storage/bag/chem/bag = brain.actor.module_item(/obj/item/weapon/storage/bag/chem)
	var/turf/anchor = get_turf(pill_table) || get_turf(chem_master) || home_turf
	for(var/chem_id in npc_med_pill_targets())
		if(!npc_med_plan_recipe(chem_id, chem_dispenser.dispensable_reagents, NPC_MED_PILL_BATCH_VOLUME, FALSE))
			continue
		if(npc_med_count_pills(chem_id, body.z, anchor, bag, chem_master) < NPC_MED_PILL_TARGET)
			return chem_id
	return null

/// Acquires an empty usable beaker, plans the recipe, and loads it into `chem_dispenser`.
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

	if(chem_dispenser.container && npc_med_beaker_usable(chem_dispenser.container))
		pill_beaker = chem_dispenser.container
		npc_claim_box(pill_beaker, brain)
	if(!pill_beaker && G.wrapped && npc_med_beaker_usable(G.wrapped))
		pill_beaker = G.wrapped
		npc_claim_box(pill_beaker, brain)
	if(!pill_beaker && chem_master.container && npc_med_beaker_usable(chem_master.container))
		if(!npc_in_reach(body, chem_master))
			if(!walk_to_interact(chem_master) && walk_has_no_route())
				abort_pill_batch("no route to ChemMaster for beaker")
			return
		brain.actor.api_npc_act(chem_master, list("eject" = "1"))
		return
	if(!pill_beaker || pill_beaker.gcDestroyed)
		pill_beaker = npc_med_find_beaker(body.z, get_turf(chem_dispenser) || home_turf, brain)
		if(!pill_beaker)
			abort_pill_batch("no usable beaker found")
			return
		npc_claim_box(pill_beaker, brain)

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
			brain.actor.api_ui(chem_dispenser, list("ejectBeaker" = "1"))
			return
		if(!brain.actor.api_use_gripper(chem_dispenser) || chem_dispenser.container != pill_beaker)
			abort_pill_batch("failed to insert beaker into chem dispenser")
			return

	var/list/plan = npc_med_plan_recipe(pill_target, chem_dispenser.dispensable_reagents, pill_beaker.volume, FALSE)
	if(!plan || !length(plan["steps"]))
		abort_pill_batch("no dispensable recipe for [pill_target]")
		return
	pill_steps = plan["steps"]
	pill_step_idx = 1
	energy_wait_ticks = 0
	energy_timeouts = 0
	set_state(MED_STATE_PILL_DISPENSE)

/// Dispenses one planned reagent step per think, waiting cleanly on dispenser energy.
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
				brain.actor.api_ui(chem_dispenser, list("ejectBeaker" = "1"))
				abort_pill_batch("chem dispenser energy stalled")
		return
	energy_wait_ticks = 0
	energy_timeouts = 0
	if(chem_dispenser.amount != req_amt)
		brain.actor.api_ui(chem_dispenser, list("amount" = "[req_amt]"))
	if(brain.actor.api_ui(chem_dispenser, list("dispense" = step["id"])))
		pill_step_idx++

/// Ejects the reacted beaker, carries it to `chem_master`, clears any foreign buffer chems, and transfers all.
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
		brain.actor.api_ui(chem_dispenser, list("ejectBeaker" = "1"))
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
		if(chem_master.container)
			brain.actor.api_npc_act(chem_master, list("eject" = "1"))
			return
		if(!brain.actor.api_use_gripper(chem_master) || chem_master.container != pill_beaker)
			abort_pill_batch("failed to insert beaker into ChemMaster")
			return

	if(!npc_in_reach(body, chem_master))
		if(!walk_to_interact(chem_master) && walk_has_no_route())
			abort_pill_batch("no route to ChemMaster")
		return

	// Discard any unwanted reagents already sitting in the ChemMaster buffer before transferring.
	if(chem_master.reagents && chem_master.reagents.total_volume > 0)
		var/list/unwanted = list()
		for(var/datum/reagent/RG in chem_master.reagents.reagent_list)
			if(RG.id != pill_target)
				unwanted += RG.id
		if(length(unwanted))
			if(chem_master.mode)
				brain.actor.api_ui(chem_master, list("toggle" = "1"))
			for(var/bad_id in unwanted)
				brain.actor.api_ui(chem_master, list("remove" = bad_id, "percent" = "100"))
			if(!chem_master.mode)
				brain.actor.api_ui(chem_master, list("toggle" = "1"))

	if(pill_beaker.reagents && pill_beaker.reagents.total_volume > 0)
		brain.actor.api_ui(chem_master, list("addall" = "1", "percent" = "100"))

	if(!chem_master.reagents || !chem_master.reagents.has_reagent(pill_target))
		abort_pill_batch("ChemMaster buffer missing [pill_target]")
		return
	set_state(MED_STATE_PILL_MAKE)

/// Runs the gated `createpill_multiple` bridge (`chem_master/npc_act`) with client-less defaults.
/datum/npc_borg_job/medic/proc/st_pill_make()
	if(!chem_master || chem_master.gcDestroyed || (chem_master.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		abort_pill_batch("ChemMaster lost before creating pills")
		return
	if(!npc_in_reach(body, chem_master))
		if(!walk_to_interact(chem_master) && walk_has_no_route())
			abort_pill_batch("no route to ChemMaster")
		return
	if(brain.actor.api_npc_act(chem_master, list("createpill_multiple" = "1")) != NPC_ACT_DONE)
		pipeline_fail("ChemMaster refused createpill_multiple")
		abort_pill_batch(brain.actor.last_error)
		return
	pipeline_tries = 0
	pill_made_turf = get_turf(chem_master)
	set_state(MED_STATE_PILL_GATHER)

/// Ejects the empty beaker and gathers loose pills from the ChemMaster tile with the pill collector.
/datum/npc_borg_job/medic/proc/st_pill_gather()
	if(pill_beaker && chem_master && !chem_master.gcDestroyed && chem_master.container == pill_beaker)
		if(!npc_in_reach(body, chem_master))
			if(!walk_to_interact(chem_master) && walk_has_no_route())
				abort_pill_batch("no route to eject beaker")
			return
		brain.actor.api_npc_act(chem_master, list("eject" = "1"))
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

/// Empties gathered pills onto the designated Medbay table, or leaves them on the ChemMaster tile.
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

/*
	Recharge and retreat routing.
*/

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

/datum/npc_borg_job/medic/route_to_recharge()
	release_patient()
	var/obj/machinery/recharge_station/npc_dock/dock = body ? body.npc_dock : null
	if(dock && !dock.gcDestroyed)
		var/turf/stand = npc_standable_near(get_turf(dock))
		if(stand && !npc_med_is_forbidden_area(get_area(stand)))
			brain.actor.api_walk_to(stand, TRUE, TRUE, NPC_ROUTE_RECHARGE)

/datum/npc_borg_job/medic/on_recharge_blocked()
	if(!body || !body.pulling)
		return FALSE
	release_patient()
	brain.actor.api_release()
	return TRUE

/datum/npc_borg_job/medic/on_recharged()
	set_state(MED_STATE_RESOLVE)
