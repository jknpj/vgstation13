/datum/unit_test/clockwork_w06
	abstract_type = /datum/unit_test/clockwork_w06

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

/datum/unit_test/clockwork_w06/structures/start()
	var/turf/T0 = get_test_turf(0, 0)
	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache, T0)
	TEST_ASSERT_NOTNULL(cache,"")
	TEST_ASSERT_EQUAL(cache.health, CLOCK_CACHE_HEALTH,"")
	TEST_ASSERT(cache in clockwork_caches,"")
	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = allocate(/obj/item/device/mmi/posibrain/soul_vessel, T0)
	cache.vessel = vessel
	cache.take_damage(cache.health)
	TEST_ASSERT(QDELETED(cache), "cache was not deleted at zero health")
	TEST_ASSERT(!(cache in clockwork_caches), "cache stayed in clockwork_caches")
	TEST_ASSERT_NULL(cache.vessel, "cache did not clear its vessel reference")

	var/obj/structure/clockwork/cache/cache2 = allocate(/obj/structure/clockwork/cache, T0)
	var/obj/structure/clockwork/warden/warden = allocate(/obj/structure/clockwork/warden, get_test_turf(1, 0))
	TEST_ASSERT(!QDELETED(cache2),"")
	TEST_ASSERT_NOTNULL(warden,"")
	TEST_ASSERT(!QDELETED(warden), "warden with a cache and room was rejected")
	TEST_ASSERT_EQUAL(warden.health, CLOCK_WARDEN_HEALTH,"")
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	target.loc = get_test_turf(2, 0)
	warden.target = target
	warden.take_damage(warden.health)
	TEST_ASSERT(QDELETED(warden), "warden was not deleted at zero health")
	TEST_ASSERT(!(warden in clockwork_wardens), "warden stayed in clockwork_wardens")
	TEST_ASSERT_NULL(warden.target, "warden did not clear its target reference")

	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, get_test_turf(3, 0))
	TEST_ASSERT_NOTNULL(obelisk,"")
	TEST_ASSERT_EQUAL(obelisk.health, CLOCK_OBELISK_HEALTH,"")
	TEST_ASSERT_EQUAL(obelisk.invoker_weight(), CLOCK_MACHINE_INVOKER_WEIGHT, "obelisk did not count as an invoker")
	TEST_ASSERT(obelisk in clockwork_relays, "obelisk was not registered as a relay")
	obelisk.take_damage(obelisk.health)
	TEST_ASSERT(QDELETED(obelisk), "obelisk was not deleted at zero health")
	TEST_ASSERT(!(obelisk in clockwork_relays), "obelisk stayed in clockwork_relays")

	var/obj/structure/clockwork/chronometer/chronometer = allocate(/obj/structure/clockwork/chronometer, get_test_turf(4, 0))
	TEST_ASSERT_NOTNULL(chronometer,"")
	TEST_ASSERT_EQUAL(chronometer.health, CLOCK_CHRONOMETER_HEALTH,"")
	TEST_ASSERT_EQUAL(chronometer.invoker_weight(), CLOCK_MACHINE_INVOKER_WEIGHT, "chronometer did not count as an invoker")
	TEST_ASSERT(chronometer in clockwork_relays, "chronometer was not registered as a relay")
	TEST_ASSERT_NOTEQUAL(chronometer.displayed_time(), worldtime2text(), "chronometer shows the right time")
	chronometer.take_damage(chronometer.health)
	TEST_ASSERT(QDELETED(chronometer), "chronometer was not deleted at zero health")
	TEST_ASSERT(!(chronometer in clockwork_relays), "chronometer stayed in clockwork_relays")

	var/obj/structure/clockwork/mania_motor/mania = allocate(/obj/structure/clockwork/mania_motor, get_test_turf(5, 0))
	TEST_ASSERT_NOTNULL(mania,"")
	TEST_ASSERT_EQUAL(mania.health, CLOCK_MOTOR_HEALTH,"")
	mania.take_damage(mania.health)
	TEST_ASSERT(QDELETED(mania), "mania motor was not deleted at zero health")
	TEST_ASSERT(!(mania in processing_objects), "mania motor stayed in processing_objects")

	var/obj/structure/clockwork/mending_motor/mending = allocate(/obj/structure/clockwork/mending_motor, get_test_turf(6, 0))
	TEST_ASSERT_NOTNULL(mending,"")
	TEST_ASSERT_EQUAL(mending.health, CLOCK_MOTOR_HEALTH,"")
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

	var/obj/structure/clockwork/foundry/foundry = allocate(/obj/structure/clockwork/foundry, get_test_turf(1, 1))
	TEST_ASSERT_NOTNULL(foundry,"")
	TEST_ASSERT_EQUAL(foundry.health, CLOCK_FOUNDRY_HEALTH,"")
	foundry.take_damage(foundry.health)
	TEST_ASSERT(QDELETED(foundry), "foundry was not deleted at zero health")

