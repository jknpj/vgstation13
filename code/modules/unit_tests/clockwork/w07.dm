/datum/faction/clockwork/w07_test_faction
	var/list/w07_constructs = list()
	var/w07_cv = 0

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

/obj/item/device/rcd/clockwork/w07_test_fabricator
	var/metal = 0
	var/metal_capacity = CLOCK_COGSPIDER_METAL_CAP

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

/datum/unit_test/clockwork_w07/construct_stats/start()
	setup_faction()
	var/turf/anima_turf = get_test_turf(1, 1)
	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/anima = allocate(/mob/living/simple_animal/hostile/clockwork/anima_fragment, anima_turf)
	TEST_ASSERT_EQUAL(anima.maxHealth, CLOCK_ANIMA_HEALTH, "Anima fragment max health.")
	TEST_ASSERT_EQUAL(anima.health, CLOCK_ANIMA_HEALTH, "Anima fragment health.")
	TEST_ASSERT_EQUAL(anima.melee_damage_lower, CLOCK_ANIMA_DAMAGE, "Anima fragment melee damage.")
	TEST_ASSERT_EQUAL(anima.melee_damage_upper, CLOCK_ANIMA_DAMAGE, "Anima fragment melee damage.")
	TEST_ASSERT_EQUAL(anima.speed, CLOCK_ANIMA_SPEED, "Anima fragment speed.")
	TEST_ASSERT_EQUAL(anima.invoker_weight(), CLOCK_MACHINE_INVOKER_WEIGHT, "Anima fragment invoker weight.")
	TEST_ASSERT_EQUAL(anima.icon_state, "anima_shell", "An empty anima fragment should be a shell.")
	TEST_ASSERT(anima.is_clockwork_construct(), "Anima fragment should be a construct.")
	TEST_ASSERT(anima in faction.w07_constructs, "Anima fragment should register with the faction.")

	var/mob/living/simple_animal/hostile/clockwork/beholder/B = allocate(/mob/living/simple_animal/hostile/clockwork/beholder, get_test_turf(2, 1))
	TEST_ASSERT_EQUAL(B.maxHealth, CLOCK_BEHOLDER_HEALTH, "Beholder max health.")
	TEST_ASSERT_EQUAL(B.health, CLOCK_BEHOLDER_HEALTH, "Beholder health.")
	TEST_ASSERT(B.flying, "Beholder should fly.")
	TEST_ASSERT_EQUAL(B.vision_range, initial(B.vision_range) + CLOCK_BEHOLDER_VIEW_BONUS, "Beholder view bonus.")
	TEST_ASSERT_EQUAL(B.aggro_vision_range, initial(B.aggro_vision_range) + CLOCK_BEHOLDER_VIEW_BONUS, "Beholder aggro view bonus.")
	TEST_ASSERT_EQUAL(B.idle_vision_range, initial(B.idle_vision_range) + CLOCK_BEHOLDER_VIEW_BONUS, "Beholder idle view bonus.")
	TEST_ASSERT_EQUAL(B.shots_left, CLOCK_BEHOLDER_SHOTS, "Beholder should start with its full beam charge.")
	var/obj/item/projectile/beam/probe = B.create_projectile(B)
	TEST_ASSERT_NOTNULL(probe, "Beholder should create a beam projectile.")
	TEST_ASSERT_EQUAL(probe.damage, CLOCK_BEHOLDER_DAMAGE, "Beholder beam damage.")
	qdel(probe)
	TEST_ASSERT(B in faction.w07_constructs, "Beholder should register with the faction.")

	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R = allocate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant, get_test_turf(3, 1))
	TEST_ASSERT_EQUAL(R.maxHealth, CLOCK_REVENANT_HEALTH, "Revenant max health.")
	TEST_ASSERT_EQUAL(R.speed, CLOCK_REVENANT_SPEED, "Revenant speed.")
	TEST_ASSERT_EQUAL(R.get_unarmed_damage(), CLOCK_REVENANT_DAMAGE, "Revenant melee damage.")
	TEST_ASSERT_EQUAL(R.invoker_weight(), CLOCK_MACHINE_INVOKER_WEIGHT, "Revenant invoker weight.")
	TEST_ASSERT(!R.is_clockwork_construct(), "Revenant should not be a construct.")
	TEST_ASSERT(!(R in faction.w07_constructs), "Revenant should not take a construct slot.")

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
	TEST_ASSERT(M.fabricator in M.modules, "The fabricator should be in the module list.")
	C.mind = new /datum/mind("W07 Cogspider")
	C.mind.current = C
	C.ensure_servant()
	TEST_ASSERT(isclockworkservant(C), "Cult cogspider should be a servant by construction.")

	var/mob/living/silicon/robot/mommi/cogspider/gravekeeper = allocate(/mob/living/silicon/robot/mommi/cogspider, get_test_turf(5, 1))
	TEST_ASSERT(!isclockworkservant(gravekeeper), "A GraveKEEPER cogspider must not be a servant.")
	TEST_ASSERT(!(gravekeeper in faction.w07_constructs), "A GraveKEEPER cogspider must not take a construct slot.")

