/datum/faction/clockwork/w04_test_faction
	var/list/w04_components = list()
	var/w04_unlocked_tier = CLOCK_TIER_JUDGEMENT
	var/w04_construct_slots = 3
	var/list/w04_registered_constructs = list()

/datum/faction/clockwork/w04_test_faction/get_components(id)
	return w04_components[id] || 0

/datum/faction/clockwork/w04_test_faction/has_components(list/costs, obj/item/clockwork_slab/S)
	if(!costs)
		return TRUE
	for(var/id in costs)
		if(get_components(id) < costs[id])
			return FALSE
	return TRUE

/datum/faction/clockwork/w04_test_faction/spend_components(list/costs, obj/item/clockwork_slab/S)
	if(!has_components(costs, S))
		return FALSE
	for(var/id in costs)
		w04_components[id] = get_components(id) - costs[id]
	return TRUE

/datum/faction/clockwork/w04_test_faction/add_components(id, amount)
	if(!id || !amount)
		return 0
	w04_components[id] = get_components(id) + amount
	return amount

/datum/faction/clockwork/w04_test_faction/tier_unlocked(tier)
	return tier <= w04_unlocked_tier

/datum/faction/clockwork/w04_test_faction/construct_slots_left()
	return w04_construct_slots - w04_registered_constructs.len

/datum/faction/clockwork/w04_test_faction/register_construct(mob/M)
	if(M)
		w04_registered_constructs |= M

/datum/faction/clockwork/w04_test_faction/unregister_construct(mob/M)
	w04_registered_constructs -= M

/datum/unit_test/clockwork_w04
	abstract_type = /datum/unit_test/clockwork_w04
	var/datum/faction/clockwork/w04_test_faction/faction = null

/datum/unit_test/clockwork_w04/proc/setup_faction()
	faction = new()
	factions_with_hud_icons -= faction
	if(ticker && ticker.mode)
		ticker.mode.factions += faction
	for(var/id in list(CLOCK_BELLIGERENT, CLOCK_VANGUARD, CLOCK_GEIS, CLOCK_REPLICANT, CLOCK_HIEROPHANT))
		faction.w04_components[id] = 10
	return faction

/datum/unit_test/clockwork_w04/Destroy()
	if(faction)
		if(ticker && ticker.mode)
			ticker.mode.factions -= faction
		factions_with_hud_icons -= faction
		qdel(faction)
		faction = null
	return ..()

/datum/unit_test/clockwork_w04/proc/make_human(turf/T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	H.mind_initialize()
	H.mind.assigned_role = "Assistant"
	return H

/datum/unit_test/clockwork_w04/proc/make_servant(turf/T)
	if(!faction)
		setup_faction()
	var/mob/living/carbon/human/H = make_human(T)
	var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, faction, CLOCKWORK_SERVANT)
	R.antag = H.mind
	R.focus = CLOCK_BELLIGERENT
	H.mind.antag_roles[CLOCKWORK_SERVANT] = R
	var/obj/item/clockwork_slab/S = allocate(/obj/item/clockwork_slab, T)
	H.put_in_hands(S)
	return H

/datum/unit_test/clockwork_w04/proc/make_cultist(turf/T)
	if(!faction)
		setup_faction()
	var/mob/living/carbon/human/H = make_human(T)
	var/datum/role/cultist/C = allocate(/datum/role/cultist, null, faction, CULTIST)
	C.antag = H.mind
	H.mind.antag_roles[CULTIST] = C
	return H

/datum/unit_test/clockwork_w04/proc/find_servant_slab(mob/living/carbon/human/H)
	for(var/obj/item/clockwork_slab/S in H.held_items)
		return S
	return null

