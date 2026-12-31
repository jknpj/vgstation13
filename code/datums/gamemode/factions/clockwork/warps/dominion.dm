/area
	var/clockwork_claim_initialized = FALSE
	var/clockwork_tracked = FALSE
	var/clockwork_brass_turfs = 0
	var/clockwork_total_turfs = 0
	var/clockwork_brass_fraction = 0
	var/clockwork_brass_announced_fraction = 0
	var/clockwork_claimed = FALSE
	var/list/clockwork_claim_disabled = null

/turf
	var/clockwork_brass_counted = null

var/global/list/clockwork_claimed_areas = list()
var/global/list/clockwork_tracked_areas = list()

#ifndef CLOCKWORK_W6_BODIES
/obj/structure/clockwork/proc/counts_for_claim()
	return FALSE
#endif

/mob/proc/bypasses_clockwork_lockout()
	return FALSE

/mob/living/silicon/bypasses_clockwork_lockout()
	return isclockworkservant(src)

/obj/machinery/proc/clockwork_lockout_exempt(var/mob/user)
	if(!user || !user.bypasses_clockwork_lockout())
		return FALSE
	if(clockwork_ai_control_wire_cut())
		return FALSE
	var/area/A = get_area(src)
	if(!A || !A.clockwork_claimed || !A.clockwork_claim_disabled)
		return FALSE
	return (src in A.clockwork_claim_disabled)

/obj/machinery/proc/clockwork_ai_control_disabled()
	return (stat & NOAICONTROL) ? TRUE : FALSE

/obj/machinery/proc/clockwork_ai_control_locked()
	return (stat & NOAICONTROL) ? TRUE : FALSE

/obj/machinery/proc/clockwork_ai_control_state()
	return (stat & NOAICONTROL) ? TRUE : FALSE

/obj/machinery/proc/clockwork_ai_control_wire_cut()
	return FALSE

/obj/machinery/proc/clockwork_restore_ai_control(var/prior)
	enable_AI_control(FALSE)

/obj/machinery/door/airlock/clockwork_ai_control_disabled()
	return (aiControlDisabled == 1 || aiControlDisabled == 2) ? TRUE : FALSE

/obj/machinery/door/airlock/clockwork_ai_control_locked()
	return aiControlDisabled == 1 ? TRUE : FALSE

/obj/machinery/door/airlock/clockwork_ai_control_state()
	return aiControlDisabled

/obj/machinery/door/airlock/clockwork_ai_control_wire_cut()
	return (wires && wires.IsIndexCut(AIRLOCK_WIRE_AI_CONTROL)) ? TRUE : FALSE

/obj/machinery/door/airlock/clockwork_restore_ai_control(var/prior)
	if(prior == 0)
		enable_AI_control(FALSE)
	else
		aiControlDisabled = prior

/obj/machinery/power/apc/clockwork_ai_control_wire_cut()
	return (wires && wires.IsIndexCut(APC_WIRE_AI_CONTROL)) ? TRUE : FALSE

/area/proc/clockwork_machine_destroyed(datum/thing)
	if(clockwork_claim_disabled)
		clockwork_claim_disabled -= thing

/obj/machinery/area_entered(var/area/A)
	..()
	if(A && A.clockwork_claimed)
		clockwork_claim_lock_machine(A, src)

/proc/clockwork_turf_is_brass(turf/T, atom/exclude = null)
	if(!T)
		return FALSE
	if(T.is_clockwork_brass())
		return TRUE
	for(var/atom/movable/AM in T)
		if(AM == exclude || QDELETED(AM))
			continue
		if(AM.is_clockwork_brass())
			return TRUE
	return FALSE

/proc/clockwork_claim_sync_tracked(area/A)
	if(!A)
		return
	if((A.clockwork_brass_turfs > 0 || A.clockwork_claimed) && !A.clockwork_tracked)
		A.clockwork_tracked = TRUE
		clockwork_tracked_areas += A
	else if(A.clockwork_brass_turfs <= 0 && !A.clockwork_claimed && A.clockwork_tracked)
		A.clockwork_tracked = FALSE
		clockwork_tracked_areas -= A

/proc/clockwork_claim_update_fraction(area/A)
	A.clockwork_brass_fraction = A.clockwork_total_turfs ? (100 * A.clockwork_brass_turfs / A.clockwork_total_turfs) : 0
	clockwork_claim_sync_tracked(A)

/proc/clockwork_claim_init_area(area/A)
	if(!A || A.clockwork_claim_initialized)
		return
	A.clockwork_claim_initialized = TRUE
	A.clockwork_total_turfs = 0
	A.clockwork_brass_turfs = 0
	if(A.area_turfs)
		for(var/turf/T in A.area_turfs)
			if(!T)
				continue
			A.clockwork_total_turfs++
			var/brass = clockwork_turf_is_brass(T)
			T.clockwork_brass_counted = brass
			if(brass)
				A.clockwork_brass_turfs++
	clockwork_claim_update_fraction(A)
	A.clockwork_brass_announced_fraction = A.clockwork_brass_fraction

