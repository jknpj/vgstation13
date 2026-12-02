// Mecha subsystem: TGUI cockpit.

/obj/mecha/var/cockpit_icon
/obj/mecha/var/cockpit_icon_key

/datum/global_iterator/mecha_cockpit_update
	delay = 10 // once per second, matching the legacy stats ticker

/datum/global_iterator/mecha_cockpit_update/process(obj/mecha/M)
	if(M?.open_uis)
		SStgui.update_uis(M)

/obj/mecha/proc/get_cockpit_icon()
	var/key = "[icon]:[initial_icon]:[icon_state]:[dir]"
	if(cockpit_icon && cockpit_icon_key == key)
		return cockpit_icon
	var/icon/I = getFlatIconDeluxe(sort_image_datas(get_content_image_datas(src)), override_dir = SOUTH)
	cockpit_icon = iconsouth2base64(I)
	cockpit_icon_key = key
	return cockpit_icon

/obj/mecha/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "Mecha")
		ui.open()

/obj/mecha/ui_data(mob/user)
	var/list/data = list()
	data["name"] = name
	data["occupant"] = occupant ? occupant.name : null
	data["is_pilot"] = (user == occupant)
	data["can_eject"] = occupant && ((user == occupant) || (state == STATE_BOLTSEXPOSED && get_dist(user, src) <= 1))
	data["integrity"] = round(health / initial(health) * 100)
	data["health"] = health
	data["health_max"] = initial(health)
	data["state"] = state
	data["locked"] = lock_dir
	data["lights"] = lights
	data["cursor"] = cursor_enabled
	data["internal_tank"] = use_internal_tank
	data["tank_valve"] = internal_tank_valve
	data["dna"] = dna
	data["add_req_access"] = add_req_access
	data["maint_access"] = maint_access
	data["pressure"] = round(return_pressure(), 0.1)
	data["temperature"] = round(return_temperature() - T0C, 0.1)
	data["connected_port"] = connected_port ? TRUE : FALSE
	data["has_internal_tank"] = internal_tank ? TRUE : FALSE
	data["max_equip"] = max_equip
	data["used_equip"] = equipment.len

	if(internal_tank)
		data["tank"] = list(
			"pressure" = round(internal_tank.return_pressure(), 0.1),
			"temperature" = round(internal_tank.return_temperature() - T0C, 0.1),
		)
	else
		data["tank"] = null

	data["cell"] = cell ? list(
		"name" = cell.name,
		"charge" = cell.charge,
		"maxcharge" = cell.maxcharge,
		"percent" = cell.percent(),
	) : null

	data["radio"] = radio ? list(
		"broadcasting" = radio.broadcasting,
		"listening" = radio.listening,
		"subspace" = radio.subspace_transmission,
		"frequency" = radio.frequency,
		"frequency_text" = format_frequency(radio.frequency),
	) : null

	var/list/int_damage = list()
	if(hasInternalDamage(MECHA_INT_FIRE))
		int_damage += "Internal fire"
	if(hasInternalDamage(MECHA_INT_TEMP_CONTROL))
		int_damage += "Life support malfunction"
	if(hasInternalDamage(MECHA_INT_TANK_BREACH))
		int_damage += "Gas tank breach"
	if(hasInternalDamage(MECHA_INT_CONTROL_LOST))
		int_damage += "Coordination system failure"
	if(hasInternalDamage(MECHA_INT_SHORT_CIRCUIT))
		int_damage += "Short circuit"
	data["internal_damage"] = int_damage
	data["can_repair_control"] = hasInternalDamage(MECHA_INT_CONTROL_LOST)

	var/list/categories = get_equipment_by_category()
	var/list/equipment_data = list()
	for(var/slot in list(MECHA_SLOT_WEAPON, MECHA_SLOT_UTILITY, MECHA_SLOT_MEDICAL, MECHA_SLOT_SPECIAL))
		var/list/items = list()
		for(var/obj/item/mecha_parts/mecha_equipment/E in categories[slot])
			var/ammo = null
			var/ammo_max = null
			var/rearmable = null
			if(istype(E, /obj/item/mecha_parts/mecha_equipment/weapon/ballistic))
				var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/B = E
				ammo = B.projectiles
				ammo_max = B.max_projectiles
				rearmable = B.rearmable
			items += list(list(
				"ref" = ref(E),
				"name" = E.name,
				"desc" = E.desc,
				"selected" = (E == selected),
				"active" = E.active,
				"toggleable" = E.toggleable,
				"ready" = E.is_ready(),
				"cooldown" = round(E.get_cooldown_remaining() / 10, 0.1),
				"cooldown_max" = round(E.equip_cooldown / 10, 0.1),
				"ammo" = ammo,
				"ammo_max" = ammo_max,
				"rearmable" = rearmable,
				"controls" = E.get_tgui_control_data(),
			))
		equipment_data += list(list(
			"slot" = slot,
			"items" = items,
		))
	data["equipment"] = equipment_data

	data["cargo"] = null
	data["cargo_capacity"] = 0
	if(istype(src, /obj/mecha/working))
		var/obj/mecha/working/W = src
		var/list/cargo_data = list()
		for(var/obj/O in W.cargo)
			cargo_data += list(list("ref" = ref(O), "name" = O.name))
		data["cargo"] = cargo_data
		data["cargo_capacity"] = W.cargo_capacity

	var/list/log_data = list()
	for(var/i = 1 to log.len)
		var/list/entry = log[i]
		log_data += list(list(
			"time" = time2text(entry["time"], "hh:mm:ss"),
			"message" = strip_html_properly(entry["message"]),
		))
	data["log"] = log_data
	return data

