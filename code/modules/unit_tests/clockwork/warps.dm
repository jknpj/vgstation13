/area/clockwork_warp_test
	name = "Clockwork Warp Test Area"

/mob/living/simple_animal/hostile/clockwork/warp_cap_lifter
/mob/living/simple_animal/hostile/clockwork/warp_cap_lifter/clockwork_growth_cap_lifted()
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
	for(var/list/entry in warp_turf_restores)
		var/turf/T = get_test_turf(entry[1], 0)
		if(T && T.loc != entry[2])
			T.set_area(entry[2])
	warp_turf_restores.Cut()
	for(var/area/A in warp_areas)
		if(A.clockwork_claim_disabled)
			for(var/obj/machinery/M in A.clockwork_claim_disabled)
				if(!QDELETED(M))
					M.enable_AI_control()
			A.clockwork_claim_disabled = null
		A.clockwork_claimed = FALSE
		A.clockwork_brass_fraction = null
		A.clockwork_brass_checked_at = 0
		clockwork_claimed_areas -= A
		clockwork_growth_counts -= A
	warp_areas.Cut()
	if(clockwork_claim_watcher && !clockwork_claimed_areas.len)
		processing_objects -= clockwork_claim_watcher
	for(var/datum/faction/clockwork/F in warp_event_factions)
		if(!QDELETED(F))
			F.unregister_event(/event/clockwork_area_claimed, src, nameof(src::on_claim_event()))
			F.unregister_event(/event/clockwork_brass_changed, src, nameof(src::on_brass_event()))
	warp_event_factions.Cut()
	for(var/datum/clockwork_stopped_moment/moment in clockwork_stopped_moments.Copy())
		if(!QDELETED(moment))
			moment.finish()
	claim_events.Cut()
	brass_events.Cut()

/datum/unit_test/clockwork_w0/warps/proc/on_claim_event(area/A, claimed)
	claim_events += list(list(A, claimed))

/datum/unit_test/clockwork_w0/warps/proc/on_brass_event(area/A)
	brass_events += A

/datum/unit_test/clockwork_w0/warps/proc/listen_claims(datum/faction/clockwork/faction)
	faction.register_event(/event/clockwork_area_claimed, src, nameof(src::on_claim_event()))
	faction.register_event(/event/clockwork_brass_changed, src, nameof(src::on_brass_event()))
	warp_event_factions += faction

/datum/unit_test/clockwork_w0/warps/proc/make_warp_area(count = 5)
	var/area/clockwork_warp_test/A = new /area/clockwork_warp_test()
	warp_areas += A
	for(var/i in 0 to count - 1)
		var/turf/T = get_test_turf(i, 0)
		warp_turf_restores += list(i, get_area(T))
		T.set_area(A)
	return A

/datum/unit_test/clockwork_w0/warps/proc/brass_turf(area/A, dx)
	var/turf/T = get_test_turf(dx, 0)
	T.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	T = get_test_turf(dx, 0)
	if(get_area(T) != A)
		T.set_area(A)
	return T

/datum/unit_test/clockwork_w0/warps/claim_threshold/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/A = make_warp_area(5)
	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, get_test_turf(0, 0))
	brass_turf(A, 1)
	brass_turf(A, 2)
	TEST_ASSERT(!is_clockwork_claimed(A), "An area below the brass threshold should not be claimed.")
	TEST_ASSERT_EQUAL(claim_events.len, 0, "A below-threshold area should not fire a claim event.")
	brass_turf(A, 3)
	INVOKE_EVENT(faction, /event/clockwork_structure_changed, "S" = obelisk, "built" = TRUE)
	TEST_ASSERT(is_clockwork_claimed(A), "An area at the brass threshold with a powered obelisk should be claimed.")
	TEST_ASSERT_EQUAL(claim_events.len, 1, "Claiming should fire exactly one event.")
	TEST_ASSERT(claim_events[1][1] == A, "The claim event should carry the area.")
	TEST_ASSERT_EQUAL(claim_events[1][2], TRUE, "The claim event should report claimed.")
	TEST_ASSERT(is_clockwork_claimed(A), "A claimed area should stay claimed.")
	TEST_ASSERT_EQUAL(claim_events.len, 1, "Rechecking a claimed area should not fire another event.")
	qdel(obelisk)
	INVOKE_EVENT(faction, /event/clockwork_structure_changed, "S" = get_test_turf(0, 0), "built" = FALSE)
	TEST_ASSERT(!is_clockwork_claimed(A), "An area without a powered machine should not stay claimed.")
	TEST_ASSERT_EQUAL(claim_events.len, 2, "Losing the claim should fire one event.")
	TEST_ASSERT_EQUAL(claim_events[2][2], FALSE, "The claim event should report unclaimed.")

