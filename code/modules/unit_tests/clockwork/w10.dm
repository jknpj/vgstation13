/datum/clockwork_w10_listener
	var/list/states = list()
	var/ratvar_awakens = 0

/datum/clockwork_w10_listener/proc/on_ark_state(state)
	states += state

/datum/clockwork_w10_listener/proc/on_ratvar_awakens()
	ratvar_awakens++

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

/datum/unit_test/clockwork_w10/proc/make_faction()
	var/datum/faction/clockwork/faction = allocate(/datum/faction/clockwork)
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

/datum/unit_test/clockwork_w10/proc/cleanup_ark_state()
	if(clockwork_ark && !QDELETED(clockwork_ark))
		qdel(clockwork_ark)
	if(clockwork_ratvar && !QDELETED(clockwork_ratvar))
		qdel(clockwork_ratvar)
	clockwork_ark = null
	clockwork_ratvar = null
	clockwork_ark_attempts = 0
	clockwork_ratvar_round_end_ready = FALSE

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

/datum/unit_test/clockwork_w10/ark_placement/start()
	make_faction()
	var/turf/T = get_test_centre()
	TEST_ASSERT_NOTNULL(clockwork_ark_location_refusal(T), "The Ark should need brass around it.")
	for(var/dx in -1 to 1)
		for(var/dy in -1 to 1)
			var/turf/B = locate(T.x + dx, T.y + dy, T.z)
			B.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	TEST_ASSERT_NULL(clockwork_ark_location_refusal(T), "A brass-covered station tile should accept the Ark.")
	var/area/old_area = get_area(T)
	T.set_area(new /area/shuttle/escape/station)
	var/shuttle_refusal = clockwork_ark_location_refusal(T)
	T.set_area(old_area)
	TEST_ASSERT_NOTNULL(shuttle_refusal, "The Ark should be refused on a shuttle.")
	var/datum/virtual_z/vz = map.addVLevel(10)
	var/turf/asteroid_like = locate(vz.x_min + 5, vz.y_min + 5, vz.z())
	for(var/dx in -1 to 1)
		for(var/dy in -1 to 1)
			var/turf/B = locate(asteroid_like.x + dx, asteroid_like.y + dy, asteroid_like.z)
			B.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	TEST_ASSERT_NOTEQUAL(asteroid_like.z, map.zMainStation, "The extra vlevel should be off the station z-level.")
	TEST_ASSERT_NULL(clockwork_ark_location_refusal(asteroid_like), "A brass-covered asteroid tile should accept the Ark.")
	var/old_zcentcomm = map.zCentcomm
	map.zCentcomm = asteroid_like.z
	var/centcom_refusal = clockwork_ark_location_refusal(asteroid_like)
	map.zCentcomm = old_zcentcomm
	TEST_ASSERT_NOTNULL(centcom_refusal, "The Ark should be refused on the CentCom z-level.")
	vz.remove(instant = TRUE)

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
	var/obj/item/clockwork_slab/slab = allocate(/obj/item/clockwork_slab, servant.loc)
	var/datum/role/clockwork/servant/servant_role = servant.mind.GetRole(CLOCKWORK_SERVANT)
	servant_role.slab = slab
	ark.attack_hand(servant)
	TEST_ASSERT(ark.fed, "A servant with enough components should feed the Ark.")
	TEST_ASSERT_EQUAL(ark.state, CLOCK_ARK_STATE_COMPLETE, "Feeding a waiting Ark should complete it.")
	TEST_ASSERT_EQUAL(listener.ratvar_awakens, 1, "Completing the Ark should invoke the Ratvar event.")
	TEST_ASSERT_EQUAL(faction.stage, FACTION_VICTORY, "Completing the Ark should mark the faction victorious.")
	TEST_ASSERT_NOTNULL(clockwork_ratvar, "Completing the Ark should bring Ratvar.")
	TEST_ASSERT(CLOCK_ARK_STATE_COMPLETE in listener.states, "The Ark should report its complete state.")
	TEST_ASSERT_NULL(faction.emergency_shuttle_lockdown, "The Ark must not lock the shuttle.")
	TEST_ASSERT_NOTNULL(ark.round_end_timer, "The Ark should schedule the round end.")
	var/round_left = timeleft(ark.round_end_timer)
	TEST_ASSERT(round_left > CLOCK_RATVAR_ROUNDEND_DELAY - 10 && round_left <= CLOCK_RATVAR_ROUNDEND_DELAY + 10, "The round end delay should match its define.")
	ark.finish_round()
	TEST_ASSERT(clockwork_ratvar_round_end_ready, "Finishing the delay should let the round end.")
	TEST_ASSERT(faction.check_win(), "The victorious faction should report that the round is finished.")

