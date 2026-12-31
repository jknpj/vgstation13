/datum/faction/clockwork/w08_test_faction
	name = "W8 Test Faction"
	var/list/w08_pool = list()
	var/w08_tier = CLOCK_TIER_JUDGEMENT

/datum/faction/clockwork/w08_test_faction/New()
	..()
	for(var/id in CLOCK_COMPONENT_IDS)
		w08_pool[id] = 0

/datum/faction/clockwork/w08_test_faction/proc/give_components(amount)
	for(var/id in CLOCK_COMPONENT_IDS)
		w08_pool[id] = amount

/datum/faction/clockwork/w08_test_faction/get_components(id)
	return w08_pool[id] || 0

/datum/faction/clockwork/w08_test_faction/has_components(list/costs, obj/item/clockwork_slab/S)
	if(!costs)
		return TRUE
	for(var/id in costs)
		if(get_components(id) < costs[id])
			return FALSE
	return TRUE

/datum/faction/clockwork/w08_test_faction/spend_components(list/costs, obj/item/clockwork_slab/S)
	if(!has_components(costs, S))
		return FALSE
	for(var/id in costs)
		w08_pool[id] = get_components(id) - costs[id]
	return TRUE

/datum/faction/clockwork/w08_test_faction/add_components(id, amount)
	if(!id || amount <= 0)
		return 0
	w08_pool[id] = get_components(id) + amount
	return amount

/datum/faction/clockwork/w08_test_faction/tier_unlocked(tier)
	return tier <= w08_tier

/datum/faction/clockwork/w08_test_faction/count_structures(path, powered_only = FALSE)
	return 0

/datum/faction/clockwork/w08_test_faction/station_cv()
	return 1000

/datum/faction/clockwork/w08_test_faction/servant_cap()
	return CLOCK_CAP_MAX

/datum/faction/clockwork/w08_test_faction/construct_slots_left()
	return CLOCK_CONSTRUCT_MAX

/obj/structure/clockwork/w08_weight_structure/invoker_weight()
	return CLOCK_MACHINE_INVOKER_WEIGHT

/turf/simulated/floor/mineral/clockwork/w08_test_brass/is_clockwork_brass()
	return TRUE

/mob/living/silicon/pai/w08_test_pai/pai_has_client()
	return TRUE

/obj/mecha/unit_test_w08
	pilot_has_client(mob/M)
		return TRUE

	get_pai_insert_delay()
		return 0

/datum/unit_test/clockwork_w08
	abstract_type = /datum/unit_test/clockwork_w08
	var/datum/faction/clockwork/w08_test_faction/faction = null
	var/list/datum/action/clockwork_general/created_actions = list()

/datum/unit_test/clockwork_w08/Destroy()
	if(faction)
		if(ticker && ticker.mode)
			ticker.mode.factions -= faction
		factions_with_hud_icons -= faction
		QDEL_NULL(faction)
	created_actions.Cut()
	return ..()

/datum/unit_test/clockwork_w08/proc/setup_faction(components = 20)
	faction = allocate(/datum/faction/clockwork/w08_test_faction)
	factions_with_hud_icons -= faction
	if(ticker && ticker.mode)
		ticker.mode.factions += faction
	faction.give_components(components)
	return faction

/datum/unit_test/clockwork_w08/proc/make_human(turf/T, name, servant = FALSE)
	if(!T)
		T = get_test_centre()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	H.loc = T
	H.mind = new /datum/mind(name)
	H.mind.current = H
	H.mind.name = name
	H.real_name = name
	H.name = name
	if(servant)
		if(!faction)
			setup_faction()
		var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, faction, CLOCKWORK_SERVANT)
		R.antag = H.mind
		R.focus = CLOCK_BELLIGERENT
		H.mind.antag_roles[CLOCKWORK_SERVANT] = R
	return H

/datum/unit_test/clockwork_w08/proc/give_slab(mob/living/H)
	var/obj/item/clockwork_slab/S = allocate(/obj/item/clockwork_slab, H.loc)
	H.put_in_hands(S)
	return S

/datum/unit_test/clockwork_w08/proc/find_general(type)
	for(var/mob/living/simple_animal/hostile/clockwork/general/G in living_mob_list)
		if(istype(G, type) && !QDELETED(G))
			return G
	return null

/datum/unit_test/clockwork_w08/proc/make_harvest_objective(list/datum/mind/minds)
	var/datum/objective/target/clockwork_harvest/O = new
	O.targets = minds
	return O