/datum/unit_test/clockwork_w07/construct_death_and_cap/start()
	setup_faction()
	TEST_ASSERT_EQUAL(faction.construct_slots_left(), CLOCK_CONSTRUCT_MIN, "A fresh faction should have the minimum construct slots.")
	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/anima = allocate(/mob/living/simple_animal/hostile/clockwork/anima_fragment, get_test_turf(1, 1))
	TEST_ASSERT_EQUAL(faction.construct_slots_left(), CLOCK_CONSTRUCT_MIN - 1, "Registering a construct should consume a slot.")

	var/obj/machinery/mommi_spawner/clockwork/foundry = allocate(/obj/machinery/mommi_spawner/clockwork, get_test_turf(2, 1))
	TEST_ASSERT_EQUAL(foundry.mommi_type, /mob/living/silicon/robot/mommi/cogspider/ratvar, "The foundry should build the cult cogspider.")
	TEST_ASSERT_EQUAL(foundry.icon_state, "cogspider_foundry", "The foundry should use the cogspider foundry icon state.")
	var/mob/living/carbon/human/visitor = allocate(/mob/living/carbon/human, get_test_turf(3, 1))
	foundry.metal = foundry.metalPerMoMMI
	TEST_ASSERT(!foundry.is_valid_user(visitor), "The foundry must refuse when the construct cap is full.")

	anima.adjustBruteLoss(anima.health)
	TEST_ASSERT(!(anima in faction.w07_constructs), "Death should unregister the construct.")
	TEST_ASSERT_EQUAL(faction.construct_slots_left(), CLOCK_CONSTRUCT_MIN, "Death should free the construct slot.")
	TEST_ASSERT(foundry.is_valid_user(visitor), "The foundry should accept a spawn once a slot is free.")

	faction.w07_cv = CLOCK_CONSTRUCT_CV_PER_SLOT * CLOCK_CONSTRUCT_MAX * 2
	TEST_ASSERT_EQUAL(faction.construct_slots_left(), CLOCK_CONSTRUCT_MAX, "Construct slots should cap at the maximum.")

	var/mob/living/simple_animal/hostile/clockwork/beholder/B = allocate(/mob/living/simple_animal/hostile/clockwork/beholder, get_test_turf(4, 1))
	TEST_ASSERT(B in faction.w07_constructs, "Spawned beholder should register.")
	qdel(B)
	TEST_ASSERT(!(B in faction.w07_constructs), "Destroy should unregister the beholder.")

