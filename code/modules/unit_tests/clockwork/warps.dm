/area/clockwork_warp_test
	name = "Clockwork Warp Test Area"

/mob/living/simple_animal/hostile/clockwork/warp_cap_lifter
/mob/living/simple_animal/hostile/clockwork/warp_cap_lifter/clockwork_growth_cap_lifted()
	return TRUE

/obj/machinery/warp_test_machine
	var/ai_touched = FALSE

/obj/machinery/warp_test_machine/attack_hand(mob/user, var/ignore_brain_damage = 0)
	ai_touched = TRUE
	return TRUE

/datum/unit_test/clockwork_w0/warps
	abstract_type = /datum/unit_test/clockwork_w0/warps
	var/list/warp_areas = list()
	var/list/warp_turf_restores = list()
	var/list/warp_event_factions = list()
	var/list/claim_events = list()
	var/list/brass_events = list()

/datum/unit_test/clockwork_w0/warps/Destroy()
	cleanup_warps()
	return ..()

/datum/unit_test/clockwork_w0/warps/proc/cleanup_warps()
	clockwork_claim_shutdown()
	for(var/list/entry in warp_turf_restores)
		var/turf/T = get_test_turf(entry[1], entry[2])
		if(T && T.loc != entry[3])
			T.set_area(entry[3])
	warp_turf_restores.Cut()
	for(var/area/A in warp_areas)
		if(A.area_turfs)
			for(var/turf/T in A.area_turfs)
				T.clockwork_brass_counted = null
		A.clockwork_claim_initialized = FALSE
		A.clockwork_tracked = FALSE
		A.clockwork_brass_turfs = 0
		A.clockwork_total_turfs = 0
		A.clockwork_brass_fraction = 0
		A.clockwork_brass_announced_fraction = 0
		A.clockwork_claimed = FALSE
		A.clockwork_claim_disabled = null
		clockwork_claimed_areas -= A
		clockwork_tracked_areas -= A
		clockwork_growth_counts -= A
	warp_areas.Cut()
	for(var/datum/faction/clockwork/F in warp_event_factions)
		if(!QDELETED(F))
			F.unregister_event(/event/clockwork_area_claimed, src, nameof(src::on_claim_event()))
			F.unregister_event(/event/clockwork_brass_changed, src, nameof(src::on_brass_event()))
	warp_event_factions.Cut()
	for(var/datum/clockwork_stopped_moment/moment in clockwork_stopped_moments.Copy())
		if(!QDELETED(moment))
			moment.finish()
	clockwork_timeless_grants.Cut()
	claim_events.Cut()
	brass_events.Cut()

/datum/unit_test/clockwork_w0/warps/proc/on_claim_event(area/A, claimed)
	claim_events += list(list(A, claimed))

/datum/unit_test/clockwork_w0/warps/proc/on_brass_event(area/A)
	brass_events += A

/datum/unit_test/clockwork_w0/warps/proc/listen_claims(datum/faction/clockwork/faction)
	clockwork_claim_setup(faction)
	faction.register_event(/event/clockwork_area_claimed, src, nameof(src::on_claim_event()))
	faction.register_event(/event/clockwork_brass_changed, src, nameof(src::on_brass_event()))
	warp_event_factions += faction

/datum/unit_test/clockwork_w0/warps/proc/warp_slot(slot)
	return list(slot % 9, floor(slot / 9))

/datum/unit_test/clockwork_w0/warps/proc/make_warp_area(count = 5)
	var/area/clockwork_warp_test/A = new /area/clockwork_warp_test()
	warp_areas += A
	for(var/i in 0 to count - 1)
		var/list/pos = warp_slot(i)
		var/turf/T = get_test_turf(pos[1], pos[2])
		warp_turf_restores += list(pos[1], pos[2], get_area(T))
		T.set_area(A)
	return A

