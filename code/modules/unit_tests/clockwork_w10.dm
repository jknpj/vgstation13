/datum/clockwork_w10_listener
	var/list/states = list()
	var/ratvar_awakens = 0
	var/last_state = null
	var/last_z = null

/datum/clockwork_w10_listener/proc/on_ark_state(state, z)
	states += state
	last_state = state
	last_z = z

/datum/clockwork_w10_listener/proc/on_ratvar_awakens()
	ratvar_awakens++

/datum/faction/clockwork/w10_test
/datum/faction/clockwork/w10_test/tier_unlocked(tier)
	return TRUE

/obj/structure/clockwork/obelisk/w10_test
/obj/structure/clockwork/obelisk/w10_test/invoker_weight()
	return CLOCK_MACHINE_INVOKER_WEIGHT

/area/shuttle/unit_test_w10
	name = "unit test clockwork shuttle"

/datum/unit_test/clockwork_w10
	abstract_type = /datum/unit_test/clockwork_w10
	var/list/test_factions = list()

/datum/unit_test/clockwork_w10/Destroy()
	if(ticker && ticker.mode)
		for(var/datum/faction/f in test_factions)
			ticker.mode.factions -= f
	cleanup_ark_state()
	cleanup_reebe()
	return ..()

/datum/unit_test/clockwork_w10/proc/make_faction(faction_type = /datum/faction/clockwork)
	var/datum/faction/clockwork/faction = allocate(faction_type)
	if(ticker && ticker.mode)
		ticker.mode.factions += faction
	test_factions += faction
	return faction

/datum/unit_test/clockwork_w10/proc/make_servant(turf/T, servant_name, datum/faction/clockwork/faction)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T || run_loc_bottom_left)
	H.mind = new /datum/mind(servant_name)
	H.mind.current = H
	var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, faction, CLOCKWORK_SERVANT)
	H.mind.antag_roles[CLOCKWORK_SERVANT] = R
	return H

/datum/unit_test/clockwork_w10/proc/give_slab(mob/living/carbon/human/H)
	var/obj/item/clockwork_slab/S = allocate(/obj/item/clockwork_slab, H.loc)
	H.put_in_hands(S)
	return S

/datum/unit_test/clockwork_w10/proc/cleanup_ark_state()
	if(clockwork_ark && !QDELETED(clockwork_ark))
		qdel(clockwork_ark)
	if(clockwork_ratvar && !QDELETED(clockwork_ratvar))
		qdel(clockwork_ratvar)
	if(clockwork_ratvar_round_end_timer)
		deltimer(clockwork_ratvar_round_end_timer)
		clockwork_ratvar_round_end_timer = null
	clockwork_ark = null
	clockwork_ratvar = null
	clockwork_ark_attempts = 0
	clockwork_ratvar_round_end_ready = FALSE
	clockwork_ark_stopped_moment_calls = 0

/datum/unit_test/clockwork_w10/proc/cleanup_reebe()
	if(reebe_station_rift)
		qdel(reebe_station_rift)
		reebe_station_rift = null
	if(reebe_city_rift)
		qdel(reebe_city_rift)
		reebe_city_rift = null
	if(reebe_landing_turf)
		var/turf/landing = reebe_landing_turf
		reebe_landing_turf = null
		var/datum/virtual_z/vz = landing.v
		if(vz)
			vz.remove(instant = TRUE)
	if(loaded_reebe)
		existing_dungeons -= loaded_reebe
		loaded_reebe = null
	reebe_vlevel = null

