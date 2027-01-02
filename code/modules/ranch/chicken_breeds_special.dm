#define RANCH_PRIORITY_RAPTOR 1
#define RANCH_PRIORITY_ROBOT 1
#define RANCH_PRIORITY_SNOW 1
#define RANCH_PRIORITY_PIGEON 1
#define RANCH_PRIORITY_STONE 1
#define RANCH_PRIORITY_CANDY 2
#define RANCH_PRIORITY_SEA 2
#define RANCH_PRIORITY_WIZARD 2
#define RANCH_PRIORITY_BALLOON 2
#define RANCH_PRIORITY_GLASS 2
#define RANCH_PRIORITY_SPICY 3
#define RANCH_PRIORITY_SILKIE_BLACK 5
#define RANCH_PRIORITY_HONK 10
#define RANCH_PRIORITY_COCKATRICE 10
#define RANCH_PRIORITY_CLUWNE 99
#define RANCH_PRIORITY_MIME 100

#define RANCH_CLUWNE_EVOLVE_HAPPINESS -1333
#define RANCH_HONK_CHANCE_BASE 5
#define RANCH_HONK_CHANCE_PER_TICK 5
#define RANCH_RAPTOR_HEALTH 45
#define RANCH_RAPTOR_CLAW_MIN 5
#define RANCH_RAPTOR_CLAW_MAX 10
#define RANCH_RAPTOR_TACKLE_CHANCE 20
#define RANCH_RAPTOR_TACKLE_STUN 3
#define RANCH_CANDY_RUSH_CHANCE 30
#define RANCH_CANDY_RUSH_SPEED 0.6
#define RANCH_MELT_TEMP (T0C + 30)
#define RANCH_MELT_DAMAGE 0.2
#define RANCH_FROST_HEAL 0.5
#define RANCH_ICE_TRAIL_CHANCE 10
#define RANCH_ICE_TRAIL_TIME (5 SECONDS)
#define RANCH_GLASS_EGG_REAGENT_AMOUNT 3
#define RANCH_GLASS_SHARDS 3
#define RANCH_GLASS_DEFAULT_REAGENT WATER
#define RANCH_STONE_HEALTH 75
#define RANCH_GHOST_ALPHA 110
#define RANCH_POWER_HEALTH 300
#define RANCH_POWER_CLAW_MIN 10
#define RANCH_POWER_CLAW_MAX 20

/datum/ranch_evolution/feed/spicy
	result_breed = RANCH_BREED_SPICY
	priority = RANCH_PRIORITY_SPICY
	flag = RANCH_FLAG_SPICY
	threshold = RANCH_FEED_EVOLVE_LOW

/datum/ranch_evolution/feed/raptor
	result_breed = RANCH_BREED_RAPTOR
	priority = RANCH_PRIORITY_RAPTOR
	flag = RANCH_FLAG_RAPTOR

/datum/ranch_evolution/feed_multi/silkie_black
	result_breed = RANCH_BREED_SILKIE_BLACK
	priority = RANCH_PRIORITY_SILKIE_BLACK
	flag_thresholds = list(RANCH_FLAG_SILKIE = RANCH_FEED_EVOLVE_THRESHOLD, RANCH_FLAG_SILKIE_BLACK = RANCH_FEED_EVOLVE_LOW)

/datum/ranch_evolution/feed/honk
	result_breed = RANCH_BREED_HONK
	priority = RANCH_PRIORITY_HONK
	flag = RANCH_FLAG_HONK
	masc_only = TRUE

/datum/ranch_evolution/feed/glass
	result_breed = RANCH_BREED_GLASS
	priority = RANCH_PRIORITY_GLASS
	flag = RANCH_FLAG_GLASS
	fem_only = TRUE

/datum/ranch_evolution/feed/robot
	result_breed = RANCH_BREED_ROBOT
	priority = RANCH_PRIORITY_ROBOT
	flag = RANCH_FLAG_ROBOT

/datum/ranch_evolution/feed/candy
	result_breed = RANCH_BREED_CANDY
	priority = RANCH_PRIORITY_CANDY
	flag = RANCH_FLAG_SUGAR