/proc/clockwork_claim_adjust_turf(area/A, turf/T, new_state)
	if(!A || !T)
		return FALSE
	if(isnull(T.clockwork_brass_counted))
		T.clockwork_brass_counted = FALSE
	if(T.clockwork_brass_counted == new_state)
		return FALSE
	T.clockwork_brass_counted = new_state
	A.clockwork_brass_turfs += new_state ? 1 : -1
	if(A.clockwork_brass_turfs < 0)
		A.clockwork_brass_turfs = 0
	clockwork_claim_update_fraction(A)
	return TRUE

/proc/clockwork_turf_changed(area/A, old_brass, turf/new_turf)
	if(!A || !new_turf || !get_clockwork_faction())
		return
	var/new_state = clockwork_turf_is_brass(new_turf)
	if(!A.clockwork_claim_initialized)
		clockwork_claim_init_area(A)
		var/old_count = A.clockwork_brass_turfs
		if(!old_brass && new_state)
			old_count--
		else if(old_brass && !new_state)
			old_count++
		if(old_count < 0)
			old_count = 0
		A.clockwork_brass_announced_fraction = A.clockwork_total_turfs ? (100 * old_count / A.clockwork_total_turfs) : 0
		new_turf.clockwork_brass_counted = new_state
		clockwork_claim_refresh(A)
		return
	var/old_state = old_brass ? TRUE : FALSE
	new_turf.clockwork_brass_counted = new_state
	if(old_state == new_state)
		return
	A.clockwork_brass_turfs += new_state ? 1 : -1
	if(A.clockwork_brass_turfs < 0)
		A.clockwork_brass_turfs = 0
	clockwork_claim_update_fraction(A)
	clockwork_claim_refresh(A)

/proc/clockwork_area_power_changed(area/A)
	if(!A || !A.clockwork_claim_initialized || !get_clockwork_faction())
		return
	clockwork_claim_refresh(A)

/proc/clockwork_area_claimable(area/A)
	if(!A || isspace(A) || istype(A, /area/asteroid) || istype(A, /area/shuttle))
		return FALSE
	if(!A.area_turfs || !A.area_turfs.len)
		return FALSE
	for(var/turf/T in A.area_turfs)
		if(!T || !clockwork_cv_location_valid(T))
			return FALSE
	return TRUE

/proc/clockwork_area_has_claimer(area/A, atom/exclude = null)
	if(!A || !A.powered(EQUIP))
		return FALSE
	var/obj/machinery/power/apc/APC = A.areaapc
	if(APC && (!APC.operating || !APC.cell || APC.cell.charge <= 0))
		return FALSE
	if(!A.area_turfs)
		return FALSE
	for(var/turf/T in A.area_turfs)
		for(var/obj/structure/clockwork/S in T)
			if(!S || S == exclude || QDELETED(S))
				continue
			if(!S.counts_for_claim())
				continue
			if(S.needs_apc_power && (!APC || !APC.operating || !APC.cell || APC.cell.charge <= 0))
				continue
			return TRUE
	return FALSE

/proc/clockwork_claim_refresh(area/A, atom/exclude = null)
	if(!A)
		return
	if(!A.clockwork_claim_initialized)
		clockwork_claim_init_area(A)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	var/should_claim = FALSE
	if(faction && clockwork_area_claimable(A))
		var/threshold = A.clockwork_claimed ? CLOCK_DOMINION_UNCLAIM_BRASS_PCT : CLOCK_DOMINION_BRASS_PCT
		if(A.clockwork_brass_fraction >= threshold && clockwork_area_has_claimer(A, exclude))
			should_claim = TRUE
	if(should_claim == A.clockwork_claimed)
		return
	if(should_claim)
		clockwork_claim_activate(A, faction)
	else
		clockwork_claim_deactivate(A, faction)

/proc/clockwork_claim_log(area/A, message)
	var/turf/T = A.getAreaCenter(map.zMainStation)
	if(!T && A.area_turfs && A.area_turfs.len)
		T = A.area_turfs[1]
	var/where = T ? "([T.x], [T.y], [T.z]) [formatJumpTo(T)]" : "(unknown location)"
	var/text = "Clockwork Dominion: [A.name] [message] at [where]."
	log_game(text)
	message_admins(text)

/proc/clockwork_claim_lock_machine(area/A, obj/machinery/M)
	if(!A || !A.clockwork_claimed || !M || QDELETED(M) || QDELETED(A))
		return FALSE
	if(get_area(M) != A)
		return FALSE
	if(!A.clockwork_claim_disabled)
		A.clockwork_claim_disabled = list()
	if(M in A.clockwork_claim_disabled)
		return FALSE
	if(M.aicontrolbypass || M.clockwork_ai_control_disabled())
		return FALSE
	var/prior = M.clockwork_ai_control_state()
	M.disable_AI_control(FALSE)
	if(!M.clockwork_ai_control_locked())
		return FALSE
	A.clockwork_claim_disabled[M] = prior
	M.register_event(/event/destroyed, A, "clockwork_machine_destroyed")
	return TRUE

