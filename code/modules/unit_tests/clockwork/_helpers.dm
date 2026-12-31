/datum/unit_test/clockwork_api_stubs/start()
	var/list/expected_scriptures = list(
		CLOCK_SCRIPTURE_BELLIGERENT, CLOCK_SCRIPTURE_SIGIL_OF_TRANSGRESSION, CLOCK_SCRIPTURE_VANGUARD,
		CLOCK_SCRIPTURE_SENTINELS_COMPROMISE, CLOCK_SCRIPTURE_REPLICANT, CLOCK_SCRIPTURE_TINKERERS_CACHE,
		CLOCK_SCRIPTURE_HIEROPHANT, CLOCK_SCRIPTURE_WRAITHS_SPECTACLES, CLOCK_SCRIPTURE_GEIS,
		CLOCK_SCRIPTURE_SIGIL_OF_SUBMISSION, CLOCK_SCRIPTURE_INTEGRATION_COG, CLOCK_SCRIPTURE_ABSCOND,
		CLOCK_SCRIPTURE_JUDICIAL_VISOR, CLOCK_SCRIPTURE_OCULAR_WARDEN, CLOCK_SCRIPTURE_VOLT_VOID,
		CLOCK_SCRIPTURE_CLOCKWORK_BEHOLDER, CLOCK_SCRIPTURE_REPLICA_FABRICATOR, CLOCK_SCRIPTURE_FELLOWSHIP_ARMORY,
		CLOCK_SCRIPTURE_FUNCTION_CALL, CLOCK_SCRIPTURE_SPATIAL_GATEWAY, CLOCK_SCRIPTURE_SOUL_VESSEL,
		CLOCK_SCRIPTURE_SCAVENGING_COGSPIDER, CLOCK_SCRIPTURE_EMINENCE_SPIRE, CLOCK_SCRIPTURE_ANIMA_FRAGMENT,
		CLOCK_SCRIPTURE_SIGILS_OF_TRANSMISSION, CLOCK_SCRIPTURE_MEMORY_ALLOCATION, CLOCK_SCRIPTURE_INTERDICTION_LENS,
		CLOCK_SCRIPTURE_MANIA_MOTOR, CLOCK_SCRIPTURE_RATVARS_GAVEL, CLOCK_SCRIPTURE_CLOCKWORK_OBELISK,
		CLOCK_SCRIPTURE_MENDING_MOTOR, CLOCK_SCRIPTURE_VITALITY_MATRIX, CLOCK_SCRIPTURE_TINKERERS_DAEMON,
		CLOCK_SCRIPTURE_CELESTIAL_RIFT, CLOCK_SCRIPTURE_NEOVGRE, CLOCK_SCRIPTURE_NEZBERE, CLOCK_SCRIPTURE_SEVTUG,
		CLOCK_SCRIPTURE_NZCRENTR, CLOCK_SCRIPTURE_INATH_NEQ, CLOCK_SCRIPTURE_ARK_OF_THE_CLOCKWORK_JUSTICIAR,
	)
	for(var/id in expected_scriptures)
		var/datum/clockwork_scripture/S = get_clockwork_scripture(id)
		if(isnull(S))
			TEST_FAIL("scripture registry is missing [id]")
			continue
		if(S.id != id)
			TEST_FAIL("scripture registry returned [S.id] for [id]")
		var/datum/clockwork_scripture/second = get_clockwork_scripture(id)
		if(S == second)
			TEST_FAIL("scripture registry returned a shared instance for [id]")

	allocate(/datum/faction/clockwork)

	var/list/stub_types = list(
		/datum/role/clockwork/servant,
		/datum/role/clockwork/eminence,
		/datum/clockwork_scripture,
		/datum/objective/clockwork_escape,
		/datum/objective/clockwork_silicons,
		/datum/objective/target/clockwork_harvest,
		/datum/stat/role/clockwork,
		/datum/map_element/dungeon/reebe,
		/datum/find/ratvar_relic,
		/datum/rcd_schematic/clockwork,
		/datum/rcd_schematic/clockwork/convert,
		/datum/rcd_schematic/clockwork/brass,
		/datum/rcd_schematic/clockwork/repair,
		/obj/item/clockwork_component,
		/obj/item/clockwork_slab,
		/obj/item/clockwork_integration_cog,
		/obj/item/device/mmi/posibrain/soul_vessel,
		/obj/item/device/rcd/clockwork,
		/obj/structure/clockwork,
		/obj/structure/clockwork/cache,
		/obj/structure/clockwork/warden,
		/obj/structure/clockwork/obelisk,
		/obj/structure/clockwork/chronometer,
		/obj/structure/clockwork/mania_motor,
		/obj/structure/clockwork/mending_motor,
		/obj/structure/clockwork/interdiction_lens,
		/obj/structure/clockwork/daemon,
		/obj/structure/clockwork/ark,
		/obj/structure/clockwork/eminence_spire,
		/obj/effect/clockwork_sigil,
		/obj/effect/clockwork_sigil/submission,
		/obj/effect/clockwork_sigil/transgression,
		/obj/effect/clockwork_sigil/transmission,
		/obj/effect/clockwork_sigil/vitality,
		/mob/living/simple_animal/hostile/clockwork,
		/mob/living/simple_animal/hostile/clockwork/anima_fragment,
		/mob/living/simple_animal/hostile/clockwork/beholder,
		/mob/living/simple_animal/hostile/clockwork/warrior_revenant,
		/mob/living/simple_animal/hostile/clockwork/general,
		/mob/living/simple_animal/hostile/clockwork/general/nezbere,
		/mob/living/simple_animal/hostile/clockwork/general/inath_neq,
		/mob/living/simple_animal/hostile/clockwork/general/sevtug,
		/mob/living/simple_animal/hostile/clockwork/general/nzcrentr,
		/mob/camera/eminence,
		/obj/mecha/combat/neovgre,
	)
	for(var/type in stub_types)
		var/instance = allocate(type)
		if(isnull(instance))
			TEST_FAIL("[type] could not be instantiated")

	var/obj/item/clockwork_slab/quickbind_target = new(run_loc_bottom_left)
	var/datum/action/item_action/clockwork_quickbind/quickbind = allocate(/datum/action/item_action/clockwork_quickbind, quickbind_target)
	allocated += quickbind_target
	TEST_ASSERT_NOTNULL(quickbind, "quickbind action could not be instantiated")