/datum/unit_test/clockwork_w07/anima_harvest_and_weight/start()
	setup_faction()
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/servant = allocate(/mob/living/carbon/human, centre)
	servant.mind = new /datum/mind("W07 Servant")
	servant.mind.current = servant
	var/datum/role/clockwork/servant/R = allocate(/datum/role/clockwork/servant, null, faction, CLOCKWORK_SERVANT)
	servant.mind.antag_roles[CLOCKWORK_SERVANT] = R
	var/mob/living/simple_animal/hostile/clockwork/anima_fragment/anima = allocate(/mob/living/simple_animal/hostile/clockwork/anima_fragment, get_step(centre, EAST))
	var/datum/clockwork_scripture/w07_weight_probe/probe = allocate(/datum/clockwork_scripture/w07_weight_probe)
	TEST_ASSERT_EQUAL(probe.gather_invokers(servant)[2], 1 + CLOCK_MACHINE_INVOKER_WEIGHT, "Anima fragment should add invoker weight.")
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/revenant_probe = allocate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant, get_step(centre, NORTH))
	TEST_ASSERT_EQUAL(probe.gather_invokers(servant)[2], 1 + CLOCK_MACHINE_INVOKER_WEIGHT * 2, "Warrior revenant should add invoker weight.")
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

	var/mob/living/carbon/brain/brainmob = allocate(/mob/living/carbon/brain, centre)
	var/datum/mind/harvested = new /datum/mind("W07 Harvested")
	harvested.current = brainmob
	brainmob.mind = harvested
	harvested.clockwork_harvested = TRUE
	var/obj/item/device/mmi/container = allocate(/obj/item/device/mmi, centre)
	brainmob.forceMove(container)
	container.brainmob = brainmob
	anima.attackby(container, servant)
	TEST_ASSERT_EQUAL(anima.mind, harvested, "Anima fragment should fuse the inserted mind.")
	TEST_ASSERT(is_held_by_ratvar(harvested), "A harvested mind fused into an anima fragment should still count.")
	TEST_ASSERT(container.gcDestroyed, "The inserted MMI should be consumed.")
	TEST_ASSERT_EQUAL(anima.icon_state, anima.icon_living, "An occupied anima fragment should use its living icon.")

	anima.adjustBruteLoss(anima.health)
	TEST_ASSERT_EQUAL(anima.stat, DEAD, "Anima fragment should die at zero health.")
	TEST_ASSERT(!(anima in faction.w07_constructs), "Dead anima fragment should unregister.")
	TEST_ASSERT(!locate(/obj/item/organ/internal/brain, get_turf(anima)), "The hollow shell must not drop a brain.")

/datum/unit_test/clockwork_w07/revenant_binding/start()
	setup_faction()
	var/turf/host_turf = get_test_turf(1, 1)
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human, host_turf)
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R = allocate(/mob/living/simple_animal/hostile/clockwork/warrior_revenant, get_test_turf(2, 1))
	TEST_ASSERT(R.bind_host(host), "A revenant should bind to a living host.")
	TEST_ASSERT_EQUAL(R.host, host, "The revenant should remember its host.")
	TEST_ASSERT_EQUAL(host.clockwork_revenant, R, "The host should remember its revenant.")
	TEST_ASSERT(host.verbs.Find(/mob/living/proc/call_revenant), "The host should gain the call revenant verb.")
	TEST_ASSERT(!R.manifested, "A bound revenant should start inside its host.")
	TEST_ASSERT_EQUAL(R.invisibility, INVISIBILITY_MAXIMUM, "An inactive revenant should be hidden.")
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_count(), 1, "The bound revenant should count as one pact.")
	TEST_ASSERT_EQUAL(clockwork_revenant_recent_pact_count(), 1, "A fresh pact should be recent.")
	TEST_ASSERT_EQUAL(clockwork_revenant_recital_penalty(), CLOCK_REVENANT_RECENT_PENALTY, "A recent pact should add a recital penalty.")

	faction.w07_cv = 0
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_limit(), CLOCK_REVENANT_PACT_MIN, "Pact limit floor.")
	faction.w07_cv = CLOCK_REVENANT_PACT_CV * 2
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_limit(), 2, "Pact limit should follow station CV.")
	faction.w07_cv = CLOCK_REVENANT_PACT_CV * 10
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_limit(), CLOCK_REVENANT_PACT_MAX, "Pact limit ceiling.")

	clockwork_revenant_pacts += world.time - CLOCK_REVENANT_RECENT_PACT_WINDOW - 1
	TEST_ASSERT_EQUAL(clockwork_revenant_recent_pact_count(), 1, "Old pacts should age out of the recency window.")
	TEST_ASSERT_EQUAL(clockwork_revenant_recital_penalty(), CLOCK_REVENANT_RECENT_PENALTY, "Only recent pacts should add a recital penalty.")

	TEST_ASSERT(R.manifest(), "A bound full-health revenant should manifest.")
	TEST_ASSERT(R.manifested, "Manifesting should mark the revenant manifested.")
	TEST_ASSERT_EQUAL(R.invisibility, 0, "A manifested revenant should be visible.")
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
	host.health = CLOCK_REVENANT_AUTO_MANIFEST_HEALTH - 1
	R.health = R.maxHealth
	R.Life()
	TEST_ASSERT(R.manifested, "The revenant should auto-manifest when its host is endangered.")
	TEST_ASSERT(R.recall(), "Recall for the non-endangered auto-manifest check.")
	R.recall_until = 0
	host.health = CLOCK_REVENANT_AUTO_MANIFEST_HEALTH + 1
	R.health = R.maxHealth
	R.Life()
	TEST_ASSERT(!R.manifested, "The revenant should not auto-manifest while its host is safe.")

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
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(3, 1))
	R.bash_chance_pct = 100
	R.after_unarmed_attack(target, CLOCK_REVENANT_DAMAGE, BRUTE, null, 0)
	TEST_ASSERT(target.stunned >= CLOCK_REVENANT_BASH_STUN, "Bash should stun the target.")
	TEST_ASSERT_EQUAL(R.bash_chance_pct, CLOCK_REVENANT_PROC_BASE_PCT, "Bash chance should reset after a proc.")
	R.defensive_stance = TRUE
	R.counter_chance_pct = 100
	var/before_counter = R.health
	TEST_ASSERT_EQUAL(R.apply_damage(CLOCK_REVENANT_DAMAGE, BRUTE), 0, "Counter should block an attack.")
	TEST_ASSERT_EQUAL(R.health, before_counter, "Counter should prevent damage.")
	R.counter_pending = FALSE

	TEST_ASSERT_EQUAL(R.manifest(), FALSE, "A manifested revenant cannot manifest twice.")
	R.recall()
	qdel(R)
	TEST_ASSERT_EQUAL(clockwork_revenant_pact_count(), 0, "Destroying a revenant should release its pact.")
	TEST_ASSERT(!host.clockwork_revenant, "Destroying a revenant should clear the host reference.")

