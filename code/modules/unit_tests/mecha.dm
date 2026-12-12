/datum/unit_test/mecha_generator_button/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/generator/G = new(M)

	if(M.selected != G)
		fail("The generator did not become selected when attached.")
	M.selected = null

	G.activate()
	if(M.selected != G)
		fail("Pressing the generator's action button did not select it.")
	if(G.active)
		fail("Pressing the generator's action button toggled it on immediately instead of selecting it.")

	G.alt_action()
	if(!G.active)
		fail("Pressing the selected generator's action button did not turn it on.")
	G.alt_action()
	if(G.active)
		fail("Pressing the selected generator's action button again did not turn it off.")

	qdel(M)

/datum/unit_test/mecha_equipment_cooldown/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/generator/A = new(M)
	var/obj/item/mecha_parts/mecha_equipment/generator/B = new(M)

	A.start_cooldown()
	if(A.is_ready())
		fail("An equipment module reported ready immediately after starting its cooldown.")
	if(B.is_ready())
		fail("A second module of the same type bypassed the chassis cooldown.")
	if(M.get_equipment_cooldown(A.type) <= 0)
		fail("The chassis did not record a cooldown for the equipment type.")

	qdel(M)

/datum/unit_test/mecha_generator_critfail_deactivates/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/generator/G = new(M)
	G.fuel.amount = G.max_fuel / G.fuel.perunit
	G.alt_action()
	if(!G.active)
		fail("The generator did not switch on before the critfail.")
	var/datum/global_iterator/mecha_generator/iterator = G.pr_mech_generator
	//Force the critfail shutdown rather than relying on the reliability roll.
	iterator.critfail_shutdown(G)
	if(G.active)
		fail("The generator still reported active after critfailing, so the cockpit would keep offering Deactivate.")
	if(iterator.active())
		fail("The generator's iterator kept running after critfailing.")
	qdel(M)

/datum/unit_test/mecha_wormhole_lifetime_includes_cooldown/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/wormhole_generator/W = new(M)
	for(var/i in 1 to MECHA_RANDOM_TEST_SAMPLES)
		var/lifetime = W.get_wormhole_lifetime()
		if(lifetime < W.equip_cooldown + WORMHOLE_LIFETIME_MIN || lifetime > W.equip_cooldown + WORMHOLE_LIFETIME_MAX)
			fail("A wormhole lifetime of [lifetime] is outside the equip cooldown plus the base lifetime range.")
	qdel(M)

/// Captures the cockpit messages the mecha equipment sends: a mech with no
/// occupant drops them before they reach a mob.
/obj/mecha/medical/odysseus/unit_test_message_sink
	var/list/shown_messages = list()

/obj/mecha/medical/odysseus/unit_test_message_sink/occupant_message(message, prevent_spam = FALSE)
	shown_messages += message