/datum/unit_test/clockwork_w0/warps/proc/turf_for_slot(area/A, slot)
	var/list/pos = warp_slot(slot)
	var/turf/T = get_test_turf(pos[1], pos[2])
	if(get_area(T) != A)
		T.set_area(A)
	return T

/datum/unit_test/clockwork_w0/warps/proc/brass_turf(area/A, slot)
	var/list/pos = warp_slot(slot)
	var/turf/T = get_test_turf(pos[1], pos[2])
	T.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	T = get_test_turf(pos[1], pos[2])
	if(get_area(T) != A)
		T.set_area(A)
	return T

/datum/unit_test/clockwork_w0/warps/proc/normal_turf(area/A, slot)
	var/list/pos = warp_slot(slot)
	var/turf/T = get_test_turf(pos[1], pos[2])
	T.ChangeTurf(/turf/simulated/floor)
	T = get_test_turf(pos[1], pos[2])
	if(get_area(T) != A)
		T.set_area(A)
	return T

/datum/unit_test/clockwork_w0/warps/proc/make_apc(area/A, slot)
	var/turf/T = turf_for_slot(A, slot)
	var/obj/machinery/power/apc/APC = allocate(/obj/machinery/power/apc, T)
	if(!APC.cell)
		APC.cell = allocate(/obj/item/weapon/cell, T)
	APC.cell.charge = 1000
	APC.operating = TRUE
	APC.equipment = 3
	APC.lighting = 3
	APC.environ = 3
	A.areaapc = APC
	APC.update()
	return APC

/datum/unit_test/clockwork_w0/warps/proc/place_claimer(area/A, slot, datum/faction/clockwork/faction)
	var/turf/T = turf_for_slot(A, slot)
	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, T)
	INVOKE_EVENT(faction, /event/clockwork_structure_changed, "S" = obelisk, "built" = TRUE)
	return obelisk

/datum/unit_test/clockwork_w0/warps/proc/make_ai(turf/T, datum/faction/clockwork/faction, servant = FALSE, name = "Warp AI")
	var/mob/living/silicon/ai/A = allocate(/mob/living/silicon/ai, T, null, null, TRUE)
	A.mind = new /datum/mind(name)
	A.mind.current = A
	if(servant)
		var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, faction, CLOCKWORK_SERVANT)
		A.mind.antag_roles[CLOCKWORK_SERVANT] = R
	return A

/datum/unit_test/clockwork_w0/warps/proc/make_robot(turf/T, datum/faction/clockwork/faction, servant = FALSE, name = "Warp Borg")
	var/mob/living/silicon/robot/R = allocate(/mob/living/silicon/robot, T)
	R.mind = new /datum/mind(name)
	R.mind.current = R
	if(servant)
		var/datum/role/clockwork/servant/role = allocate(/datum/role/clockwork/servant, null, faction, CLOCKWORK_SERVANT)
		R.mind.antag_roles[CLOCKWORK_SERVANT] = role
	return R

/datum/unit_test/clockwork_w0/warps/proc/make_warp_area_slots(list/slots)
	var/area/clockwork_warp_test/A = new /area/clockwork_warp_test()
	warp_areas += A
	for(var/slot in slots)
		var/list/pos = warp_slot(slot)
		var/turf/T = get_test_turf(pos[1], pos[2])
		warp_turf_restores += list(pos[1], pos[2], get_area(T))
		T.set_area(A)
	return A

