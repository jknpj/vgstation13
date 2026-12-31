/obj/mecha/working/ripley/w06_plating_test/clockwork_convert()
	return TRUE

/datum/faction/clockwork/w06_test_faction/register_structure(atom/S)
	if(!S || (S in structures))
		return
	structures += S

/datum/faction/clockwork/w06_test_faction/unregister_structure(atom/S)
	structures -= S

/datum/faction/clockwork/w06_test_faction/count_structures(path, powered_only = FALSE)
	var/count = 0
	if(!path)
		return 0
	for(var/atom/S in structures)
		if(QDELETED(S) || !istype(S, path))
			continue
		if(!clockwork_cv_location_valid(S))
			continue
		if(powered_only && istype(S, /obj/structure/clockwork))
			var/obj/structure/clockwork/CS = S
			if(!isnull(CS.health) && CS.health <= 0)
				continue
			if(CS.needs_apc_power)
				var/area/A = get_area(CS)
				if(!A || !A.powered(EQUIP))
					continue
		count++
	return count

/datum/unit_test/clockwork_w06
	abstract_type = /datum/unit_test/clockwork_w06
	var/datum/faction/clockwork/w06_test_faction/faction
	var/datum/gamemode/old_mode
	var/created_mode = FALSE

/datum/unit_test/clockwork_w06/New()
	..()
	old_mode = ticker.mode
	if(!ticker.mode)
		ticker.mode = new /datum/gamemode
		created_mode = TRUE
	faction = allocate(/datum/faction/clockwork/w06_test_faction)
	ticker.mode.factions |= faction

/datum/unit_test/clockwork_w06/Destroy()
	clockwork_w6_test_growth_allowed = null
	clockwork_w6_test_claimed = null
	if(faction && ticker && ticker.mode)
		ticker.mode.factions -= faction
	if(created_mode)
		ticker.mode = old_mode
	return ..()

/datum/unit_test/clockwork_w06/proc/count_brass_around(area/A)
	var/count = 0
	for(var/turf/T in A.area_turfs)
		if(QDELETED(T))
			continue
		if(T.is_clockwork_brass())
			count++
		for(var/atom/movable/AM in T)
			if(AM.is_clockwork_brass())
				count++
	return count

/datum/unit_test/clockwork_w06/proc/interval_matches(end_time, start_time, expected)
	return abs(end_time - start_time - expected) <= 2

/datum/unit_test/clockwork_w06/proc/make_servant(turf/where)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, where)
	H.loc = where
	var/datum/mind/M = new(null)
	M.current = H
	H.mind = M
	M.antag_roles[CLOCKWORK_SERVANT] = TRUE
	return H

/datum/unit_test/clockwork_w06/proc/find_clockwork_schematic(obj/item/device/rcd/clockwork/fabricator, schematic_type)
	for(var/datum/rcd_schematic/S in fabricator.schematics["Clockwork"])
		if(istype(S, schematic_type))
			return S
	return null

/datum/unit_test/clockwork_w06/proc/set_test_power(operating)
	var/area/A = get_area(get_test_centre())
	var/obj/machinery/power/apc/APC = A.areaapc
	if(!APC)
		return
	APC.operating = operating
	APC.update()