/datum/unit_test/clockwork_w0/warps/claim_power/start()
	make_faction()
	var/area/A = make_warp_area(5)
	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, get_test_turf(0, 0))
	brass_turf(A, 1)
	brass_turf(A, 2)
	brass_turf(A, 3)
	var/power_equip = A.power_equip
	A.power_equip = 0
	TEST_ASSERT(!is_clockwork_claimed(A), "An unpowered area should not be claimed.")
	A.power_equip = power_equip
	TEST_ASSERT(is_clockwork_claimed(A), "A powered area at the threshold should be claimed.")
	qdel(obelisk)
	allocate(/obj/structure/clockwork/mania_motor, get_test_turf(0, 0))
	TEST_ASSERT(!is_clockwork_claimed(A), "A motor with no powered APC should not claim the area.")

/datum/unit_test/clockwork_w0/warps/claim_off_station/start()
	make_faction()
	var/area/A = make_warp_area(5)
	allocate(/obj/structure/clockwork/obelisk, get_test_turf(0, 0))
	brass_turf(A, 1)
	brass_turf(A, 2)
	brass_turf(A, 3)
	TEST_ASSERT(is_clockwork_claimed(A), "The station test area should start claimable.")
	var/old_z = map.zMainStation
	map.zMainStation = old_z + 1
	var/claimed_off_station = is_clockwork_claimed(A)
	map.zMainStation = old_z
	TEST_ASSERT(!claimed_off_station, "An area off the station z should not be claimed.")
	TEST_ASSERT(is_clockwork_claimed(A), "Moving the station z back should allow the claim again.")

/datum/unit_test/clockwork_w0/warps/dominion_machines/start()
	var/datum/faction/clockwork/faction = make_faction()
	listen_claims(faction)
	var/area/A = make_warp_area(5)
	allocate(/obj/structure/clockwork/obelisk, get_test_turf(0, 0))
	brass_turf(A, 1)
	brass_turf(A, 2)
	brass_turf(A, 3)
	var/turf/machine_turf = get_test_turf(4, 0)
	var/obj/machinery/plain_machine = allocate(/obj/machinery, machine_turf)
	var/obj/machinery/bypassed = allocate(/obj/machinery, machine_turf)
	bypassed.aicontrolbypass = TRUE
	var/obj/machinery/pre_disabled = allocate(/obj/machinery, machine_turf)
	pre_disabled.stat |= NOAICONTROL
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, machine_turf)
	TEST_ASSERT(is_clockwork_claimed(A), "The area should claim for the Dominion test.")
	TEST_ASSERT(plain_machine.stat & NOAICONTROL, "A claimed area should disable AI control of its machinery.")
	TEST_ASSERT(!(bypassed.stat & NOAICONTROL), "A machine with aicontrolbypass should be untouched.")
	TEST_ASSERT(pre_disabled.stat & NOAICONTROL, "A pre-disabled machine should stay disabled.")
	TEST_ASSERT_EQUAL(door.aiControlDisabled, 1, "A claimed area should disable AI control of its airlocks.")
	var/power_equip = A.power_equip
	A.power_equip = 0
	TEST_ASSERT(!is_clockwork_claimed(A), "Cutting area power should end the claim.")
	TEST_ASSERT(!(plain_machine.stat & NOAICONTROL), "Ending the claim should restore AI control only to machines it disabled.")
	TEST_ASSERT(!(bypassed.stat & NOAICONTROL), "The bypassed machine should remain untouched.")
	TEST_ASSERT(pre_disabled.stat & NOAICONTROL, "A machine disabled before the claim should stay disabled after it.")
	TEST_ASSERT_EQUAL(door.aiControlDisabled, 0, "Ending the claim should restore AI control of its airlocks.")
	TEST_ASSERT_EQUAL(claim_events.len, 2, "The claim and unclaim should each fire one event.")
	A.power_equip = power_equip