/datum/unit_test/clockwork_w10/ark_destroyed/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/datum/clockwork_w10_listener/listener = allocate(/datum/clockwork_w10_listener)
	faction.register_event(/event/clockwork_ark_state, listener, nameof(listener::on_ark_state()))
	var/obj/structure/clockwork/ark/ark = allocate(/obj/structure/clockwork/ark, get_test_centre())
	ark.take_damage(CLOCK_ARK_HEALTH)
	TEST_ASSERT_EQUAL(faction.stage, FACTION_DEFEATED, "Destroying the Ark should defeat the faction.")
	TEST_ASSERT(CLOCK_ARK_STATE_DESTROYED in listener.states, "The Ark should report its destroyed state.")
	TEST_ASSERT_NULL(faction.emergency_shuttle_lockdown, "Destroying the Ark must not lock the shuttle.")

/datum/unit_test/clockwork_w10/reebe/start()
	make_faction()
	var/turf/anchor = get_test_centre()
	var/obj/effect/clockwork/celestial_rift/station_rift = open_reebe(anchor)
	TEST_ASSERT_NOTNULL(station_rift, "Opening Reebe should return the station rift.")
	TEST_ASSERT(reebe_is_open(), "Reebe should be open after open_reebe().")
	TEST_ASSERT_NULL(open_reebe(anchor), "Reebe should load only once per round.")
	TEST_ASSERT_NOTNULL(reebe_landing_turf, "Reebe should have a landing turf.")
	TEST_ASSERT(is_reebe(reebe_landing_turf.z), "The landing turf should be on the Reebe z-level.")
	TEST_ASSERT_EQUAL(station_rift.linked_rift, reebe_city_rift, "The station rift should link to the Reebe rift.")
	TEST_ASSERT_EQUAL(reebe_city_rift.linked_rift, station_rift, "The Reebe rift should link back to the station rift.")
	TEST_ASSERT_EQUAL(get_reebe_arrival_turf(), reebe_city_rift.arrival_turf, "Abscond should arrive at the Reebe rift's arrival turf.")
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, anchor)
	station_rift.Crossed(M)
	TEST_ASSERT(is_reebe(M.z), "Crossing the station rift should take the mob to Reebe.")
	TEST_ASSERT_EQUAL(M.loc, reebe_city_rift.arrival_turf, "The mob should land at the Reebe rift's arrival turf.")
	reebe_city_rift.Crossed(M)
	TEST_ASSERT_EQUAL(M.z, anchor.z, "Crossing the Reebe rift should return the mob to the station z-level.")
	TEST_ASSERT_EQUAL(M.loc, station_rift.arrival_turf, "The mob should land at the station rift's arrival turf.")
	TEST_ASSERT_NOTNULL(clockwork_ark_location_refusal(reebe_landing_turf), "The Ark should be refused on Reebe.")
	TEST_ASSERT(!clockwork_cv_location_valid(reebe_landing_turf), "Nothing on Reebe should count for CV or production.")
	TEST_ASSERT_NOTEQUAL(reebe_landing_turf.z, map.zMainStation, "Reebe should not be the station z-level.")
