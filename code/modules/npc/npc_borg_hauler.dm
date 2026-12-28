/datum/npc_borg_job/hauler
	job_id = "hauler"
	job_name = "Material Hauler"
	job_desc = "Collects smelted material sheets from the mining outpost and configures MULEbots to deliver them according to the console's delivery rules."
	required_module_name = SUPPLY_MODULE

	var/obj/docking_port/destination/station_port = null
	var/obj/docking_port/destination/outpost_port = null
	var/station_z = 0
	var/outpost_z = 0
	var/turf/outpost_turf = null
	var/turf/station_dock_turf = null
	var/turf/outpost_dock_turf = null
	var/turf/delivery_turf = null
	var/turf/medical_delivery_turf = null

	var/obj/machinery/mineral/unloading_machine/endpoint = null
	var/obj/machinery/mineral/processing_unit/line_smelter = null
	var/obj/machinery/mineral/stacking_machine/stacker = null
	var/obj/machinery/computer/stacking_unit/stacker_console = null
	var/turf/output_turf = null
	var/obj/machinery/conveyor_switch/line_switch_cache = null

	var/obj/structure/closet/crate/crate = null
	var/obj/machinery/bot/mulebot/target_mule = null
	var/obj/machinery/navbeacon/target_mule_beacon = null
	var/target_mule_dest = null
	var/target_mule_rule_id = 0
	var/target_mule_advances_rotation = FALSE
	var/mule_dest_index = 1
	var/mule_verify_thinks = 0
	var/batch_group_index = 1

	var/list/consoles = null
	var/turf/shuttle_board_turf = null
	var/shuttle_board_z = 0
	var/shuttle_failures = 0
	var/shuttle_backoff_until = 0

	var/state = HAULER_STATE_RESOLVE
	var/resolved = FALSE
	var/next_resolve_time = 0
	var/last_collected_at = 0
	var/stacker_release_retry_at = 0
	var/crate_scan_retry_at = 0
	var/pull_failures = 0
	var/list/warned = list()
	var/recharge_unblocks = 0
	var/pack_stalls = 0

	var/return_route_len = 0
	var/return_route_time = 0
	var/obj/machinery/recharge_station/npc_dock/return_route_dock = null

	var/deliveries = 0
	var/mule_deliveries = 0

/datum/npc_borg_job/hauler/Destroy()
	npc_release_box(crate, brain)
	npc_release_box(target_mule, brain)
	station_port = null
	outpost_port = null
	outpost_turf = null
	station_dock_turf = null
	outpost_dock_turf = null
	delivery_turf = null
	medical_delivery_turf = null
	endpoint = null
	line_smelter = null
	stacker = null
	stacker_console = null
	output_turf = null
	line_switch_cache = null
	crate = null
	target_mule = null
	target_mule_beacon = null
	consoles = null
	shuttle_board_turf = null
	warned = null
	return_route_dock = null
	return ..()

/datum/npc_borg_job/hauler/trace_job()
	return "hauler"

/datum/npc_borg_job/hauler/trace_phase()
	return state

/datum/npc_borg_job/hauler/station_job_type()
	return /datum/job/cargo_tech

/datum/npc_borg_job/hauler/proc/set_state(var/new_state)
	state = new_state
	pack_stalls = 0
	if(new_state == HAULER_STATE_COLLECT)
		last_collected_at = world.time
	if(new_state != HAULER_STATE_DELIVER && new_state != HAULER_STATE_MULE_VERIFY)
		release_target_mule()

/datum/npc_borg_job/hauler/proc/release_target_mule()
	if(target_mule)
		npc_release_box(target_mule, brain)
	target_mule = null
	target_mule_beacon = null
	target_mule_dest = null
	target_mule_rule_id = 0
	target_mule_advances_rotation = FALSE
	mule_verify_thinks = 0

/datum/npc_borg_job/hauler/proc/warn_once(var/key, var/message)
	if(warned[key])
		return
	warned[key] = TRUE
	message_admins("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] [message]")

/datum/npc_borg_job/hauler/work()
	if(stopped() || !brain.actor)
		return
	switch(state)
		if(HAULER_STATE_RESOLVE)
			st_resolve()
		if(HAULER_STATE_GEAR)
			st_gear()
		if(HAULER_STATE_TO_OUTPOST)
			st_to_outpost()
		if(HAULER_STATE_COLLECT)
			st_collect()
		if(HAULER_STATE_PACK)
			st_pack()
		if(HAULER_STATE_TO_STATION)
			st_to_station()
		if(HAULER_STATE_DELIVER)
			st_deliver()
		if(HAULER_STATE_MULE_VERIFY)
			st_mule_verify()
		if(HAULER_STATE_STANDBY)
			st_standby()

/datum/npc_borg_job/hauler/proc/find_ports()
	var/datum/shuttle/mining/S = mining_shuttle
	if(!S)
		return FALSE
	station_port = null
	outpost_port = null
	for(var/obj/docking_port/destination/D in S.docking_ports)
		if(findtext(D.areaname, "outpost"))
			outpost_port = D
		else
			station_port = D
	if(station_port)
		station_z = station_port.z
	if(outpost_port)
		outpost_z = outpost_port.z
	return station_port && outpost_port

/datum/npc_borg_job/hauler/proc/resolve()
	if(resolved && stacker && !stacker.gcDestroyed && output_turf && station_port && outpost_port && outpost_turf && station_dock_turf && delivery_turf)
		return TRUE
	if(resolved && world.time < next_resolve_time)
		return FALSE
	resolved = TRUE
	next_resolve_time = world.time + NPC_ENDPOINT_RETRY
	if(!find_ports())
		return FALSE
	if(outpost_z)
		outpost_turf = npc_find_walkable_turf_in_areas(npc_outpost_areas(), outpost_z)
		endpoint = npc_find_processing_endpoint(outpost_z, outpost_turf, brain)
		line_smelter = endpoint ? npc_find_line_smelter(endpoint) : null
		stacker = npc_find_line_stacker(line_smelter, outpost_turf, outpost_z)
		stacker_console = npc_find_stacker_console(stacker)
		output_turf = npc_stacker_output_turf(stacker)
		line_switch_cache = npc_find_stacker_switch(stacker)
	if(outpost_port)
		outpost_dock_turf = npc_turf_near_port(outpost_port)
	if(station_port)
		station_dock_turf = npc_turf_near_port(station_port)
		delivery_turf = npc_find_station_delivery_turf(station_z, station_dock_turf) || station_dock_turf
		medical_delivery_turf = npc_med_find_home_turf(station_z)
	return station_port && outpost_port && outpost_turf && stacker && !stacker.gcDestroyed && output_turf && station_dock_turf && delivery_turf

/datum/npc_borg_job/hauler/deploy_check(var/turf/T)
	if(!T)
		return "no spawn turf"
	var/datum/shuttle/mining/S = mining_shuttle
	if(!S)
		return "no mining shuttle on this map"
	if(!find_ports())
		return "no station-side mining docking port on this map"
	if(T.z != station_z)
		return "unit must deploy on the station z-level ([station_z]); this turf is z[T.z]"
	var/turf/outpost_floor = npc_find_walkable_turf_in_areas(npc_outpost_areas(), outpost_z)
	if(!outpost_floor)
		return "no walkable outpost floor on this map"
	var/obj/machinery/mineral/unloading_machine/line = npc_find_processing_endpoint(outpost_z, outpost_floor)
	var/obj/machinery/mineral/processing_unit/smelter = line ? npc_find_line_smelter(line) : null
	var/obj/machinery/mineral/stacking_machine/S_out = npc_find_line_stacker(smelter, outpost_floor, outpost_z)
	if(!S_out)
		return "no material stacking machine on the outpost z-level"
	if(!npc_stacker_output_turf(S_out))
		return "the stacking machine output is blocked"
	if(!npc_turf_near_port(station_port))
		return "no walkable turf beside the station mining dock"
	return null