/datum/unit_test/mecha_syringe_analysis_is_paced/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/medical/odysseus/unit_test_message_sink/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/S = new(M)
	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(T)
	// Not dupeable: reported at once and costs no cooldown. Then an already-known
	// reagent and two new ones: one cooldown each.
	B.reagents.add_reagent(COMNANOBOTS, 1)
	B.reagents.add_reagent(INAPROVALINE, 1)
	B.reagents.add_reagent(BICARIDINE, 1)
	B.reagents.add_reagent(KELOTANE, 1)
	S.analyze_reagents(B)
	if(length(M.shown_messages) != 2)
		fail("Expected the analysis header and the non-analysable failure at once, got [length(M.shown_messages)] messages.")
	else
		if(!findtext(M.shown_messages[1], "Analyzing reagents..."))
			fail("The first message was [M.shown_messages[1]].")
		if(!findtext(M.shown_messages[2], "Analysis of Combat Nanobots failed"))
			fail("The non-analysable reagent was not reported at once: [M.shown_messages[2]].")
	if(S.is_ready())
		fail("The syringe gun reported ready before the first analysable reagent's cooldown.")
	//Three analysable reagents (the known one plus the two new ones) cost three
	//cooldowns; the non-analysable one cost none.
	for(var/i in 1 to 3)
		if(M.get_equipment_cooldown(S.type) < S.equip_cooldown)
			fail("The analysis did not hold the gun for its full equip cooldown at step [i].")
		S.analyze_reagent_step()
		if(S.is_ready())
			fail("The syringe gun reported ready during analysis step [i].")
	var/list/expected = list(
		"Analyzing reagents...",
		"Analysis of Combat Nanobots failed",
		"Analysis of Inaprovaline failed",
		"Reagent analyzed, identified as Bicaridine",
		"Reagent analyzed, identified as Kelotane",
		"Analysis complete.",
	)
	if(length(M.shown_messages) != length(expected))
		fail("Expected [length(expected)] messages, got [length(M.shown_messages)]: [jointext(M.shown_messages, " | ")]")
	else
		for(var/i in 1 to length(expected))
			if(!findtext(M.shown_messages[i], expected[i]))
				fail("Message [i] was [M.shown_messages[i]], expected [expected[i]].")
	if(S.analysis_pending)
		fail("The analysis chain did not finish after three cooldowns.")
	//Simulate the last equip cooldown elapsing.
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	if(!S.is_ready())
		fail("The syringe gun stayed busy after the analysis chain finished.")
	qdel(B)
	qdel(M)

/datum/unit_test/mecha_syringe_analysis_abort_restores_ready/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/medical/odysseus/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/S = new(M)
	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(T)
	B.reagents.add_reagent(BICARIDINE, 1)
	B.reagents.add_reagent(KELOTANE, 1)
	S.analyze_reagents(B)
	S.analyze_reagent_step() //learns Bicaridine and starts the next cooldown
	if(!S.analysis_success)
		fail("The first analysable reagent was not learned.")
	qdel(B)
	//The scheduled step has come due; the beaker is gone.
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.analyze_reagent_step()
	if(!S.equip_ready)
		fail("The aborted analysis left the gun not ready.")
	if(S.cooldown_active)
		fail("The aborted analysis left the gun's cooldown flag set.")
	if(S.analysis_success)
		fail("The aborted analysis left the success flag set.")
	if(S.analysis_pending)
		fail("The aborted analysis left the chain pending.")
	if(!S.is_ready())
		fail("The gun is not ready after the aborted analysis.")
	qdel(M)

/datum/unit_test/mecha_collector_starts_inactive/start()
	var/obj/item/mecha_parts/mecha_equipment/tool/collector/C = new(locate(100, 100, 1))
	if(C.active)
		fail("The radiation collector module started with its switch on.")
	qdel(C)

/datum/unit_test/mecha_chassis_abilities_cast/start()
	var/turf/T = locate(100, 100, 1)
	var/mob/living/carbon/human/H = new(T)
	for(var/mech_type in list(
		/obj/mecha/combat/gygax,
		/obj/mecha/combat/durand,
		/obj/mecha/combat/phazon,
		/obj/mecha/combat/marauder,
	))
		var/obj/mecha/M = new mech_type(T)
		M.occupant = H
		if(!M.intrinsic_spells || !M.intrinsic_spells.len)
			fail("[M.type] has no chassis abilities to check.")
		for(var/spell/mech/S in M.intrinsic_spells)
			if(!S.cast_check(0, H))
				fail("[S.type] on [M.type] refused to cast for its pilot.")

		if(istype(M, /obj/mecha/combat/gygax))
			var/obj/mecha/combat/gygax/G = M
			var/spell/mech/gygax/overload/O = locate(/spell/mech/gygax/overload) in M.intrinsic_spells
			var/initial_step = G.step_in
			O.cast(list(H), H)
			if(!G.overload || G.step_in >= initial_step)
				fail("Gygax overload did not turn on and shorten the step time.")
			O.cast(list(H), H)
			if(G.overload || G.step_in != initial_step)
				fail("Gygax overload did not turn back off and restore the step time.")

		M.occupant = null
		qdel(M)

	//An ability that does belong to a module must still require that module to be fitted.
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/generator/G = new(M)
	M.occupant = H
	if(!G.linked_spell.cast_check(0, H))
		fail("A fitted module's ability stopped casting for its pilot.")
	G.detach(T)
	M.occupant = null
	qdel(G)
	qdel(M)
	qdel(H)