/datum/unit_test/clockwork_w08/general_limits/start()
	setup_faction(50)
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/servant = make_human(centre, "W8 Servant", TRUE)
	var/obj/item/clockwork_slab/slab = give_slab(servant)
	var/turf/machine_turf = get_step(centre, EAST)
	var/obj/structure/clockwork/w08_weight_structure/M1 = allocate(/obj/structure/clockwork/w08_weight_structure, machine_turf)
	var/obj/structure/clockwork/w08_weight_structure/M2 = allocate(/obj/structure/clockwork/w08_weight_structure, get_step(centre, WEST))
	var/obj/structure/clockwork/w08_weight_structure/M3 = allocate(/obj/structure/clockwork/w08_weight_structure, get_step(centre, NORTH))
	TEST_ASSERT(M1 && M2 && M3, "The weight test machines should exist.")
	var/datum/clockwork_scripture/nezbere/scripture = allocate(/datum/clockwork_scripture/nezbere)

	TEST_ASSERT_NULL(scripture.can_recite(servant, slab), "One servant beside three machines should meet the general chorus.")
	qdel(M3)
	TEST_ASSERT_NOTNULL(scripture.can_recite(servant, slab), "Too little machine weight should refuse a general.")
	var/obj/structure/clockwork/w08_weight_structure/M4 = allocate(/obj/structure/clockwork/w08_weight_structure, get_step(centre, SOUTH))
	TEST_ASSERT_NOTNULL(M4, "The replacement weight machine should exist.")
	TEST_ASSERT_NULL(scripture.can_recite(servant, slab), "Restoring the machine weight should allow the recital again.")

	var/mob/dead/observer/ghost = allocate(/mob/dead/observer)
	scripture.ghost = ghost
	TEST_ASSERT(scripture.invoke(servant, slab, list(servant)), "Invoking the general scripture should manifest the general.")
	var/mob/living/simple_animal/hostile/clockwork/general/nezbere/N = find_general(/mob/living/simple_animal/hostile/clockwork/general/nezbere)
	TEST_ASSERT_NOTNULL(N, "Nezbere did not manifest.")
	TEST_ASSERT(N.manifested, "Nezbere did not mark itself manifested.")
	TEST_ASSERT_EQUAL(faction.clockwork_general_invocations[/datum/clockwork_scripture/nezbere], 1, "The general invocation count did not rise.")
	TEST_ASSERT_NOTNULL(scripture.can_recite(servant, slab), "A second general should be refused while one is active.")

	var/datum/clockwork_scripture/sevtug/other = allocate(/datum/clockwork_scripture/sevtug)
	other.ghost = allocate(/mob/dead/observer)
	TEST_ASSERT(!other.invoke(servant, slab, list(servant)), "A second general should not invoke while one is active.")
	TEST_ASSERT_NULL(other.ghost, "A failed invocation should clear its ghost.")
	var/datum/clockwork_scripture/neovgre/neovgre_scripture = allocate(/datum/clockwork_scripture/neovgre)
	TEST_ASSERT_NOTNULL(neovgre_scripture.can_recite(servant, slab), "Neovgre should refuse without enough invoker weight or metal.")

	N.depart()
	TEST_ASSERT(QDELETED(N), "Departing should remove the general.")
	TEST_ASSERT_NOTNULL(scripture.can_recite(servant, slab), "The same general should not be summoned twice in a round.")
	TEST_ASSERT(!scripture.invoke(servant, slab, list(servant)), "A repeated general invocation should fail.")
	TEST_ASSERT_NULL(other.can_recite(servant, slab), "Another general should be allowed after the first departs.")
	other.ghost = allocate(/mob/dead/observer)
	TEST_ASSERT(other.invoke(servant, slab, list(servant)), "The second general should manifest after the first departs.")
	var/mob/living/simple_animal/hostile/clockwork/general/S = find_general(/mob/living/simple_animal/hostile/clockwork/general/sevtug)
	TEST_ASSERT_NOTNULL(S, "Sevtug did not manifest through the ghost path.")
	S.depart()

	var/mob/living/carbon/human/victim = make_human(get_test_turf(3, 3), "Vessel Host")
	var/obj/item/device/mmi/posibrain/soul_vessel/V = allocate(/obj/item/device/mmi/posibrain/soul_vessel, servant.loc)
	var/datum/mind/host_mind = victim.mind
	V.brainmob.mind = host_mind
	host_mind.current = V.brainmob
	victim.mind = null
	servant.put_in_hands(V)
	var/datum/clockwork_scripture/nzcrentr/nz_scripture = allocate(/datum/clockwork_scripture/nzcrentr)
	TEST_ASSERT_NULL(nz_scripture.can_recite(servant, slab), "A held occupied soul vessel should satisfy the general host requirement.")
	TEST_ASSERT(!nz_scripture.needs_ghost, "A held soul vessel should be asked before ghosts.")
	TEST_ASSERT(nz_scripture.invoke(servant, slab, list(servant)), "A vessel-held mind should host the general.")
	var/mob/living/simple_animal/hostile/clockwork/general/G = find_general(/mob/living/simple_animal/hostile/clockwork/general/nzcrentr)
	TEST_ASSERT_NOTNULL(G, "The vessel-hosted general did not manifest.")
	TEST_ASSERT_EQUAL(G.mind, host_mind, "The vessel mind did not move into the general.")
	TEST_ASSERT_EQUAL(G.host_vessel, V, "The general did not remember its vessel.")
	G.depart()
	TEST_ASSERT_EQUAL(V.brainmob.mind, host_mind, "The host mind did not return to its vessel.")

	allocate(/mob/living/simple_animal/hostile/clockwork/general/inath_neq, centre)
	var/mob/living/simple_animal/hostile/clockwork/general/inath_neq/I = find_general(/mob/living/simple_animal/hostile/clockwork/general/inath_neq)
	TEST_ASSERT(I.manifest(1), "A short manifestation should start.")
	TEST_ASSERT(I.manifested, "The general should be manifested before its duration ends.")
	I.duration_expired()
	TEST_ASSERT(QDELETED(I), "A general should depart when its duration expires.")