/datum/unit_test/clockwork_w0/warps/airlock_access/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/area/A = make_warp_area(5)
	allocate(/obj/structure/clockwork/obelisk, get_test_turf(0, 0))
	brass_turf(A, 1)
	brass_turf(A, 2)
	brass_turf(A, 3)
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, get_test_turf(4, 0))
	door.req_access = list(access_armory)
	var/mob/living/carbon/human/non_servant = make_human(get_test_turf(1, 0), "Warp Outsider", faction, FALSE)
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(2, 0), "Warp Servant", faction)
	TEST_ASSERT(is_clockwork_claimed(A), "The area should claim for the airlock test.")
	TEST_ASSERT(!door.allowed(non_servant), "A non-servant should not get claimed-area access.")
	TEST_ASSERT(door.allowed(servant), "A servant should open a plain airlock in a claimed area.")
	var/power_equip = A.power_equip
	A.power_equip = 0
	TEST_ASSERT(!is_clockwork_claimed(A), "Cutting area power should end the claim.")
	TEST_ASSERT(!door.allowed(servant), "A servant should lose claimed-area access when the claim ends.")
	A.power_equip = power_equip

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
	TEST_ASSERT_EQUAL(brass_events.len, 0, "An unchanged brass fraction should not fire a brass event.")
	brass_turf(A, 1)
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
	var/mob/living/carbon/human/logout_servant = make_servant(get_step(centre, SOUTH), "Moment Logout", faction)
	var/mob/living/simple_animal/hostile/clockwork/construct = allocate(/mob/living/simple_animal/hostile/clockwork, get_step(centre, WEST))
	var/mob/living/simple_animal/hostile/clockwork/deleted_construct = allocate(/mob/living/simple_animal/hostile/clockwork, get_step(get_step(centre, WEST), WEST))
	var/obj/item/weapon/pen/held = allocate(/obj/item/weapon/pen, get_step(centre, EAST))
	servant.put_in_hands(held)
	TEST_ASSERT(servant.is_holding_item(held), "The servant should hold the test item.")
	TEST_ASSERT(clockwork_stopped_moment(centre), "Stopped Moment should succeed with a valid centre.")
	TEST_ASSERT(servant.flags & TIMELESS, "Stopped Moment should make a servant timeless.")
	TEST_ASSERT(construct.flags & TIMELESS, "Stopped Moment should make a clockwork construct timeless.")
	TEST_ASSERT(logout_servant.flags & TIMELESS, "Stopped Moment should make a logging-out servant timeless.")
	TEST_ASSERT(deleted_construct.flags & TIMELESS, "Stopped Moment should make a deleted construct timeless.")
	TEST_ASSERT(pre_timeless.flags & TIMELESS, "Stopped Moment should keep an existing TIMELESS flag.")
	TEST_ASSERT(!(non_servant.flags & TIMELESS), "Stopped Moment should not make a non-servant timeless.")
	TEST_ASSERT(!(held.flags & TIMELESS), "Stopped Moment should not make a held item timeless.")
	TEST_ASSERT_EQUAL(clockwork_stopped_moments.len, 1, "Stopped Moment should track one active moment.")
	var/datum/clockwork_stopped_moment/moment = clockwork_stopped_moments[1]
	INVOKE_EVENT(logout_servant, /event/logout, "user" = logout_servant)
	TEST_ASSERT(!(logout_servant.flags & TIMELESS), "A granted mob that logs out should have TIMELESS restored.")
	qdel(deleted_construct)
	TEST_ASSERT(!(deleted_construct in moment.granted_timeless), "A destroyed granted mob should be removed from the active moment.")
	moment.finish()
	TEST_ASSERT(!(servant.flags & TIMELESS), "Ending Stopped Moment should clear TIMELESS from the servant.")
	TEST_ASSERT(!(construct.flags & TIMELESS), "Ending Stopped Moment should clear TIMELESS from the construct.")
	TEST_ASSERT(pre_timeless.flags & TIMELESS, "Ending Stopped Moment should restore a prior TIMELESS flag.")
	TEST_ASSERT(!(non_servant.flags & TIMELESS), "Ending Stopped Moment should not touch a non-servant.")
	TEST_ASSERT_EQUAL(clockwork_stopped_moments.len, 0, "Ending Stopped Moment should clear the active tracker.")
	pre_timeless.flags &= ~TIMELESS
