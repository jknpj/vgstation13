/obj/machinery/computer/npc_surgery
	name = "surgical order console"
	desc = "Queues surgical procedures for autonomous Surgeon units and monitors operating theater status."
	icon = 'icons/obj/computer.dmi'
	icon_state = "operating"
	req_one_access = list(access_surgery, access_cmo, access_medical, access_captain)
	circuit = /obj/item/weapon/circuitboard/npc_surgery
	light_color = LIGHT_COLOR_BLUE

	var/last_notice = null
	var/last_notice_is_error = FALSE

/obj/machinery/computer/npc_surgery/attack_paw(var/mob/user as mob)
	return attack_hand(user)

/obj/machinery/computer/npc_surgery/attack_hand(var/mob/user as mob)
	if(..())
		return
	if(!allowed(user))
		to_chat(user, "<span class='warning'>Access Denied.</span>")
		return
	tgui_interact(user)

/obj/machinery/computer/npc_surgery/emag_act(mob/user)
	..()
	emagged = TRUE
	if(user)
		to_chat(user, "<span class='warning'>You disable the console's access requirement.</span>")

/obj/machinery/computer/npc_surgery/allowed(var/atom/A)
	if(emagged)
		return A ? TRUE : FALSE
	return ..()

/obj/machinery/computer/npc_surgery/examine(mob/user)
	..()
	if(emagged)
		to_chat(user, "<span class='warning'>Its access lock has been shorted out. A multitool in authorized hands would reset it.</span>")

/obj/machinery/computer/npc_surgery/attackby(var/obj/item/I, var/mob/user)
	if(emagged && ismultitool(I))
		emagged = FALSE
		if(allowed(user))
			to_chat(user, "<span class='notice'>You reset the console's access lock.</span>")
		else
			emagged = TRUE
			to_chat(user, "<span class='warning'>Access Denied.</span>")
		return
	return ..()

/obj/machinery/computer/npc_surgery/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "NpcSurgeryConsole", name)
		ui.open()

/obj/machinery/computer/npc_surgery/proc/set_notice(var/mob/user, var/message, var/is_error = FALSE)
	last_notice = message
	last_notice_is_error = is_error
	if(user)
		to_chat(user, "<span class='[is_error ? "warning" : "notice"]'>[message]</span>")

/obj/machinery/computer/npc_surgery/proc/build_surgeons()
	var/list/out = list()
	for(var/mob/living/silicon/robot/npc_unit/U in npc_units)
		if(QDELETED(U) || U.z != z || !U.npc_brain)
			continue
		var/datum/npc_borg_job/surgeon/S = U.npc_brain.job
		if(!istype(S))
			continue
		var/obj/item/weapon/cell/C = U.get_cell()
		var/turf/T = get_turf(U)
		out.Add(list(list(
			"name" = U.name,
			"status" = U.npc_brain.status_code(),
			"phase" = S.trace_phase(),
			"health_pct" = U.maxHealth > 0 ? round((max(U.health, 0) / U.maxHealth) * NPC_PERCENT) : 0,
			"charge" = C ? round(U.get_cell_charge_fraction() * NPC_PERCENT) : null,
			"location" = T ? "[get_area_name(T) || "Unknown"]" : "Unknown",
		)))
	return out

/obj/machinery/computer/npc_surgery/proc/build_patients()
	var/list/out = list()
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
		var/has_open = FALSE
		var/has_broken = FALSE
		var/has_bleed = FALSE
		var/has_organ = FALSE
		for(var/datum/organ/external/O in H.organs)
			if(!O)
				continue
			if(O.status & ORGAN_DESTROYED)
				if(O.name != LIMB_HEAD && !(O.status & ORGAN_ATTACHABLE) && (!O.parent || !(O.parent.status & ORGAN_DESTROYED)))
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
		out.Add(list(list(
			"ref" = ref(H),
			"name" = H.real_name,
			"location" = "[get_area_name(H) || "Unknown"]",
			"on_table" = npc_med_on_surgery_surface(H) ? TRUE : FALSE,
			"anesthetized" = npc_med_patient_anesthetized(H) ? TRUE : FALSE,
			"health" = round(H.health),
			"issues" = issues,
			"eligible_zones" = eligible_zones,
			"stump_zones" = stump_zones,
			"implant_zones" = implant_zones,
			"amputate_zones" = amputate_zones,
		)))
	return out