/datum/unit_test/clockwork_w10/ark_placement/start()
	make_faction()
	var/turf/T = get_test_centre()
	TEST_ASSERT_NOTNULL(clockwork_ark_location_refusal(T), "The Ark should need brass around it.")
	for(var/dx in -1 to 1)
		for(var/dy in -1 to 1)
			var/turf/B = locate(T.x + dx, T.y + dy, T.z)
			B.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	var/old_zcentcomm = map.zCentcomm
	map.zCentcomm = 0
	var/station_refusal = clockwork_ark_location_refusal(T)
	var/datum/virtual_z/vz = map.addVLevel(10)
	var/turf/asteroid_like = locate(vz.x_min + 5, vz.y_min + 5, vz.z())
	for(var/dx in -1 to 1)
		for(var/dy in -1 to 1)
			var/turf/B = locate(asteroid_like.x + dx, asteroid_like.y + dy, asteroid_like.z)
			B.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	var/asteroid_refusal = clockwork_ark_location_refusal(asteroid_like)
	var/datum/virtual_z/shuttle_vz = map.addVLevel(12)
	var/area/shuttle/unit_test_w10/shuttle_area = new()
	var/turf/shuttle_t = locate(shuttle_vz.x_min + 6, shuttle_vz.y_min + 6, shuttle_vz.z())
	shuttle_t.set_area(shuttle_area)
	var/datum/shuttle/test_shuttle = new(starting_area = shuttle_area)
	var/shuttle_on_shuttle = is_on_shuttle(shuttle_t)
	var/shuttle_refusal = clockwork_ark_location_refusal(shuttle_t)
	map.zCentcomm = T.z
	var/centcom_refusal = clockwork_ark_location_refusal(T)
	map.zCentcomm = old_zcentcomm
	qdel(test_shuttle)
	shuttle_vz.remove(instant = TRUE)
	vz.remove(instant = TRUE)
	TEST_ASSERT_NULL(station_refusal, "A brass-covered station tile should accept the Ark.")
	TEST_ASSERT_NULL(asteroid_refusal, "A brass-covered off-station tile should accept the Ark.")
	TEST_ASSERT(shuttle_on_shuttle, "The test shuttle turf should count as on a shuttle.")
	TEST_ASSERT_NOTNULL(shuttle_refusal, "The Ark should be refused on a shuttle.")
	TEST_ASSERT_NOTNULL(centcom_refusal, "The Ark should be refused on the CentCom z-level.")

/datum/unit_test/clockwork_w10/ark_needs_living_invokers/start()
	var/datum/faction/clockwork/w10_test/faction = make_faction(/datum/faction/clockwork/w10_test)
	var/turf/T = get_test_centre()
	for(var/dx in -1 to 1)
		for(var/dy in -1 to 1)
			var/turf/B = locate(T.x + dx, T.y + dy, T.z)
			B.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	for(var/id in CLOCK_COMPONENT_IDS)
		faction.add_components(id, 1)
	var/list/obelisk_spots = list(
		locate(T.x + 1, T.y + 1, T.z),
		locate(T.x - 1, T.y + 1, T.z),
		locate(T.x - 1, T.y - 1, T.z),
		locate(T.x + 1, T.y - 1, T.z),
	)
	for(var/turf/spot in obelisk_spots)
		allocate(/obj/structure/clockwork/obelisk/w10_test, spot)
	var/mob/living/carbon/human/first = make_servant(T, "First Servant", faction)
	var/obj/item/clockwork_slab/slab = give_slab(first)
	var/old_zcentcomm = map.zCentcomm
	map.zCentcomm = 0
	var/datum/clockwork_scripture/one_scripture = get_clockwork_scripture(CLOCK_SCRIPTURE_ARK_OF_THE_CLOCKWORK_JUSTICIAR)
	one_scripture.channel_time = 0
	one_scripture.invocation = null
	var/one_servant_result = one_scripture.recite(first, slab)
	var/one_servant_ark = get_clockwork_ark()
	make_servant(get_step(T, EAST), "Second Servant", faction)
	var/datum/clockwork_scripture/two_scripture = get_clockwork_scripture(CLOCK_SCRIPTURE_ARK_OF_THE_CLOCKWORK_JUSTICIAR)
	two_scripture.channel_time = 0
	two_scripture.invocation = null
	var/two_servant_result = two_scripture.recite(first, slab)
	var/obj/structure/clockwork/ark/spawned_ark = get_clockwork_ark()
	var/effort_count = clockwork_ark_attempts
	if(spawned_ark && !QDELETED(spawned_ark))
		qdel(spawned_ark)
	clockwork_ark_attempts = 0
	map.zCentcomm = old_zcentcomm
	TEST_ASSERT(!one_servant_result, "One living servant should not complete the Ark chorus with machines alone.")
	TEST_ASSERT_NULL(one_servant_ark, "The refused Ark recital should not create an Ark.")
	TEST_ASSERT(two_servant_result, "Two living servants beside weighted obelisks should recite the Ark.")
	TEST_ASSERT_NOTNULL(spawned_ark, "The successful Ark recital should create an Ark.")
	TEST_ASSERT_EQUAL(effort_count, 1, "Only the successful Ark recital should count an attempt.")