/datum/unit_test/clockwork_w06/cache_production/start()
	var/turf/T0 = get_test_turf(0, 0)
	T0.ChangeTurf(/turf/simulated/wall/mineral/clockwork)
	var/turf/simulated/wall/mineral/clockwork/W = get_test_turf(0, 0)
	W.dormant = TRUE
	var/turf/T1 = get_test_turf(1, 0)
	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache, T1)
	TEST_ASSERT_NOTNULL(cache,"")
	TEST_ASSERT(cache.counts_for_cv(), "cache in the test area did not count for CV")
	TEST_ASSERT(!cache.can_produce(), "cache produced against dormant brass")
	W.dormant = FALSE
	TEST_ASSERT(cache.can_produce(), "cache did not produce against an awakened brass wall")
	TEST_ASSERT_EQUAL(cache.production_interval(), CLOCK_CACHE_PRODUCTION_TIME,"")

	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = allocate(/obj/item/device/mmi/posibrain/soul_vessel, get_test_turf(2, 0))
	cache.vessel = vessel
	TEST_ASSERT_EQUAL(cache.production_interval(), CLOCK_CACHE_PRODUCTION_TIME / CLOCK_CACHE_VESSEL_MULT,"")

	cache.next_production_at = world.time - 1
	cache.process()
	TEST_ASSERT(cache.next_production_at > world.time, "cache did not schedule its next production")

	var/old_z = map.zMainStation
	map.zMainStation = T1.z + 1
	var/off_station = cache.counts_for_cv()
	map.zMainStation = old_z
	TEST_ASSERT(!off_station, "cache off the station counted for CV")

/datum/unit_test/clockwork_w06/warden_spacing/start()
	var/turf/T0 = get_test_turf(0, 0)
	allocate(/obj/structure/clockwork/cache, T0)
	var/obj/structure/clockwork/warden/first = allocate(/obj/structure/clockwork/warden, get_test_turf(1, 0))
	TEST_ASSERT_NOTNULL(first,"")
	TEST_ASSERT(!QDELETED(first), "first warden was rejected")
	var/obj/structure/clockwork/warden/too_close = allocate(/obj/structure/clockwork/warden, get_test_turf(1, 1))
	TEST_ASSERT(QDELETED(too_close), "warden was placed closer than CLOCK_WARDEN_SPACING")
	var/obj/structure/clockwork/warden/second = allocate(/obj/structure/clockwork/warden, get_test_turf(4, 0))
	TEST_ASSERT(!QDELETED(second), "second warden at CLOCK_WARDEN_SPACING was rejected")
	var/obj/structure/clockwork/warden/over_cap = allocate(/obj/structure/clockwork/warden, get_test_turf(7, 0))
	TEST_ASSERT(QDELETED(over_cap), "warden was placed past CLOCK_WARDENS_PER_CACHE")

/datum/unit_test/clockwork_w06/daemon_cap/start()
	var/turf/T0 = get_test_turf(0, 0)
	allocate(/obj/structure/clockwork/cache, T0)
	var/obj/structure/clockwork/daemon/first = allocate(/obj/structure/clockwork/daemon, get_test_turf(1, 0))
	TEST_ASSERT_NOTNULL(first,"")
	TEST_ASSERT(!QDELETED(first), "daemon with a cache was rejected")
	var/obj/structure/clockwork/daemon/over_cap = allocate(/obj/structure/clockwork/daemon, get_test_turf(2, 0))
	TEST_ASSERT(QDELETED(over_cap), "daemon was placed past CLOCK_DAEMONS_PER_CACHE")
	var/area/A = get_area(first)
	var/obj/machinery/power/apc/APC = A.areaapc
	TEST_ASSERT_NOTNULL(APC, "test area has no APC")
	first.metal_fed = CLOCK_DAEMON_METAL
	TEST_ASSERT(first.can_operate(), "daemon with a cache and metal could not operate")
	var/old_operating = APC.operating
	APC.operating = 0
	APC.update()
	TEST_ASSERT(!first.can_operate(), "daemon worked with the APC off")
	APC.operating = old_operating
	APC.update()
	first.metal_fed = 0
	TEST_ASSERT(!first.can_operate(), "daemon worked without metal")