/datum/npc_borg_job/hauler/proc/snatcher()
	var/obj/item/weapon/storage/bag/sheetsnatcher/B = brain.actor.module_item(/obj/item/weapon/storage/bag/sheetsnatcher)
	return B

/datum/npc_borg_job/hauler/proc/ensure_gear()
	var/obj/item/weapon/storage/bag/sheetsnatcher/B = snatcher()
	if(!B || !body || !HAS_MODULE_QUIRK(body, MODULE_CAN_CLOSE_CLOSETS))
		brain.actor.fail("the module lacks a Sheet Snatcher or closet manipulation")
		return FALSE
	return brain.actor.hold_module(B)

/datum/npc_borg_job/hauler/proc/snatcher_sheet_count(var/mat_group = null)
	var/obj/item/weapon/storage/bag/sheetsnatcher/B = snatcher()
	if(!B)
		return 0
	var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
	var/total = 0
	for(var/obj/item/stack/sheet/S in B.contents)
		if(!mat_group || (D ? D.hauler_material_group(S.type) : NPC_HAULER_MAT_OTHER) == mat_group)
			total += S.amount
	return total

/datum/npc_borg_job/hauler/proc/snatcher_is_full()
	var/obj/item/weapon/storage/bag/sheetsnatcher/B = snatcher()
	if(!B)
		return TRUE
	if(length(B.contents) >= B.storage_slots)
		return TRUE
	return B.get_sum_w_class() + W_CLASS_MEDIUM > B.max_combined_w_class

/datum/npc_borg_job/hauler/proc/crate_sheet_count(var/mat_group = null)
	if(!crate || crate.gcDestroyed)
		return 0
	var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
	var/total = 0
	if(crate.opened)
		var/turf/CT = get_turf(crate)
		if(CT)
			for(var/obj/item/stack/sheet/S in CT)
				if(!mat_group || (D ? D.hauler_material_group(S.type) : NPC_HAULER_MAT_OTHER) == mat_group)
					total += S.amount
		return total
	for(var/obj/item/stack/sheet/S in crate.contents)
		if(!mat_group || (D ? D.hauler_material_group(S.type) : NPC_HAULER_MAT_OTHER) == mat_group)
			total += S.amount
	return total

/datum/npc_borg_job/hauler/proc/crate_has_room()
	return crate && !crate.gcDestroyed && length(crate.contents) < crate.storage_capacity

/datum/npc_borg_job/hauler/proc/total_carried_sheets(var/mat_group = null)
	return crate_sheet_count(mat_group) + snatcher_sheet_count(mat_group)

/datum/npc_borg_job/hauler/proc/carried_material_group()
	var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
	if(crate && !crate.gcDestroyed)
		if(crate.opened)
			var/turf/CT = get_turf(crate)
			if(CT)
				for(var/obj/item/stack/sheet/S in CT)
					return D ? D.hauler_material_group(S.type) : NPC_HAULER_MAT_OTHER
		else
			for(var/obj/item/stack/sheet/S in crate.contents)
				return D ? D.hauler_material_group(S.type) : NPC_HAULER_MAT_OTHER
	var/obj/item/weapon/storage/bag/sheetsnatcher/B = snatcher()
	if(B)
		for(var/obj/item/stack/sheet/S in B.contents)
			return D ? D.hauler_material_group(S.type) : NPC_HAULER_MAT_OTHER
	return null

/datum/npc_borg_job/hauler/proc/has_full_load()
	if(crate && !crate.gcDestroyed)
		return !crate_has_room() && (!snatcher_sheet_count() || snatcher_is_full())
	return snatcher_is_full()

/datum/npc_borg_job/hauler/proc/validate_crate()
	if(!crate)
		return FALSE
	if(!npc_crate_usable(crate))
		npc_release_box(crate, brain)
		crate = null
		pull_failures = 0
		return FALSE
	return TRUE

/datum/npc_borg_job/hauler/proc/release_crate_claim()
	if(body && crate && body.pulling == crate)
		brain.actor.api_release()
	if(crate)
		npc_release_box(crate, brain)
	crate = null
	pull_failures = 0
	pack_stalls = 0

/datum/npc_borg_job/hauler/proc/walk_has_no_route()
	return brain.actor.last_walk_result == NPC_WALK_FAILED && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE

/datum/npc_borg_job/hauler/proc/abandon_crate_and_collect()
	give_up_crate()
	set_state(HAULER_STATE_COLLECT)

/// If towing `crate` sealed our own exit, drags it aside or opens and steps through it in a 1-wide dead end.
/datum/npc_borg_job/hauler/proc/try_untrap_crate()
	if(!body || !crate || crate.gcDestroyed || body.pulling != crate)
		return FALSE
	var/turf/here = get_turf(body)
	var/turf/ct = get_turf(crate)
	if(!here || !ct)
		return FALSE
	var/turf/escape_goal = (here.z == outpost_z) ? (outpost_dock_turf || outpost_turf) : (delivery_turf || station_dock_turf)
	var/sealed = (npc_free_sides(here) == 0 || (escape_goal && npc_lane_reaches(body, here, escape_goal, ct) == NPC_LANE_BLOCKED)) ? TRUE : FALSE
	if(!sealed && npc_free_sides(here) >= NPC_MIN_FREE_EXITS)
		return FALSE
	var/turf/diag_swap = null
	var/turf/card_swap = null
	for(var/dir in alldirs)
		var/turf/N = get_step(here, dir)
		if(!N || N == here || N == ct || !npc_turf_free(N))
			continue
		if(get_dist(ct, N) <= 1 && body.Adjacent(N))
			if(!(dir in cardinal))
				diag_swap = N
				break
			else if(!card_swap)
				card_swap = N
	var/turf/swap = diag_swap || card_swap
	if(swap && brain.actor.api_drag(crate, swap))
		if(escape_goal)
			brain.actor.forget_abandoned(escape_goal)
		brain.actor.forget_plans()
		return TRUE
	// In a 1-wide dead end there is no side tile to drag the crate onto, so open it, step through, and re-close from the open side.
	if(sealed && !crate.opened && !npc_turf_moves_objects(ct) && body.Adjacent(ct) && npc_open_exits(ct, here) > 0)
		brain.actor.api_release()
		brain.actor.api_click_empty(crate)
		if(crate.opened)
			if(npc_can_step(body, here, ct, body))
				brain.actor.api_step(ct)
			if(escape_goal)
				brain.actor.forget_abandoned(escape_goal)
			brain.actor.forget_plans()
			set_state(HAULER_STATE_PACK)
			return TRUE
	return FALSE

/datum/npc_borg_job/hauler/proc/give_up_crate()
	if(!crate)
		return
	var/turf/stand = npc_nearest_standable(get_turf(crate), body)
	if(stand)
		brain.memory.note_unreachable(stand)
	brain.memory.note_unreachable(crate)
	release_crate_claim()