/datum/unit_test/clockwork_w04/vessel/start()
	setup_faction()
	var/mob/living/carbon/human/victim = make_human(get_test_turf(1, 1))
	var/mob/living/carbon/human/user = make_servant(get_test_turf(2, 1))
	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = allocate(/obj/item/device/mmi/posibrain/soul_vessel, get_test_turf(3, 1))
	var/datum/mind/victim_mind = victim.mind
	TEST_ASSERT(victim_mind, "victim has no mind")
	TEST_ASSERT(!vessel.extract(victim, user), "conscious human was extracted")
	victim.stat = UNCONSCIOUS
	TEST_ASSERT(vessel.extract(victim, user), "unconscious human was not extracted")
	TEST_ASSERT_EQUAL(vessel.brainmob.mind, victim_mind, "mind not in vessel")
	TEST_ASSERT(victim_mind.clockwork_harvested, "extraction did not flag harvest")
	TEST_ASSERT(is_held_by_ratvar(victim_mind), "mind in vessel is not held by Ratvar")
	TEST_ASSERT(!victim.internal_organs_by_name["brain"], "victim kept their brain")
	TEST_ASSERT_EQUAL(victim.stat, DEAD, "victim was not killed")

	var/mob/living/carbon/human/conscious = make_human(get_test_turf(4, 1))
	TEST_ASSERT(!vessel.extract(conscious, user), "occupied vessel accepted another mind")

	var/mob/living/carbon/human/bound = make_human(get_test_turf(5, 1))
	var/datum/mind/bound_mind = bound.mind
	var/obj/item/device/mmi/posibrain/soul_vessel/vessel2 = allocate(/obj/item/device/mmi/posibrain/soul_vessel, get_test_turf(6, 1))
	TEST_ASSERT(vessel2.extract_bound_target(bound, user), "bound target was not extracted")
	TEST_ASSERT(bound_mind.clockwork_harvested && is_held_by_ratvar(bound_mind), "bound harvest was not flagged")
	TEST_ASSERT_EQUAL(vessel2.brainmob.mind, bound_mind, "bound mind not in vessel")

	var/mob/living/simple_animal/hostile/clockwork/beholder/beholder = allocate(/mob/living/simple_animal/hostile/clockwork/beholder, get_test_turf(7, 1))
	TEST_ASSERT(vessel.transfer_mind_to(beholder), "vessel could not move its mind to a construct")
	TEST_ASSERT_EQUAL(beholder.mind, victim_mind, "construct did not receive the mind")
	TEST_ASSERT(victim_mind.clockwork_harvested, "harvest flag was lost on construct")
	TEST_ASSERT(is_held_by_ratvar(victim_mind), "mind in construct is not held by Ratvar")

/datum/unit_test/clockwork_w04/armor/start()
	setup_faction()
	var/mob/living/carbon/monkey/nonservant = allocate(/mob/living/carbon/monkey, get_test_turf(1, 1))
	var/list/armor_types = list(
		/obj/item/clothing/head/helmet/ratvarian,
		/obj/item/clothing/suit/armor/ratvarian,
		/obj/item/clothing/gloves/ratvarian,
		/obj/item/clothing/shoes/magboots/ratvarian,
	)
	var/list/armor_slots = list(slot_head, slot_wear_suit, slot_gloves, slot_shoes)
	for(var/i = 1 to armor_types.len)
		var/obj/item/clothing/piece = allocate(armor_types[i], get_test_turf(1, 1))
		TEST_ASSERT_EQUAL(piece.mob_can_equip(nonservant, armor_slots[i]), CANNOT_EQUIP, "[piece] accepted a non-servant")

	var/mob/living/carbon/human/cultist = make_cultist(get_test_turf(2, 1))
	var/obj/item/clothing/head/helmet/ratvarian/helmet = allocate(/obj/item/clothing/head/helmet/ratvarian, get_test_turf(2, 1))
	TEST_ASSERT_EQUAL(helmet.mob_can_equip(cultist, slot_head), CANNOT_EQUIP, "helmet accepted a blood cultist")
	TEST_ASSERT(cultist.getBruteLoss() >= CLOCK_ARMOR_CULTIST_HELMET_BRUTE, "helmet did not hurt the blood cultist")

	var/mob/living/carbon/human/servant = make_servant(get_test_turf(3, 1))
	var/obj/item/clothing/shoes/magboots/ratvarian/greaves = allocate(/obj/item/clothing/shoes/magboots/ratvarian, get_test_turf(3, 1))
	TEST_ASSERT(istype(greaves, /obj/item/clothing/shoes/magboots), "greaves are not magboots")
	TEST_ASSERT(greaves.clothing_flags & NOSLIP, "greaves do not have NOSLIP")
	TEST_ASSERT(servant.equip_to_slot_if_possible(greaves, slot_shoes), "servant could not wear greaves")
	TEST_ASSERT(istype(servant.shoes, /obj/item/clothing/shoes/magboots) && (servant.shoes.clothing_flags & NOSLIP), "gravity check would stun the servant")

	allocate(/obj/structure/clockwork/w0_weight_structure, get_test_turf(3, 2))
	var/datum/clockwork_scripture/fellowship_armory/armory = get_clockwork_scripture(CLOCK_SCRIPTURE_FELLOWSHIP_ARMORY)
	TEST_ASSERT(armory.living_invokers_only, "Fellowship Armory should ignore machine invokers")
	var/list/gathered = armory.gather_invokers(servant)
	TEST_ASSERT_EQUAL(length(gathered[1]), 1, "Armory gathered a machine as a living invoker")
	TEST_ASSERT_EQUAL(gathered[2], 1, "Armory counted machine invoker weight")

