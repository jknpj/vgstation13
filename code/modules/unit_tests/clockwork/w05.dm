/datum/faction/clockwork/w5_test_faction
	tier_unlocked(tier)
		return TRUE

/obj/structure/clockwork/w5_weight_structure
	name = "weighted test structure"
	health = 100

/obj/structure/clockwork/w5_weight_structure/invoker_weight()
	return 3

/obj/item/weapon/cell/w5_test
	var/init_charge = 10000
	var/init_maxcharge = 10000

/obj/item/weapon/cell/w5_test/New()
	maxcharge = init_maxcharge
	charge = init_charge

/obj/machinery/power/apc/w5_test/New()
	cell = new /obj/item/weapon/cell/w5_test(src)

/datum/unit_test/clockwork_w5
	abstract_type = /datum/unit_test/clockwork_w5
	var/list/test_factions = list()
	var/area/modified_area = null
	var/old_requires_power = null
	var/old_always_unpowered = null
	var/old_power_equip = null
	var/old_power_light = null
	var/old_power_environ = null
	var/old_areaapc = null
	var/rifts_touched = FALSE
	var/old_rifts_opened = 0
	var/old_rift_mode = null

/datum/unit_test/clockwork_w5/Destroy()
	for(var/datum/faction/f in test_factions)
		if(ticker && ticker.mode)
			ticker.mode.factions -= f
	if(modified_area)
		modified_area.requires_power = old_requires_power
		modified_area.always_unpowered = old_always_unpowered
		modified_area.power_equip = old_power_equip
		modified_area.power_light = old_power_light
		modified_area.power_environ = old_power_environ
		modified_area.set_apc(old_areaapc)
		modified_area = null
	if(rifts_touched)
		clockwork_rifts_opened = old_rifts_opened
		clockwork_rift_mode = old_rift_mode
		rifts_touched = FALSE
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

/datum/unit_test/clockwork_w5/proc/check_paid(datum/faction/clockwork/faction, list/costs, list/before)
	for(var/id in CLOCK_COMPONENT_IDS)
		var/expected = before[id] - (costs && costs[id] ? costs[id] : 0)
		if(faction.get_components(id) != expected)
			fail("Component [id] was [faction.get_components(id)], expected [expected].")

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

