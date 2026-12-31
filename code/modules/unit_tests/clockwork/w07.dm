/datum/faction/clockwork/w07_test_faction
	var/list/w07_constructs = list()
	var/w07_cv = 0
	var/w07_add_servant_calls = 0

/datum/faction/clockwork/w07_test_faction/station_cv()
	return w07_cv

/datum/faction/clockwork/w07_test_faction/register_construct(mob/M)
	if(!M || !M.is_clockwork_construct() || (M in w07_constructs))
		return
	w07_constructs += M

/datum/faction/clockwork/w07_test_faction/unregister_construct(mob/M)
	w07_constructs -= M

/datum/faction/clockwork/w07_test_faction/construct_slots_left()
	var/used = 0
	for(var/mob/M in w07_constructs)
		if(!QDELETED(M) && !M.isDead())
			used++
	var/total = clamp(round(station_cv() / CLOCK_CONSTRUCT_CV_PER_SLOT), CLOCK_CONSTRUCT_MIN, CLOCK_CONSTRUCT_MAX)
	return max(0, total - used)

/datum/faction/clockwork/w07_test_faction/add_servant(mob/living/M, source)
	w07_add_servant_calls++
	if(!istype(M) || !M.mind)
		return FALSE
	if(isclockworkservant(M))
		return TRUE
	var/datum/role/clockwork/servant/R = new(null, null, CLOCKWORK_SERVANT)
	if(!R.AssignToRole(M.mind, TRUE))
		R.Drop()
		return FALSE
	HandleRecruitedRole(R)
	return TRUE

/mob/living/carbon/brain/w07_consenting
	var/w07_consent_result = TRUE

/mob/living/carbon/brain/w07_consenting/clockwork_consent(title, message)
	return w07_consent_result

/datum/clockwork_scripture/w07_weight_probe
	invokers_required = 2
	invokers_max = 10

/datum/unit_test/clockwork_w07
	abstract_type = /datum/unit_test/clockwork_w07
	var/datum/faction/clockwork/w07_test_faction/faction = null

/datum/unit_test/clockwork_w07/proc/setup_faction()
	clockwork_revenants.Cut()
	clockwork_revenant_pacts.Cut()
	faction = allocate(/datum/faction/clockwork/w07_test_faction)
	if(ticker && ticker.mode)
		ticker.mode.factions += faction
	return faction

/datum/unit_test/clockwork_w07/Destroy()
	if(faction && ticker && ticker.mode)
		ticker.mode.factions -= faction
	faction = null
	clockwork_revenants.Cut()
	clockwork_revenant_pacts.Cut()
	return ..()

/datum/unit_test/clockwork_w07/proc/make_host(turf/T, name = "W07 Host")
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	H.mind = new /datum/mind(name)
	H.mind.current = H
	return H

/datum/unit_test/clockwork_w07/proc/make_occupant(mob/living/carbon/human/user, datum/mind/M, brain_type = /mob/living/carbon/brain, consent = null)
	var/turf/T = get_turf(user)
	var/mob/living/carbon/brain/B = allocate(brain_type, T)
	B.mind = M
	M.current = B
	if(!isnull(consent) && istype(B, /mob/living/carbon/brain/w07_consenting))
		var/mob/living/carbon/brain/w07_consenting/consenting = B
		consenting.w07_consent_result = consent
	var/obj/item/device/mmi/container = allocate(/obj/item/device/mmi, T)
	B.forceMove(container)
	container.brainmob = B
	user.put_in_hands(container)
	return container