/datum/unit_test/mecha_detached_jetpack_switches_off/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/jetpack/J = new(M)
	J.turn_on()
	if(!J.active)
		fail("The jetpack did not switch on before it was detached.")
	J.detach(T)
	if(J.active)
		fail("A detached jetpack stayed switched on.")
	qdel(J)
	qdel(M)

/datum/unit_test/mecha_detached_cable_layer_switches_off/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/mecha/working/ripley/M2 = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/C = new(M)
	C.cable.amount = 5
	C.set_active(TRUE)
	C.detach()
	if(C.active)
		fail("A detached cable layer stayed switched on.")
	C.attach(M2)
	if(C.active)
		fail("A reattached cable layer came back switched on.")
	C.alt_action()
	if(!C.active)
		fail("A reattached cable layer could no longer be switched on.")
	qdel(C)
	qdel(M)
	qdel(M2)

/datum/unit_test/mecha_salvaged_relay_switches_off/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = new(M)
	R.set_active(TRUE)
	var/obj/effect/decal/mecha_wreckage/WR = new /obj/effect/decal/mecha_wreckage(T)
	WR.add_salvagable_equipment(R, 100)
	if(R.active)
		fail("A relay salvaged from a wreck stayed switched on.")
	//A relay that is off must not hand out its free charge to a mech with an empty cell.
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	M.cell.charge = 0
	if(M.get_charge())
		fail("A mech with an empty cell and an off relay reported [M.get_charge()] charge.")
	A.power_equip = power_equip
	R.detach()
	qdel(R)
	qdel(WR)
	qdel(M)

/datum/unit_test/mecha_relay_without_cell/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = new(M)
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	R.set_active(TRUE)
	QDEL_NULL(M.cell)
	if(!isnull(M.get_charge()))
		fail("A mech with an active relay and no cell reported [M.get_charge()] charge instead of none.")
	if(M.use_power(1))
		fail("A mech with no cell reported using power.")
	if(M.give_power(1))
		fail("A mech with no cell reported gaining power.")
	A.power_equip = power_equip
	qdel(M)

/datum/unit_test/mecha_relay_with_cell_overrides_charge/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = new(M)
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	R.set_active(TRUE)
	M.cell.charge = 0
	var/relay_charge = R.get_mecha_charge()
	if(isnull(relay_charge))
		fail("An active relay in a powered area reported no charge.")
	if(M.get_charge() != relay_charge)
		fail("A mech with an active relay used the cell's [M.cell.charge] instead of the relay's [relay_charge].")
	A.power_equip = power_equip
	qdel(M)

/// Captures the cockpit messages the mecha equipment sends.
/obj/mecha/working/ripley/unit_test_message_sink
	var/list/shown_messages = list()

/obj/mecha/working/ripley/unit_test_message_sink/occupant_message(message, prevent_spam = FALSE)
	shown_messages += message

/datum/unit_test/mecha_drill_timer/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/unit_test_message_sink/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = new(M)
	var/turf/W = get_step(T, NORTH).ChangeTurf(/turf/simulated/wall)
	D.action(W)
	if(findtext(M.shown_messages.Join(" "), "too durable to drill through"))
		fail("The drill reported before its cooldown elapsed.")
	if(D.is_ready())
		fail("The drill is ready while it is drilling.")
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	D.drill_undrillable_finished(W, M.loc)
	if(!findtext(M.shown_messages.Join(" "), "too durable to drill through"))
		fail("The drill did not report the durable wall after its cooldown.")
	if(!D.is_ready())
		fail("The drill is not ready after its cooldown.")
	var/mob/living/carbon/monkey/K = new(get_step(T, EAST))
	D.action(K)
	qdel(K)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	var/before = M.shown_messages.len
	D.drill_target_finished(K, M.loc, M.loc)
	if(M.shown_messages.len != before)
		fail("The drill reported for a target that went away.")
	if(!D.is_ready())
		fail("The drill is not ready after its target went away.")
	qdel(M)