/datum/unit_test/clockwork_w10/ark_countdown_and_ratvar/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/datum/clockwork_w10_listener/listener = allocate(/datum/clockwork_w10_listener)
	faction.register_event(/event/clockwork_ark_state, listener, nameof(listener::on_ark_state()))
	faction.register_event(/event/clockwork_ratvar_awakens, listener, nameof(listener::on_ratvar_awakens()))
	var/datum/clockwork_scripture/ark_scripture = get_clockwork_scripture(CLOCK_SCRIPTURE_ARK_OF_THE_CLOCKWORK_JUSTICIAR)
	TEST_ASSERT_EQUAL(ark_scripture.invokers_required, CLOCK_ARK_INVOKERS, "The Ark should use the summed invoker weight requirement.")
	TEST_ASSERT_EQUAL(ark_scripture.min_living_invokers, CLOCK_ARK_MIN_LIVING_INVOKERS, "The Ark should require at least two living servants.")
	var/turf/T = get_test_centre()
	var/obj/structure/clockwork/ark/ark = allocate(/obj/structure/clockwork/ark, T)
	TEST_ASSERT_EQUAL(get_clockwork_ark(), ark, "The global Ark should be found by get_clockwork_ark().")
	TEST_ASSERT_EQUAL(ark.state, CLOCK_ARK_STATE_CHARGING, "A new Ark should be charging.")
	TEST_ASSERT(CLOCK_ARK_STATE_FORMING in listener.states, "The Ark should report its forming state.")
	TEST_ASSERT(CLOCK_ARK_STATE_CHARGING in listener.states, "The Ark should report its charging state.")
	TEST_ASSERT_EQUAL(listener.last_z, ark.z, "The Ark state event should carry the Ark z-level.")
	TEST_ASSERT_EQUAL(clockwork_ark_stopped_moment_calls, 1, "The countdown start should call the Stopped Moment stub once.")
	var/holomap_key = CLOCK_HOLOMAP_MARKER_ARK + "_\ref[ark]"
	TEST_ASSERT_NOTNULL(holomap_markers[holomap_key], "The Ark should register a holomap marker.")
	TEST_ASSERT_NOTNULL(ark.countdown_timer, "The Ark should schedule its countdown.")
	TEST_ASSERT_NOTNULL(ark.ping_timer, "The Ark should schedule its location pings.")
	var/countdown_left = timeleft(ark.countdown_timer)
	TEST_ASSERT(countdown_left > CLOCK_ARK_COUNTDOWN - 10 && countdown_left <= CLOCK_ARK_COUNTDOWN + 10, "The countdown should run for the configured duration.")
	var/ping_left = timeleft(ark.ping_timer)
	TEST_ASSERT(ping_left > CLOCK_ARK_BROADCAST_INTERVAL - 10 && ping_left <= CLOCK_ARK_BROADCAST_INTERVAL + 10, "The ping timer should use the broadcast interval.")
	ark.broadcast_ping()
	TEST_ASSERT_EQUAL(ark.ping_count, 1, "A ping should be counted.")
	ark.countdown_finished()
	TEST_ASSERT_EQUAL(ark.state, CLOCK_ARK_STATE_WAITING, "An unfed Ark should wait after the countdown.")
	TEST_ASSERT_NOTNULL(ark.ping_timer, "A waiting Ark should keep pinging.")
	ark.broadcast_ping()
	TEST_ASSERT_EQUAL(ark.ping_count, 2, "A waiting Ark should still ping.")
	for(var/id in CLOCK_COMPONENT_IDS)
		faction.add_components(id, 10)
	var/mob/living/carbon/human/servant = make_servant(T, "Feeder", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	var/datum/role/clockwork/servant/servant_role = servant.mind.GetRole(CLOCKWORK_SERVANT)
	servant_role.slab = slab
	ark.attack_hand(servant)
	TEST_ASSERT(ark.fed, "A servant with enough components should feed the Ark.")
	TEST_ASSERT_EQUAL(ark.state, CLOCK_ARK_STATE_COMPLETE, "Feeding a waiting Ark should complete it.")
	TEST_ASSERT_EQUAL(clockwork_ark_stopped_moment_calls, 1, "Later Ark steps should not call the Stopped Moment stub again.")
	TEST_ASSERT_EQUAL(listener.ratvar_awakens, 1, "Completing the Ark should invoke the Ratvar event.")
	TEST_ASSERT_EQUAL(faction.stage, FACTION_VICTORY, "Completing the Ark should mark the faction victorious.")
	TEST_ASSERT_NOTNULL(clockwork_ratvar, "Completing the Ark should bring Ratvar.")
	TEST_ASSERT(CLOCK_ARK_STATE_COMPLETE in listener.states, "The Ark should report its complete state.")
	TEST_ASSERT_NULL(faction.emergency_shuttle_lockdown, "The Ark must not lock the shuttle.")
	TEST_ASSERT_NOTNULL(clockwork_ratvar_round_end_timer, "The Ark should schedule the round end globally.")
	var/round_left = timeleft(clockwork_ratvar_round_end_timer)
	TEST_ASSERT(round_left > CLOCK_RATVAR_ROUNDEND_DELAY - 10 && round_left <= CLOCK_RATVAR_ROUNDEND_DELAY + 10, "The round end delay should match its define.")
	TEST_ASSERT(!clockwork_ratvar_round_end_ready, "The round end should wait for its delay.")
	deltimer(clockwork_ratvar_round_end_timer)
	clockwork_ratvar_round_end_timer = null
	clockwork_round_end_manager.finish()
	TEST_ASSERT(clockwork_ratvar_round_end_ready, "Finishing the delay should let the round end.")

/datum/unit_test/clockwork_w10/ark_completion_without_faction/start()
	if(ticker && ticker.mode)
		for(var/datum/faction/clockwork/f in ticker.mode.factions)
			ticker.mode.factions -= f
	var/obj/structure/clockwork/ark/ark = allocate(/obj/structure/clockwork/ark, get_test_centre())
	ark.fed = TRUE
	ark.complete_ark()
	TEST_ASSERT_EQUAL(ark.state, CLOCK_ARK_STATE_COMPLETE, "The Ark should complete without a faction.")
	TEST_ASSERT_NOTNULL(clockwork_ratvar, "Ratvar should arrive even without a faction.")
	TEST_ASSERT_NOTNULL(clockwork_ratvar_round_end_timer, "The round end timer should be scheduled even without a faction.")
	deltimer(clockwork_ratvar_round_end_timer)
	clockwork_ratvar_round_end_timer = null
	clockwork_round_end_manager.finish()
	TEST_ASSERT(clockwork_ratvar_round_end_ready, "The global round end should still arm without a faction.")

/datum/unit_test/clockwork_w10/ark_destroyed/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/datum/clockwork_w10_listener/listener = allocate(/datum/clockwork_w10_listener)
	faction.register_event(/event/clockwork_ark_state, listener, nameof(listener::on_ark_state()))
	var/obj/structure/clockwork/ark/ark = allocate(/obj/structure/clockwork/ark, get_test_centre())
	var/holomap_key = CLOCK_HOLOMAP_MARKER_ARK + "_\ref[ark]"
	TEST_ASSERT_NOTNULL(holomap_markers[holomap_key], "The Ark should have a holomap marker before destruction.")
	ark.take_damage(CLOCK_ARK_HEALTH)
	TEST_ASSERT_NULL(holomap_markers[holomap_key], "Destroying the Ark should remove its holomap marker.")
	TEST_ASSERT_EQUAL(faction.stage, FACTION_DEFEATED, "Destroying the Ark should defeat the faction.")
	TEST_ASSERT(CLOCK_ARK_STATE_DESTROYED in listener.states, "The Ark should report its destroyed state.")
	TEST_ASSERT_NULL(faction.emergency_shuttle_lockdown, "Destroying the Ark must not lock the shuttle.")
	TEST_ASSERT_NULL(clockwork_ark, "The destroyed Ark should clear the global reference.")

/datum/unit_test/clockwork_w10/ark_deleted/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/datum/clockwork_w10_listener/listener = allocate(/datum/clockwork_w10_listener)
	faction.register_event(/event/clockwork_ark_state, listener, nameof(listener::on_ark_state()))
	var/obj/structure/clockwork/ark/ark = allocate(/obj/structure/clockwork/ark, get_test_centre())
	qdel(ark)
	TEST_ASSERT_EQUAL(faction.stage, FACTION_DEFEATED, "Deleting the Ark before completion should defeat the faction.")
	TEST_ASSERT(CLOCK_ARK_STATE_DESTROYED in listener.states, "Deleting the Ark should report its destroyed state.")
	TEST_ASSERT_NULL(clockwork_ark, "The deleted Ark should clear the global reference.")

/datum/unit_test/clockwork_w10/ark_duplicate_refused/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/obj/structure/clockwork/ark/first = allocate(/obj/structure/clockwork/ark, get_test_centre())
	var/obj/structure/clockwork/ark/second = allocate(/obj/structure/clockwork/ark, get_step(get_test_centre(), EAST))
	TEST_ASSERT(QDELETED(second), "A second Ark should be refused and deleted.")
	TEST_ASSERT_EQUAL(get_clockwork_ark(), first, "The first Ark should remain the active Ark.")
	TEST_ASSERT_NOTEQUAL(faction.stage, FACTION_DEFEATED, "A refused duplicate Ark should not defeat the faction.")

/datum/unit_test/clockwork_w10/round_end_callback/start()
	var/callback/C = new /callback(clockwork_round_end_manager, TYPE_PROC_REF(/datum/clockwork_round_end, finish))
	C.invoke()
	TEST_ASSERT(clockwork_ratvar_round_end_ready, "The global round-end callback should arm the round end.")

/datum/unit_test/clockwork_w10/ark_stopped_moment_once/start()
	var/obj/structure/clockwork/ark/ark = allocate(/obj/structure/clockwork/ark, get_test_centre())
	TEST_ASSERT_EQUAL(clockwork_ark_stopped_moment_calls, 1, "Creating the Ark should invoke the Stopped Moment stub once.")
	ark.countdown_finished()
	TEST_ASSERT_EQUAL(clockwork_ark_stopped_moment_calls, 1, "The countdown completing should not invoke the Stopped Moment stub again.")
	ark.complete_ark()
	TEST_ASSERT_EQUAL(clockwork_ark_stopped_moment_calls, 1, "Completing the Ark should not invoke the Stopped Moment stub again.")

/datum/unit_test/clockwork_w10/ratvar_spread_and_roaming/start()
	make_faction()
	var/turf/center = get_test_centre()
	var/obj/structure/clockwork/ratvar/ratvar = allocate(/obj/structure/clockwork/ratvar, center)
	TEST_ASSERT_NOTNULL(ratvar.spread_turfs, "Ratvar should prepare a brass spread.")
	TEST_ASSERT(length(ratvar.spread_turfs) > 1, "The brass spread should cover more than one turf.")
	ratvar.spread_step()
	TEST_ASSERT(ratvar.spread_cursor > 1, "A spread step should advance the spiral.")
	TEST_ASSERT(istype(center, /turf/simulated/floor/mineral/clockwork), "The spread should brass its first turfs.")
	var/turf/before = get_turf(ratvar)
	ratvar.process()
	TEST_ASSERT(get_turf(ratvar) != before, "Ratvar should roam when processing.")

/datum/unit_test/clockwork_w10/ratvar_clash/start()
	make_faction()
	var/turf/center = get_test_centre()
	var/obj/structure/clockwork/ratvar/ratvar = allocate(/obj/structure/clockwork/ratvar, center)
	var/obj/machinery/singularity/narsie/narsie = allocate(/obj/machinery/singularity/narsie, center)
	TEST_ASSERT(narsie in narsie_list, "The test Nar-Sie should be active.")
	ratvar.cultify()
	TEST_ASSERT(QDELETED(narsie), "Ratvar should win the clash with no living blood cultists.")
	TEST_ASSERT(!QDELETED(ratvar), "Ratvar should survive a clash it wins.")
	TEST_ASSERT(!(narsie in narsie_list), "The defeated Nar-Sie should leave the narsie list.")

/datum/unit_test/clockwork_w10/reebe/start()
	make_faction()
	var/turf/anchor = get_test_centre()
	var/obj/effect/clockwork/celestial_rift/station_rift = open_reebe(anchor)
	TEST_ASSERT_NOTNULL(station_rift, "Opening Reebe should return the station rift.")
	TEST_ASSERT(reebe_is_open(), "Reebe should be open after open_reebe().")
	TEST_ASSERT_NULL(open_reebe(anchor), "Reebe should load only once per round.")
	TEST_ASSERT_NOTNULL(reebe_landing_turf, "Reebe should have a landing turf.")
	TEST_ASSERT(is_reebe(reebe_landing_turf), "The landing turf should be on the Reebe vlevel.")
	TEST_ASSERT(!is_reebe(anchor), "The station should not be the Reebe vlevel.")
	var/datum/virtual_z/other_vz = map.addVLevel(10)
	var/turf/other_turf = locate(other_vz.x_min + 5, other_vz.y_min + 5, other_vz.z())
	var/other_is_reebe = is_reebe(other_turf)
	other_vz.remove(instant = TRUE)
	TEST_ASSERT(!other_is_reebe, "Another vlevel should not count as Reebe.")
	TEST_ASSERT_EQUAL(station_rift.linked_rift, reebe_city_rift, "The station rift should link to the Reebe rift.")
	TEST_ASSERT_EQUAL(reebe_city_rift.linked_rift, station_rift, "The Reebe rift should link back to the station rift.")
	TEST_ASSERT_EQUAL(get_reebe_arrival_turf(), reebe_city_rift.arrival_turf, "Abscond should arrive at the Reebe rift's arrival turf.")
	var/obj/item/projectile/proj = allocate(/obj/item/projectile, anchor)
	station_rift.Crossed(proj)
	TEST_ASSERT_EQUAL(proj.z, anchor.z, "Projectiles should cross the rift without teleporting.")
	var/mob/dead/observer/ghost = allocate(/mob/dead/observer, anchor)
	station_rift.Crossed(ghost)
	TEST_ASSERT_EQUAL(ghost.z, anchor.z, "Observers should cross the rift without teleporting.")
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, anchor)
	station_rift.Crossed(M)
	TEST_ASSERT(is_reebe(M), "Crossing the station rift should take the mob to Reebe.")
	TEST_ASSERT_EQUAL(M.loc, reebe_city_rift.arrival_turf, "The mob should land at the Reebe rift's arrival turf.")
	reebe_city_rift.Crossed(M)
	TEST_ASSERT_EQUAL(M.z, anchor.z, "Crossing the Reebe rift should return the mob to the station z-level.")
	TEST_ASSERT_EQUAL(M.loc, station_rift.arrival_turf, "The mob should land at the station rift's arrival turf.")
	TEST_ASSERT_NOTNULL(clockwork_ark_location_refusal(reebe_landing_turf), "The Ark should be refused on Reebe.")
	TEST_ASSERT(!clockwork_cv_location_valid(reebe_landing_turf), "Nothing on Reebe should count for CV or production.")
	TEST_ASSERT_NOTEQUAL(reebe_landing_turf.z, map.zMainStation, "Reebe should not be the station z-level.")


