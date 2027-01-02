// Sheep colour and the tint of the wool it gives. Lambs inherit the colour through give_birth().
var/global/list/ranch_sheep_colours = list(
	"white" = RANCH_WOOL_WHITE,
	"brown" = RANCH_WOOL_BROWN,
	"gold" = RANCH_WOOL_GOLD,
	"black" = RANCH_WOOL_BLACK,
)

var/global/list/ranch_sheep_types = typesof(/mob/living/simple_animal/sheep) | typesof(/mob/living/simple_animal/lamb)

/datum/ranch_breed/sheep
	id = RANCH_BREED_SHEEP
	chick_name = "lamb"
	hen_name = "ewe"
	rooster_name = "ram"
	icon = 'goon/icons/mob/ranch/sheep.dmi'
	favorite_flag = RANCH_FLAG_WHEAT

/mob/living/simple_animal/lamb
	parent_type = /mob/living/simple_animal/ranch
	name = "lamb"
	desc = "A small, wobbly ball of fluff."
	icon = 'goon/icons/mob/ranch/sheep.dmi'
	icon_state = "sheep-white-lamb"
	icon_living = "sheep-white-lamb"
	icon_dead = "sheep-white-lamb-dead"
	speak = list("Baa.", "Meh!")
	speak_emote = list("bleats")
	emote_hear = list("bleats")
	emote_see = list("bounces on stiff legs", "nibbles at a tuft of grass")
	speak_chance = 2
	turns_per_move = 3
	species_type = /mob/living/simple_animal/sheep
	response_help = "pets"
	response_disarm = "gently pushes aside"
	response_harm = "kicks"
	attacktext = "kicks"
	health = RANCH_LAMB_HEALTH
	maxHealth = RANCH_LAMB_HEALTH
	breed_id = RANCH_BREED_SHEEP
	favorite_flag = RANCH_FLAG_WHEAT
	crowded_minimum = RANCH_CROWDED_SHEEP
	is_child = TRUE
	size = SIZE_SMALL
	speak_override = TRUE
	pet_messages = list("butts its head against your palm.", "bounces happily.")

/mob/living/simple_animal/lamb/New()
	if(!colour)
		colour = pick(ranch_sheep_colours)
	..()

/mob/living/simple_animal/lamb/get_stage_name()
	return breed.chick_name

/mob/living/simple_animal/lamb/update_icon()
	if(!breed)
		return
	set_ranch_icon(breed.icon, "sheep-[colour]-lamb", "sheep-[colour]-lamb-dead")

/mob/living/simple_animal/lamb/get_butchering_products()
	return list(/datum/butchering_product/skin)

/mob/living/simple_animal/sheep
	parent_type = /mob/living/simple_animal/ranch
	name = "sheep"
	desc = "Soft, woolly and none too bright."
	icon = 'goon/icons/mob/ranch/sheep.dmi'
	icon_state = "sheep-white-ewe"
	icon_living = "sheep-white-ewe"
	icon_dead = "sheep-white-ewe-dead"
	speak = list("Baa.", "Baaaah!", "Meh.")
	speak_emote = list("bleats")
	emote_hear = list("bleats")
	emote_see = list("grinds its jaw thoughtfully", "stares into the middle distance")
	speak_chance = 1
	turns_per_move = 5
	species_type = /mob/living/simple_animal/sheep
	childtype = /mob/living/simple_animal/lamb
	response_help = "pets"
	response_disarm = "gently pushes aside"
	response_harm = "kicks"
	attacktext = "butts"
	melee_damage_lower = RANCH_HOOF_DAMAGE_MIN
	melee_damage_upper = RANCH_HOOF_DAMAGE_MAX
	health = RANCH_SHEEP_HEALTH
	maxHealth = RANCH_SHEEP_HEALTH
	age = RANCH_ADULT_AGE
	breed_id = RANCH_BREED_SHEEP
	favorite_flag = RANCH_FLAG_WHEAT
	crowded_minimum = RANCH_CROWDED_SHEEP
	size = SIZE_NORMAL
	speak_override = TRUE
	pet_messages = list("presses its woolly head into your hand.", "leans into the scratch.")
	var/wool_grown = TRUE
	var/wool_counter = 0
	var/shear_time = RANCH_SHEAR_TIME
	// RANCH_PREFERENCE_* bits: what the sheep is willing to pair with. Zero means nobody.
	var/gender_preference = 0
	var/next_mate_try = 0
	var/next_child_time = 0
	// The sheep that a bond or a birth is being settled with once busy_until has passed
	var/mob/living/simple_animal/sheep/pair_target
	var/pair_kind