/datum/ranch_evolution/feed/pigeon
	result_breed = RANCH_BREED_PIGEON
	priority = RANCH_PRIORITY_PIGEON
	flag = RANCH_FLAG_PEAS
	threshold = RANCH_FEED_EVOLVE_LOW

/datum/ranch_evolution/feed/sea
	result_breed = RANCH_BREED_SEA
	priority = RANCH_PRIORITY_SEA
	flag = RANCH_FLAG_FISH

/datum/ranch_evolution/feed/snow
	result_breed = RANCH_BREED_SNOW
	priority = RANCH_PRIORITY_SNOW
	flag = RANCH_FLAG_SNOW

/datum/ranch_evolution/feed/balloon
	result_breed = RANCH_BREED_BALLOON
	priority = RANCH_PRIORITY_BALLOON
	flag = RANCH_FLAG_HYDROGEN

/datum/ranch_evolution/happiness_below/cluwne
	result_breed = RANCH_BREED_CLUWNE
	priority = RANCH_PRIORITY_CLUWNE
	threshold = RANCH_CLUWNE_EVOLVE_HAPPINESS

/datum/ranch_evolution/xp/mime
	result_breed = RANCH_BREED_MIME
	priority = RANCH_PRIORITY_MIME
	threshold = RANCH_CIG_XP
	changes_self = TRUE

/datum/ranch_evolution/feed/stone
	result_breed = RANCH_BREED_STONE
	priority = RANCH_PRIORITY_STONE
	flag = RANCH_FLAG_STONE
	fem_only = TRUE

/datum/ranch_evolution/feed/wizard
	result_breed = RANCH_BREED_WIZARD
	priority = RANCH_PRIORITY_WIZARD
	flag = RANCH_FLAG_WIZARD
	fem_only = TRUE

/datum/ranch_evolution/feed/cockatrice
	result_breed = RANCH_BREED_COCKATRICE
	priority = RANCH_PRIORITY_COCKATRICE
	flag = RANCH_FLAG_LIZARD
	threshold = RANCH_FEED_EVOLVE_LOW

/datum/ranch_breed/chicken/silkie_black
	id = RANCH_BREED_SILKIE_BLACK
	desc = "Its feathers are as dark as a moonless night, and it seems to watch you even when it looks away."
	chick_name = "shadow chick"
	hen_name = "shadow hen"
	rooster_name = "shadow rooster"
	negative_happiness = TRUE

// Age no longer kills, so growing old is what sets the last act off
/datum/ranch_breed/chicken/silkie_black/on_senior(mob/living/simple_animal/ranch/R)
	var/turf/T = get_turf(R)
	if(R.gender == FEMALE && R.age >= RANCH_DREAM_EGG_AGE)
		var/datum/ranch_breed/dream = get_ranch_breed(RANCH_BREED_DREAM)
		dream.make_egg(R, T)
		R.visible_message("<span class='notice'>[R] croons softly and leaves a hazy, drowsy-looking egg behind.</span>")
	else
		spawn_adult_chicken(T, RANCH_BREED_GHOST, R.gender)
		R.visible_message("<span class='warning'>A pale shape slips out of [R] and drifts off.</span>")

/datum/ranch_breed/chicken/spicy
	id = RANCH_BREED_SPICY
	egg_reagents = list(CAPSAICIN = RANCH_EGG_CHEM_AMOUNT, RANCH_EGG_SPICY = RANCH_EGG_REAGENT_AMOUNT)
	desc = "Wisps of heat shimmer off its feathers."
	chick_name = "ember chick"
	hen_name = "ember hen"
	rooster_name = "ember rooster"
	spell_types = list(/spell/targeted/projectile/dumbfire/firebreath)

/datum/ranch_breed/chicken/spicy/apply(mob/living/simple_animal/ranch/R)
	..()
	R.burn_damage_modifier = 0

/datum/ranch_breed/chicken/honker

/datum/ranch_breed/chicken/honker/on_life(mob/living/simple_animal/ranch/R, mult)
	if(prob(RANCH_HONK_CHANCE_BASE + RANCH_HONK_CHANCE_PER_TICK * mult))
		playsound(R, 'sound/items/bikehorn.ogg', RANCH_SFX_VOLUME, TRUE)