/datum/unit_test/clockwork_w07/construct_stats/start()
	setup_faction()
	var/turf/anima_turf = get_test_turf(1, 1)
	var/mob/living/carbon/human/mindless_target = allocate(/mob/living/carbon/human, get_test_turf(2, 2))
	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/anima = allocate(/mob/living/simple_animal/hostile/clockwork/anima_fragment, anima_turf)
	TEST_ASSERT_EQUAL(anima.maxHealth, CLOCK_ANIMA_HEALTH, "Anima fragment max health.")
	TEST_ASSERT_EQUAL(anima.health, CLOCK_ANIMA_HEALTH, "Anima fragment health.")
	TEST_ASSERT_EQUAL(anima.melee_damage_lower, CLOCK_ANIMA_DAMAGE, "Anima fragment melee damage.")
	TEST_ASSERT_EQUAL(anima.melee_damage_upper, CLOCK_ANIMA_DAMAGE, "Anima fragment melee damage.")
	TEST_ASSERT_EQUAL(anima.speed, CLOCK_ANIMA_SPEED, "Anima fragment speed.")
	TEST_ASSERT_EQUAL(anima.invoker_weight(), CLOCK_MACHINE_INVOKER_WEIGHT, "Anima fragment invoker weight.")
	TEST_ASSERT_EQUAL(anima.icon_state, "anima_shell", "An empty anima fragment should be a shell.")
	TEST_ASSERT(has_icon(anima.icon, anima.icon_dead), "Anima fragment dead icon state must exist.")
	TEST_ASSERT(anima.is_clockwork_construct(), "Anima fragment should be a construct.")
	TEST_ASSERT(anima in faction.w07_constructs, "Anima fragment should register with the faction.")
	TEST_ASSERT_EQUAL(anima.wander, 0, "Clockwork constructs must not wander.")
	TEST_ASSERT_NULL(anima.FindTarget(), "A mindless anima fragment must not look for targets.")
	TEST_ASSERT(!anima.CanAttack(mindless_target), "A mindless anima fragment must not attack.")

	var/mob/living/simple_animal/hostile/clockwork/beholder/B = allocate(/mob/living/simple_animal/hostile/clockwork/beholder, get_test_turf(2, 1))
	TEST_ASSERT_EQUAL(B.maxHealth, CLOCK_BEHOLDER_HEALTH, "Beholder max health.")
	TEST_ASSERT_EQUAL(B.health, CLOCK_BEHOLDER_HEALTH, "Beholder health.")
	TEST_ASSERT(B.flying, "Beholder should fly.")
	TEST_ASSERT_EQUAL(B.icon_state, "clockwork_beholder", "Beholder icon state.")
	TEST_ASSERT(has_icon(B.icon, B.icon_dead), "Beholder dead icon state must exist.")
	TEST_ASSERT_EQUAL(B.vision_range, initial(B.vision_range) + CLOCK_BEHOLDER_VIEW_BONUS, "Beholder view bonus.")
	TEST_ASSERT_EQUAL(B.aggro_vision_range, initial(B.aggro_vision_range) + CLOCK_BEHOLDER_VIEW_BONUS, "Beholder aggro view bonus.")
	TEST_ASSERT_EQUAL(B.idle_vision_range, initial(B.idle_vision_range) + CLOCK_BEHOLDER_VIEW_BONUS, "Beholder idle view bonus.")
	TEST_ASSERT_EQUAL(B.shots_left, CLOCK_BEHOLDER_SHOTS, "Beholder should start with its full beam charge.")
	var/obj/item/projectile/beam/probe = B.create_projectile(B)
	TEST_ASSERT_NOTNULL(probe, "Beholder should create a beam projectile.")
	TEST_ASSERT_EQUAL(probe.damage, CLOCK_BEHOLDER_DAMAGE, "Beholder beam damage.")
	qdel(probe)
	TEST_ASSERT(B in faction.w07_constructs, "Beholder should register with the faction.")
	TEST_ASSERT_NULL(B.FindTarget(), "A mindless beholder must not look for targets.")
	TEST_ASSERT(!B.CanAttack(mindless_target), "A mindless beholder must not attack.")

	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R = allocate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant, get_test_turf(3, 1))
	TEST_ASSERT_EQUAL(R.maxHealth, CLOCK_REVENANT_HEALTH, "Revenant max health.")
	TEST_ASSERT_EQUAL(R.speed, CLOCK_REVENANT_SPEED, "Revenant speed.")
	TEST_ASSERT_EQUAL(R.get_unarmed_damage(), CLOCK_REVENANT_DAMAGE, "Revenant melee damage.")
	TEST_ASSERT_EQUAL(R.invoker_weight(), 0, "A hidden revenant must not add invoker weight.")
	TEST_ASSERT(R.is_withdrawn(), "A fresh revenant should be withdrawn.")
	TEST_ASSERT(has_icon(R.icon, R.icon_dead), "Revenant dead icon state must exist.")
	TEST_ASSERT(!R.is_clockwork_construct(), "Revenant should not be a construct.")
	TEST_ASSERT(!(R in faction.w07_constructs), "Revenant should not take a construct slot.")
	TEST_ASSERT_NULL(R.FindTarget(), "A hidden revenant must not look for targets.")
	TEST_ASSERT(!R.CanAttack(mindless_target), "A hidden revenant must not attack.")
	TEST_ASSERT(!R.Move(get_test_turf(4, 1)), "A hidden revenant must not move.")

	var/mob/living/silicon/robot/mommi/cogspider/ratvar/C = allocate(/mob/living/silicon/robot/mommi/cogspider/ratvar, get_test_turf(4, 1))
	TEST_ASSERT_EQUAL(C.maxHealth, CLOCK_COGSPIDER_HEALTH, "Cogspider max health.")
	TEST_ASSERT_EQUAL(C.health, CLOCK_COGSPIDER_HEALTH, "Cogspider health.")
	TEST_ASSERT(C.is_clockwork_construct(), "Cult cogspider should be a construct.")
	TEST_ASSERT(C.is_ratvar_held(), "Cult cogspider should be held by Ratvar.")
	TEST_ASSERT(C in faction.w07_constructs, "Cult cogspider should register with the faction.")
	TEST_ASSERT(istype(C.laws, /datum/ai_laws/ratvar), "Cult cogspider should follow Ratvarian laws.")
	var/obj/item/weapon/robot_module/mommi/ratvar/M = C.module
	TEST_ASSERT(istype(M), "Cult cogspider should have the Ratvarian module.")
	TEST_ASSERT_NOTNULL(M.fabricator, "Ratvarian module should hold a Replica Fabricator.")
	TEST_ASSERT_EQUAL(M.fabricator.metal_capacity, CLOCK_COGSPIDER_METAL_CAP, "Fabricator capacity should match the design define.")
	TEST_ASSERT(M.fabricator in M.modules, "The fabricator should be in the module list.")
	TEST_ASSERT(RATVAR_MOMMI in C.getModules(), "A cult cogspider may choose the Ratvarian module.")
	C.mind = new /datum/mind("W07 Cogspider")
	C.mind.current = C
	TEST_ASSERT(C.ensure_servant(), "Cult cogspider should become a servant by construction.")
	TEST_ASSERT(isclockworkservant(C), "Cult cogspider should be a servant by construction.")
	TEST_ASSERT_EQUAL(faction.w07_add_servant_calls, 1, "Cogspider should call add_servant once.")
	TEST_ASSERT(C.ensure_servant(), "An already-servant cogspider should remain a servant.")
	TEST_ASSERT_EQUAL(faction.w07_add_servant_calls, 1, "Cogspider must not call add_servant every tick.")
	TEST_ASSERT(!C.emag_act(null), "An emag must be refused by the cult cogspider.")
	TEST_ASSERT(!C.emagged, "The cult cogspider must not become emagged.")
	TEST_ASSERT(istype(C.laws, /datum/ai_laws/ratvar), "The emag must not replace the Ratvarian laws.")

	var/mob/living/silicon/robot/mommi/cogspider/gravekeeper = allocate(/mob/living/silicon/robot/mommi/cogspider, get_test_turf(5, 1))
	TEST_ASSERT(!isclockworkservant(gravekeeper), "A GraveKEEPER cogspider must not be a servant.")
	TEST_ASSERT(!(gravekeeper in faction.w07_constructs), "A GraveKEEPER cogspider must not take a construct slot.")
	TEST_ASSERT(!(RATVAR_MOMMI in gravekeeper.getModules()), "A non-servant MoMMI must not choose the Ratvarian module.")
	qdel(mindless_target)

