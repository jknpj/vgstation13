/datum/unit_test/ranch
	abstract_type = /datum/unit_test/ranch

/datum/unit_test/ranch/var/list/all_breeds = list(
	RANCH_BREED_WHITE, RANCH_BREED_BROWN, RANCH_BREED_GOLDEN, RANCH_BREED_SILKIE, RANCH_BREED_SILKIE_WHITE, RANCH_BREED_PLANT, RANCH_BREED_PURPLE, RANCH_BREED_PET, RANCH_BREED_ONAGADORI, RANCH_BREED_KNIGHT,
	RANCH_BREED_SILKIE_BLACK, RANCH_BREED_SPICY, RANCH_BREED_HONK, RANCH_BREED_CLUWNE, RANCH_BREED_RAPTOR, RANCH_BREED_ROBOT, RANCH_BREED_CANDY, RANCH_BREED_SEA,
	RANCH_BREED_DREAM, RANCH_BREED_SNOW, RANCH_BREED_POPSICLE, RANCH_BREED_PIGEON, RANCH_BREED_WIZARD, RANCH_BREED_BALLOON, RANCH_BREED_GLASS, RANCH_BREED_STONE,
	RANCH_BREED_COCKATRICE, RANCH_BREED_GHOST, RANCH_BREED_MIME, RANCH_BREED_TIME, RANCH_BREED_SPACE, RANCH_BREED_POWER_BLUE, RANCH_BREED_POWER_GOLD,
)

// The sheep breed shares the registry without the chicken icon states
#define RANCH_TEST_SHEEP_BREEDS 1

/datum/unit_test/ranch/proc/run_ai(mob/living/simple_animal/ranch/R)
	R.wander = FALSE
	R.last_ranch_tick = world.time
	R.Life()
	// Life() has waitfor off, so sleep to let a cast delay finish before the caller looks
	sleep(1)

/datum/unit_test/ranch/proc/feed_item(mob/living/simple_animal/ranch/R, item_type, times)
	var/obj/item/I = allocate(item_type)
	for(var/i in 1 to times)
		R.hunger = RANCH_HUNGER_MAX
		R.eat_feed(ranch_feed_from_item(I))

/datum/unit_test/ranch/breed_registry/start()
	get_ranch_breed(RANCH_BREED_WHITE) // fills the registry
	var/list/breeds = ranch_breeds
	TEST_ASSERT_EQUAL(breeds.len, all_breeds.len + RANCH_TEST_SHEEP_BREEDS, "The registry has a different number of breeds than the tests know.")
	for(var/id in all_breeds)
		var/datum/ranch_breed/B = breeds[id]
		TEST_ASSERT(B, "Breed [id] is missing from the registry.")
		if(!B)
			continue
		for(var/state in list("chick-[id]", "chick-[id]-dead", "hen-[id]", "hen-[id]-dead", "rooster-[id]", "rooster-[id]-dead", "egg-[id]"))
			TEST_ASSERT(has_icon(B.icon, state), "Breed [id] has no [state] icon state.")
	var/typed_breeds = 0
	for(var/breed_path in subtypesof(/datum/ranch_breed))
		var/datum/ranch_breed/path_breed = breed_path
		if(initial(path_breed.id))
			typed_breeds++
	TEST_ASSERT_EQUAL(typed_breeds, breeds.len, "Two breeds share an id.")

/datum/unit_test/ranch/apples_make_silkie_and_tomatoes_pet/start()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken)
	feed_item(hen, /obj/item/weapon/reagent_containers/food/snacks/grown/apple, RANCH_FEED_EVOLVE_THRESHOLD)
	hen.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT_EQUAL(hen.egg_breed, RANCH_BREED_SILKIE, "Feeding a white hen apples did not make her lay silkie eggs.")
	feed_item(hen, /obj/item/weapon/reagent_containers/food/snacks/grown/tomato, RANCH_FEED_EVOLVE_THRESHOLD)
	hen.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT_EQUAL(hen.egg_breed, RANCH_BREED_PET, "The pet evolution did not win over the silkie one.")

/datum/unit_test/ranch/vomiting_reverts_the_evolution/start()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken)
	feed_item(hen, /obj/item/weapon/reagent_containers/food/snacks/grown/apple, RANCH_FEED_EVOLVE_THRESHOLD)
	hen.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT_EQUAL(hen.egg_breed, RANCH_BREED_SILKIE, "The hen did not start laying silkie eggs.")
	hen.vomit()
	TEST_ASSERT_EQUAL(hen.feed_counts[RANCH_FLAG_SILKIE], RANCH_FEED_EVOLVE_THRESHOLD - 1, "Vomiting did not lower the apple count.")
	TEST_ASSERT_EQUAL(hen.feed_counts[RANCH_FLAG_PURPLE], 1, "Vomiting did not raise the purple count.")
	hen.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT_EQUAL(hen.egg_breed, RANCH_BREED_WHITE, "The hen kept the evolution after the count dropped.")

/datum/unit_test/ranch/golden_only_from_brown_roosters/start()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken)
	hen.breed_id = RANCH_BREED_BROWN
	hen.apply_breed()
	hen.happiness = 1000
	hen.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT_EQUAL(hen.egg_breed, RANCH_BREED_BROWN, "A happy brown hen evolved to golden.")
	var/mob/living/simple_animal/chicken/rooster = allocate(/mob/living/simple_animal/chicken/rooster)
	rooster.breed_id = RANCH_BREED_BROWN
	rooster.apply_breed()
	rooster.happiness = 1000
	rooster.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT_EQUAL(rooster.egg_breed, RANCH_BREED_GOLDEN, "A happy brown rooster did not evolve to golden.")

/datum/unit_test/ranch/golden_happiness_is_halved/start()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken)
	hen.breed_id = RANCH_BREED_GOLDEN
	hen.apply_breed()
	hen.happiness = 0
	hen.change_happiness(10)
	TEST_ASSERT_EQUAL(hen.happiness, 5, "A golden chicken gained the full happiness.")
	hen.happiness = 100
	hen.change_happiness(-10)
	TEST_ASSERT_EQUAL(hen.happiness, 85, "A golden chicken did not lose happiness by the amount plus half of it.")
	hen.happiness = 3
	hen.change_happiness(-10)
	TEST_ASSERT_EQUAL(hen.happiness, 0, "A golden chicken's happiness went below zero.")

/datum/unit_test/ranch/hunger_does_not_kill/start()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken)
	hen.hunger = RANCH_HUNGER_MAX
	hen.ranch_tick(RANCH_MAX_TICK_MULT)
	TEST_ASSERT(hen.stat != DEAD, "A starving hen died.")
	TEST_ASSERT_EQUAL(hen.hunger, RANCH_HUNGER_MAX, "Hunger went past its maximum.")

/datum/unit_test/ranch/old_age_makes_seniors_but_never_kills/start()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken)
	hen.age = RANCH_SENIOR_AGE_MAX * 10
	hen.ranch_tick(RANCH_MIN_TICK_MULT)
	hen.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT(hen.is_senior, "A very old hen is not a senior.")
	TEST_ASSERT(hen.stat != DEAD, "A very old hen died of old age.")
	hen.egg_timer = 0
	hen.egg_pity_count = RANCH_EGG_PITY_LIMIT
	TEST_ASSERT(!hen.ranch_goal(), "A senior hen laid an egg.")

/datum/unit_test/ranch/lays_where_she_stands_without_a_box/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken, T)
	hen.egg_timer = 0
	hen.egg_pity_count = RANCH_EGG_PITY_LIMIT
	TEST_ASSERT(hen.ranch_goal(), "The hen did not lay.")
	var/obj/item/weapon/reagent_containers/food/snacks/egg/E = locate() in T
	TEST_ASSERT(E, "There is no egg where the hen stood.")
	TEST_ASSERT_EQUAL(E.ranch_breed, RANCH_BREED_WHITE, "The egg is not of the hen's breed.")
	TEST_ASSERT(hen.egg_timer > 0, "The hen did not start her egg timer.")

/datum/unit_test/ranch/lays_in_the_box_in_view/start()
	var/turf/hen_turf = get_test_centre()
	var/turf/box_turf = get_test_turf(round((run_loc_top_right.x - run_loc_bottom_left.x) / 2) + 2, round((run_loc_top_right.y - run_loc_bottom_left.y) / 2))
	allocate(/obj/structure/nesting_box, box_turf)
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken, hen_turf)
	hen.egg_timer = 0
	hen.egg_pity_count = RANCH_EGG_PITY_LIMIT
	TEST_ASSERT(hen.ranch_goal(), "The hen did nothing.")
	TEST_ASSERT(!(locate(/obj/item/weapon/reagent_containers/food/snacks/egg) in hen_turf), "The hen laid before she reached the box.")
	hen.forceMove(box_turf)
	hen.ranch_goal()
	TEST_ASSERT(locate(/obj/item/weapon/reagent_containers/food/snacks/egg) in box_turf, "The hen did not lay on the box.")

/datum/unit_test/ranch/full_box_is_refused/start()
	var/turf/T = get_test_centre()
	var/obj/structure/nesting_box/box = allocate(/obj/structure/nesting_box, T)
	TEST_ASSERT(!box.is_full(), "An empty box is full.")
	for(var/i in 1 to RANCH_NEST_MAX_EGGS)
		allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, T)
	TEST_ASSERT(box.is_full(), "A box with the most eggs is not full.")
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken, get_test_turf(0, 0))
	hen.egg_timer = 0
	hen.egg_pity_count = RANCH_EGG_PITY_LIMIT
	hen.ranch_goal()
	TEST_ASSERT(hen.egg_timer >= hen.egg_cooldown * RANCH_NEST_FULL_PENALTY, "The hen did not give up on a full box.")

/datum/unit_test/ranch/grow_up_keeps_what_the_chick_was/start()
	var/mob/living/simple_animal/chick/chick = allocate(/mob/living/simple_animal/chick)
	chick.breed_id = RANCH_BREED_BROWN
	chick.gender = MALE
	chick.apply_breed()
	chick.happiness = 42
	chick.feed_counts[RANCH_FLAG_WHEAT] = 3
	chick.name = "Clucky"
	chick.named = TRUE
	chick.keep_name = TRUE
	var/mob/living/simple_animal/chicken/adult = chick.grow_up()
	TEST_ASSERT(adult, "The chick did not grow up.")
	if(!adult)
		return
	TEST_ASSERT_EQUAL(adult.breed_id, RANCH_BREED_BROWN, "The adult lost the breed.")
	TEST_ASSERT_EQUAL(adult.gender, MALE, "The adult lost the sex.")
	TEST_ASSERT_EQUAL(adult.happiness, 42, "The adult lost the happiness.")
	TEST_ASSERT_EQUAL(adult.feed_counts[RANCH_FLAG_WHEAT], 3, "The adult lost the feed counts.")
	TEST_ASSERT_EQUAL(adult.name, "Clucky", "The adult lost the name.")
	TEST_ASSERT(adult.named, "The adult lost the named flag.")
	qdel(adult)

/datum/unit_test/ranch/names_slow_ageing/start()
	var/mob/living/simple_animal/chicken/plain = allocate(/mob/living/simple_animal/chicken)
	var/mob/living/simple_animal/chicken/named = allocate(/mob/living/simple_animal/chicken)
	plain.age = 0
	named.age = 0
	named.named = TRUE
	plain.ranch_tick(RANCH_MIN_TICK_MULT)
	named.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT_EQUAL(round(named.age * RANCH_NAMED_SLOWDOWN, 0.01), plain.age, "A named chicken did not age slower by the slowdown.")

/datum/unit_test/ranch/eggs_hatch_into_their_breed/start()
	var/turf/T = get_test_centre()
	var/obj/item/weapon/reagent_containers/food/snacks/egg/plain = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, T)
	plain.hatch()
	var/mob/living/simple_animal/chick/white_chick = locate() in T
	TEST_ASSERT(white_chick, "A plain egg did not hatch a chick.")
	if(white_chick)
		TEST_ASSERT_EQUAL(white_chick.breed_id, RANCH_BREED_WHITE, "A plain egg hatched a chick that is not white.")
		qdel(white_chick)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/brown = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, T)
	brown.set_ranch_breed(RANCH_BREED_BROWN, 0)
	brown.hatch()
	var/mob/living/simple_animal/chick/brown_chick = locate() in T
	TEST_ASSERT(brown_chick, "A brown egg did not hatch a chick.")
	if(brown_chick)
		TEST_ASSERT_EQUAL(brown_chick.breed_id, RANCH_BREED_BROWN, "A brown egg hatched a chick that is not brown.")
		qdel(brown_chick)

// animal_count is a global the test has to bend, so it is put back before anything is asserted
/datum/unit_test/ranch/population_cap_stops_every_way_to_hatch/start()
	var/turf/T = get_test_centre()
	var/obj/machinery/egg_incubator/incubator = allocate(/obj/machinery/egg_incubator, T)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/egg = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, get_test_turf(0, 0))
	var/mob/living/simple_animal/chicken/rooster = allocate(/mob/living/simple_animal/chicken/rooster, T)
	var/world_cap = ANIMAL_CHILD_CAP * ANIMAL_WORLD_CAP_FACTOR
	var/chicks = animal_count[/mob/living/simple_animal/chick]
	var/chickens = animal_count[/mob/living/simple_animal/chicken]
	var/full_when_empty = incubator.population_full(egg)
	animal_count[/mob/living/simple_animal/chick] = world_cap - 1
	animal_count[/mob/living/simple_animal/chicken] = 1
	var/full_when_crowded = incubator.population_full(egg)
	incubator.conveyor_act(egg, null)
	var/conveyed = egg.loc == incubator
	egg.forceMove(incubator)
	egg.amount_grown = 100
	var/hatched_in_incubator = incubator.handle_growth(list(egg))
	var/stayed_in_incubator = egg.loc == incubator
	egg.set_ranch_breed(RANCH_BREED_WHITE, 0)
	egg.forceMove(T)
	rooster.egg_ready = TRUE
	rooster.egg_timer = 0
	rooster.warm_start = max(1, world.time - RANCH_WARM_TIME)
	rooster.ranch_goal()
	var/rooster_hatched_when_crowded = egg.gcDestroyed
	animal_count[/mob/living/simple_animal/chick] = chicks
	animal_count[/mob/living/simple_animal/chicken] = chickens

	TEST_ASSERT(!full_when_empty, "The incubator is full with few animals around.")
	TEST_ASSERT(full_when_crowded, "Chicks and chickens together do not fill the incubator.")
	TEST_ASSERT(!conveyed, "A conveyor put an egg in a full incubator.")
	TEST_ASSERT(!hatched_in_incubator, "An egg hatched in a full incubator.")
	TEST_ASSERT(stayed_in_incubator, "A waiting egg left the incubator.")
	TEST_ASSERT(!rooster_hatched_when_crowded, "A rooster hatched an egg in a full population.")
	rooster.egg_ready = TRUE
	rooster.egg_timer = 0
	rooster.warm_start = max(1, world.time - RANCH_WARM_TIME)
	rooster.ranch_goal()
	TEST_ASSERT(egg.gcDestroyed, "A rooster did not hatch an egg when there was room.")

/datum/unit_test/ranch/feed_table/start()
	var/obj/item/weapon/reagent_containers/food/snacks/grown/wheat/wheat = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/wheat)
	var/datum/ranch_feed/wheat_feed = ranch_feed_from_item(wheat)
	TEST_ASSERT(RANCH_FLAG_WHEAT in wheat_feed.flags, "Wheat does not feed the wheat flag.")
	TEST_ASSERT(wheat_feed.hand_feedable, "Wheat cannot be fed by hand.")
	var/obj/item/weapon/reagent_containers/glass/beaker/beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker)
	beaker.reagents.add_reagent(PSILOCYBIN, RANCH_FEED_REAGENT_MIN)
	var/datum/ranch_feed/drug_feed = ranch_feed_from_item(beaker)
	TEST_ASSERT(RANCH_FLAG_WIZARD in drug_feed.flags, "Psilocybin does not feed the wizard flag.")
	var/datum/ranch_feed/strict_feed = ranch_feed_from_item(beaker, FALSE)
	TEST_ASSERT(strict_feed && (RANCH_FLAG_WIZARD in strict_feed.flags), "A reagent feed lost its flag without the proxy fallback.")
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen)
	TEST_ASSERT(!ranch_feed_from_item(pen, FALSE), "A pen became feed without the proxy fallback.")
	TEST_ASSERT(ranch_feed_from_item(pen), "A pen did not become proxy feed.")