/datum/ranch_breed/chicken/honker/honk
	id = RANCH_BREED_HONK
	desc = "It honks. Chickens are not meant to honk."
	chick_name = "honk chick"
	hen_name = "clown hen"
	rooster_name = "clown rooster"
	negative_happiness = TRUE
	evolution_types = list(
		/datum/ranch_evolution/feed/balloon,
		/datum/ranch_evolution/happiness_below/cluwne,
		/datum/ranch_evolution/xp/mime,
	)

/datum/ranch_breed/chicken/honker/honk/make_egg(mob/living/simple_animal/ranch/layer, turf/T)
	var/obj/item/toy/waterballoon/balloon = new(T)
	balloon.reagents.add_reagent(WATER, RANCH_BALLOON_WATER)
	balloon.name = "suspiciously squishy egg"
	balloon.desc = "It is shaped like an egg, but it wobbles and sloshes like a water balloon."
	balloon.update_icon()
	return balloon

/datum/ranch_breed/chicken/honker/honk/on_item_given(mob/living/simple_animal/ranch/R, obj/item/I, mob/user)
	if(!istype(I, /obj/item/clothing/mask/cigarette) || !user.drop_item(I))
		return FALSE
	R.xp += RANCH_CIG_XP
	R.visible_message("<span class='notice'>[R] snatches the cigarette from [user] and stares at it very seriously.</span>")
	qdel(I)
	return TRUE

/datum/ranch_breed/chicken/honker/cluwne
	id = RANCH_BREED_CLUWNE
	desc = "Something went terribly wrong with this one, and it is still laughing."
	chick_name = "sorry chick"
	hen_name = "cluwne hen"
	rooster_name = "cluwne rooster"
	favorite_flag = RANCH_FLAG_HONK
	negative_happiness = TRUE
	hyperaggressive = TRUE
	befriend_with_feed = FALSE
	befriend_with_pets = FALSE
	spell_types = list(/spell/targeted/equip_item/clown_mask)

/datum/ranch_breed/chicken/honker/cluwne/after_hatch(mob/living/simple_animal/ranch/R, obj/item/weapon/reagent_containers/food/snacks/egg/E)
	R.happiness = RANCH_CLUWNE_HAPPINESS

/datum/ranch_breed/chicken/raptor
	id = RANCH_BREED_RAPTOR
	desc = "Its eyes follow every move you make, and it clicks its claws against the floor."
	chick_name = "raptor chick"
	hen_name = "raptor hen"
	rooster_name = "raptor rooster"
	favorite_flag = RANCH_FLAG_CHICKEN_MEAT
	hens_fight = TRUE
	max_health = RANCH_RAPTOR_HEALTH
	melee_lower = RANCH_RAPTOR_CLAW_MIN
	melee_upper = RANCH_RAPTOR_CLAW_MAX

/datum/ranch_breed/chicken/raptor/apply(mob/living/simple_animal/ranch/R)
	..()
	R.hyperaggressive = R.gender == MALE

/datum/ranch_breed/chicken/raptor/on_melee_hit(mob/living/simple_animal/ranch/R, mob/living/target)
	if(prob(RANCH_RAPTOR_TACKLE_CHANCE))
		target.visible_message("<span class='danger'>[R] slams into [target] and bowls them over!</span>")
		target.Knockdown(RANCH_RAPTOR_TACKLE_STUN)

/datum/ranch_breed/chicken/robot
	id = RANCH_BREED_ROBOT
	egg_reagents = list(RANCH_EGG_ROBOT = RANCH_EGG_REAGENT_AMOUNT)
	desc = "It whirs faintly whenever it turns its head."
	chick_name = "tin chick"
	hen_name = "tin hen"
	rooster_name = "tin rooster"
	spell_types = list(/spell/aoe_turf/disable_tech/chicken)

/datum/ranch_breed/chicken/candy
	id = RANCH_BREED_CANDY
	egg_reagents = list(SUGAR = RANCH_EGG_CHEM_AMOUNT)
	desc = "It smells of burnt sugar, and it is a little too excited about everything."
	chick_name = "sugar chick"
	hen_name = "sugar hen"
	rooster_name = "sugar rooster"