/datum/unit_test/clockwork_w07/construct_death_and_cap/start()
	setup_faction()
	TEST_ASSERT_EQUAL(faction.construct_slots_left(), CLOCK_CONSTRUCT_MIN, "A fresh faction should have the minimum construct slots.")
	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/anima = allocate(/mob/living/simple_animal/hostile/clockwork/anima_fragment, get_test_turf(1, 1))
	TEST_ASSERT_EQUAL(faction.construct_slots_left(), CLOCK_CONSTRUCT_MIN - 1, "Registering a construct should consume a slot.")
	TEST_ASSERT(anima.construct_registered, "A spawned construct should be flagged registered.")

	var/obj/machinery/mommi_spawner/clockwork/foundry = allocate(/obj/machinery/mommi_spawner/clockwork, get_test_turf(2, 1))
	TEST_ASSERT_EQUAL(foundry.mommi_type, /mob/living/silicon/robot/mommi/cogspider/ratvar, "The foundry should build the cult cogspider.")
	TEST_ASSERT_EQUAL(foundry.icon_state, "cogspider_foundry", "The foundry should use the cogspider foundry icon state.")
	foundry.metal = foundry.metalPerMoMMI
	foundry.update_icon()
	TEST_ASSERT_EQUAL(foundry.icon_state, "cogspider_foundry", "A charged idle foundry should use the foundry icon.")
	foundry.metal = 0
	foundry.update_icon()
	TEST_ASSERT_EQUAL(foundry.icon_state, "mommispawner-recharging", "A recharging foundry should show the recharging icon.")
	foundry.stat |= NOPOWER
	foundry.update_icon()
	TEST_ASSERT_EQUAL(foundry.icon_state, "mommispawner-nopower", "An unpowered foundry should show the no-power icon.")
	foundry.stat &= ~NOPOWER
	foundry.metal = foundry.metalPerMoMMI
	foundry.update_icon()
	TEST_ASSERT_EQUAL(foundry.icon_state, "cogspider_foundry", "A restored powered foundry should return to the foundry icon.")

	var/mob/living/carbon/human/visitor = make_host(get_test_turf(3, 1), "W07 Visitor")
	TEST_ASSERT(!foundry.is_valid_user(visitor), "The foundry must refuse when the construct cap is full.")

	anima.adjustBruteLoss(anima.health)
	TEST_ASSERT(!(anima in faction.w07_constructs), "Death should unregister the construct.")
	TEST_ASSERT(!anima.construct_registered, "Death should clear the registered flag.")
	TEST_ASSERT_EQUAL(faction.construct_slots_left(), CLOCK_CONSTRUCT_MIN, "Death should free the construct slot.")
	TEST_ASSERT(foundry.is_valid_user(visitor), "The foundry should accept a spawn once a slot is free.")

	anima.stat = CONSCIOUS
	anima.health = anima.maxHealth
	anima.Life()
	TEST_ASSERT(anima in faction.w07_constructs, "Reviving a construct should re-register it.")
	TEST_ASSERT_EQUAL(faction.construct_slots_left(), CLOCK_CONSTRUCT_MIN - 1, "Reviving should consume a slot again.")
	qdel(anima)
	TEST_ASSERT(!(anima in faction.w07_constructs), "Destroy should unregister a construct.")
	TEST_ASSERT_EQUAL(faction.construct_slots_left(), CLOCK_CONSTRUCT_MIN, "Destroy should free the construct slot again.")

	faction.w07_cv = CLOCK_CONSTRUCT_CV_PER_SLOT * CLOCK_CONSTRUCT_MAX * 2
	TEST_ASSERT_EQUAL(faction.construct_slots_left(), CLOCK_CONSTRUCT_MAX, "Construct slots should cap at the maximum.")

	var/mob/living/simple_animal/hostile/clockwork/beholder/B = allocate(/mob/living/simple_animal/hostile/clockwork/beholder, get_test_turf(4, 1))
	TEST_ASSERT(B in faction.w07_constructs, "Spawned beholder should register.")
	qdel(B)
	TEST_ASSERT(!(B in faction.w07_constructs), "Destroy should unregister the beholder.")

	ticker.mode.factions -= faction
	foundry.metal = foundry.metalPerMoMMI
	TEST_ASSERT(!foundry.is_valid_user(visitor), "The foundry must refuse when no Clockwork faction exists.")
	var/mob/dead/observer/ghost = allocate(/mob/dead/observer, get_test_turf(5, 1))
	foundry.attack_ghost(ghost)
	TEST_ASSERT_NULL(foundry.recruiter, "The foundry must not recruit without a faction.")
	ticker.mode.factions += faction

	var/mob/living/silicon/robot/mommi/cogspider/gravekeeper = allocate(/mob/living/silicon/robot/mommi/cogspider, get_test_turf(5, 2))
	gravekeeper.mind = new /datum/mind("W07 Foundry Gravekeeper")
	gravekeeper.mind.current = gravekeeper
	foundry.PostMoMMIMaking(gravekeeper)
	TEST_ASSERT_NOTNULL(gravekeeper.mind.GetRole(CLOCKWORK_GRAVEKEEPER), "The foundry must assign the GraveKEEPER role to a gravekeeper.")

	var/mob/living/silicon/robot/mommi/cogspider/ratvar/C = allocate(/mob/living/silicon/robot/mommi/cogspider/ratvar, get_test_turf(6, 1))
	C.mind = new /datum/mind("W07 Foundry Cogspider")
	C.mind.current = C
	foundry.PostMoMMIMaking(C)
	TEST_ASSERT(isclockworkservant(C), "The foundry must make the cult cogspider a servant.")

	var/datum/recruiter/rec = foundry.make_recruiter()
	TEST_ASSERT_EQUAL(rec.role, CLOCKWORK_SERVANT, "The foundry recruiter should be for the clockwork servant role.")
	TEST_ASSERT(rec.jobban_roles.Find(CLOCKWORK_SERVANT), "The foundry recruiter should check the clockwork servant jobban.")
	TEST_ASSERT_NOTNULL(rec.player_volunteering, "The foundry recruiter needs a volunteering callback.")
	TEST_ASSERT_NOTNULL(rec.player_not_volunteering, "The foundry recruiter needs a not-volunteering callback.")
	TEST_ASSERT_NOTNULL(rec.recruited, "The foundry recruiter needs a recruited callback.")
	foundry.recruiter = rec
	qdel(foundry)
	TEST_ASSERT(QDELETED(rec), "Destroying the foundry must delete its recruiter.")