/obj/machinery/computer/npc_surgery/proc/build_operations()
	var/list/ops = npc_surg_operations()
	var/list/out = list()
	for(var/id in ops)
		var/list/info = ops[id]
		out.Add(list(list(
			"id" = id,
			"name" = info["name"],
			"desc" = info["desc"],
			"needs_zone" = info["needs_zone"],
			"destructive" = info["destructive"],
		)))
	return out

/obj/machinery/computer/npc_surgery/proc/build_orders()
	var/list/out = list()
	if(!SSnpc_units || !SSnpc_units.dispatcher)
		return out
	var/list/ops = npc_surg_operations()
	for(var/datum/npc_surgery_order/O in SSnpc_units.dispatcher.surgery_orders)
		if(!O || O.gcDestroyed)
			continue
		var/list/op_info = ops[O.op_id]
		var/terminal = (O.status in list(NPC_SURG_ORDER_DONE, NPC_SURG_ORDER_FAILED, NPC_SURG_ORDER_CANCELED))
		out.Add(list(list(
			"id" = O.id,
			"patient_name" = O.patient ? O.patient.real_name : "Unknown",
			"op_id" = O.op_id,
			"op_name" = op_info ? op_info["name"] : O.op_id,
			"zone" = O.zone,
			"status" = O.status,
			"status_detail" = O.status_detail,
			"ordered_by" = O.ordered_by,
			"surgeon_name" = (O.assigned_brain && O.assigned_brain.body) ? O.assigned_brain.body.name : null,
			"can_cancel" = terminal ? FALSE : TRUE,
		)))
	return out

/obj/machinery/computer/npc_surgery/ui_data(mob/user)
	return list(
		"can_control" = allowed(user) ? TRUE : FALSE,
		"last_notice" = last_notice,
		"last_notice_is_error" = last_notice_is_error ? TRUE : FALSE,
		"surgeons" = build_surgeons(),
		"patients" = build_patients(),
		"operations" = build_operations(),
		"orders" = build_orders(),
	)

/obj/machinery/computer/npc_surgery/proc/perform_action(var/mob/user, var/action, var/list/params)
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
			var/mob/living/carbon/human/H = istext(patient_ref) ? locate(patient_ref) : null
			var/err = npc_surg_validate_order(H, op_id, zone)
			if(err)
				set_notice(user, "Cannot queue operation: [err].", TRUE)
				return FALSE
			var/resolved_zone = npc_surg_order_zone(op_id, zone)
			var/list/orders = SSnpc_units.dispatcher.surgery_orders
			for(var/datum/npc_surgery_order/existing in orders)
				if(!existing || existing.gcDestroyed)
					continue
				if(existing.status in list(NPC_SURG_ORDER_DONE, NPC_SURG_ORDER_FAILED, NPC_SURG_ORDER_CANCELED))
					continue
				if(existing.patient == H && existing.op_id == op_id && existing.zone == resolved_zone)
					set_notice(user, "That operation is already queued for [H.real_name].", TRUE)
					return FALSE
			var/datum/npc_surgery_order/order = new()
			order.id = SSnpc_units.dispatcher.next_surgery_order_id++
			order.patient = H
			order.op_id = op_id
			order.zone = resolved_zone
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
			set_notice(user, "Queued [op_label] for [H.real_name].", FALSE)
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

/obj/machinery/computer/npc_surgery/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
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

/obj/item/weapon/circuitboard/npc_surgery
	name = "Circuit board (Surgical Order Console)"
	desc = "A circuit board for running a computer used to schedule operations for autonomous Surgeon units."
	build_path = /obj/machinery/computer/npc_surgery
	origin_tech = Tc_PROGRAMMING + "=4;" + Tc_BIOTECH + "=2"
