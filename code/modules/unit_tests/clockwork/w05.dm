/datum/faction/clockwork/w5_test_faction
	var/list/test_structures = list()

/datum/faction/clockwork/w5_test_faction/tier_unlocked(tier)
	return TRUE

/datum/faction/clockwork/w5_test_faction/register_structure(atom/S)
	if(!S || (S in test_structures))
		return
	test_structures += S

/datum/faction/clockwork/w5_test_faction/unregister_structure(atom/S)
	test_structures -= S

/datum/faction/clockwork/w5_test_faction/count_structures(path, powered_only = FALSE)
	var/count = 0
	if(!path)
		return 0
	for(var/atom/S in test_structures)
		if(QDELETED(S) || !istype(S, path) || !clockwork_cv_location_valid(S))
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

/obj/item/weapon/cell/w5_test
	var/init_charge = 10000
	var/init_maxcharge = 10000

/obj/item/weapon/cell/w5_test/New()
	maxcharge = init_maxcharge
	charge = init_charge

/obj/machinery/power/apc/w5_test/New()
	cell = new /obj/item/weapon/cell/w5_test(src)

/mob/dead/observer/w5_test
	var/reconnect_allowed = FALSE

/mob/dead/observer/w5_test/can_reenter_corpse()
	return reconnect_allowed

/mob/living/carbon/human/w5_construct_test
/mob/living/carbon/human/w5_construct_test/is_clockwork_construct()
	return TRUE

/obj/effect/w5_test_rift

/datum/clockwork_scripture/celestial_rift/w5_test_success
	id = null
/datum/clockwork_scripture/celestial_rift/w5_test_success/open_rift(mob/living/invoker)
	return new /obj/effect/w5_test_rift(get_turf(invoker))

/datum/clockwork_scripture/celestial_rift/w5_test_fail
	id = null
/datum/clockwork_scripture/celestial_rift/w5_test_fail/open_rift(mob/living/invoker)
	return null

/datum/unit_test/clockwork_w5
	abstract_type = /datum/unit_test/clockwork_w5
	var/list/test_factions = list()
	var/list/test_ghosts = list()
	var/area/modified_area = null
	var/old_requires_power = null
	var/old_always_unpowered = null
	var/old_power_equip = null
	var/old_power_light = null
	var/old_power_environ = null
	var/old_areaapc = null

/datum/unit_test/clockwork_w5/Destroy()
	for(var/datum/faction/f in test_factions)
		if(ticker && ticker.mode)
			ticker.mode.factions -= f
	for(var/mob/G in test_ghosts)
		player_list -= G
	test_ghosts.Cut()
	if(modified_area)
		modified_area.requires_power = old_requires_power
		modified_area.always_unpowered = old_always_unpowered
		modified_area.power_equip = old_power_equip
		modified_area.power_light = old_power_light
		modified_area.power_environ = old_power_environ
		modified_area.set_apc(old_areaapc)
		modified_area = null
	return ..()

/datum/unit_test/clockwork_w5/proc/make_faction(tier_open = TRUE)
	var/datum/faction/clockwork/faction
	if(tier_open)
		faction = allocate(/datum/faction/clockwork/w5_test_faction)
	else
		faction = allocate(/datum/faction/clockwork)
	if(ticker && ticker.mode)
		ticker.mode.factions += faction
	test_factions += faction
	return faction

/datum/unit_test/clockwork_w5/proc/make_human(turf/T, name, faction, servant = FALSE)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T || run_loc_bottom_left)
	H.mind = new /datum/mind(name)
	H.mind.current = H
	H.name = name
	H.real_name = name
	// Unit test turfs are unlit; Life is not running to light them for view().
	H.see_in_dark = 8
	if(servant)
		var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, faction, CLOCKWORK_SERVANT)
		H.mind.antag_roles[CLOCKWORK_SERVANT] = R
	return H

/datum/unit_test/clockwork_w5/proc/make_servant(turf/T, name, faction)
	return make_human(T, name, faction, TRUE)

/datum/unit_test/clockwork_w5/proc/give_slab(mob/living/carbon/human/H)
	var/obj/item/clockwork_slab/S = allocate(/obj/item/clockwork_slab, H.loc)
	H.put_in_hands(S)
	return S

/datum/unit_test/clockwork_w5/proc/fill_components(datum/faction/clockwork/faction)
	for(var/id in CLOCK_COMPONENT_IDS)
		faction.add_components(id, 10)

/datum/unit_test/clockwork_w5/proc/snapshot_components(datum/faction/clockwork/faction)
	var/list/snap = list()
	for(var/id in CLOCK_COMPONENT_IDS)
		snap[id] = faction.get_components(id)
	return snap

#ifndef CLOCKWORK_API_BODIES
/datum/faction/clockwork/w5_gate_faction
	parent_type = /datum/faction/clockwork/w5_test_faction
	var/list/unlocked_tiers = list()
	var/highest_tier = CLOCK_TIER_DRIVER

/datum/faction/clockwork/w5_gate_faction/station_cv()
	var/total = 0
	for(var/atom/S in test_structures)
		if(!QDELETED(S) && S.counts_for_cv())
			total += round(S.clockwork_cv() * S.clockwork_cv_multiplier)
	return total

/datum/faction/clockwork/w5_gate_faction/tier_unlocked(tier)
	if(!tier || tier <= CLOCK_TIER_DRIVER)
		return TRUE
	if(tier in unlocked_tiers)
		return TRUE
	var/can_unlock = FALSE
	if(tier == CLOCK_TIER_SCRIPT)
		can_unlock = count_structures(/obj/structure/clockwork/cache) >= CLOCK_SCRIPTS_CACHES && station_cv() >= CLOCK_SCRIPTS_CV
	else if(tier == CLOCK_TIER_APPLICATION)
		can_unlock = count_structures(/obj/structure/clockwork/cache) >= CLOCK_APPS_CACHES && station_cv() >= CLOCK_APPS_CV && count_structures(/obj/structure/clockwork/obelisk) >= CLOCK_APPS_OBELISKS
	if(!can_unlock)
		return FALSE
	unlocked_tiers += tier
	if(tier > highest_tier)
		highest_tier = tier
	return TRUE
#endif

/datum/unit_test/clockwork_w5/proc/check_paid(datum/faction/clockwork/faction, list/costs, list/before)
	for(var/id in CLOCK_COMPONENT_IDS)
		var/expected = before[id] - (costs && costs[id] ? costs[id] : 0)
		if(faction.get_components(id) != expected)
			fail("Component [id] was [faction.get_components(id)], expected [expected].")

/datum/unit_test/clockwork_w5/proc/attack_log_has(mob/M, needle)
	for(var/entry in M.attack_log)
		if(findtext(entry, needle))
			return TRUE
	return FALSE

