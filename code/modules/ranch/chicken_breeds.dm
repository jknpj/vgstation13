// Evolution priorities: when several are satisfied, the highest wins
#define RANCH_PRIORITY_BROWN 1
#define RANCH_PRIORITY_GOLDEN 1
#define RANCH_PRIORITY_KNIGHT 1
#define RANCH_PRIORITY_PLANT 2
#define RANCH_PRIORITY_SILKIE 3
#define RANCH_PRIORITY_SILKIE_WHITE 4
#define RANCH_PRIORITY_PURPLE 6
#define RANCH_PRIORITY_ONAGADORI 7
#define RANCH_PRIORITY_PET 8

#define RANCH_BROWN_HAPPINESS 100
#define RANCH_GOLDEN_HAPPINESS 777
#define RANCH_GOLDEN_HAPPY_DIVISOR 2

/datum/ranch_evolution/happiness_above/brown
	result_breed = RANCH_BREED_BROWN
	priority = RANCH_PRIORITY_BROWN
	threshold = RANCH_BROWN_HAPPINESS

/datum/ranch_evolution/feed/silkie
	result_breed = RANCH_BREED_SILKIE
	priority = RANCH_PRIORITY_SILKIE
	flag = RANCH_FLAG_SILKIE

/datum/ranch_evolution/feed_multi/silkie_white
	result_breed = RANCH_BREED_SILKIE_WHITE
	priority = RANCH_PRIORITY_SILKIE_WHITE
	flag_thresholds = list(RANCH_FLAG_SILKIE = RANCH_FEED_EVOLVE_THRESHOLD, RANCH_FLAG_SILKIE_WHITE = RANCH_FEED_EVOLVE_LOW)

/datum/ranch_evolution/feed/purple
	result_breed = RANCH_BREED_PURPLE
	priority = RANCH_PRIORITY_PURPLE
	flag = RANCH_FLAG_PURPLE

/datum/ranch_evolution/feed/onagadori
	result_breed = RANCH_BREED_ONAGADORI
	priority = RANCH_PRIORITY_ONAGADORI
	flag = RANCH_FLAG_PEANUT

/datum/ranch_evolution/feed/pet
	result_breed = RANCH_BREED_PET
	priority = RANCH_PRIORITY_PET
	flag = RANCH_FLAG_TOMATO

/datum/ranch_evolution/happiness_above/golden
	result_breed = RANCH_BREED_GOLDEN
	priority = RANCH_PRIORITY_GOLDEN
	threshold = RANCH_GOLDEN_HAPPINESS
	masc_only = TRUE

/datum/ranch_evolution/feed/plant
	result_breed = RANCH_BREED_PLANT
	priority = RANCH_PRIORITY_PLANT
	flag = RANCH_FLAG_SYNTH

/datum/ranch_evolution/feed/knight
	result_breed = RANCH_BREED_KNIGHT
	priority = RANCH_PRIORITY_KNIGHT
	flag = RANCH_FLAG_METAL

/datum/ranch_breed/chicken/white
	id = RANCH_BREED_WHITE
	desc = "An ordinary, unremarkable chicken."
	hen_name = "chicken"
	evolution_types = list(
		/datum/ranch_evolution/happiness_above/brown,
		/datum/ranch_evolution/feed/silkie,
		/datum/ranch_evolution/feed_multi/silkie_white,
		/datum/ranch_evolution/feed/purple,
		/datum/ranch_evolution/feed/onagadori,
		/datum/ranch_evolution/feed/pet,
		/datum/ranch_evolution/feed_multi/silkie_black,
		/datum/ranch_evolution/feed/honk,
		/datum/ranch_evolution/feed/glass,
	)

/datum/ranch_breed/chicken/brown
	id = RANCH_BREED_BROWN
	desc = "A hardy brown chicken with a taste for heat."
	chick_name = "brown chick"
	hen_name = "brown hen"
	rooster_name = "brown rooster"
	favorite_flag = RANCH_FLAG_SPICY
	feather_color = "brown"
	evolution_types = list(
		/datum/ranch_evolution/happiness_above/golden,
		/datum/ranch_evolution/feed/plant,
		/datum/ranch_evolution/feed/spicy,
		/datum/ranch_evolution/feed/raptor,
	)