/datum/unit_test/clockwork_w0
	abstract_type = /datum/unit_test/clockwork_w0
	var/list/test_factions = list()

/datum/unit_test/clockwork_w0/Destroy()
	if(ticker && ticker.mode)
		for(var/datum/faction/f in test_factions)
			ticker.mode.factions -= f
	return ..()

/datum/unit_test/clockwork_w0/proc/make_faction()
	var/datum/faction/clockwork/faction = allocate(/datum/faction/clockwork)
	if(ticker && ticker.mode)
		ticker.mode.factions += faction
	test_factions += faction
	return faction

/datum/unit_test/clockwork_w0/proc/make_human(turf/T, name, faction, servant = FALSE)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T || run_loc_bottom_left)
	H.mind = new /datum/mind(name)
	H.mind.current = H
	if(servant)
		var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, faction, CLOCKWORK_SERVANT)
		H.mind.antag_roles[CLOCKWORK_SERVANT] = R
	return H

/datum/unit_test/clockwork_w0/proc/make_servant(turf/T, name, faction)
	return make_human(T, name, faction, TRUE)

/datum/unit_test/clockwork_w0/proc/give_slab(mob/living/carbon/human/H)
	var/obj/item/clockwork_slab/S = allocate(/obj/item/clockwork_slab, H.loc)
	H.put_in_hands(S)
	return S