/datum/unit_test/clockwork_w07/cogspider_foundry_and_carapace/start()
	setup_faction()
	faction.w07_cv = CLOCK_CONSTRUCT_CV_PER_SLOT
	var/mob/living/silicon/robot/mommi/cogspider/ratvar/C = allocate(/mob/living/silicon/robot/mommi/cogspider/ratvar, get_test_turf(1, 1))
	var/obj/item/weapon/robot_module/mommi/ratvar/M = C.module
	TEST_ASSERT(istype(M), "Cogspider should use the Ratvarian module.")
	var/obj/item/device/rcd/clockwork/w07_test_fabricator/F = allocate(/obj/item/device/rcd/clockwork/w07_test_fabricator, C)
	M.fabricator = F
	F.metal = CLOCK_COGSPIDER_METAL_CAP
	var/brute_before = C.getBruteLoss()
	C.take_overall_damage(20, 0)
	var/taken_full = C.getBruteLoss() - brute_before
	TEST_ASSERT(taken_full < 20 && taken_full > 0, "Fullmetal carapace should reduce damage with stored metal.")
	TEST_ASSERT(F.metal < CLOCK_COGSPIDER_METAL_CAP, "Fullmetal carapace should consume stored metal.")
	TEST_ASSERT(C.toggle_haste(), "The cogspider should toggle haste.")
	TEST_ASSERT(C.hasted, "Haste should be active.")
	TEST_ASSERT_EQUAL(C.movement_speed_modifier, 1 + abs(CLOCK_COGSPIDER_HASTE_SPEED), "Haste should speed the cogspider up.")
	F.metal = CLOCK_COGSPIDER_METAL_CAP
	brute_before = C.getBruteLoss()
	C.take_overall_damage(20, 0)
	var/taken_hasted = C.getBruteLoss() - brute_before
	TEST_ASSERT(taken_hasted > taken_full, "Fullmetal carapace should be weaker while hasted.")
	TEST_ASSERT(C.toggle_haste(), "The cogspider should toggle haste off.")
	TEST_ASSERT(!C.hasted, "Haste should be inactive.")
	TEST_ASSERT_EQUAL(C.movement_speed_modifier, 1, "Ending haste should restore movement speed.")