/datum/unit_test/clockwork_w5/proc/modify_test_area(area/A)
	modified_area = A
	old_requires_power = A.requires_power
	old_always_unpowered = A.always_unpowered
	old_power_equip = A.power_equip
	old_power_light = A.power_light
	old_power_environ = A.power_environ
	old_areaapc = A.areaapc
	A.requires_power = TRUE
	A.always_unpowered = FALSE
	A.power_equip = TRUE
	A.power_light = TRUE
	A.power_environ = TRUE

/datum/unit_test/clockwork_w5/proc/make_ghost(turf/T, datum/mind/mind, reconnect = FALSE)
	var/mob/dead/observer/w5_test/G = allocate(/mob/dead/observer/w5_test, T)
	G.forceMove(T)
	G.mind = mind
	G.reconnect_allowed = reconnect
	player_list += G
	test_ghosts += G
	return G

/datum/unit_test/clockwork_w5/metadata
/datum/unit_test/clockwork_w5/metadata/proc/check_scripture(id, expected_type, list/expected_cost, invokers_required, invokers_max, channel_time, metal_cost, object_path, living_only, needs_ghost, expected_tier = CLOCK_TIER_APPLICATION)
	var/datum/clockwork_scripture/S = get_clockwork_scripture(id)
	if(isnull(S))
		fail("Missing scripture [id].")
		return
	if(S.type != expected_type)
		fail("Scripture [id] type was [S.type], expected [expected_type].")
	if(S.tier != expected_tier)
		fail("Scripture [id] tier was [S.tier], expected [expected_tier].")
	if(S.held && length(S.held))
		fail("Scripture [id] should not have held components.")
	if(!S.consumed || length(S.consumed) != length(expected_cost))
		fail("Scripture [id] cost list length did not match.")
	else
		for(var/cost_id in expected_cost)
			if(S.consumed[cost_id] != expected_cost[cost_id])
				fail("Scripture [id] cost for [cost_id] was [S.consumed[cost_id]], expected [expected_cost[cost_id]].")
	if(S.invokers_required != invokers_required)
		fail("Scripture [id] invokers_required was [S.invokers_required], expected [invokers_required].")
	if(S.invokers_max != invokers_max)
		fail("Scripture [id] invokers_max was [S.invokers_max], expected [invokers_max].")
	if(S.channel_time != channel_time)
		fail("Scripture [id] channel_time was [S.channel_time], expected [channel_time].")
	if(S.metal_cost != metal_cost)
		fail("Scripture [id] metal_cost was [S.metal_cost], expected [metal_cost].")
	if(S.object_path != object_path)
		fail("Scripture [id] object_path was [S.object_path], expected [object_path].")
	if(S.living_invokers_only != living_only)
		fail("Scripture [id] living_invokers_only was [S.living_invokers_only], expected [living_only].")
	if(S.needs_ghost != needs_ghost)
		fail("Scripture [id] needs_ghost was [S.needs_ghost], expected [needs_ghost].")
	if(!S.name || !S.plain_role || !S.desc)
		fail("Scripture [id] is missing display text.")

/datum/unit_test/clockwork_w5/metadata/start()
	check_scripture(CLOCK_SCRIPTURE_ANIMA_FRAGMENT, /datum/clockwork_scripture/anima_fragment, CLOCK_COST_ANIMA, CLOCK_ANIMA_INVOKERS, 0, CLOCK_ANIMA_CHANNEL, CLOCK_ANIMA_METAL, /mob/living/simple_animal/hostile/clockwork/anima_fragment, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_SIGILS_OF_TRANSMISSION, /datum/clockwork_scripture/sigils_of_transmission, CLOCK_COST_TRANSMISSION, 1, INFINITY, CLOCK_TRANSMISSION_CHANNEL, 0, null, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_MEMORY_ALLOCATION, /datum/clockwork_scripture/memory_allocation, CLOCK_COST_MEMORY, 1, 0, CLOCK_MEMORY_CHANNEL, 0, null, FALSE, TRUE)
	check_scripture(CLOCK_SCRIPTURE_INTERDICTION_LENS, /datum/clockwork_scripture/interdiction_lens, CLOCK_COST_LENS, CLOCK_LENS_INVOKERS, 0, CLOCK_LENS_CHANNEL, 0, /obj/structure/clockwork/interdiction_lens, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_MANIA_MOTOR, /datum/clockwork_scripture/mania_motor, CLOCK_COST_MANIA, CLOCK_MANIA_INVOKERS, 0, CLOCK_MANIA_CHANNEL, 0, /obj/structure/clockwork/mania_motor, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_RATVARS_GAVEL, /datum/clockwork_scripture/ratvars_gavel, CLOCK_COST_GAVEL, CLOCK_GAVEL_INVOKERS, 0, CLOCK_GAVEL_CHANNEL, 0, null, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_CLOCKWORK_OBELISK, /datum/clockwork_scripture/clockwork_obelisk, CLOCK_COST_OBELISK, 1, 0, CLOCK_OBELISK_CHANNEL, CLOCK_OBELISK_METAL, /obj/structure/clockwork/obelisk, FALSE, FALSE, CLOCK_TIER_SCRIPT)
	check_scripture(CLOCK_SCRIPTURE_MENDING_MOTOR, /datum/clockwork_scripture/mending_motor, CLOCK_COST_MENDING, CLOCK_MENDING_INVOKERS, 0, CLOCK_MENDING_CHANNEL, CLOCK_MENDING_METAL, /obj/structure/clockwork/mending_motor, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_VITALITY_MATRIX, /datum/clockwork_scripture/vitality_matrix, CLOCK_COST_VITALITY, CLOCK_VITALITY_MIN_INVOKERS, CLOCK_VITALITY_MAX_INVOKERS, CLOCK_VITALITY_CHANNEL, 0, null, TRUE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_TINKERERS_DAEMON, /datum/clockwork_scripture/tinkerers_daemon, CLOCK_COST_DAEMON, 1, 0, CLOCK_DAEMON_CHANNEL, CLOCK_DAEMON_METAL, /obj/structure/clockwork/daemon, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_CELESTIAL_RIFT, /datum/clockwork_scripture/celestial_rift, CLOCK_COST_RIFT, CLOCK_RIFT_INVOKERS, 0, CLOCK_RIFT_CHANNEL, 0, null, FALSE, FALSE)
	var/datum/clockwork_scripture/vitality_matrix/vitality = get_clockwork_scripture(CLOCK_SCRIPTURE_VITALITY_MATRIX)
	var/datum/clockwork_scripture/celestial_rift/rift = get_clockwork_scripture(CLOCK_SCRIPTURE_CELESTIAL_RIFT)
	if(!length(vitality.invocation))
		fail("Vitality Matrix has no invocation line for its chant.")
	if(!length(rift.invocation))
		fail("Celestial Rift has no invocation line for its chant.")