/datum/unit_test/clockwork_w0/can_recite_refusals/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/non_servant = make_human(centre, "Non Servant", faction, FALSE)
	var/obj/item/clockwork_slab/non_slab = give_slab(non_servant)
	var/datum/clockwork_scripture/scripture = allocate(/datum/clockwork_scripture)
	TEST_ASSERT_NOTNULL(scripture.can_recite(non_servant, non_slab), "A non-servant should not be able to recite.")

	var/mob/living/carbon/human/servant = make_servant(get_step(centre, EAST), "Servant", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	servant.stat = UNCONSCIOUS
	TEST_ASSERT_NOTNULL(scripture.can_recite(servant, slab), "An unconscious servant should not be able to recite.")
	servant.stat = CONSCIOUS
	TEST_ASSERT_NULL(scripture.can_recite(servant, slab), "A servant should be able to recite a driver scripture.")

	var/obj/item/clockwork_slab/unheld = allocate(/obj/item/clockwork_slab, centre)
	TEST_ASSERT_NOTNULL(scripture.can_recite(servant, unheld), "A servant should need to hold the slab.")

	var/datum/clockwork_scripture/w0_tier_two/locked = allocate(/datum/clockwork_scripture/w0_tier_two)
	TEST_ASSERT_NOTNULL(locked.can_recite(servant, slab), "A locked tier should refuse recitation.")

	var/datum/clockwork_scripture/w0_metal/metal_scripture = allocate(/datum/clockwork_scripture/w0_metal)
	TEST_ASSERT_NOTNULL(metal_scripture.can_recite(servant, slab), "A scripture with metal cost should refuse without metal.")
	var/obj/item/stack/sheet/metal/metal = allocate(/obj/item/stack/sheet/metal, servant.loc, 1)
	servant.put_in_hands(metal)
	TEST_ASSERT_NULL(metal_scripture.can_recite(servant, slab), "Held metal should satisfy the metal cost.")

/datum/unit_test/clockwork_w0/gather_invokers/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/invoker = make_servant(centre, "Invoker", faction)
	var/mob/living/carbon/human/east = make_servant(get_step(centre, EAST), "East", faction)
	var/mob/living/carbon/human/south = make_servant(get_step(centre, SOUTH), "South", faction)
	var/mob/living/carbon/human/unconscious = make_servant(get_step(centre, NORTH), "Unconscious", faction)
	unconscious.stat = UNCONSCIOUS
	var/mob/living/carbon/human/non_servant = make_human(get_step(centre, WEST), "Mortal", faction, FALSE)
	var/turf/distant_turf = get_step(get_step(centre, EAST), EAST)
	var/mob/living/carbon/human/distant = make_servant(distant_turf, "Distant", faction)
	var/datum/clockwork_scripture/w0_multi/scripture = allocate(/datum/clockwork_scripture/w0_multi)

	var/list/gathered = scripture.gather_invokers(invoker)
	var/list/found = gathered[1]
	TEST_ASSERT_EQUAL(found.len, 3, "Gather should include the invoker and adjacent conscious servants only.")
	TEST_ASSERT_EQUAL(gathered[2], 3, "Living invokers should count one weight each.")
	TEST_ASSERT(invoker in found, "The invoker should be gathered.")
	TEST_ASSERT(east in found, "The adjacent conscious servant should be gathered.")
	TEST_ASSERT(south in found, "The adjacent conscious servant should be gathered.")
	TEST_ASSERT(!(unconscious in found), "An unconscious servant should not be gathered.")
	TEST_ASSERT(!(non_servant in found), "A non-servant should not be gathered.")
	TEST_ASSERT(!(distant in found), "A distant servant should not be gathered.")

	scripture.invokers_max = 2
	gathered = scripture.gather_invokers(invoker)
	TEST_ASSERT_EQUAL(gathered[1].len, 2, "Gather should stop at invokers_max.")
	TEST_ASSERT_EQUAL(gathered[2], 2, "Gather weight should stop at invokers_max.")

/datum/unit_test/clockwork_w0/cv_location/start()
	var/turf/T = get_test_centre()
	var/obj/structure/clockwork/cache = allocate(/obj/structure/clockwork/cache, T)
	TEST_ASSERT_EQUAL(cache.clockwork_cv(), CLOCK_CV_CACHE, "A cache should have its CV value.")
	TEST_ASSERT(cache.counts_for_cv(), "A cache on the station should count for CV.")
	TEST_ASSERT(clockwork_cv_location_valid(cache), "The station floor should be a valid CV location.")

	var/obj/item/plain = allocate(/obj/item, T)
	TEST_ASSERT_EQUAL(plain.clockwork_cv(), 0, "A plain atom should have no CV.")
	TEST_ASSERT(!plain.counts_for_cv(), "A plain atom should not count for CV.")

	var/old_z = map.zMainStation
	map.zMainStation = old_z + 1
	var/wrong_z_counts = cache.counts_for_cv()
	map.zMainStation = old_z
	TEST_ASSERT(!wrong_z_counts, "An atom off the station z-level should not count for CV.")

	var/area/old_area = get_area(T)
	T.set_area(new /area/asteroid)
	var/asteroid_counts = cache.counts_for_cv()
	T.set_area(old_area)
	TEST_ASSERT(!asteroid_counts, "An atom in an asteroid area should not count for CV.")

	T.set_area(new /area)
	var/space_counts = cache.counts_for_cv()
	T.set_area(old_area)
	TEST_ASSERT(!space_counts, "An atom in a space area should not count for CV.")

/datum/unit_test/clockwork_w0/held_by_ratvar/start()
	var/datum/mind/M = new /datum/mind("Clockwork Held Unit Test")
	var/mob/living/simple_animal/hostile/clockwork/construct = allocate(/mob/living/simple_animal/hostile/clockwork)
	construct.mind = M
	M.current = construct
	TEST_ASSERT(!is_held_by_ratvar(M), "An unharvested mind should not be held by Ratvar.")
	M.clockwork_harvested = TRUE
	TEST_ASSERT(is_held_by_ratvar(M), "A harvested mind in a clockwork body should be held by Ratvar.")

	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = allocate(/obj/item/device/mmi/posibrain/soul_vessel)
	var/mob/living/carbon/brain/brain = allocate(/mob/living/carbon/brain)
	brain.forceMove(vessel)
	brain.mind = M
	M.current = brain
	TEST_ASSERT(vessel.is_ratvar_held(), "A soul vessel should be held by Ratvar.")
	TEST_ASSERT(is_held_by_ratvar(M), "A harvested mind in a soul vessel should be held by Ratvar.")

	var/obj/item/device/mmi/mmi = allocate(/obj/item/device/mmi)
	brain.forceMove(mmi)
	TEST_ASSERT(!mmi.is_ratvar_held(), "A plain MMI should not be held by Ratvar.")
	TEST_ASSERT(!is_held_by_ratvar(M), "A harvested mind in a plain MMI should not be held by Ratvar.")
	brain.forceMove(get_test_centre())

/datum/unit_test/clockwork_w0/recite_guard_and_refund/start()
	var/datum/faction/clockwork/faction = make_faction()
	faction.add_components(CLOCK_BELLIGERENT, 2)
	var/mob/living/carbon/human/servant = make_servant(get_test_centre(), "Reciter", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)

	var/datum/clockwork_scripture/w0_failing/failing = allocate(/datum/clockwork_scripture/w0_failing)
	failing.consumed = list(CLOCK_BELLIGERENT = 1)
	TEST_ASSERT(!failing.recite(servant, slab), "A failing scripture should fail.")
	TEST_ASSERT(failing.invoked, "The failing scripture should have invoked.")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), 2, "A failed invoke should not spend components.")
	TEST_ASSERT(!servant.mind.clockwork_reciting, "The reciting flag should clear after failure.")

	var/datum/clockwork_scripture/w0_success/success = allocate(/datum/clockwork_scripture/w0_success)
	success.consumed = list(CLOCK_BELLIGERENT = 1)
	servant.mind.clockwork_reciting = TRUE
	TEST_ASSERT(!success.recite(servant, slab), "Reciting while already reciting should be refused.")
	TEST_ASSERT(!success.invoked, "A refused re-entry should not invoke.")
	servant.mind.clockwork_reciting = FALSE
	TEST_ASSERT(success.recite(servant, slab), "A valid scripture should succeed.")
	TEST_ASSERT(success.invoked, "The successful scripture should have invoked.")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), 1, "A successful invoke should spend components.")
	TEST_ASSERT(!servant.mind.clockwork_reciting, "The reciting flag should clear after success.")

	var/datum/clockwork_scripture/w0_draining/draining = allocate(/datum/clockwork_scripture/w0_draining)
	draining.consumed = list(CLOCK_BELLIGERENT = 1)
	TEST_ASSERT(!draining.recite(servant, slab), "A recite whose invoke drains the components should fail the re-check.")
	TEST_ASSERT(draining.invoked, "The draining scripture should have invoked before the re-check.")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), 0, "The component pool must stay empty after the failed re-check.")
	TEST_ASSERT(!servant.mind.clockwork_reciting, "The reciting flag should clear after the failed re-check.")

	var/datum/clockwork_scripture/w0_early_tick/early = allocate(/datum/clockwork_scripture/w0_early_tick)
	TEST_ASSERT(!early.channel_check(servant, slab, list(servant), servant, TRUE, get_turf(servant), slab, slab.loc, TRUE, slab, null), "The early-completion tick should stop the channel.")
	TEST_ASSERT(early.channel_completed_early, "The early-completion tick should mark the channel as completed early.")