/datum/unit_test/clockwork_w07/anima_harvest_and_weight/start()
	setup_faction()
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/servant = make_host(centre, "W07 Servant")
	faction.add_servant(servant, "unit test")
	TEST_ASSERT(isclockworkservant(servant), "The test servant should hold the servant role.")
	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/anima = allocate(/mob/living/simple_animal/hostile/clockwork/anima_fragment, get_step(centre, EAST))
	var/datum/clockwork_scripture/w07_weight_probe/probe = allocate(/datum/clockwork_scripture/w07_weight_probe)
	TEST_ASSERT_EQUAL(probe.gather_invokers(servant)[2], 1 + CLOCK_MACHINE_INVOKER_WEIGHT, "Anima fragment should add invoker weight.")
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/revenant_probe = allocate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant, get_step(centre, NORTH))
	TEST_ASSERT_EQUAL(probe.gather_invokers(servant)[2], 1 + CLOCK_MACHINE_INVOKER_WEIGHT, "A hidden revenant must not add invoker weight.")
	qdel(revenant_probe)

	var/ticks = SSmob.wait / (1 SECONDS)
	anima.health = CLOCK_ANIMA_HEALTH - 10
	anima.Life()
	TEST_ASSERT_EQUAL(anima.health, CLOCK_ANIMA_HEALTH - 10 + CLOCK_ANIMA_REGEN * ticks, "Anima fragment should regenerate.")
	anima.on_ratvar_awakens()
	anima.health = CLOCK_ANIMA_HEALTH / 2
	anima.Life()
	TEST_ASSERT_EQUAL(anima.health, CLOCK_ANIMA_HEALTH / 2 + CLOCK_ANIMA_REGEN * CLOCK_ANIMA_AWAKE_REGEN_MULT * ticks, "Awakened anima fragment regen.")
	TEST_ASSERT_EQUAL(anima.melee_damage_lower, CLOCK_ANIMA_DAMAGE * CLOCK_ANIMA_AWAKE_DAMAGE_MULT, "Awakened anima fragment damage.")

	var/mob/living/carbon/human/user = make_host(get_test_turf(1, 1), "W07 User")
	var/datum/mind/harvested = new /datum/mind("W07 Harvested")
	harvested.clockwork_harvested = TRUE
	var/obj/item/device/mmi/container = make_occupant(user, harvested, /mob/living/carbon/brain/w07_consenting, TRUE)
	TEST_ASSERT(user.is_holding_item(container), "The test user should hold the MMI.")
	anima.attackby(container, user)
	TEST_ASSERT_EQUAL(anima.mind, harvested, "Anima fragment should fuse the inserted mind.")
	TEST_ASSERT(is_held_by_ratvar(harvested), "A harvested mind fused into an anima fragment should still count.")
	TEST_ASSERT(container.gcDestroyed, "The inserted MMI should be consumed.")
	TEST_ASSERT(!user.is_holding_item(container), "The consumed MMI should leave the user's hand.")
	TEST_ASSERT_EQUAL(anima.icon_state, anima.icon_living, "An occupied anima fragment should use its living icon.")

	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/anima_decline = allocate(/mob/living/simple_animal/hostile/clockwork/anima_fragment, get_test_turf(2, 1))
	var/mob/living/carbon/human/user_decline = make_host(get_test_turf(2, 2), "W07 Declining User")
	var/datum/mind/declining = new /datum/mind("W07 Declining")
	declining.clockwork_harvested = TRUE
	var/obj/item/device/mmi/decline_mmi = make_occupant(user_decline, declining, /mob/living/carbon/brain/w07_consenting, FALSE)
	TEST_ASSERT_EQUAL(anima_decline.attackby(decline_mmi, user_decline), TRUE, "A declined MMI should be handled without insertion.")
	TEST_ASSERT_NULL(anima_decline.mind, "A declined anima fragment should stay empty.")
	TEST_ASSERT(!decline_mmi.gcDestroyed, "A declined MMI should not be consumed.")
	TEST_ASSERT(user_decline.is_holding_item(decline_mmi), "A declined MMI should stay in the user's hand.")
	TEST_ASSERT_EQUAL(anima_decline.icon_state, "anima_shell", "A declined anima fragment should stay a shell.")

	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/anima_noclient = allocate(/mob/living/simple_animal/hostile/clockwork/anima_fragment, get_test_turf(3, 1))
	var/mob/living/carbon/human/user_noclient = make_host(get_test_turf(3, 2), "W07 No Client User")
	var/datum/mind/noclient_mind = new /datum/mind("W07 No Client")
	noclient_mind.clockwork_harvested = TRUE
	var/obj/item/device/mmi/noclient_mmi = make_occupant(user_noclient, noclient_mind)
	TEST_ASSERT_EQUAL(anima_noclient.attackby(noclient_mmi, user_noclient), TRUE, "A clientless occupant must not be inserted without consent.")
	TEST_ASSERT_NULL(anima_noclient.mind, "A clientless occupant must leave the shell empty.")
	TEST_ASSERT(!noclient_mmi.gcDestroyed, "A clientless occupant's MMI must not be consumed.")

	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/anima_refuse = allocate(/mob/living/simple_animal/hostile/clockwork/anima_fragment, get_test_turf(4, 1))
	var/mob/living/carbon/human/user_refuse = make_host(get_test_turf(4, 2), "W07 Refusing User")
	var/datum/mind/refused_mind = new /datum/mind("W07 Refused")
	var/obj/item/device/mmi/refuse_mmi = make_occupant(user_refuse, refused_mind, /mob/living/carbon/brain/w07_consenting, TRUE)
	TEST_ASSERT_EQUAL(anima_refuse.attackby(refuse_mmi, user_refuse), TRUE, "A non-servant mind should be refused by the anima fragment.")
	TEST_ASSERT_NULL(anima_refuse.mind, "A non-servant mind must not enter the anima fragment.")
	TEST_ASSERT(!refuse_mmi.gcDestroyed, "A refused MMI must not be consumed.")
	TEST_ASSERT(user_refuse.is_holding_item(refuse_mmi), "A refused MMI should stay in the user's hand.")

	anima.adjustBruteLoss(anima.health)
	TEST_ASSERT_EQUAL(anima.stat, DEAD, "Anima fragment should die at zero health.")
	TEST_ASSERT(!(anima in faction.w07_constructs), "Dead anima fragment should unregister.")
	TEST_ASSERT(!locate(/obj/item/organ/internal/brain, get_turf(anima)), "The hollow shell must not drop a brain.")