/datum/ranch_breed/chicken/candy/apply(mob/living/simple_animal/ranch/R)
	..()
	// Speed changes every tick, so the value to give back is noted now
	R.body_undo["speed"] = R.speed

/datum/ranch_breed/chicken/candy/on_life(mob/living/simple_animal/ranch/R, mult)
	if(prob(RANCH_CANDY_RUSH_CHANCE))
		R.speed = RANCH_CANDY_RUSH_SPEED
		return
	R.speed = isnull(R.body_undo["speed"]) ? initial(R.speed) : R.body_undo["speed"]

// Candy and snow fathers make popsicle chicks of each other's eggs
/datum/ranch_breed/chicken/candy/special_hatch(obj/item/weapon/reagent_containers/food/snacks/egg/E)
	if(E.ranch_breed == RANCH_BREED_SNOW)
		return RANCH_BREED_POPSICLE

/datum/ranch_breed/chicken/sea
	id = RANCH_BREED_SEA
	egg_reagents = list(DEXALIN = RANCH_EGG_CHEM_AMOUNT)
	desc = "Its feathers are damp and smell faintly of brine."
	chick_name = "reef chick"
	hen_name = "reef hen"
	rooster_name = "reef rooster"

/datum/ranch_breed/chicken/dream
	id = RANCH_BREED_DREAM
	egg_reagents = list(RANCH_EGG_DREAM = RANCH_EGG_REAGENT_AMOUNT)
	desc = "It blinks slowly, as though half of it is somewhere else."
	chick_name = "drowsy chick"
	hen_name = "drowsy hen"
	rooster_name = "drowsy rooster"
	favorite_flag = RANCH_FLAG_SILKIE_BLACK
	hen_egg_cooldown = RANCH_EGG_COOLDOWN_SLOW
	rooster_egg_cooldown = RANCH_EGG_COOLDOWN_SLOW

// Birds of the cold: they mend in the chill, suffer in real heat and ice the floor as they walk
/datum/ranch_breed/chicken/frosty

/datum/ranch_breed/chicken/frosty/apply(mob/living/simple_animal/ranch/R)
	..()
	R.minbodytemp = 0

/datum/ranch_breed/chicken/frosty/on_life(mob/living/simple_animal/ranch/R, mult)
	var/turf/T = get_turf(R)
	if(!T)
		return
	var/datum/gas_mixture/air = T.return_air()
	if(air)
		if(air.temperature > RANCH_MELT_TEMP)
			R.adjustBruteLoss(RANCH_MELT_DAMAGE * mult)
		else if(air.temperature < T0C)
			R.adjustBruteLoss(-RANCH_FROST_HEAL * mult)
	var/turf/simulated/floor = T
	if(!R.is_child && istype(floor) && prob(RANCH_ICE_TRAIL_CHANCE))
		floor.wet(RANCH_ICE_TRAIL_TIME, TURF_WET_ICE)

/datum/ranch_breed/chicken/frosty/snow
	id = RANCH_BREED_SNOW
	egg_reagents = list(FROSTOIL = RANCH_EGG_CHEM_AMOUNT)
	desc = "Frost clings to its feathers."
	chick_name = "frost chick"
	hen_name = "frost hen"
	rooster_name = "frost rooster"

/datum/ranch_breed/chicken/frosty/snow/special_hatch(obj/item/weapon/reagent_containers/food/snacks/egg/E)
	if(E.ranch_breed == RANCH_BREED_CANDY)
		return RANCH_BREED_POPSICLE

/datum/ranch_breed/chicken/frosty/popsicle
	id = RANCH_BREED_POPSICLE
	egg_reagents = list(FROSTOIL = RANCH_EGG_CHEM_AMOUNT, SUGAR = RANCH_EGG_CHEM_AMOUNT, RANCH_EGG_POPSICLE = RANCH_EGG_REAGENT_AMOUNT)
	desc = "It is cold to look at, and somehow sticky."
	chick_name = "icicle chick"
	hen_name = "icicle hen"
	rooster_name = "icicle rooster"
	favorite_flag = RANCH_FLAG_ICECREAM