/datum/unit_test/clockwork_w06/motors_apc/start()
	var/area/A = get_area(get_test_centre())
	TEST_ASSERT_NOTNULL(A, "test area has no area")
	var/obj/machinery/power/apc/APC = A.areaapc
	TEST_ASSERT_NOTNULL(APC, "test area has no APC")
	var/obj/structure/clockwork/mania_motor/mania = allocate(/obj/structure/clockwork/mania_motor, get_test_turf(1, 1))
	var/obj/structure/clockwork/mending_motor/mending = allocate(/obj/structure/clockwork/mending_motor, get_test_turf(2, 1))
	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, get_test_turf(0, 1))
	TEST_ASSERT(mania.has_apc_power(), "mania motor has no power in the powered test area")
	TEST_ASSERT(mending.has_apc_power(), "mending motor has no power in the powered test area")
	TEST_ASSERT_EQUAL(obelisk.invoker_weight(), CLOCK_MACHINE_INVOKER_WEIGHT, "obelisk did not weight while powered")

	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_test_turf(3, 1))
	victim.loc = get_test_turf(3, 1)
	victim.brainloss = 0
	victim.hallucination = 0
	TEST_ASSERT(victim.loc == get_test_turf(3, 1), "victim is not on its turf")
	TEST_ASSERT(victim.stat != DEAD, "victim is dead")
	TEST_ASSERT(victim in range(CLOCK_MANIA_RANGE, mania), "victim is not in the motor's range")
	TEST_ASSERT(!isclockworkservant(victim), "victim is a servant")
	mania.process()
	TEST_ASSERT(victim.brainloss > 0, "mania motor did not affect a non-servant")
	TEST_ASSERT(victim.hallucination > 0, "mania motor did not cause hallucination")

	var/old_operating = APC.operating
	APC.operating = 0
	APC.update()
	var/mania_off = mania.has_apc_power()
	var/mending_off = mending.has_apc_power()
	var/obelisk_off = obelisk.invoker_weight()
	APC.operating = old_operating
	APC.update()
	TEST_ASSERT(!mania_off, "mania motor kept power with the APC off")
	TEST_ASSERT(!mending_off, "mending motor kept power with the APC off")
	TEST_ASSERT_EQUAL(obelisk_off, 0, "obelisk kept its invoker weight with the APC off")
	TEST_ASSERT(mania.has_apc_power(), "mania motor did not recover power when the APC came back")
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
	lens.set_mode(CLOCK_LENS_MODE_GRAVITY)
	lens.process()
	TEST_ASSERT_EQUAL(A.gravity, 0, "gravity flux did not turn the area's gravity off")
	lens.set_mode(CLOCK_LENS_MODE_BORGS)
	TEST_ASSERT_EQUAL(A.gravity, 1, "leaving gravity flux did not restore gravity")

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
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	victim.loc = get_test_turf(2, 0)
	lever.attack_hand(servant)
	TEST_ASSERT(victim.getBruteLoss() > 0, "skewer did not hurt its victim")
	TEST_ASSERT_EQUAL(victim.stunned, CLOCK_SKEWER_HOLD_TICKS, "skewer did not hold its victim for the intended ticks")
	TEST_ASSERT_EQUAL(victim.stunned * SSmob.wait, 6 SECONDS, "skewer hold is not six seconds")
	clockwork_trap_links -= slab

/datum/unit_test/clockwork_w06/traps_sensor/start()
	var/turf/T0 = get_test_turf(0, 0)
	allocate(/obj/structure/clockwork/cache, T0)
	var/obj/structure/clockwork/trap/brass_skewer/skewer = allocate(/obj/structure/clockwork/trap/brass_skewer, get_test_turf(2, 0))
	var/obj/structure/clockwork/trap/trigger/pressure_sensor/sensor = allocate(/obj/structure/clockwork/trap/trigger/pressure_sensor, get_test_turf(2, 0))
	TEST_ASSERT(skewer in sensor.wired_to, "pressure sensor did not auto-link to the trap beneath it")
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	victim.loc = get_test_turf(2, 0)
	sensor.Crossed(victim)
	TEST_ASSERT(victim.getBruteLoss() > 0, "pressure sensor did not trigger its trap")
	var/obj/structure/clockwork/trap/steam_vent/vent = allocate(/obj/structure/clockwork/trap/steam_vent, get_test_turf(5, 0))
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

	var/turf/T4 = get_test_turf(4, 0)
	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache, T4)
	cache.health = CLOCK_CACHE_HEALTH - CLOCK_FAB_REPAIR_AMOUNT
	fabricator.metal = CLOCK_FAB_REPAIR_COST
	TEST_ASSERT_EQUAL(repair.attack(cache, servant), 0,"")
	TEST_ASSERT_EQUAL(cache.health, CLOCK_CACHE_HEALTH,"")
	TEST_ASSERT_EQUAL(fabricator.metal, 0,"")