/datum/unit_test/clockwork_w06/structures/start()
	var/turf/T0 = get_test_turf(0, 0)
	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache, T0)
	TEST_ASSERT_NOTNULL(cache,"")
	TEST_ASSERT_EQUAL(cache.health, CLOCK_CACHE_HEALTH,"")
	TEST_ASSERT(cache in clockwork_caches,"")
	TEST_ASSERT(!cache.counts_for_claim(), "cache counted for a claim")
	TEST_ASSERT_NOTNULL(holomap_markers[CLOCK_HOLOMAP_MARKER_CACHE + "_\ref[cache]"], "cache did not register a holomap marker")
	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = allocate(/obj/item/device/mmi/posibrain/soul_vessel, T0)
	cache.vessel = vessel
	cache.take_damage(cache.health)
	TEST_ASSERT(QDELETED(cache), "cache was not deleted at zero health")
	TEST_ASSERT(!(cache in clockwork_caches), "cache stayed in clockwork_caches")
	TEST_ASSERT_NULL(cache.vessel, "cache did not clear its vessel reference")
	TEST_ASSERT_NULL(holomap_markers[CLOCK_HOLOMAP_MARKER_CACHE + "_\ref[cache]"], "cache holomap marker survived Destroy")

	var/obj/structure/clockwork/cache/cache2 = allocate(/obj/structure/clockwork/cache, T0)
	var/obj/structure/clockwork/warden/warden = allocate(/obj/structure/clockwork/warden, get_test_turf(1, 0))
	TEST_ASSERT(!QDELETED(cache2),"")
	TEST_ASSERT_NOTNULL(warden,"")
	TEST_ASSERT(!QDELETED(warden), "warden was rejected")
	TEST_ASSERT_EQUAL(warden.health, CLOCK_WARDEN_HEALTH,"")
	TEST_ASSERT_NOTNULL(holomap_markers[CLOCK_HOLOMAP_MARKER_WARDEN + "_\ref[warden]"], "warden did not register a holomap marker")
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	target.loc = get_test_turf(2, 0)
	warden.target = target
	warden.take_damage(warden.health)
	TEST_ASSERT(QDELETED(warden), "warden was not deleted at zero health")
	TEST_ASSERT(!(warden in clockwork_wardens), "warden stayed in clockwork_wardens")
	TEST_ASSERT_NULL(warden.target, "warden did not clear its target reference")
	TEST_ASSERT_NULL(holomap_markers[CLOCK_HOLOMAP_MARKER_WARDEN + "_\ref[warden]"], "warden holomap marker survived Destroy")

	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, get_test_turf(3, 0))
	TEST_ASSERT_NOTNULL(obelisk,"")
	TEST_ASSERT_EQUAL(obelisk.health, CLOCK_OBELISK_HEALTH,"")
	TEST_ASSERT(obelisk.counts_for_claim(), "obelisk did not count for a claim")
	TEST_ASSERT_EQUAL(obelisk.invoker_weight(), CLOCK_MACHINE_INVOKER_WEIGHT, "obelisk did not count as an invoker")
	TEST_ASSERT(obelisk in clockwork_relays, "obelisk was not registered as a relay")
	TEST_ASSERT_NOTNULL(holomap_markers[CLOCK_HOLOMAP_MARKER_OBELISK + "_\ref[obelisk]"], "obelisk did not register a holomap marker")
	obelisk.take_damage(obelisk.health)
	TEST_ASSERT(QDELETED(obelisk), "obelisk was not deleted at zero health")
	TEST_ASSERT(!(obelisk in clockwork_relays), "obelisk stayed in clockwork_relays")
	TEST_ASSERT_NULL(holomap_markers[CLOCK_HOLOMAP_MARKER_OBELISK + "_\ref[obelisk]"], "obelisk holomap marker survived Destroy")

	var/obj/structure/clockwork/chronometer/chronometer = allocate(/obj/structure/clockwork/chronometer, get_test_turf(4, 0))
	TEST_ASSERT_NOTNULL(chronometer,"")
	TEST_ASSERT_EQUAL(chronometer.health, CLOCK_CHRONOMETER_HEALTH,"")
	TEST_ASSERT_EQUAL(chronometer.invoker_weight(), CLOCK_MACHINE_INVOKER_WEIGHT, "chronometer did not count as an invoker")
	TEST_ASSERT(chronometer in clockwork_relays, "chronometer was not registered as a relay")
	TEST_ASSERT_NOTNULL(holomap_markers[CLOCK_HOLOMAP_MARKER_CHRONOMETER + "_\ref[chronometer]"], "chronometer did not register a holomap marker")
	TEST_ASSERT_NOTEQUAL(worldtime2text(get_round_time() + CLOCK_CHRONOMETER_TIME_OFFSET), worldtime2text(), "chronometer shows the right time")
	chronometer.take_damage(chronometer.health)
	TEST_ASSERT(QDELETED(chronometer), "chronometer was not deleted at zero health")
	TEST_ASSERT(!(chronometer in clockwork_relays), "chronometer stayed in clockwork_relays")
	TEST_ASSERT_NULL(holomap_markers[CLOCK_HOLOMAP_MARKER_CHRONOMETER + "_\ref[chronometer]"], "chronometer holomap marker survived Destroy")

	var/obj/structure/clockwork/mania_motor/mania = allocate(/obj/structure/clockwork/mania_motor, get_test_turf(5, 0))
	TEST_ASSERT_NOTNULL(mania,"")
	TEST_ASSERT_EQUAL(mania.health, CLOCK_MOTOR_HEALTH,"")
	TEST_ASSERT(mania.counts_for_claim(), "mania motor did not count for a claim")
	mania.take_damage(mania.health)
	TEST_ASSERT(QDELETED(mania), "mania motor was not deleted at zero health")
	TEST_ASSERT(!(mania in processing_objects), "mania motor stayed in processing_objects")

	var/obj/structure/clockwork/mending_motor/mending = allocate(/obj/structure/clockwork/mending_motor, get_test_turf(6, 0))
	TEST_ASSERT_NOTNULL(mending,"")
	TEST_ASSERT_EQUAL(mending.health, CLOCK_MOTOR_HEALTH,"")
	TEST_ASSERT(mending.counts_for_claim(), "mending motor did not count for a claim")
	mending.take_damage(mending.health)
	TEST_ASSERT(QDELETED(mending), "mending motor was not deleted at zero health")
	TEST_ASSERT(!(mending in processing_objects), "mending motor stayed in processing_objects")

	var/obj/structure/clockwork/interdiction_lens/lens = allocate(/obj/structure/clockwork/interdiction_lens, get_test_turf(7, 0))
	TEST_ASSERT_NOTNULL(lens,"")
	TEST_ASSERT_EQUAL(lens.health, CLOCK_LENS_HEALTH,"")
	lens.mode = CLOCK_LENS_MODE_RADIO
	lens.process()
	TEST_ASSERT(lens in radio_jammer_extra_sources, "radio lens was not registered as a jammer")
	lens.take_damage(lens.health)
	TEST_ASSERT(QDELETED(lens), "lens was not deleted at zero health")
	TEST_ASSERT(!(lens in radio_jammer_extra_sources), "lens stayed in radio_jammer_extra_sources")

	var/obj/structure/clockwork/daemon/daemon = allocate(/obj/structure/clockwork/daemon, get_test_turf(0, 1))
	TEST_ASSERT_NOTNULL(daemon,"")
	TEST_ASSERT_EQUAL(daemon.health, CLOCK_DAEMON_HEALTH,"")
	TEST_ASSERT(daemon in clockwork_daemons,"")
	daemon.take_damage(daemon.health)
	TEST_ASSERT(QDELETED(daemon), "daemon was not deleted at zero health")
	TEST_ASSERT(!(daemon in clockwork_daemons), "daemon stayed in clockwork_daemons")

/datum/unit_test/clockwork_w06/cache_production/start()
	var/turf/T0 = get_test_turf(0, 0)
	T0.ChangeTurf(/turf/simulated/wall/mineral/clockwork)
	var/turf/simulated/wall/mineral/clockwork/W = get_test_turf(0, 0)
	W.dormant = TRUE
	var/turf/T1 = get_test_turf(1, 0)
	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache, T1)
	TEST_ASSERT_NOTNULL(cache,"")
	TEST_ASSERT(cache.counts_for_cv(), "cache in the test area did not count for CV")
	var/before = faction.get_components(CLOCK_BELLIGERENT)
	cache.next_production_at = world.time - 1
	cache.process()
	TEST_ASSERT_EQUAL(cache.next_production_at, 0, "cache produced against dormant brass")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before, "cache produced a component against dormant brass")
	W.dormant = FALSE
	var/start_time = world.time
	cache.next_production_at = start_time - 1
	cache.process()
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before + 1, "cache did not produce against an awakened brass wall")
	TEST_ASSERT(interval_matches(cache.next_production_at, start_time, CLOCK_CACHE_PRODUCTION_TIME), "cache production interval is wrong: [cache.next_production_at - start_time]")

	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = allocate(/obj/item/device/mmi/posibrain/soul_vessel, get_test_turf(2, 0))
	cache.vessel = vessel
	start_time = world.time
	cache.next_production_at = start_time - 1
	cache.process()
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before + 2, "cache with a vessel did not produce")
	TEST_ASSERT(interval_matches(cache.next_production_at, start_time, CLOCK_CACHE_PRODUCTION_TIME / CLOCK_CACHE_VESSEL_MULT), "vessel production interval is wrong: [cache.next_production_at - start_time]")

	var/old_z = map.zMainStation
	map.zMainStation = T1.z + 1
	var/off_station = cache.counts_for_cv()
	map.zMainStation = old_z
	TEST_ASSERT(!off_station, "cache off the station counted for CV")

/datum/unit_test/clockwork_w06/storage_pool_cap/start()
	TEST_ASSERT_EQUAL(faction.add_components(CLOCK_GEIS, 1000), CLOCK_POOL_BASE_CAPACITY, "The base pool cap is wrong")
	allocate(/obj/structure/clockwork/cache, get_test_turf(0, 0))
#ifdef CLOCKWORK_API_BODIES
	TEST_ASSERT_EQUAL(faction.add_components(CLOCK_GEIS, 1000), CLOCK_CACHE_STORAGE, "Pool did not accept the cache's storage")
#endif