/datum/ranch_breed/chicken/pigeon
	id = RANCH_BREED_PIGEON
	desc = "It bobs its head as it walks and coos at nothing in particular."
	chick_name = "squab"
	hen_name = "pigeon"
	rooster_name = "pigeon"

/datum/ranch_breed/chicken/wizard
	id = RANCH_BREED_WIZARD
	egg_reagents = list(RANCH_EGG_WIZARD = RANCH_EGG_REAGENT_AMOUNT)
	desc = "It carries itself like it knows something you don't."
	chick_name = "apprentice chick"
	hen_name = "wizard hen"
	rooster_name = "wizard rooster"
	spell_types = list(/spell/targeted/projectile/magic_missile/ranch)
	// Spells unlocked by experience, which comes from being given money
	var/list/tier_two_spells = list(/spell/targeted/ice_barrage)
	var/list/tier_three_spells = list(/spell/targeted/projectile/dumbfire/fireball)

/datum/ranch_breed/chicken/wizard/apply(mob/living/simple_animal/ranch/R)
	..()
	grant_tier_spells(R)

/datum/ranch_breed/chicken/wizard/proc/grant_tier_spells(mob/living/simple_animal/ranch/R)
	if(R.is_child)
		return
	if(R.xp >= RANCH_WIZARD_TIER_TWO_XP)
		for(var/spell_type in tier_two_spells)
			R.learn_breed_spell(spell_type)
	if(R.xp >= RANCH_WIZARD_TIER_THREE_XP)
		for(var/spell_type in tier_three_spells)
			R.learn_breed_spell(spell_type)

/datum/ranch_breed/chicken/wizard/on_item_given(mob/living/simple_animal/ranch/R, obj/item/I, mob/user)
	if(!istype(I, /obj/item/weapon/spacecash) || !user.drop_item(I))
		return FALSE
	var/obj/item/weapon/spacecash/cash = I
	R.xp += cash.amount * cash.worth
	R.visible_message("<span class='notice'>[R] pecks the money out of [user]'s hand and tucks it away somewhere.</span>")
	grant_tier_spells(R)
	qdel(I)
	return TRUE

/datum/ranch_breed/chicken/wizard/on_death(mob/living/simple_animal/ranch/R, gibbed)
	new /obj/item/clothing/head/wizard(get_turf(R))

/datum/ranch_breed/chicken/balloon
	id = RANCH_BREED_BALLOON
	egg_reagents = list(HYDROGEN = RANCH_EGG_CHEM_AMOUNT)
	desc = "It is plump and buoyant, and bobs a little when it walks."
	chick_name = "balloon chick"
	hen_name = "balloon hen"
	rooster_name = "balloon rooster"
	favorite_flag = RANCH_FLAG_HYDROGEN
	hen_egg_cooldown = RANCH_EGG_COOLDOWN_SLOW
	rooster_egg_cooldown = RANCH_EGG_COOLDOWN_SLOW

/datum/ranch_breed/chicken/balloon/on_egg_set(obj/item/weapon/reagent_containers/food/snacks/egg/E)
	E.icon_state = "egg-balloon-blue"

// Filled with hydrogen, so a burn sets it off
/datum/ranch_breed/chicken/balloon/on_damage(mob/living/simple_animal/ranch/R, damage_type, amount)
	if(damage_type != BURN || amount <= 0)
		return
	R.visible_message("<span class='danger'>[R] goes off with a bang!</span>")
	explosion(get_turf(R), RANCH_BALLOON_NO_DEVASTATION_RANGE, RANCH_BALLOON_NO_HEAVY_RANGE, RANCH_BALLOON_BLAST_LIGHT, RANCH_BALLOON_NO_FLASH_RANGE)
	R.gib(FALSE, FALSE)

/datum/ranch_breed/chicken/brittle
	var/shard_type = /obj/item/weapon/shard
	var/shatter_damage = RANCH_GLASS_SHATTER_DAMAGE