/datum/npc_borg_job/hauler/proc/st_resolve()
	set_state(resolve() ? HAULER_STATE_GEAR : HAULER_STATE_STANDBY)

/datum/npc_borg_job/hauler/proc/st_gear()
	if(!ensure_gear())
		if(brain.actor.last_error_code != NPC_FAIL_NO_TOOL)
			brain.halt("missing supply hauler capabilities")
		return
	if(!resolved && !resolve())
		set_state(HAULER_STATE_STANDBY)
		return
	validate_crate()
	if(total_carried_sheets() > 0)
		if(crate && !crate.opened && snatcher_sheet_count() > 0 && crate_has_room() && body.z == outpost_z)
			set_state(HAULER_STATE_PACK)
		else if(body.z == station_z && !crew_on_shuttle())
			set_state(HAULER_STATE_DELIVER)
		else
			set_state(HAULER_STATE_TO_STATION)
		return
	if(body.z == outpost_z && !crew_on_shuttle())
		set_state(HAULER_STATE_COLLECT)
	else
		set_state(HAULER_STATE_TO_OUTPOST)

/datum/npc_borg_job/hauler/proc/st_to_outpost()
	validate_crate()
	var/obj/structure/closet/crate/cargo = (crate && !crate.opened && crate.z == body.z) ? crate : null
	if(crate && crate.opened)
		set_state(HAULER_STATE_PACK)
		return
	if(!ride(TRUE, cargo))
		return
	if((!stacker || stacker.gcDestroyed || !output_turf) && !resolve())
		set_state(HAULER_STATE_STANDBY)
		return
	set_state(HAULER_STATE_COLLECT)

/datum/npc_borg_job/hauler/proc/st_collect()
	if((!stacker || stacker.gcDestroyed || !output_turf) && !resolve())
		set_state(HAULER_STATE_STANDBY)
		return
	if(body.z != outpost_z)
		set_state(HAULER_STATE_TO_OUTPOST)
		return
	if(!ensure_gear())
		return

	validate_crate()
	var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
	var/want_group = carried_material_group()
	if(!want_group)
		var/list/available = list()
		var/list/belt_turfs = npc_stacker_output_turfs(stacker)
		for(var/turf/BT in belt_turfs)
			for(var/obj/item/stack/sheet/S in BT)
				var/g = D ? D.hauler_material_group(S.type) : NPC_HAULER_MAT_OTHER
				if(!(g in available))
					available.Add(g)
		if(output_turf)
			for(var/obj/item/stack/sheet/S in range(NPC_HAULER_SHEET_RADIUS, output_turf))
				var/g = D ? D.hauler_material_group(S.type) : NPC_HAULER_MAT_OTHER
				if(!(g in available))
					available.Add(g)
		if(stacker && !stacker.gcDestroyed && length(stacker.stacks))
			for(var/typepath in stacker.stacks)
				var/obj/item/stack/ST_buf = stacker.stacks[typepath]
				if(!ST_buf || ST_buf.amount <= 0)
					continue
				var/g = D ? D.hauler_material_group(ST_buf.type) : NPC_HAULER_MAT_OTHER
				if(!(g in available))
					available.Add(g)
		if(length(available))
			want_group = available[((max(batch_group_index, 1) - 1) % length(available)) + 1]
		else
			want_group = NPC_HAULER_MAT_OTHER
	if(!crate && world.time >= crate_scan_retry_at)
		var/turf/crate_anchor = output_turf || outpost_turf
		var/empty_only = (total_carried_sheets() == 0 && want_group != NPC_HAULER_MAT_OTHER)
		crate = npc_find_crate_near(crate_anchor, outpost_z, NPC_HAULER_CRATE_RADIUS, brain, FALSE, empty_only)
		if(crate)
			npc_claim_box(crate, brain)
		else
			crate_scan_retry_at = world.time + NPC_HAULER_CRATE_RESCAN
	if(crate && crate.opened)
		set_state(HAULER_STATE_PACK)
		return
	if(crate && snatcher_sheet_count() > 0 && crate_has_room() && snatcher_is_full())
		set_state(HAULER_STATE_PACK)
		return

	var/datum/npc_hauler_rule/cap_rule = D ? D.hauler_next_finite_rule(want_group) : null
	var/batch_cap = cap_rule ? D.hauler_rule_remaining(cap_rule) : 0
	var/cap_met = (batch_cap > 0 && total_carried_sheets(want_group) >= batch_cap) ? TRUE : FALSE
	var/obj/item/stack/sheet/target_sheet = cap_met ? null : find_loose_sheet(want_group)
	if(target_sheet)
		var/turf/ST = get_turf(target_sheet)
		if(npc_turf_moves_objects(ST))
			ensure_stacker_belt_on()
		var/turf/stand = npc_nearest_standable(ST, body)
		if(stand)
			if(!npc_in_reach(body, ST))
				// If towing a crate prevents stepping into a tight corner, leave it on safe ground first.
				if(!brain.actor.api_walk_beside(ST, NPC_ROUTE_WALK) && walk_has_no_route())
					if(body.pulling == crate && !npc_turf_moves_objects(get_turf(crate)))
						if(!try_untrap_crate())
							brain.actor.api_release()
					else
						brain.memory.note_unreachable(target_sheet)
				return
			var/obj/item/weapon/storage/bag/sheetsnatcher/B = snatcher()
			var/mixed_tile = FALSE
			for(var/obj/item/stack/sheet/other in ST)
				var/other_group = D ? D.hauler_material_group(other.type) : NPC_HAULER_MAT_OTHER
				if(other_group != want_group)
					mixed_tile = TRUE
					break
			var/single_pickup = mixed_tile || (batch_cap > 0)
			var/desired_mode = single_pickup ? FALSE : TRUE
			if(B && (!!B.collection_mode != desired_mode))
				var/mob/old_usr = usr
				usr = body
				B.toggle_gathering_mode()
				usr = old_usr
			var/before = snatcher_sheet_count()
			brain.actor.api_use_with(B, single_pickup ? target_sheet : ST)
			if(snatcher_sheet_count() > before)
				last_collected_at = world.time
				return
		else if(npc_turf_moves_objects(ST))
			ensure_stacker_belt_on()
			return

	if(!target_sheet && !cap_met && !snatcher_is_full() && stacker && length(stacker.stacks) && stacker_console && !(stacker_console.stat & (NOPOWER|BROKEN|FORCEDISABLE)) && world.time >= stacker_release_retry_at)
		var/release_type = next_releasable_stack_type(want_group)
		if(release_type)
			if(!ensure_stacker_belt_on())
				return
			if(!npc_in_reach(body, stacker_console))
				brain.actor.api_walk_beside(stacker_console, NPC_ROUTE_LINE)
				if(!brain.actor.walking && walk_has_no_route() && body.pulling == crate && !npc_turf_moves_objects(get_turf(crate)))
					if(!try_untrap_crate())
						brain.actor.api_release()
				return
			brain.actor.api_release_stacker(stacker_console, release_type)
			stacker_release_retry_at = world.time + NPC_STACKER_RELEASE_COOLDOWN
			return

	if(crate && snatcher_sheet_count() > 0 && crate_has_room())
		set_state(HAULER_STATE_PACK)
		return

	var/carried = total_carried_sheets()
	if(carried > 0)
		if(has_full_load() || cap_met || (!target_sheet && carried >= NPC_HAULER_DISPATCH_SHEETS) || (!target_sheet && world.time >= last_collected_at + NPC_HAULER_BATCH_WAIT_DS))
			set_state(HAULER_STATE_TO_STATION)
			return

	// Stand aside from conveyor belts or choke points while waiting for new sheets.
	var/turf/here = get_turf(body)
	if(here && (npc_turf_moves_objects(here) || is_choke(here)) && outpost_turf && get_turf(body) != outpost_turf)
		brain.actor.api_walk_to(outpost_turf, TRUE, TRUE, NPC_ROUTE_WALK)