/datum/unit_test/mecha_hydraulic_clamp_timer/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = new(M)
	var/obj/structure/closet/crate/O = new(get_step(T, NORTH))
	C.action(O)
	if(O in M.cargo)
		fail("The clamp loaded the crate before its cooldown.")
	if(C.is_ready())
		fail("The clamp is ready while it is loading.")
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(O, M.loc)
	if(!(O in M.cargo) || O.loc != M)
		fail("The clamp did not load the crate after its cooldown.")
	if(!C.is_ready())
		fail("The clamp is not ready after its cooldown.")
	var/obj/structure/closet/crate/O2 = new(get_step(T, SOUTH))
	C.action(O2)
	qdel(O2)
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(O2, M.loc)
	if(O2 in M.cargo)
		fail("The clamp loaded a crate that went away.")
	if(!C.is_ready())
		fail("The clamp is not ready after its target went away.")
	qdel(M)

/datum/unit_test/mecha_safety_clamp_timer/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/S = new(M)
	var/obj/structure/closet/crate/O = new(get_step(T, NORTH))
	S.action(O)
	if(O in M.cargo)
		fail("The safety clamp loaded the crate before its cooldown.")
	if(S.is_ready())
		fail("The safety clamp is ready while it is loading.")
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.safety_clamp_load_finished(O, M.loc)
	if(!(O in M.cargo) || O.loc != M)
		fail("The safety clamp did not load the crate after its cooldown.")
	if(!S.is_ready())
		fail("The safety clamp is not ready after its cooldown.")
	var/obj/structure/closet/crate/O2 = new(get_step(T, SOUTH))
	S.action(O2)
	qdel(O2)
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.safety_clamp_load_finished(O2, M.loc)
	if(O2 in M.cargo)
		fail("The safety clamp loaded a crate that went away.")
	if(!S.is_ready())
		fail("The safety clamp is not ready after its target went away.")
	qdel(M)

/datum/unit_test/mecha_jetpack_timer/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/jetpack/J = new(M)
	J.active = TRUE
	J.energy_drain = 0
	//The jetpack only works in space: clear the support around the mech.
	var/turf/S = get_step(T, WEST)
	for(var/turf/N in orange(1, S))
		N.ChangeTurf(/turf/space)
	S.ChangeTurf(/turf/space)
	M.forceMove(S)
	M.dir = WEST
	J.on_mech_domove(EAST)
	if(!J.wait)
		fail("The jetpack did not start its movement debounce.")
	if(J.action_checks())
		fail("The jetpack accepted another move while waiting.")
	J.jetpack_thrust_finished()
	if(J.wait)
		fail("The jetpack stayed on cooldown after the callback.")
	if(!J.action_checks())
		fail("The jetpack is not usable after its debounce.")
	M.dir = WEST
	J.on_mech_domove(EAST)
	J.detach()
	J.jetpack_thrust_finished()
	if(J.wait)
		fail("The detached jetpack stayed on cooldown.")
	qdel(M)

/datum/unit_test/mecha_extinguisher_timer/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/mk2/firefighter/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/E = new(M)
	E.reagents.clear_reagents()
	var/obj/structure/reagent_dispensers/watertank/W = new(get_step(T, NORTH))
	E.action(W)
	if(E.reagents.total_volume)
		fail("The extinguisher refilled before its cooldown.")
	if(E.is_ready())
		fail("The extinguisher is ready while it is refilling.")
	M.equipment_cooldowns["[E.type]"] = world.time - 1
	E.extinguisher_finished(W)
	if(!E.reagents.total_volume)
		fail("The extinguisher did not refill after its cooldown.")
	if(!E.is_ready())
		fail("The extinguisher is not ready after its cooldown.")
	E.reagents.clear_reagents()
	var/obj/structure/reagent_dispensers/watertank/W2 = new(get_step(T, SOUTH))
	E.action(W2)
	qdel(W2)
	M.equipment_cooldowns["[E.type]"] = world.time - 1
	E.extinguisher_finished(W2)
	if(E.reagents.total_volume)
		fail("The extinguisher refilled from a tank that went away.")
	if(!E.is_ready())
		fail("The extinguisher is not ready after its target went away.")
	qdel(M)