/datum/ranch_breed/chicken/brittle/on_damage(mob/living/simple_animal/ranch/R, damage_type, amount)
	if(amount < shatter_damage)
		return
	var/turf/T = get_turf(R)
	for(var/i in 1 to RANCH_GLASS_SHARDS)
		new shard_type(T)
	R.visible_message("<span class='danger'>[R] shatters in a burst of shards!</span>")
	R.gib(FALSE, FALSE)

/datum/ranch_breed/chicken/brittle/glass
	id = RANCH_BREED_GLASS
	desc = "You can see right through it, and it does not look sturdy."
	chick_name = "crystal chick"
	hen_name = "crystal hen"
	rooster_name = "crystal rooster"
	evolution_types = list(
		/datum/ranch_evolution/feed/stone,
		/datum/ranch_evolution/feed/wizard,
	)

// A glass bird only brews what the basic chemical dispenser gives anyone, so an injected rare reagent is never copied.
// initial() returns nothing for a list var, so the list is read off a throwaway dispenser once.
var/global/list/ranch_brewable_reagents

/datum/ranch_breed/chicken/brittle/glass/after_hatch(mob/living/simple_animal/ranch/R, obj/item/weapon/reagent_containers/food/snacks/egg/E)
	if(!ranch_brewable_reagents)
		var/obj/machinery/chem_dispenser/dispenser = new
		ranch_brewable_reagents = dispenser.dispensable_reagents.Copy()
		qdel(dispenser)
	var/list/brewable = list()
	for(var/datum/reagent/reagent in E.reagents.reagent_list)
		if(reagent.id in ranch_brewable_reagents)
			brewable.Add(reagent.id)
	R.breed_reagent_id = brewable.len ? pick(brewable) : RANCH_GLASS_DEFAULT_REAGENT
	R.apply_breed()

/datum/ranch_breed/chicken/brittle/glass/apply(mob/living/simple_animal/ranch/R)
	..()
	if(R.breed_reagent_id)
		var/datum/reagent/brewed = chemical_reagents_list[R.breed_reagent_id]
		R.color = brewed.color

/datum/ranch_breed/chicken/brittle/glass/make_egg(mob/living/simple_animal/ranch/layer, turf/T)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/E = ..()
	if(layer.breed_reagent_id)
		E.reagents.add_reagent(layer.breed_reagent_id, RANCH_GLASS_EGG_REAGENT_AMOUNT)
	return E

/datum/ranch_breed/chicken/brittle/stone
	id = RANCH_BREED_STONE
	desc = "Its feathers have the grain of a worn pebble."
	chick_name = "stone chick"
	hen_name = "stone hen"
	rooster_name = "stone rooster"
	max_health = RANCH_STONE_HEALTH
	shard_type = /obj/item/weapon/shard/plasma
	shatter_damage = RANCH_STONE_SHATTER_DAMAGE
	evolution_types = list(/datum/ranch_evolution/feed/cockatrice)

// Egg-only: no bird of this breed exists, its eggs hatch the existing cockatrice
/datum/ranch_breed/chicken/cockatrice
	id = RANCH_BREED_COCKATRICE
	hatch_type = /mob/living/simple_animal/hostile/retaliate/cockatrice/chick

/datum/ranch_breed/chicken/cockatrice/make_egg(mob/living/simple_animal/ranch/layer, turf/T)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/cockatrice/E = new(T)
	E.set_ranch_breed(id, layer.happiness / RANCH_EGG_HAPPY_DIVISOR)
	return E

/datum/ranch_breed/chicken/cockatrice/on_egg_set(obj/item/weapon/reagent_containers/food/snacks/egg/E)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/cockatrice/egg_type = /obj/item/weapon/reagent_containers/food/snacks/egg/cockatrice
	E.icon = initial(E.icon)
	E.icon_state = initial(egg_type.icon_state)
	E.name = initial(egg_type.name)
	E.desc = initial(egg_type.desc)
	if(!E.reagents.has_reagent(PETRITRICIN))
		E.reagents.add_reagent(PETRITRICIN, rand(RANCH_COCKATRICE_VENOM_MIN, RANCH_COCKATRICE_VENOM_MAX) / RANCH_COCKATRICE_VENOM_DIVISOR)