/datum/unit_test/clockwork_w0/warps/claim_listener/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/A = make_warp_area(5)
	make_apc(A, 4)
	brass_turf(A, 1)
	brass_turf(A, 2)
	brass_turf(A, 3)
	TEST_ASSERT(!is_clockwork_claimed(A), "An area without a claim source should not be claimed.")
	TEST_ASSERT_EQUAL(claim_events.len, 0, "An unclaimed area should not fire a claim event.")
	var/obj/structure/clockwork/obelisk/obelisk = place_claimer(A, 0, faction)
	TEST_ASSERT(is_clockwork_claimed(A), "The structure event should claim the area without a query.")
	TEST_ASSERT_EQUAL(claim_events.len, 1, "Claiming should fire exactly one event.")
	TEST_ASSERT(claim_events[1][1] == A, "The claim event should carry the area.")
	TEST_ASSERT_EQUAL(claim_events[1][2], TRUE, "The claim event should report claimed.")
	INVOKE_EVENT(faction, /event/clockwork_structure_changed, "S" = obelisk, "built" = TRUE)
	TEST_ASSERT_EQUAL(claim_events.len, 1, "A repeated structure event should not fire another claim event.")
	INVOKE_EVENT(faction, /event/clockwork_structure_changed, "S" = obelisk, "built" = FALSE)
	TEST_ASSERT(!is_clockwork_claimed(A), "Destroying the claim source should end the claim.")
	qdel(obelisk)
	TEST_ASSERT_EQUAL(claim_events.len, 2, "Losing the claim should fire one event.")
	TEST_ASSERT_EQUAL(claim_events[2][2], FALSE, "The claim event should report unclaimed.")

/datum/unit_test/clockwork_w0/warps/claim_hysteresis/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/A = make_warp_area(20)
	make_apc(A, 18)
	for(var/i in 0 to 11)
		brass_turf(A, i)
	place_claimer(A, 19, faction)
	TEST_ASSERT(is_clockwork_claimed(A), "An area at the threshold should be claimed.")
	normal_turf(A, 11)
	TEST_ASSERT(is_clockwork_claimed(A), "An area slightly below the threshold should stay claimed.")
	normal_turf(A, 10)
	TEST_ASSERT(!is_clockwork_claimed(A), "An area below the unclaim threshold should be released.")

/datum/unit_test/clockwork_w0/warps/claim_apc_power/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/A = make_warp_area(5)
	var/obj/machinery/power/apc/APC = make_apc(A, 4)
	brass_turf(A, 1)
	brass_turf(A, 2)
	brass_turf(A, 3)
	place_claimer(A, 0, faction)
	TEST_ASSERT(is_clockwork_claimed(A), "A powered area at the threshold should be claimed.")
	TEST_ASSERT(APC.stat & NOAICONTROL, "The area APC should be locked from AI control.")
	APC.toggle_breaker()
	TEST_ASSERT(!is_clockwork_claimed(A), "Cutting the APC should release the claim.")
	TEST_ASSERT(!(APC.stat & NOAICONTROL), "Cutting the APC should restore AI control to the APC.")
	TEST_ASSERT_EQUAL(claim_events.len, 2, "The claim and release should fire one event each.")
	APC.toggle_breaker()
	TEST_ASSERT(is_clockwork_claimed(A), "Restoring the APC should claim the area again.")
	TEST_ASSERT_EQUAL(claim_events.len, 3, "Restoring the APC should fire one more claim event.")

/datum/unit_test/clockwork_w0/warps/claim_off_station/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/A = make_warp_area(5)
	make_apc(A, 4)
	brass_turf(A, 1)
	brass_turf(A, 2)
	brass_turf(A, 3)
	var/obj/structure/clockwork/obelisk/obelisk = place_claimer(A, 0, faction)
	TEST_ASSERT(is_clockwork_claimed(A), "The station test area should start claimable.")
	var/old_z = map.zMainStation
	map.zMainStation = old_z + 1
	INVOKE_EVENT(faction, /event/clockwork_structure_changed, "S" = obelisk, "built" = TRUE)
	TEST_ASSERT(!is_clockwork_claimed(A), "An area off the station z should not be claimed.")
	map.zMainStation = old_z
	INVOKE_EVENT(faction, /event/clockwork_structure_changed, "S" = obelisk, "built" = TRUE)
	TEST_ASSERT(is_clockwork_claimed(A), "Moving the station z back should allow the claim again.")