/datum/unit_test/clockwork_w06/warden_spacing/start()
	var/turf/T0 = get_test_turf(0, 0)
	allocate(/obj/structure/clockwork/cache, T0)
	TEST_ASSERT_NULL(clockwork_structure_placement_reason(/obj/structure/clockwork/warden, get_test_turf(1, 0)), "first warden was rejected")
	var/obj/structure/clockwork/warden/first = allocate(/obj/structure/clockwork/warden, get_test_turf(1, 0))
	TEST_ASSERT_NOTNULL(first,"")
	TEST_ASSERT(!QDELETED(first), "first warden was rejected")
	TEST_ASSERT_NOTNULL(clockwork_structure_placement_reason(/obj/structure/clockwork/warden, get_test_turf(1, 1)), "warden was allowed closer than CLOCK_WARDEN_SPACING")
	TEST_ASSERT_NULL(clockwork_structure_placement_reason(/obj/structure/clockwork/warden, get_test_turf(4, 0)), "second warden at CLOCK_WARDEN_SPACING was rejected")
	var/obj/structure/clockwork/warden/second = allocate(/obj/structure/clockwork/warden, get_test_turf(4, 0))
	TEST_ASSERT(!QDELETED(second), "second warden at CLOCK_WARDEN_SPACING was rejected")
	TEST_ASSERT_NOTNULL(clockwork_structure_placement_reason(/obj/structure/clockwork/warden, get_test_turf(7, 0)), "warden was allowed past CLOCK_WARDENS_PER_CACHE")
	var/obj/structure/clockwork/warden/over_cap = allocate(/obj/structure/clockwork/warden, get_test_turf(7, 0))
	TEST_ASSERT(!QDELETED(over_cap), "over-cap warden was silently deleted")

/datum/unit_test/clockwork_w06/daemon_cap/start()
	var/turf/T0 = get_test_turf(0, 0)
	allocate(/obj/structure/clockwork/cache, T0)
	allocate(/obj/structure/clockwork/cache, get_test_turf(1, 0))
	TEST_ASSERT_NULL(clockwork_structure_placement_reason(/obj/structure/clockwork/daemon, get_test_turf(2, 0)), "daemon with caches was rejected")
	var/obj/structure/clockwork/daemon/first = allocate(/obj/structure/clockwork/daemon, get_test_turf(2, 0))
	TEST_ASSERT_NOTNULL(first,"")
	TEST_ASSERT(!QDELETED(first), "daemon with a cache was rejected")
	var/obj/structure/clockwork/daemon/second = allocate(/obj/structure/clockwork/daemon, get_test_turf(3, 0))
	TEST_ASSERT(!QDELETED(second), "second daemon was rejected")
	TEST_ASSERT_NOTNULL(clockwork_structure_placement_reason(/obj/structure/clockwork/daemon, get_test_turf(4, 0)), "daemon was allowed past CLOCK_DAEMONS_PER_CACHE")

	first.metal_fed = CLOCK_DAEMON_METAL
	second.metal_fed = CLOCK_DAEMON_METAL
	var/before = faction.get_components(CLOCK_BELLIGERENT)
	var/area/A = get_area(first)
	A.clear_usage()
	first.next_production_at = world.time - 1
	first.process()
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before + 1, "daemon did not produce with a cache and metal")
	TEST_ASSERT_EQUAL(first.metal_fed, 0, "daemon did not consume metal")
	TEST_ASSERT(A.usage(EQUIP) > 0, "daemon did not draw power")
	second.next_production_at = world.time - 1
	second.process()
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before + 2, "second daemon did not produce with two caches")
	var/obj/structure/clockwork/cache/lost_cache = locate(/obj/structure/clockwork/cache) in get_test_turf(1, 0)
	qdel(lost_cache)
	first.metal_fed = CLOCK_DAEMON_METAL
	second.metal_fed = CLOCK_DAEMON_METAL
	before = faction.get_components(CLOCK_BELLIGERENT)
	first.next_production_at = world.time - 1
	first.process()
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before + 1, "the extra daemon being lost disabled the first daemon")
	second.next_production_at = world.time - 1
	second.process()
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before + 1, "the extra daemon still operated after losing a cache")

	faction.add_components(CLOCK_BELLIGERENT, 1000)
	first.metal_fed = CLOCK_DAEMON_METAL
	before = faction.get_components(CLOCK_BELLIGERENT)
	first.next_production_at = world.time - 1
	first.process()
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before, "daemon produced into a full pool")
	TEST_ASSERT_EQUAL(first.metal_fed, CLOCK_DAEMON_METAL, "daemon consumed metal when the pool was full")

	var/mob/living/carbon/human/non_servant = allocate(/mob/living/carbon/human, get_test_turf(4, 1))
	var/obj/item/stack/sheet/metal/stack = allocate(/obj/item/stack/sheet/metal, get_test_turf(4, 1), 50)
	first.metal_fed = 0
	first.attackby(stack, non_servant)
	TEST_ASSERT_EQUAL(first.metal_fed, 0, "daemon accepted metal from a non-servant")
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(5, 1))
	servant.put_in_hands(stack)
	first.attackby(stack, servant)
	TEST_ASSERT_EQUAL(first.metal_fed, CLOCK_DAEMON_METAL, "daemon did not cap fed metal")
	first.attackby(stack, servant)
	TEST_ASSERT_EQUAL(first.metal_fed, CLOCK_DAEMON_METAL, "daemon exceeded its metal cap")

	set_test_power(0)
	first.metal_fed = CLOCK_DAEMON_METAL
	before = faction.get_components(CLOCK_BELLIGERENT)
	first.next_production_at = world.time - 1
	first.process()
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before, "unpowered daemon produced")
	set_test_power(1)