/datum/unit_test/clockwork_w08/nezbere/start()
	setup_faction(30)
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/hostile/clockwork/general/nezbere/N = allocate(/mob/living/simple_animal/hostile/clockwork/general/nezbere, T)
	TEST_ASSERT(!N.clockwork_growth_cap_lifted(), "An unmanifested Nezbere should not lift the growth cap.")
	TEST_ASSERT_EQUAL(clockwork_nezbere_growth_multiplier(get_area(N)), 1, "An unmanifested Nezbere should not speed growth.")
	TEST_ASSERT(N.manifest(CLOCK_GENERAL_DURATION), "Nezbere should manifest.")
	TEST_ASSERT(N.clockwork_growth_cap_lifted(), "A manifested Nezbere should lift the growth cap.")
	TEST_ASSERT_EQUAL(clockwork_nezbere_growth_multiplier(get_area(N)), CLOCK_NEZBERE_GROWTH_MULT, "A manifested Nezbere should speed area growth.")
	TEST_ASSERT_EQUAL(N.foundry.get_energy(N), INFINITY, "The Replica Foundry should need no metal.")
	TEST_ASSERT(N.toggle_foundry(), "The Replica Foundry should arm.")
	TEST_ASSERT(N.foundry_armed, "The Replica Foundry stayed unarmed.")
	TEST_ASSERT(N.toggle_foundry(), "The Replica Foundry should disarm.")
	TEST_ASSERT(!N.foundry_armed, "The Replica Foundry stayed armed.")

	var/before_rep = faction.get_components(CLOCK_REPLICANT)
	var/before_geis = faction.get_components(CLOCK_GEIS)
	TEST_ASSERT(N.forge_soul_vessel(), "Nezbere should forge a soul vessel.")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_REPLICANT), before_rep - CLOCK_COST_SOUL_VESSEL[CLOCK_REPLICANT], "Forging a soul vessel did not spend replicant alloy.")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_GEIS), before_geis - CLOCK_COST_SOUL_VESSEL[CLOCK_GEIS], "Forging a soul vessel did not spend geis capacitors.")
	TEST_ASSERT(locate(/obj/item/device/mmi/posibrain/soul_vessel) in T, "A forged soul vessel was not created.")
	TEST_ASSERT(N.forge_anima_fragment(), "Nezbere should forge an anima fragment.")
	TEST_ASSERT(locate(/mob/living/simple_animal/hostile/clockwork/anima_fragment) in T, "A forged anima fragment was not created.")
	TEST_ASSERT(N.erect_mending_motor(), "Nezbere should erect a mending motor.")
	TEST_ASSERT(locate(/obj/structure/clockwork/mending_motor) in T, "A mending motor was not erected.")
	var/saved_pool = faction.w08_pool[CLOCK_BELLIGERENT]
	faction.w08_pool[CLOCK_BELLIGERENT] = 0
	TEST_ASSERT(!N.forge_anima_fragment(), "Forging without components should fail.")
	faction.w08_pool[CLOCK_BELLIGERENT] = saved_pool

	TEST_ASSERT(N.toggle_overwatch(), "Overwatch should toggle on.")
	TEST_ASSERT_EQUAL(round(N.base_movement_tally()), round(CLOCK_GENERAL_SPEED_PATHETIC * CLOCK_NEZBERE_OVERWATCH_SLOW), "Overwatch should slow Nezbere.")
	var/old_health = N.health
	N.adjustBruteLoss(100)
	TEST_ASSERT_EQUAL(round(old_health - N.health), round(100 * (100 - CLOCK_NEZBERE_OVERWATCH_ARMOR) / 100), "Overwatch should reduce incoming damage.")
	var/mob/living/carbon/human/target = make_human(get_step(T, EAST), "Overwatch Target")
	for(var/dx in -2 to 2)
		for(var/dy in -2 to 2)
			if(max(abs(dx), abs(dy)) != 2)
				continue
			var/turf/W = locate(T.x + dx, T.y + dy, T.z)
			if(W)
				W.ChangeTurf(/turf/simulated/wall)
	var/before_burn = target.getFireLoss()
	N.Life()
	TEST_ASSERT(target.getFireLoss() > before_burn, "Overwatch should shoot a nearby non-servant.")
	TEST_ASSERT(N.toggle_overwatch(), "Overwatch should toggle off.")
	TEST_ASSERT_EQUAL(round(N.base_movement_tally()), CLOCK_GENERAL_SPEED_PATHETIC, "Turning Overwatch off should restore speed.")

	N.depart()
	TEST_ASSERT(QDELETED(N), "Nezbere should depart.")
	TEST_ASSERT_EQUAL(clockwork_nezbere_growth_multiplier(get_area(T)), 1, "Growth speed should end when Nezbere departs.")