/datum/unit_test/clockwork_w0/warps/dominion_machines/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/A = make_warp_area(5)
	make_apc(A, 4)
	brass_turf(A, 1)
	brass_turf(A, 2)
	brass_turf(A, 3)
	var/turf/machine_turf = get_test_turf(3, 0)
	var/obj/machinery/plain_machine = allocate(/obj/machinery, machine_turf)
	var/obj/machinery/bypassed = allocate(/obj/machinery, machine_turf)
	bypassed.aicontrolbypass = TRUE
	var/obj/machinery/pre_disabled = allocate(/obj/machinery, machine_turf)
	pre_disabled.stat |= NOAICONTROL
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, machine_turf)
	place_claimer(A, 0, faction)
	TEST_ASSERT(is_clockwork_claimed(A), "The area should claim for the Dominion test.")
	TEST_ASSERT(plain_machine.stat & NOAICONTROL, "A claimed area should disable AI control of its machinery.")
	TEST_ASSERT(!(bypassed.stat & NOAICONTROL), "A machine with aicontrolbypass should be untouched.")
	TEST_ASSERT(pre_disabled.stat & NOAICONTROL, "A pre-disabled machine should stay disabled.")
	TEST_ASSERT_EQUAL(door.aiControlDisabled, 1, "A claimed area should disable AI control of its airlocks.")
	var/obj/machinery/late_machine = allocate(/obj/machinery, machine_turf)
	clockwork_claim_process()
	TEST_ASSERT(late_machine.stat & NOAICONTROL, "A machine built during a claim should be locked.")
	late_machine.forceMove(get_test_turf(5, 1))
	clockwork_claim_process()
	TEST_ASSERT(!(late_machine.stat & NOAICONTROL), "A locked machine that leaves the claim should be released.")
	door.wires.wires_status |= AIRLOCK_WIRE_AI_CONTROL
	plain_machine.enable_AI_control(FALSE)
	var/obj/machinery/power/apc/APC = A.areaapc
	APC.toggle_breaker()
	TEST_ASSERT(!is_clockwork_claimed(A), "Cutting the APC should end the claim.")
	TEST_ASSERT(!(plain_machine.stat & NOAICONTROL), "A machine whose state changed should be left alone.")
	TEST_ASSERT(!(bypassed.stat & NOAICONTROL), "The bypassed machine should remain untouched.")
	TEST_ASSERT(pre_disabled.stat & NOAICONTROL, "A machine disabled before the claim should stay disabled after it.")
	TEST_ASSERT_EQUAL(door.aiControlDisabled, 1, "A machine with its AI-control wire cut during the claim should stay locked.")
	TEST_ASSERT_EQUAL(claim_events.len, 2, "The claim and unclaim should each fire one event.")
	APC.toggle_breaker()

/datum/unit_test/clockwork_w0/warps/airlock_access/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/A = make_warp_area(5)
	make_apc(A, 4)
	brass_turf(A, 1)
	brass_turf(A, 2)
	brass_turf(A, 3)
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, get_test_turf(3, 0))
	door.req_access = list(access_armory)
	var/mob/living/carbon/human/non_servant = make_human(get_test_turf(1, 0), "Warp Outsider", faction, FALSE)
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(2, 0), "Warp Servant", faction)
	TEST_ASSERT(!door.allowed(servant), "A servant should not get claimed-area access without a claim.")
	place_claimer(A, 0, faction)
	TEST_ASSERT(is_clockwork_claimed(A), "The area should claim for the airlock test.")
	TEST_ASSERT(!door.allowed(non_servant), "A non-servant should not get claimed-area access.")
	TEST_ASSERT(door.allowed(servant), "A servant should open a plain airlock in a claimed area.")
	var/obj/machinery/power/apc/APC = A.areaapc
	APC.toggle_breaker()
	TEST_ASSERT(!is_clockwork_claimed(A), "Cutting area power should end the claim.")
	TEST_ASSERT(!door.allowed(servant), "A servant should lose claimed-area access when the claim ends.")
	APC.toggle_breaker()

