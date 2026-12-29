/obj/machinery/computer/npc_console/surgery
	name = "surgical order console"
	desc = "Queues surgical procedures for autonomous Surgeon units and monitors operating theater status."
	icon = 'icons/obj/computer.dmi'
	icon_state = "operating"
	req_one_access = list(access_surgery, access_cmo, access_medical, access_captain)
	circuit = /obj/item/weapon/circuitboard/npc_surgery
	light_color = LIGHT_COLOR_BLUE
	tgui_interface = "NpcSurgeryConsole"

/obj/machinery/computer/npc_console/surgery/ui_data(mob/user)
	var/list/surgeons = list()
	for(var/mob/living/silicon/robot/npc_unit/U in npc_units)
		if(QDELETED(U) || U.z != z || !U.npc_brain)
			continue
		var/datum/npc_borg_job/surgeon/S = U.npc_brain.job
		if(!istype(S))
			continue
		var/obj/item/weapon/cell/C = U.get_cell()
		var/turf/T = get_turf(U)
		surgeons.Add(list(list(
			"name" = U.name,
			"status" = U.npc_brain.status_code(),
			"phase" = S.trace_phase(),
			"health_pct" = U.maxHealth > 0 ? round((max(U.health, 0) / U.maxHealth) * NPC_PERCENT) : 0,
			"charge" = C ? round(U.get_cell_charge_fraction() * NPC_PERCENT) : null,
			"location" = T ? "[get_area_name(T) || "Unknown"]" : "Unknown",
		)))

	var/list/patients = list()
	for(var/mob/living/carbon/human/H in living_mob_list)
		if(H.gcDestroyed || H.z != z || H.stat == DEAD)
			continue
		if(!npc_med_is_medbay_area(get_area(H)) || npc_med_is_forbidden_atom(H))
			continue
		var/list/issues = list()
		var/list/eligible_zones = list()
		var/list/stump_zones = list()
		var/list/implant_zones = list()
		var/list/amputate_zones = list()
		var/list/attach_limb_zones = list()
		var/list/organ_zones = list()
		var/has_open = FALSE
		var/has_broken = FALSE
		var/has_bleed = FALSE
		var/has_organ = FALSE
		for(var/datum/organ/external/O in H.organs)
			if(!O)
				continue
			if(O.status & ORGAN_DESTROYED)
				if(O.name != LIMB_HEAD && (!O.parent || !(O.parent.status & ORGAN_DESTROYED)))
					attach_limb_zones += list(list("id" = O.name, "name" = O.display_name))
					if(!(O.status & ORGAN_ATTACHABLE))
						stump_zones += list(list("id" = O.name, "name" = O.display_name))
						issues |= "missing limb"
				continue
			eligible_zones += list(list("id" = O.name, "name" = O.display_name))
			if(!(O.name in list(LIMB_HEAD, LIMB_CHEST, LIMB_GROIN)))
				amputate_zones += list(list("id" = O.name, "name" = O.display_name))
			if(length(O.implants) || O.hidden)
				implant_zones += list(list("id" = O.name, "name" = O.display_name))
				issues |= "implant/object"
			if(O.open > 0)
				has_open = TRUE
			if(O.status & ORGAN_BROKEN)
				has_broken = TRUE
			if(npc_med_limb_has_internal_bleed(O))
				has_bleed = TRUE
			if(npc_med_limb_has_damaged_organ(O))
				has_organ = TRUE
		if(has_open || H.op_stage.eyes > 0 || H.op_stage.face > 0)
			issues |= "open incision"
		if(has_broken)
			issues |= "broken bone"
		if(has_bleed)
			issues |= "internal bleeding"
		if(has_organ)
			issues |= "damaged organ"
		if(locate(/obj/item/alien_embryo) in H)
			issues |= "alien embryo"
		var/datum/organ/internal/eyes = H.internal_organs_by_name ? H.internal_organs_by_name["eyes"] : null
		if(eyes && (eyes.damage > 0 || (H.disabilities & NEARSIGHTED) || (H.sdisabilities & BLIND)))
			issues |= "eye damage"
		var/datum/organ/external/head/HO = H.get_organ(LIMB_HEAD)
		if(istype(HO) && HO.disfigured)
			issues |= "disfigured face"
		if(H.species && H.species.has_organ)
			for(var/org_tag in H.species.has_organ)
				if(org_tag == "brain")
					continue
				var/missing = (!H.internal_organs_by_name || !H.internal_organs_by_name[org_tag])
				organ_zones += list(list("id" = org_tag, "name" = "[org_tag][missing ? " (missing)" : ""]"))
				if(missing)
					issues |= "missing [org_tag]"
		patients.Add(list(list(
			"ref" = ref(H),
			"name" = H.real_name,
			"location" = "[get_area_name(H) || "Unknown"]",
			"on_table" = npc_med_on_surgery_surface(H) ? TRUE : FALSE,
			"anesthetized" = npc_med_patient_anesthetized(H) ? TRUE : FALSE,
			"health" = round(H.health),
			"issues" = issues,
			"eligible_zones" = eligible_zones,
			"stump_zones" = stump_zones,
			"attach_limb_zones" = attach_limb_zones,
			"organ_zones" = organ_zones,
			"implant_zones" = implant_zones,
			"amputate_zones" = amputate_zones,
		)))

	var/list/ops = npc_surg_operations()
	var/list/operations = list()
	for(var/id in ops)
		var/list/info = ops[id]
		operations.Add(list(list(
			"id" = id,
			"name" = info["name"],
			"desc" = info["desc"],
			"needs_zone" = info["needs_zone"],
			"destructive" = info["destructive"],
		)))

	var/list/orders = list()
	if(SSnpc_units && SSnpc_units.dispatcher)
		for(var/datum/npc_surgery_order/O in SSnpc_units.dispatcher.surgery_orders)
			if(!O || O.gcDestroyed)
				continue
			var/list/op_info = ops[O.op_id]
			var/terminal = (O.status in list(NPC_SURG_ORDER_DONE, NPC_SURG_ORDER_FAILED, NPC_SURG_ORDER_CANCELED))
			orders.Add(list(list(
				"id" = O.id,
				"patient_name" = O.patient ? O.patient.real_name : (O.patient_name || "Unknown"),
				"op_id" = O.op_id,
				"op_name" = op_info ? op_info["name"] : O.op_id,
				"zone" = O.zone ? parse_zone(O.zone) : null,
				"status" = O.status,
				"status_detail" = O.status_detail,
				"ordered_by" = O.ordered_by,
				"surgeon_name" = (O.assigned_brain && O.assigned_brain.body) ? O.assigned_brain.body.name : null,
				"auto_sedate" = O.auto_sedate ? TRUE : FALSE,
				"can_cancel" = terminal ? FALSE : TRUE,
			)))

	var/list/stock_counts = list()
	for(var/list/entry in npc_surg_medbay_stock(z))
		var/obj/item/SI = entry["item"]
		if(!SI)
			continue
		var/key = "[SI.name]|[entry["source"]]"
		var/list/bucket = stock_counts[key]
		if(!bucket)
			bucket = list("name" = SI.name, "count" = 0, "source" = entry["source"], "in_freezer" = entry["is_freezer"] ? TRUE : FALSE)
			stock_counts[key] = bucket
		bucket["count"]++
	var/list/stock = list()
	for(var/key in stock_counts)
		stock.Add(list(stock_counts[key]))

	return list(
		"can_control" = allowed(user) ? TRUE : FALSE,
		"last_notice" = last_notice,
		"last_notice_is_error" = last_notice_is_error ? TRUE : FALSE,
		"surgeons" = surgeons,
		"patients" = patients,
		"operations" = operations,
		"orders" = orders,
		"stock" = stock,
	)