/datum/unit_test/clockwork_w07/revenant_binding/start()
	setup_faction()
	var/mob/living/carbon/human/host = make_host(get_test_turf(1, 1), "W07 Host")
	var/mob/living/carbon/human/target = make_host(get_test_turf(2, 2), "W07 Target")
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R = allocate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant, get_test_turf(2, 1))
	TEST_ASSERT(R.bind_host(host), "A revenant should bind to a living host.")
	TEST_ASSERT_EQUAL(R.host_mind, host.mind, "The revenant should remember its host mind.")
	TEST_ASSERT_EQUAL(R.get_host(), host, "The revenant should resolve its host body through the mind.")
	TEST_ASSERT_EQUAL(R.loc, host, "A hidden revenant should sit inside its host.")
	TEST_ASSERT(host.verbs.Find(/mob/living/proc/call_revenant), "The host should gain the call revenant verb.")
	TEST_ASSERT(!R.manifested, "A bound revenant should start inside its host.")
	TEST_ASSERT_EQUAL(R.invisibility, INVISIBILITY_MAXIMUM, "An inactive revenant should be hidden.")
	TEST_ASSERT(R.is_withdrawn(), "A bound hidden revenant should be withdrawn.")
	TEST_ASSERT_EQUAL(R.invoker_weight(), 0, "A hidden revenant must not add invoker weight.")
	TEST_ASSERT_NULL(R.FindTarget(), "A hidden revenant must not look for targets.")
	TEST_ASSERT(!R.CanAttack(target), "A hidden revenant must not attack.")
	TEST_ASSERT(!R.Move(get_test_turf(4, 1)), "A hidden revenant must not move.")
	var/health_before = R.health
	TEST_ASSERT_EQUAL(R.apply_damage(CLOCK_REVENANT_DAMAGE, BRUTE), 0, "A hidden revenant must ignore damage.")
	R.ex_act(2)
	TEST_ASSERT_EQUAL(R.health, health_before, "A hidden revenant must ignore explosions.")
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_count(), 1, "The bound revenant should count as one pact.")
	TEST_ASSERT_EQUAL(clockwork_revenant_recent_pact_count(), 1, "A fresh pact should be recent.")
	TEST_ASSERT_EQUAL(clockwork_revenant_recital_penalty(), CLOCK_REVENANT_RECENT_PENALTY, "A recent pact should add a recital penalty.")
	qdel(target)

	faction.w07_cv = 0
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_limit(), CLOCK_REVENANT_PACT_MIN, "Pact limit floor.")
	faction.w07_cv = CLOCK_REVENANT_PACT_CV * 2
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_limit(), 2, "Pact limit should follow station CV.")
	var/mob/living/carbon/human/host2 = make_host(get_test_turf(5, 1), "W07 Host2")
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R2 = allocate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant, get_test_turf(5, 2))
	TEST_ASSERT(!R2.bind_host(host), "A second revenant must not bind to a host that already has a pact.")
	TEST_ASSERT_NULL(R2.host_mind, "A refused second pact must leave the revenant unbound.")
	faction.w07_cv = 0
	TEST_ASSERT(!R2.bind_host(host2), "The pact limit should refuse a second revenant.")
	TEST_ASSERT_NULL(R2.host_mind, "A refused revenant must not bind.")
	faction.w07_cv = CLOCK_REVENANT_PACT_CV * 2
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_limit(), 2, "Pact limit should follow station CV.")
	clockwork_revenant_pacts += world.time - CLOCK_REVENANT_RECENT_PACT_WINDOW - 1
	TEST_ASSERT_EQUAL(clockwork_revenant_recent_pact_count(), 1, "Old pacts should age out of the recency window.")
	TEST_ASSERT_EQUAL(clockwork_revenant_recital_penalty(), CLOCK_REVENANT_RECENT_PENALTY, "Only recent pacts should add a recital penalty.")
	TEST_ASSERT(R2.bind_host(host2), "The second revenant should bind once the limit allows it.")
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_count(), 2, "Two bound revenants should count as two pacts.")
	qdel(R2)
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_count(), 1, "Destroying a revenant should release its pact.")
	TEST_ASSERT(!host2.verbs.Find(/mob/living/proc/call_revenant), "Destroying a revenant should remove the host verb.")
	faction.w07_cv = CLOCK_REVENANT_PACT_CV * 10
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_limit(), CLOCK_REVENANT_PACT_MAX, "Pact limit ceiling.")
	qdel(host2)

	R.forceMove(get_test_turf(1, 2))
	R.health = R.maxHealth / 2
	TEST_ASSERT(R.manifest(), "A partially drained revenant should manifest.")
	TEST_ASSERT(R.manifested, "Manifesting should mark the revenant manifested.")
	TEST_ASSERT_EQUAL(R.invisibility, 0, "A manifested revenant should be visible.")
	TEST_ASSERT_EQUAL(R.invoker_weight(), CLOCK_MACHINE_INVOKER_WEIGHT, "A manifested revenant should add invoker weight.")
	var/ticks = SSmob.wait / (1 SECONDS)
	R.forceMove(get_step(host, EAST))
	R.health = R.maxHealth
	R.Life()
	TEST_ASSERT_EQUAL(R.health, R.maxHealth - CLOCK_REVENANT_MANIFEST_DRAIN * ticks, "A manifested revenant should drain within the leash.")
	R.forceMove(get_test_turf(7, 1))
	TEST_ASSERT(R.is_out_of_bounds(), "A revenant beyond its leash should be out of bounds.")
	R.health = R.maxHealth
	R.Life()
	TEST_ASSERT_EQUAL(R.health, R.maxHealth - CLOCK_REVENANT_OOB_DRAIN * ticks, "An out-of-bounds revenant should drain faster.")
	R.health = R.maxHealth

	TEST_ASSERT(R.recall(), "A manifested revenant should return to its host.")
	TEST_ASSERT(!R.manifested, "Recall should mark the revenant inactive.")
	TEST_ASSERT(!R.manifest(), "Recall cooldown should prevent an immediate re-manifest.")
	R.recall_until = 0
	var/auto_manifest = ROUND_UP(host.maxHealth * CLOCK_REVENANT_AUTO_MANIFEST_HEALTH_PCT / 100)
	host.health = auto_manifest - 1
	R.health = R.maxHealth
	R.Life()
	TEST_ASSERT(R.manifested, "The revenant should auto-manifest when its host is endangered.")
	TEST_ASSERT(R.recall(), "Recall for the non-endangered auto-manifest check.")
	R.recall_until = 0
	host.health = auto_manifest
	R.health = R.maxHealth
	R.Life()
	TEST_ASSERT(!R.manifested, "The revenant should not auto-manifest at the auto-manifest threshold.")

	R.recall_until = 0
	host.health = 100
	R.health = R.maxHealth
	TEST_ASSERT(R.manifest(), "Re-manifest before the zero-health check.")
	R.adjustBruteLoss(R.maxHealth)
	TEST_ASSERT(!R.manifested, "A revenant at zero health should return to its host.")
	TEST_ASSERT(R.stat != DEAD, "A bound revenant should not die when its health runs out.")
	TEST_ASSERT(!R.manifest(), "A revenant at zero health cannot manifest until it recovers.")
	R.health = R.maxHealth
	R.recall_until = 0
	TEST_ASSERT(R.manifest(), "A recovered revenant should be able to manifest again.")

	TEST_ASSERT(R.recall(), "Recall before the Bash and Counter checks.")
	R.recall_until = 0
	R.health = R.maxHealth
	TEST_ASSERT(R.manifest(), "Manifest before the Bash and Counter checks.")
	var/mob/living/carbon/human/combat_target = make_host(get_test_turf(3, 1), "W07 Combat Target")
	R.bash_chance_pct = 100
	R.after_unarmed_attack(combat_target, CLOCK_REVENANT_DAMAGE, BRUTE, null, 0)
	TEST_ASSERT(combat_target.stunned >= CLOCK_REVENANT_BASH_STUN, "Bash should stun the target.")
	TEST_ASSERT_EQUAL(R.bash_chance_pct, CLOCK_REVENANT_PROC_BASE_PCT, "Bash chance should reset after a proc.")
	R.defensive_stance = TRUE
	R.counter_chance_pct = 100
	var/before_counter = R.health
	TEST_ASSERT_EQUAL(R.apply_damage(CLOCK_REVENANT_DAMAGE, BRUTE), 0, "Counter should block an attack.")
	TEST_ASSERT_EQUAL(R.health, before_counter, "Counter should prevent damage.")
	TEST_ASSERT(R.counter_pending, "Counter should mark a pending riposte.")
	R.counter_pending = FALSE

	TEST_ASSERT_EQUAL(R.manifest(), FALSE, "A manifested revenant cannot manifest twice.")
	R.recall()
	qdel(R)
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_count(), 0, "Destroying a revenant should release its pact.")
	TEST_ASSERT(!host.verbs.Find(/mob/living/proc/call_revenant), "Destroying a revenant should clear the host verb.")