/datum/unit_test/clockwork_w04/spear/start()
	var/mob/living/carbon/human/user = make_servant(get_test_turf(1, 1))
	var/datum/action/function_call/A = allocate(/datum/action/function_call, null)
	A.Grant(user)
	TEST_ASSERT(A.Trigger(), "Function Call action did not trigger")
	var/obj/item/weapon/melee/clockwork_spear/spear = A.summoned_spear
	TEST_ASSERT_NOTNULL(spear, "Function Call did not create a spear")
	TEST_ASSERT(!(spear.sharpness_flags & SHARP_TIP), "spear has SHARP_TIP and can impale")
	TEST_ASSERT_EQUAL(spear.modify_attack_power(10, make_human(get_test_turf(2, 1))), 10, "spear damaged a normal crew member")
	var/mob/living/carbon/human/cultist = make_cultist(get_test_turf(3, 1))
	TEST_ASSERT_EQUAL(spear.modify_attack_power(10, cultist), 10 + CLOCK_SPEAR_BONUS_CULTIST, "spear did not get its blood cultist bonus")

	var/mob/living/carbon/human/victim = make_human(get_test_turf(4, 1))
	spear.throw_impact(victim, 5, user)
	TEST_ASSERT(victim.stunned >= CLOCK_SPEAR_THROW_STUN, "thrown spear did not stun")
	TEST_ASSERT(!length(victim.pinned), "thrown spear impaled the target")
	TEST_ASSERT(spear.gcDestroyed, "thrown spear did not vanish")

/datum/unit_test/clockwork_w04/gateway/start()
	setup_faction()
	var/mob/living/carbon/human/origin = make_servant(get_test_turf(1, 1))
	var/obj/structure/clockwork/obelisk/obelisk = allocate(/obj/structure/clockwork/obelisk, get_test_turf(2, 1))
	var/datum/clockwork_scripture/spatial_gateway/S = get_clockwork_scripture(CLOCK_SCRIPTURE_SPATIAL_GATEWAY)
	TEST_ASSERT_EQUAL(S.get_channel_time(origin, list(origin)), CLOCK_GATEWAY_TIMES[1], "wrong gateway channel time for one living invoker")
	S = get_clockwork_scripture(CLOCK_SCRIPTURE_SPATIAL_GATEWAY)
	var/obj/structure/clockwork/w0_weight_structure/weight_structure = allocate(/obj/structure/clockwork/w0_weight_structure, get_test_turf(1, 2))
	TEST_ASSERT_EQUAL(S.get_channel_time(origin, list(origin)), CLOCK_GATEWAY_TIMES[2], "gateway channel time ignored machine invoker weight")
	TEST_ASSERT_EQUAL(S.total_invoker_weight, 2, "gateway channel time did not use the gathered invoker weight")
	qdel(weight_structure)

	var/list/pair = open_clockwork_gateway(origin, obelisk, 99)
	TEST_ASSERT(pair && length(pair) == 2, "gateway pair not created")
	var/obj/effect/clockwork_gateway/G1 = pair[1]
	var/obj/effect/clockwork_gateway/G2 = pair[2]
	TEST_ASSERT_EQUAL(G1.lifetime, CLOCK_GATEWAY_DURATION * length(CLOCK_GATEWAY_TIMES), "gateway invokers were not capped")
	TEST_ASSERT(G1.unsafe, "unsafe gateway was not flagged")
	TEST_ASSERT_EQUAL(G1.linked_gateway, G2, "gateways were not linked")

	var/mob/living/carbon/human/victim = make_human(get_test_turf(3, 1))
	TEST_ASSERT(G1.pass_through(victim), "unsafe gateway refused a non-servant")
	TEST_ASSERT(!victim.gcDestroyed, "unsafe gateway gibbed the victim")
	TEST_ASSERT(victim.stat != DEAD, "unsafe gateway killed the victim")
	TEST_ASSERT(victim.getBrainLoss() >= CLOCK_GATEWAY_TRAUMA, "unsafe gateway did not apply trauma")

	var/list/safe_pair = open_clockwork_gateway(origin, obelisk, 5)
	var/obj/effect/clockwork_gateway/S1 = safe_pair[1]
	TEST_ASSERT(!S1.unsafe, "five invokers should be safe")
	qdel(G1)
	qdel(S1)