/datum/unit_test/clockwork_w0/warps/ai_lockout_exemption/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/A = make_warp_area(5)
	make_apc(A, 4)
	brass_turf(A, 1)
	brass_turf(A, 2)
	brass_turf(A, 3)
	var/turf/machine_turf = get_test_turf(3, 0)
	var/obj/machinery/warp_test_machine/machine = allocate(/obj/machinery/warp_test_machine, machine_turf)
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, machine_turf)
	place_claimer(A, 0, faction)
	TEST_ASSERT(is_clockwork_claimed(A), "The area should claim for the AI exemption test.")
	TEST_ASSERT(machine.stat & NOAICONTROL, "The claimed machine should be flagged locked.")
	TEST_ASSERT_EQUAL(door.aiControlDisabled, 1, "The claimed airlock should be flagged locked.")
	var/mob/living/silicon/ai/servant_ai = make_ai(get_test_turf(1, 0), faction, TRUE, "Servant AI")
	var/mob/living/silicon/ai/plain_ai = make_ai(get_test_turf(2, 0), faction, FALSE, "Plain AI")
	var/mob/living/silicon/robot/servant_borg = make_robot(get_test_turf(1, 0), faction, TRUE, "Servant Borg")
	var/mob/living/silicon/robot/plain_borg = make_robot(get_test_turf(2, 0), faction, FALSE, "Plain Borg")
	TEST_ASSERT(servant_ai.bypasses_clockwork_lockout(), "A servant AI should bypass the lockout.")
	TEST_ASSERT(!plain_ai.bypasses_clockwork_lockout(), "A non-servant AI should not bypass the lockout.")
	TEST_ASSERT(servant_borg.bypasses_clockwork_lockout(), "A servant cyborg should bypass the lockout.")
	TEST_ASSERT(!plain_borg.bypasses_clockwork_lockout(), "A non-servant cyborg should not bypass the lockout.")
	TEST_ASSERT(machine.clockwork_lockout_exempt(servant_ai), "A servant AI should be exempt on claimed machinery.")
	TEST_ASSERT(machine.clockwork_lockout_exempt(servant_borg), "A servant cyborg should be exempt on claimed machinery.")
	TEST_ASSERT(!machine.clockwork_lockout_exempt(plain_ai), "A non-servant AI should not be exempt.")
	TEST_ASSERT(!machine.clockwork_lockout_exempt(plain_borg), "A non-servant cyborg should not be exempt.")
	machine.attack_ai(plain_ai)
	TEST_ASSERT(!machine.ai_touched, "A non-servant AI should stay locked out of claimed machinery.")
	machine.attack_ai(servant_ai)
	TEST_ASSERT(machine.ai_touched, "A servant AI should keep control of claimed machinery.")
	TEST_ASSERT(machine.stat & NOAICONTROL, "The exemption should not clear the machine flag.")
	TEST_ASSERT(door.aiControlDisabled == 1, "The exemption should not clear the airlock flag.")
	TEST_ASSERT(!door.canAIControl(plain_ai), "A non-servant AI should stay locked out of claimed airlocks.")
	TEST_ASSERT(door.canAIControl(servant_ai), "A servant AI should keep control of claimed airlocks.")

/datum/unit_test/clockwork_w0/warps/airlock_both_sides_claimed/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/hall = make_warp_area_slots(list(36, 37, 38, 10, 11))
	var/area/armory = make_warp_area_slots(list(39, 40, 41, 42, 43))
	brass_turf(hall, 10)
	brass_turf(hall, 11)
	brass_turf(hall, 36)
	brass_turf(armory, 39)
	brass_turf(armory, 40)
	brass_turf(armory, 41)
	make_apc(hall, 37)
	place_claimer(hall, 36, faction)
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, get_test_turf(2, 4))
	door.req_access = list(access_armory)
	door.dir = EAST
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(1, 4), "Armory Servant", faction)
	var/mob/living/carbon/human/outsider = make_human(get_test_turf(0, 4), "Armory Outsider", faction, FALSE)
	TEST_ASSERT(is_clockwork_claimed(hall), "The hallway should be claimed.")
	TEST_ASSERT(!is_clockwork_claimed(armory), "The armory should not be claimed yet.")
	TEST_ASSERT(!door.allowed(servant), "A servant should not open the armory door while the armory side is unclaimed.")
	TEST_ASSERT(!door.allowed(outsider), "A non-servant should not open the armory door.")
	make_apc(armory, 42)
	place_claimer(armory, 43, faction)
	TEST_ASSERT(is_clockwork_claimed(armory), "The armory should claim once it has brass and a powered machine.")
	TEST_ASSERT(door.allowed(servant), "A servant should open the armory door when both sides are claimed.")
	TEST_ASSERT(!door.allowed(outsider), "A non-servant should still be refused by the armory door.")