/datum/unit_test/clockwork_w07/revenant_host_events/start()
	setup_faction()
	var/mob/living/carbon/human/death_host = make_host(get_test_turf(1, 1), "W07 Death Host")
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R_death = allocate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant, get_test_turf(2, 1))
	TEST_ASSERT(R_death.bind_host(death_host), "The death test revenant should bind.")
	TEST_ASSERT(R_death.manifest(), "The death test revenant should manifest.")
	death_host.health = death_host.maxHealth
	death_host.death(FALSE)
	TEST_ASSERT(!R_death.manifested, "Host death should recall the revenant.")
	TEST_ASSERT_EQUAL(R_death.host_mind, death_host.mind, "Host death should keep the pact.")
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_count(), 1, "Host death should not release the pact.")
	qdel(R_death)

	var/mob/living/carbon/human/destroy_host = make_host(get_test_turf(3, 1), "W07 Destroy Host")
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R_destroy = allocate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant, get_test_turf(4, 1))
	TEST_ASSERT(R_destroy.bind_host(destroy_host), "The destroy test revenant should bind.")
	qdel(destroy_host)
	TEST_ASSERT(QDELETED(R_destroy), "Destroying the host should end the pact and delete the revenant.")
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_count(), 0, "Destroying the host should release the pact.")

	var/mob/living/carbon/human/old_host = make_host(get_test_turf(5, 1), "W07 Old Host")
	var/mob/living/carbon/human/new_host = allocate(/mob/living/carbon/human, get_test_turf(6, 1))
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R_transfer = allocate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant, get_test_turf(5, 2))
	TEST_ASSERT(R_transfer.bind_host(old_host), "The transfer test revenant should bind.")
	old_host.mind.transfer_to(new_host)
	TEST_ASSERT_EQUAL(R_transfer.get_host(), new_host, "The revenant should follow its host mind to the new body.")
	TEST_ASSERT_EQUAL(R_transfer.loc, new_host, "A hidden revenant should move inside the new host body.")
	TEST_ASSERT(new_host.verbs.Find(/mob/living/proc/call_revenant), "The new host body should gain the call revenant verb.")
	TEST_ASSERT(!old_host.verbs.Find(/mob/living/proc/call_revenant), "The old host body should lose the call revenant verb.")
	qdel(old_host)
	TEST_ASSERT_EQUAL(R_transfer.host_mind, new_host.mind, "Destroying the old body should keep the pact on the new body.")
	TEST_ASSERT_EQUAL(R_transfer.get_host(), new_host, "Destroying the old body should not lose the host mind.")
	qdel(R_transfer)
	TEST_ASSERT(!new_host.verbs.Find(/mob/living/proc/call_revenant), "Destroying the revenant should clear the new host verb.")