// Sets the name before the parent New, the way a map edit does
/mob/living/simple_animal/chicken/mapped_example/New()
	name = "Pomfy"
	..()

/datum/unit_test/ranch/mapped_names_are_kept/start()
	var/mob/living/simple_animal/chicken/named_hen = allocate(/mob/living/simple_animal/chicken/mapped_example)
	TEST_ASSERT_EQUAL(named_hen.name, "Pomfy", "A chicken named on the map lost its name.")
	var/mob/living/simple_animal/chick/named_chick = allocate(/mob/living/simple_animal/chick)
	TEST_ASSERT(!named_chick.keep_name, "An unnamed chick was marked as named.")

/datum/unit_test/ranch/feather_colour_follows_the_look/start()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken)
	hen.gender = FEMALE
	hen.hen_skin = "black"
	hen.update_icon()
	TEST_ASSERT_EQUAL(hen.feather_color, "black", "A black hen did not give black feathers.")
	hen.hen_skin = null
	hen.update_icon()
	TEST_ASSERT_EQUAL(hen.feather_color, hen.breed.feather_color, "A hen in the breed's own look did not use the breed's feather colour.")
	hen.breed_id = RANCH_BREED_BROWN
	hen.hen_skin = "black"
	hen.apply_breed()
	TEST_ASSERT_EQUAL(hen.feather_color, "brown", "A brown hen took the older skin's feather colour.")

/datum/unit_test/ranch/ties_are_cut_on_death_and_deletion/start()
	var/mob/living/simple_animal/chicken/survivor = allocate(/mob/living/simple_animal/chicken)
	var/mob/living/simple_animal/chicken/gone = new /mob/living/simple_animal/chicken(get_test_centre())
	var/mob/living/simple_animal/chicken/dying = allocate(/mob/living/simple_animal/chicken)
	survivor.friends.Add(gone)
	survivor.shit_list.Add(gone)
	gone.master = survivor
	dying.friends.Add(survivor)
	dying.shit_list.Add(survivor)
	qdel(gone)
	TEST_ASSERT(!(gone in survivor.friends) && !(gone in survivor.shit_list), "A deleted animal stayed in another's lists.")
	TEST_ASSERT_NULL(gone.master, "A deleted chicken kept its master.")
	dying.death()
	TEST_ASSERT(!dying.friends.len && !dying.shit_list.len, "A dead animal kept its friends and grudges.")

/datum/unit_test/ranch/crowding_is_checked_every_few_ticks/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken, T)
	hen.crowd_offset = 0
	var/start_happiness = RANCH_CONTENT_HAPPINESS * RANCH_CROWDED_CHICKEN
	hen.happiness = start_happiness
	var/extra = RANCH_CROWDED_CHICKEN + 1
	for(var/i in 1 to extra)
		allocate(/mob/living/simple_animal/chick, T)
	var/tick_mult = RANCH_MIN_TICK_MULT + 1
	for(var/i in 1 to RANCH_CROWD_CHECK_TICKS - 1)
		hen.ranch_tick(tick_mult)
	TEST_ASSERT_EQUAL(hen.happiness, start_happiness, "Crowding was checked before its turn.")
	hen.ranch_tick(tick_mult)
	// The hen and every chick crowd each other, so two more than the comfortable number are around
	var/expected_change = -(extra + 1 - RANCH_CROWDED_CHICKEN) * RANCH_CROWD_COEFF * tick_mult * RANCH_CROWD_CHECK_TICKS
	TEST_ASSERT_EQUAL(hen.happiness, start_happiness + expected_change, "Crowding did not cost the happiness of the time since the last check.")

/datum/unit_test/ranch/rooster_warms_a_nest_end_to_end/start()
	var/turf/box_turf = get_test_centre()
	var/turf/rooster_turf = get_step(box_turf, EAST)
	allocate(/obj/structure/nesting_box, box_turf)
	var/eggs = 3
	for(var/i in 1 to eggs)
		var/obj/item/weapon/reagent_containers/food/snacks/egg/E = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, box_turf)
		E.set_ranch_breed(RANCH_BREED_BROWN, 0)
	var/mob/living/simple_animal/chicken/rooster = allocate(/mob/living/simple_animal/chicken/rooster, rooster_turf)
	rooster.breed_id = RANCH_BREED_BROWN
	rooster.apply_breed()
	rooster.egg_timer = 0
	rooster.egg_pity_count = RANCH_EGG_PITY_LIMIT
	rooster.goal_deadline = 0
	TEST_ASSERT(rooster.ranch_goal(), "The rooster ignored the nest in view.")
	TEST_ASSERT_EQUAL(rooster.goal_deadline, world.time + RANCH_GOAL_TIMEOUT, "The rooster did not get time to reach the nest.")
	rooster.forceMove(box_turf)
	TEST_ASSERT(rooster.ranch_goal(), "The rooster did not settle on the nest.")
	TEST_ASSERT(rooster.warm_start, "The rooster did not start warming.")
	rooster.warm_start = max(1, world.time - RANCH_WARM_TIME)
	rooster.ranch_goal()
	var/chicks = 0
	for(var/mob/living/simple_animal/chick/C in box_turf)
		TEST_ASSERT_EQUAL(C.breed_id, RANCH_BREED_BROWN, "An egg hatched into the wrong breed.")
		chicks++
		qdel(C)
	TEST_ASSERT_EQUAL(chicks, eggs, "Not every egg in the nest hatched.")

/datum/unit_test/ranch/grinder_makes_feed_and_keeps_its_manners/start()
	var/turf/T = get_test_centre()
	var/obj/machinery/feed_grinder/grinder = allocate(/obj/machinery/feed_grinder, T)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_step(T, EAST))
	grinder.stat &= ~(NOPOWER|BROKEN)

	var/obj/item/weapon/reagent_containers/food/snacks/grown/wheat/wheat = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/wheat)
	TEST_ASSERT(grinder.grind(wheat), "The grinder refused wheat.")
	for(var/i in 1 to RANCH_GRINDER_CYCLES)
		grinder.process()
	var/obj/item/ranch_feed_bag/bag = locate() in T
	TEST_ASSERT(bag, "The grinder made no feed bag.")
	if(bag)
		TEST_ASSERT(RANCH_FLAG_WHEAT in bag.feed.flags, "The bag does not hold wheat feed.")
		qdel(bag)

	grinder.emag_act(user)
	var/obj/item/stack/sheet/mineral/gold/gold = allocate(/obj/item/stack/sheet/mineral/gold, user)
	gold.amount = 5
	grinder.attackby(gold, user)
	TEST_ASSERT_EQUAL(gold.amount, 4, "The grinder did not take exactly one unit of the stack.")
	TEST_ASSERT_EQUAL(grinder.queue.len, 1, "The unit from the stack was not queued.")

	var/obj/item/weapon/storage/box/box = allocate(/obj/item/weapon/storage/box)
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, box)
	grinder.attackby(box, user)
	TEST_ASSERT(!box.gcDestroyed && pen.loc == box, "The grinder swallowed a box along with its contents.")
	TEST_ASSERT_EQUAL(grinder.queue.len, 1, "A box with things inside was queued.")

	var/obj/item/tool/screwdriver/screwdriver = allocate(/obj/item/tool/screwdriver)
	grinder.attackby(screwdriver, user)
	TEST_ASSERT(!screwdriver.gcDestroyed, "The grinder ground up a screwdriver.")
	TEST_ASSERT(grinder.panel_open, "A screwdriver no longer opens the grinder's panel.")
	grinder.panel_open = FALSE

	var/queued = grinder.queue.len
	var/was_grinding = grinder.grinding
	var/obj/item/weapon/reagent_containers/food/snacks/grown/wheat/unpowered_wheat = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/wheat, user)
	grinder.stat |= NOPOWER
	grinder.attackby(unpowered_wheat, user)
	TEST_ASSERT(!unpowered_wheat.gcDestroyed && grinder.queue.len == queued, "An unpowered grinder took an item.")
	for(var/i in 1 to RANCH_GRINDER_CYCLES + 1)
		grinder.process()
	TEST_ASSERT(grinder.queue.len == queued && grinder.grinding == was_grinding, "An unpowered grinder worked through its queue.")

/datum/unit_test/ranch/sprinkled_feed_gets_eaten/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken, T)
	var/obj/item/ranch_feed_bag/wheat/bag = allocate(/obj/item/ranch_feed_bag/wheat)
	var/uses = bag.uses
	TEST_ASSERT(bag.sprinkle(T, null), "The bag would not sprinkle.")
	TEST_ASSERT_EQUAL(bag.uses, uses - 1, "Sprinkling did not use up the bag.")
	var/obj/effect/decal/cleanable/ranch_feed/meal = locate() in T
	TEST_ASSERT(meal, "Sprinkling left no feed on the floor.")
	hen.hunger = RANCH_EAT_HUNGER + 1
	run_ai(hen)
	TEST_ASSERT(!meal || meal.gcDestroyed, "A hungry hen left the feed lying.")
	TEST_ASSERT(hen.hunger < RANCH_EAT_HUNGER + 1, "The feed did not feed the hen.")
	TEST_ASSERT(hen.feed_counts[RANCH_FLAG_WHEAT], "The hen did not count the wheat she ate.")

/datum/unit_test/ranch/nametag_names_once_and_slows_ageing/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken, T)
	var/obj/item/ranch_nametag/blank = allocate(/obj/item/ranch_nametag)
	TEST_ASSERT(blank.preattack(hen, user, TRUE), "A blank tag was not handled.")
	TEST_ASSERT(!hen.named, "A blank tag named a chicken.")
	var/obj/item/ranch_nametag/tag = allocate(/obj/item/ranch_nametag)
	tag.tag_name = "Clucky"
	TEST_ASSERT(tag.preattack(hen, user, TRUE), "A written tag was not handled.")
	TEST_ASSERT_EQUAL(hen.name, "Clucky", "The tag did not name the chicken.")
	TEST_ASSERT(hen.named && hen.keep_name, "A named chicken is not marked as named.")
	var/obj/item/ranch_nametag/second = allocate(/obj/item/ranch_nametag)
	second.tag_name = "Rover"
	TEST_ASSERT(second.preattack(hen, user, TRUE), "A second tag was not handled.")
	TEST_ASSERT_EQUAL(hen.name, "Clucky", "A second tag renamed the chicken.")
	hen.age = 0
	hen.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT_EQUAL(hen.age, RANCH_MIN_TICK_MULT / RANCH_NAMED_SLOWDOWN, "A named chicken did not age slower.")

/datum/unit_test/ranch/harm_is_gossiped_to_the_flock/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/attacker = allocate(/mob/living/carbon/human, get_step(T, WEST))
	var/mob/living/simple_animal/chicken/victim = allocate(/mob/living/simple_animal/chicken, T)
	var/mob/living/simple_animal/chicken/witness = allocate(/mob/living/simple_animal/chicken, get_step(T, EAST))
	var/mob/living/simple_animal/chick/chick = allocate(/mob/living/simple_animal/chick, get_step(T, NORTH))
	victim.friends.Add(attacker)
	victim.was_harmed(attacker)
	TEST_ASSERT(attacker in victim.shit_list, "The victim did not hold a grudge.")
	TEST_ASSERT(!(attacker in victim.friends), "The victim still counted the attacker as a friend.")
	TEST_ASSERT(attacker in witness.shit_list, "A chicken nearby did not hear about it.")
	TEST_ASSERT(attacker in chick.shit_list, "A chick nearby did not hear about it.")

/datum/unit_test/ranch/feedless_decal_is_cleared_not_eaten/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken, T)
	var/obj/effect/decal/cleanable/ranch_feed/empty = new(T)
	TEST_ASSERT_NULL(empty.persistence_type, "Feed decals persist between rounds.")
	hen.hunger = RANCH_EAT_HUNGER + 1
	run_ai(hen)
	TEST_ASSERT(empty.gcDestroyed, "A decal with no feed was left lying for the animals to retry.")
	TEST_ASSERT(hen.hunger >= RANCH_EAT_HUNGER + 1, "A hen ate from a decal with no feed.")

/datum/unit_test/ranch/grinder_refuses_the_nuke_disk_and_takes_the_last_unit/start()
	var/turf/T = get_test_centre()
	var/obj/machinery/feed_grinder/grinder = allocate(/obj/machinery/feed_grinder, T)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_step(T, EAST))
	grinder.stat &= ~(NOPOWER|BROKEN)
	grinder.emag_act(user)
	var/obj/item/weapon/disk/nuclear/disk = allocate(/obj/item/weapon/disk/nuclear, user)
	// A disk that is already counted as respawned does not summon a replacement when the test deletes it
	disk.respawned = TRUE
	grinder.attackby(disk, user)
	TEST_ASSERT(!disk.gcDestroyed, "The grinder ground up the nuke disk.")
	TEST_ASSERT_EQUAL(grinder.queue.len, 0, "The nuke disk was queued as feed.")
	var/obj/item/stack/sheet/mineral/gold/last_unit = allocate(/obj/item/stack/sheet/mineral/gold, user)
	last_unit.amount = 1
	user.put_in_hands(last_unit)
	grinder.attackby(last_unit, user)
	TEST_ASSERT_EQUAL(last_unit.amount, 0, "The grinder did not take the last unit of the stack.")
	TEST_ASSERT_EQUAL(grinder.queue.len, 1, "The last unit of the stack was not queued.")

// Chicks on one vLevel fill the cap there and nowhere else, as long as the world as a whole is under its own
/datum/unit_test/animal_caps/ranch_chicks/start()
	var/turf/station = get_test_centre()
	var/turf/vault = get_vault_turf()
	fill(/mob/living/simple_animal/chick, vault, ANIMAL_CHILD_CAP)
	var/list/chick_family = typesof(/mob/living/simple_animal/chicken) | typesof(/mob/living/simple_animal/chick)
	TEST_ASSERT(animal_count[/mob/living/simple_animal/chick] < ANIMAL_CHILD_CAP * ANIMAL_WORLD_CAP_FACTOR, "The world is already at its chick cap.")
	TEST_ASSERT(!animal_cap_reached(chick_family, station), "A vault full of chicks stops chicks hatching on the station.")
	TEST_ASSERT(animal_cap_reached(chick_family, vault), "A vault full of chicks does not stop more hatching there.")
	var/chicks = animal_count[/mob/living/simple_animal/chick]
	animal_count[/mob/living/simple_animal/chick] = ANIMAL_CHILD_CAP * ANIMAL_WORLD_CAP_FACTOR
	var/world_full = animal_cap_reached(chick_family, station)
	animal_count[/mob/living/simple_animal/chick] = chicks
	TEST_ASSERT(world_full, "A world full of chicks does not stop them hatching on the station.")

#define RANCH_TEST_AI_TICKS 200
#define RANCH_TEST_HIT_TRIES 200
#define RANCH_TEST_EDITED_MIN_TEMP 0
#define RANCH_TEST_EDITED_HEALTH 666
#define RANCH_TEST_PAINT "#123456"

/datum/unit_test/ranch/var/list/ability_breeds = list(RANCH_BREED_SPICY, RANCH_BREED_CLUWNE, RANCH_BREED_ROBOT, RANCH_BREED_WIZARD, RANCH_BREED_MIME, RANCH_BREED_POWER_BLUE, RANCH_BREED_POWER_GOLD)

/datum/unit_test/ranch/proc/chicken_of_breed(breed_id, chicken_gender = FEMALE, turf/T)
	var/mob/living/simple_animal/chicken/C = allocate(/mob/living/simple_animal/chicken, T)
	C.gender = chicken_gender
	C.breed_id = breed_id
	C.apply_breed()
	return C

// The breed an egg-laying chicken of the given breed would lay after one tick (or the new breed, when it changes itself)
/datum/unit_test/ranch/proc/breed_after_tick(breed_id, chicken_gender, list/counts, happiness = 0, xp = 0)
	var/mob/living/simple_animal/chicken/C = chicken_of_breed(breed_id, chicken_gender)
	C.feed_counts = counts.Copy()
	C.happiness = happiness
	C.xp = xp
	C.ranch_tick(RANCH_MIN_TICK_MULT)
	return C.breed_id == breed_id ? C.egg_breed : C.breed_id