/datum/npc_borg_job/hauler/proc/st_pack()
	if(!validate_crate())
		set_state(HAULER_STATE_COLLECT)
		return
	if(!ensure_gear())
		return
	var/turf/CT = get_turf(crate)
	if(!CT)
		set_state(HAULER_STATE_COLLECT)
		return
	if(npc_turf_moves_objects(CT))
		var/turf/safe_spot = npc_nearest_open_ground(body, CT, null) || outpost_turf
		if(safe_spot && body.pulling != crate)
			if(!npc_in_reach(body, crate))
				if(!brain.actor.api_walk_beside(crate, NPC_ROUTE_WORK) && walk_has_no_route())
					abandon_crate_and_collect()
				return
			if(!brain.actor.api_pull(crate) && ++pull_failures >= NPC_PULL_FAIL_LIMIT)
				abandon_crate_and_collect()
				return
		if(safe_spot && !npc_in_reach(body, safe_spot))
			if(!brain.actor.api_walk_to(safe_spot, TRUE, TRUE, NPC_ROUTE_WORK) && walk_has_no_route())
				abandon_crate_and_collect()
			return
		brain.actor.api_release()

	if(snatcher_sheet_count() > 0 && crate_has_room())
		if(!crate.opened)
			if(body.pulling == crate)
				brain.actor.api_release()
			if(!npc_in_reach(body, crate))
				if(!brain.actor.api_walk_beside(crate, NPC_ROUTE_WORK) && walk_has_no_route())
					abandon_crate_and_collect()
				return
			brain.actor.api_click_empty(crate)
			if(!crate.opened)
				warn_once("crate_no_open", "could not open crate at ([CT.x],[CT.y]); giving it up.")
				abandon_crate_and_collect()
				return
			// Opening and stepping onto the tile are separate thinks.
			pack_stalls = 0
			return
		if(get_turf(body) != CT)
			if(get_dist(body, CT) == 1 && npc_can_step(body, get_turf(body), CT, body))
				if(brain.actor.api_step(CT))
					pack_stalls = 0
					return
			else if(brain.actor.api_walk_to(CT, FALSE, TRUE, NPC_ROUTE_WORK) || (!walk_has_no_route() && pack_stalls < NPC_HAULER_PACK_STALL_LIMIT))
				pack_stalls++
				return
			if(walk_has_no_route() || ++pack_stalls >= NPC_HAULER_PACK_STALL_LIMIT)
				warn_once("crate_no_enter", "could not step onto the open crate at ([CT.x],[CT.y]); giving it up.")
				if(crate.opened && npc_in_reach(body, crate))
					brain.actor.api_click_empty(crate)
				abandon_crate_and_collect()
			return
		var/before = snatcher_sheet_count()
		brain.actor.api_use_in_hand(snatcher())
		if(snatcher_sheet_count() < before)
			last_collected_at = world.time
			pack_stalls = 0

	if(crate.opened)
		if(get_turf(body) == CT)
			var/turf/side = find_step_aside_turf(CT)
			if(side)
				brain.actor.api_step(side)
			if(get_turf(body) == CT)
				if(++pack_stalls >= NPC_HAULER_PACK_STALL_LIMIT)
					warn_once("crate_no_exit", "could not step off the open crate at ([CT.x],[CT.y]); giving it up.")
					abandon_crate_and_collect()
				return
		if(!npc_in_reach(body, crate))
			if(!brain.actor.api_walk_beside(crate, NPC_ROUTE_WORK) && walk_has_no_route())
				abandon_crate_and_collect()
			return
		if(body.pulling == crate)
			brain.actor.api_release()
		brain.actor.api_click_empty(crate)
		if(crate.opened)
			warn_once("crate_no_close", "could not close crate at ([CT.x],[CT.y]); giving it up.")
			abandon_crate_and_collect()
			return

	pack_stalls = 0
	set_state((body.z == station_z && total_carried_sheets() > 0) ? HAULER_STATE_DELIVER : HAULER_STATE_COLLECT)

/datum/npc_borg_job/hauler/proc/st_to_station()
	if((body.z != station_z || crew_on_shuttle()) && (!station_port || !outpost_port) && !resolve())
		set_state(HAULER_STATE_STANDBY)
		return
	validate_crate()
	if(crate && crate.opened)
		set_state(HAULER_STATE_PACK)
		return
	var/obj/structure/closet/crate/cargo = (crate && !crate.gcDestroyed && crate.z == body.z) ? crate : null
	if(!ride(FALSE, cargo))
		return
	set_state(HAULER_STATE_DELIVER)

/datum/npc_borg_job/hauler/proc/st_deliver()
	if((!delivery_turf && !station_dock_turf) && !resolve())
		set_state(HAULER_STATE_STANDBY)
		return
	if(body.z != station_z)
		set_state(HAULER_STATE_TO_STATION)
		return
	if(!ensure_gear())
		return
	validate_crate()

	if(crate && !crate.opened && crate_sheet_count() > 0)
		if(try_mulebot_delivery())
			return

	deliver_direct()