/datum/unit_test/clockwork_w0/faction_destroy/start()
	var/datum/faction/clockwork/faction = new
	TEST_ASSERT(faction in factions_with_hud_icons, "A faction with HUD icons should register itself.")
	qdel(faction)
	TEST_ASSERT(!(faction in factions_with_hud_icons), "Destroy should remove the faction from factions_with_hud_icons.")

/datum/unit_test/clockwork_w0/construct_hook/start()
	var/mob/living/simple_animal/hostile/clockwork/construct = allocate(/mob/living/simple_animal/hostile/clockwork)
	TEST_ASSERT(construct.is_clockwork_construct(), "A clockwork construct should be a construct.")
	var/mob/living/simple_animal/hostile/clockwork/general/general = allocate(/mob/living/simple_animal/hostile/clockwork/general)
	TEST_ASSERT(!general.is_clockwork_construct(), "A general should not count as a construct.")
	var/mob/living/silicon/robot/mommi/cogspider/spider = allocate(/mob/living/silicon/robot/mommi/cogspider)
	TEST_ASSERT(!spider.is_clockwork_construct(), "An ordinary cogspider should not count as a clockwork construct.")

/datum/clockwork_scripture/w0_tier_two
	tier = CLOCK_TIER_SCRIPT

/datum/clockwork_scripture/w0_metal
	metal_cost = 1