/datum/unit_test/ranch/ability_breeds_add_their_spells/start()
	get_ranch_breed(RANCH_BREED_WHITE)
	for(var/id in ability_breeds)
		var/datum/ranch_breed/B = ranch_breeds[id]
		TEST_ASSERT(B.spell_types.len, "Breed [id] has no spells.")
		var/mob/living/simple_animal/chicken/C = chicken_of_breed(id)
		for(var/spell_type in B.spell_types)
			var/spell/S = locate(spell_type) in C.spell_list
			TEST_ASSERT(S, "A [id] chicken did not get [spell_type].")
			if(S)
				TEST_ASSERT(!(S.spell_flags & NEEDSCLOTHES), "A [id] chicken needs robes for [spell_type].")
		C.breed_id = RANCH_BREED_WHITE
		C.apply_breed()
		TEST_ASSERT(!C.spell_list.len, "A chicken that left the [id] breed kept its spells.")

/datum/unit_test/ranch/wizard_tiers_follow_xp_and_a_hat_drops/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/mob/living/simple_animal/chicken/wizard = chicken_of_breed(RANCH_BREED_WIZARD, FEMALE, T)
	TEST_ASSERT(locate(/spell/targeted/projectile/magic_missile/ranch) in wizard.spell_list, "A new wizard chicken has no magic missile.")
	TEST_ASSERT(!(locate(/spell/targeted/ice_barrage) in wizard.spell_list), "A new wizard chicken already has the second tier.")
	var/obj/item/weapon/spacecash/first = allocate(/obj/item/weapon/spacecash, T, RANCH_WIZARD_TIER_TWO_XP)
	user.put_in_hands(first)
	wizard.attackby(first, user)
	TEST_ASSERT(first.gcDestroyed, "The wizard did not take the money.")
	TEST_ASSERT_EQUAL(wizard.xp, RANCH_WIZARD_TIER_TWO_XP, "Money did not become experience.")
	TEST_ASSERT(locate(/spell/targeted/ice_barrage) in wizard.spell_list, "The second tier did not unlock.")
	TEST_ASSERT(!(locate(/spell/targeted/projectile/dumbfire/fireball) in wizard.spell_list), "The third tier unlocked too early.")
	var/obj/item/weapon/spacecash/second = allocate(/obj/item/weapon/spacecash, T, RANCH_WIZARD_TIER_THREE_XP)
	user.put_in_hands(second)
	wizard.attackby(second, user)
	TEST_ASSERT(locate(/spell/targeted/projectile/dumbfire/fireball) in wizard.spell_list, "The third tier did not unlock.")
	var/mob/living/simple_animal/chick/chick = allocate(/mob/living/simple_animal/chick, T)
	chick.breed_id = RANCH_BREED_WIZARD
	chick.xp = RANCH_WIZARD_TIER_TWO_XP
	chick.apply_breed()
	TEST_ASSERT(!chick.spell_list.len, "A wizard chick has spells.")
	var/mob/living/simple_animal/chicken/grown = chick.grow_up()
	allocated += grown
	TEST_ASSERT(locate(/spell/targeted/ice_barrage) in grown.spell_list, "A grown chick with the experience does not get its tier.")
	wizard.death()
	var/obj/item/clothing/head/wizard/hat = locate() in T
	TEST_ASSERT(hat, "A dead wizard chicken dropped no hat.")
	allocated += hat

/datum/unit_test/ranch/special_eggs_come_from_the_right_breeds/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/golden = chicken_of_breed(RANCH_BREED_GOLDEN, FEMALE, T)
	var/obj/item/stack/ore/gold/nugget = golden.breed.make_egg(golden, T)
	allocated += nugget
	TEST_ASSERT(istype(nugget), "A golden hen did not lay gold.")
	var/mob/living/simple_animal/chicken/honk = chicken_of_breed(RANCH_BREED_HONK, FEMALE, T)
	var/obj/item/toy/waterballoon/balloon = honk.breed.make_egg(honk, T)
	allocated += balloon
	TEST_ASSERT(istype(balloon), "A honk hen did not lay a water balloon.")
	TEST_ASSERT(balloon.reagents.has_reagent(WATER, RANCH_BALLOON_WATER), "The honk hen's balloon is not filled with water.")
	var/mob/living/simple_animal/chicken/stone = chicken_of_breed(RANCH_BREED_STONE, FEMALE, T)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/cockatrice/cockatrice_egg = get_ranch_breed(RANCH_BREED_COCKATRICE).make_egg(stone, T)
	allocated += cockatrice_egg
	TEST_ASSERT(istype(cockatrice_egg), "A cockatrice-breed hen did not lay the cockatrice egg.")
	TEST_ASSERT_EQUAL(cockatrice_egg.ranch_breed, RANCH_BREED_COCKATRICE, "The cockatrice egg is not a ranch egg, so a rooster could not warm it.")

/datum/unit_test/ranch/dad_swap_makes_a_real_cockatrice_egg/start()
	var/turf/T = get_test_centre()
	var/obj/item/weapon/reagent_containers/food/snacks/egg/plain = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, T)
	plain.set_ranch_breed(RANCH_BREED_COCKATRICE, 0)
	TEST_ASSERT(plain.reagents.has_reagent(PETRITRICIN), "A converted cockatrice egg has no petritricin.")
	var/obj/item/weapon/reagent_containers/food/snacks/egg/cockatrice/real_type = /obj/item/weapon/reagent_containers/food/snacks/egg/cockatrice
	TEST_ASSERT_EQUAL(plain.name, initial(real_type.name), "A converted cockatrice egg kept the plain name.")
	plain.hatch()
	var/mob/living/simple_animal/hostile/retaliate/cockatrice/chick/baby = locate() in T
	TEST_ASSERT(baby, "A converted cockatrice egg did not hatch a cockatrice.")
	qdel(baby)

/datum/unit_test/ranch/special_hatch_combinations/start()
	var/obj/item/weapon/reagent_containers/food/snacks/egg/E = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg)
	var/list/combos = list(
		list(RANCH_BREED_CANDY, RANCH_BREED_SNOW, RANCH_BREED_POPSICLE),
		list(RANCH_BREED_SNOW, RANCH_BREED_CANDY, RANCH_BREED_POPSICLE),
		list(RANCH_BREED_SPACE, RANCH_BREED_TIME, RANCH_BREED_POWER_BLUE),
		list(RANCH_BREED_TIME, RANCH_BREED_SPACE, RANCH_BREED_POWER_GOLD),
	)
	for(var/list/combo in combos)
		E.set_ranch_breed(combo[2], 0)
		TEST_ASSERT_EQUAL(get_ranch_breed(combo[1]).special_hatch(E), combo[3], "A [combo[1]] father with a [combo[2]] egg did not give [combo[3]].")
	E.set_ranch_breed(RANCH_BREED_BROWN, 0)
	TEST_ASSERT_NULL(get_ranch_breed(RANCH_BREED_CANDY).special_hatch(E), "A candy rooster changed an egg it has no combination with.")

/datum/unit_test/ranch/unique_breeds_hatch_one_at_a_time_and_return/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/time_hen = spawn_adult_chicken(T, RANCH_BREED_TIME, FEMALE)
	allocated += time_hen
	var/obj/item/weapon/reagent_containers/food/snacks/egg/E = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, T)
	E.set_ranch_breed(RANCH_BREED_TIME, 0)
	E.hatch()
	TEST_ASSERT(!E.gcDestroyed, "A second time egg hatched while a time chicken lived.")
	TEST_ASSERT(!(locate(/mob/living/simple_animal/chick) in T), "A chick hatched next to a living unique chicken.")
	time_hen.name = "Tock"
	time_hen.real_name = "Tock"
	time_hen.named = TRUE
	time_hen.keep_name = TRUE
	time_hen.xp = RANCH_CIG_XP
	time_hen.death()
	TEST_ASSERT(time_hen.gcDestroyed, "The dead time chicken's body was left lying about.")
	var/mob/living/simple_animal/chicken/replacement
	for(var/mob/living/simple_animal/chicken/C in T)
		if(C != time_hen && C.stat != DEAD)
			replacement = C
	TEST_ASSERT(replacement, "A dead time chicken was not replaced.")
	if(replacement)
		allocated += replacement
		TEST_ASSERT_EQUAL(replacement.breed_id, RANCH_BREED_TIME, "The replacement is not a time chicken.")
		TEST_ASSERT(replacement.name == "Tock" && replacement.real_name == "Tock" && replacement.named && replacement.keep_name, "The replacement lost the name.")
		TEST_ASSERT_EQUAL(replacement.xp, RANCH_CIG_XP, "The replacement lost the experience.")

/datum/unit_test/ranch/power_chickens_pair_up_and_fall_together/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/time_rooster = spawn_adult_chicken(T, RANCH_BREED_TIME, MALE)
	allocated += time_rooster
	var/obj/item/weapon/reagent_containers/food/snacks/egg/E = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, T)
	E.set_ranch_breed(RANCH_BREED_SPACE, 0)
	E.set_ranch_breed(time_rooster.breed.special_hatch(E), 0)
	TEST_ASSERT_EQUAL(E.ranch_breed, RANCH_BREED_POWER_GOLD, "The time rooster did not turn the space egg gold.")
	E.hatch()
	var/mob/living/simple_animal/chick/power = locate() in T
	TEST_ASSERT(power, "The power egg did not hatch.")
	if(!power)
		return
	allocated += power
	TEST_ASSERT(time_rooster.gcDestroyed, "A time chicken lived on next to a power chicken.")
	TEST_ASSERT_EQUAL(power.gender, MALE, "The power chick is not a rooster.")
	var/mob/living/simple_animal/ranch/mate = power.partner
	TEST_ASSERT(mate, "The power rooster has no partner.")
	if(!mate)
		return
	allocated += mate
	TEST_ASSERT_EQUAL(mate.breed_id, RANCH_BREED_POWER_BLUE, "The partner is not of the other power line.")
	TEST_ASSERT_EQUAL(mate.partner, power, "The pair is not linked both ways.")
	var/mob/living/simple_animal/chicken/adult = power.grow_up()
	TEST_ASSERT(adult, "The power chick did not grow up.")
	if(!adult)
		return
	allocated += adult
	TEST_ASSERT_EQUAL(adult.partner, mate, "The grown power chicken lost its partner.")
	TEST_ASSERT_EQUAL(mate.partner, adult, "The partner lost the grown power chicken.")
	adult.death()
	TEST_ASSERT(mate.stat == DEAD, "The partner outlived the grown power chicken.")
	TEST_ASSERT_NULL(adult.partner, "A dead power chicken kept its partner.")
	var/eggs = 0
	for(var/obj/item/weapon/reagent_containers/food/snacks/egg/left in T)
		if(left != E && left.ranch_breed)
			eggs++
			allocated += left
	TEST_ASSERT_EQUAL(eggs, 2, "The pair did not each leave an egg.")

/datum/unit_test/ranch/partners_let_go_when_deleted/start()
	var/mob/living/simple_animal/chicken/first = spawn_adult_chicken(get_test_centre(), RANCH_BREED_POWER_BLUE, MALE)
	var/mob/living/simple_animal/chicken/second = spawn_adult_chicken(get_test_centre(), RANCH_BREED_POWER_GOLD, FEMALE)
	allocated += first
	allocated += second
	first.partner = second
	second.partner = first
	qdel(second)
	TEST_ASSERT_NULL(first.partner, "A deleted chicken stayed referenced as a partner.")

/datum/unit_test/ranch/honk_and_a_cigarette_make_a_mime_on_the_same_mob/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/mob/living/simple_animal/chicken/honker = chicken_of_breed(RANCH_BREED_HONK, MALE, T)
	TEST_ASSERT(!honker.spell_list.len, "A honk chicken has spells.")
	var/obj/item/clothing/mask/cigarette/cigarette = allocate(/obj/item/clothing/mask/cigarette, T)
	user.put_in_hands(cigarette)
	honker.attackby(cigarette, user)
	TEST_ASSERT(cigarette.gcDestroyed, "The honk chicken did not take the cigarette.")
	TEST_ASSERT_EQUAL(honker.xp, RANCH_CIG_XP, "The cigarette gave no experience.")
	honker.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT(!honker.gcDestroyed, "The honk chicken was replaced instead of changed.")
	TEST_ASSERT_EQUAL(honker.breed_id, RANCH_BREED_MIME, "The honk chicken did not become a mime.")
	TEST_ASSERT_EQUAL(honker.breed.id, RANCH_BREED_MIME, "The mime chicken does not use the mime breed.")
	TEST_ASSERT(locate(/spell/aoe_turf/conjure/forcewall/mime) in honker.spell_list, "The mime chicken has no wall spell.")

/datum/unit_test/ranch/incubator_catalysts_make_space_and_time_eggs/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/obj/machinery/egg_incubator/incubator = allocate(/obj/machinery/egg_incubator, T)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/E = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, incubator)
	var/obj/item/bluespace_crystal/crystal = allocate(/obj/item/bluespace_crystal, T)
	user.put_in_hands(crystal)
	incubator.attackby(crystal, user)
	TEST_ASSERT_EQUAL(E.ranch_breed, RANCH_BREED_SPACE, "A bluespace crystal did not make a space egg.")
	TEST_ASSERT(crystal.gcDestroyed, "The crystal was not used up.")
	var/obj/item/pocketwatch/luna_dial/dial = allocate(/obj/item/pocketwatch/luna_dial, T)
	user.put_in_hands(dial)
	incubator.attackby(dial, user)
	TEST_ASSERT_EQUAL(E.ranch_breed, RANCH_BREED_SPACE, "A Luna dial changed an egg that already had a breed of its own.")
	TEST_ASSERT(!dial.gcDestroyed, "The dial was used up on an egg that refused it.")
	E.set_ranch_breed(RANCH_BREED_COCKATRICE, 0)
	incubator.attackby(dial, user)
	TEST_ASSERT_EQUAL(E.ranch_breed, RANCH_BREED_COCKATRICE, "A Luna dial changed a cockatrice egg.")
	var/obj/item/weapon/reagent_containers/food/snacks/egg/white = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, incubator)
	white.set_ranch_breed(RANCH_BREED_WHITE, 0)
	incubator.attackby(dial, user)
	TEST_ASSERT_EQUAL(white.ranch_breed, RANCH_BREED_TIME, "A Luna dial did not make a time egg out of a white one.")
	TEST_ASSERT(dial.gcDestroyed, "The dial was not used up.")

/datum/unit_test/ranch/silkie_black_acts_once_when_it_turns_senior/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/young = chicken_of_breed(RANCH_BREED_SILKIE_BLACK, FEMALE, T)
	young.happiness = -RANCH_SENIOR_AGE_MAX
	young.age = RANCH_SENIOR_AGE_MIN + 1
	young.ranch_tick(RANCH_MIN_TICK_MULT)
	young.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT(young.is_senior, "The silkie_black hen did not turn senior.")
	var/ghosts = 0
	for(var/mob/living/simple_animal/chicken/C in T)
		if(C.breed_id == RANCH_BREED_GHOST)
			ghosts++
			allocated += C
	TEST_ASSERT_EQUAL(ghosts, 1, "A young senior silkie_black did not leave exactly one ghost chicken.")
	TEST_ASSERT(!(locate(/obj/item/weapon/reagent_containers/food/snacks/egg) in T), "A young senior silkie_black laid an egg.")
	var/mob/living/simple_animal/chicken/old = chicken_of_breed(RANCH_BREED_SILKIE_BLACK, FEMALE, T)
	old.happiness = -RANCH_SENIOR_AGE_MAX
	old.age = RANCH_DREAM_EGG_AGE
	old.ranch_tick(RANCH_MIN_TICK_MULT)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/dream = locate() in T
	TEST_ASSERT(dream, "An old senior silkie_black hen laid no egg.")
	if(dream)
		allocated += dream
		TEST_ASSERT_EQUAL(dream.ranch_breed, RANCH_BREED_DREAM, "The last egg is not a dream egg.")

// explosion() runs after its caller yields and would land in a later test, so this balloon breed goes off without the blast.
// It has no id, so it stays out of the registry.
/datum/ranch_breed/chicken/balloon/no_blast
	id = null

/datum/ranch_breed/chicken/balloon/no_blast/on_damage(mob/living/simple_animal/ranch/R, damage_type, amount)
	if(damage_type != BURN || amount <= 0)
		return
	R.gib(FALSE, FALSE)