/datum/ranch_breed/chicken/ghost
	id = RANCH_BREED_GHOST
	egg_reagents = list(RANCH_EGG_GHOST = RANCH_EGG_REAGENT_AMOUNT)
	desc = "You can almost see through it."
	chick_name = "pale chick"
	hen_name = "pale hen"
	rooster_name = "pale rooster"
	immortal = TRUE
	hyperaggressive = TRUE
	befriend_with_feed = FALSE
	befriend_with_pets = FALSE

/datum/ranch_breed/chicken/ghost/apply(mob/living/simple_animal/ranch/R)
	..()
	R.alpha = RANCH_GHOST_ALPHA

/datum/ranch_breed/chicken/mime
	id = RANCH_BREED_MIME
	egg_reagents = list(RANCH_EGG_MIME = RANCH_EGG_REAGENT_AMOUNT)
	desc = "It does not make a sound. It stares at you, and it is clearly waiting for you to notice."
	chick_name = "mime chick"
	hen_name = "mime hen"
	rooster_name = "mime rooster"
	favorite_flag = RANCH_FLAG_NICOTINE
	spell_types = list(/spell/aoe_turf/conjure/forcewall/mime)

// Immortal birds of which only one may live at a time. If one is killed, the same bird appears again where it fell.
/datum/ranch_breed/chicken/temporal
	immortal = TRUE
	unique = TRUE
	// Breeds that make this one unwelcome while they live
	var/list/displaced_by = list(RANCH_BREED_POWER_BLUE, RANCH_BREED_POWER_GOLD)

/datum/ranch_breed/chicken/temporal/can_hatch()
	var/list/blockers = living_of_breeds(displaced_by)
	return ..() && !blockers.len

/datum/ranch_breed/chicken/temporal/proc/living_of_breeds(list/breed_ids)
	var/list/found = list()
	for(var/mob/living/simple_animal/ranch/R in ranch_animals)
		if(R.stat != DEAD && (R.breed.id in breed_ids))
			found.Add(R)
	return found

/datum/ranch_breed/chicken/temporal/on_death(mob/living/simple_animal/ranch/R, gibbed)
	var/turf/T = get_turf(R)
	if(!T)
		return
	R.visible_message("<span class='notice'>[R] flickers out, and in the same moment another just like it is standing there.</span>")
	var/mob/living/simple_animal/ranch/next = spawn_adult_chicken(T, id, R.gender)
	next.name = R.name
	next.real_name = R.real_name
	next.named = R.named
	next.keep_name = R.keep_name
	next.xp = R.xp
	qdel(R)

/datum/ranch_breed/chicken/temporal/time
	id = RANCH_BREED_TIME
	egg_reagents = list(RANCH_EGG_TIME = RANCH_EGG_REAGENT_AMOUNT)
	desc = "Its movements seem to arrive a little before or after they should."
	chick_name = "tick chick"
	hen_name = "tick hen"
	rooster_name = "tick rooster"

/datum/ranch_breed/chicken/temporal/time/special_hatch(obj/item/weapon/reagent_containers/food/snacks/egg/E)
	if(E.ranch_breed == RANCH_BREED_SPACE)
		return RANCH_BREED_POWER_GOLD

/datum/ranch_breed/chicken/temporal/space
	id = RANCH_BREED_SPACE
	egg_reagents = list(RANCH_EGG_SPACE = RANCH_EGG_REAGENT_AMOUNT)
	desc = "There is a little piece of the night sky in its feathers."
	chick_name = "star chick"
	hen_name = "star hen"
	rooster_name = "star rooster"

/datum/ranch_breed/chicken/temporal/space/special_hatch(obj/item/weapon/reagent_containers/food/snacks/egg/E)
	if(E.ranch_breed == RANCH_BREED_TIME)
		return RANCH_BREED_POWER_BLUE