/datum/unit_test/clockwork_w06/growth_cap/start()
	var/turf/T0 = get_test_turf(0, 0)
	T0.ChangeTurf(/turf/simulated/wall)
	var/turf/T1 = get_test_turf(1, 0)
	var/area/A = get_area(T1)
	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache, T1)
	cache.next_seed_at = 0
	cache.process()
	var/turf/after_wall = get_test_turf(0, 0)
	if(clockwork_growth_allowed(A))
		TEST_ASSERT(istype(after_wall, /turf/simulated/wall/mineral/clockwork), "cache did not seed an adjacent wall while growth was allowed")
	else
		TEST_ASSERT(!istype(after_wall, /turf/simulated/wall/mineral/clockwork), "growth cap did not stop cache seeding")

/datum/unit_test/clockwork_w06/dormant_brass_cv/start()
	var/turf/T0 = get_test_turf(0, 0)
	T0.ChangeTurf(/turf/simulated/wall/mineral/clockwork)
	var/turf/simulated/wall/mineral/clockwork/wall = get_test_turf(0, 0)
	wall.dormant = TRUE
	TEST_ASSERT_EQUAL(wall.clockwork_cv(), 0, "dormant brass wall counted for CV")
	TEST_ASSERT(!wall.counts_for_cv(), "dormant brass wall counted for CV")
	wall.dormant = FALSE
	TEST_ASSERT_EQUAL(wall.clockwork_cv(), CLOCK_CV_WALL, "awakened brass wall did not count for CV")
	TEST_ASSERT(wall.counts_for_cv(), "awakened brass wall did not count for CV")

	var/obj/structure/table/reinforced/clockwork/table = allocate(/obj/structure/table/reinforced/clockwork, get_test_turf(2, 0))
	table.dormant = TRUE
	TEST_ASSERT_EQUAL(table.clockwork_cv(), 0, "dormant brass table counted for CV")
	table.dormant = FALSE
	TEST_ASSERT_EQUAL(table.clockwork_cv(), CLOCK_CV_TABLE, "brass table did not count for CV")

	var/obj/structure/window/reinforced/clockwork/window = allocate(/obj/structure/window/reinforced/clockwork, get_test_turf(3, 0))
	window.dormant = TRUE
	TEST_ASSERT_EQUAL(window.clockwork_cv(), 0, "dormant brass window counted for CV")
	window.dormant = FALSE
	TEST_ASSERT_EQUAL(window.clockwork_cv(), CLOCK_CV_WINDOW, "brass window did not count for CV")

	var/obj/machinery/door/airlock/clockwork/door = allocate(/obj/machinery/door/airlock/clockwork, get_test_turf(4, 0))
	door.dormant = TRUE
	TEST_ASSERT_EQUAL(door.clockwork_cv(), 0, "dormant brass airlock counted for CV")
	door.dormant = FALSE
	TEST_ASSERT_EQUAL(door.clockwork_cv(), CLOCK_CV_AIRLOCK, "brass airlock did not count for CV")
	var/mob/living/carbon/human/non_servant = allocate(/mob/living/carbon/human, get_test_turf(5, 0))
	non_servant.loc = get_test_turf(5, 0)
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(6, 0))
	TEST_ASSERT(!door.allowed(non_servant), "brass airlock opened for a non-servant")
	TEST_ASSERT(door.allowed(servant), "brass airlock refused a servant")

/datum/unit_test/clockwork_w06/clock_conversion/start()
	var/turf/T0 = get_test_turf(0, 0)
	var/obj/structure/clock/clock = allocate(/obj/structure/clock, T0)
	TEST_ASSERT_NOTNULL(clock,"")
	clock.clockworkify()
	TEST_ASSERT(QDELETED(clock), "grandfather clock was not replaced")
	var/obj/structure/clockwork/chronometer/chronometer = locate(/obj/structure/clockwork/chronometer) in T0
	TEST_ASSERT_NOTNULL(chronometer, "grandfather clock did not become a chronometer")
	TEST_ASSERT_NOTEQUAL(chronometer.displayed_time(), worldtime2text(),"")
	TEST_ASSERT(chronometer in clockwork_relays,"")
	qdel(chronometer)
	TEST_ASSERT(!(chronometer in clockwork_relays),"")

/datum/unit_test/clockwork_w06/brass_floor/start()
	var/turf/T0 = get_test_turf(0, 0)
	T0.ChangeTurf(/turf/simulated/floor/mineral/clockwork)
	var/turf/simulated/floor/mineral/clockwork/F = get_test_turf(0, 0)
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(1, 0))
	var/mob/living/carbon/human/other = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	other.loc = get_test_turf(2, 0)
	TEST_ASSERT(F.adjust_slowdown(other, 1) > F.adjust_slowdown(servant, 1), "brass floor did not slow non-servants")
	servant.stunned = 5
	F.Crossed(servant)
	TEST_ASSERT_EQUAL(servant.stunned, 5 - CLOCK_BRASS_FLOOR_REGEN,"")