// empulse() only acts after its caller yields too, so the static burst test stops at the calls that lead to it.
/datum/unit_test/ranch/balloon_goes_off_on_burns_only/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/balloon = chicken_of_breed(RANCH_BREED_BALLOON, FEMALE, T)
	balloon.breed = new /datum/ranch_breed/chicken/balloon/no_blast
	balloon.adjustBruteLoss(1)
	TEST_ASSERT(!balloon.gcDestroyed, "A balloon chicken went off from a brute hit.")
	balloon.adjustFireLoss(-1)
	TEST_ASSERT(!balloon.gcDestroyed, "A balloon chicken went off from being healed.")
	balloon.adjustFireLoss(1)
	TEST_ASSERT(balloon.gcDestroyed, "A balloon chicken did not go off from a burn.")

// empulse() only acts after its caller yields, so this stops at whether the spell can be aimed and cast
/datum/unit_test/ranch/chicken_emp_spell_can_be_cast_on_its_own_tile/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/robot = chicken_of_breed(RANCH_BREED_ROBOT, FEMALE, T)
	var/spell/aoe_turf/disable_tech/chicken/S = locate() in robot.spell_list
	TEST_ASSERT(S, "A robot chicken has no static burst.")
	var/list/aimed = list(S.ai_target(robot))
	TEST_ASSERT_EQUAL(aimed[1], T, "The static burst is not aimed at the chicken's own tile.")
	TEST_ASSERT(S.cast_check(FALSE, robot), "A robot chicken cannot cast its static burst.")
	TEST_ASSERT(S.is_valid_target(aimed[1], robot), "The static burst cannot be aimed at the chicken's own tile.")
	TEST_ASSERT(S.emp_heavy < 0 && S.emp_light > 0, "The static burst gives a heavy pulse.")

/datum/unit_test/ranch/spells_are_aimed_by_their_own_class/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/enemy = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/spell/single_spell = new /spell/targeted/equip_item/clown_mask
	var/spell/aoe_turf/ranged_area_spell = new /spell/aoe_turf/blink
	TEST_ASSERT_EQUAL(ranged_area_spell.ai_target(enemy), get_turf(enemy), "An area spell with range is not aimed at the enemy's tile.")
	var/mob/living/simple_animal/chicken/caster = chicken_of_breed(RANCH_BREED_ROBOT, FEMALE, T)
	var/spell/aoe_turf/self_centred = locate(/spell/aoe_turf/disable_tech/chicken) in caster.spell_list
	TEST_ASSERT_EQUAL(self_centred.ai_target(enemy), T, "A self-centred spell is not aimed at the caster's own tile.")
	qdel(ranged_area_spell)
	TEST_ASSERT_EQUAL(single_spell.ai_target(enemy), enemy, "A targeted spell is not aimed at the enemy.")
	qdel(single_spell)

/datum/unit_test/ranch/fighting_animals_cast_their_spells/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/enemy = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/mob/living/simple_animal/chicken/cluwne = chicken_of_breed(RANCH_BREED_CLUWNE, MALE, T)
	cluwne.shit_list.Add(enemy)
	for(var/spell/S in cluwne.breed_spells)
		S.charge_counter = S.charge_cooldown_max
	// The spell is picked with RANCH_ABILITY_CHANCE, so the goal runs until one cast happens
	for(var/i in 1 to RANCH_TEST_AI_TICKS)
		run_ai(cluwne)
		if(enemy.wear_mask)
			break
	TEST_ASSERT(istype(enemy.wear_mask, /obj/item/clothing/mask/gas/clown_hat), "A fighting cluwne never cast its clown mask.")

/datum/unit_test/ranch/grenade_roosters_serve_the_thrower/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/thrower = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/obj/item/weapon/grenade/spawnergrenade/chicken/grenade = allocate(/obj/item/weapon/grenade/spawnergrenade/chicken, T)
	grenade.prime(thrower)
	var/roosters = 0
	for(var/mob/living/simple_animal/chicken/C in mob_list)
		if(C.faction != "\ref[thrower]")
			continue
		roosters++
		allocated += C
		TEST_ASSERT_EQUAL(C.gender, MALE, "The grenade made a hen.")
		TEST_ASSERT(C.hyperaggressive, "A grenade rooster is not hyperaggressive.")
		TEST_ASSERT(thrower in C.friends, "A grenade rooster does not count the thrower as a friend.")
	TEST_ASSERT_EQUAL(roosters, RANCH_GRENADE_CHICKENS, "The grenade made the wrong number of roosters.")