/datum/unit_test/clockwork_w5/refusals/start()
	var/datum/faction/clockwork/locked = make_faction(FALSE)
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/locked_servant = make_servant(centre, "Locked Servant", locked)
	var/obj/item/clockwork_slab/locked_slab = give_slab(locked_servant)
	var/datum/clockwork_scripture/locked_scripture = get_clockwork_scripture(CLOCK_SCRIPTURE_ANIMA_FRAGMENT)
	var/locked_reason = locked_scripture.can_recite(locked_servant, locked_slab)
	if(isnull(locked_reason))
		fail("A locked application tier was allowed to recite.")
	if(!findtext(locked_reason, "unlocked"))
		fail("Locked tier refusal did not say it was locked: [locked_reason]")
	if(ticker && ticker.mode)
		ticker.mode.factions -= locked
	qdel(locked_servant)
	qdel(locked_slab)

	modify_test_area(get_area(centre))
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/mob/living/carbon/human/servant = make_servant(centre, "W5 Servant", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	fill_components(faction)
	var/obj/item/stack/sheet/metal/metal = allocate(/obj/item/stack/sheet/metal, servant.loc, 60)
	servant.put_in_hands(metal)

	var/datum/clockwork_scripture/anima_fragment/anima = get_clockwork_scripture(CLOCK_SCRIPTURE_ANIMA_FRAGMENT)
	var/weight_reason = anima.can_recite(servant, slab)
	if(isnull(weight_reason))
		fail("Anima Fragment was allowed without enough invoker weight.")
	if(!findtext(weight_reason, "More servants"))
		fail("Weight refusal was unexpected: [weight_reason]")

	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, get_step(servant, EAST))
	obelisk.anchored = TRUE
	if(anima.can_recite(servant, slab))
		fail("A powered real obelisk should have allowed Anima Fragment.")

	var/datum/clockwork_scripture/vitality_matrix/vitality = get_clockwork_scripture(CLOCK_SCRIPTURE_VITALITY_MATRIX)
	if(!vitality.living_invokers_only)
		fail("Vitality Matrix must be living-invokers-only.")
	var/list/vitality_gather = vitality.gather_invokers(servant)
	if(vitality_gather[2] != 1)
		fail("Living-only Vitality Matrix counted machine weight: [vitality_gather[2]]")
	var/vitality_reason = vitality.can_recite(servant, slab)
	if(isnull(vitality_reason))
		fail("Vitality Matrix was allowed with only one living servant and machines.")
	make_servant(get_step(servant, SOUTH), "W5 Helper", faction)
	var/still_blocked = vitality.can_recite(servant, slab)
	if(still_blocked)
		fail("Vitality Matrix refusal did not clear when a second living servant joined: [still_blocked]")

	qdel(obelisk)
	var/datum/clockwork_scripture/tinkerers_daemon/daemon = get_clockwork_scripture(CLOCK_SCRIPTURE_TINKERERS_DAEMON)
	var/daemon_reason = daemon.can_recite(servant, slab)
	if(isnull(daemon_reason))
		fail("Daemon placement without a cache was allowed.")
	daemon.channel_time = 0
	var/list/before = snapshot_components(faction)
	if(daemon.recite(servant, slab))
		fail("Daemon recited without a cache.")
	check_paid(faction, null, before)
	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache, get_step(servant, WEST))
	if(daemon.can_recite(servant, slab))
		fail("Daemon placement was refused with a cache present.")
	qdel(cache)

/datum/unit_test/clockwork_w5/obelisk_weight/start()
	var/turf/centre = get_test_centre()
	var/area/A = get_area(centre)
	modify_test_area(A)
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/mob/living/carbon/human/servant = make_servant(centre, "Obelisk Servant", faction)
	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, get_step(servant, EAST))
	obelisk.anchored = TRUE
	var/datum/clockwork_scripture/anima_fragment/anima = get_clockwork_scripture(CLOCK_SCRIPTURE_ANIMA_FRAGMENT)
	var/list/gathered = anima.gather_invokers(servant)
	if(gathered[2] != 2)
		fail("A powered real obelisk did not add invoker weight against a lone servant: [gathered[2]]")
	A.power_equip = FALSE
	gathered = anima.gather_invokers(servant)
	if(gathered[2] != 1)
		fail("An unpowered obelisk still added invoker weight: [gathered[2]]")
	A.power_equip = TRUE
	gathered = anima.gather_invokers(servant)
	if(gathered[2] != 2)
		fail("Power restored did not restore obelisk invoker weight: [gathered[2]]")

/datum/unit_test/clockwork_w5/obelisk_script_tier/start()
	var/turf/centre = get_test_centre()
	var/datum/faction/clockwork/faction = null
#ifdef CLOCKWORK_API_BODIES
	faction = allocate(/datum/faction/clockwork)
#else
	faction = allocate(/datum/faction/clockwork/w5_gate_faction)