// Roosters of the blue and gold lines come with a hen of the other line. They clear out time and space birds, and neither outlives the other.
/datum/ranch_breed/chicken/temporal/power
	displaced_by = list()
	gender_balance = RANCH_GENDER_ALL_MALE
	max_health = RANCH_POWER_HEALTH
	melee_lower = RANCH_POWER_CLAW_MIN
	melee_upper = RANCH_POWER_CLAW_MAX
	spell_types = list(/spell/aoe_turf/blink)
	egg_reagents = list(RANCH_EGG_POWER = RANCH_EGG_REAGENT_AMOUNT)
	var/partner_breed

/datum/ranch_breed/chicken/temporal/power/after_hatch(mob/living/simple_animal/ranch/R, obj/item/weapon/reagent_containers/food/snacks/egg/E)
	for(var/mob/living/simple_animal/ranch/rival in living_of_breeds(list(RANCH_BREED_TIME, RANCH_BREED_SPACE)))
		qdel(rival)
	if(R.gender != MALE)
		return
	var/mob/living/simple_animal/ranch/hen = spawn_adult_chicken(get_turf(R), partner_breed, FEMALE)
	R.partner = hen
	hen.partner = R

// They leave an egg of their line rather than coming back at once
/datum/ranch_breed/chicken/temporal/power/on_death(mob/living/simple_animal/ranch/R, gibbed)
	var/mob/living/simple_animal/ranch/mate = R.partner
	R.partner = null
	if(mate)
		mate.partner = null
		mate.death()
	var/turf/T = get_turf(R)
	if(T)
		make_egg(R, T)

/datum/ranch_breed/chicken/temporal/power/blue
	id = RANCH_BREED_POWER_BLUE
	desc = "Something about it pulls at the air around it."
	chick_name = "azure chick"
	hen_name = "azure hen"
	rooster_name = "azure rooster"
	partner_breed = RANCH_BREED_POWER_GOLD

/datum/ranch_breed/chicken/temporal/power/gold
	id = RANCH_BREED_POWER_GOLD
	desc = "Something about it makes the hour feel later than it is."
	chick_name = "radiant chick"
	hen_name = "radiant hen"
	rooster_name = "radiant rooster"
	partner_breed = RANCH_BREED_POWER_BLUE

#undef RANCH_PRIORITY_RAPTOR
#undef RANCH_PRIORITY_ROBOT
#undef RANCH_PRIORITY_SNOW
#undef RANCH_PRIORITY_PIGEON
#undef RANCH_PRIORITY_STONE
#undef RANCH_PRIORITY_CANDY
#undef RANCH_PRIORITY_SEA
#undef RANCH_PRIORITY_WIZARD
#undef RANCH_PRIORITY_BALLOON
#undef RANCH_PRIORITY_GLASS
#undef RANCH_PRIORITY_SPICY
#undef RANCH_PRIORITY_SILKIE_BLACK
#undef RANCH_PRIORITY_HONK
#undef RANCH_PRIORITY_COCKATRICE
#undef RANCH_PRIORITY_CLUWNE
#undef RANCH_PRIORITY_MIME
#undef RANCH_CLUWNE_EVOLVE_HAPPINESS
#undef RANCH_HONK_CHANCE_BASE
#undef RANCH_HONK_CHANCE_PER_TICK
#undef RANCH_RAPTOR_HEALTH
#undef RANCH_RAPTOR_CLAW_MIN
#undef RANCH_RAPTOR_CLAW_MAX
#undef RANCH_RAPTOR_TACKLE_CHANCE
#undef RANCH_RAPTOR_TACKLE_STUN
#undef RANCH_CANDY_RUSH_CHANCE
#undef RANCH_CANDY_RUSH_SPEED
#undef RANCH_MELT_TEMP
#undef RANCH_MELT_DAMAGE
#undef RANCH_FROST_HEAL
#undef RANCH_ICE_TRAIL_CHANCE
#undef RANCH_ICE_TRAIL_TIME
#undef RANCH_GLASS_EGG_REAGENT_AMOUNT
#undef RANCH_GLASS_SHARDS
#undef RANCH_GLASS_DEFAULT_REAGENT
#undef RANCH_STONE_HEALTH
#undef RANCH_GHOST_ALPHA
#undef RANCH_POWER_HEALTH
#undef RANCH_POWER_CLAW_MIN
#undef RANCH_POWER_CLAW_MAX