/datum/clockwork_scripture/w0_multi
	invokers_required = 2
	invokers_max = 4

/datum/clockwork_scripture/w0_failing
	var/invoked = FALSE

/datum/clockwork_scripture/w0_failing/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	invoked = TRUE
	return FALSE

/datum/clockwork_scripture/w0_success
	var/invoked = FALSE

/datum/clockwork_scripture/w0_success/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	invoked = TRUE
	return TRUE

/obj/structure/clockwork/w0_weight_structure
/obj/structure/clockwork/w0_weight_structure/invoker_weight()
	return CLOCK_MACHINE_INVOKER_WEIGHT

/datum/clockwork_scripture/w0_weight_scripture
	invokers_required = 2

/datum/unit_test/clockwork_invoker_weight
	var/datum/faction/clockwork/faction = null

/datum/unit_test/clockwork_invoker_weight/Destroy()
	if(faction && ticker && ticker.mode)
		ticker.mode.factions -= faction
	return ..()

/datum/unit_test/clockwork_invoker_weight/start()
	faction = allocate(/datum/faction/clockwork)
	if(ticker && ticker.mode)
		ticker.mode.factions += faction
	var/turf/centre = get_test_centre()
	var/turf/near_turf = get_step(centre, EAST)
	var/mob/living/carbon/human/servant = allocate(/mob/living/carbon/human, centre)
	servant.mind = new /datum/mind("Clockwork Invoker Weight")
	servant.mind.current = servant
	var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, faction, CLOCKWORK_SERVANT)
	servant.mind.antag_roles[CLOCKWORK_SERVANT] = R
	var/obj/item/clockwork_slab/slab = allocate(/obj/item/clockwork_slab, centre)
	servant.put_in_hands(slab)
	var/obj/structure/clockwork/w0_weight_structure/structure = allocate(/obj/structure/clockwork/w0_weight_structure, near_turf)
	var/datum/clockwork_scripture/w0_weight_scripture/scripture = allocate(/datum/clockwork_scripture/w0_weight_scripture)

	var/list/gathered = scripture.gather_invokers(servant)
	TEST_ASSERT_EQUAL(gathered[1].len, 1, "A lone servant is one living invoker.")
	TEST_ASSERT_EQUAL(gathered[2], 2, "A lone servant beside a weight-1 machine should meet invokers_required of two.")
	TEST_ASSERT_NULL(scripture.can_recite(servant, slab), "The servant and machine chorus should be able to recite.")

	var/datum/clockwork_scripture/w0_channel_weight/weighted = allocate(/datum/clockwork_scripture/w0_channel_weight)
	TEST_ASSERT(weighted.recite(servant, slab), "The weighted scripture should complete.")
	TEST_ASSERT_EQUAL(weighted.seen_channel_weight, 2, "get_channel_time should see the pre-channel invoker weight.")

	scripture.living_invokers_only = TRUE
	TEST_ASSERT_EQUAL(scripture.gather_invokers(servant)[2], 1, "living_invokers_only should ignore machine weight.")
	TEST_ASSERT_NOTNULL(scripture.can_recite(servant, slab), "living_invokers_only should refuse a machine chorus.")
	scripture.living_invokers_only = FALSE

	var/turf/far_turf = get_step(get_step(get_step(get_step(centre, WEST), WEST), WEST), WEST)
	structure.forceMove(far_turf)
	gathered = scripture.gather_invokers(servant)
	TEST_ASSERT_EQUAL(gathered[2], 1, "A structure outside CLOCK_MACHINE_INVOKER_RANGE should not add weight.")
	TEST_ASSERT_NOTNULL(scripture.can_recite(servant, slab), "An out-of-range structure should not meet the requirement.")
	structure.forceMove(near_turf)

	scripture.min_living_invokers = CLOCK_ARK_MIN_LIVING_INVOKERS
	gathered = scripture.gather_invokers(servant)
	TEST_ASSERT_EQUAL(gathered[2], 2, "The machine weight should still meet invokers_required.")
	TEST_ASSERT(gathered[1].len < scripture.min_living_invokers, "One servant should not meet the living requirement.")
	TEST_ASSERT_NOTNULL(scripture.can_recite(servant, slab), "Machines alone should not satisfy the living invoker requirement.")

	var/mob/living/carbon/human/non_servant = allocate(/mob/living/carbon/human, get_step(near_turf, EAST))
	gathered = scripture.gather_invokers(non_servant)
	TEST_ASSERT_EQUAL(gathered[1].len, 0, "A non-servant should not be a living invoker.")
	TEST_ASSERT_EQUAL(gathered[2], 1, "A non-servant should not count living weight.")
	TEST_ASSERT_NOTNULL(scripture.can_recite(non_servant, slab), "A non-servant should not be able to recite.")

	scripture.min_living_invokers = CLOCK_MIN_LIVING_INVOKERS
	structure.health = 0
	TEST_ASSERT_EQUAL(scripture.gather_invokers(servant)[2], 1, "A broken structure should add no weight.")
	structure.health = null
	var/area/old_area = get_area(near_turf)
	var/area/powered_area = new /area/asteroid
	powered_area.requires_power = TRUE
	powered_area.power_equip = FALSE
	near_turf.set_area(powered_area)
	structure.needs_apc_power = TRUE
	TEST_ASSERT_EQUAL(scripture.gather_invokers(servant)[2], 1, "An unpowered structure should add no weight.")
	powered_area.power_equip = TRUE
	TEST_ASSERT_EQUAL(scripture.gather_invokers(servant)[2], 2, "A powered structure should add weight.")
	near_turf.set_area(old_area)
	structure.needs_apc_power = FALSE

	scripture.invokers_max = 3
	var/mob/living/simple_animal/hostile/clockwork/w0_weight_construct/construct = allocate(/mob/living/simple_animal/hostile/clockwork/w0_weight_construct)
	construct.forceMove(get_turf(servant))
	TEST_ASSERT_EQUAL(scripture.gather_invokers(servant)[2], 3, "A conscious weight construct should add weight.")
	construct.stat = UNCONSCIOUS
	TEST_ASSERT_EQUAL(scripture.gather_invokers(servant)[2], 2, "An unconscious construct should add no weight.")
	construct.stat = DEAD
	TEST_ASSERT_EQUAL(scripture.gather_invokers(servant)[2], 2, "A dead construct should add no weight.")