#endif
	if(!faction)
		fail("Could not create the faction.")
		return
	if(ticker && ticker.mode)
		ticker.mode.factions += faction
	test_factions += faction

	allocate(/obj/structure/clockwork/cache, get_step(centre, WEST))
	var/obj/structure/clockwork/warden/seed_warden = allocate(/obj/structure/clockwork/warden, get_step(centre, SOUTH))
	if(!faction.tier_unlocked(CLOCK_TIER_SCRIPT))
		fail("Scripts did not unlock with one cache and [CLOCK_SCRIPTS_CV] CV.")
	if(faction.tier_unlocked(CLOCK_TIER_APPLICATION))
		fail("Applications unlocked before the obelisk gate was met.")
	qdel(seed_warden)
	allocate(/obj/structure/clockwork/cache, get_step(centre, EAST))
	allocate(/obj/structure/clockwork/cache, get_step(centre, NORTH))
	if(faction.tier_unlocked(CLOCK_TIER_APPLICATION))
		fail("Applications unlocked before the obelisk was built.")
	if(faction.count_structures(/obj/structure/clockwork/cache) != CLOCK_APPS_CACHES)
		fail("Expected [CLOCK_APPS_CACHES] caches, counted [faction.count_structures(/obj/structure/clockwork/cache)].")

	var/mob/living/carbon/human/servant = make_servant(centre, "W5 Obelisk Builder", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	var/starting_metal = CLOCK_OBELISK_METAL * 2
	var/obj/item/stack/sheet/metal/metal = allocate(/obj/item/stack/sheet/metal, servant.loc, starting_metal)
	servant.put_in_hands(metal)
	fill_components(faction)
	var/list/before = snapshot_components(faction)
	var/datum/clockwork_scripture/clockwork_obelisk/scripture = get_clockwork_scripture(CLOCK_SCRIPTURE_CLOCKWORK_OBELISK)
	if(scripture.tier != CLOCK_TIER_SCRIPT)
		fail("Clockwork Obelisk tier was [scripture.tier], expected Scripts.")
	scripture.channel_time = 0
	if(!scripture.recite(servant, slab))
		fail("Clockwork Obelisk could not be recited with Scripts unlocked.")
	check_paid(faction, CLOCK_COST_OBELISK, before)
	if(metal.amount != starting_metal - CLOCK_OBELISK_METAL)
		fail("Clockwork Obelisk metal was [metal.amount], expected [starting_metal - CLOCK_OBELISK_METAL].")
	var/obj/structure/clockwork/obelisk/obelisk = locate(/obj/structure/clockwork/obelisk) in centre
	if(!obelisk)
		fail("Clockwork Obelisk scripture did not build an obelisk.")
		return
	if(faction.station_cv() < CLOCK_APPS_CV)
		fail("Station CV after the obelisk was [faction.station_cv()], expected at least [CLOCK_APPS_CV].")
	if(faction.count_structures(/obj/structure/clockwork/obelisk) < CLOCK_APPS_OBELISKS)
		fail("Obelisk count did not satisfy the Applications gate.")
	if(!faction.tier_unlocked(CLOCK_TIER_APPLICATION))
		fail("Applications did not unlock with [CLOCK_APPS_CACHES] caches, [CLOCK_APPS_CV] CV and an obelisk.")

/datum/unit_test/clockwork_w5/object_spells/start()
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(centre, "W5 Builder", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	var/obj/item/stack/sheet/metal/metal = allocate(/obj/item/stack/sheet/metal, servant.loc, 200)
	servant.put_in_hands(metal)
	var/expected_metal = 200

	fill_components(faction)
	var/list/before = snapshot_components(faction)
	var/datum/clockwork_scripture/anima_fragment/anima = get_clockwork_scripture(CLOCK_SCRIPTURE_ANIMA_FRAGMENT)
	if(!anima.finish_recital(servant, slab, list(servant)))
		fail("Anima Fragment failed to finish.")
	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/shell = locate(/mob/living/simple_animal/hostile/clockwork/anima_fragment) in get_turf(servant)
	if(!shell)
		fail("Anima Fragment did not spawn a shell.")
	else
		if(shell.mind)
			fail("Anima Fragment shell spawned with a mind already inside.")
		qdel(shell)
	expected_metal -= CLOCK_ANIMA_METAL
	check_paid(faction, CLOCK_COST_ANIMA, before)
	if(metal.amount != expected_metal)
		fail("Anima Fragment metal was [metal.amount], expected [expected_metal].")

	fill_components(faction)
	before = snapshot_components(faction)
	var/datum/clockwork_scripture/interdiction_lens/lens = get_clockwork_scripture(CLOCK_SCRIPTURE_INTERDICTION_LENS)
	if(!lens.finish_recital(servant, slab, list(servant)))
		fail("Interdiction Lens failed to finish.")
	var/obj/structure/clockwork/interdiction_lens/lens_obj = locate(/obj/structure/clockwork/interdiction_lens) in get_turf(servant)
	if(!lens_obj)
		fail("Interdiction Lens did not spawn.")
	else
		qdel(lens_obj)
	check_paid(faction, CLOCK_COST_LENS, before)

	fill_components(faction)
	before = snapshot_components(faction)
	var/datum/clockwork_scripture/mania_motor/mania = get_clockwork_scripture(CLOCK_SCRIPTURE_MANIA_MOTOR)
	if(!mania.finish_recital(servant, slab, list(servant)))
		fail("Mania Motor failed to finish.")
	var/obj/structure/clockwork/mania_motor/mania_obj = locate(/obj/structure/clockwork/mania_motor) in get_turf(servant)
	if(!mania_obj)
		fail("Mania Motor did not spawn.")
	else
		qdel(mania_obj)
	check_paid(faction, CLOCK_COST_MANIA, before)

	fill_components(faction)
	before = snapshot_components(faction)
	var/datum/clockwork_scripture/clockwork_obelisk/obelisk = get_clockwork_scripture(CLOCK_SCRIPTURE_CLOCKWORK_OBELISK)
	if(!obelisk.finish_recital(servant, slab, list(servant)))
		fail("Clockwork Obelisk failed to finish.")
	var/obj/structure/clockwork/obelisk/obelisk_obj = locate(/obj/structure/clockwork/obelisk) in get_turf(servant)
	if(!obelisk_obj)
		fail("Clockwork Obelisk did not spawn.")
	else
		qdel(obelisk_obj)
	expected_metal -= CLOCK_OBELISK_METAL
	check_paid(faction, CLOCK_COST_OBELISK, before)
	if(metal.amount != expected_metal)
		fail("Clockwork Obelisk metal was [metal.amount], expected [expected_metal].")

	fill_components(faction)
	before = snapshot_components(faction)
	var/datum/clockwork_scripture/mending_motor/mending = get_clockwork_scripture(CLOCK_SCRIPTURE_MENDING_MOTOR)
	if(!mending.finish_recital(servant, slab, list(servant)))
		fail("Mending Motor failed to finish.")
	var/obj/structure/clockwork/mending_motor/mending_obj = locate(/obj/structure/clockwork/mending_motor) in get_turf(servant)
	if(!mending_obj)
		fail("Mending Motor did not spawn.")
	else
		qdel(mending_obj)
	expected_metal -= CLOCK_MENDING_METAL
	check_paid(faction, CLOCK_COST_MENDING, before)
	if(metal.amount != expected_metal)
		fail("Mending Motor metal was [metal.amount], expected [expected_metal].")

	var/obj/structure/clockwork/cache/cache = allocate(/obj/structure/clockwork/cache, get_step(servant, WEST))
	fill_components(faction)
	before = snapshot_components(faction)
	var/datum/clockwork_scripture/tinkerers_daemon/daemon = get_clockwork_scripture(CLOCK_SCRIPTURE_TINKERERS_DAEMON)
	if(!daemon.finish_recital(servant, slab, list(servant)))
		fail("Tinkerer's Daemon failed to finish.")
	var/obj/structure/clockwork/daemon/daemon_obj = locate(/obj/structure/clockwork/daemon) in get_turf(servant)
	if(!daemon_obj)
		fail("Tinkerer's Daemon did not spawn.")
	else
		qdel(daemon_obj)
	expected_metal -= CLOCK_DAEMON_METAL
	check_paid(faction, CLOCK_COST_DAEMON, before)
	if(metal.amount != expected_metal)
		fail("Tinkerer's Daemon metal was [metal.amount], expected [expected_metal].")
	qdel(cache)

/datum/unit_test/clockwork_w5/transmission_sigils/start()
	var/turf/centre = get_test_centre()
	var/area/A = get_area(centre)
	modify_test_area(A)
	var/obj/machinery/power/apc/w5_test/APC = allocate(/obj/machinery/power/apc/w5_test, centre)
	APC.cell.charge = 10000
	A.set_apc(APC)

	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/mob/living/carbon/human/servant = make_servant(centre, "W5 Sower", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	make_servant(get_step(servant, SOUTH), "W5 Sower Helper", faction)
	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, get_step(servant, EAST))
	obelisk.anchored = TRUE
	fill_components(faction)
	var/list/before = snapshot_components(faction)
	var/list/before_sigils = list()
	for(var/obj/effect/clockwork_sigil/transmission/old_sigil in A)
		before_sigils += old_sigil
	var/floor_count = 0
	for(var/turf/simulated/floor/F in A)
		floor_count++
	var/datum/clockwork_scripture/sigils_of_transmission/scripture = get_clockwork_scripture(CLOCK_SCRIPTURE_SIGILS_OF_TRANSMISSION)
	scripture.channel_time = 0
	if(!scripture.recite(servant, slab))
		fail("Sigils of Transmission failed to finish.")
	check_paid(faction, CLOCK_COST_TRANSMISSION, before)
	var/list/new_sigils = list()
	for(var/obj/effect/clockwork_sigil/transmission/sigil in A)
		if(!(sigil in before_sigils))
			new_sigils += sigil
	if(scripture.total_invoker_weight != 3)
		fail("Gathered weight was [scripture.total_invoker_weight], expected three (two servants and one obelisk).")
	var/expected_count = min(round(scripture.total_invoker_weight) * CLOCK_TRANSMISSION_PER_INVOKER, floor_count)
	if(new_sigils.len != expected_count)
		fail("Sigils of Transmission spawned [new_sigils.len] sigils, expected [expected_count] (gathered weight [scripture.total_invoker_weight]).")
	if(!length(new_sigils))
		return

	var/mob/living/carbon/human/victim = make_human(centre, "Shock Victim", faction, FALSE)
	var/obj/effect/clockwork_sigil/transmission/test_sigil = new_sigils[1]
	var/charge_before = APC.cell.charge
	var/fire_before = victim.getFireLoss()
	if(!test_sigil.on_trigger(victim))
		fail("A powered transmission sigil did not trigger on a non-servant.")
	if(!QDELETED(test_sigil))
		fail("A triggered transmission sigil was not spent.")
	if(APC.cell.charge != charge_before - CLOCK_TRANSMISSION_SHOCK * CLOCK_TRANSMISSION_POWER_PER_SHOCK)
		fail("Transmission sigil drew the wrong APC charge: [charge_before - APC.cell.charge].")
	if(victim.getFireLoss() <= fire_before)
		fail("Transmission sigil did not shock the victim.")
	if(victim.stunned != CLOCK_TRANSMISSION_STUN)
		fail("Transmission sigil stun was [victim.stunned], expected [CLOCK_TRANSMISSION_STUN].")
	if(victim.knockdown != 0)
		fail("Transmission sigil knocked the victim down: [victim.knockdown].")
	if(!attack_log_has(victim, "shocked by a transmission sigil"))
		fail("Transmission sigil did not log the damage dealt.")

	A.power_equip = FALSE
	var/obj/effect/clockwork_sigil/transmission/unpowered_sigil = allocate(/obj/effect/clockwork_sigil/transmission, get_test_turf(4, 1))
	var/mob/living/carbon/human/victim2 = make_human(centre, "Unpowered Victim", faction, FALSE)
	charge_before = APC.cell.charge
	fire_before = victim2.getFireLoss()
	if(unpowered_sigil.on_trigger(victim2))
		fail("An unpowered transmission sigil triggered.")
	if(QDELETED(unpowered_sigil))
		fail("An unpowered transmission sigil was spent.")
	if(APC.cell.charge != charge_before)
		fail("An unpowered transmission sigil drew APC charge.")
	if(victim2.getFireLoss() != fire_before)
		fail("An unpowered transmission sigil damaged the victim.")
	A.power_equip = TRUE

	var/obj/effect/clockwork_sigil/transmission/insulated_sigil = allocate(/obj/effect/clockwork_sigil/transmission, get_test_turf(4, 1))
	var/mob/living/carbon/human/insulated = make_human(centre, "Insulated Victim", faction, FALSE)
	insulated.mutations += M_NO_SHOCK
	charge_before = APC.cell.charge
	fire_before = insulated.getFireLoss()
	if(insulated_sigil.on_trigger(insulated))
		fail("An insulated transmission sigil victim was shocked.")
	if(QDELETED(insulated_sigil))
		fail("An insulated transmission sigil was spent.")
	if(APC.cell.charge != charge_before)
		fail("An insulated transmission sigil drew APC charge.")
	if(insulated.getFireLoss() != fire_before)
		fail("An insulated transmission sigil damaged the victim.")
	if(attack_log_has(insulated, "transmission sigil"))
		fail("An insulated transmission sigil target was logged as shocked.")

	var/obj/effect/clockwork_sigil/transmission/cult_sigil = allocate(/obj/effect/clockwork_sigil/transmission, get_test_turf(4, 1))
	cult_sigil.creator_key = "w5_unit_cultist_sigil"
	var/mob/living/carbon/human/cultist_victim = make_human(centre, "Cultist Victim", faction, FALSE)
	var/datum/role/cultist/CR = allocate(/datum/role/cultist, null, faction, CULTIST)
	cultist_victim.mind.antag_roles[CULTIST] = CR
	if(!iscultist(cultist_victim))
		fail("Could not set up a blood cultist victim.")
	APC.cell.charge = 10000
	charge_before = APC.cell.charge
	fire_before = cultist_victim.getFireLoss()
	if(!cult_sigil.on_trigger(cultist_victim))
		fail("A transmission sigil did not trigger on a blood cultist.")
	if(APC.cell.charge != charge_before - CLOCK_TRANSMISSION_SHOCK * CLOCK_TRANSMISSION_CULTIST_MULT * CLOCK_TRANSMISSION_POWER_PER_SHOCK)
		fail("Transmission sigil did not draw the blood cultist multiplier charge.")
	if(cultist_victim.getFireLoss() - fire_before < CLOCK_TRANSMISSION_SHOCK * CLOCK_TRANSMISSION_CULTIST_MULT)
		fail("Blood cultist transmission shock did not hit harder than a normal one.")

	var/obj/effect/clockwork_sigil/transmission/servant_sigil = allocate(/obj/effect/clockwork_sigil/transmission, get_test_turf(4, 1))
	charge_before = APC.cell.charge
	if(servant_sigil.on_trigger(servant))
		fail("A transmission sigil shocked a servant.")
	if(QDELETED(servant_sigil))
		fail("A transmission sigil was spent on a servant.")
	if(APC.cell.charge != charge_before)
		fail("A transmission sigil drew APC charge for a servant.")

	for(var/obj/effect/clockwork_sigil/transmission/leftover in new_sigils)
		if(!QDELETED(leftover))
			qdel(leftover)
	qdel(obelisk)

/datum/unit_test/clockwork_w5/vitality_matrix/start()
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/turf/invoker_turf = get_test_turf(2, 2)
	var/turf/helper_turf = get_test_turf(3, 2)
	var/mob/living/carbon/human/invoker = make_servant(invoker_turf, "W5 Matrix", faction)
	var/mob/living/carbon/human/helper = make_servant(helper_turf, "W5 Helper", faction)
	var/obj/item/clockwork_slab/slab = give_slab(invoker)
	fill_components(faction)
	var/list/before = snapshot_components(faction)
	var/datum/clockwork_scripture/vitality_matrix/scripture = get_clockwork_scripture(CLOCK_SCRIPTURE_VITALITY_MATRIX)
	scripture.channel_time = 0
	if(!scripture.recite(invoker, slab))
		fail("Vitality Matrix failed to finish.")
	check_paid(faction, CLOCK_COST_VITALITY, before)
	var/obj/effect/clockwork_sigil/vitality/matrix = locate(/obj/effect/clockwork_sigil/vitality) in invoker_turf
	var/obj/effect/clockwork_sigil/vitality_circle/circle = locate(/obj/effect/clockwork_sigil/vitality_circle) in helper_turf
	if(!matrix)
		fail("Vitality Matrix did not place a blue sigil at the invoker.")
	if(!circle)
		fail("Vitality Matrix did not place a magenta circle at the helper.")
	if(!matrix || !circle)
		return
	if(circle.matrix != matrix)
		fail("Vitality circle did not link to its matrix.")
	if(!(matrix in processing_objects))
		fail("Vitality Matrix did not start processing.")
	if(!(matrix in clockwork_vitality_matrices))
		fail("Vitality Matrix did not register in the active matrix list.")
	if(!istext(matrix.owner_key))
		fail("Vitality Matrix did not store an owner key string.")

	// One active matrix per servant: a new one replaces the old.
	fill_components(faction)
	var/datum/clockwork_scripture/vitality_matrix/scripture2 = get_clockwork_scripture(CLOCK_SCRIPTURE_VITALITY_MATRIX)
	scripture2.channel_time = 0
	if(!scripture2.recite(invoker, slab))
		fail("Vitality Matrix could not be recited again.")
	var/obj/effect/clockwork_sigil/vitality/matrix2 = locate(/obj/effect/clockwork_sigil/vitality) in invoker_turf
	if(!QDELETED(matrix))
		fail("The old Vitality Matrix was not replaced.")
	if(!QDELETED(circle))
		fail("The old vitality circle was not removed on replacement.")
	if(!matrix2 || matrix2 == matrix)
		fail("A new Vitality Matrix was not placed on replacement.")
	if(!matrix2)
		return
	var/obj/effect/clockwork_sigil/vitality_circle/circle2 = locate(/obj/effect/clockwork_sigil/vitality_circle) in helper_turf
	if(!circle2)
		fail("The replacement Vitality Matrix did not place a new circle.")
	matrix = matrix2
	circle = circle2
	if(!circle)
		return

	// The blue central sigil does not drain.
	var/mob/living/carbon/human/victim = make_human(invoker_turf, "Matrix Central Victim", faction, FALSE)
	matrix.process()
	if(victim.getToxLoss() != 0 || matrix.essence != 0)
		fail("The blue central Vitality Matrix sigil drained a body on it.")

	// Circles drain living non-servants for toxin damage.
	victim.forceMove(helper_turf)
	var/mob/living/carbon/human/construct_test = allocate(/mob/living/carbon/human/w5_construct_test, helper_turf)
	matrix.process()
	var/drained = victim.getToxLoss()
	if(drained != CLOCK_VITALITY_DRAIN)
		fail("Vitality circle drained [drained] toxin, expected [CLOCK_VITALITY_DRAIN].")
	if(matrix.essence != drained)
		fail("Vitality Matrix gained [matrix.essence] essence, expected [drained].")
	if(clockwork_vitality_essence_given["\ref[victim]"] != drained)
		fail("Vitality Matrix did not track the essence given by the body.")
	if(construct_test.getToxLoss() != 0)
		fail("Vitality circle drained a clockwork construct.")
	if(helper.getToxLoss() != 0)
		fail("Vitality circle drained a servant.")
	if(!attack_log_has(victim, "Drained by a vitality matrix"))
		fail("Vitality Matrix did not log living drain damage.")

	// Living victims are never husked while alive, even after giving the full needed essence.
	clockwork_vitality_essence_given["\ref[victim]"] = CLOCK_VITALITY_ESSENCE_NEEDED
	matrix.process()
	if(victim.getToxLoss() <= drained)
		fail("A living victim on a circle stopped taking toxin after giving enough essence.")
	if(ishuman(victim))
		var/mob/living/carbon/human/HV = victim
		if(M_HUSK in HV.mutations)
			fail("A living victim was husked while alive.")
	if(victim.stat == DEAD)
		fail("Test victim died unexpectedly.")

	// A corpse husks once it has given the needed essence.
	var/mob/living/carbon/human/dead_mortal = make_human(helper_turf, "Dead Mortal", faction, FALSE)
	dead_mortal.stat = DEAD
	dead_mortal.health = -100
	dead_mortal.timeofdeath = world.time
	clockwork_vitality_essence_given["\ref[dead_mortal]"] = CLOCK_VITALITY_ESSENCE_NEEDED - CLOCK_VITALITY_DRAIN
	matrix.process()
	if(!(M_HUSK in dead_mortal.mutations))
		fail("A corpse that gave the needed essence did not husk.")
	if(!attack_log_has(dead_mortal, "Corpse drained"))
		fail("Vitality Matrix did not log essence gained from a corpse.")
	if(!attack_log_has(dead_mortal, "husked by a vitality matrix"))
		fail("Vitality Matrix did not log the husking.")
	victim.forceMove(get_test_turf(6, 2))

	// A DNR ghost is refused without spending essence.
	var/mob/living/carbon/human/dnr_target = make_servant(invoker_turf, "DNR Target", faction)
	dnr_target.stat = DEAD
	dnr_target.health = -100
	dnr_target.timeofdeath = world.time
	var/mob/dead/observer/w5_test/dnr_ghost = make_ghost(invoker_turf, dnr_target.mind, FALSE)
	matrix.essence = CLOCK_VITALITY_ESSENCE_NEEDED
	matrix.process()
	if(dnr_target.stat != DEAD)
		fail("A servant with a DNR ghost was revived.")
	if(matrix.essence != CLOCK_VITALITY_ESSENCE_NEEDED)
		fail("A DNR revive spent essence without reviving.")
	if(QDELETED(matrix))
		fail("A DNR revive consumed the matrix.")
	player_list -= dnr_ghost
	test_ghosts -= dnr_ghost
	qdel(dnr_ghost)

	// A ghost that can re-enter is revived, and the matrix is consumed.
	var/mob/living/carbon/human/revive_target = make_servant(invoker_turf, "Revive Target", faction)
	revive_target.stat = DEAD
	revive_target.health = -100
	revive_target.timeofdeath = world.time
	var/mob/dead/observer/w5_test/ok_ghost = make_ghost(invoker_turf, revive_target.mind, TRUE)
	matrix.essence = CLOCK_VITALITY_ESSENCE_NEEDED
	matrix.process()
	if(revive_target.stat != CONSCIOUS)
		fail("Vitality Matrix did not revive a dead servant with a re-enterable ghost.")
	if(!QDELETED(matrix))
		fail("Vitality Matrix was not consumed by a revive.")
	if(!QDELETED(circle))
		fail("Vitality circle was not removed when the matrix was consumed.")
	if(!attack_log_has(revive_target, "Revived by a vitality matrix"))
		fail("Vitality Matrix did not log the revival.")
	player_list -= ok_ghost
	test_ghosts -= ok_ghost
	qdel(ok_ghost)

	// Lifetime expiry.
	var/turf/life_turf = get_test_turf(5, 2)
	var/obj/effect/clockwork_sigil/vitality/expiring = allocate(/obj/effect/clockwork_sigil/vitality, life_turf)
	expiring.expires_at = world.time - 1
	expiring.process()
	if(!QDELETED(expiring))
		fail("Vitality Matrix did not fade after CLOCK_VITALITY_LIFETIME.")
	if(expiring in clockwork_vitality_matrices)
		fail("An expired Vitality Matrix stayed in the active matrix list.")

	// Null rod dispels it.
	var/obj/effect/clockwork_sigil/vitality/rod_matrix = allocate(/obj/effect/clockwork_sigil/vitality, life_turf)
	var/obj/item/weapon/nullrod/rod = allocate(/obj/item/weapon/nullrod, invoker_turf)
	if(!rod_matrix.attackby(rod, invoker))
		fail("A null rod did not hit the Vitality Matrix.")
	if(!QDELETED(rod_matrix))
		fail("A null rod did not dispel the Vitality Matrix.")
	if(!attack_log_has(invoker, "Dispelled a vitality matrix"))
		fail("A null rod dispel was not logged.")

	// Holy water dispels it.
	var/obj/effect/clockwork_sigil/vitality/holy_matrix = allocate(/obj/effect/clockwork_sigil/vitality, life_turf)
	holy_matrix.bless()
	if(!QDELETED(holy_matrix))
		fail("Holy water did not dispel the Vitality Matrix.")
	if(holy_matrix in clockwork_vitality_matrices)
		fail("A holy-water dispelled matrix stayed in the active matrix list.")

/datum/unit_test/clockwork_w5/gavel/start()
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/turf/invoker_turf = get_test_turf(1, 1)
	var/turf/wall_turf = get_test_turf(2, 1)
	var/turf/target_turf = get_test_turf(4, 1)
	var/original_wall_type = wall_turf.type
	var/mob/living/carbon/human/servant = make_servant(invoker_turf, "W5 Gavel", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	make_servant(invoker_turf, "Gavel Helper One", faction)
	make_servant(invoker_turf, "Gavel Helper Two", faction)
	fill_components(faction)
	var/mob/living/carbon/human/target = make_human(target_turf, "Gavel Target", faction, FALSE)

	wall_turf.ChangeTurf(/turf/simulated/wall)
	var/list/before = snapshot_components(faction)
	var/datum/clockwork_scripture/ratvars_gavel/blocked = get_clockwork_scripture(CLOCK_SCRIPTURE_RATVARS_GAVEL)
	blocked.target_name = "Gavel Target"
	if(blocked.finish_recital(servant, slab, list(servant)))
		fail("Ratvar's Gavel smote an unseen target.")
	if(target.brainloss != 0)
		fail("An unseen target took brain damage from Ratvar's Gavel.")
	check_paid(faction, null, before)
	wall_turf.ChangeTurf(original_wall_type)

	before = snapshot_components(faction)
	var/datum/clockwork_scripture/ratvars_gavel/gavel = get_clockwork_scripture(CLOCK_SCRIPTURE_RATVARS_GAVEL)
	gavel.target_name = "Gavel Target"
	if(!gavel.finish_recital(servant, slab, list(servant)))
		fail("Ratvar's Gavel failed to smite a seen target.")
	if(target.brainloss != CLOCK_GAVEL_BRAIN)
		fail("Ratvar's Gavel brain damage was [target.brainloss], expected [CLOCK_GAVEL_BRAIN].")
	if(target.hallucination != CLOCK_GAVEL_HALLUCINATION)
		fail("Ratvar's Gavel hallucination was [target.hallucination], expected [CLOCK_GAVEL_HALLUCINATION].")
	if(!attack_log_has(target, "hallucination"))
		fail("Ratvar's Gavel did not log the hallucination.")
	check_paid(faction, CLOCK_COST_GAVEL, before)

	var/mob/living/carbon/human/cultist_target = make_human(get_test_turf(3, 1), "Gavel Cultist", faction, FALSE)
	var/datum/role/cultist/CR = allocate(/datum/role/cultist, null, faction, CULTIST)
	cultist_target.mind.antag_roles[CULTIST] = CR
	before = snapshot_components(faction)
	var/datum/clockwork_scripture/ratvars_gavel/cultist_gavel = get_clockwork_scripture(CLOCK_SCRIPTURE_RATVARS_GAVEL)
	cultist_gavel.target_name = "Gavel Cultist"
	if(!cultist_gavel.finish_recital(servant, slab, list(servant)))
		fail("Ratvar's Gavel failed on a blood cultist.")
	if(cultist_target.getFireLoss() < CLOCK_GAVEL_CULTIST_BURN)
		fail("Ratvar's Gavel did not burn a blood cultist.")
	if(cultist_target.brainloss != CLOCK_GAVEL_BRAIN)
		fail("Ratvar's Gavel did not hurt a blood cultist's mind.")
	if(!attack_log_has(cultist_target, "burn"))
		fail("Ratvar's Gavel did not log the cultist burn.")
	check_paid(faction, CLOCK_COST_GAVEL, before)

	var/datum/clockwork_scripture/ratvars_gavel/missing = get_clockwork_scripture(CLOCK_SCRIPTURE_RATVARS_GAVEL)
	missing.target_name = "Nobody At All"
	before = snapshot_components(faction)
	if(missing.finish_recital(servant, slab, list(servant)))
		fail("Ratvar's Gavel smote a missing name.")
	check_paid(faction, null, before)

	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/non_brain_target = allocate(/mob/living/simple_animal/hostile/clockwork/anima_fragment, get_test_turf(3, 2))
	non_brain_target.real_name = "Gavel Construct"
	non_brain_target.name = "Gavel Construct"
	var/datum/clockwork_scripture/ratvars_gavel/no_brain = get_clockwork_scripture(CLOCK_SCRIPTURE_RATVARS_GAVEL)
	no_brain.target_name = "Gavel Construct"
	before = snapshot_components(faction)
	if(no_brain.finish_recital(servant, slab, list(servant)))
		fail("Ratvar's Gavel targeted a mob that cannot take brain damage.")
	check_paid(faction, null, before)

	make_servant(get_test_turf(3, 2), "Gavel Servant", faction)
	var/datum/clockwork_scripture/ratvars_gavel/servant_target = get_clockwork_scripture(CLOCK_SCRIPTURE_RATVARS_GAVEL)
	servant_target.target_name = "Gavel Servant"
	before = snapshot_components(faction)
	if(servant_target.finish_recital(servant, slab, list(servant)))
		fail("Ratvar's Gavel targeted a servant.")
	check_paid(faction, null, before)

/datum/unit_test/clockwork_w5/memory_allocation/start()
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(centre, "W5 Summoner", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	fill_components(faction)
	var/list/before = snapshot_components(faction)
	var/datum/clockwork_scripture/memory_allocation/no_ghost = get_clockwork_scripture(CLOCK_SCRIPTURE_MEMORY_ALLOCATION)
	if(no_ghost.finish_recital(servant, slab, list(servant)))
		fail("Memory Allocation succeeded without a ghost.")
	if(locate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant) in get_turf(servant))
		fail("Memory Allocation made a revenant without a ghost.")
	check_paid(faction, null, before)
	if(no_ghost.can_recite(servant, slab))
		fail("Memory Allocation was refused before the pact limit.")
	if(no_ghost.get_channel_time(servant, list(servant)) != CLOCK_MEMORY_CHANNEL + clockwork_revenant_recital_penalty())
		fail("Memory Allocation channel time did not include the recital penalty.")

	var/mob/dead/observer/G = allocate(/mob/dead/observer, get_test_turf(0, 0))
	G.forceMove(get_test_turf(0, 0))
	G.mind = new /datum/mind("W5 Memory Ghost")
	G.mind.current = G
	G.key = "w5_unit_ghost"
	var/datum/clockwork_scripture/memory_allocation/with_ghost = get_clockwork_scripture(CLOCK_SCRIPTURE_MEMORY_ALLOCATION)
	with_ghost.ghost = G
	before = snapshot_components(faction)
	var/memory_ok = with_ghost.finish_recital(servant, slab, list(servant))
#ifdef CLOCKWORK_W7_BODIES
	if(!memory_ok)
		fail("Memory Allocation failed with a bindable spirit.")
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/bound = locate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant) in servant
	if(!bound)
		fail("Memory Allocation did not bind a warrior revenant inside its host.")
	else
		if(bound.get_host() != servant)
			fail("Memory Allocation bound the revenant to the wrong host.")
		if(bound.manifested)
			fail("Memory Allocation left the bound revenant manifested.")
		qdel(bound)
	check_paid(faction, CLOCK_COST_MEMORY, before)
#else
	if(memory_ok)
		fail("Memory Allocation succeeded when bind_host failed.")
	if(locate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant) in get_turf(servant))
		fail("Memory Allocation left a revenant behind when bind_host failed.")
	if(locate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant) in servant)
		fail("Memory Allocation left a bound revenant behind when bind_host failed.")
	check_paid(faction, null, before)