/datum/unit_test/clockwork_w08/inath/start()
	setup_faction(30)
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = make_human(get_step(T, EAST), "Inath Servant", TRUE)
	var/mob/living/carbon/human/target = make_human(get_step(T, WEST), "Inath Target")
	var/mob/living/simple_animal/hostile/clockwork/general/inath_neq/I = allocate(/mob/living/simple_animal/hostile/clockwork/general/inath_neq, T)
	TEST_ASSERT(I.manifest(CLOCK_GENERAL_DURATION), "Inath-Neq should manifest.")

	I.adjustBruteLoss(40)
	target.adjustBruteLoss(60)
	var/I_before = I.health
	var/target_before = target.getBruteLoss()
	TEST_ASSERT(I.life_rip(target), "Life Rip should affect an adjacent target.")
	TEST_ASSERT_EQUAL(round(target.getBruteLoss() - target_before), CLOCK_INATH_LIFE_RIP, "Life Rip should wound its target.")
	TEST_ASSERT_EQUAL(round(I.health - I_before), CLOCK_INATH_LIFE_RIP, "Life Rip should heal Inath-Neq.")
	TEST_ASSERT(!I.life_rip(target), "Life Rip should respect its cooldown.")
	I.next_life_rip = 0
	var/servant_brute = servant.getBruteLoss()
	TEST_ASSERT(!I.life_rip(servant), "Life Rip should refuse servants.")
	TEST_ASSERT_EQUAL(servant.getBruteLoss(), servant_brute, "A refused Life Rip should not wound a servant.")

	servant.adjustBruteLoss(50)
	var/serv_before = servant.getBruteLoss()
	var/res_before = target.getBruteLoss()
	TEST_ASSERT(I.start_vitality_resonator(target), "Vitality Resonator should link to a target.")
	I.next_resonator_tick = 0
	I.Life()
	TEST_ASSERT_EQUAL(round(target.getBruteLoss() - res_before), CLOCK_INATH_RESONATOR_DRAIN, "Vitality Resonator should drain its target.")
	TEST_ASSERT_EQUAL(round(serv_before - servant.getBruteLoss()), CLOCK_INATH_RESONATOR_DRAIN, "Vitality Resonator should heal nearby servants.")
	I.resonator_target = null

	var/mob/living/carbon/human/attacker = make_human(get_step(T, NORTH), "Inath Attacker")
	TEST_ASSERT(servant.clockwork_record_strike(attacker), "A strike on a servant should be counted.")
	TEST_ASSERT_EQUAL(attacker.clockwork_servant_strikes, 1, "A strike on a servant should be counted.")
	attacker.clockwork_servant_strikes = CLOCK_INATH_RAY_STRIKE_CAP + 5
	target.adjustFireLoss(0)
	var/fire_before = attacker.getFireLoss()
	TEST_ASSERT(I.judgement_ray(attacker), "Judgement Ray should doom a target.")
	TEST_ASSERT_EQUAL(I.judgement_rays.len, 1, "Judgement Ray did not create its effect.")
	var/datum/clockwork_judgement_ray/R = I.judgement_rays[1]
	R.next_tick = 0
	R.process()
	TEST_ASSERT_EQUAL(round(attacker.getFireLoss() - fire_before), CLOCK_INATH_RAY_DAMAGE_PER_STRIKE * CLOCK_INATH_RAY_STRIKE_CAP, "Judgement Ray should cap damage at the strike cap.")
	I.next_ray = 0
	TEST_ASSERT(I.judgement_ray(attacker), "Judgement Ray should refresh an existing ray.")
	TEST_ASSERT_EQUAL(I.judgement_rays.len, 1, "Judgement Ray should not stack on one target.")
	qdel(R)

	I.next_stopped_moment = 0
	I.use_stopped_moment()
	TEST_ASSERT(I.next_stopped_moment > world.time, "Stopped Moment should enter cooldown.")
	TEST_ASSERT(!I.use_stopped_moment(), "Stopped Moment should respect its cooldown.")
#ifdef CLOCKWORK_W16_BODIES
	I.next_stopped_moment = 0
	var/flags_before = servant.flags
	TEST_ASSERT(I.use_stopped_moment(), "Stopped Moment should activate.")
	TEST_ASSERT(servant.flags & TIMELESS, "Stopped Moment should spare a servant's movement.")
	TEST_ASSERT(!(target.flags & TIMELESS), "Stopped Moment should not spare a non-servant.")
	servant.flags = flags_before
#endif

	TEST_ASSERT(I.cast_vanguard(servant), "Vanguard should bless a servant.")
	TEST_ASSERT_NOTNULL(servant.clockwork_vanguard, "Vanguard did not attach its ward.")

	I.depart()
	TEST_ASSERT(QDELETED(I), "Inath-Neq should depart.")

/datum/unit_test/clockwork_w08/strike_counter_preexisting/start()
	setup_faction(10)
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = make_human(T, "Tracker Servant", TRUE)
	var/mob/living/carbon/human/attacker = make_human(get_step(T, EAST), "Tracker Attacker")
	var/mob/living/carbon/human/outsider = make_human(get_step(T, WEST), "Tracker Outsider")
	TEST_ASSERT(!outsider.clockwork_record_strike(attacker), "A strike on a non-servant should not be counted.")
	TEST_ASSERT_EQUAL(attacker.clockwork_servant_strikes, 0, "A strike on a non-servant should not be counted.")
	TEST_ASSERT(servant.clockwork_record_strike(attacker), "A strike on a servant should be counted before a general manifests.")
	TEST_ASSERT_EQUAL(attacker.clockwork_servant_strikes, 1, "Strikes should be tracked before a general manifests.")
	var/mob/living/simple_animal/hostile/clockwork/general/inath_neq/I = allocate(/mob/living/simple_animal/hostile/clockwork/general/inath_neq, T)
	TEST_ASSERT(I.manifest(CLOCK_GENERAL_DURATION), "Inath-Neq should manifest.")
	TEST_ASSERT_EQUAL(attacker.clockwork_servant_strikes, 1, "Manifesting should not reset prior strikes.")
	I.depart()

/datum/unit_test/clockwork_w08/no_cult_plating/start()
	TEST_ASSERT_NULL(get_clockwork_faction(), "This test needs no active clockwork faction.")
	var/turf/T = get_test_centre()
	var/obj/mecha/M = allocate(/obj/mecha, T)
	M.clockworkify()
	TEST_ASSERT(!M.clockwork_plated, "An unclaimed artifact should not plate a mech without a cult.")
	TEST_ASSERT(M.overlays.len == 0, "A no-op clockworkify should not add a plating overlay.")
	TEST_ASSERT(!M.clockwork_convert(), "Clockwork conversion should need an active cult.")