/datum/npc_borg_job/hauler/proc/try_mulebot_delivery()
	if(target_mule && (target_mule.gcDestroyed || target_mule.z != station_z || target_mule.open || !target_mule.has_power() || (target_mule.is_locking(/datum/locking_category/mulebot) && target_mule.return_load() != crate)))
		release_target_mule()

	if(!target_mule)
		var/obj/machinery/bot/mulebot/M = npc_find_available_mulebot(delivery_turf || get_turf(body), station_z, brain)
		if(!M)
			return FALSE
		var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
		var/crate_group = carried_material_group() || NPC_HAULER_MAT_OTHER
		var/datum/npc_hauler_rule/finite_rule = D ? D.hauler_next_finite_rule(crate_group) : null
		var/list/picked_out = list()
		var/obj/machinery/navbeacon/dest_B = null
		if(finite_rule && finite_rule.location == NPC_HAULER_LOC_MEDICAL)
			dest_B = npc_pick_mulebot_beacon(M, mule_dest_index, brain.memory, crate_group, finite_rule, picked_out)
			if(!dest_B && medical_delivery_turf && !medical_delivery_turf.gcDestroyed && !brain.memory.is_blacklisted(medical_delivery_turf))
				return FALSE
		if(!dest_B)
			dest_B = npc_pick_mulebot_beacon(M, mule_dest_index, brain.memory, crate_group, null, picked_out)
		if(!dest_B)
			return FALSE
		var/datum/npc_hauler_rule/chosen_rule = picked_out["rule"]
		npc_claim_box(M, brain)
		target_mule = M
		target_mule_beacon = dest_B
		target_mule_dest = dest_B.location
		target_mule_rule_id = chosen_rule ? chosen_rule.id : 0
		target_mule_advances_rotation = (!chosen_rule || chosen_rule.limit == NPC_HAULER_LIMIT_UNLIMITED) ? TRUE : FALSE

	if(body.pulling != crate)
		if(!npc_in_reach(body, crate))
			if(!brain.actor.api_walk_beside(crate, NPC_ROUTE_HAUL) && brain.actor.last_walk_result == NPC_WALK_FAILED && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
				give_up_crate()
				release_target_mule()
			return TRUE
		if(!brain.actor.api_pull(crate))
			if(++pull_failures >= NPC_PULL_FAIL_LIMIT)
				give_up_crate()
				release_target_mule()
			return TRUE
		pull_failures = 0

	if(get_dist(body, target_mule) > 1)
		if(!brain.actor.api_walk_beside(target_mule, NPC_ROUTE_HAUL) && walk_has_no_route())
			if(try_untrap_crate())
				return TRUE
			brain.memory.note_unreachable(target_mule)
			release_target_mule()
			return FALSE
		return TRUE

	if(!target_mule.on)
		if(brain.actor.api_dispatch_mulebot(target_mule, NPC_MULE_ACT_POWER) != NPC_ACT_DONE)
			brain.memory.note_unreachable(target_mule)
			release_target_mule()
			return FALSE

	// The crate must be adjacent to the MULEbot to be loaded.
	if(get_dist(target_mule, crate) > 1)
		var/turf/swap = find_shared_adjacent_turf(target_mule, crate)
		if(swap && brain.actor.api_drag(crate, swap))
			return TRUE
		var/turf/step_aside = find_mule_step_turf(target_mule)
		if(step_aside && brain.actor.api_step(step_aside))
			return TRUE
		brain.memory.note_unreachable(target_mule)
		release_target_mule()
		return FALSE

	if(!brain.actor.api_load_mulebot(target_mule, crate))
		brain.memory.note_unreachable(target_mule)
		release_target_mule()
		return FALSE

	if(brain.actor.api_dispatch_mulebot(target_mule, NPC_MULE_ACT_DISPATCH, target_mule_dest) != NPC_ACT_DONE)
		if(target_mule.return_load() == crate)
			brain.actor.api_dispatch_mulebot(target_mule, NPC_MULE_ACT_UNLOAD)
		if(target_mule_beacon)
			brain.memory.note_unreachable(target_mule_beacon)
		else
			brain.memory.note_unreachable(target_mule)
		release_target_mule()
		return FALSE

	mule_verify_thinks = 0
	set_state(HAULER_STATE_MULE_VERIFY)
	return TRUE

/datum/npc_borg_job/hauler/proc/st_mule_verify()
	if(!target_mule || target_mule.gcDestroyed)
		complete_mule_delivery()
		return
	var/loaded_here = (target_mule.return_load() == crate)
	if(!loaded_here || target_mule.mode == MODE_MOVING || target_mule.mode == MODE_RETURNING || get_dist(body, target_mule) > NPC_MULE_MIN_DIST)
		complete_mule_delivery()
		return
	if(target_mule.mode == MODE_NOROUTE || ++mule_verify_thinks >= NPC_MULE_VERIFY_THINKS)
		if(target_mule_beacon)
			brain.memory.note_unreachable(target_mule_beacon)
		else
			brain.memory.note_unreachable(target_mule)
		if(loaded_here)
			if(!npc_in_reach(body, target_mule))
				brain.actor.api_walk_beside(target_mule, NPC_ROUTE_HAUL)
				return
			brain.actor.api_dispatch_mulebot(target_mule, NPC_MULE_ACT_UNLOAD)
		release_target_mule()
		set_state(HAULER_STATE_DELIVER)

/datum/npc_borg_job/hauler/proc/complete_mule_delivery()
	var/moved_sheets = crate_sheet_count()
	var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
	if(target_mule_rule_id && D)
		D.record_hauler_rule_delivery(target_mule_rule_id, moved_sheets)
	deliveries++
	mule_deliveries++
	if(target_mule_advances_rotation)
		mule_dest_index++
	batch_group_index++
	log_game("[NPC_TRACE_PREFIX] delivery: unit=[body.name] mode=mulebot dest=[target_mule_dest ? target_mule_dest : "-"] sheets=[moved_sheets]")
	if(crate)
		npc_release_box(crate, brain)
	crate = null
	pull_failures = 0
	release_target_mule()
	if(snatcher_sheet_count() > 0)
		set_state(HAULER_STATE_DELIVER)
		return
	var/obj/structure/closet/crate/spare = npc_find_crate_near(delivery_turf || get_turf(body), station_z, NPC_HAULER_CRATE_RADIUS, brain, FALSE, TRUE)
	if(spare)
		crate = spare
		npc_claim_box(crate, brain)
	set_state(HAULER_STATE_TO_OUTPOST)

/datum/npc_borg_job/hauler/proc/deliver_direct()
	var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
	var/load_group = carried_material_group()
	var/datum/npc_hauler_rule/med_rule = (load_group && D) ? D.hauler_next_finite_rule(load_group) : null
	if(med_rule && med_rule.location != NPC_HAULER_LOC_MEDICAL)
		med_rule = null
	if(!med_rule && load_group && D)
		for(var/datum/npc_hauler_rule/R in D.hauler_rules)
			var/matches = (load_group == NPC_HAULER_MAT_OTHER) ? isnull(R.material_type) : (R.material_type == load_group)
			if(matches && R.limit == NPC_HAULER_LIMIT_UNLIMITED && R.location == NPC_HAULER_LOC_MEDICAL)
				med_rule = R
				break
	var/use_medical = (med_rule && medical_delivery_turf && !medical_delivery_turf.gcDestroyed && !brain.memory.is_blacklisted(medical_delivery_turf))
	var/turf/target_spot = use_medical ? medical_delivery_turf : (delivery_turf || station_dock_turf)
	if(!target_spot)
		set_state(HAULER_STATE_STANDBY)
		return

	if(!crate)
		if(get_turf(body) != target_spot)
			if(!brain.actor.api_walk_to(target_spot, TRUE, TRUE, NPC_ROUTE_HAUL) && walk_has_no_route() && use_medical)
				brain.memory.note_unreachable(medical_delivery_turf)
			return
		var/snatcher_sheets = snatcher_sheet_count()
		if(snatcher_sheets > 0)
			brain.actor.api_use_in_hand(snatcher())
		if(use_medical && med_rule && D)
			D.record_hauler_rule_delivery(med_rule.id, snatcher_sheets)
		deliveries++
		batch_group_index++
		log_game("[NPC_TRACE_PREFIX] delivery: unit=[body.name] mode=snatcher_only at=([target_spot.x],[target_spot.y],[target_spot.z]) sheets=[snatcher_sheets]")
		set_state(HAULER_STATE_TO_OUTPOST)
		return

	var/turf/CT = get_turf(crate)
	if(!crate.opened && (get_dist(crate, target_spot) > NPC_HAULER_DELIVER_DIST || npc_turf_moves_objects(CT)))
		if(body.pulling != crate)
			if(!npc_in_reach(body, crate))
				if(!brain.actor.api_walk_beside(crate, NPC_ROUTE_HAUL) && walk_has_no_route())
					give_up_crate()
				return
			if(!brain.actor.api_pull(crate))
				if(++pull_failures >= NPC_PULL_FAIL_LIMIT)
					give_up_crate()
				return
			pull_failures = 0
		if(get_dist(body, target_spot) <= NPC_HAULER_DELIVER_DIST && npc_turf_moves_objects(CT))
			var/turf/clear_tile = npc_nearest_open_ground(body, target_spot, CT) || target_spot
			brain.actor.api_walk_to(clear_tile, TRUE, TRUE, NPC_ROUTE_HAUL)
			return
		if(!brain.actor.api_walk_to(target_spot, TRUE, TRUE, NPC_ROUTE_HAUL) && walk_has_no_route())
			if(try_untrap_crate())
				return
			if(use_medical)
				brain.memory.note_unreachable(medical_delivery_turf)
				return
			if(target_spot != station_dock_turf && station_dock_turf)
				delivery_turf = station_dock_turf
				return
			delivery_turf = CT
			return
		return

	var/dropped_count = crate_sheet_count() + snatcher_sheet_count()

	if(!crate.opened && length(crate.contents))
		if(body.pulling == crate)
			brain.actor.api_release()
		if(!npc_in_reach(body, crate))
			if(!brain.actor.api_walk_beside(crate, NPC_ROUTE_HAUL) && walk_has_no_route())
				give_up_crate()
			return
		brain.actor.api_click_empty(crate)
		if(!crate.opened)
			warn_once("deliver_no_open", "could not open crate to unload at ([CT.x],[CT.y]); giving crate up.")
			give_up_crate()
			return

	if(snatcher_sheet_count() > 0)
		var/turf/dump_at = crate.opened ? CT : target_spot
		if(get_turf(body) != dump_at)
			if(!brain.actor.api_walk_to(dump_at, TRUE, TRUE, NPC_ROUTE_HAUL) && walk_has_no_route())
				// Cannot reach the pile: drop the overflow where the unit stands.
				brain.actor.api_use_in_hand(snatcher())
			return
		brain.actor.api_use_in_hand(snatcher())

	// Pull the open crate onto a sheet-free tile BEFORE closing it.
	CT = get_turf(crate)
	if(crate.opened && npc_turf_has_sheets(CT))
		if(body.pulling != crate)
			if(!npc_in_reach(body, crate))
				if(!brain.actor.api_walk_beside(crate, NPC_ROUTE_HAUL) && walk_has_no_route())
					finish_unload_blocked(CT, dropped_count)
				return
			brain.actor.api_pull(crate)
		var/turf/clean = find_sheet_free_drag_turf(crate)
		if(clean && brain.actor.api_drag(crate, clean))
			return
		var/turf/away = npc_step_away_from(body, CT)
		if(away && brain.actor.api_step(away))
			return
		// Last resort: leave the crate open rather than suck the sheets back inside it.
		if(use_medical && med_rule && D)
			D.record_hauler_rule_delivery(med_rule.id, dropped_count)
		deliveries++
		batch_group_index++
		log_game("[NPC_TRACE_PREFIX] delivery: unit=[body.name] mode=crate_left_open at=([CT.x],[CT.y],[CT.z]) sheets=[dropped_count]")
		release_crate_claim()
		set_state(HAULER_STATE_TO_OUTPOST)
		return

	CT = get_turf(crate)
	if(crate.opened)
		if(get_turf(body) == CT)
			var/turf/side = find_step_aside_turf(CT)
			if(side)
				brain.actor.api_step(side)
			if(get_turf(body) == CT)
				if(++pack_stalls >= NPC_HAULER_PACK_STALL_LIMIT)
					finish_unload_blocked(CT, dropped_count)
				return
		if(!npc_in_reach(body, crate))
			if(!brain.actor.api_walk_beside(crate, NPC_ROUTE_HAUL) && walk_has_no_route())
				finish_unload_blocked(CT, dropped_count)
			return
		if(body.pulling == crate)
			brain.actor.api_release()
		brain.actor.api_click_empty(crate)
		if(crate.opened)
			if(use_medical && med_rule && D)
				D.record_hauler_rule_delivery(med_rule.id, dropped_count)
			deliveries++
			batch_group_index++
			log_game("[NPC_TRACE_PREFIX] delivery: unit=[body.name] mode=crate_close_failed at=([CT.x],[CT.y],[CT.z]) sheets=[dropped_count]")
			release_crate_claim()
			set_state(HAULER_STATE_TO_OUTPOST)
			return

	if(body.pulling != crate && npc_in_reach(body, crate))
		brain.actor.api_pull(crate)
	if(use_medical && med_rule && D)
		D.record_hauler_rule_delivery(med_rule.id, dropped_count)
	deliveries++
	batch_group_index++
	log_game("[NPC_TRACE_PREFIX] delivery: unit=[body.name] mode=crate_direct at=([CT.x],[CT.y],[CT.z]) sheets=[dropped_count]")
	set_state(HAULER_STATE_TO_OUTPOST)

/datum/npc_borg_job/hauler/proc/finish_unload_blocked(var/turf/CT, var/dropped_count)
	deliveries++
	batch_group_index++
	log_game("[NPC_TRACE_PREFIX] delivery: unit=[body.name] mode=crate_exit_blocked at=([CT.x],[CT.y],[CT.z]) sheets=[dropped_count]")
	release_crate_claim()
	set_state(HAULER_STATE_TO_OUTPOST)

/datum/npc_borg_job/hauler/proc/st_standby()
	if(world.time >= next_resolve_time)
		set_state(HAULER_STATE_RESOLVE)

/datum/npc_borg_job/hauler/proc/find_loose_sheet(var/mat_group = null)
	var/obj/item/weapon/storage/bag/sheetsnatcher/B = snatcher()
	if(!B || snatcher_is_full())
		return null
	var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
	var/turf/open_crate_turf = (crate && !crate.gcDestroyed && crate.opened) ? get_turf(crate) : null
	var/obj/item/stack/sheet/best = null
	var/list/belt_turfs = npc_stacker_output_turfs(stacker)
	for(var/turf/T in belt_turfs)
		if(T == open_crate_turf)
			continue
		for(var/obj/item/stack/sheet/S in T)
			if(mat_group && (D ? D.hauler_material_group(S.type) : NPC_HAULER_MAT_OTHER) != mat_group)
				continue
			if(brain.memory && brain.memory.is_blacklisted(S))
				continue
			if(B.can_be_inserted(S, TRUE))
				if(!best || get_dist(body, S) < get_dist(body, best))
					best = S
	if(best)
		return best
	if(!output_turf)
		return null
	for(var/obj/item/stack/sheet/S in range(NPC_HAULER_SHEET_RADIUS, output_turf))
		if(mat_group && (D ? D.hauler_material_group(S.type) : NPC_HAULER_MAT_OTHER) != mat_group)
			continue
		var/turf/ST = get_turf(S)
		if(ST == open_crate_turf)
			continue
		if(brain.memory && brain.memory.is_blacklisted(S))
			continue
		if(!B.can_be_inserted(S, TRUE))
			continue
		if(!best || get_dist(body, S) < get_dist(body, best))
			best = S
	return best

/datum/npc_borg_job/hauler/proc/next_releasable_stack_type(var/mat_group = null)
	if(!stacker || stacker.gcDestroyed || !length(stacker.stacks))
		return null
	var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
	var/idle_elapsed = (world.time >= last_collected_at + NPC_HAULER_STACKER_IDLE_DS)
	var/carried = total_carried_sheets()
	for(var/typepath in stacker.stacks)
		var/obj/item/stack/ST = stacker.stacks[typepath]
		if(!ST || ST.amount <= 0)
			continue
		if(mat_group && (D ? D.hauler_material_group(ST.type) : NPC_HAULER_MAT_OTHER) != mat_group)
			continue
		if(ST.amount >= NPC_HAULER_STACKER_RELEASE_MIN || idle_elapsed || carried > 0)
			return typepath
	return null

/datum/npc_borg_job/hauler/proc/ensure_stacker_belt_on()
	if(!line_switch_cache || line_switch_cache.gcDestroyed)
		line_switch_cache = npc_find_stacker_switch(stacker)
	var/obj/machinery/conveyor_switch/SW = line_switch_cache
	if(!SW || SW.position == NPC_CONVEYOR_FORWARD || SW.convdir == NPC_CONVEYOR_REVERSE)
		return TRUE
	if(!npc_in_reach(body, SW))
		brain.actor.api_walk_beside(SW, NPC_ROUTE_LINE)
		if(!brain.actor.walking && walk_has_no_route() && body.pulling == crate && !npc_turf_moves_objects(get_turf(crate)))
			if(!try_untrap_crate())
				brain.actor.api_release()
		return FALSE
	for(var/click = 1 to NPC_LINE_SWITCH_TRIES)
		if(brain.actor.api_flip_switch(SW) != NPC_ACT_DONE)
			return FALSE
		if(SW.position == NPC_CONVEYOR_FORWARD)
			return TRUE
	return TRUE

/datum/npc_borg_job/hauler/proc/find_step_aside_turf(var/turf/pivot)
	var/turf/escape_goal = (pivot.z == outpost_z) ? (outpost_dock_turf || outpost_turf) : (delivery_turf || station_dock_turf)
	var/turf/best_open = null
	var/best_open_exits = -1
	var/turf/best_moving = null
	var/best_moving_exits = -1
	var/turf/fallback = null
	var/fallback_exits = -1
	var/fallback_moving = TRUE
	// Cardinal sides first, then the diagonals: a crate in a corner may only open diagonally.
	var/list/sides = cardinal.Copy()
	for(var/dir in alldirs)
		if(!(dir in cardinal))
			sides.Add(dir)
	for(var/dir in sides)
		var/turf/N = get_step(pivot, dir)
		if(!N || !npc_turf_free(N) || !npc_can_step(body, pivot, N, body))
			continue
		var/sealed = (escape_goal && npc_lane_reaches(body, N, escape_goal, pivot) == NPC_LANE_BLOCKED) ? TRUE : FALSE
		var/moving = npc_turf_moves_objects(N)
		var/exits = npc_open_exits(N, pivot)
		if(!sealed)
			if(!moving)
				if(exits > best_open_exits)
					best_open = N
					best_open_exits = exits
			else if(exits > best_moving_exits)
				best_moving = N
				best_moving_exits = exits
		else if(!fallback || (!moving && fallback_moving) || (moving == fallback_moving && exits > fallback_exits))
			fallback = N
			fallback_exits = exits
			fallback_moving = moving
	return best_open || best_moving || fallback

/datum/npc_borg_job/hauler/proc/find_sheet_free_drag_turf(var/obj/structure/closet/crate/C)
	var/turf/CT = get_turf(C)
	if(!CT || !body)
		return null
	var/turf/fallback = null
	for(var/dir in cardinal)
		var/turf/N = get_step(CT, dir)
		if(!N || N == get_turf(body) || !body.Adjacent(N) || !npc_turf_free(N) || npc_turf_moves_objects(N))
			continue
		if(npc_turf_has_sheets(N))
			continue
		if(npc_free_sides(N) >= NPC_MIN_FREE_EXITS)
			return N
		if(!fallback)
			fallback = N
	return fallback

/datum/npc_borg_job/hauler/proc/find_shared_adjacent_turf(var/atom/A, var/atom/B)
	if(!A || !B || !body)
		return null
	var/turf/AT = get_turf(A)
	var/turf/BT = get_turf(B)
	for(var/dir in alldirs)
		var/turf/N = get_step(AT, dir)
		if(!N || N == get_turf(body) || N == BT || !npc_turf_free(N))
			continue
		if(get_dist(AT, N) <= 1 && get_dist(BT, N) <= 1 && body.Adjacent(N))
			return N
	return null

/datum/npc_borg_job/hauler/proc/find_mule_step_turf(var/obj/machinery/bot/mulebot/M)
	if(!M || !body)
		return null
	var/turf/MT = get_turf(M)
	var/turf/here = get_turf(body)
	for(var/dir in cardinal)
		var/turf/N = get_step(here, dir)
		if(!N || N == MT || !npc_turf_free(N))
			continue
		if(get_dist(N, MT) <= 1 && body.pulling != M)
			return N
	return npc_step_away_from(body, MT)

/datum/npc_borg_job/hauler/proc/crew_on_shuttle()
	return mining_shuttle && mining_shuttle.has_area(get_area(body))

/datum/npc_borg_job/hauler/proc/crate_on_shuttle(var/obj/structure/closet/crate/C)
	return C && !C.gcDestroyed && mining_shuttle && mining_shuttle.has_area(get_area(C))

/datum/npc_borg_job/hauler/proc/shuttle_turf(var/deep_for_cargo = FALSE)
	if(!mining_shuttle)
		return null
	if(!deep_for_cargo && shuttle_board_turf && shuttle_board_z == body.z && !shuttle_board_turf.gcDestroyed && npc_turf_free(shuttle_board_turf) && !brain.memory.is_blacklisted(shuttle_board_turf))
		return shuttle_board_turf
	var/turf/best = null
	var/best_score = -1
	for(var/area/A in mining_shuttle.linked_areas)
		for(var/turf/T in A.contents)
			if(T.z != body.z || !npc_turf_free(T) || npc_turf_has_door(T) || brain.memory.is_blacklisted(T))
				continue
			if(deep_for_cargo)
				var/has_door_neighbor = FALSE
				for(var/dir in cardinal)
					if(npc_turf_has_door(get_step(T, dir)))
						has_door_neighbor = TRUE
						break
				var/score = (has_door_neighbor ? 0 : NPC_PORT_SEARCH_RADIUS) + npc_free_sides(T)
				if(score > best_score)
					best_score = score
					best = T
			else if(!best || get_dist(body, T) < get_dist(body, best))
				best = T
	if(!deep_for_cargo)
		shuttle_board_turf = best
		shuttle_board_z = body.z
	return best

/datum/npc_borg_job/hauler/proc/shuttle_console()
	if(!consoles)
		consoles = list()
		for(var/obj/machinery/computer/shuttle_control/mining/C in machines)
			consoles.Add(C)
	var/aboard = crew_on_shuttle()
	var/obj/machinery/computer/shuttle_control/mining/best = null
	for(var/obj/machinery/computer/shuttle_control/mining/C in consoles)
		if(C.gcDestroyed || C.z != body.z)
			continue
		if(istype(get_area(C), /area/shuttle) != aboard)
			continue
		if(!best || get_dist(body, C) < get_dist(body, best))
			best = C
	return best

/datum/npc_borg_job/hauler/proc/call_shuttle(var/obj/docking_port/destination/target)
	if(!mining_shuttle || !target)
		return FALSE
	if(mining_shuttle.destination_port)
		return FALSE
	if(mining_shuttle.current_port == target)
		return TRUE
	if(world.time < shuttle_backoff_until)
		return FALSE
	var/obj/machinery/computer/shuttle_control/mining/C = shuttle_console()
	if(!C)
		brain.actor.fail("no shuttle console in reach on this side")
		return FALSE
	if(!npc_in_reach(body, C))
		brain.actor.api_walk_beside(C, NPC_ROUTE_SHUTTLE)
		return FALSE
	if(brain.actor.api_send_shuttle(C, target) != NPC_ACT_DONE)
		return FALSE
	if(!mining_shuttle.destination_port)
		shuttle_failures++
		shuttle_backoff_until = world.time + NPC_SHUTTLE_WAIT
		if(shuttle_failures >= NPC_SHUTTLE_FAIL_LIMIT)
			shuttle_failures = 0
			brain.actor.fail("the shuttle console did not dispatch the shuttle")
		return FALSE
	shuttle_failures = 0
	return TRUE

/datum/npc_borg_job/hauler/proc/ride(var/to_outpost, var/obj/structure/closet/crate/cargo = null)
	var/obj/docking_port/destination/goal_port = to_outpost ? outpost_port : station_port
	var/obj/docking_port/destination/start_port = to_outpost ? station_port : outpost_port
	var/goal_z = to_outpost ? outpost_z : station_z
	var/start_z = to_outpost ? station_z : outpost_z
	var/turf/goal_dock = to_outpost ? outpost_dock_turf : station_dock_turf
	var/turf/start_dock = to_outpost ? station_dock_turf : outpost_dock_turf

	if(crew_on_shuttle())
		if(mining_shuttle.destination_port)
			return FALSE
		if(mining_shuttle.current_port == goal_port)
			if(cargo && !cargo.gcDestroyed && cargo.z == body.z && body.pulling != cargo)
				if(!npc_in_reach(body, cargo))
					brain.actor.api_walk_beside(cargo, NPC_ROUTE_SHUTTLE)
					return FALSE
				brain.actor.api_pull(cargo)
			var/turf/disembark = npc_turf_near_port(goal_port, TRUE) || goal_dock
			if(disembark)
				if(!brain.actor.api_walk_to(disembark, FALSE, FALSE, NPC_ROUTE_SHUTTLE) && walk_has_no_route())
					try_untrap_crate()
			return !crew_on_shuttle() && (!cargo || !crate_on_shuttle(cargo)) && body.z == goal_z
		// The cargo must be fully inside the shuttle to ride across z-levels.
		if(cargo && !crate_on_shuttle(cargo))
			if(body.pulling != cargo)
				if(!npc_in_reach(body, cargo))
					brain.actor.api_walk_beside(cargo, NPC_ROUTE_SHUTTLE)
					return FALSE
				brain.actor.api_pull(cargo)
			var/turf/deep = shuttle_turf(TRUE)
			if(deep && get_turf(body) != deep)
				if(!brain.actor.api_walk_to(deep, FALSE, FALSE, NPC_ROUTE_SHUTTLE) && walk_has_no_route())
					try_untrap_crate()
				return FALSE
			return FALSE
		call_shuttle(goal_port)
		return FALSE

	if(body.z == goal_z)
		if(cargo && crate_on_shuttle(cargo) && cargo.z == goal_z)
			if(body.pulling != cargo)
				if(!npc_in_reach(body, cargo))
					brain.actor.api_walk_beside(cargo, NPC_ROUTE_SHUTTLE)
					return FALSE
				brain.actor.api_pull(cargo)
			var/turf/away = npc_step_away_from(body, get_turf(cargo)) || goal_dock
			if(away)
				if(!brain.actor.api_walk_to(away, TRUE, FALSE, NPC_ROUTE_SHUTTLE) && walk_has_no_route())
					try_untrap_crate()
			return FALSE
		return TRUE

	if(body.z != start_z)
		brain.actor.fail("unit is on z[body.z], not the station ([station_z]) or outpost ([outpost_z])")
		return FALSE

	if(cargo && cargo.z == body.z && body.pulling != cargo)
		if(!npc_in_reach(body, cargo))
			brain.actor.api_walk_beside(cargo, NPC_ROUTE_SHUTTLE)
			return FALSE
		if(!brain.actor.api_pull(cargo))
			if(++pull_failures >= NPC_PULL_FAIL_LIMIT)
				give_up_crate()
			return FALSE
		pull_failures = 0

	if(mining_shuttle.current_port != start_port)
		call_shuttle(start_port)
		return FALSE
	if(!start_dock || get_dist(body, start_dock) > NPC_HAULER_DELIVER_DIST)
		if(start_dock)
			if(!brain.actor.api_walk_to(start_dock, TRUE, TRUE, NPC_ROUTE_SHUTTLE) && walk_has_no_route())
				try_untrap_crate()
		return FALSE

	var/turf/board = shuttle_turf(cargo ? TRUE : FALSE)
	if(!board)
		brain.actor.fail("no free turf inside the shuttle")
		return FALSE
	if(!cargo)
		brain.actor.api_release()
	if(!brain.actor.api_walk_to(board, FALSE, FALSE, NPC_ROUTE_SHUTTLE) && walk_has_no_route())
		if(!try_untrap_crate())
			shuttle_board_turf = null
	return FALSE

/datum/npc_borg_job/hauler/at_recharge_area()
	if(body && body.npc_dock && body.npc_dock.z == station_z)
		return body.z == station_z && !crew_on_shuttle()
	if(body && body.npc_dock && body.npc_dock.z == outpost_z)
		return body.z == outpost_z && !crew_on_shuttle()
	return body && station_z && body.z == station_z && !crew_on_shuttle()

/datum/npc_borg_job/hauler/home_z()
	if(body && body.npc_dock && !body.npc_dock.gcDestroyed)
		return body.npc_dock.z
	return station_z ? station_z : (body ? body.z : 0)

/datum/npc_borg_job/hauler/home_zs()
	var/list/zs = list()
	var/hz = home_z()
	if(hz)
		zs.Add(hz)
	if(station_z && !(station_z in zs))
		zs.Add(station_z)
	if(outpost_z && !(outpost_z in zs))
		zs.Add(outpost_z)
	return zs

/datum/npc_borg_job/hauler/retreat_turf()
	if(body && body.z == station_z)
		return station_dock_turf || delivery_turf
	if(body && body.z == outpost_z)
		return outpost_dock_turf || outpost_turf
	return null

/datum/npc_borg_job/hauler/return_time_ds()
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
	return NPC_SHUTTLE_TRIP_DS

/datum/npc_borg_job/hauler/route_to_recharge()
	set_state(HAULER_STATE_RECHARGE)
	if(!station_port || !outpost_port)
		find_ports()
	if(station_port && !station_dock_turf)
		station_dock_turf = npc_turf_near_port(station_port)
	if(outpost_port && !outpost_dock_turf)
		outpost_dock_turf = npc_turf_near_port(outpost_port)
	var/to_out = (body && body.npc_dock && body.npc_dock.z == outpost_z && station_z != outpost_z) ? TRUE : FALSE
	var/obj/structure/closet/crate/cargo = (crate && !crate.gcDestroyed && !crate.opened && crate.z == body.z) ? crate : null
	ride(to_out, cargo)

/datum/npc_borg_job/hauler/on_recharge_blocked()
	if(!crate || crate.gcDestroyed || body.pulling != crate || recharge_unblocks >= NPC_RECHARGE_UNBLOCK_LIMIT)
		return FALSE
	recharge_unblocks++
	brain.actor.api_release()
	return TRUE

/datum/npc_borg_job/hauler/on_recharged()
	recharge_unblocks = 0
	set_state(HAULER_STATE_GEAR)