/datum/unit_test/clockwork_w04/volt_void/start()
	setup_faction()
	var/mob/living/carbon/human/caster = make_servant(get_test_turf(1, 1))
	var/obj/item/weapon/cell/C = allocate(/obj/item/weapon/cell, get_test_turf(1, 1))
	C.maxcharge = 4000
	C.charge = 4000
	var/datum/clockwork_scripture/volt_void/S = get_clockwork_scripture(CLOCK_SCRIPTURE_VOLT_VOID)
	S.energy_absorbed = 0
	TEST_ASSERT(S.volt_void_tick(caster), "Volt Void drained nothing")
	TEST_ASSERT_EQUAL(C.charge, 4000 - CLOCK_VOLT_DRAIN_RATE, "Volt Void drained the wrong amount")
	TEST_ASSERT(caster.getFireLoss() > 0, "Volt Void did not burn the caster")
	var/before_components = faction.get_components(CLOCK_BELLIGERENT)
	S.energy_absorbed = CLOCK_VOLT_ENERGY_PER_COMPONENT - CLOCK_VOLT_DRAIN_RATE
	TEST_ASSERT(S.volt_void_tick(caster), "second Volt Void tick failed")
	TEST_ASSERT_EQUAL(faction.get_components(CLOCK_BELLIGERENT), before_components + 1, "Volt Void did not make a component")
	S.energy_absorbed = 0

/datum/unit_test/clockwork_w04/construct_cap/start()
	setup_faction()
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(1, 1))
	var/obj/item/clockwork_slab/slab = find_servant_slab(servant)
	faction.w04_construct_slots = 0
	for(var/id in list(CLOCK_SCRIPTURE_CLOCKWORK_BEHOLDER, CLOCK_SCRIPTURE_SCAVENGING_COGSPIDER))
		var/datum/clockwork_scripture/construct/S = get_clockwork_scripture(id)
		TEST_ASSERT_NOTNULL(S, "missing scripture [id]")
		TEST_ASSERT_NOTNULL(S.can_recite(servant, slab), "[id] ignored the construct cap")
	faction.w04_construct_slots = 1
	for(var/id in list(CLOCK_SCRIPTURE_CLOCKWORK_BEHOLDER, CLOCK_SCRIPTURE_SCAVENGING_COGSPIDER))
		var/datum/clockwork_scripture/construct/S = get_clockwork_scripture(id)
		TEST_ASSERT_NULL(S.can_recite(servant, slab), "[id] refused a free construct slot")

	var/mob/living/carbon/human/victim = make_human(get_test_turf(2, 1))
	var/datum/mind/victim_mind = victim.mind
	victim.stat = UNCONSCIOUS
	var/obj/item/device/mmi/posibrain/soul_vessel/vessel = allocate(/obj/item/device/mmi/posibrain/soul_vessel, get_test_turf(3, 1))
	TEST_ASSERT(vessel.extract(victim, servant), "vessel extraction failed")
	servant.put_in_hands(vessel)
	var/datum/clockwork_scripture/clockwork_beholder/B = get_clockwork_scripture(CLOCK_SCRIPTURE_CLOCKWORK_BEHOLDER)
	TEST_ASSERT_NULL(B.can_recite(servant, slab), "beholder refused a held soul vessel")
	TEST_ASSERT(!B.needs_ghost, "beholder still asked for a ghost with a held soul vessel")
	TEST_ASSERT(B.invoke(servant, slab, list(servant)), "beholder scripture failed with a vessel")
	var/mob/living/simple_animal/hostile/clockwork/beholder/created = null
	for(var/mob/living/simple_animal/hostile/clockwork/beholder/M in range(1, servant))
		created = M
		break
	TEST_ASSERT_NOTNULL(created, "beholder scripture did not create a beholder")
	TEST_ASSERT_EQUAL(created.mind, victim_mind, "beholder did not receive the vessel mind")
	TEST_ASSERT(victim_mind.clockwork_harvested && is_held_by_ratvar(victim_mind), "harvest lost when the vessel became a beholder")
	TEST_ASSERT(vessel.gcDestroyed, "used vessel was not consumed")
	TEST_ASSERT(created in faction.w04_registered_constructs, "beholder was not registered as a construct")

/datum/unit_test/clockwork_w04/visor/start()
	setup_faction()
	var/mob/living/carbon/human/servant = make_servant(get_test_turf(1, 1))
	var/obj/item/clothing/glasses/judicial_visor/V = allocate(/obj/item/clothing/glasses/judicial_visor, get_test_turf(1, 1))
	TEST_ASSERT(servant.equip_to_slot_if_possible(V, slot_glasses), "servant could not wear the visor")
	TEST_ASSERT_EQUAL(V.icon_state, "judicial_visor-on", "visor did not light up for a servant")
	var/turf/target_turf = get_test_turf(4, 4)
	var/mob/living/carbon/human/target = make_human(target_turf)
	var/obj/effect/clockwork/judicial_marker/marker = new /obj/effect/clockwork/judicial_marker(target_turf, servant)
	TEST_ASSERT(target.stunned >= CLOCK_VISOR_STUN, "judicial marker did not stun")
	marker.smite()
	TEST_ASSERT(target.getBruteLoss() >= CLOCK_VISOR_DAMAGE, "judicial blast did not damage")
	TEST_ASSERT(marker.gcDestroyed, "judicial marker did not clear up")