/datum/unit_test/clockwork_w08/pai_refused/start()
	setup_faction(0)
	var/turf/T = get_test_centre()
	var/obj/mecha/brass_mech = allocate(/obj/mecha, get_step(T, EAST))
	TEST_ASSERT(brass_mech.clockwork_convert(), "The brass mech should plate.")
	var/obj/item/device/paicard/pai_card = allocate(/obj/item/device/paicard, get_test_turf(0, 0))
	var/mob/living/silicon/pai/w08_test_pai/pai = allocate(/mob/living/silicon/pai/w08_test_pai, pai_card)
	pai_card.setPersonality(pai)
	pai.software += SOFT_MECH
	brass_mech.install_pai(pai_card)
	TEST_ASSERT(brass_mech.occupant != pai, "A brass mech should refuse a pAI pilot.")
	TEST_ASSERT(!brass_mech.pai_take_control(pai), "pai_take_control should refuse a brass mech.")
	TEST_ASSERT_EQUAL(brass_mech.pai_role(pai), MECH_PAI_COPILOT, "The refused pAI should remain a co-pilot.")

/datum/unit_test/clockwork_w08/ordinary_mech_entry/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/inserter = make_human(get_step(T, WEST), "Mech Inserter")
	var/obj/mecha/unit_test_w08/human_mech = allocate(/obj/mecha/unit_test_w08, T)
	var/mob/living/carbon/human/pilot = make_human(get_step(T, EAST), "Mech Pilot")
	TEST_ASSERT(human_mech.pilot_has_client(pilot), "The test mech should report a client for the pilot.")
	TEST_ASSERT(pilot in range(1, human_mech), "The test pilot should stand next to the mech.")
	usr = pilot
	TEST_ASSERT(human_mech.moved_inside(pilot), "An ordinary mech should accept a human pilot.")
	usr = null
	TEST_ASSERT_EQUAL(human_mech.occupant, pilot, "The human pilot did not enter the ordinary mech.")
	human_mech.occupant = null
	pilot.forceMove(get_step(T, EAST))

	var/obj/mecha/unit_test_w08/mmi_mech = allocate(/obj/mecha/unit_test_w08, T)
	var/obj/item/device/mmi/mmi = allocate(/obj/item/device/mmi, inserter.loc)
	mmi.brainmob = allocate(/mob/living/carbon/brain, mmi)
	mmi.brainmob.forceMove(mmi)
	mmi.brainmob.container = mmi
	inserter.put_in_hands(mmi)
	usr = inserter
	TEST_ASSERT(mmi_mech.mmi_move_inside(mmi, inserter), "An ordinary mech should accept an MMI pilot.")
	usr = null
	TEST_ASSERT_EQUAL(mmi_mech.occupant, mmi.brainmob, "The MMI brain did not enter the ordinary mech.")
	mmi_mech.occupant = null
	mmi.brainmob.forceMove(mmi)
	mmi.forceMove(inserter.loc)

	var/obj/mecha/unit_test_w08/posi_mech = allocate(/obj/mecha/unit_test_w08, T)
	var/obj/item/device/mmi/posibrain/posibrain = allocate(/obj/item/device/mmi/posibrain, inserter.loc)
	inserter.put_in_hands(posibrain)
	usr = inserter
	TEST_ASSERT(posi_mech.mmi_move_inside(posibrain, inserter), "An ordinary mech should accept a posibrain pilot.")
	usr = null
	TEST_ASSERT_EQUAL(posi_mech.occupant, posibrain.brainmob, "The posibrain did not enter the ordinary mech.")
	posi_mech.occupant = null
	posibrain.brainmob.forceMove(posibrain)
	posibrain.forceMove(inserter.loc)

/datum/unit_test/clockwork_w08/deconverted_pilot/start()
	setup_faction(0)
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/servant = make_human(get_step(T, EAST), "Brass Pilot", TRUE)
	var/obj/mecha/unit_test_w08/M = allocate(/obj/mecha/unit_test_w08, T)
	TEST_ASSERT(M.clockwork_convert(), "The brass mech should plate.")
	M.occupant = servant
	servant.forceMove(M)
	TEST_ASSERT(M.occupant_allowed(servant), "A servant should pilot a brass mech.")
	servant.mind.antag_roles -= CLOCKWORK_SERVANT
	TEST_ASSERT(!M.occupant_allowed(servant), "A deconverted pilot should not be allowed in a brass mech.")
	M.process()
	TEST_ASSERT_NULL(M.occupant, "A deconverted pilot should be ejected from a brass mech.")
	TEST_ASSERT(servant.loc != M, "A deconverted pilot stayed inside the brass mech.")