/proc/clockwork_claim_release_machine(area/A, obj/machinery/M)
	if(!A || !A.clockwork_claim_disabled || !M)
		return FALSE
	if(!(M in A.clockwork_claim_disabled))
		return FALSE
	var/prior = A.clockwork_claim_disabled[M]
	A.clockwork_claim_disabled -= M
	if(QDELETED(M))
		return FALSE
	M.unregister_event(/event/destroyed, A, "clockwork_machine_destroyed")
	if(M.aicontrolbypass || M.clockwork_ai_control_wire_cut() || !M.clockwork_ai_control_locked())
		return FALSE
	M.clockwork_restore_ai_control(prior)
	return TRUE

/proc/clockwork_claim_activate(area/A, datum/faction/clockwork/faction)
	A.clockwork_claimed = TRUE
	A.clockwork_claim_disabled = list()
	if(A.area_turfs)
		for(var/turf/T in A.area_turfs)
			for(var/obj/machinery/M in T)
				clockwork_claim_lock_machine(A, M)
	if(!(A in clockwork_claimed_areas))
		clockwork_claimed_areas += A
	clockwork_claim_sync_tracked(A)
	var/locked = A.clockwork_claim_disabled ? A.clockwork_claim_disabled.len : 0
	clockwork_claim_log(A, "claimed; [locked] machine(s) locked from AI control")
	if(faction)
		INVOKE_EVENT(faction, /event/clockwork_area_claimed, "A" = A, "claimed" = TRUE)

/proc/clockwork_claim_deactivate(area/A, datum/faction/clockwork/faction, announce = TRUE)
	A.clockwork_claimed = FALSE
	var/restored = 0
	if(A.clockwork_claim_disabled)
		for(var/obj/machinery/M in A.clockwork_claim_disabled.Copy())
			if(clockwork_claim_release_machine(A, M))
				restored++
		A.clockwork_claim_disabled = null
	clockwork_claimed_areas -= A
	clockwork_claim_sync_tracked(A)
	if(announce)
		clockwork_claim_log(A, "unclaimed; [restored] machine(s) released to AI control")
	if(faction)
		INVOKE_EVENT(faction, /event/clockwork_area_claimed, "A" = A, "claimed" = FALSE)

/proc/clockwork_claim_process()
	if(!get_clockwork_faction())
		return
	for(var/area/A in clockwork_claimed_areas.Copy())
		if(QDELETED(A))
			clockwork_claimed_areas -= A
			continue
		if(A.clockwork_claim_disabled)
			for(var/obj/machinery/M in A.clockwork_claim_disabled.Copy())
				if(QDELETED(M) || get_area(M) != A)
					clockwork_claim_release_machine(A, M)
		if(A.area_turfs)
			for(var/turf/T in A.area_turfs)
				if(!T || T.loc != A)
					continue
				for(var/obj/machinery/M in T)
					clockwork_claim_lock_machine(A, M)

/proc/clockwork_claim_setup(datum/faction/clockwork/faction)
	if(!faction)
		return
	clockwork_claim_shutdown()
	if(!faction.has_event(/event/clockwork_structure_changed, faction, "clockwork_claim_structure_changed"))
		faction.register_event(/event/clockwork_structure_changed, faction, "clockwork_claim_structure_changed")

/proc/clockwork_claim_shutdown(datum/faction/clockwork/faction = null)
	if(faction)
		faction.unregister_event(/event/clockwork_structure_changed, faction, "clockwork_claim_structure_changed")
	for(var/area/A in clockwork_claimed_areas.Copy())
		clockwork_claim_deactivate(A, null, FALSE)
	for(var/area/A in clockwork_tracked_areas.Copy())
		if(A.area_turfs)
			for(var/turf/T in A.area_turfs)
				if(T)
					T.clockwork_brass_counted = null
		A.clockwork_claim_initialized = FALSE
		A.clockwork_tracked = FALSE
		A.clockwork_brass_turfs = 0
		A.clockwork_total_turfs = 0
		A.clockwork_brass_fraction = 0
		A.clockwork_brass_announced_fraction = 0
		A.clockwork_claimed = FALSE
		A.clockwork_claim_disabled = null
	clockwork_claimed_areas.Cut()
	clockwork_tracked_areas.Cut()

/proc/is_clockwork_claimed(area/A)
	return A ? A.clockwork_claimed : FALSE

/datum/faction/clockwork/proc/clockwork_claim_structure_changed(atom/S, built)
	if(!S || QDELETED(S) || istype(S, /turf))
		return
	var/area/A = get_area(S)
	if(!A)
		return
	if(!A.clockwork_claim_initialized)
		clockwork_claim_init_area(A)
	var/turf/T = get_turf(S)
	if(T && T.loc == A)
		var/new_state = clockwork_turf_is_brass(T, built ? null : S)
		clockwork_claim_adjust_turf(A, T, new_state)
	clockwork_claim_refresh(A, built ? null : S)