#endif

/datum/unit_test/clockwork_w5/anima_shell/start()
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(centre, "W5 Shell User", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	var/obj/item/stack/sheet/metal/metal = allocate(/obj/item/stack/sheet/metal, servant.loc, 20)
	servant.put_in_hands(metal)
	fill_components(faction)
	var/list/before = snapshot_components(faction)
	var/datum/clockwork_scripture/anima_fragment/anima = get_clockwork_scripture(CLOCK_SCRIPTURE_ANIMA_FRAGMENT)
	if(!anima.finish_recital(servant, slab, list(servant)))
		fail("Anima Fragment failed to make a shell.")
	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/shell = locate(/mob/living/simple_animal/hostile/clockwork/anima_fragment) in centre
	if(!shell)
		fail("Anima Fragment shell did not appear.")
		return
	if(shell.mind)
		fail("Anima Fragment shell was not empty.")
	check_paid(faction, CLOCK_COST_ANIMA, before)
	if(metal.amount != 20 - CLOCK_ANIMA_METAL)
		fail("Anima Fragment used the wrong amount of metal.")
	qdel(shell)

/datum/unit_test/clockwork_w5/rift_limit/start()
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(centre, "W5 Rifter", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	make_servant(get_step(centre, EAST), "Rift Helper East", faction)
	make_servant(get_step(centre, WEST), "Rift Helper West", faction)
	make_servant(get_step(centre, NORTH), "Rift Helper North", faction)
	fill_components(faction)
	faction.clockwork_rifts_opened = CLOCK_RIFT_MAX

	var/datum/clockwork_scripture/celestial_rift/scripture = get_clockwork_scripture(CLOCK_SCRIPTURE_CELESTIAL_RIFT)
	var/blocked = scripture.can_recite(servant, slab)
	if(isnull(blocked))
		fail("Celestial Rift was allowed past CLOCK_RIFT_MAX.")
	else if(!findtext(blocked, "City of Cogs"))
		fail("Celestial Rift limit refusal was unexpected: [blocked]")

	faction.clockwork_rifts_opened = 0
	if(scripture.can_recite(servant, slab))
		fail("Celestial Rift was refused below CLOCK_RIFT_MAX with four invokers.")

/datum/unit_test/clockwork_w5/rift_open/start()
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(centre, "W5 Rift Opener", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	make_servant(get_step(centre, EAST), "Rift Opener East", faction)
	make_servant(get_step(centre, WEST), "Rift Opener West", faction)
	make_servant(get_step(centre, NORTH), "Rift Opener North", faction)
	fill_components(faction)
	faction.clockwork_rifts_opened = 0
	var/list/before = snapshot_components(faction)
	var/datum/clockwork_scripture/celestial_rift/w5_test_success/success = allocate(/datum/clockwork_scripture/celestial_rift/w5_test_success)
	if(!success.finish_recital(servant, slab, list(servant)))
		fail("A successful Celestial Rift failed to finish.")
	if(faction.clockwork_rifts_opened != 1)
		fail("A successful Celestial Rift did not raise the faction counter: [faction.clockwork_rifts_opened]")
	check_paid(faction, CLOCK_COST_RIFT, before)
	var/obj/effect/w5_test_rift/rift = locate(/obj/effect/w5_test_rift) in centre
	if(!rift)
		fail("A successful Celestial Rift did not mark the rift.")
	else
		qdel(rift)

	fill_components(faction)
	faction.clockwork_rifts_opened = 0
	before = snapshot_components(faction)
	var/datum/clockwork_scripture/celestial_rift/w5_test_fail/failure = allocate(/datum/clockwork_scripture/celestial_rift/w5_test_fail)
	if(failure.finish_recital(servant, slab, list(servant)))
		fail("A failed Celestial Rift open still completed.")
	if(faction.clockwork_rifts_opened != 0)
		fail("A failed Celestial Rift open did not roll back the counter: [faction.clockwork_rifts_opened]")
	check_paid(faction, null, before)
	if(locate(/obj/effect/w5_test_rift) in centre)
		fail("A failed Celestial Rift still marked a rift.")