/datum/unit_test/clockwork_w08/sevtug/start()
	setup_faction(30)
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/hostile/clockwork/general/sevtug/S = allocate(/mob/living/simple_animal/hostile/clockwork/general/sevtug, T)
	TEST_ASSERT(S.manifest(CLOCK_GENERAL_DURATION), "Sevtug should manifest.")
	TEST_ASSERT(S.sight & SEE_MOBS, "Sevtug should have permanent thermal sight.")
	var/mob/living/carbon/human/target = make_human(get_step(T, EAST), "Sevtug Target")
	var/mob/living/carbon/human/servant = make_human(get_step(T, WEST), "Sevtug Servant", TRUE)

	TEST_ASSERT(S.overclock(target), "Overclock should affect a target.")
	TEST_ASSERT(target.confused >= 5, "Overclock should confuse the target for its duration.")
	TEST_ASSERT(target.movement_speed_modifier < 1, "Overclock should slow the target.")
	TEST_ASSERT(!S.overclock(target), "Overclock should respect its cooldown.")
	TEST_ASSERT(S.mania_pulse(), "Mania Pulse should fire.")
	TEST_ASSERT(target.brainloss > 0, "Mania Pulse should hurt a non-servant's mind.")
	TEST_ASSERT(servant.brainloss == 0, "Mania Pulse should spare servants.")
	TEST_ASSERT(!S.mania_pulse(), "Mania Pulse should respect its cooldown.")

	TEST_ASSERT(S.toggle_haze(), "Sevtug should enter Terror Haze.")
	TEST_ASSERT(S.haze, "Sevtug did not enter the haze.")
	TEST_ASSERT(S.abilities_blocked(), "Terror Haze should block abilities.")
	TEST_ASSERT_EQUAL(S.adjustBruteLoss(50), 0, "Terror Haze should ignore ordinary damage.")
	var/h_haze = S.health
	TEST_ASSERT(S.reagent_act(HOLYWATER, TOUCH, 5), "Holy water should hurt a hazed Sevtug.")
	TEST_ASSERT_EQUAL(round(h_haze - S.health), CLOCK_GENERAL_HOLYWATER_DAMAGE * 5, "Holy water damage was wrong.")
	TEST_ASSERT(S.toggle_haze(), "Sevtug should leave Terror Haze.")
	TEST_ASSERT(!S.haze && !S.abilities_blocked(), "Leaving the haze should restore solidity.")
	TEST_ASSERT(S.can_ventcrawl(), "Sevtug should be able to ventcrawl.")

	var/obj/item/weapon/nullrod/rod = allocate(/obj/item/weapon/nullrod, target.loc)
	target.put_in_hands(rod)
	var/rod_brain = target.brainloss
	TEST_ASSERT(!S.sevtug_geis(target), "A held null rod should block Geis.")
	TEST_ASSERT_EQUAL(target.brainloss, rod_brain, "A blocked Geis should not burn the mind.")
	target.drop_from_inventory(rod)

	var/brain_before = target.brainloss
	TEST_ASSERT(S.sevtug_geis(target), "Geis should affect an adjacent non-servant.")
	TEST_ASSERT(target.brainloss >= brain_before + CLOCK_SEVTUG_GEIS_BRAIN || target.stat == DEAD, "Geis should burn an ordinary mind.")

	var/mob/living/carbon/human/marked = make_human(get_step(T, SOUTH), "Sevtug Marked")
	var/datum/mind/marked_mind = marked.mind
	var/datum/objective/target/clockwork_harvest/HO = make_harvest_objective(list(marked_mind))
	faction.objective_holder.objectives += HO
	HO.faction = faction
	TEST_ASSERT(is_clockwork_harvest_target(marked), "The test harvest target was not recognized.")
#ifdef CLOCKWORK_W4_BODIES
	var/list/before_vessels = list()
	for(var/obj/item/device/mmi/posibrain/soul_vessel/existing in range(2, S))
		before_vessels += existing
	TEST_ASSERT(S.sevtug_geis(marked), "Geis should bind a harvest target.")
	var/obj/item/device/mmi/posibrain/soul_vessel/new_vessel = null
	for(var/obj/item/device/mmi/posibrain/soul_vessel/V in range(2, S))
		if(!(V in before_vessels))
			new_vessel = V
			break
	TEST_ASSERT_NOTNULL(new_vessel, "Geis did not create a soul vessel for a harvest target.")
	if(new_vessel)
		TEST_ASSERT_NOTNULL(new_vessel.brainmob.mind, "The harvest target's mind was not placed in the soul vessel.")
		TEST_ASSERT(marked_mind.clockwork_harvested, "Geis harvest did not flag the target as harvested.")
		TEST_ASSERT(is_held_by_ratvar(marked_mind), "The harvested mind should count as held by Ratvar.")
		TEST_ASSERT_EQUAL(marked.stat, DEAD, "Harvesting should leave the body dead.")
#else
	var/marked_brain = marked.brainloss
	TEST_ASSERT(S.sevtug_geis(marked), "Geis should bind a harvest target.")
	TEST_ASSERT(marked.brainloss >= marked_brain + CLOCK_SEVTUG_GEIS_BRAIN || marked.stat == DEAD, "Geis should burn the mind while the vessel extract is stubbed.")
#endif

	TEST_ASSERT(S.inquisition(target), "Inquisition should start.")
	TEST_ASSERT_EQUAL(S.inquisition_target, target, "Inquisition did not remember its target.")
	S.end_inquisition()
	TEST_ASSERT_NULL(S.inquisition_target, "Inquisition did not end.")
	S.depart()
	TEST_ASSERT(QDELETED(S), "Sevtug should depart.")