/datum/unit_test/ranch/evolutions_are_reachable/start()
	var/list/table = list(
		list(RANCH_BREED_WHITE, FEMALE, list(RANCH_FLAG_SILKIE = RANCH_FEED_EVOLVE_THRESHOLD, RANCH_FLAG_SILKIE_BLACK = RANCH_FEED_EVOLVE_LOW), RANCH_BREED_SILKIE_BLACK),
		list(RANCH_BREED_WHITE, MALE, list(RANCH_FLAG_HONK = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_HONK),
		list(RANCH_BREED_WHITE, FEMALE, list(RANCH_FLAG_HONK = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_WHITE),
		list(RANCH_BREED_WHITE, FEMALE, list(RANCH_FLAG_GLASS = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_GLASS),
		list(RANCH_BREED_WHITE, MALE, list(RANCH_FLAG_GLASS = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_WHITE),
		list(RANCH_BREED_BROWN, FEMALE, list(RANCH_FLAG_SPICY = RANCH_FEED_EVOLVE_LOW), RANCH_BREED_SPICY),
		list(RANCH_BREED_BROWN, FEMALE, list(RANCH_FLAG_RAPTOR = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_RAPTOR),
		list(RANCH_BREED_PLANT, FEMALE, list(RANCH_FLAG_ROBOT = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_ROBOT),
		list(RANCH_BREED_SILKIE, FEMALE, list(RANCH_FLAG_SUGAR = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_CANDY),
		list(RANCH_BREED_SILKIE, FEMALE, list(RANCH_FLAG_PEAS = RANCH_FEED_EVOLVE_LOW), RANCH_BREED_PIGEON),
		list(RANCH_BREED_SILKIE_WHITE, FEMALE, list(RANCH_FLAG_FISH = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_SEA),
		list(RANCH_BREED_SILKIE_WHITE, FEMALE, list(RANCH_FLAG_SNOW = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_SNOW),
		list(RANCH_BREED_HONK, FEMALE, list(RANCH_FLAG_HYDROGEN = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_BALLOON),
		list(RANCH_BREED_GLASS, FEMALE, list(RANCH_FLAG_STONE = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_STONE),
		list(RANCH_BREED_GLASS, FEMALE, list(RANCH_FLAG_WIZARD = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_WIZARD),
		list(RANCH_BREED_GLASS, MALE, list(RANCH_FLAG_WIZARD = RANCH_FEED_EVOLVE_THRESHOLD), RANCH_BREED_GLASS),
		list(RANCH_BREED_STONE, FEMALE, list(RANCH_FLAG_LIZARD = RANCH_FEED_EVOLVE_LOW), RANCH_BREED_COCKATRICE),
	)
	for(var/list/row in table)
		var/result = breed_after_tick(row[1], row[2], row[3])
		TEST_ASSERT_EQUAL(result, row[4], "A [row[1]] [row[2]] chicken with [json_encode(row[3])] ended up [result], not [row[4]].")
	TEST_ASSERT_EQUAL(breed_after_tick(RANCH_BREED_HONK, FEMALE, list(), RANCH_CLUWNE_HAPPINESS - 1), RANCH_BREED_CLUWNE, "A miserable honk chicken did not become a cluwne.")
	TEST_ASSERT_EQUAL(breed_after_tick(RANCH_BREED_HONK, FEMALE, list(), 0, RANCH_CIG_XP), RANCH_BREED_MIME, "A honk chicken with experience did not become a mime.")

/datum/unit_test/ranch/cluwne_hatches_miserable_and_masks_the_bare_faced/start()
	var/turf/T = get_test_centre()
	var/obj/item/weapon/reagent_containers/food/snacks/egg/E = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, T)
	E.set_ranch_breed(RANCH_BREED_CLUWNE, 0)
	E.hatch()
	var/mob/living/simple_animal/chick/chick = locate() in T
	TEST_ASSERT(chick, "A cluwne egg did not hatch.")
	if(chick)
		allocated += chick
		TEST_ASSERT_EQUAL(chick.happiness, RANCH_CLUWNE_HAPPINESS, "A cluwne did not start out miserable.")
		TEST_ASSERT(chick.hyperaggressive && !chick.befriend_with_feed && !chick.befriend_with_pets, "A cluwne can be befriended or is not aggressive.")
	var/mob/living/simple_animal/chicken/cluwne = chicken_of_breed(RANCH_BREED_CLUWNE, FEMALE, T)
	var/spell/S = locate(/spell/targeted/equip_item/clown_mask) in cluwne.spell_list
	var/mob/living/carbon/human/bare = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/mob/living/carbon/human/masked = allocate(/mob/living/carbon/human, get_step(T, WEST))
	var/obj/item/clothing/mask/gas/mask = allocate(/obj/item/clothing/mask/gas, masked)
	masked.equip_to_slot(mask, slot_wear_mask)
	var/mob/living/carbon/human/far = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	S.perform(cluwne, TRUE, list(masked))
	S.perform(cluwne, TRUE, list(far))
	TEST_ASSERT_EQUAL(masked.wear_mask, mask, "The cluwne replaced a mask someone was wearing.")
	TEST_ASSERT_NULL(far.wear_mask, "The cluwne masked someone out of reach.")
	var/mob/living/simple_animal/corgi/dog = allocate(/mob/living/simple_animal/corgi, get_step(T, NORTH))
	S.perform(cluwne, TRUE, list(dog, bare))
	TEST_ASSERT(istype(bare.wear_mask, /obj/item/clothing/mask/gas/clown_hat), "The cluwne did not mask the bare-faced human.")
	TEST_ASSERT(bare.wear_mask.canremove, "The clown mask cannot be taken off.")

/datum/unit_test/ranch/brittle_breeds_shatter/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/glass = chicken_of_breed(RANCH_BREED_GLASS, FEMALE, T)
	glass.adjustBruteLoss(RANCH_GLASS_SHATTER_DAMAGE)
	TEST_ASSERT(glass.gcDestroyed, "A glass chicken survived a hit.")
	var/obj/item/weapon/shard/shard = locate() in T
	TEST_ASSERT(shard, "A glass chicken left no shards.")
	var/mob/living/simple_animal/chicken/stone = chicken_of_breed(RANCH_BREED_STONE, FEMALE, T)
	stone.adjustBruteLoss(RANCH_STONE_SHATTER_DAMAGE - 1)
	TEST_ASSERT(!stone.gcDestroyed && stone.stat != DEAD, "A stone chicken shattered from a light hit.")
	stone.adjustBruteLoss(RANCH_STONE_SHATTER_DAMAGE)
	TEST_ASSERT(stone.gcDestroyed, "A stone chicken survived a heavy hit.")
	TEST_ASSERT(locate(/obj/item/weapon/shard/plasma) in T, "A stone chicken left no plasma shards.")
	for(var/obj/item/weapon/shard/left in T)
		allocated += left

/datum/unit_test/ranch/breeds_carry_their_body_changes/start()
	var/mob/living/simple_animal/chicken/raptor_rooster = chicken_of_breed(RANCH_BREED_RAPTOR, MALE)
	var/mob/living/simple_animal/chicken/raptor_hen = chicken_of_breed(RANCH_BREED_RAPTOR, FEMALE)
	TEST_ASSERT(raptor_rooster.hyperaggressive && !raptor_hen.hyperaggressive, "Only raptor roosters should be hyperaggressive.")
	TEST_ASSERT(raptor_hen.hens_fight, "Raptor hens do not fight.")
	TEST_ASSERT(raptor_rooster.maxHealth > initial(raptor_rooster.maxHealth), "A raptor is no sturdier than a plain chicken.")
	var/mob/living/simple_animal/chicken/spicy = chicken_of_breed(RANCH_BREED_SPICY)
	var/health = spicy.health
	spicy.adjustFireLoss(health)
	TEST_ASSERT_EQUAL(spicy.health, health, "A spicy chicken took fire damage.")
	var/mob/living/simple_animal/chicken/snow = chicken_of_breed(RANCH_BREED_SNOW)
	TEST_ASSERT_EQUAL(snow.minbodytemp, 0, "A snow chicken can freeze.")
	var/mob/living/simple_animal/chicken/ghost = chicken_of_breed(RANCH_BREED_GHOST)
	TEST_ASSERT(ghost.immortal && ghost.hyperaggressive && ghost.alpha < initial(ghost.alpha), "A ghost chicken is not an immortal, aggressive, faint bird.")

/datum/unit_test/ranch/feeding_a_raptor_makes_a_friend/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/hand_feeder = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/mob/living/carbon/human/bag_feeder = allocate(/mob/living/carbon/human, get_step(T, WEST))
	var/mob/living/simple_animal/chicken/raptor = chicken_of_breed(RANCH_BREED_RAPTOR, MALE, T)
	raptor.shit_list.Add(hand_feeder)
	raptor.shit_list.Add(bag_feeder)
	for(var/i in 1 to RANCH_TEST_AI_TICKS)
		run_ai(raptor)
		if(hand_feeder.getBruteLoss() || bag_feeder.getBruteLoss())
			break
	TEST_ASSERT(hand_feeder.getBruteLoss() || bag_feeder.getBruteLoss(), "A raptor did not attack someone on its shit list.")
	var/obj/item/weapon/reagent_containers/food/snacks/grown/wheat/wheat = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/wheat, T)
	hand_feeder.put_in_hands(wheat)
	raptor.attackby(wheat, hand_feeder)
	var/obj/item/ranch_feed_bag/wheat/bag = allocate(/obj/item/ranch_feed_bag/wheat, T)
	bag.preattack(raptor, bag_feeder, TRUE)
	for(var/mob/living/carbon/human/feeder in list(hand_feeder, bag_feeder))
		TEST_ASSERT(feeder in raptor.friends, "A raptor did not befriend whoever fed it.")
		TEST_ASSERT(!(feeder in raptor.shit_list), "A raptor kept a grudge against whoever fed it.")
		feeder.adjustBruteLoss(-feeder.getBruteLoss())
	for(var/i in 1 to RANCH_TEST_AI_TICKS)
		run_ai(raptor)
	TEST_ASSERT(!hand_feeder.getBruteLoss() && !bag_feeder.getBruteLoss(), "A raptor attacked someone who had fed it.")

/datum/unit_test/ranch/raptor_blows_can_knock_people_down/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/mob/living/simple_animal/chicken/raptor = chicken_of_breed(RANCH_BREED_RAPTOR, MALE, T)
	for(var/i in 1 to RANCH_TEST_HIT_TRIES)
		raptor.breed.on_melee_hit(raptor, victim)
		if(victim.knockdown)
			break
	TEST_ASSERT(victim.knockdown, "A raptor never knocked anyone down.")

/datum/unit_test/ranch/glass_birds_only_brew_what_anyone_can_get/start()
	var/turf/T = get_test_centre()
	var/list/cases = list(
		list(list(CYANIDE = 5), WATER),
		list(list(CYANIDE = 5, SODIUM = 5), SODIUM),
		list(list(), WATER),
	)
	for(var/list/case in cases)
		var/obj/item/weapon/reagent_containers/food/snacks/egg/E = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, T)
		E.set_ranch_breed(RANCH_BREED_GLASS, 0)
		var/list/injected = case[1]
		for(var/reagent in injected)
			E.reagents.add_reagent(reagent, injected[reagent])
		E.hatch()
		var/mob/living/simple_animal/chick/chick = locate() in T
		TEST_ASSERT(chick, "A glass egg did not hatch.")
		if(!chick)
			continue
		allocated += chick
		TEST_ASSERT_EQUAL(chick.breed_reagent_id, case[2], "A glass chick brews [chick.breed_reagent_id] from an egg holding [json_encode(injected)].")
		var/datum/reagent/brewed = chemical_reagents_list[case[2]]
		TEST_ASSERT_EQUAL(chick.color, lowertext(brewed.color), "A glass chick is not tinted like what it brews.")
		var/mob/living/simple_animal/chicken/adult = chick.grow_up()
		allocated += adult
		TEST_ASSERT_EQUAL(adult.breed_reagent_id, case[2], "A grown glass chick lost what it brews.")
		TEST_ASSERT_EQUAL(adult.color, lowertext(brewed.color), "A grown glass chick lost its tint.")

/datum/unit_test/ranch/catalysts_only_work_on_chick_eggs/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/obj/machinery/egg_incubator/incubator = allocate(/obj/machinery/egg_incubator, T)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/vox/vox_egg = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg/vox, incubator)
	var/obj/item/bluespace_crystal/crystal = allocate(/obj/item/bluespace_crystal, T)
	user.put_in_hands(crystal)
	incubator.attackby(crystal, user)
	TEST_ASSERT_NULL(vox_egg.ranch_breed, "A bluespace crystal turned a vox egg into a chicken egg.")
	TEST_ASSERT(!crystal.gcDestroyed, "A crystal was used up on an egg that refused it.")

/datum/unit_test/ranch/chicks_get_no_adult_powers/start()
	var/mob/living/simple_animal/chick/spicy = allocate(/mob/living/simple_animal/chick)
	spicy.breed_id = RANCH_BREED_SPICY
	spicy.apply_breed()
	TEST_ASSERT(!spicy.spell_list.len, "A spicy chick breathes fire.")
	var/mob/living/simple_animal/chick/raptor = allocate(/mob/living/simple_animal/chick)
	raptor.breed_id = RANCH_BREED_RAPTOR
	raptor.apply_breed()
	TEST_ASSERT_EQUAL(raptor.melee_damage_upper, initial(raptor.melee_damage_upper), "A raptor chick claws like an adult.")
	TEST_ASSERT_EQUAL(raptor.maxHealth, initial(raptor.maxHealth), "A raptor chick is as sturdy as an adult.")
	var/mob/living/simple_animal/chicken/adult = raptor.grow_up()
	allocated += adult
	TEST_ASSERT(adult.melee_damage_upper > initial(adult.melee_damage_upper), "A grown raptor does not claw harder than a plain chicken.")

/datum/unit_test/ranch/a_new_breed_restores_what_the_old_one_changed/start()
	var/list/bodies = list(RANCH_BREED_RAPTOR, RANCH_BREED_SPICY, RANCH_BREED_CANDY, RANCH_BREED_SNOW, RANCH_BREED_GHOST, RANCH_BREED_POWER_BLUE, RANCH_BREED_GLASS)
	for(var/id in bodies)
		var/mob/living/simple_animal/chicken/C = allocate(/mob/living/simple_animal/chicken)
		var/list/before = list()
		for(var/body_var in ranch_body_vars)
			before[body_var] = C.vars[body_var]
		C.breed_id = id
		if(id == RANCH_BREED_GLASS)
			C.breed_reagent_id = WATER
		C.apply_breed()
		C.breed_id = RANCH_BREED_WHITE
		C.apply_breed()
		for(var/body_var in ranch_body_vars)
			TEST_ASSERT_EQUAL(C.vars[body_var], before[body_var], "A chicken that left [id] kept its changed [body_var].")

// Stands in for a chicken whose vars a map or an admin edited, which is done before New()
/mob/living/simple_animal/chicken/edited_test/New()
	minbodytemp = RANCH_TEST_EDITED_MIN_TEMP
	health = RANCH_TEST_EDITED_HEALTH
	..()

/datum/unit_test/ranch/edited_vars_survive_new_and_breed_changes/start()
	var/mob/living/simple_animal/chicken/edited_test/C = allocate(/mob/living/simple_animal/chicken/edited_test)
	TEST_ASSERT_EQUAL(C.minbodytemp, RANCH_TEST_EDITED_MIN_TEMP, "New() reset an edited body temperature.")
	TEST_ASSERT_EQUAL(C.health, RANCH_TEST_EDITED_HEALTH, "New() clamped an edited health.")
	C.color = RANCH_TEST_PAINT
	for(var/id in list(RANCH_BREED_SPICY, RANCH_BREED_SNOW, RANCH_BREED_HONK, RANCH_BREED_MIME, RANCH_BREED_RAPTOR, RANCH_BREED_WHITE))
		C.breed_id = id
		C.apply_breed()
		TEST_ASSERT_EQUAL(C.minbodytemp, RANCH_TEST_EDITED_MIN_TEMP, "Becoming [id] reset an edited body temperature.")
		TEST_ASSERT_EQUAL(C.color, RANCH_TEST_PAINT, "Becoming [id] washed off the paint.")
		if(id != RANCH_BREED_RAPTOR)
			TEST_ASSERT_EQUAL(C.health, id == RANCH_BREED_WHITE ? C.maxHealth : RANCH_TEST_EDITED_HEALTH, "Becoming [id] changed the health.")

/datum/unit_test/ranch/paint_put_on_after_a_breed_survives_a_breed_change/start()
	var/mob/living/simple_animal/chicken/C = allocate(/mob/living/simple_animal/chicken, get_test_centre())
	C.breed_id = RANCH_BREED_GLASS
	C.breed_reagent_id = WATER
	C.apply_breed()
	var/breed_colour = C.color
	C.color = RANCH_TEST_PAINT
	C.breed_id = RANCH_BREED_WHITE
	C.apply_breed()
	TEST_ASSERT_EQUAL(C.color, RANCH_TEST_PAINT, "A breed change washed off paint put on after the breed was set.")
	TEST_ASSERT(breed_colour != RANCH_TEST_PAINT, "The glass breed did not set its own colour.")

#define RANCH_TEST_SHEEP_HAPPY 100
#define RANCH_TEST_OVERFLOW 5
#define RANCH_TEST_SHEEP_COLOUR "brown"
#define RANCH_TEST_SECOND_COLOUR "#123456"

/datum/unit_test/ranch/proc/test_shepherd(turf/T)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	user.a_intent = I_HELP
	return user

// Two adult sheep of the given sexes next to each other, in the mood to pair
/datum/unit_test/ranch/proc/sheep_pair(turf/T, first_gender, second_gender, preference = RANCH_PREFERENCE_DIFF)
	var/list/pair = list()
	for(var/sex in list(first_gender, second_gender))
		var/mob/living/simple_animal/sheep/S = allocate(/mob/living/simple_animal/sheep, pair.len ? get_step(T, EAST) : T)
		S.gender = sex
		S.gender_preference = preference
		S.happiness = RANCH_TEST_SHEEP_HAPPY
		S.hunger = 0
		S.update_icon()
		pair.Add(S)
	return pair

/datum/unit_test/ranch/wirecutters_shear_a_sheep_once/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/sheep/sheep = allocate(/mob/living/simple_animal/sheep, T)
	sheep.colour = RANCH_TEST_SHEEP_COLOUR
	// do_after() sleeps, so shearing is done instantly here; the hold is tested on its own
	sheep.shear_time = 0
	var/mob/living/carbon/human/user = test_shepherd(get_step(T, EAST))
	var/obj/item/tool/wirecutters/cutters = allocate(/obj/item/tool/wirecutters, user)
	sheep.attackby(cutters, user)
	var/obj/item/stack/sheet/wool/wool = locate() in T
	TEST_ASSERT(wool, "Shearing dropped no wool.")
	TEST_ASSERT(!sheep.wool_grown, "A sheared sheep still has its fleece.")
	TEST_ASSERT(findtext(sheep.icon_state, "-shorn"), "A sheared sheep does not look shorn.")
	if(wool)
		TEST_ASSERT_EQUAL(wool.amount, RANCH_WOOL_PER_SHEAR, "A shear gave the wrong amount of wool.")
		TEST_ASSERT_EQUAL(uppertext(wool.color), uppertext(ranch_sheep_colours[RANCH_TEST_SHEEP_COLOUR]), "The wool does not match the sheep.")
		sheep.attackby(cutters, user)
		TEST_ASSERT_EQUAL(wool.amount, RANCH_WOOL_PER_SHEAR, "A shorn sheep gave wool again.")
		qdel(wool)

/datum/unit_test/ranch/harm_intent_does_not_shear/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/sheep/sheep = allocate(/mob/living/simple_animal/sheep, T)
	// do_after() sleeps, so shearing is done instantly here; the hold is tested on its own
	sheep.shear_time = 0
	var/mob/living/carbon/human/user = test_shepherd(get_step(T, EAST))
	user.a_intent = I_HURT
	var/obj/item/tool/wirecutters/cutters = allocate(/obj/item/tool/wirecutters, user)
	sheep.attackby(cutters, user)
	TEST_ASSERT(sheep.wool_grown, "Hitting a sheep with cutters sheared it.")

/datum/unit_test/ranch/wool_grows_back_when_the_time_comes/start()
	var/mob/living/simple_animal/sheep/sheep = allocate(/mob/living/simple_animal/sheep)
	sheep.wool_grown = FALSE
	sheep.wool_counter = 0
	sheep.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT(!sheep.wool_grown, "The fleece grew back right after shearing.")
	sheep.wool_counter = RANCH_WOOL_MAX_COUNT - RANCH_MIN_TICK_MULT
	sheep.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT(sheep.wool_grown, "The fleece never grew back.")
	TEST_ASSERT(!findtext(sheep.icon_state, "-shorn"), "A sheep with fleece looks shorn.")

/datum/unit_test/ranch/spinning_wheel_spins_wool_and_flax_apart/start()
	var/turf/T = get_test_centre()
	var/obj/structure/spinning_wheel/wheel = allocate(/obj/structure/spinning_wheel, T)
	var/mob/living/carbon/human/user = test_shepherd(get_step(T, EAST))
	var/obj/item/stack/sheet/wool/wool = allocate(/obj/item/stack/sheet/wool, user)
	wool.color = RANCH_TEST_SECOND_COLOUR
	user.put_in_hands(wool)
	wheel.attackby(wool, user)
	TEST_ASSERT_EQUAL(wheel.remaining_cloth_to_spin, YARN_PER_WOOL, "Wool did not go on the wheel.")
	var/obj/item/weapon/reagent_containers/food/snacks/grown/flax/flax = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/flax, user)
	user.put_in_hands(flax)
	wheel.attackby(flax, user)
	TEST_ASSERT(!flax.gcDestroyed && wheel.remaining_cloth_to_spin == YARN_PER_WOOL, "Flax went onto a wheel loaded with wool.")
	var/obj/item/stack/sheet/wool/other_wool = allocate(/obj/item/stack/sheet/wool, user)
	user.put_in_hands(other_wool)
	wheel.attackby(other_wool, user)
	TEST_ASSERT(!other_wool.gcDestroyed && wheel.remaining_cloth_to_spin == YARN_PER_WOOL, "Wool of another colour went onto the wheel.")
	for(var/i in 1 to YARN_PER_WOOL)
		wheel.spawn_cloth(user)
	var/yarn_lengths = 0
	for(var/obj/item/stack/sheet/cloth/yarn/yarn in T)
		yarn_lengths += yarn.amount
		TEST_ASSERT_EQUAL(yarn.color, RANCH_TEST_SECOND_COLOUR, "The yarn lost the colour of the wool.")
		qdel(yarn)
	TEST_ASSERT_EQUAL(yarn_lengths, YARN_PER_WOOL, "The wheel spun the wrong amount of yarn.")

	user.put_in_hands(flax)
	wheel.attackby(flax, user)
	TEST_ASSERT_EQUAL(wheel.remaining_cloth_to_spin, CLOTH_PER_FLAX, "Flax no longer goes on the wheel once it is empty.")
	for(var/i in 1 to CLOTH_PER_FLAX)
		wheel.spawn_cloth(user)
	var/cloth_lengths = 0
	for(var/obj/item/stack/sheet/cloth/cloth in T)
		TEST_ASSERT_EQUAL(cloth.type, /obj/item/stack/sheet/cloth, "Flax made something other than plain cloth.")
		cloth_lengths += cloth.amount
		qdel(cloth)
	TEST_ASSERT_EQUAL(cloth_lengths, CLOTH_PER_FLAX, "The wheel spun the wrong amount of cloth.")

/datum/unit_test/ranch/yarn_only_knits_inside_needles/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/user = test_shepherd(T)
	var/obj/item/stack/sheet/cloth/yarn/yarn = allocate(/obj/item/stack/sheet/cloth/yarn, T)
	yarn.list_recipes(user)
	TEST_ASSERT(!yarn.recipes, "Yarn offered recipes outside needles and machines.")
	var/obj/item/knitting_needles/needles = allocate(/obj/item/knitting_needles, T)
	needles.stored_cloth = yarn
	yarn.forceMove(needles)
	yarn.list_recipes(user)
	TEST_ASSERT_EQUAL(yarn.recipes, yarn_recipes_with_tool, "Yarn in needles did not list the yarn recipes.")
	for(var/datum/stack_recipe/R in yarn.recipes)
		TEST_ASSERT(!(R in cloth_recipes_with_tool) && !(R in cloth_recipes_by_hand), "Yarn offered the cloth recipe [R.title].")
	var/obj/item/stack/sheet/cloth/cloth = allocate(/obj/item/stack/sheet/cloth, T)
	cloth.forceMove(needles)
	cloth.list_recipes(user)
	TEST_ASSERT(locate(/datum/stack_recipe/cloth) in cloth.recipes, "Cloth in needles lost its recipes.")
	cloth.forceMove(T)

/datum/unit_test/ranch/knitted_things_take_the_yarn_colour/start()
	var/turf/T = get_test_centre()
	var/obj/item/stack/sheet/cloth/yarn/yarn = allocate(/obj/item/stack/sheet/cloth/yarn, T)
	yarn.color = RANCH_TEST_SECOND_COLOUR
	var/made = 0
	for(var/datum/stack_recipe/cloth/R in yarn_recipes_with_tool)
		var/obj/item/product = allocate(R.result_type, T)
		R.finish_building(null, yarn, product)
		TEST_ASSERT_EQUAL(product.color, yarn.color, "[R.title] did not take the colour of the yarn.")
		made++
	TEST_ASSERT(made, "There are no yarn recipes.")
	var/datum/stack_recipe/cloth/scarf = locate() in yarn_recipes_with_tool
	TEST_ASSERT(ispath(scarf.result_type, /obj/item/clothing/mask/scarf/linen/wool), "The first yarn recipe is not the wool scarf.")

/datum/unit_test/ranch/yarn_stacks_with_yarn_of_its_colour/start()
	var/obj/item/stack/sheet/cloth/yarn/yarn = allocate(/obj/item/stack/sheet/cloth/yarn)
	var/obj/item/stack/sheet/cloth/yarn/same = allocate(/obj/item/stack/sheet/cloth/yarn)
	var/obj/item/stack/sheet/cloth/yarn/dyed = allocate(/obj/item/stack/sheet/cloth/yarn)
	var/obj/item/stack/sheet/cloth/cloth = allocate(/obj/item/stack/sheet/cloth)
	dyed.color = RANCH_TEST_SECOND_COLOUR
	TEST_ASSERT(yarn.can_stack_with(same), "Yarn does not stack with yarn of its colour.")
	TEST_ASSERT(yarn.can_stack_with(/obj/item/stack/sheet/cloth/yarn), "Yarn does not stack with a new stack of yarn.")
	TEST_ASSERT(!yarn.can_stack_with(dyed), "Yarn stacks with yarn of another colour.")
	TEST_ASSERT(!dyed.can_stack_with(/obj/item/stack/sheet/cloth/yarn), "Dyed yarn stacks with a new stack of yarn.")
	TEST_ASSERT(!yarn.can_stack_with(cloth), "Yarn stacks with cloth.")
	TEST_ASSERT(cloth.can_stack_with(/obj/item/stack/sheet/cloth), "Linen no longer stacks with a new stack of cloth.")

/datum/unit_test/ranch/sheep_pair_up_and_have_lambs/start()
	var/turf/T = get_test_centre()
	var/list/pair = sheep_pair(T, FEMALE, MALE)
	var/mob/living/simple_animal/sheep/ewe = pair[1]
	var/mob/living/simple_animal/sheep/ram = pair[2]
	ewe.ranch_goal()
	TEST_ASSERT_EQUAL(ewe.pair_target, ram, "The ewe did not walk up to the ram.")
	ewe.ranch_goal()
	TEST_ASSERT(ewe.mate == ram && ram.mate == ewe, "The sheep did not bond.")
	ewe.happiness = RANCH_TEST_SHEEP_HAPPY
	ram.happiness = RANCH_TEST_SHEEP_HAPPY
	ewe.busy_until = 0
	ram.busy_until = 0
	ewe.ranch_goal()
	TEST_ASSERT_EQUAL(ewe.pair_kind, RANCH_PAIR_BIRTH, "The bonded sheep did not try for a lamb.")
	ewe.ranch_goal()
	var/mob/living/simple_animal/lamb/lamb = locate() in T
	if(!lamb)
		lamb = locate() in get_step(T, EAST)
	TEST_ASSERT(lamb, "The pair had no lamb.")
	if(!lamb)
		return
	TEST_ASSERT(lamb.parent == ewe && ewe.baby == lamb && ram.baby == lamb, "The lamb is not tied to its parents.")
	TEST_ASSERT(lamb.colour == ewe.colour || lamb.colour == ram.colour, "The lamb has neither parent's colour.")
	TEST_ASSERT(ewe.next_child_time > world.time && ram.next_child_time > world.time, "The parents can have another lamb at once.")
	qdel(lamb)

/datum/unit_test/ranch/sheep_only_pair_as_they_like/start()
	var/turf/T = get_test_centre()
	var/list/pair = sheep_pair(T, FEMALE, FEMALE)
	var/mob/living/simple_animal/sheep/first = pair[1]
	var/mob/living/simple_animal/sheep/second = pair[2]
	TEST_ASSERT(!first.can_pair_with(second), "Two ewes who like rams paired.")
	first.gender_preference = RANCH_PREFERENCE_SAME
	TEST_ASSERT(!first.can_pair_with(second), "A ewe who likes ewes paired with one who does not.")
	second.gender_preference = RANCH_PREFERENCE_SAME
	TEST_ASSERT(first.can_pair_with(second), "Two ewes who like ewes did not pair.")
	first.gender_preference = 0
	TEST_ASSERT(!first.can_pair_with(second), "A sheep with no interest paired.")

/datum/unit_test/ranch/senior_sheep_do_not_pair_or_lamb/start()
	var/turf/T = get_test_centre()
	var/list/pair = sheep_pair(T, FEMALE, MALE)
	var/mob/living/simple_animal/sheep/ewe = pair[1]
	var/mob/living/simple_animal/sheep/ram = pair[2]
	ewe.is_senior = TRUE
	TEST_ASSERT(!ewe.ranch_goal() && !ewe.pair_target, "A senior ewe went looking for a mate.")
	TEST_ASSERT(!ram.can_pair_with(ewe), "A ram would pair with a senior ewe.")
	TEST_ASSERT(!ewe.ready_to_bond(), "A senior ewe agreed to bond.")
	ewe.is_senior = FALSE
	ewe.ranch_goal()
	ewe.ranch_goal()
	TEST_ASSERT(ewe.mate == ram && ram.mate == ewe, "The sheep did not bond.")
	ewe.busy_until = 0
	ram.busy_until = 0
	ram.is_senior = TRUE
	ewe.ranch_goal()
	TEST_ASSERT(!ewe.mate && !ram.mate, "A bond with a senior ram did not end on both sides.")
	TEST_ASSERT(!(locate(/mob/living/simple_animal/lamb) in T) && !(locate(/mob/living/simple_animal/lamb) in get_step(T, EAST)), "A senior ram's partner had a lamb.")

/datum/unit_test/ranch/a_sheep_turning_senior_ends_its_bond/start()
	var/list/pair = sheep_pair(get_test_centre(), FEMALE, MALE)
	var/mob/living/simple_animal/sheep/ewe = pair[1]
	var/mob/living/simple_animal/sheep/ram = pair[2]
	ewe.ranch_goal()
	ewe.ranch_goal()
	TEST_ASSERT(ewe.mate == ram && ram.mate == ewe, "The sheep did not bond.")
	ewe.is_senior = TRUE
	ewe.ranch_goal()
	TEST_ASSERT(!ewe.mate && !ram.mate, "A senior ewe kept her bond.")
	TEST_ASSERT(!ewe.pair_target && !ram.pair_target, "A senior ewe left a pairing pending.")

/datum/unit_test/ranch/golden_favourite_feed_is_gold/start()
	var/datum/ranch_breed/golden = get_ranch_breed(RANCH_BREED_GOLDEN)
	var/datum/ranch_feed/feed = ranch_feed_from_item(allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/goldapple))
	TEST_ASSERT(golden.favorite_flag in feed.flags, "Gold apples are not the golden breed's favourite feed.")

/datum/unit_test/ranch/sheep_births_respect_the_cap/start()
	var/turf/T = get_test_centre()
	var/list/pair = sheep_pair(T, FEMALE, MALE)
	var/mob/living/simple_animal/sheep/ewe = pair[1]
	var/mob/living/simple_animal/sheep/ram = pair[2]
	ewe.mate = ram
	ram.mate = ewe
	var/world_cap = ANIMAL_CHILD_CAP * ANIMAL_WORLD_CAP_FACTOR
	var/sheep_count = animal_count[/mob/living/simple_animal/sheep]
	animal_count[/mob/living/simple_animal/sheep] = world_cap
	ewe.ranch_goal()
	var/started_when_full = ewe.pair_target
	ewe.busy_until = 0
	ewe.pair_target = ram
	ewe.pair_kind = RANCH_PAIR_BIRTH
	ewe.ranch_goal()
	var/lamb_when_full = locate(/mob/living/simple_animal/lamb) in T
	animal_count[/mob/living/simple_animal/sheep] = sheep_count
	TEST_ASSERT(!started_when_full, "A full population still started a birth.")
	TEST_ASSERT(!lamb_when_full, "A lamb was born into a full population.")
	TEST_ASSERT(!ewe.baby && !ram.baby, "The parents think they have a baby that was never born.")

/datum/unit_test/ranch/lambs_grow_up_keeping_their_colour/start()
	var/mob/living/simple_animal/lamb/lamb = allocate(/mob/living/simple_animal/lamb)
	lamb.colour = RANCH_TEST_SHEEP_COLOUR
	lamb.gender = FEMALE
	lamb.update_icon()
	TEST_ASSERT(findtext(lamb.icon_state, RANCH_TEST_SHEEP_COLOUR), "The lamb does not look the colour it is.")
	var/mob/living/simple_animal/sheep/adult = lamb.grow_up()
	TEST_ASSERT(istype(adult), "The lamb did not grow into a sheep.")
	if(!istype(adult))
		return
	TEST_ASSERT_EQUAL(adult.colour, RANCH_TEST_SHEEP_COLOUR, "The grown sheep changed colour.")
	TEST_ASSERT(findtext(adult.icon_state, RANCH_TEST_SHEEP_COLOUR), "The grown sheep does not look the colour it is.")
	TEST_ASSERT_EQUAL(adult.gender, FEMALE, "The grown sheep changed sex.")
	TEST_ASSERT(adult.wool_grown, "A grown sheep has no fleece.")
	qdel(adult)

/datum/unit_test/ranch/every_sheep_look_exists/start()
	for(var/colour in ranch_sheep_colours)
		for(var/state in list("lamb", "lamb-dead", "ewe", "ewe-shorn", "ewe-dead", "ram", "ram-shorn", "ram-dead"))
			TEST_ASSERT(has_icon('goon/icons/mob/ranch/sheep.dmi', "sheep-[colour]-[state]"), "The [colour] sheep has no [state] look.")

/datum/unit_test/ranch/sheep_refuse_meat/start()
	var/mob/living/simple_animal/sheep/sheep = allocate(/mob/living/simple_animal/sheep)
	for(var/meat_type in list(/obj/item/weapon/reagent_containers/food/snacks/meat/rawchicken, /obj/item/weapon/reagent_containers/food/snacks/meat/carpmeat))
		var/obj/item/meat = allocate(meat_type)
		sheep.hunger = RANCH_HUNGER_MAX
		sheep.happiness = RANCH_TEST_SHEEP_HAPPY
		sheep.eat_feed(ranch_feed_from_item(meat))
		TEST_ASSERT_EQUAL(sheep.hunger, RANCH_HUNGER_MAX, "A sheep got less hungry from [meat.name].")
		TEST_ASSERT(sheep.happiness < RANCH_TEST_SHEEP_HAPPY, "A sheep was glad to be fed [meat.name].")
	var/obj/item/weapon/reagent_containers/food/snacks/grown/wheat/wheat = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/wheat)
	sheep.hunger = RANCH_HUNGER_MAX
	sheep.eat_feed(ranch_feed_from_item(wheat))
	TEST_ASSERT(sheep.hunger < RANCH_HUNGER_MAX, "A sheep would not eat wheat.")

/datum/unit_test/ranch/sheep_gossip_reaches_the_family/start()
	var/turf/T = get_test_centre()
	var/list/pair = sheep_pair(T, FEMALE, MALE)
	var/mob/living/simple_animal/sheep/ewe = pair[1]
	var/mob/living/simple_animal/sheep/ram = pair[2]
	var/mob/living/carbon/human/bully = test_shepherd(get_step(T, NORTH))
	var/obj/structure/closet/closet = allocate(/obj/structure/closet, get_step(T, SOUTH))
	ewe.mate = ram
	ram.forceMove(closet)
	ewe.gossip(bully)
	TEST_ASSERT(bully in ram.shit_list, "A mate out of sight did not hear about the attacker.")
	ewe.gossip(ram)
	TEST_ASSERT(!(ram in ewe.shit_list), "A sheep turned on its own mate.")

/datum/unit_test/ranch/sheep_crate_holds_a_ewe_and_a_ram_and_ignores_the_cap/start()
	var/turf/T = get_test_centre()
	var/obj/structure/largecrate/lamb/crate = allocate(/obj/structure/largecrate/lamb, T)
	var/mob/living/carbon/human/user = test_shepherd(get_step(T, EAST))
	var/obj/item/tool/crowbar/crowbar = allocate(/obj/item/tool/crowbar, user)
	var/world_cap = ANIMAL_CHILD_CAP * ANIMAL_WORLD_CAP_FACTOR
	var/lambs_before = animal_count[/mob/living/simple_animal/lamb]
	animal_count[/mob/living/simple_animal/lamb] = world_cap
	crate.attackby(crowbar, user)
	animal_count[/mob/living/simple_animal/lamb] = lambs_before
	var/ewes = 0
	var/rams = 0
	for(var/mob/living/simple_animal/lamb/lamb in T)
		if(lamb.gender == FEMALE)
			ewes++
		else if(lamb.gender == MALE)
			rams++
		qdel(lamb)
	for(var/obj/item/stack/sheet/wood/planks in T)
		qdel(planks)
	TEST_ASSERT_EQUAL(ewes, 1, "The sheep crate did not hold exactly one ewe lamb.")
	TEST_ASSERT_EQUAL(rams, 1, "The sheep crate did not hold exactly one ram lamb.")

/datum/unit_test/ranch/a_sheep_being_sheared_is_held_still/start()
	var/mob/living/simple_animal/sheep/sheep = allocate(/mob/living/simple_animal/sheep)
	sheep.busy_until = world.time + RANCH_SHEAR_TIME
	sheep.stop_automated_movement = FALSE
	run_ai(sheep)
	TEST_ASSERT(sheep.stop_automated_movement, "A sheep held for shearing was left free to wander.")

// Overflow goes through remove_cloth(), which splits a stack above the normal maximum off into a new one
/datum/unit_test/ranch/sewing_machine_overflow_keeps_the_kind_and_colour/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/user = test_shepherd(get_step(T, EAST))
	for(var/stack_type in list(/obj/item/stack/sheet/cloth/yarn, /obj/item/stack/sheet/cloth))
		var/obj/obj_machine = allocate(/obj/machinery/sewing_machine, T)
		var/obj/machinery/sewing_machine/machine = obj_machine
		var/obj/item/stack/sheet/cloth/roll = allocate(stack_type, machine)
		roll.color = RANCH_TEST_SECOND_COLOUR
		roll.set_amount(MAX_SHEET_STACK_AMOUNT + RANCH_TEST_OVERFLOW)
		machine.stored_cloth = roll
		machine.remove_cloth(user)
		var/found = FALSE
		for(var/obj/item/stack/sheet/cloth/extra in user.loc)
			if(extra == roll)
				continue
			found = TRUE
			TEST_ASSERT_EQUAL(extra.type, stack_type, "The overflow of [stack_type] became [extra.type].")
			TEST_ASSERT_EQUAL(extra.color, RANCH_TEST_SECOND_COLOUR, "The overflow of [stack_type] lost its colour.")
			TEST_ASSERT_EQUAL(extra.amount, RANCH_TEST_OVERFLOW, "The overflow of [stack_type] is the wrong size.")
			qdel(extra)
		TEST_ASSERT(found, "A full stack of [stack_type] left no overflow.")

/datum/unit_test/ranch/needles_holding_cloth_do_not_merge_yarn_into_it/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/user = test_shepherd(get_step(T, EAST))
	var/obj/item/knitting_needles/needles = allocate(/obj/item/knitting_needles, user)
	var/obj/item/stack/sheet/cloth/cloth = allocate(/obj/item/stack/sheet/cloth, needles)
	var/obj/item/stack/sheet/cloth/yarn/yarn = allocate(/obj/item/stack/sheet/cloth/yarn, user)
	needles.stored_cloth = cloth
	yarn.color = cloth.color
	user.put_in_hands(yarn)
	needles.attackby(yarn, user)
	TEST_ASSERT_EQUAL(cloth.amount, 1, "Yarn was merged into cloth.")
	TEST_ASSERT_EQUAL(needles.stored_cloth, yarn, "The needles did not swap the cloth for yarn of the same colour.")
	TEST_ASSERT(!yarn.gcDestroyed, "The yarn vanished into the needles.")

#define RANCH_TEST_DAMAGE 30
#define RANCH_TEST_EGG_TICKS 3
#define RANCH_TEST_HOP_LIMIT 3
#define RANCH_TEST_LIFE_LIMIT 40
#define RANCH_TEST_KNOCKDOWN_LIMIT 2
#define RANCH_TEST_GLOOM 100
#define RANCH_TEST_CHICK_DESC "A chick with a story."
#define RANCH_TEST_HEAL 10
#define RANCH_TEST_DOSE 10

/datum/unit_test/ranch/var/list/plain_egg_breeds = list(
	RANCH_BREED_WHITE, RANCH_BREED_BROWN, RANCH_BREED_GOLDEN, RANCH_BREED_SILKIE, RANCH_BREED_SILKIE_BLACK, RANCH_BREED_SILKIE_WHITE, RANCH_BREED_HONK, RANCH_BREED_CLUWNE,
	RANCH_BREED_RAPTOR, RANCH_BREED_PIGEON, RANCH_BREED_PET, RANCH_BREED_ONAGADORI, RANCH_BREED_GLASS, RANCH_BREED_STONE, RANCH_BREED_COCKATRICE,
)

/datum/unit_test/ranch/var/list/egg_effect_reagents = list(
	RANCH_EGG_SPICY, RANCH_EGG_PLANT, RANCH_EGG_ROBOT, RANCH_EGG_PURPLE, RANCH_EGG_DREAM, RANCH_EGG_POPSICLE, RANCH_EGG_WIZARD,
	RANCH_EGG_GHOST, RANCH_EGG_KNIGHT, RANCH_EGG_MIME, RANCH_EGG_TIME, RANCH_EGG_SPACE, RANCH_EGG_POWER,
)

/datum/unit_test/ranch/proc/start_egg_effect(mob/living/carbon/human/H, reagent_id)
	H.reagents.add_reagent(reagent_id, RANCH_EGG_REAGENT_AMOUNT)
	var/datum/reagent/ranch_egg/R = H.reagents.get_reagent(reagent_id)
	R.on_mob_life(H)
	return R

// Lets an effect that has already started run for the given number of ticks
/datum/unit_test/ranch/proc/run_egg_effect(mob/living/carbon/human/H, datum/reagent/ranch_egg/R, ticks)
	for(var/i in 1 to ticks)
		R.on_mob_life(H)

/datum/unit_test/ranch/every_breed_egg_carries_its_reagents/start()
	for(var/id in all_breeds)
		var/datum/ranch_breed/B = get_ranch_breed(id)
		var/obj/item/weapon/reagent_containers/food/snacks/egg/E = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg)
		E.set_ranch_breed(id, 0)
		if(id in plain_egg_breeds)
			TEST_ASSERT(!B.egg_reagents.len, "Breed [id] should lay plain eggs.")
		else
			TEST_ASSERT(B.egg_reagents.len, "Breed [id] has no egg reagent.")
		for(var/reagent_id in B.egg_reagents)
			TEST_ASSERT(chemical_reagents_list[reagent_id], "Breed [id] names the unknown reagent [reagent_id].")
			TEST_ASSERT(E.reagents.has_reagent(reagent_id, B.egg_reagents[reagent_id]), "The [id] egg has no [reagent_id].")

/datum/unit_test/ranch/changing_the_breed_swaps_the_egg_reagents/start()
	var/obj/item/weapon/reagent_containers/food/snacks/egg/E = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg)
	E.set_ranch_breed(RANCH_BREED_SPICY, 0)
	E.set_ranch_breed(RANCH_BREED_POPSICLE, 0)
	TEST_ASSERT(!E.reagents.has_reagent(CAPSAICIN), "The spicy reagents stayed after the breed changed.")
	TEST_ASSERT(E.reagents.has_reagent(RANCH_EGG_POPSICLE), "The popsicle egg has no popsicle reagent.")
	E.set_ranch_breed(RANCH_BREED_WHITE, 0)
	TEST_ASSERT(!E.reagents.has_reagent(RANCH_EGG_POPSICLE) && !E.reagents.has_reagent(FROSTOIL), "A white egg kept the popsicle reagents.")
	TEST_ASSERT(E.reagents.has_reagent(EGG_YOLK), "Changing the breed removed the yolk.")

/datum/unit_test/ranch/a_cooked_dish_keeps_the_egg_reagent/start()
	var/obj/item/weapon/storage/box/pot = allocate(/obj/item/weapon/storage/box)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/E = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, pot)
	E.set_ranch_breed(RANCH_BREED_KNIGHT, 0)
	var/datum/recipe/donut/recipe = new
	var/obj/dish = recipe.make_food(pot)
	TEST_ASSERT(dish, "The recipe made no dish.")
	if(!dish)
		return
	TEST_ASSERT(dish.reagents.has_reagent(RANCH_EGG_KNIGHT), "The dish lost the egg's reagent.")
	qdel(dish)

/datum/unit_test/ranch/egg_effect_ends_once_and_only_when_the_reagent_goes/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	H.adjustBruteLoss(RANCH_TEST_DAMAGE)
	var/datum/reagent/ranch_egg/R = start_egg_effect(H, RANCH_EGG_DREAM)
	TEST_ASSERT_EQUAL(H.getBruteLoss(), RANCH_TEST_DAMAGE, "The dream effect healed before it ended.")
	TEST_ASSERT(H.sleeping, "The dream egg did not put the eater to sleep.")
	run_egg_effect(H, R, RANCH_EGG_MIN_TICKS)
	H.reagents.del_reagent(RANCH_EGG_DREAM)
	var/healed = H.getBruteLoss()
	TEST_ASSERT(healed < RANCH_TEST_DAMAGE, "The dream effect did not heal at its end.")
	R.reagent_deleted()
	TEST_ASSERT_EQUAL(H.getBruteLoss(), healed, "The end of the dream effect fired twice.")

/datum/unit_test/ranch/egg_effect_closing_pays_nothing_after_a_purge_right_away/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	H.adjustBruteLoss(RANCH_TEST_DAMAGE)
	start_egg_effect(H, RANCH_EGG_DREAM)
	H.reagents.del_reagent(RANCH_EGG_DREAM)
	TEST_ASSERT_EQUAL(H.getBruteLoss(), RANCH_TEST_DAMAGE, "A purge right after eating still paid the closing heal.")
	TEST_ASSERT(!H.sleeping, "The eater was left asleep by a purged dream egg.")

/datum/unit_test/ranch/egg_effect_ends_and_pays_when_it_runs_out_on_its_own/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	H.adjustBruteLoss(RANCH_TEST_DAMAGE)
	H.reagents.add_reagent(RANCH_EGG_DREAM, RANCH_EGG_REAGENT_AMOUNT)
	var/datum/reagent/ranch_egg/R = H.reagents.get_reagent(RANCH_EGG_DREAM)
	for(var/i in 1 to RANCH_TEST_LIFE_LIMIT)
		if(!H.reagents.has_reagent(RANCH_EGG_DREAM))
			break
		H.reagents.metabolize(H)
	TEST_ASSERT(!H.reagents.has_reagent(RANCH_EGG_DREAM), "The dream reagent never ran out.")
	TEST_ASSERT(!R.affected, "The dream effect was still running with no reagent left.")
	TEST_ASSERT_EQUAL(H.getBruteLoss(), RANCH_TEST_DAMAGE - RANCH_TEST_HEAL, "The dream effect did not pay its closing heal exactly once.")

/datum/unit_test/ranch/a_large_dose_does_not_stretch_an_egg_effect/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	H.adjustBruteLoss(RANCH_TEST_DAMAGE)
	H.reagents.add_reagent(RANCH_EGG_DREAM, RANCH_EGG_REAGENT_AMOUNT * RANCH_TEST_DOSE)
	H.reagents.add_reagent(RANCH_EGG_MIME, RANCH_EGG_REAGENT_AMOUNT * RANCH_TEST_DOSE)
	var/datum/reagent/ranch_egg/dream = H.reagents.get_reagent(RANCH_EGG_DREAM)
	var/datum/reagent/ranch_egg/mime = H.reagents.get_reagent(RANCH_EGG_MIME)
	run_egg_effect(H, dream, RANCH_EGG_ACTIVE_TICKS + RANCH_TEST_LIFE_LIMIT)
	run_egg_effect(H, mime, RANCH_EGG_ACTIVE_TICKS + RANCH_TEST_LIFE_LIMIT)
	TEST_ASSERT(H.reagents.has_reagent(RANCH_EGG_DREAM), "The test dose ran out before the cap was tested.")
	TEST_ASSERT(!H.sleeping, "The eater was still asleep after the dream effect had run its length.")
	TEST_ASSERT(!H.say_mute, "The eater was still mute after the mime effect had run its length.")
	TEST_ASSERT(!(locate(/spell/aoe_turf/conjure/forcewall/mime) in H.spell_list), "The wall spell outlived the effect.")
	TEST_ASSERT_EQUAL(H.getBruteLoss(), RANCH_TEST_DAMAGE - RANCH_TEST_HEAL, "The dream heal was not paid exactly once for a large dose.")

/datum/unit_test/ranch/two_eggs_in_one_body_start_the_effect_once/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	H.reagents.add_reagent(RANCH_EGG_WIZARD, RANCH_EGG_REAGENT_AMOUNT)
	H.reagents.add_reagent(RANCH_EGG_WIZARD, RANCH_EGG_REAGENT_AMOUNT)
	var/datum/reagent/ranch_egg/R = H.reagents.get_reagent(RANCH_EGG_WIZARD)
	TEST_ASSERT_EQUAL(R.volume, RANCH_EGG_REAGENT_AMOUNT * 2, "The two eggs did not merge into one reagent.")
	run_egg_effect(H, R, 2)
	TEST_ASSERT_EQUAL(H.spell_list.len, 1, "Two merged eggs gave the eater more than one spell.")

/datum/unit_test/ranch/wizard_egg_gives_a_single_charge/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	start_egg_effect(H, RANCH_EGG_WIZARD)
	var/spell/targeted/projectile/magic_missile/ranch/S = locate() in H.spell_list
	TEST_ASSERT(S, "The wizard egg gave no spell.")
	if(!S)
		return
	TEST_ASSERT_EQUAL(S.max_targets, 1, "The wizard egg's missile can hit more than one target.")
	TEST_ASSERT(S.amt_knockdown && S.amt_knockdown <= RANCH_TEST_KNOCKDOWN_LIMIT && !S.amt_stunned, "The wizard egg's missile does not knock down briefly.")
	TEST_ASSERT(S.check_charge(TRUE, H), "The spell could not be cast once.")
	S.take_charge(H, FALSE)
	TEST_ASSERT(!S.check_charge(FALSE, H), "The spell could be cast a second time.")

/datum/unit_test/ranch/egg_effect_end_is_skipped_on_death/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	H.adjustBruteLoss(RANCH_TEST_DAMAGE)
	start_egg_effect(H, RANCH_EGG_DREAM)
	H.death()
	H.reagents.del_reagent(RANCH_EGG_DREAM)
	TEST_ASSERT_EQUAL(H.getBruteLoss(), RANCH_TEST_DAMAGE, "A dead eater got the closing heal.")

/datum/unit_test/ranch/popsicle_egg_throws_the_eater_once_at_the_end/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	start_egg_effect(H, RANCH_EGG_POPSICLE)
	TEST_ASSERT(!H.throwing, "The eater was thrown before the effect ended.")
	run_egg_effect(H, H.reagents.get_reagent(RANCH_EGG_POPSICLE), RANCH_EGG_MIN_TICKS)
	H.reagents.del_reagent(RANCH_EGG_POPSICLE)
	TEST_ASSERT(H.throwing, "The eater was not thrown at the end.")

/datum/unit_test/ranch/egg_spells_and_mute_go_when_the_reagent_is_purged/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	start_egg_effect(H, RANCH_EGG_WIZARD)
	TEST_ASSERT(locate(/spell/targeted/projectile/magic_missile/ranch) in H.spell_list, "The wizard egg gave no spell.")
	TEST_ASSERT_EQUAL(H.spell_list.len, 1, "The wizard egg gave more than the one spell.")
	H.reagents.clear_reagents()
	TEST_ASSERT(!(locate(/spell/targeted/projectile/magic_missile) in H.spell_list), "The spell stayed after the reagent was purged.")
	start_egg_effect(H, RANCH_EGG_MIME)
	TEST_ASSERT(locate(/spell/aoe_turf/conjure/forcewall/mime) in H.spell_list, "The mime egg gave no wall spell.")
	TEST_ASSERT(H.say_mute, "The mime egg did not mute the eater.")
	H.reagents.clear_reagents()
	TEST_ASSERT(!(locate(/spell/aoe_turf/conjure/forcewall/mime) in H.spell_list), "The wall spell stayed after the purge.")
	TEST_ASSERT(!H.say_mute, "The mute stayed after the purge.")

/datum/unit_test/ranch/force_bolt_only_hurts_its_target/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/caster = test_shepherd(T)
	var/mob/living/carbon/human/target = test_shepherd(get_step(T, EAST))
	var/mob/living/carbon/human/bystander = test_shepherd(get_step(get_step(T, EAST), NORTH))
	start_egg_effect(caster, RANCH_EGG_WIZARD)
	var/spell/targeted/projectile/magic_missile/ranch/S = locate() in caster.spell_list
	var/obj/item/projectile/spell_projectile/seeking/missile = S.spawn_projectile(get_turf(target), EAST)
	missile.carried = S
	missile.original = target
	missile.prox_cast(missile.choose_prox_targets())
	TEST_ASSERT(target.knockdown, "The force bolt did not knock down its target.")
	TEST_ASSERT(!bystander.knockdown && !bystander.getFireLoss(), "The force bolt hurt someone standing next to its target.")

/datum/unit_test/ranch/a_spell_taken_away_while_readied_stops_being_channeled/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	start_egg_effect(H, RANCH_EGG_WIZARD)
	var/spell/bolt = locate(/spell/targeted/projectile/magic_missile/ranch) in H.spell_list
	TEST_ASSERT(bolt.channel_spell(H), "The force bolt could not be readied.")
	TEST_ASSERT_EQUAL(H.spell_channeling, bolt, "The readied force bolt is not the channeled spell.")
	H.reagents.clear_reagents()
	TEST_ASSERT_NULL(H.spell_channeling, "A spell taken away was still being channeled.")
	var/spell/other = new /spell/targeted/equip_item/clown_mask
	H.add_spell(other)
	TEST_ASSERT(other.channel_spell(H), "Another spell could not be readied after the first was taken away.")
	TEST_ASSERT_EQUAL(H.spell_channeling, other, "The other spell is not the channeled one.")
	H.remove_spell(other)
	TEST_ASSERT_NULL(H.spell_channeling, "A spell removed by hand was still being channeled.")

/datum/unit_test/ranch/egg_spells_and_mute_go_when_the_eater_dies/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	start_egg_effect(H, RANCH_EGG_WIZARD)
	start_egg_effect(H, RANCH_EGG_MIME)
	H.death()
	TEST_ASSERT(!(locate(/spell/targeted/projectile/magic_missile) in H.spell_list), "The missile spell outlived the eater.")
	TEST_ASSERT(!(locate(/spell/aoe_turf/conjure/forcewall/mime) in H.spell_list), "The wall spell outlived the eater.")
	TEST_ASSERT(!H.say_mute, "The mute outlived the eater.")

/datum/unit_test/ranch/egg_effects_never_take_a_spell_the_eater_already_had/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	H.add_spell(new /spell/aoe_turf/conjure/forcewall/mime)
	start_egg_effect(H, RANCH_EGG_MIME)
	H.reagents.clear_reagents()
	TEST_ASSERT(locate(/spell/aoe_turf/conjure/forcewall/mime) in H.spell_list, "The egg took away a spell the eater already had.")

/datum/unit_test/ranch/purple_egg_gives_and_takes_back_table_passing/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	start_egg_effect(H, RANCH_EGG_PURPLE)
	TEST_ASSERT(H.pass_flags & PASSTABLE, "The purple egg did not let the eater pass tables.")
	H.reagents.clear_reagents()
	TEST_ASSERT(!(H.pass_flags & PASSTABLE), "The eater kept passing tables.")
	H.pass_flags |= PASSTABLE
	start_egg_effect(H, RANCH_EGG_PURPLE)
	H.reagents.clear_reagents()
	TEST_ASSERT(H.pass_flags & PASSTABLE, "The egg took away table passing the eater already had.")

/datum/unit_test/ranch/every_egg_effect_cleans_up_on_death/start()
	for(var/reagent_id in egg_effect_reagents)
		var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
		var/datum/reagent/ranch_egg/R = start_egg_effect(H, reagent_id)
		H.death()
		TEST_ASSERT(!R.affected, "The [reagent_id] effect was still running on a dead eater.")
		TEST_ASSERT(!H.spell_list.len && !H.say_mute && !(H.pass_flags & PASSTABLE), "The [reagent_id] effect left something on a dead eater.")
		TEST_ASSERT(!H.throwing, "The [reagent_id] effect threw a dead eater.")

/datum/unit_test/ranch/space_egg_does_not_move_held_or_jammed_eaters/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/H = test_shepherd(T)
	H.handcuffed = allocate(/obj/item/weapon/handcuffs, H)
	var/datum/reagent/ranch_egg/R = start_egg_effect(H, RANCH_EGG_SPACE)
	for(var/i in 1 to RANCH_TEST_EGG_TICKS)
		R.on_mob_life(H)
	TEST_ASSERT_EQUAL(get_turf(H), T, "A restrained eater was moved.")
	H.handcuffed = null
	var/area/A = T.loc
	var/old_flags = A.flags
	A.flags |= NO_TELEPORT
	for(var/i in 1 to RANCH_TEST_EGG_TICKS)
		R.on_mob_life(H)
	A.flags = old_flags
	TEST_ASSERT_EQUAL(get_turf(H), T, "An eater in a no-teleport area was moved.")

/datum/unit_test/ranch/space_egg_hops_a_free_eater_a_short_way/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/H = test_shepherd(T)
	var/datum/reagent/ranch_egg/R = start_egg_effect(H, RANCH_EGG_SPACE)
	for(var/i in 1 to RANCH_TEST_EGG_TICKS)
		R.on_mob_life(H)
	TEST_ASSERT(get_turf(H) != T, "The space egg did not move the eater.")
	TEST_ASSERT(get_dist(T, get_turf(H)) <= RANCH_TEST_HOP_LIMIT, "The space egg moved the eater too far.")

/datum/unit_test/ranch/time_egg_returns_a_free_eater_and_leaves_a_held_one/start()
	var/turf/T = get_test_centre()
	var/turf/away = get_step(get_step(T, EAST), EAST)
	var/mob/living/carbon/human/H = test_shepherd(T)
	var/datum/reagent/ranch_egg/R = start_egg_effect(H, RANCH_EGG_TIME)
	H.forceMove(away)
	run_egg_effect(H, R, RANCH_EGG_MIN_TICKS)
	H.reagents.del_reagent(RANCH_EGG_TIME)
	TEST_ASSERT_EQUAL(get_turf(H), T, "The time egg did not take the eater back.")
	var/mob/living/carbon/human/held = test_shepherd(T)
	var/datum/reagent/ranch_egg/held_reagent = start_egg_effect(held, RANCH_EGG_TIME)
	held.forceMove(away)
	held.handcuffed = allocate(/obj/item/weapon/handcuffs, held)
	run_egg_effect(held, held_reagent, RANCH_EGG_MIN_TICKS)
	held.reagents.del_reagent(RANCH_EGG_TIME)
	TEST_ASSERT_EQUAL(get_turf(held), away, "The time egg took a restrained eater back.")

/datum/unit_test/ranch/time_egg_does_not_return_through_a_wall_or_onto_a_blocked_tile/start()
	var/turf/T = get_test_centre()
	var/turf/middle = get_step(T, EAST)
	var/turf/away = get_step(middle, EAST)
	var/mob/living/carbon/human/H = test_shepherd(T)
	var/datum/reagent/ranch_egg/R = start_egg_effect(H, RANCH_EGG_TIME)
	H.forceMove(away)
	var/obj/structure/grille/wall = allocate(/obj/structure/grille, middle)
	run_egg_effect(H, R, RANCH_EGG_MIN_TICKS)
	H.reagents.del_reagent(RANCH_EGG_TIME)
	TEST_ASSERT_EQUAL(get_turf(H), away, "The time egg took the eater back through something solid.")
	qdel(wall)
	var/mob/living/carbon/human/other = test_shepherd(T)
	var/datum/reagent/ranch_egg/other_reagent = start_egg_effect(other, RANCH_EGG_TIME)
	other.forceMove(away)
	allocate(/obj/structure/grille, T)
	run_egg_effect(other, other_reagent, RANCH_EGG_MIN_TICKS)
	other.reagents.del_reagent(RANCH_EGG_TIME)
	TEST_ASSERT_EQUAL(get_turf(other), away, "The time egg took the eater back onto a blocked tile.")

/datum/unit_test/ranch/power_egg_heals_while_it_lasts/start()
	var/mob/living/carbon/human/H = test_shepherd(get_test_centre())
	H.adjustBruteLoss(RANCH_TEST_DAMAGE)
	start_egg_effect(H, RANCH_EGG_POWER)
	TEST_ASSERT(H.getBruteLoss() < RANCH_TEST_DAMAGE, "The power egg did not heal.")

/datum/unit_test/ranch/aggressive_animals_attack_strangers_and_spare_friends/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/stranger = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/mob/living/simple_animal/chicken/raptor = chicken_of_breed(RANCH_BREED_RAPTOR, MALE, T)
	TEST_ASSERT(stranger.faction != raptor.faction, "A raptor shares a faction with people.")
	for(var/i in 1 to RANCH_TEST_AI_TICKS)
		run_ai(raptor)
		if(stranger.getBruteLoss())
			break
	TEST_ASSERT(stranger.getBruteLoss(), "A raptor did not attack a stranger with no grudge against them.")
	var/mob/living/carbon/human/friend = allocate(/mob/living/carbon/human, get_step(T, WEST))
	var/mob/living/simple_animal/chicken/tame = chicken_of_breed(RANCH_BREED_RAPTOR, MALE, get_step(T, WEST))
	tame.friends.Add(friend)
	for(var/i in 1 to RANCH_TEST_AI_TICKS)
		run_ai(tame)
	TEST_ASSERT(!friend.getBruteLoss(), "A raptor attacked someone it counts as a friend.")

/datum/unit_test/ranch/a_mime_rooster_builds_its_wall_in_a_fight/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/enemy = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/mob/living/simple_animal/chicken/mime = chicken_of_breed(RANCH_BREED_MIME, MALE, T)
	mime.shit_list.Add(enemy)
	for(var/spell/S in mime.breed_spells)
		S.charge_counter = S.charge_cooldown_max
	for(var/i in 1 to RANCH_TEST_AI_TICKS)
		run_ai(mime)
		if(locate(/obj/effect/forcefield/mime) in T)
			break
	TEST_ASSERT(locate(/obj/effect/forcefield/mime) in T, "A fighting mime chicken never put up its wall.")

/datum/unit_test/ranch/glass_hens_brew_into_their_eggs/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/hen = chicken_of_breed(RANCH_BREED_GLASS, FEMALE, T)
	hen.breed_reagent_id = SODIUM
	hen.apply_breed()
	hen.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT(!hen.reagents.has_reagent(SODIUM), "A glass hen brewed into her own body.")
	var/obj/item/weapon/reagent_containers/food/snacks/egg/E = hen.breed.make_egg(hen, T)
	allocated += E
	TEST_ASSERT(E.reagents.has_reagent(SODIUM), "A glass hen's egg has none of what she brews.")

/datum/unit_test/ranch/hunger_does_not_sink_an_unhappy_bird_forever/start()
	var/mob/living/simple_animal/chicken/rooster = chicken_of_breed(RANCH_BREED_HONK, MALE, get_test_centre())
	TEST_ASSERT(rooster.negative_happiness, "A honk rooster cannot be unhappy.")
	rooster.happiness = -RANCH_TEST_GLOOM
	rooster.hunger = RANCH_HUNGER_MAX
	for(var/i in 1 to RANCH_TEST_LIFE_LIMIT)
		rooster.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT_EQUAL(rooster.happiness, -RANCH_TEST_GLOOM, "Hunger alone kept pushing an unhappy bird lower.")
	rooster.change_happiness(RANCH_HAPPINESS_FLOOR * 2)
	TEST_ASSERT_EQUAL(rooster.happiness, RANCH_HAPPINESS_FLOOR, "Unhappiness has no floor.")
	TEST_ASSERT(RANCH_HAPPINESS_FLOOR < RANCH_CLUWNE_HAPPINESS, "The floor is above where a honk bird turns into a cluwne.")

/datum/unit_test/ranch/a_bird_that_cannot_die_does_not_shatter_forever/start()
	var/mob/living/simple_animal/chicken/glass = chicken_of_breed(RANCH_BREED_GLASS, FEMALE, get_test_centre())
	glass.status_flags |= BUDDHAMODE
	glass.adjustBruteLoss(RANCH_GLASS_SHATTER_DAMAGE)
	TEST_ASSERT(!glass.reacting_to_damage, "A glass bird was left stuck reacting to damage.")

/datum/unit_test/ranch/breeds_hear_only_the_damage_that_was_dealt/start()
	var/mob/living/simple_animal/chicken/balloon = chicken_of_breed(RANCH_BREED_BALLOON, FEMALE, get_test_centre())
	balloon.breed = new /datum/ranch_breed/chicken/balloon/no_blast
	balloon.status_flags |= GODMODE
	balloon.adjustFireLoss(1)
	TEST_ASSERT(!balloon.gcDestroyed, "A balloon chicken went off from a burn that did nothing.")

/datum/unit_test/ranch/an_idle_rooster_gives_up_and_rests/start()
	var/mob/living/simple_animal/chicken/rooster = chicken_of_breed(RANCH_BREED_WHITE, MALE, get_test_centre())
	rooster.egg_ready = TRUE
	rooster.egg_timer = 0
	TEST_ASSERT(!rooster.ranch_goal(), "A rooster with nothing to warm kept a goal.")
	TEST_ASSERT(!rooster.egg_ready && rooster.egg_timer > 0, "A rooster with nothing to warm kept looking every tick.")

/datum/unit_test/ranch/a_hungry_animal_with_nothing_to_eat_waits_before_looking_again/start()
	var/mob/living/simple_animal/chicken/hen = chicken_of_breed(RANCH_BREED_WHITE, FEMALE, get_test_centre())
	hen.hunger = RANCH_HUNGER_MAX
	run_ai(hen)
	TEST_ASSERT(hen.next_feed_search > world.time, "A hungry hen with no feed in sight searched again at once.")

// Stands in for a chick whose description a map edited, which is done before New()
/mob/living/simple_animal/chick/described/New()
	desc = RANCH_TEST_CHICK_DESC
	..()

// animal_count is bent here as in the population cap test
/datum/unit_test/ranch/a_pomf_egg_counts_chicks_against_the_cap/start()
	var/obj/item/weapon/reagent_containers/food/snacks/egg/pomf/egg = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg/pomf, get_test_centre())
	var/chicks = animal_count[/mob/living/simple_animal/chick]
	animal_count[/mob/living/simple_animal/chick] = ANIMAL_CHILD_CAP * ANIMAL_WORLD_CAP_FACTOR
	var/full = egg.population_full()
	animal_count[/mob/living/simple_animal/chick] = chicks
	TEST_ASSERT(full, "A world full of chicks did not stop a pomf egg.")

/datum/unit_test/ranch/a_ranch_animal_with_a_mapped_description_keeps_it/start()
	var/mob/living/simple_animal/chick/chick = allocate(/mob/living/simple_animal/chick/described)
	TEST_ASSERT(chick.keep_desc, "A chick with an edited description is not marked as having one.")
	var/mob/living/simple_animal/chick/plain = allocate(/mob/living/simple_animal/chick)
	TEST_ASSERT(!plain.keep_desc, "A plain chick is marked as having an edited description.")

/datum/unit_test/ranch/unfed_hens_do_not_lay_and_fed_ones_do/start()
	var/turf/T = get_test_centre()
	var/mob/living/simple_animal/chicken/hen = chicken_of_breed(RANCH_BREED_WHITE, FEMALE, T)
	hen.happiness = RANCH_PRODUCE_CLAMP
	hen.egg_timer = 0
	hen.egg_pity_count = RANCH_EGG_PITY_LIMIT
	hen.hunger = RANCH_HUNGER_MAX
	TEST_ASSERT(!hen.ranch_goal(), "A starving hen laid an egg.")
	TEST_ASSERT(!(locate(/obj/item/weapon/reagent_containers/food/snacks/egg) in T), "A starving hen left an egg.")
	TEST_ASSERT_EQUAL(hen.egg_pity_count, RANCH_EGG_PITY_LIMIT, "A starving hen still counted towards a pity egg.")
	var/feedings = 0
	while(hen.hunger > RANCH_LAY_MAX_HUNGER && feedings < RANCH_TEST_LIFE_LIMIT)
		hen.eat_feed(ranch_feed_from_item(allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/apple)))
		feedings++
	TEST_ASSERT(hen.hunger <= RANCH_LAY_MAX_HUNGER, "Feeding a hen did not bring her hunger down.")
	TEST_ASSERT(hen.ranch_goal(), "A fed hen did not lay.")
	TEST_ASSERT(locate(/obj/item/weapon/reagent_containers/food/snacks/egg) in T, "A fed hen left no egg.")

