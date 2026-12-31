/area
	var/clockwork_brass_fraction = null
	var/clockwork_brass_checked_at = 0
	var/clockwork_claimed = FALSE
	var/list/clockwork_claim_disabled = null

/obj/machinery/proc/clockwork_ai_control_disabled()
	return (stat & NOAICONTROL) ? TRUE : FALSE

/obj/machinery/door/airlock/clockwork_ai_control_disabled()
	return aiControlDisabled ? TRUE : FALSE

/obj/effect/clockwork_claim_watcher
	invisibility = 101
	density = FALSE
	anchored = TRUE

var/global/list/clockwork_claimed_areas = list()
var/global/obj/effect/clockwork_claim_watcher/clockwork_claim_watcher = null

/proc/clockwork_brass_fraction(area/A)
	if(!A)
		return 0
	var/brass = 0
	var/total = 0
	if(A.area_turfs)
		for(var/turf/T in A.area_turfs)
			total++
			if(T.is_clockwork_brass())
				brass++
				continue
			for(var/atom/movable/AM in T)
				if(AM.is_clockwork_brass())
					brass++
					break
	A.clockwork_brass_checked_at = world.time
	A.clockwork_brass_fraction = total ? (100 * brass / total) : 0
	return A.clockwork_brass_fraction

/proc/update_clockwork_claim(area/A)
	if(!A)
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	var/claimed = FALSE
	if(faction && A.clockwork_brass_fraction >= CLOCK_DOMINION_BRASS_PCT && !isspace(A) && !istype(A, /area/asteroid) && !istype(A, /area/shuttle))
		if(A.area_turfs && A.area_turfs.len)
			var/turf/first_turf = A.area_turfs[1]
			if(first_turf && first_turf.z == map.zMainStation)
				var/area_powered = A.powered(EQUIP)
				if(area_powered && A.areaapc && (!A.areaapc.operating || !A.areaapc.cell || A.areaapc.cell.charge <= 0))
					area_powered = FALSE
				if(area_powered)
					for(var/turf/T in A.area_turfs)
						for(var/obj/structure/clockwork/S in T)
							if(!istype(S, /obj/structure/clockwork/obelisk) && !istype(S, /obj/structure/clockwork/mania_motor) && !istype(S, /obj/structure/clockwork/mending_motor))
								continue
							if(S.needs_apc_power)
								var/obj/machinery/power/apc/APC = A.areaapc
								if(!APC || !APC.operating || !APC.cell || APC.cell.charge <= 0)
									continue
							claimed = TRUE
							break
						if(claimed)
							break
	if(claimed == A.clockwork_claimed)
		return claimed
	A.clockwork_claimed = claimed
	if(claimed)
		var/list/disabled = list()
		for(var/turf/T in A.area_turfs)
			for(var/obj/machinery/M in T)
				if(M.aicontrolbypass || M.clockwork_ai_control_disabled())
					continue
				M.disable_AI_control()
				if(M.clockwork_ai_control_disabled())
					disabled += M
		A.clockwork_claim_disabled = disabled
		clockwork_claimed_areas += A
		if(!clockwork_claim_watcher)
			clockwork_claim_watcher = new /obj/effect/clockwork_claim_watcher()
		if(!(clockwork_claim_watcher in processing_objects))
			processing_objects += clockwork_claim_watcher
		log_game("Clockwork Dominion: [A.name] claimed; [disabled.len] machine(s) locked from AI control.")
		message_admins("Clockwork Dominion: [A.name] claimed; [disabled.len] machine(s) locked from AI control.")
	else
		var/restored = 0
		if(A.clockwork_claim_disabled)
			for(var/obj/machinery/M in A.clockwork_claim_disabled)
				if(QDELETED(M))
					continue
				M.enable_AI_control()
				restored++
			A.clockwork_claim_disabled = null
		clockwork_claimed_areas -= A
		if(clockwork_claim_watcher && !clockwork_claimed_areas.len)
			processing_objects -= clockwork_claim_watcher
		log_game("Clockwork Dominion: [A.name] unclaimed; [restored] machine(s) released to AI control.")
		message_admins("Clockwork Dominion: [A.name] unclaimed; [restored] machine(s) released to AI control.")
	if(faction)
		INVOKE_EVENT(faction, /event/clockwork_area_claimed, "A" = A, "claimed" = claimed)
	return claimed

/proc/is_clockwork_claimed(area/A)
	if(!A)
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.ensure_clockwork_claim_listener()
	if(isnull(A.clockwork_brass_fraction) || A.clockwork_brass_checked_at != world.time)
		clockwork_brass_fraction(A)
	return update_clockwork_claim(A)

/datum/faction/clockwork/proc/ensure_clockwork_claim_listener()
	if(!has_event(/event/clockwork_structure_changed, src, nameof(src::clockwork_claim_structure_changed())))
		register_event(/event/clockwork_structure_changed, src, nameof(src::clockwork_claim_structure_changed()))

/datum/faction/clockwork/proc/clockwork_claim_structure_changed(atom/S, built)
	var/area/A = get_area(S)
	if(!A)
		return
	clockwork_brass_fraction(A)
	update_clockwork_claim(A)

/obj/effect/clockwork_claim_watcher/Destroy()
	processing_objects -= src
	if(clockwork_claim_watcher == src)
		clockwork_claim_watcher = null
	return ..()

/obj/effect/clockwork_claim_watcher/process()
	if(!clockwork_claimed_areas.len)
		processing_objects -= src
		return
	for(var/area/A in clockwork_claimed_areas.Copy())
		if(QDELETED(A))
			clockwork_claimed_areas -= A
			continue
		is_clockwork_claimed(A)
	if(!clockwork_claimed_areas.len)
		processing_objects -= src