/mob/living/simple_animal/sheep/New()
	if(!colour)
		colour = pick(ranch_sheep_colours)
	var/preference_roll = rand(1, RANCH_PREFERENCE_ROLL_MAX)
	if(preference_roll <= RANCH_PREFERENCE_SAME_ROLL)
		gender_preference = RANCH_PREFERENCE_SAME
	else if(preference_roll <= RANCH_PREFERENCE_BOTH_ROLL)
		gender_preference = RANCH_PREFERENCE_SAME | RANCH_PREFERENCE_DIFF
	else if(preference_roll > RANCH_PREFERENCE_NONE_ROLL)
		gender_preference = RANCH_PREFERENCE_DIFF
	..()

/mob/living/simple_animal/sheep/Destroy()
	for(var/mob/living/simple_animal/sheep/S in ranch_animals)
		if(S.pair_target == src)
			S.pair_target = null
	pair_target = null
	return ..()

/mob/living/simple_animal/sheep/get_stage_name()
	return gender == MALE ? breed.rooster_name : breed.hen_name

/mob/living/simple_animal/sheep/update_icon()
	if(!breed)
		return
	var/role = gender == MALE ? "ram" : "ewe"
	set_ranch_icon(breed.icon, "sheep-[colour]-[role][wool_grown ? "" : "-shorn"]", "sheep-[colour]-[role]-dead")

/mob/living/simple_animal/sheep/get_butchering_products()
	return list(/datum/butchering_product/skin)

/mob/living/simple_animal/sheep/examine(mob/user, size = "", show_name = TRUE, show_icon = TRUE)
	. = ..()
	if(stat == DEAD)
		return
	if(wool_grown)
		to_chat(user, "<span class='info'>Its fleece hangs thick and heavy.</span>")
	else
		to_chat(user, "<span class='info'>Its fleece has been clipped down to stubble.</span>")

/mob/living/simple_animal/sheep/special_feed_behavior(flag, list/amounts)
	if(flag == RANCH_FLAG_CHICKEN_MEAT || flag == RANCH_FLAG_RAPTOR)
		sicken_on_feed(amounts)
	else
		..()

/mob/living/simple_animal/sheep/ranch_tick(mult)
	. = ..()
	if(gcDestroyed || stat == DEAD || wool_grown)
		return
	wool_counter += mult
	if(wool_counter < RANCH_WOOL_MIN_COUNT)
		return
	if(wool_counter >= RANCH_WOOL_MAX_COUNT || prob(produce_chance(wool_counter)))
		wool_grown = TRUE
		wool_counter = 0
		update_icon()
		visible_message("<span class='notice'>[src]'s fleece has grown back in.</span>")

/mob/living/simple_animal/sheep/attackby(obj/item/O, mob/user, no_delay = FALSE, originator = null)
	if(stat == DEAD || user.a_intent == I_HURT || !O.is_wirecutter(user))
		return ..()
	if(!wool_grown)
		to_chat(user, "<span class='notice'>There is not enough fleece on [src] to be worth clipping yet.</span>")
		return TRUE
	O.playtoolsound(src, RANCH_SFX_VOLUME)
	user.visible_message("<span class='notice'>[user] starts clipping the fleece off [src].</span>", "<span class='notice'>You start clipping the fleece off [src].</span>")
	// do_after() gives up when the sheep wanders off, so it is held still
	var/held_until = busy_until
	var/was_held = stop_automated_movement
	busy_until = world.time + shear_time
	stop_automated_movement = TRUE
	walk(src, 0)
	var/finished = do_after(user, src, shear_time)
	busy_until = held_until
	stop_automated_movement = was_held
	if(stat == DEAD || !wool_grown)
		return TRUE
	if(!finished)
		to_chat(user, "<span class='notice'>[src] shies away before you can finish clipping.</span>")
		return TRUE
	wool_grown = FALSE
	wool_counter = 0
	drop_dyed_stack(/obj/item/stack/sheet/wool, get_turf(src), RANCH_WOOL_PER_SHEAR, ranch_sheep_colours[colour])
	update_icon()
	user.visible_message("<span class='notice'>[user] clips the fleece off [src].</span>", "<span class='notice'>You clip the fleece off [src].</span>")
	return TRUE

/mob/living/simple_animal/sheep/proc/can_pair_with(mob/living/simple_animal/sheep/other)
	if(other == src || other.gcDestroyed || other.stat == DEAD || other.is_senior)
		return FALSE
	var/wanted = gender == other.gender ? RANCH_PREFERENCE_SAME : RANCH_PREFERENCE_DIFF
	return (gender_preference & wanted) && (other.gender_preference & wanted)