/datum/unit_test/ranch/named_hens_lay_at_the_normal_rate/start()
	var/mob/living/simple_animal/chicken/plain = chicken_of_breed(RANCH_BREED_WHITE, FEMALE, get_test_centre())
	var/mob/living/simple_animal/chicken/named = chicken_of_breed(RANCH_BREED_WHITE, FEMALE, get_test_centre())
	named.named = TRUE
	plain.egg_timer = RANCH_EGG_COOLDOWN_HEN
	named.egg_timer = RANCH_EGG_COOLDOWN_HEN
	plain.ranch_tick(RANCH_MIN_TICK_MULT)
	named.ranch_tick(RANCH_MIN_TICK_MULT)
	TEST_ASSERT_EQUAL(named.egg_timer, plain.egg_timer, "A named hen's egg timer ran slower than an unnamed one's.")
	TEST_ASSERT_EQUAL(named.egg_timer, RANCH_EGG_COOLDOWN_HEN - RANCH_MIN_TICK_MULT, "A hen's egg timer did not run at the normal rate.")

/datum/ranch_evolution/tie_first
	result_breed = RANCH_BREED_BROWN

/datum/ranch_evolution/tie_second
	result_breed = RANCH_BREED_GOLDEN

/datum/ranch_breed/chicken/tie
	evolution_types = list(/datum/ranch_evolution/tie_first, /datum/ranch_evolution/tie_second)