/datum/unit_test/clockwork_w06/motors_apc/start()
	var/area/A = get_area(get_test_centre())
	TEST_ASSERT_NOTNULL(A, "test area has no area")
	var/obj/machinery/power/apc/APC = A.areaapc
	TEST_ASSERT_NOTNULL(APC, "test area has no APC")
	var/obj/structure/clockwork/mania_motor/mania = allocate(/obj/structure/clockwork/mania_motor, get_test_turf(1, 1))
	var/obj/structure/clockwork/mending_motor/mending = allocate(/obj/structure/clockwork/mending_motor, get_test_turf(2, 1))
	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, get_test_turf(0, 1))
	TEST_ASSERT(A.powered(EQUIP), "test area has no power")
	TEST_ASSERT_EQUAL(obelisk.invoker_weight(), CLOCK_MACHINE_INVOKER_WEIGHT, "obelisk did not weight while powered")

	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_test_turf(3, 1))
	victim.loc = get_test_turf(3, 1)
	victim.brainloss = 0
	victim.hallucination = 0
	TEST_ASSERT(victim.getBrainLoss() == 0, "victim has brain damage")
	A.clear_usage()
	mania.process()
	TEST_ASSERT(victim.getBrainLoss() > 0, "mania motor did not affect a non-servant")
	TEST_ASSERT(victim.hallucination > 0, "mania motor did not cause hallucination")
	TEST_ASSERT(A.usage(EQUIP) > 0, "mania motor did not draw power")
	A.clear_usage()
	mending.process()
	TEST_ASSERT(A.usage(EQUIP) > 0, "mending motor did not draw power")
	A.clear_usage()
	obelisk.process()
	TEST_ASSERT(A.usage(EQUIP) > 0, "obelisk did not draw power")

	var/mob/living/simple_animal/hostile/clockwork/construct = allocate(/mob/living/simple_animal/hostile/clockwork, get_test_turf(4, 1))
	construct.health = construct.maxHealth - CLOCK_MENDING_HEAL
	construct.loc = get_test_turf(4, 1)
	mending.process()
	TEST_ASSERT_EQUAL(construct.health, construct.maxHealth, "mending motor did not heal a construct")

	APC.operating = 0
	APC.update()
	TEST_ASSERT(!A.powered(EQUIP), "APC off still powered the area")
	TEST_ASSERT_EQUAL(obelisk.invoker_weight(), 0, "obelisk kept its invoker weight with the APC off")
	victim.brainloss = 0
	victim.hallucination = 0
	mania.process()
	TEST_ASSERT_EQUAL(victim.getBrainLoss(), 0, "mania motor worked with the APC off")
	construct.health = construct.maxHealth - CLOCK_MENDING_HEAL
	mending.process()
	TEST_ASSERT_EQUAL(construct.health, construct.maxHealth - CLOCK_MENDING_HEAL, "mending motor worked with the APC off")
	APC.operating = 1
	APC.update()
	TEST_ASSERT(A.powered(EQUIP), "APC did not restore power")
	TEST_ASSERT_EQUAL(obelisk.invoker_weight(), CLOCK_MACHINE_INVOKER_WEIGHT, "obelisk did not recover its invoker weight")

/datum/unit_test/clockwork_w06/lens_jam/start()
	var/obj/structure/clockwork/interdiction_lens/lens = allocate(/obj/structure/clockwork/interdiction_lens, get_test_turf(0, 0))
	TEST_ASSERT_NOTNULL(lens,"")
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	victim.loc = get_test_turf(2, 0)
	lens.set_mode(CLOCK_LENS_MODE_RADIO)
	lens.process()
	TEST_ASSERT(lens in radio_jammer_extra_sources, "lens did not register as a jammer")
	TEST_ASSERT_EQUAL(radio_jamming_severity(victim), 99, "lens did not use radio jammer severity at distance two")
	lens.set_mode(CLOCK_LENS_MODE_BORGS)
	TEST_ASSERT(!(lens in radio_jammer_extra_sources), "lens stayed registered as a jammer")
	var/area/A = get_area(lens)
	var/previous_gravity = A.gravity
	lens.set_mode(CLOCK_LENS_MODE_GRAVITY)
	A.clear_usage()
	lens.process()
	TEST_ASSERT(!A.gravity, "gravity flux did not turn the area's gravity off")
	TEST_ASSERT(A.usage(EQUIP) > 0, "lens did not draw power")
	lens.set_mode(CLOCK_LENS_MODE_BORGS)
	TEST_ASSERT_EQUAL(A.gravity, previous_gravity, "leaving gravity flux did not restore gravity")

	var/mob/living/carbon/human/servant = make_servant(get_test_turf(4, 2))
	servant.loc = get_test_turf(4, 2)
	var/obj/item/clothing/shoes/magboots/boots = allocate(/obj/item/clothing/shoes/magboots, get_test_turf(4, 2))
	boots.clothing_flags |= NOSLIP
	servant.equip_to_slot_if_possible(boots, slot_shoes)
	TEST_ASSERT(servant.shoes == boots, "servant could not wear NOSLIP greaves")
	var/mob/living/carbon/human/unshod = allocate(/mob/living/carbon/human, get_test_turf(5, 2))
	unshod.loc = get_test_turf(5, 2)
	servant.stunned = 0
	unshod.stunned = 0
	lens.set_mode(CLOCK_LENS_MODE_GRAVITY)
	lens.process()
	TEST_ASSERT(!A.gravity, "gravity flux did not turn gravity off again")
	lens.next_gravity_at = 0
	lens.process()
	TEST_ASSERT(A.gravity, "gravity flux did not return gravity")
	TEST_ASSERT_EQUAL(servant.stunned, 0, "NOSLIP-greaved servant was stunned by gravity")
	TEST_ASSERT(unshod.stunned > 0, "unshod human was not stunned by gravity")

	lens.next_gravity_at = 0
	lens.process()
	TEST_ASSERT(!A.gravity, "gravity flux did not turn gravity off before depower")
	set_test_power(0)
	lens.process()
	TEST_ASSERT_EQUAL(A.gravity, previous_gravity, "gravity did not return on depower")
	TEST_ASSERT(!(lens in radio_jammer_extra_sources), "depowered lens stayed a jammer")
	set_test_power(1)
	lens.set_mode(CLOCK_LENS_MODE_BORGS)

/datum/unit_test/clockwork_w06/lens_cameras/start()
	var/area/A = get_area(get_test_centre())
	var/obj/machinery/camera/C = allocate(/obj/machinery/camera, get_test_turf(2, 0))
	TEST_ASSERT_NOTNULL(C, "camera could not be created")
	C.status = TRUE
	var/obj/structure/clockwork/interdiction_lens/lens = allocate(/obj/structure/clockwork/interdiction_lens, get_test_turf(0, 0))
	lens.set_mode(CLOCK_LENS_MODE_CAMERAS)
	lens.process()
	TEST_ASSERT(!C.status, "camera mode did not disable a camera")
	lens.set_mode(CLOCK_LENS_MODE_BORGS)
	TEST_ASSERT(C.status, "camera was not restored on mode change")
	lens.set_mode(CLOCK_LENS_MODE_CAMERAS)
	lens.process()
	TEST_ASSERT(!C.status, "camera mode did not disable the camera before depower")
	set_test_power(0)
	lens.process()
	TEST_ASSERT(C.status, "camera was not restored on depower")
	set_test_power(1)
	TEST_ASSERT(A.powered(EQUIP), "test area power did not recover")
	lens.set_mode(CLOCK_LENS_MODE_CAMERAS)
	lens.process()
	TEST_ASSERT(!C.status, "camera mode did not disable the camera before Destroy")
	qdel(lens)
	TEST_ASSERT(C.status, "camera was not restored on Destroy")