/datum/unit_test/clockwork_w0/warps/claim_ai_hackback/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/A = make_warp_area(5)
	make_apc(A, 4)
	brass_turf(A, 1)
	brass_turf(A, 2)
	brass_turf(A, 3)
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, get_test_turf(2, 0))
	place_claimer(A, 0, faction)
	var/mob/living/silicon/ai/plain_ai = make_ai(get_test_turf(1, 0), faction, FALSE, "Hackback AI")
	TEST_ASSERT(is_clockwork_claimed(A), "The area should claim for the hack-back test.")
	TEST_ASSERT_EQUAL(door.aiControlDisabled, 1, "A claimed area should disable AI control of the door.")
	TEST_ASSERT(!door.canAIControl(plain_ai), "A non-servant AI should not have direct door control while claimed.")
	TEST_ASSERT(door.canAIHack(), "A non-servant AI should keep its vanilla hack-back on a claimed door.")
	TEST_ASSERT(!door.hackProof, "The plain door should still be hackable.")

/datum/unit_test/clockwork_w0/warps/growth_cap/start()
	var/area/A = make_warp_area(5)
	clockwork_growth_counts[A] = 0
	TEST_ASSERT(clockwork_growth_allowed(A), "An area below the growth cap should allow growth.")
	clockwork_growth_counts[A] = CLOCK_GROWTH_MAX_PER_AREA - 1
	clockwork_growth_record(A)
	TEST_ASSERT_EQUAL(clockwork_growth_counts[A], CLOCK_GROWTH_MAX_PER_AREA, "Recording growth should increment the area count.")
	TEST_ASSERT(!clockwork_growth_allowed(A), "An area at the growth cap should not allow growth.")
	var/mob/living/simple_animal/hostile/clockwork/warp_cap_lifter/lifter = allocate(/mob/living/simple_animal/hostile/clockwork/warp_cap_lifter, get_test_turf(0, 0))
	TEST_ASSERT(clockwork_growth_allowed(A), "A mob that lifts the cap should allow growth at the cap.")
	qdel(lifter)
	TEST_ASSERT(!clockwork_growth_allowed(A), "The growth cap should apply again when nothing lifts it.")

/datum/unit_test/clockwork_w0/warps/growth_brass_changed/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/A = make_warp_area(5)
	TEST_ASSERT(!is_clockwork_claimed(A), "An area with no brass should not be claimed.")
	brass_turf(A, 1)
	TEST_ASSERT_EQUAL(brass_events.len, 0, "A non-growth brass change should not fire the growth event.")
	clockwork_growth_record(A)
	TEST_ASSERT_EQUAL(brass_events.len, 1, "Growing brass should fire one brass change event.")
	TEST_ASSERT(brass_events[1] == A, "The brass change event should carry the area.")
	TEST_ASSERT_EQUAL(clockwork_growth_counts[A], 1, "Growth should be recorded once.")
	clockwork_growth_record(A)
	TEST_ASSERT_EQUAL(brass_events.len, 1, "Recording growth without a brass fraction change should not fire the event.")
	TEST_ASSERT_EQUAL(clockwork_growth_counts[A], 2, "Growth should be recorded again.")