/datum/unit_test/mecha_scythe_timer/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/scythe/S = new(M)
	var/obj/machinery/portable_atmospherics/hydroponics/H = new(get_step(T, NORTH))
	S.action(H)
	if(QDELETED(H))
		fail("The scythe destroyed the tray before its cooldown.")
	if(S.is_ready())
		fail("The scythe is ready while it is swinging.")
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.scythe_tray_finished(H)
	if(!QDELETED(H))
		fail("The scythe did not destroy the tray after its cooldown.")
	if(!S.is_ready())
		fail("The scythe is not ready after its cooldown.")
	var/obj/machinery/portable_atmospherics/hydroponics/H2 = new(get_step(T, SOUTH))
	S.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.scythe_tray_finished(H2)
	if(!S.is_ready())
		fail("The scythe is not ready after its target went away.")
	qdel(M)

/datum/unit_test/mecha_abductor_timer/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/combat/roswell/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A = new(M)
	var/mob/living/carbon/human/H = new(T)
	A.action(H)
	if(A.occupant)
		fail("The abductor abducted the target before its cooldown.")
	if(A.is_ready())
		fail("The abductor is ready while it is abducting.")
	M.equipment_cooldowns["[A.type]"] = world.time - 1
	A.abductor_finished(H, M.loc, H.loc)
	if(A.occupant != H)
		fail("The abductor did not abduct the target after its cooldown.")
	if(!A.is_ready())
		fail("The abductor is not ready after its cooldown.")
	A.go_out()
	var/mob/living/carbon/human/H2 = new(T)
	A.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[A.type]"] = world.time - 1
	A.abductor_finished(H2, M.loc, M.loc)
	if(A.occupant)
		fail("The abductor abducted a target that went away.")
	if(!A.is_ready())
		fail("The abductor is not ready after its target went away.")
	qdel(M)

/datum/unit_test/mecha_jail_timer/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/combat/gygax/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/jail/J = new(M)
	var/mob/living/carbon/human/H = new(T)
	H.handcuffed = 1
	J.action(H)
	if(H.loc == J)
		fail("The jail loaded the prisoner before its cooldown.")
	if(J.is_ready())
		fail("The jail is ready while it is loading.")
	M.equipment_cooldowns["[J.type]"] = world.time - 1
	J.jail_load_finished(H, M.loc, H.loc)
	if(H.loc != J)
		fail("The jail did not load the prisoner after its cooldown.")
	if(!J.is_ready())
		fail("The jail is not ready after its cooldown.")
	var/mob/living/carbon/human/H2 = new(T)
	H2.handcuffed = 1
	J.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[J.type]"] = world.time - 1
	J.jail_load_finished(H2, M.loc, M.loc)
	if(!J.is_ready())
		fail("The jail is not ready after its target went away.")
	qdel(M)

/datum/unit_test/mecha_sleeper_timer/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/medical/odysseus/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/sleeper/S = new(M)
	var/mob/living/carbon/human/H = new(T)
	S.action(H)
	if(S.occupant)
		fail("The sleeper took the patient before its cooldown.")
	if(S.is_ready())
		fail("The sleeper is ready while it is loading.")
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.sleeper_load_finished(H, M.loc, H.loc)
	if(S.occupant != H)
		fail("The sleeper did not take the patient after its cooldown.")
	if(S.is_ready())
		fail("The sleeper is ready while it is occupied.")
	S.go_out()
	if(!S.is_ready())
		fail("The sleeper is not ready after ejecting.")
	var/mob/living/carbon/human/H2 = new(T)
	S.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.sleeper_load_finished(H2, M.loc, M.loc)
	if(S.occupant)
		fail("The sleeper took a patient that went away.")
	if(!S.is_ready())
		fail("The sleeper is not ready after its target went away.")
	qdel(M)