/datum/ranch_breed/chicken/golden
	id = RANCH_BREED_GOLDEN
	desc = "Its feathers gleam like a well-polished coin."
	chick_name = "golden chick"
	hen_name = "golden hen"
	rooster_name = "golden rooster"
	favorite_flag = RANCH_FLAG_GOLD

/datum/ranch_breed/chicken/golden/on_happiness_change(mob/living/simple_animal/ranch/R, amount)
	return amount - abs(amount) / RANCH_GOLDEN_HAPPY_DIVISOR

/datum/ranch_breed/chicken/golden/make_egg(mob/living/simple_animal/ranch/layer, turf/T)
	var/obj/item/stack/ore/gold/nugget = new(T)
	nugget.name = "golden egg"
	return nugget

/datum/ranch_breed/chicken/silkie
	id = RANCH_BREED_SILKIE
	desc = "Its fluffy plumage feels like fur."
	chick_name = "silkie chick"
	hen_name = "silkie hen"
	rooster_name = "silkie rooster"
	favorite_flag = RANCH_FLAG_SILKIE
	evolution_types = list(
		/datum/ranch_evolution/feed/candy,
		/datum/ranch_evolution/feed/pigeon,
	)

/datum/ranch_breed/chicken/silkie_white
	id = RANCH_BREED_SILKIE_WHITE
	desc = "A snowy silkie that seems a little jittery."
	chick_name = "snow silkie chick"
	hen_name = "snow silkie hen"
	rooster_name = "snow silkie rooster"
	evolution_types = list(
		/datum/ranch_evolution/feed/sea,
		/datum/ranch_evolution/feed/snow,
	)

/datum/ranch_breed/chicken/plant
	id = RANCH_BREED_PLANT
	egg_reagents = list(RANCH_EGG_PLANT = RANCH_EGG_REAGENT_AMOUNT)
	desc = "Something leafy grows among its feathers."
	chick_name = "sprout chick"
	hen_name = "leafy hen"
	rooster_name = "leafy rooster"
	evolution_types = list(/datum/ranch_evolution/feed/robot)

/datum/ranch_breed/chicken/purple
	id = RANCH_BREED_PURPLE
	egg_reagents = list(RANCH_EGG_PURPLE = RANCH_EGG_REAGENT_AMOUNT)
	desc = "Looking at it for too long makes your head swim."
	chick_name = "void chick"
	hen_name = "void hen"
	rooster_name = "void rooster"
	favorite_flag = RANCH_FLAG_EGGPLANT

/datum/ranch_breed/chicken/pet
	id = RANCH_BREED_PET
	desc = "A dignified bird that clearly expects to be doted on."
	chick_name = "ixworth chick"
	hen_name = "ixworth hen"
	rooster_name = "ixworth rooster"
	hen_egg_cooldown = RANCH_EGG_COOLDOWN_SLOW
	rooster_egg_cooldown = RANCH_EGG_COOLDOWN_SLOW

/datum/ranch_breed/chicken/onagadori
	id = RANCH_BREED_ONAGADORI
	desc = "Its tail feathers trail on the ground like ribbons."
	chick_name = "onagadori chick"
	hen_name = "onagadori hen"
	rooster_name = "onagadori rooster"
	evolution_types = list(/datum/ranch_evolution/feed/knight)

/datum/ranch_breed/chicken/knight
	id = RANCH_BREED_KNIGHT
	egg_reagents = list(RANCH_EGG_KNIGHT = RANCH_EGG_REAGENT_AMOUNT)
	desc = "It stands stiffly, as if on guard duty."
	chick_name = "shield chick"
	hen_name = "shield hen"
	rooster_name = "shield rooster"
	favorite_flag = RANCH_FLAG_METAL
	hens_fight = TRUE
	feather_color = "gray"

#undef RANCH_PRIORITY_BROWN
#undef RANCH_PRIORITY_GOLDEN
#undef RANCH_PRIORITY_KNIGHT
#undef RANCH_PRIORITY_PLANT
#undef RANCH_PRIORITY_SILKIE
#undef RANCH_PRIORITY_SILKIE_WHITE
#undef RANCH_PRIORITY_PURPLE
#undef RANCH_PRIORITY_ONAGADORI
#undef RANCH_PRIORITY_PET
#undef RANCH_BROWN_HAPPINESS
#undef RANCH_GOLDEN_HAPPINESS
#undef RANCH_GOLDEN_HAPPY_DIVISOR