/obj/mecha/ui_static_data(mob/user)
	var/list/data = list()
	data["icon"] = get_cockpit_icon()
	return data

/obj/mecha/ui_act(action, list/params)
	. = ..()
	if(.)
		return
	if(!usr || usr.incapacitated())
		return
	var/is_pilot = (usr == occupant)

	switch(action)
		if("select_equip")
			if(!is_pilot)
				return
			var/obj/item/mecha_parts/mecha_equipment/E = locate(params["ref"])
			if(istype(E) && (E in equipment))
				equip_module(E)
			. = TRUE

		if("activate_equip")
			if(!is_pilot)
				return
			var/obj/item/mecha_parts/mecha_equipment/E = locate(params["ref"])
			if(istype(E) && (E in equipment) && E.linked_spell)
				E.linked_spell.cast(list(usr), usr)
			. = TRUE

		if("rearm_equip")
			if(!is_pilot)
				return
			var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/B = locate(params["ref"])
			if(istype(B) && (B in equipment))
				B.rearm()
			. = TRUE

		if("detach_equip")
			if(!is_pilot)
				return
			var/obj/item/mecha_parts/mecha_equipment/E = locate(params["ref"])
			if(istype(E) && (E in equipment))
				E.detach()
			. = TRUE

		if("equip_action")
			if(!is_pilot)
				return
			var/obj/item/mecha_parts/mecha_equipment/E = locate(params["ref"])
			if(istype(E) && (E in equipment))
				var/list/controls = E.get_tgui_controls()
				for(var/list/B in controls["buttons"] || list())
					if(B["action"] == params["action"] && islist(B["topic"]) && !B["disabled"])
						E.Topic(null, B["topic"])
						. = TRUE
						break

		if("unload_cargo")
			if(!is_pilot || !istype(src, /obj/mecha/working))
				return
			var/obj/mecha/working/W = src
			var/obj/O = locate(params["ref"])
			if(O && (O in W.cargo))
				occupant_message("<span class='notice'>You unload [O].</span>")
				O.forceMove(get_turf(src))
				W.cargo -= O
				if(W.ore_box == O)
					W.ore_box = locate(/obj/structure/ore_box) in W.cargo
				log_message("Unloaded [O]. Cargo compartment capacity: [W.cargo_capacity - W.cargo.len]")
			. = TRUE

		if("toggle_lights")
			if(!is_pilot)
				return
			toggle_lights()
			. = TRUE

		if("toggle_cursor")
			if(!is_pilot)
				return
			toggle_cursor()
			. = TRUE

		if("toggle_internal_tank")
			if(!is_pilot || !internal_tank)
				return
			toggle_internal_tank()
			. = TRUE

		if("toggle_port")
			if(!is_pilot || (!internal_tank && !connected_port))
				return
			if(connected_port)
				disconnect_from_port()
			else
				connect_to_port()
			. = TRUE

		if("toggle_lock")
			if(!is_pilot)
				return
			lock_direction()
			. = TRUE

		if("eject")
			if(!is_pilot && !(state == STATE_BOLTSEXPOSED && get_dist(usr, src) <= 1))
				return
			if(is_pilot)
				eject()
			else
				go_out()
			. = TRUE

		if("radio_mic")
			if(!is_pilot || !radio)
				return
			radio.broadcasting = !radio.broadcasting
			. = TRUE

		if("radio_speaker")
			if(!is_pilot || !radio)
				return
			radio.listening = !radio.listening
			. = TRUE

		if("radio_subspace")
			if(!is_pilot || !radio)
				return
			radio.subspace_transmission = !radio.subspace_transmission
			. = TRUE

		if("radio_freq")
			if(!is_pilot || !radio)
				return
			var/new_frequency = radio.frequency + text2num(params["delta"])
			if(!radio.freerange || (radio.frequency < 1200 || radio.frequency > 1600))
				new_frequency = sanitize_frequency(new_frequency)
			radio.set_frequency(new_frequency)
			. = TRUE

		if("rename")
			if(!is_pilot)
				return
			var/newname = strip_html_properly(params["name"] || "")
			if(newname)
				newname = trim(newname)
			if(newname)
				name = copytext(newname, 1, MAX_NAME_LEN)
				log_message("Renamed to [name].")
			. = TRUE

		if("dna_lock")
			if(!is_pilot)
				return
			if(ishuman(occupant) && occupant.dna)
				dna = occupant.dna.unique_enzymes
				occupant_message("You feel a prick as the needle takes your DNA sample.")
			. = TRUE

		if("reset_dna")
			if(!is_pilot)
				return
			dna = null
			. = TRUE

		if("toggle_id_upload")
			if(!is_pilot)
				return
			add_req_access = !add_req_access
			. = TRUE

		if("toggle_maint_access")
			if(!is_pilot)
				return
			if(state)
				occupant_message("<span class='red'>Maintenance protocols in effect.</span>")
				return
			maint_access = !maint_access
			. = TRUE

		if("set_tank_valve")
			if(!is_pilot)
				return
			var/pressure = text2num(params["pressure"])
			if(!isnull(pressure))
				internal_tank_valve = min(max(pressure, 0), 1000)
			. = TRUE

		if("repair_control")
			if(!is_pilot)
				return
			occupant_message("Recalibrating coordination system.")
			log_message("Recalibration of coordination system started.")
			var/turf/T = loc
			if(!do_after(usr, src, 100))
				return TRUE
			if(T == loc)
				clearInternalDamage(MECHA_INT_CONTROL_LOST)
				occupant_message("<span class='notice'>Recalibration successful.</span>")
				log_message("Recalibration of coordination system finished with 0 errors.")
			else
				occupant_message("<span class='red'>Recalibration failed.</span>")
				log_message("Recalibration of coordination system failed with 1 error.",1)
			. = TRUE

		if("open_legacy")
			if(!is_pilot)
				return
			usr << browse(get_stats_html(), "window=exosuit")
			onclose(usr, "exosuit")
			. = TRUE