/datum/unit_test/clockwork_w06/lens_borgs/start()
	var/obj/structure/clockwork/interdiction_lens/lens = allocate(/obj/structure/clockwork/interdiction_lens, get_test_turf(0, 0))
	var/mob/living/silicon/robot/servant_bot = allocate(/mob/living/silicon/robot, get_test_turf(2, 0))
	servant_bot.loc = get_test_turf(2, 0)
	servant_bot.mind = new /datum/mind("Servant Cyborg")
	servant_bot.mind.current = servant_bot
	servant_bot.mind.antag_roles[CLOCKWORK_SERVANT] = TRUE
	var/mob/living/silicon/robot/other_bot = allocate(/mob/living/silicon/robot, get_test_turf(3, 0))
	other_bot.loc = get_test_turf(3, 0)
	var/obj/item/weapon/cell/servant_cell = servant_bot.get_cell()
	var/obj/item/weapon/cell/other_cell = other_bot.get_cell()
	TEST_ASSERT_NOTNULL(servant_cell, "servant cyborg has no cell")
	TEST_ASSERT_NOTNULL(other_cell, "other cyborg has no cell")
	var/servant_before = servant_cell.charge
	var/other_before = other_cell.charge
	lens.set_mode(CLOCK_LENS_MODE_BORGS)
	lens.process()
	TEST_ASSERT_EQUAL(servant_cell.charge, servant_before, "lens drained a servant cyborg")
	TEST_ASSERT(other_cell.charge < other_before, "lens did not drain a non-servant cyborg")

/datum/unit_test/clockwork_w06/traps_lever/start()
	var/turf/T0 = get_test_turf(0, 0)
	allocate(/obj/structure/clockwork/cache, T0)
	var/obj/item/clockwork_slab/slab = allocate(/obj/item/clockwork_slab, T0)
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(0, 1))
	var/obj/structure/clockwork/trap/brass_skewer/skewer = allocate(/obj/structure/clockwork/trap/brass_skewer, get_test_turf(2, 0))
	var/obj/structure/clockwork/trap/trigger/lever/lever = allocate(/obj/structure/clockwork/trap/trigger/lever, get_test_turf(3, 0))
	TEST_ASSERT_NOTNULL(skewer,"")
	TEST_ASSERT_NOTNULL(lever,"")
	skewer.attackby(slab, servant)
	lever.attackby(slab, servant)
	TEST_ASSERT(skewer in lever.wired_to, "slab did not link the lever to the skewer")
	var/mob/living/carbon/human/bystander = make_servant(get_test_turf(2, 0))
	bystander.loc = get_test_turf(2, 0)
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	victim.loc = get_test_turf(2, 0)
	lever.attack_hand(servant)
	TEST_ASSERT_EQUAL(bystander.getBruteLoss(), 0, "skewer hit a servant instead of the first non-servant")
	TEST_ASSERT(victim.getBruteLoss() > 0, "skewer did not hurt its victim")
	TEST_ASSERT_EQUAL(victim.stunned, CLOCK_SKEWER_HOLD_TICKS, "skewer did not hold its victim for the intended ticks")
	TEST_ASSERT_EQUAL(victim.stunned * SSmob.wait, CLOCK_SKEWER_HOLD, "skewer hold is not its intended duration")
	TEST_ASSERT(skewer.triggered, "skewer did not rise")
	skewer.retract()
	TEST_ASSERT(!skewer.triggered, "skewer did not reset after retracting")
	lever.attack_hand(servant)
	TEST_ASSERT(skewer.triggered, "skewer could not trigger again after retracting")
	skewer.retract()
	lever.take_damage(lever.health)
	TEST_ASSERT(!(slab in clockwork_trap_links), "lever destruction left a trap link entry")

/datum/unit_test/clockwork_w06/traps_sensor/start()
	var/turf/T0 = get_test_turf(0, 0)
	allocate(/obj/structure/clockwork/cache, T0)
	allocate(/obj/structure/clockwork/cache, get_test_turf(1, 0))
	var/obj/structure/clockwork/trap/brass_skewer/skewer = allocate(/obj/structure/clockwork/trap/brass_skewer, get_test_turf(2, 0))
	var/obj/structure/clockwork/trap/trigger/pressure_sensor/sensor = allocate(/obj/structure/clockwork/trap/trigger/pressure_sensor, get_test_turf(2, 0))
	TEST_ASSERT(skewer in sensor.wired_to, "pressure sensor did not auto-link to the trap beneath it")
	var/turf/reverse_turf = get_test_turf(4, 0)
	var/obj/structure/clockwork/trap/trigger/pressure_sensor/sensor2 = allocate(/obj/structure/clockwork/trap/trigger/pressure_sensor, reverse_turf)
	var/obj/structure/clockwork/trap/brass_skewer/skewer2 = allocate(/obj/structure/clockwork/trap/brass_skewer, reverse_turf)
	TEST_ASSERT(sensor2 in skewer2.wired_to, "a trap placed on a pressure sensor did not auto-link")
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	victim.loc = get_test_turf(2, 0)
	sensor.Crossed(victim)
	TEST_ASSERT(victim.getBruteLoss() > 0, "pressure sensor did not trigger its trap")
	allocate(/obj/structure/clockwork/trap/brass_skewer, get_test_turf(5, 0))
	TEST_ASSERT_NULL(clockwork_structure_placement_reason(/obj/structure/clockwork/trap/trigger/pressure_sensor, get_test_turf(5, 0)), "pressure sensor could not share a turf with a trap")
	var/obj/structure/clockwork/trap/steam_vent/vent = allocate(/obj/structure/clockwork/trap/steam_vent, get_test_turf(6, 0))
	vent.activate()
	TEST_ASSERT(vent.opacity, "steam vent did not become opaque")
	vent.activate()
	TEST_ASSERT(!vent.opacity, "steam vent did not clear")

/datum/unit_test/clockwork_w06/trap_cap/start()
	var/turf/T0 = get_test_turf(0, 0)
	allocate(/obj/structure/clockwork/cache, T0)
	var/obj/item/device/rcd/clockwork/fabricator = allocate(/obj/item/device/rcd/clockwork, get_test_turf(0, 1))
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(0, 1))
	var/datum/rcd_schematic/clockwork/trap/skewer_schematic = find_clockwork_schematic(fabricator, /datum/rcd_schematic/clockwork/trap/skewer)
	TEST_ASSERT_NOTNULL(skewer_schematic,"")
	fabricator.metal = CLOCK_FAB_METAL_CAPACITY
	for(var/i in 1 to CLOCK_TRAPS_PER_CACHE)
		TEST_ASSERT_EQUAL(skewer_schematic.attack(get_test_turf(i, 2), servant), 0, "could not place trap [i]")
	TEST_ASSERT_EQUAL(clockwork_traps.len, CLOCK_TRAPS_PER_CACHE,"")
	TEST_ASSERT(skewer_schematic.attack(get_test_turf(4, 2), servant), "trap cap did not stop another trap")
	TEST_ASSERT_EQUAL(clockwork_traps.len, CLOCK_TRAPS_PER_CACHE,"")
	TEST_ASSERT_NOTNULL(clockwork_structure_placement_reason(/obj/structure/clockwork/trap/brass_skewer, get_test_turf(4, 2)), "trap placement check did not enforce the cap")