/obj/machinery/computer/npc_console/surgery/perform_action(var/mob/user, var/action, var/list/params, var/skip_deploy_check = FALSE)
	if(!user || (stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		return FALSE
	if(!allowed(user))
		to_chat(user, "<span class='warning'>Access Denied.</span>")
		return FALSE
	if(action == "dismiss_notice")
		last_notice = null
		last_notice_is_error = FALSE
		return TRUE
	if(!SSnpc_units || !SSnpc_units.dispatcher)
		set_notice(user, "Autonomous unit dispatcher is offline.", TRUE)
		return FALSE
	switch(action)
		if("queue_order")
			var/patient_ref = params ? params["patient_ref"] : null
			var/op_id = params ? params["op_id"] : null
			var/zone = params ? params["zone"] : null
			var/auto_sedate = (params && params["auto_sedate"]) ? TRUE : FALSE
			if(zone && !istext(zone))
				zone = null
			var/mob/living/carbon/human/H = istext(patient_ref) ? (locate(patient_ref) in living_mob_list) : null
			if(!istype(H) || H.gcDestroyed)
				set_notice(user, "Cannot queue operation: patient is gone.", TRUE)
				return FALSE
			if(H.z != z)
				set_notice(user, "Cannot queue operation: patient is not on this level.", TRUE)
				return FALSE
			var/err = npc_surg_validate_order(H, op_id, zone)
			if(err)
				set_notice(user, "Cannot queue operation: [err].", TRUE)
				return FALSE
			var/resolved_zone = npc_surg_order_zone(op_id, zone)
			var/list/orders = SSnpc_units.dispatcher.surgery_orders
			var/active_count = 0
			for(var/datum/npc_surgery_order/existing in orders)
				if(!existing || existing.gcDestroyed)
					continue
				if(existing.status in list(NPC_SURG_ORDER_DONE, NPC_SURG_ORDER_FAILED, NPC_SURG_ORDER_CANCELED))
					continue
				active_count++
				if(existing.patient == H && existing.op_id == op_id && existing.zone == resolved_zone)
					set_notice(user, "That operation is already queued for [H.real_name].", TRUE)
					return FALSE
			if(active_count >= NPC_SURG_MAX_ORDERS)
				set_notice(user, "Surgical queue is full ([NPC_SURG_MAX_ORDERS] active orders).", TRUE)
				return FALSE
			var/datum/npc_surgery_order/order = new()
			order.id = SSnpc_units.dispatcher.next_surgery_order_id++
			order.patient = H
			order.patient_name = H.real_name
			order.op_id = op_id
			order.zone = resolved_zone
			order.auto_sedate = auto_sedate
			order.ordered_by = user.name
			order.created_at = world.time
			orders.Add(order)
			while(length(orders) > NPC_SURG_MAX_ORDERS)
				var/removed = FALSE
				for(var/i = 1 to length(orders))
					var/datum/npc_surgery_order/old = orders[i]
					if(old && (old.status in list(NPC_SURG_ORDER_DONE, NPC_SURG_ORDER_FAILED, NPC_SURG_ORDER_CANCELED)))
						orders.Cut(i, i + 1)
						qdel(old)
						removed = TRUE
						break
				if(!removed)
					break
			var/list/op_info = npc_surg_operations()[op_id]
			var/op_label = op_info ? op_info["name"] : op_id
			set_notice(user, "Queued [op_label] for [H.real_name][auto_sedate ? " (auto-sedate)" : ""].", FALSE)
			log_game("[NPC_TRACE_PREFIX] [key_name(user)] queued surgery #[order.id] ([op_id]/[resolved_zone]) for [H.real_name].")
			return TRUE
		if("cancel_order")
			var/order_id = params ? text2num(params["order_id"]) : null
			for(var/datum/npc_surgery_order/O in SSnpc_units.dispatcher.surgery_orders)
				if(!O || O.gcDestroyed || O.id != order_id)
					continue
				if(O.status in list(NPC_SURG_ORDER_DONE, NPC_SURG_ORDER_FAILED, NPC_SURG_ORDER_CANCELED))
					return FALSE
				O.status = NPC_SURG_ORDER_CANCELED
				O.status_detail = "canceled by [user.name]"
				if(!O.assigned_brain)
					O.finished_at = world.time
				set_notice(user, "Canceled surgical order #[O.id].", FALSE)
				log_game("[NPC_TRACE_PREFIX] [key_name(user)] canceled surgery #[O.id].")
				return TRUE
			set_notice(user, "Surgical order not found.", TRUE)
			return FALSE
	return FALSE

/obj/item/weapon/circuitboard/npc_surgery
	name = "Circuit board (Surgical Order Console)"
	desc = "A circuit board for running a computer used to schedule operations for autonomous Surgeon units."
	build_path = /obj/machinery/computer/npc_console/surgery
	origin_tech = Tc_PROGRAMMING + "=4;" + Tc_BIOTECH + "=2"