/datum/unit_test/clockwork_w08/nzcrentr/start()
	setup_faction(30)
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/N = allocate(/mob/living/simple_animal/hostile/clockwork/general/nzcrentr, T)
	TEST_ASSERT(N.manifest(CLOCK_GENERAL_DURATION), "Nzcrentr should manifest.")
	TEST_ASSERT(clockwork_nzcrentr_manifested(), "Nzcrentr should open the Hierophant network while manifested.")
	var/mob/living/carbon/human/target = make_human(get_step(T, EAST), "Nzcrentr Target")

	var/health_before = N.health
	var/burn_before = target.getFireLoss()
	TEST_ASSERT(N.direct_transmission(target), "Direct Transmission should hit a target.")
	TEST_ASSERT_EQUAL(round(health_before - N.health), CLOCK_NZCRENTR_SHOCK_COST, "Direct Transmission should cost health.")
	TEST_ASSERT_EQUAL(round(target.getFireLoss() - burn_before), CLOCK_NZCRENTR_SHOCK, "Direct Transmission should shock the target.")
	var/starved_health = N.health
	N.health = CLOCK_NZCRENTR_SHOCK_COST
	TEST_ASSERT(!N.direct_transmission(target), "Abilities should refuse when health cannot pay the cost.")
	N.health = starved_health

	var/obj/mecha/M = allocate(/obj/mecha, get_step(T, WEST))
	if(M.cell)
		M.cell.charge = min(M.cell.maxcharge, CLOCK_VOLT_DRAIN_RATE * 2)
	var/charge_before = M.cell ? M.cell.charge : 0
	N.health = 100
	TEST_ASSERT(N.volt_void(), "Volt Void should drain a nearby cell.")
	TEST_ASSERT(M.cell.charge < charge_before, "Volt Void should drain the mech cell.")
	TEST_ASSERT(N.health > 100, "Volt Void should restore Nzcrentr's health.")
	TEST_ASSERT(!N.volt_void(), "Volt Void should respect its cooldown.")

	var/pulse_health = N.health
	TEST_ASSERT(N.interdiction_pulse(), "Interdiction Pulse should fire.")
	TEST_ASSERT_EQUAL(round(pulse_health - N.health), CLOCK_NZCRENTR_PULSE_COST, "Interdiction Pulse should cost health.")
	TEST_ASSERT_EQUAL(radio_jamming_severity(N), 100, "Interdiction Pulse should jam local radios.")
	TEST_ASSERT_NOTNULL(N.pulse_jammer, "Interdiction Pulse did not place a jammer.")
	TEST_ASSERT_EQUAL(N.pulse_jammer.jam_radius, CLOCK_NZCRENTR_PULSE_RANGE, "Interdiction Pulse should jam over its whole range.")
	N.end_pulse()
	TEST_ASSERT_EQUAL(radio_jamming_severity(N), 0, "Ending the pulse should clear the jamming.")
	TEST_ASSERT_NULL(N.pulse_jammer, "Interdiction Pulse left its jammer behind.")

	N.cable_diving = TRUE
	N.cable_net = null
	var/cancel_health = N.health
	TEST_ASSERT(!N.cable_diver_activate(), "Cable Diver without an exit prompt should not eject.")
	TEST_ASSERT_EQUAL(N.health, cancel_health, "Cancelling Cable Diver should not hurt Nzcrentr.")
	N.update_canmove()
	TEST_ASSERT_EQUAL(N.canmove, FALSE, "Cable Diver should hold Nzcrentr in place.")
	TEST_ASSERT(!N.Move(get_step(T, EAST)), "Cable Diver should block movement while inside the powernet.")
	var/cable_health = N.health
	TEST_ASSERT(N.exit_cable(null), "Leaving the powernet without an APC should still eject.")
	TEST_ASSERT_EQUAL(round(cable_health - N.health), CLOCK_NZCRENTR_CABLE_EXIT_DAMAGE, "An unsafe Cable Diver exit should hurt Nzcrentr.")
	TEST_ASSERT(!N.cable_diving, "Cable Diver did not clear its state.")

	N.health = N.maxHealth
	N.Life()
	TEST_ASSERT_EQUAL(N.see_invisible, SEE_INVISIBLE_LEVEL_TWO, "Nzcrentr should have true sight at high health.")
	N.health = N.maxHealth / 2
	N.Life()
	TEST_ASSERT_EQUAL(N.see_invisible, SEE_INVISIBLE_LIVING, "Nzcrentr should lose true sight at low health.")

	var/emp_health = N.health
	N.emp_act(1)
	TEST_ASSERT_EQUAL(round(emp_health - N.health), CLOCK_NZCRENTR_EMP_DRAIN, "EMP should drain Nzcrentr's health.")

	N.depart()
	TEST_ASSERT(QDELETED(N), "Nzcrentr should depart.")
	TEST_ASSERT(!clockwork_nzcrentr_manifested(), "The Hierophant network should close when Nzcrentr departs.")