/datum/unit_test/clockwork_w5/metadata
/datum/unit_test/clockwork_w5/metadata/proc/check_scripture(id, expected_type, list/expected_cost, invokers_required, invokers_max, channel_time, metal_cost, object_path, living_only, needs_ghost)
	var/datum/clockwork_scripture/S = get_clockwork_scripture(id)
	if(isnull(S))
		fail("Missing scripture [id].")
		return
	if(S.type != expected_type)
		fail("Scripture [id] type was [S.type], expected [expected_type].")
	if(S.tier != CLOCK_TIER_APPLICATION)
		fail("Scripture [id] was not an Application.")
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
	check_scripture(CLOCK_SCRIPTURE_ANIMA_FRAGMENT, /datum/clockwork_scripture/anima_fragment, CLOCK_COST_ANIMA, CLOCK_ANIMA_INVOKERS, 0, CLOCK_ANIMA_CHANNEL, CLOCK_ANIMA_METAL, /obj/item/clockwork_anima_shell, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_SIGILS_OF_TRANSMISSION, /datum/clockwork_scripture/sigils_of_transmission, CLOCK_COST_TRANSMISSION, 1, INFINITY, CLOCK_TRANSMISSION_CHANNEL, 0, null, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_MEMORY_ALLOCATION, /datum/clockwork_scripture/memory_allocation, CLOCK_COST_MEMORY, 1, 0, CLOCK_MEMORY_CHANNEL, 0, null, FALSE, TRUE)
	check_scripture(CLOCK_SCRIPTURE_INTERDICTION_LENS, /datum/clockwork_scripture/interdiction_lens, CLOCK_COST_LENS, CLOCK_LENS_INVOKERS, 0, CLOCK_LENS_CHANNEL, 0, /obj/structure/clockwork/interdiction_lens, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_MANIA_MOTOR, /datum/clockwork_scripture/mania_motor, CLOCK_COST_MANIA, CLOCK_MANIA_INVOKERS, 0, CLOCK_MANIA_CHANNEL, 0, /obj/structure/clockwork/mania_motor, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_RATVARS_GAVEL, /datum/clockwork_scripture/ratvars_gavel, CLOCK_COST_GAVEL, CLOCK_GAVEL_INVOKERS, 0, CLOCK_GAVEL_CHANNEL, 0, null, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_CLOCKWORK_OBELISK, /datum/clockwork_scripture/clockwork_obelisk, CLOCK_COST_OBELISK, 1, 0, CLOCK_OBELISK_CHANNEL, CLOCK_OBELISK_METAL, /obj/structure/clockwork/obelisk, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_MENDING_MOTOR, /datum/clockwork_scripture/mending_motor, CLOCK_COST_MENDING, CLOCK_MENDING_INVOKERS, 0, CLOCK_MENDING_CHANNEL, CLOCK_MENDING_METAL, /obj/structure/clockwork/mending_motor, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_VITALITY_MATRIX, /datum/clockwork_scripture/vitality_matrix, CLOCK_COST_VITALITY, CLOCK_VITALITY_MIN_INVOKERS, CLOCK_VITALITY_MAX_INVOKERS, CLOCK_VITALITY_CHANNEL, 0, null, TRUE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_TINKERERS_DAEMON, /datum/clockwork_scripture/tinkerers_daemon, CLOCK_COST_DAEMON, 1, 0, CLOCK_DAEMON_CHANNEL, CLOCK_DAEMON_METAL, /obj/structure/clockwork/daemon, FALSE, FALSE)
	check_scripture(CLOCK_SCRIPTURE_CELESTIAL_RIFT, /datum/clockwork_scripture/celestial_rift, CLOCK_COST_RIFT, CLOCK_RIFT_INVOKERS, 0, 0, 0, null, FALSE, FALSE)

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

	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/mob/living/carbon/human/servant = make_servant(centre, "W5 Servant", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	fill_components(faction)
	var/obj/item/stack/sheet/metal/metal = allocate(/obj/item/stack/sheet/metal, servant.loc, 20)
	servant.put_in_hands(metal)

	var/datum/clockwork_scripture/anima_fragment/anima = get_clockwork_scripture(CLOCK_SCRIPTURE_ANIMA_FRAGMENT)
	var/weight_reason = anima.can_recite(servant, slab)
	if(isnull(weight_reason))
		fail("Anima Fragment was allowed without enough invoker weight.")
	if(!findtext(weight_reason, "More servants"))
		fail("Weight refusal was unexpected: [weight_reason]")

	allocate(/obj/structure/clockwork/w5_weight_structure, get_step(servant, EAST))
	if(anima.can_recite(servant, slab))
		fail("Machine invoker weight should have allowed Anima Fragment.")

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

	var/datum/clockwork_scripture/sigils_of_transmission/transmission = get_clockwork_scripture(CLOCK_SCRIPTURE_SIGILS_OF_TRANSMISSION)
	if(transmission.invokers_max != INFINITY)
		fail("Sigils of Transmission should not cap invoker weight.")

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
	var/obj/item/clockwork_anima_shell/shell = locate(/obj/item/clockwork_anima_shell) in get_turf(servant)
	if(!shell)
		fail("Anima Fragment did not spawn a shell.")
	else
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

/datum/unit_test/clockwork_w5/transmission_sigils/start()
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/turf/centre = get_test_centre()
	var/area/A = get_area(centre)
	modify_test_area(A)
	var/obj/machinery/power/apc/w5_test/APC = allocate(/obj/machinery/power/apc/w5_test, centre)
	APC.cell.charge = 10000
	A.set_apc(APC)

	var/mob/living/carbon/human/servant = make_servant(centre, "W5 Sower", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	fill_components(faction)
	var/list/before = snapshot_components(faction)
	var/list/before_sigils = list()
	for(var/obj/effect/clockwork_sigil/transmission/old_sigil in A)
		before_sigils += old_sigil
	var/floor_count = 0
	for(var/turf/simulated/floor/F in A)
		floor_count++
	var/datum/clockwork_scripture/sigils_of_transmission/scripture = get_clockwork_scripture(CLOCK_SCRIPTURE_SIGILS_OF_TRANSMISSION)
	scripture.total_invoker_weight = 2
	if(!scripture.finish_recital(servant, slab, list(servant)))
		fail("Sigils of Transmission failed to finish.")
	check_paid(faction, CLOCK_COST_TRANSMISSION, before)
	var/list/new_sigils = list()
	for(var/obj/effect/clockwork_sigil/transmission/sigil in A)
		if(!(sigil in before_sigils))
			new_sigils += sigil
	var/expected_count = min(2 * CLOCK_TRANSMISSION_PER_INVOKER, floor_count)
	if(new_sigils.len != expected_count)
		fail("Sigils of Transmission spawned [new_sigils.len] sigils, expected [expected_count] (weight 2).")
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

	var/obj/effect/clockwork_sigil/transmission/cult_sigil = allocate(/obj/effect/clockwork_sigil/transmission, get_test_turf(4, 1))
	cult_sigil.creator = servant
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
	if(APC.cell.charge >= charge_before - CLOCK_TRANSMISSION_SHOCK * CLOCK_TRANSMISSION_POWER_PER_SHOCK)
		fail("Transmission sigil did not use the blood cultist multiplier.")
	if(cultist_victim.getFireLoss() - fire_before <= CLOCK_TRANSMISSION_SHOCK)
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
	if(!scripture.finish_recital(invoker, slab, list(invoker, helper)))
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
	if(!(circle in matrix.circles))
		fail("Vitality Matrix did not track its helper circle.")

	var/mob/living/carbon/human/victim = make_human(helper_turf, "Matrix Victim", faction, FALSE)
	var/tox_before = victim.getToxLoss()
	matrix.process()
	if(victim.getToxLoss() <= tox_before)
		fail("Vitality Matrix did not drain a living non-servant on a circle.")
	if(matrix.essence <= 0)
		fail("Vitality Matrix did not gain essence from the drain.")
	if(victim.clockwork_vitality_drains != 1)
		fail("Vitality Matrix drain counter was [victim.clockwork_vitality_drains], expected 1.")
	matrix.process()
	matrix.process()
	if(victim.clockwork_vitality_drains != CLOCK_VITALITY_MAX_USES)
		fail("Vitality Matrix drain counter did not reach the cap.")
	if(ishuman(victim))
		var/mob/living/carbon/human/HV = victim
		if(!(M_HUSK in HV.mutations))
			fail("An over-drained body did not become a husk.")
	var/essence_at_cap = matrix.essence
	matrix.process()
	if(matrix.essence != essence_at_cap)
		fail("A husked body kept feeding the Vitality Matrix.")
	if(helper.getToxLoss() > 0)
		fail("Vitality Matrix drained a servant.")

	var/mob/living/carbon/human/revive_target = make_servant(invoker_turf, "Revive Target", faction)
	revive_target.stat = DEAD
	revive_target.health = -100
	revive_target.timeofdeath = world.time
	matrix.essence = CLOCK_VITALITY_ESSENCE_NEEDED
	matrix.process()
	if(revive_target.stat != CONSCIOUS)
		fail("Vitality Matrix did not revive a dead servant on its blue sigil.")
	if(matrix.essence != 0)
		fail("Vitality Matrix did not spend its essence on revival: [matrix.essence]")

	var/mob/living/carbon/human/dead_mortal = make_human(invoker_turf, "Dead Mortal", faction, FALSE)
	dead_mortal.stat = DEAD
	dead_mortal.health = -100
	dead_mortal.timeofdeath = world.time
	matrix.essence = CLOCK_VITALITY_ESSENCE_NEEDED
	matrix.process()
	if(dead_mortal.stat != DEAD)
		fail("Vitality Matrix revived a non-servant.")
	if(matrix.essence < CLOCK_VITALITY_ESSENCE_NEEDED)
		fail("Vitality Matrix spent essence on a non-servant.")

	qdel(matrix)

/datum/unit_test/clockwork_w5/gavel/start()
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/turf/invoker_turf = get_test_turf(1, 1)
	var/turf/wall_turf = get_test_turf(2, 1)
	var/turf/target_turf = get_test_turf(4, 1)
	var/original_wall_type = wall_turf.type
	var/mob/living/carbon/human/servant = make_servant(invoker_turf, "W5 Gavel", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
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
	check_paid(faction, CLOCK_COST_GAVEL, before)

	var/datum/clockwork_scripture/ratvars_gavel/missing = get_clockwork_scripture(CLOCK_SCRIPTURE_RATVARS_GAVEL)
	missing.target_name = "Nobody At All"
	before = snapshot_components(faction)
	if(missing.finish_recital(servant, slab, list(servant)))
		fail("Ratvar's Gavel smote a missing name.")
	check_paid(faction, null, before)

	wall_turf.ChangeTurf(original_wall_type)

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

	var/mob/dead/observer/G = allocate(/mob/dead/observer, get_test_turf(0, 0))
	G.forceMove(get_test_turf(0, 0))
	G.mind = new /datum/mind("W5 Memory Ghost")
	G.mind.current = G
	var/datum/mind/ghost_mind = G.mind
	var/datum/clockwork_scripture/memory_allocation/with_ghost = get_clockwork_scripture(CLOCK_SCRIPTURE_MEMORY_ALLOCATION)
	with_ghost.ghost = G
	before = snapshot_components(faction)
	if(!with_ghost.finish_recital(servant, slab, list(servant)))
		fail("Memory Allocation failed with a ghost.")
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R = locate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant) in get_turf(servant)
	if(!R)
		fail("Memory Allocation did not make a warrior revenant.")
	else
		if(R.mind != ghost_mind)
			fail("Memory Allocation did not move the ghost's mind into the revenant.")
		qdel(R)
	check_paid(faction, CLOCK_COST_MEMORY, before)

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
	var/obj/item/clockwork_anima_shell/shell = locate(/obj/item/clockwork_anima_shell) in centre
	if(!shell)
		fail("Anima Fragment shell did not appear.")
		return
	check_paid(faction, CLOCK_COST_ANIMA, before)
	if(metal.amount != 20 - CLOCK_ANIMA_METAL)
		fail("Anima Fragment used the wrong amount of metal.")

	var/obj/item/device/mmi/M = allocate(/obj/item/device/mmi, servant.loc)
	var/mob/living/carbon/brain/brain = allocate(/mob/living/carbon/brain, servant.loc)
	brain.mind = new /datum/mind("Shell Mind")
	brain.mind.current = brain
	brain.real_name = "Shell Mind"
	brain.name = "Shell Mind"
	var/datum/mind/inserted_mind = brain.mind
	var/datum/role/clockwork/servant/SR = allocate(/datum/role/clockwork/servant, null, faction, CLOCKWORK_SERVANT)
	brain.mind.antag_roles[CLOCKWORK_SERVANT] = SR
	M.brainmob = brain
	brain.forceMove(M)
	brain.container = M
	if(!shell.attackby(M, servant))
		fail("The anima shell did not accept an MMI.")
	if(!QDELETED(shell) || !QDELETED(M))
		fail("The anima shell and MMI were not consumed.")
	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/fragment = locate(/mob/living/simple_animal/hostile/clockwork/anima_fragment) in centre
	if(!fragment)
		fail("Inserting a mind did not form an anima fragment.")
	else
		if(fragment.mind != inserted_mind)
			fail("Anima fragment did not receive the inserted mind.")
		qdel(fragment)

	var/obj/item/clockwork_anima_shell/reject_shell = allocate(/obj/item/clockwork_anima_shell, centre)
	var/obj/item/device/mmi/M2 = allocate(/obj/item/device/mmi, servant.loc)
	var/mob/living/carbon/brain/brain2 = allocate(/mob/living/carbon/brain, servant.loc)
	brain2.mind = new /datum/mind("Unbound Mind")
	brain2.mind.current = brain2
	brain2.real_name = "Unbound Mind"
	brain2.name = "Unbound Mind"
	M2.brainmob = brain2
	brain2.forceMove(M2)
	brain2.container = M2
	if(!reject_shell.attackby(M2, servant))
		fail("The anima shell did not handle an unbound MMI.")
	if(QDELETED(reject_shell) || QDELETED(M2))
		fail("The anima shell consumed an unbound MMI.")
	if(locate(/mob/living/simple_animal/hostile/clockwork/anima_fragment) in centre)
		fail("An unbound mind formed an anima fragment.")

	var/obj/item/clockwork_anima_shell/harvested_shell = allocate(/obj/item/clockwork_anima_shell, centre)
	var/obj/item/device/mmi/M3 = allocate(/obj/item/device/mmi, servant.loc)
	var/mob/living/carbon/brain/brain3 = allocate(/mob/living/carbon/brain, servant.loc)
	brain3.mind = new /datum/mind("Harvested Mind")
	brain3.mind.current = brain3
	brain3.mind.clockwork_harvested = TRUE
	brain3.real_name = "Harvested Mind"
	brain3.name = "Harvested Mind"
	M3.brainmob = brain3
	brain3.forceMove(M3)
	brain3.container = M3
	if(!harvested_shell.attackby(M3, servant))
		fail("The anima shell did not accept a harvested mind.")
	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/harvested_fragment = locate(/mob/living/simple_animal/hostile/clockwork/anima_fragment) in centre
	if(!harvested_fragment)
		fail("A harvested mind did not form an anima fragment.")
	else
		qdel(harvested_fragment)

/datum/unit_test/clockwork_w5/rift_limit/start()
	var/datum/faction/clockwork/faction = make_faction(TRUE)
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/servant = make_servant(centre, "W5 Rifter", faction)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	make_servant(get_step(centre, EAST), "Rift Helper East", faction)
	make_servant(get_step(centre, WEST), "Rift Helper West", faction)
	make_servant(get_step(centre, NORTH), "Rift Helper North", faction)
	fill_components(faction)
	rifts_touched = TRUE
	old_rifts_opened = clockwork_rifts_opened
	old_rift_mode = clockwork_rift_mode
	clockwork_rift_mode = ticker ? ticker.mode : null
	clockwork_rifts_opened = CLOCK_RIFT_MAX

	var/datum/clockwork_scripture/celestial_rift/scripture = get_clockwork_scripture(CLOCK_SCRIPTURE_CELESTIAL_RIFT)
	var/blocked = scripture.can_recite(servant, slab)
	if(isnull(blocked))
		fail("Celestial Rift was allowed past CLOCK_RIFT_MAX.")
	else if(!findtext(blocked, "City of Cogs"))
		fail("Celestial Rift limit refusal was unexpected: [blocked]")

	clockwork_rifts_opened = 0
	if(scripture.can_recite(servant, slab))
		fail("Celestial Rift was refused below CLOCK_RIFT_MAX with four invokers.")
