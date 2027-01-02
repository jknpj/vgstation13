var/global/list/ranch_breeds = list()

/proc/get_ranch_breed(id)
	if(!ranch_breeds.len)
		for(var/breed_path in subtypesof(/datum/ranch_breed))
			var/datum/ranch_breed/B = new breed_path
			if(B.id)
				ranch_breeds[B.id] = B
	return ranch_breeds[id]

// One shared instance per breed. Mobs point at it, so breeds add no mob subtypes.
/datum/ranch_breed
	var/id
	var/chick_name = "chick"
	var/hen_name = "hen"
	var/rooster_name = "rooster"
	var/desc
	var/icon = 'goon/icons/mob/ranch/chickens.dmi'
	var/favorite_flag = RANCH_FLAG_RICE
	var/list/evolution_types = list()
	var/list/evolutions = list()
	var/hen_egg_cooldown = RANCH_EGG_COOLDOWN_HEN
	var/rooster_egg_cooldown = RANCH_EGG_COOLDOWN_ROOSTER
	var/gender_balance = RANCH_GENDER_BALANCE_DEFAULT
	var/immortal = FALSE
	var/negative_happiness = FALSE
	var/hyperaggressive = FALSE
	var/hens_fight = FALSE
	var/befriend_with_feed = TRUE
	var/befriend_with_pets = TRUE
	var/feather_color = "white"
	var/hatch_type = /mob/living/simple_animal/chick
	var/unique = FALSE
	var/max_health
	var/melee_lower
	var/melee_upper
	var/list/spell_types = list()
	var/list/egg_reagents = list()

/datum/ranch_breed/New()
	..()
	for(var/evolution_type in evolution_types)
		evolutions.Add(new evolution_type)

// Copies the breed's stats and flags onto the mob, so shared code reads mob vars and never the breed type
/datum/ranch_breed/proc/apply(mob/living/simple_animal/ranch/R)
	R.immortal = immortal
	R.negative_happiness = negative_happiness
	R.hyperaggressive = hyperaggressive
	R.hens_fight = hens_fight
	R.befriend_with_feed = befriend_with_feed
	R.befriend_with_pets = befriend_with_pets
	R.favorite_flag = favorite_flag
	if(R.is_child)
		return
	if(max_health)
		R.maxHealth = max_health
		R.health = max_health
	if(melee_upper)
		R.melee_damage_lower = melee_lower
		R.melee_damage_upper = melee_upper
	for(var/spell_type in spell_types)
		R.learn_breed_spell(spell_type)

/datum/ranch_breed/proc/can_hatch()
	if(!unique)
		return TRUE
	for(var/mob/living/simple_animal/ranch/R in ranch_animals)
		if(R.breed == src && R.stat != DEAD)
			return FALSE
	return TRUE

/datum/ranch_breed/proc/on_item_given(mob/living/simple_animal/ranch/R, obj/item/I, mob/user)
	return FALSE

/datum/ranch_breed/proc/on_damage(mob/living/simple_animal/ranch/R, damage_type, amount)
	return

/datum/ranch_breed/proc/on_melee_hit(mob/living/simple_animal/ranch/R, mob/living/target)
	return

/datum/ranch_breed/proc/on_senior(mob/living/simple_animal/ranch/R)
	return

/datum/ranch_breed/proc/on_egg_set(obj/item/weapon/reagent_containers/food/snacks/egg/E)
	return

/proc/spawn_adult_chicken(turf/T, breed_id, gender)
	var/mob/living/simple_animal/chicken/C = new(T)
	C.breed_id = breed_id
	C.gender = gender
	C.apply_breed()
	return C

var/global/list/ranch_egg_catalysts = list(
	/obj/item/bluespace_crystal = RANCH_BREED_SPACE,
	/obj/item/pocketwatch/luna_dial = RANCH_BREED_TIME,
)

/datum/ranch_breed/proc/on_life(mob/living/simple_animal/ranch/R, mult)
	return

/datum/ranch_breed/proc/on_death(mob/living/simple_animal/ranch/R, gibbed)
	return

/datum/ranch_breed/proc/after_hatch(mob/living/simple_animal/ranch/R, obj/item/weapon/reagent_containers/food/snacks/egg/E)
	return

/datum/ranch_breed/proc/special_hatch(obj/item/weapon/reagent_containers/food/snacks/egg/E)
	return null

/datum/ranch_breed/proc/on_happiness_change(mob/living/simple_animal/ranch/R, amount)
	return amount

/datum/ranch_breed/proc/make_egg(mob/living/simple_animal/ranch/layer, turf/T)
	var/obj/item/weapon/reagent_containers/food/snacks/egg/E = new(T)
	E.set_ranch_breed(id, layer.happiness / RANCH_EGG_HAPPY_DIVISOR)
	return E

/datum/ranch_breed/chicken

// Evolutions change the breed of the eggs a chicken lays. Only changes_self ones change the chicken.
/datum/ranch_evolution
	var/priority = 0
	var/result_breed
	var/masc_only = FALSE
	var/fem_only = FALSE
	var/changes_self = FALSE

/datum/ranch_evolution/proc/conditions(mob/living/simple_animal/ranch/R)
	if(R.stat == DEAD)
		return FALSE
	if(masc_only && R.gender != MALE)
		return FALSE
	if(fem_only && R.gender != FEMALE)
		return FALSE
	return TRUE

/datum/ranch_evolution/feed
	var/flag
	var/threshold = RANCH_FEED_EVOLVE_THRESHOLD

/datum/ranch_evolution/feed/conditions(mob/living/simple_animal/ranch/R)
	return ..() && R.feed_counts[flag] >= threshold

/datum/ranch_evolution/feed_multi
	var/list/flag_thresholds = list()

/datum/ranch_evolution/feed_multi/conditions(mob/living/simple_animal/ranch/R)
	if(!..())
		return FALSE
	for(var/flag in flag_thresholds)
		if(R.feed_counts[flag] < flag_thresholds[flag])
			return FALSE
	return TRUE

/datum/ranch_evolution/happiness_above
	var/threshold

/datum/ranch_evolution/happiness_above/conditions(mob/living/simple_animal/ranch/R)
	return ..() && R.happiness > threshold

/datum/ranch_evolution/happiness_below
	var/threshold

/datum/ranch_evolution/happiness_below/conditions(mob/living/simple_animal/ranch/R)
	return ..() && R.happiness < threshold

/datum/ranch_evolution/xp
	var/threshold

/datum/ranch_evolution/xp/conditions(mob/living/simple_animal/ranch/R)
	return ..() && R.xp >= threshold