/datum/unit_test/ranch/equal_priority_evolutions_do_not_flip/start()
	var/mob/living/simple_animal/chicken/hen = allocate(/mob/living/simple_animal/chicken)
	hen.breed = new /datum/ranch_breed/chicken/tie
	for(var/i in 1 to RANCH_TEST_EGG_TICKS * 2)
		hen.ranch_tick(RANCH_MIN_TICK_MULT)
		TEST_ASSERT_EQUAL(hen.egg_breed, RANCH_BREED_BROWN, "Two evolutions of equal priority did not settle on the first match.")
	hen.current_evolution = locate(/datum/ranch_evolution/tie_second) in hen.breed.evolutions
	hen.egg_breed = RANCH_BREED_GOLDEN
	for(var/i in 1 to RANCH_TEST_EGG_TICKS * 2)
		hen.ranch_tick(RANCH_MIN_TICK_MULT)
		TEST_ASSERT_EQUAL(hen.egg_breed, RANCH_BREED_GOLDEN, "A tie replaced the evolution the hen already had.")

/datum/unit_test/ranch/the_grinder_takes_only_food_until_emagged/start()
	var/turf/T = get_test_centre()
	var/obj/machinery/feed_grinder/grinder = allocate(/obj/machinery/feed_grinder, T)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_step(T, EAST))
	grinder.stat &= ~(NOPOWER|BROKEN)
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen)
	user.put_in_hands(pen)
	grinder.attackby(pen, user)
	TEST_ASSERT(!pen.gcDestroyed && grinder.queue.len == 0, "The grinder took a pen that is not food.")
	var/obj/item/weapon/reagent_containers/food/snacks/grown/wheat/wheat = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/wheat)
	user.put_in_hands(wheat)
	grinder.attackby(wheat, user)
	TEST_ASSERT_EQUAL(grinder.queue.len, 1, "The grinder refused crops.")
	var/obj/item/seeds/seeds = allocate(/obj/item/seeds)
	user.put_in_hands(seeds)
	grinder.attackby(seeds, user)
	TEST_ASSERT_EQUAL(grinder.queue.len, 2, "The grinder refused seeds.")
	grinder.emag_act(user)
	TEST_ASSERT(grinder.emagged, "The emag did not take on the grinder.")
	grinder.attackby(pen, user)
	TEST_ASSERT(pen.gcDestroyed && grinder.queue.len == 3, "An emagged grinder did not grind a pen.")
	var/obj/item/weapon/storage/box/box = allocate(/obj/item/weapon/storage/box)
	var/obj/item/weapon/pen/inside = allocate(/obj/item/weapon/pen, box)
	grinder.attackby(box, user)
	TEST_ASSERT(!box.gcDestroyed && inside.loc == box, "An emagged grinder swallowed a box with things in it.")