/datum/unit_test/clockwork_w07/mmi_consent_and_foundry/start()
	setup_faction()
	var/mob/living/carbon/human/user = make_host(get_test_turf(1, 1), "W07 MMI User")
	var/obj/machinery/mommi_spawner/clockwork/foundry = allocate(/obj/machinery/mommi_spawner/clockwork, get_test_turf(2, 1))
	foundry.metal = foundry.metalPerMoMMI

	var/datum/mind/nonservant_mind = new /datum/mind("W07 Non Servant")
	var/obj/item/device/mmi/nonservant_mmi = make_occupant(user, nonservant_mind, /mob/living/carbon/brain/w07_consenting, TRUE)
	TEST_ASSERT_EQUAL(foundry.attackby(nonservant_mmi, user), TRUE, "The foundry must refuse a non-servant MMI.")
	TEST_ASSERT(!nonservant_mmi.gcDestroyed, "The refused foundry MMI must not be consumed.")
	TEST_ASSERT(user.is_holding_item(nonservant_mmi), "The refused foundry MMI should stay in the user's hand.")
	TEST_ASSERT_EQUAL(nonservant_mind.current, nonservant_mmi.brainmob, "The refused foundry occupant must stay in the MMI.")
	TEST_ASSERT(!foundry.building, "The foundry must not start building after refusing a MMI.")
	user.drop_item(nonservant_mmi)

	var/datum/mind/declining_mind = new /datum/mind("W07 Foundry Declining")
	declining_mind.clockwork_harvested = TRUE
	var/obj/item/device/mmi/declining_mmi = make_occupant(user, declining_mind, /mob/living/carbon/brain/w07_consenting, FALSE)
	TEST_ASSERT_EQUAL(foundry.attackby(declining_mmi, user), TRUE, "A declined foundry MMI should be handled without a build.")
	TEST_ASSERT(!declining_mmi.gcDestroyed, "A declined foundry MMI must not be consumed.")
	TEST_ASSERT(user.is_holding_item(declining_mmi), "A declined foundry MMI should stay in the user's hand.")
	TEST_ASSERT_EQUAL(declining_mind.current, declining_mmi.brainmob, "A declined foundry occupant must stay in the MMI.")
	TEST_ASSERT(!foundry.building, "The foundry must not start building after declining a MMI.")