/mob/living/simple_animal/hostile/clockwork/w0_weight_construct
/mob/living/simple_animal/hostile/clockwork/w0_weight_construct/invoker_weight()
	return CLOCK_MACHINE_INVOKER_WEIGHT

/datum/clockwork_scripture/w0_ghost
	needs_ghost = TRUE

/datum/clockwork_scripture/w0_hour
	channel_time = 100

#if UNIT_TESTS_ENABLED
#ifndef CLOCKWORK_W6_BODIES
var/global/list/unit_test_clockwork_hour_areas = list()

/proc/clockwork_hour_active(area/A)
	return (A in unit_test_clockwork_hour_areas)
#endif
#endif

/datum/unit_test/clockwork_w0/hour_channel_time/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/mob/living/carbon/human/servant = make_servant(get_test_centre(), "Hour Reciter", faction)
	var/datum/clockwork_scripture/w0_hour/scripture = allocate(/datum/clockwork_scripture/w0_hour)
	TEST_ASSERT_EQUAL(scripture.get_channel_time(servant, list(servant)), scripture.channel_time, "Off-hour channel time should stay base.")
#if UNIT_TESTS_ENABLED
#ifndef CLOCKWORK_W6_BODIES
	var/area/A = get_area(servant)
	unit_test_clockwork_hour_areas += A
	TEST_ASSERT_EQUAL(scripture.get_channel_time(servant, list(servant)), scripture.channel_time * CLOCK_HOUR_CHANNEL_MULT, "Ratvar's Hour should shorten the channel time.")
	unit_test_clockwork_hour_areas -= A