/mob/living/simple_animal/sheep/proc/ready_to_bond()
	return !is_senior && happiness >= RANCH_MATE_HAPPY && hunger < RANCH_MATE_HUNGER

// Both sheep stand still for a while, then the initiator settles the matter in ranch_goal()
/mob/living/simple_animal/sheep/proc/start_pairing(mob/living/simple_animal/sheep/other, kind)
	pair_target = other
	pair_kind = kind
	busy_until = world.time + RANCH_MATE_TIME
	other.busy_until = busy_until
	visible_message("<span class='notice'>[src] sidles up to [other] and the two stand close together.</span>")

/mob/living/simple_animal/sheep/ranch_goal()
	if(client)
		return FALSE
	if(mate && (mate.gcDestroyed || mate.stat == DEAD))
		mate = null
	if(mate && (is_senior || mate.is_senior))
		if(mate.mate == src)
			mate.mate = null
		mate = null
	if(is_senior)
		pair_target = null
		return FALSE
	if(pair_target)
		var/mob/living/simple_animal/sheep/other = pair_target
		var/kind = pair_kind
		pair_target = null
		if(other.gcDestroyed || other.stat == DEAD || get_dist(src, other) > RANCH_MATE_REACH)
			return FALSE
		var/agreed
		if(kind == RANCH_PAIR_BOND)
			agreed = !mate && !other.mate && other.ready_to_bond() && can_pair_with(other)
		else
			agreed = mate == other && !has_baby() && !other.has_baby() && other.ready_to_bond() && !animal_cap_reached(ranch_sheep_types, src)
		if(!agreed)
			visible_message("<span class='notice'>[other] turns away from [src].</span>")
			change_happiness(-RANCH_REFUSAL_UNHAPPY)
			next_mate_try = world.time + RANCH_MATE_RETRY_DELAY
			return FALSE
		// A good moment lifts both moods, and the pair settle on the same one
		change_happiness(RANCH_BOND_HAPPY)
		other.change_happiness(RANCH_BOND_HAPPY)
		happiness = (happiness + other.happiness) / 2
		other.happiness = happiness
		if(kind == RANCH_PAIR_BOND)
			mate = other
			other.mate = src
			visible_message("<span class='notice'>[src] and [other] settle in beside each other.</span>")
			return TRUE
		var/mob/living/simple_animal/sheep/source = prob(RANCH_PARENT_PICK_CHANCE) ? src : other
		var/mob/living/simple_animal/lamb/child = source.give_birth()
		next_child_time = world.time + RANCH_CHILD_COOLDOWN
		other.next_child_time = next_child_time
		if(istype(child))
			child.parent = src
			baby = child
			other.baby = child
			visible_message("<span class='notice'>A wobbly lamb has arrived beside [src].</span>")
		return TRUE

	if(!mate)
		if(!ready_to_bond() || !gender_preference || world.time < next_mate_try)
			return FALSE
		var/list/candidates = list()
		for(var/mob/living/simple_animal/sheep/S in view(RANCH_MATE_SEARCH_RANGE, src))
			if(!S.mate && world.time >= S.busy_until && can_pair_with(S))
				candidates.Add(S)
		var/mob/living/simple_animal/sheep/suitor = nearest_of(candidates)
		if(!suitor)
			return FALSE
		if(get_dist(src, suitor) > RANCH_MATE_REACH)
			move_toward_goal(suitor, RANCH_MATE_REACH)
		else
			start_pairing(suitor, RANCH_PAIR_BOND)
		return TRUE

	var/mob/living/simple_animal/sheep/partner_sheep = mate
	var/ready_for_lamb = world.time >= next_child_time && world.time >= partner_sheep.next_child_time && world.time >= partner_sheep.busy_until \
		&& happiness >= RANCH_CHILD_HAPPY && partner_sheep.happiness >= RANCH_CHILD_HAPPY && !has_baby() && !partner_sheep.has_baby() \
		&& get_dist(src, partner_sheep) <= RANCH_CHILD_RANGE && !animal_cap_reached(ranch_sheep_types, src)
	if(ready_for_lamb)
		if(get_dist(src, partner_sheep) > RANCH_MATE_REACH)
			move_toward_goal(partner_sheep, RANCH_MATE_REACH)
		else
			start_pairing(partner_sheep, RANCH_PAIR_BIRTH)
		return TRUE
	if((partner_sheep in view(RANCH_FOLLOW_MATE_VIEW, src)) && get_dist(src, partner_sheep) > RANCH_FOLLOW_MATE_DISTANCE)
		move_toward_goal(partner_sheep, RANCH_FOLLOW_MATE_DISTANCE)
		return TRUE
	return FALSE