/datum/unit_test/ranch/pomf_eggs_ignore_catalysts/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/obj/machinery/egg_incubator/incubator = allocate(/obj/machinery/egg_incubator, T)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/pomf/egg = allocate(/obj/item/weapon/reagent_containers/food/snacks/egg/pomf, incubator)
	var/obj/item/bluespace_crystal/crystal = allocate(/obj/item/bluespace_crystal, T)
	user.put_in_hands(crystal)
	incubator.attackby(crystal, user)
	TEST_ASSERT_NULL(egg.ranch_breed, "A bluespace crystal turned a pomf egg into a ranch egg.")
	TEST_ASSERT(!crystal.gcDestroyed, "A crystal was used up on a pomf egg.")

#undef RANCH_TEST_AI_TICKS
#undef RANCH_TEST_HIT_TRIES
#undef RANCH_TEST_EDITED_MIN_TEMP
#undef RANCH_TEST_EDITED_HEALTH
#undef RANCH_TEST_PAINT
#undef RANCH_TEST_DAMAGE
#undef RANCH_TEST_KNOCKDOWN_LIMIT
#undef RANCH_TEST_GLOOM
#undef RANCH_TEST_CHICK_DESC
#undef RANCH_TEST_EGG_TICKS
#undef RANCH_TEST_HOP_LIMIT
#undef RANCH_TEST_LIFE_LIMIT
#undef RANCH_TEST_HEAL
#undef RANCH_TEST_DOSE
#undef RANCH_TEST_OVERFLOW
#undef RANCH_TEST_SHEEP_HAPPY
#undef RANCH_TEST_SHEEP_COLOUR
#undef RANCH_TEST_SECOND_COLOUR
#undef RANCH_TEST_SHEEP_BREEDS