/datum/unit_test/clockwork_w07/cogspider_foundry_and_carapace/start()
	setup_faction()
	faction.w07_cv = CLOCK_CONSTRUCT_CV_PER_SLOT
	var/mob/living/silicon/robot/mommi/cogspider/ratvar/C = allocate(/mob/living/silicon/robot/mommi/cogspider/ratvar, get_test_turf(1, 1))
	var/obj/item/weapon/robot_module/mommi/ratvar/M = C.module
	TEST_ASSERT(istype(M), "Cogspider should use the Ratvarian module.")
	var/obj/item/device/rcd/clockwork/F = M.fabricator
	TEST_ASSERT_NOTNULL(F, "The module should hold a fabricator.")
	F.metal_capacity = CLOCK_COGSPIDER_METAL_CAP
	var/mob/living/carbon/human/attacker = make_host(get_test_turf(2, 1), "W07 Attacker")
	var/obj/item/weapon/blunt = allocate(/obj/item, get_test_turf(2, 2))

	F.metal = 0
	var/before = C.getBruteLoss()
	C.take_overall_damage(10, 0)
	TEST_ASSERT_EQUAL(C.getBruteLoss() - before, 10, "No stored metal should mean no carapace reduction.")
	before = C.getBruteLoss()
	C.take_organ_damage(10, 0)
	TEST_ASSERT_EQUAL(C.getBruteLoss() - before, 10, "No stored metal should mean no carapace organ reduction.")
	C.adjustBruteLoss(-C.getBruteLoss())
	C.updatehealth()

	F.metal = CLOCK_COGSPIDER_METAL_CAP
	before = C.getBruteLoss()
	C.take_overall_damage(10, 0)
	var/taken_overall = C.getBruteLoss() - before
	TEST_ASSERT(taken_overall < 10 && taken_overall > 0, "Fullmetal carapace should reduce overall damage with stored metal.")
	TEST_ASSERT_EQUAL(F.metal, CLOCK_COGSPIDER_METAL_CAP, "Carapace must not consume stored metal.")
	C.adjustBruteLoss(-C.getBruteLoss())
	C.updatehealth()
	before = C.getBruteLoss()
	C.take_organ_damage(10, 0)
	var/taken_organ = C.getBruteLoss() - before
	TEST_ASSERT(taken_organ < 10 && taken_organ > 0, "Fullmetal carapace should reduce organ damage with stored metal.")
	TEST_ASSERT_EQUAL(F.metal, CLOCK_COGSPIDER_METAL_CAP, "Organ carapace must not consume stored metal.")
	C.adjustBruteLoss(-C.getBruteLoss())
	C.updatehealth()
	before = C.getBruteLoss()
	TEST_ASSERT(C.attacked_by(blunt, attacker, null, null, FALSE, null, 10), "A melee attack should reach the cogspider.")
	var/taken_melee = C.getBruteLoss() - before
	TEST_ASSERT(taken_melee < 10 && taken_melee > 0, "Melee carapace should reduce an item hit through take_organ_damage.")
	TEST_ASSERT_EQUAL(F.metal, CLOCK_COGSPIDER_METAL_CAP, "Melee carapace must not consume stored metal.")
	C.adjustBruteLoss(-C.getBruteLoss())
	C.updatehealth()

	var/obj/item/held_probe = allocate(/obj/item, get_test_turf(1, 2))
	var/base_modifier = C.movement_speed_modifier
	TEST_ASSERT(C.toggle_haste(), "The cogspider should toggle haste.")
	TEST_ASSERT(C.hasted, "Haste should be active.")
	TEST_ASSERT_EQUAL(C.movement_speed_modifier, base_modifier * CLOCK_COGSPIDER_HASTE_SPEED, "Haste should multiply movement speed.")
	TEST_ASSERT(!C.put_in_hands(held_probe), "A hasted cogspider must not hold items.")
	TEST_ASSERT_EQUAL(held_probe.loc, get_test_turf(1, 2), "A refused item should stay on the turf.")
	C.Topic(null, list("act" = "\ref[M.fabricator]"))
	TEST_ASSERT_NULL(C.tool_state, "A hasted cogspider must not select a module item.")
	F.metal = CLOCK_COGSPIDER_METAL_CAP
	before = C.getBruteLoss()
	C.take_overall_damage(10, 0)
	var/taken_hasted = C.getBruteLoss() - before
	TEST_ASSERT(taken_hasted > taken_overall, "Fullmetal carapace should be weaker while hasted.")
	C.adjustBruteLoss(-C.getBruteLoss())
	C.updatehealth()
	TEST_ASSERT(C.toggle_haste(), "The cogspider should toggle haste off.")
	TEST_ASSERT(!C.hasted, "Haste should be inactive.")
	TEST_ASSERT_EQUAL(C.movement_speed_modifier, base_modifier, "Ending haste should restore movement speed.")
	TEST_ASSERT_EQUAL(F.metal, CLOCK_COGSPIDER_METAL_CAP, "The carapace should still not consume metal.")