/datum/unit_test/clockwork_w0/warps/stopped_moment/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/non_servant = make_human(centre, "Moment Outsider", faction, FALSE)
	var/mob/living/carbon/human/servant = make_servant(get_step(centre, EAST), "Moment Servant", faction)
	var/mob/living/carbon/human/pre_timeless = make_servant(get_step(centre, NORTH), "Moment Timeless", faction)
	pre_timeless.flags |= TIMELESS
	var/mob/living/simple_animal/hostile/clockwork/construct = allocate(/mob/living/simple_animal/hostile/clockwork, get_step(centre, WEST))
	var/obj/item/weapon/pen/held = allocate(/obj/item/weapon/pen, get_step(centre, SOUTH))
	servant.put_in_hands(held)
	var/obj/item/weapon/pen/thrown = allocate(/obj/item/weapon/pen, centre)
	TEST_ASSERT(servant.is_holding_item(held), "The servant should hold the test item.")
	TEST_ASSERT(clockwork_stopped_moment(centre), "Stopped Moment should succeed with a valid centre.")
	TEST_ASSERT(servant.flags & TIMELESS, "Stopped Moment should make a servant timeless.")
	TEST_ASSERT(construct.flags & TIMELESS, "Stopped Moment should make a clockwork construct timeless.")
	TEST_ASSERT(pre_timeless.flags & TIMELESS, "Stopped Moment should keep an existing TIMELESS flag.")
	TEST_ASSERT(!(non_servant.flags & TIMELESS), "Stopped Moment should not make a non-servant timeless.")
	TEST_ASSERT(!(held.flags & TIMELESS), "Stopped Moment should not make a held item timeless.")
	TEST_ASSERT_EQUAL(clockwork_stopped_moments.len, 1, "Stopped Moment should track one active moment.")
	sleep(world.tick_lag)
	TEST_ASSERT(!servant.timestopped, "The servant should not be frozen.")
	TEST_ASSERT(non_servant.timestopped, "The non-servant should actually be frozen by timestop.")
	TEST_ASSERT(thrown.timestopped, "A dropped item should actually be frozen by timestop.")
	var/datum/clockwork_stopped_moment/moment = clockwork_stopped_moments[1]
	moment.finish()
	TEST_ASSERT(!(servant.flags & TIMELESS), "Ending Stopped Moment should clear TIMELESS from the servant.")
	TEST_ASSERT(!(construct.flags & TIMELESS), "Ending Stopped Moment should clear TIMELESS from the construct.")
	TEST_ASSERT(pre_timeless.flags & TIMELESS, "Ending Stopped Moment should restore a prior TIMELESS flag.")
	TEST_ASSERT(!(non_servant.flags & TIMELESS), "Ending Stopped Moment should not touch a non-servant.")
	TEST_ASSERT_EQUAL(clockwork_stopped_moments.len, 0, "Ending Stopped Moment should clear the active tracker.")
	sleep(CLOCK_STOPPED_MOMENT_TIME + 3 * world.tick_lag)
	TEST_ASSERT(!non_servant.timestopped, "The non-servant should thaw after the real timestop ends.")
	TEST_ASSERT(!thrown.timestopped, "The dropped item should thaw after the real timestop ends.")
	pre_timeless.flags &= ~TIMELESS

/datum/unit_test/clockwork_w0/warps/stopped_moment_overlap/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/mob/living/carbon/human/servant = make_servant(get_test_centre(), "Overlap Servant", faction)
	var/datum/clockwork_stopped_moment/first = new(list(servant))
	var/datum/clockwork_stopped_moment/second = new(list(servant))
	TEST_ASSERT(servant.flags & TIMELESS, "The first moment should grant TIMELESS.")
	first.finish()
	TEST_ASSERT(servant.flags & TIMELESS, "The first moment must not strip TIMELESS while the second still needs it.")
	second.finish()
	TEST_ASSERT(!(servant.flags & TIMELESS), "The last moment should clear TIMELESS.")