/datum/unit_test/clockwork_w06/fabricator/start()
	var/turf/T0 = get_test_turf(0, 0)
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(4, 4))
	var/obj/item/device/rcd/clockwork/fabricator = allocate(/obj/item/device/rcd/clockwork, get_test_turf(4, 4))
	var/datum/rcd_schematic/clockwork/convert/convert = find_clockwork_schematic(fabricator, /datum/rcd_schematic/clockwork/convert)
	var/datum/rcd_schematic/clockwork/brass/brass = find_clockwork_schematic(fabricator, /datum/rcd_schematic/clockwork/brass)
	var/datum/rcd_schematic/clockwork/repair/repair = find_clockwork_schematic(fabricator, /datum/rcd_schematic/clockwork/repair)
	var/datum/rcd_schematic/clockwork/awaken/awaken = find_clockwork_schematic(fabricator, /datum/rcd_schematic/clockwork/awaken)
	TEST_ASSERT_NOTNULL(convert,"")
	TEST_ASSERT_NOTNULL(brass,"")
	TEST_ASSERT_NOTNULL(repair,"")
	TEST_ASSERT_NOTNULL(awaken,"")
	fabricator.metal = 30

	TEST_ASSERT_EQUAL(convert.attack(T0, servant), 0,"")
	TEST_ASSERT_EQUAL(fabricator.metal, 30 - CLOCK_FAB_COST_FLOOR,"")
	TEST_ASSERT(istype(get_test_turf(0, 0), /turf/simulated/floor/mineral/clockwork), "floor was not converted")

	var/turf/T1 = get_test_turf(1, 0)
	T1.ChangeTurf(/turf/simulated/wall)
	TEST_ASSERT_EQUAL(convert.attack(get_test_turf(1, 0), servant), 0,"")
	TEST_ASSERT_EQUAL(fabricator.metal, 30 - CLOCK_FAB_COST_FLOOR - CLOCK_FAB_COST_WALL,"")
	var/turf/simulated/wall/mineral/clockwork/converted_wall = get_test_turf(1, 0)
	TEST_ASSERT(istype(converted_wall), "wall was not converted")
	TEST_ASSERT(!converted_wall.dormant, "converted wall stayed dormant")

	var/turf/T2 = get_test_turf(2, 0)
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, T2)
	TEST_ASSERT_EQUAL(convert.attack(door, servant), 0,"")
	TEST_ASSERT_EQUAL(fabricator.metal, 30 - CLOCK_FAB_COST_FLOOR - CLOCK_FAB_COST_WALL - CLOCK_FAB_COST_AIRLOCK,"")
	TEST_ASSERT_NOTNULL(locate(/obj/machinery/door/airlock/clockwork) in T2,"")

	var/metal_before_failed = fabricator.metal
	TEST_ASSERT(convert.attack(get_test_turf(0, 0), servant), "converting an already clockwork floor did not refuse")
	TEST_ASSERT_EQUAL(fabricator.metal, metal_before_failed,"")

	var/obj/structure/table/reinforced/clockwork/table = allocate(/obj/structure/table/reinforced/clockwork, get_test_turf(3, 0))
	table.dormant = TRUE
	TEST_ASSERT(convert.attack(table, servant), "convert accepted a dormant table")
	TEST_ASSERT_EQUAL(fabricator.metal, metal_before_failed,"")
	fabricator.metal = CLOCK_FAB_COST_AWAKEN
	TEST_ASSERT_EQUAL(awaken.attack(table, servant), 0,"")
	TEST_ASSERT(!table.dormant, "awaken did not clear dormant")
	TEST_ASSERT_EQUAL(fabricator.metal, 0,"")

	fabricator.metal = CLOCK_FAB_METAL_PER_BRASS
	TEST_ASSERT_EQUAL(brass.attack(T0, servant), 0,"")
	TEST_ASSERT_EQUAL(fabricator.metal, 0,"")
	TEST_ASSERT_NOTNULL(locate(/obj/item/stack/sheet/brass) in get_turf(servant),"")
	fabricator.metal = CLOCK_FAB_REPAIR_COST
	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache, get_test_turf(4, 0))
	cache.health = CLOCK_CACHE_HEALTH - CLOCK_FAB_REPAIR_AMOUNT
	TEST_ASSERT_EQUAL(repair.attack(cache, servant), 0,"")
	TEST_ASSERT_EQUAL(cache.health, CLOCK_CACHE_HEALTH,"")
	TEST_ASSERT_EQUAL(fabricator.metal, 0,"")

	fabricator.metal = CLOCK_FAB_COST_OTHER
	var/turf/clock_turf = get_test_turf(5, 0)
	var/obj/structure/clock/clock = allocate(/obj/structure/clock, clock_turf)
	TEST_ASSERT_EQUAL(convert.attack(clock, servant), 0, "grandfather clock was not converted")
	TEST_ASSERT(QDELETED(clock), "grandfather clock was not replaced")
	TEST_ASSERT_NOTNULL(locate(/obj/structure/clockwork/chronometer) in clock_turf, "grandfather clock did not become a chronometer")
	TEST_ASSERT_EQUAL(fabricator.metal, 0, "grandfather clock did not cost metal")

	fabricator.metal = CLOCK_FAB_COST_MECH
	var/obj/mecha/ripley_test = allocate(/obj/mecha/working/ripley, get_test_turf(6, 0))
#ifdef CLOCKWORK_W8_BODIES
	TEST_ASSERT_EQUAL(convert.attack(ripley_test, servant), 0, "mech was not plated")
	TEST_ASSERT(ripley_test.clockwork_plated, "mech was not marked plated")
	TEST_ASSERT_EQUAL(fabricator.metal, 0, "mech plating did not cost metal")
	ticker.mode.factions -= faction
	fabricator.metal = CLOCK_FAB_COST_MECH
	var/obj/mecha/working/ripley/no_faction_ripley = allocate(/obj/mecha/working/ripley, get_test_turf(6, 1))
	TEST_ASSERT(convert.attack(no_faction_ripley, servant), "mech was plated without a faction")
	TEST_ASSERT_EQUAL(fabricator.metal, CLOCK_FAB_COST_MECH, "mech without a faction cost metal")
	ticker.mode.factions |= faction
#else
	var/mech_metal = fabricator.metal
	TEST_ASSERT(convert.attack(ripley_test, servant), "mech without clockworkify was converted")
	TEST_ASSERT_EQUAL(fabricator.metal, mech_metal, "mech without clockworkify cost metal")
	var/obj/mecha/working/ripley/w06_plating_test/plated_mech = allocate(/obj/mecha/working/ripley/w06_plating_test, get_test_turf(6, 1))
	TEST_ASSERT_EQUAL(convert.attack(plated_mech, servant), 0, "mech plating conversion failed")
	TEST_ASSERT_EQUAL(fabricator.metal, 0, "mech plating did not cost metal")