/datum/unit_test/clockwork_w08/neovgre/start()
	setup_faction(30)
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/non_servant = make_human(get_step(T, EAST), "Neovgre Outsider")
	var/mob/living/carbon/human/servant = make_human(get_step(T, WEST), "Neovgre Servant", TRUE)
	var/mob/living/simple_animal/hostile/clockwork/general/nezbere/general = allocate(/mob/living/simple_animal/hostile/clockwork/general/nezbere, get_step(T, NORTH))
	var/mob/living/simple_animal/hostile/clockwork/construct = allocate(/mob/living/simple_animal/hostile/clockwork, get_step(T, SOUTH))
	var/mob/camera/eminence/em = allocate(/mob/camera/eminence, get_step(T, NORTH))
	TEST_ASSERT(is_clockwork_pilot(servant), "A living human servant should pilot Neovgre.")
	TEST_ASSERT(!is_clockwork_pilot(non_servant), "A non-servant human should not pilot Neovgre.")
	TEST_ASSERT(!is_clockwork_pilot(general), "A general should not pilot Neovgre.")
	TEST_ASSERT(!is_clockwork_pilot(construct), "A construct should not pilot Neovgre.")
	TEST_ASSERT(!is_clockwork_pilot(em), "The Eminence should not pilot Neovgre.")

	var/obj/item/device/mmi/posibrain/soul_vessel/V = allocate(/obj/item/device/mmi/posibrain/soul_vessel, T)
	V.brainmob.mind = new /datum/mind("Harvested Mind")
	V.brainmob.mind.current = V.brainmob
	V.brainmob.mind.clockwork_harvested = TRUE
	TEST_ASSERT(is_clockwork_pilot(V.brainmob), "An MMI holding a harvested mind should pilot Neovgre.")
	var/obj/item/device/mmi/posibrain/plain_mmi = allocate(/obj/item/device/mmi/posibrain, T)
	plain_mmi.brainmob.mind = new /datum/mind("Crew Mind")
	plain_mmi.brainmob.mind.current = plain_mmi.brainmob
	TEST_ASSERT(!is_clockwork_pilot(plain_mmi.brainmob), "An MMI holding an ordinary mind should not pilot Neovgre.")

	var/obj/mecha/combat/neovgre/neovgre = allocate(/obj/mecha/combat/neovgre, T)
	TEST_ASSERT(neovgre.clockwork_plated, "Neovgre should be clockwork plated.")
	TEST_ASSERT(neovgre.occupant_allowed(servant), "Neovgre should allow a living servant to enter.")
	TEST_ASSERT(!neovgre.occupant_allowed(non_servant), "Neovgre should refuse a non-servant.")
	TEST_ASSERT(!neovgre.occupant_allowed(general), "Neovgre should refuse a general.")
	TEST_ASSERT(!neovgre.occupant_allowed(em), "Neovgre should refuse the Eminence.")
	TEST_ASSERT(neovgre.occupant_allowed(V.brainmob), "Neovgre should allow a vessel holding a harvested mind.")
	TEST_ASSERT(!neovgre.occupant_allowed(plain_mmi.brainmob), "Neovgre should refuse a plain MMI.")

	neovgre.occupant = servant
	neovgre.health = initial(neovgre.health) - 10
	var/tox_before = servant.getToxLoss()
	neovgre.clockwork_process()
	TEST_ASSERT(servant.getToxLoss() > tox_before, "Piloting Neovgre should poison the pilot.")
	TEST_ASSERT_EQUAL(round(neovgre.health), round(initial(neovgre.health) - 10 + CLOCK_NEOVGRE_REGEN), "Neovgre should regenerate damage.")
	neovgre.occupant = null

	var/obj/mecha/brass_mech = allocate(/obj/mecha, get_step(T, SOUTH))
	TEST_ASSERT(brass_mech.occupant_allowed(non_servant), "An ordinary mech should allow anyone.")
	TEST_ASSERT(brass_mech.clockwork_convert(), "Clockwork conversion should plate the mech.")
	TEST_ASSERT(brass_mech.clockwork_plated, "Clockwork plating should mark the mech.")
	TEST_ASSERT(!brass_mech.occupant_allowed(non_servant), "A brass mech should refuse a non-servant.")
	TEST_ASSERT(brass_mech.occupant_allowed(servant), "A brass mech should allow a servant.")
	TEST_ASSERT_EQUAL(brass_mech.operation_req_access.len, 0, "A brass mech should clear its access list.")
	TEST_ASSERT(brass_mech.overlays.len > 0, "Clockwork plating should add a brass plating overlay.")
	brass_mech.dir = EAST
	brass_mech.process()
	TEST_ASSERT_EQUAL(brass_mech.clockwork_overlay.dir, EAST, "The brass plating overlay should follow the mech's dir.")
	var/turf/brass_turf = get_test_turf(5, 5)
	brass_turf.ChangeTurf(/turf/simulated/floor/mineral/clockwork/w08_test_brass)
	brass_mech.forceMove(brass_turf)
	brass_mech.health = initial(brass_mech.health) - 5
	brass_mech.clockwork_process()
	TEST_ASSERT_EQUAL(round(brass_mech.health), round(initial(brass_mech.health) - 5 + CLOCK_BRASS_MECH_REGEN), "A brass mech should regenerate on brass turf.")

	var/mob/living/carbon/human/suppressed = make_human(get_step(T, EAST), "Suppressed Target")
	var/datum/clockwork_suppress/suppress = new /datum/clockwork_suppress(suppressed)
	TEST_ASSERT_EQUAL(suppressed.m_intent, M_INTENT_WALK, "Suppress should force walking.")
	suppressed.m_intent = M_INTENT_RUN
	suppress.enforce_walk()
	TEST_ASSERT_EQUAL(suppressed.m_intent, M_INTENT_WALK, "Suppress should keep forcing walking.")
	suppress.restore()
	TEST_ASSERT_EQUAL(suppressed.m_intent, M_INTENT_RUN, "Suppress should release the walk lock when it ends.")

	var/mob/living/carbon/human/reciter = make_human(T, "Neovgre Reciter", TRUE)
	var/obj/item/clockwork_slab/slab = give_slab(reciter)
	var/obj/item/stack/sheet/metal/metal = allocate(/obj/item/stack/sheet/metal, reciter.loc, CLOCK_NEOVGRE_METAL)
	reciter.put_in_hands(metal)
	allocate(/obj/structure/clockwork/w08_weight_structure, get_step(T, EAST))
	allocate(/obj/structure/clockwork/w08_weight_structure, get_step(T, WEST))
	var/datum/clockwork_scripture/neovgre/neovgre_scripture = allocate(/datum/clockwork_scripture/neovgre)
	TEST_ASSERT_NULL(neovgre_scripture.can_recite(reciter, slab), "Neovgre should be recitable with enough weight and metal.")
	faction.w08_pool[CLOCK_BELLIGERENT] = 0
	TEST_ASSERT(!neovgre_scripture.invoke(reciter, slab, list(reciter)), "Invoking Neovgre without components should fail.")
	TEST_ASSERT_EQUAL(faction.clockwork_neovgre_forged, 0, "A failed Neovgre invocation should not spend its round limit.")
	faction.give_components(30)
	faction.clockwork_neovgre_forged = CLOCK_NEOVGRE_MAX
	TEST_ASSERT_NOTNULL(neovgre_scripture.can_recite(reciter, slab), "Neovgre should be refused after its per-round limit.")
	TEST_ASSERT(!neovgre_scripture.invoke(reciter, slab, list(reciter)), "Invoking past the Neovgre limit should fail.")