#endif
#endif

/datum/clockwork_scripture/w0_draining
	var/invoked = FALSE

/datum/clockwork_scripture/w0_draining/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	invoked = TRUE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.spend_components(list(CLOCK_BELLIGERENT = 1), S)
	return TRUE

/datum/clockwork_scripture/w0_early_tick
/datum/clockwork_scripture/w0_early_tick/on_channel_tick(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	return CLOCK_CHANNEL_COMPLETED_EARLY

/datum/clockwork_scripture/w0_channel_weight
	invokers_required = 2
	var/seen_channel_weight = -1

/datum/clockwork_scripture/w0_channel_weight/get_channel_time(mob/living/invoker, list/invokers)
	seen_channel_weight = total_invoker_weight
	return 0

/datum/clockwork_scripture/w0_channel_weight/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	return TRUE

/datum/unit_test/clockwork_w0/recite_lock_self_heal/start()
	var/datum/faction/clockwork/faction = make_faction()
	var/mob/living/carbon/human/servant = make_servant(get_test_centre(), "Locked Reciter", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	var/datum/clockwork_scripture/w0_success/success = allocate(/datum/clockwork_scripture/w0_success)
	servant.mind.clockwork_reciting = TRUE
	servant.mind.clockwork_recite_expires = world.time - 1
	TEST_ASSERT(success.recite(servant, slab), "An expired recital lock should not block a new recital.")
	TEST_ASSERT(!servant.mind.clockwork_reciting, "The expired lock should be cleared after the recital.")
	TEST_ASSERT_EQUAL(servant.mind.clockwork_recite_expires, 0, "The lock deadline should clear with the lock.")

	var/datum/clockwork_scripture/w0_ghost/ghost_scripture = allocate(/datum/clockwork_scripture/w0_ghost)
	var/datum/mind/original_mind = servant.mind
	ghost_scripture.reciting_mind = original_mind
	original_mind.clockwork_reciting = TRUE
	original_mind.clockwork_recite_expires = world.time + CLOCK_RECITE_LOCK_TIMEOUT
	servant.mind = null
	TEST_ASSERT(!ghost_scripture.ghost_recruited(null, null, list(), null), "No ghost should fail the recruiter callback.")
	TEST_ASSERT(!original_mind.clockwork_reciting, "The recruiter callback should clear the held mind's lock even when the mob is mindless.")
	TEST_ASSERT_EQUAL(original_mind.clockwork_recite_expires, 0, "The held mind's lock deadline should clear.")

#ifndef CLOCKWORK_API_BODIES

/datum/unit_test/clockwork_w0/dynamic_stub
	uses_test_area = FALSE

/datum/unit_test/clockwork_w0/dynamic_stub/start()
	var/datum/gamemode/previous_mode = ticker.mode
	var/datum/gamemode/dynamic/dynamic = new
	ticker.mode = dynamic
	dynamic.high_pop_limit = 45
	dynamic.roundstart_pop_ready = 50
	var/datum/dynamic_ruleset/roundstart/clockwork/round_rule = allocate(/datum/dynamic_ruleset/roundstart/clockwork)
	var/datum/dynamic_ruleset/midround/clockwork/mid_rule = allocate(/datum/dynamic_ruleset/midround/clockwork)
	for(var/i = 0 to 10)
		dynamic.threat_level = i * 10
		dynamic.threat = dynamic.threat_level
		dynamic.midround_threat_level = dynamic.threat_level
		dynamic.midround_threat = dynamic.threat_level
		dynamic.high_pop_limit = 0
		TEST_ASSERT(!round_rule.acceptable(), "The roundstart clockwork stub was acceptable at threat [dynamic.threat_level] (high pop).")
		TEST_ASSERT(!mid_rule.acceptable(), "The midround clockwork stub was acceptable at threat [dynamic.midround_threat_level] (high pop).")
		dynamic.high_pop_limit = 1000
		TEST_ASSERT(!round_rule.acceptable(), "The roundstart clockwork stub was acceptable at threat [dynamic.threat_level] (low pop).")
		TEST_ASSERT(!mid_rule.acceptable(), "The midround clockwork stub was acceptable at threat [dynamic.midround_threat_level] (low pop).")
	dynamic.high_pop_limit = 45
	dynamic.threat_level = 100
	dynamic.threat = 100
	dynamic.roundstart_rules = list(round_rule)
	dynamic.executed_rules = list()
	dynamic.candidates = list()
	TEST_ASSERT(!dynamic.roundstart(), "Dynamic roundstart should not draft the clockwork stub.")
	TEST_ASSERT(!length(dynamic.executed_rules), "Dynamic roundstart executed a ruleset with only the clockwork stub drafted.")
	ticker.mode = previous_mode
	qdel(dynamic)

#endif