#endif

	var/datum/rcd_schematic/clockwork/foundry/foundry_schematic = find_clockwork_schematic(fabricator, /datum/rcd_schematic/clockwork/foundry)
	fabricator.metal = CLOCK_FOUNDRY_COST
	TEST_ASSERT_EQUAL(foundry_schematic.attack(get_test_turf(7, 2), servant), 0, "foundry could not be placed")
	TEST_ASSERT_NOTNULL(locate(/obj/machinery/mommi_spawner/clockwork) in get_test_turf(7, 2), "foundry schematic did not build the clockwork mommi spawner")
	TEST_ASSERT_EQUAL(fabricator.metal, 0, "foundry did not cost metal")

/datum/unit_test/clockwork_w06/protected_turfs/start()
	var/turf/invuln = get_test_turf(0, 0)
	invuln.ChangeTurf(/turf/simulated/wall/invulnerable)
	TEST_ASSERT(!clockwork_conversion_allowed(get_test_turf(0, 0)), "invulnerable wall was convertible")
	var/turf/shuttle = get_test_turf(1, 0)
	shuttle.ChangeTurf(/turf/simulated/wall/shuttle)
	TEST_ASSERT(!clockwork_conversion_allowed(get_test_turf(1, 0)), "shuttle wall was convertible")
	var/turf/T = get_test_turf(2, 0)
	var/area/old_area = get_area(T)
	var/area/centcom = new /area/centcom
	T.set_area(centcom)
	TEST_ASSERT(!clockwork_conversion_allowed(T), "CentCom turf was convertible")
	T.set_area(old_area)
	TEST_ASSERT(clockwork_conversion_allowed(T), "ordinary station turf was not convertible")

/datum/unit_test/clockwork_w06/growth_cap/start()
	clockwork_w6_test_growth_allowed = null
	clockwork_w6_test_claimed = null
	var/area/power_area = get_area(get_test_centre())
	var/obj/machinery/power/apc/power_apc = power_area.areaapc
	var/old_operating = power_apc ? power_apc.operating : null
	var/old_power_equip = power_area.power_equip
	if(power_apc)
		power_apc.operating = 1
		power_apc.update()
	power_area.power_equip = TRUE

	var/turf/T0 = get_test_turf(0, 0)
	T0.ChangeTurf(/turf/simulated/wall)
	var/turf/T1 = get_test_turf(1, 0)
	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache, T1)
	cache.next_seed_at = 0
	clockwork_w6_test_growth_allowed = FALSE
	cache.process()
	TEST_ASSERT(!istype(get_test_turf(0, 0), /turf/simulated/wall/mineral/clockwork), "growth cap did not stop cache seeding")
	clockwork_w6_test_growth_allowed = TRUE
	cache.next_seed_at = 0
	cache.process()
	TEST_ASSERT(istype(get_test_turf(0, 0), /turf/simulated/wall/mineral/clockwork), "cache did not seed an adjacent wall while growth was allowed")
	clockwork_w6_test_growth_allowed = 2
	var/seed_time = world.time
	cache.next_seed_at = 0
	cache.process()
	TEST_ASSERT(interval_matches(cache.next_seed_at, seed_time, CLOCK_CACHE_SEED_TIME / 2), "cache seeding did not use the growth rate: [cache.next_seed_at - seed_time]")
	clockwork_w6_test_growth_allowed = null

	var/obj/structure/clockwork/mending_motor/motor = allocate(/obj/structure/clockwork/mending_motor, get_test_turf(4, 4))
	var/area/M = get_area(motor)
#ifdef CLOCKWORK_W16_BODIES
	clockwork_growth_counts -= M
#endif
	var/converted_before = count_brass_around(M)
	clockwork_w6_test_growth_allowed = FALSE
	motor.next_convert_at = 0
	motor.process()
	TEST_ASSERT_EQUAL(count_brass_around(M), converted_before, "mending motor converted while growth was blocked")
	clockwork_w6_test_growth_allowed = TRUE
	motor.next_convert_at = 0
	motor.process()
	var/converted_once = count_brass_around(M)
	TEST_ASSERT_EQUAL(converted_once, converted_before + 1, "mending motor did not convert exactly one atom per interval")
	motor.process()
	TEST_ASSERT_EQUAL(count_brass_around(M), converted_once, "mending motor converted twice in one interval")
	clockwork_w6_test_growth_allowed = 2
	var/convert_time = world.time
	motor.next_convert_at = 0
	motor.process()
	TEST_ASSERT(interval_matches(motor.next_convert_at, convert_time, CLOCK_MENDING_CONVERT_TIME / 2), "mending motor did not use the growth rate: [motor.next_convert_at - convert_time]")
	clockwork_w6_test_growth_allowed = null
#ifdef CLOCKWORK_W16_BODIES
	clockwork_growth_counts -= M
#endif
	if(power_apc)
		power_apc.operating = old_operating
		power_apc.update()
	power_area.power_equip = old_power_equip

/datum/unit_test/clockwork_w06/brass_floor/start()
	var/turf/T0 = get_test_turf(0, 0)
	T0.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	var/turf/simulated/floor/mineral/clockwork/F = get_test_turf(0, 0)
	F.dormant = FALSE
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(1, 0))
	var/mob/living/carbon/human/other = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	other.loc = F
	TEST_ASSERT(abs(F.adjust_slowdown(other, 1) - CLOCK_BRASS_FLOOR_SLOW) < 0.001, "brass floor did not slow a non-servant")
	TEST_ASSERT_EQUAL(F.adjust_slowdown(servant, 1), 1, "brass floor slowed a servant")
	var/obj/structure/clockwork/chronometer/chr = allocate(/obj/structure/clockwork/chronometer, get_test_turf(3, 0))
	clockwork_w6_test_claimed = FALSE
	TEST_ASSERT(abs(F.adjust_slowdown(other, 1) - CLOCK_BRASS_FLOOR_SLOW) < 0.001, "brass floor slowed more without a claim")
	clockwork_w6_test_claimed = TRUE
	TEST_ASSERT(abs(F.adjust_slowdown(other, 1) - CLOCK_BRASS_FLOOR_SLOW * CLOCK_HOUR_SLOW_MULT) < 0.001, "Ratvar's Hour did not slow more")
	clockwork_w6_test_claimed = null
	qdel(chr)
	ticker.mode.factions -= faction
	TEST_ASSERT_EQUAL(F.adjust_slowdown(other, 1), 1, "brass floor slowed with no active faction")
	F.Crossed(other)
	TEST_ASSERT(!(F in processing_objects), "brass floor was queued for processing with no faction")
	ticker.mode.factions |= faction
	F.dormant = TRUE
	TEST_ASSERT_EQUAL(F.adjust_slowdown(other, 1), 1, "dormant brass floor slowed")
	F.dormant = FALSE
	servant.loc = F
	servant.stunned = 5
	F.Crossed(servant)
	F.process()
	TEST_ASSERT_EQUAL(servant.stunned, 5 - CLOCK_BRASS_FLOOR_REGEN, "brass floor did not restore a stunned servant per tick")
	servant.loc = get_test_turf(1, 0)
	other.loc = get_test_turf(2, 0)
	F.process()
	TEST_ASSERT(!(F in processing_objects), "empty brass floor stayed in processing_objects")

/datum/unit_test/clockwork_w06/dormant_brass_cv/start()
	var/turf/T0 = get_test_turf(0, 0)
	T0.ChangeTurf(/turf/simulated/wall/mineral/clockwork)
	var/turf/simulated/wall/mineral/clockwork/wall = get_test_turf(0, 0)
	wall.dormant = TRUE
	TEST_ASSERT(!wall.is_clockwork_brass(), "dormant brass wall reported as active brass")
	TEST_ASSERT_EQUAL(wall.clockwork_cv(), 0, "dormant brass wall counted for CV")
	TEST_ASSERT(!wall.counts_for_cv(), "dormant brass wall counted for CV")
	wall.dormant = FALSE
	TEST_ASSERT(wall.is_clockwork_brass(), "awakened brass wall did not report as brass")
	TEST_ASSERT_EQUAL(wall.clockwork_cv(), CLOCK_CV_WALL, "awakened brass wall did not count for CV")
	TEST_ASSERT(wall.counts_for_cv(), "awakened brass wall did not count for CV")

	var/turf/rwall_turf = get_test_turf(1, 0)
	rwall_turf.ChangeTurf(/turf/simulated/wall/r_wall/mineral/clockwork)
	var/turf/simulated/wall/r_wall/mineral/clockwork/rwall = get_test_turf(1, 0)
	rwall.dormant = TRUE
	TEST_ASSERT_EQUAL(rwall.clockwork_cv(), 0, "dormant reinforced brass wall counted for CV")
	rwall.dormant = FALSE
	TEST_ASSERT_EQUAL(rwall.clockwork_cv(), CLOCK_CV_WALL, "awakened reinforced brass wall did not count for CV")

	var/turf/floor_turf = get_test_turf(2, 0)
	floor_turf.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	var/turf/simulated/floor/mineral/clockwork/floor = get_test_turf(2, 0)
	floor.dormant = TRUE
	TEST_ASSERT(floor.is_clockwork_dormant(), "brass floor was not dormant")
	floor.clockwork_awaken()
	TEST_ASSERT(!floor.is_clockwork_dormant(), "brass floor did not awaken")

	var/obj/structure/table/reinforced/clockwork/table = allocate(/obj/structure/table/reinforced/clockwork, get_test_turf(3, 0))
	table.dormant = TRUE
	TEST_ASSERT_EQUAL(table.clockwork_cv(), 0, "dormant brass table counted for CV")
	table.dormant = FALSE
	TEST_ASSERT_EQUAL(table.clockwork_cv(), CLOCK_CV_TABLE, "brass table did not count for CV")

	var/obj/structure/window/reinforced/clockwork/window = allocate(/obj/structure/window/reinforced/clockwork, get_test_turf(4, 0))
	window.dormant = TRUE
	TEST_ASSERT_EQUAL(window.clockwork_cv(), 0, "dormant brass window counted for CV")
	window.dormant = FALSE
	TEST_ASSERT_EQUAL(window.clockwork_cv(), CLOCK_CV_WINDOW, "brass window did not count for CV")

	var/obj/structure/window/full/reinforced/clockwork/fullwindow = allocate(/obj/structure/window/full/reinforced/clockwork, get_test_turf(5, 0))
	fullwindow.dormant = TRUE
	TEST_ASSERT_EQUAL(fullwindow.clockwork_cv(), 0, "dormant full brass window counted for CV")
	fullwindow.dormant = FALSE
	TEST_ASSERT_EQUAL(fullwindow.clockwork_cv(), CLOCK_CV_WINDOW, "full brass window did not count for CV")

	var/obj/machinery/door/window/clockwork/windoor = allocate(/obj/machinery/door/window/clockwork, get_test_turf(8, 1))
	windoor.dormant = TRUE
	TEST_ASSERT(windoor.is_clockwork_dormant(), "brass windoor was not dormant")
	TEST_ASSERT(!windoor.is_clockwork_brass(), "dormant brass windoor reported as active brass")
	TEST_ASSERT(windoor.clockwork_awaken(), "brass windoor did not awaken")
	TEST_ASSERT(windoor.is_clockwork_brass(), "awakened brass windoor did not report as brass")

	var/obj/machinery/door/airlock/clockwork/door = allocate(/obj/machinery/door/airlock/clockwork, get_test_turf(6, 0))
	door.dormant = TRUE
	TEST_ASSERT_EQUAL(door.clockwork_cv(), 0, "dormant brass airlock counted for CV")
	var/mob/living/carbon/human/non_servant = allocate(/mob/living/carbon/human, get_test_turf(7, 0))
	non_servant.loc = get_test_turf(7, 0)
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(8, 0))
	TEST_ASSERT(door.allowed(non_servant), "dormant brass airlock refused base access")
	door.dormant = FALSE
	TEST_ASSERT_EQUAL(door.clockwork_cv(), CLOCK_CV_AIRLOCK, "brass airlock did not count for CV")
	TEST_ASSERT(!door.allowed(non_servant), "awake brass airlock opened for a non-servant")
	TEST_ASSERT(door.allowed(servant), "brass airlock refused a servant")
	ticker.mode.factions -= faction
	TEST_ASSERT(door.allowed(non_servant), "brass airlock refused base access with no faction")
	ticker.mode.factions |= faction
	TEST_ASSERT(door.breakable_flags & BREAKABLE_HIT, "brass airlock is not breakable")
	door.take_damage(door.health)
	TEST_ASSERT(QDELETED(door), "brass airlock did not break")

/datum/unit_test/clockwork_w06/clock_conversion/start()
	var/turf/T0 = get_test_turf(0, 0)
	var/obj/structure/clock/clock = allocate(/obj/structure/clock, T0)
	TEST_ASSERT_NOTNULL(clock,"")
	clock.clockworkify()
	TEST_ASSERT(QDELETED(clock), "grandfather clock was not replaced")
	var/obj/structure/clockwork/chronometer/chronometer = locate(/obj/structure/clockwork/chronometer) in T0
	TEST_ASSERT_NOTNULL(chronometer, "grandfather clock did not become a chronometer")
	TEST_ASSERT_NOTEQUAL(worldtime2text(get_round_time() + CLOCK_CHRONOMETER_TIME_OFFSET), worldtime2text(),"")
	TEST_ASSERT(chronometer in clockwork_relays,"")
	qdel(chronometer)
	TEST_ASSERT(!(chronometer in clockwork_relays),"")
