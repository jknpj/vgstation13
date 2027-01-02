var/global/list/ranch_animals = list()
var/global/list/ranch_body_vars = list("alpha", "color", "speed", "minbodytemp", "maxbodytemp", "burn_damage_modifier", "melee_damage_lower", "melee_damage_upper", "maxHealth")

/mob/living/simple_animal/ranch
	can_breed = FALSE
	faction = "ranch"
	var/datum/ranch_breed/breed
	var/breed_id = RANCH_BREED_WHITE
	var/age = 0
	var/happiness = 0
	var/hunger = 0
	var/is_child = FALSE
	var/is_senior = FALSE
	var/immortal = FALSE
	var/negative_happiness = FALSE
	var/reacting_to_damage = FALSE
	var/next_feed_search = 0
	var/keep_desc = FALSE
	var/hyperaggressive = FALSE
	var/hens_fight = FALSE
	var/befriend_with_feed = TRUE
	var/befriend_with_pets = TRUE
	var/favorite_flag = RANCH_FLAG_RICE
	var/named = FALSE
	var/xp = 0
	var/breed_reagent_id
	// The mate a pair of power chickens share, so neither outlives the other
	var/mob/living/simple_animal/ranch/partner
	// Spells the breed gave, so a breed change can take them back
	var/list/breed_spells = list()
	var/list/body_undo = list()
	// What the breed set each var to, so a change made after that is not undone
	var/list/body_set = list()
	// Stops the breed from renaming the animal on growth, for names somebody gave it
	var/keep_name = FALSE
	var/crowded_minimum = RANCH_CROWDED_CHICKEN
	var/list/feed_counts = list()
	var/list/shit_list = list()
	var/list/friends = list()
	var/mob/living/simple_animal/ranch/parent
	var/mob/living/simple_animal/ranch/mate
	var/mob/living/simple_animal/ranch/baby
	// While world.time is below this, the animal stands still and the AI leaves it alone
	var/busy_until = 0
	var/list/pet_messages = list("looks pleased.")
	var/last_ranch_tick = 0
	var/last_eat_time = 0
	var/goal_deadline = 0
	var/ranch_ticks = 0
	// Spreads the crowding checks of a herd over different ticks, without drawing from the random stream
	var/crowd_offset = 0
	var/crowd_time = 0

/mob/living/simple_animal/ranch/New()
	..()
	ranch_animals.Add(src)
	last_ranch_tick = world.time
	crowd_offset = ranch_animals.len % RANCH_CROWD_CHECK_TICKS
	// A name set before New() came from a map, so the breed must not overwrite it
	if(name != initial(name))
		keep_name = TRUE
	if(desc != initial(desc))
		keep_desc = TRUE
	roll_gender()
	apply_breed()

/mob/living/simple_animal/ranch/Destroy()
	ranch_animals.Remove(src)
	for(var/mob/living/simple_animal/ranch/R in ranch_animals)
		R.friends.Remove(src)
		R.shit_list.Remove(src)
		if(R.parent == src)
			R.parent = null
		if(R.mate == src)
			R.mate = null
		if(R.baby == src)
			R.baby = null
	friends.Cut()
	shit_list.Cut()
	parent = null
	mate = null
	baby = null
	forget_breed_spells()
	if(partner && partner.partner == src)
		partner.partner = null
	partner = null
	return ..()

/mob/living/simple_animal/ranch/proc/learn_breed_spell(spell_type)
	if(locate(spell_type) in breed_spells)
		return
	var/spell/S = new spell_type
	// Animals wear no robes and speak no incantations
	S.spell_flags &= ~NEEDSCLOTHES
	if(S.invocation_type != SP_INV_EMOTE)
		S.invocation_type = SP_INV_NONE
	add_spell(S)
	breed_spells.Add(S)

/mob/living/simple_animal/ranch/proc/forget_breed_spells()
	for(var/spell/S in breed_spells)
		remove_spell(S)
		spell_list.Remove(S)
		qdel(S)
	breed_spells.Cut()

/mob/living/simple_animal/ranch/proc/apply_breed()
	forget_breed_spells()
	// Only what the last breed changed is given back, as the values before it may come from a map or an admin
	var/old_max_health = maxHealth
	for(var/body_var in body_undo)
		if(!(body_var in body_set) || vars[body_var] == body_set[body_var])
			vars[body_var] = body_undo[body_var]
	body_undo.Cut()
	body_set.Cut()
	if(maxHealth < old_max_health)
		health = min(health, maxHealth)
	breed = get_ranch_breed(breed_id)
	var/list/body_before = list()
	for(var/body_var in ranch_body_vars)
		body_before[body_var] = vars[body_var]
	breed.apply(src)
	for(var/body_var in ranch_body_vars)
		if(vars[body_var] != body_before[body_var])
			body_undo[body_var] = body_before[body_var]
			body_set[body_var] = vars[body_var]
	if(!keep_name)
		name = get_stage_name()
		real_name = name
	update_icon()

/mob/living/simple_animal/ranch/proc/set_ranch_icon(icon_file, living_state, dead_state)
	icon = icon_file
	icon_living = living_state
	icon_dead = dead_state
	icon_state = stat == DEAD ? icon_dead : icon_living

/mob/living/simple_animal/ranch/proc/roll_gender()
	if(gender == MALE || gender == FEMALE)
		return
	var/datum/ranch_breed/B = get_ranch_breed(breed_id)
	gender = prob(B.gender_balance) ? MALE : FEMALE

/mob/living/simple_animal/ranch/hatched_from(obj/item/weapon/reagent_containers/food/snacks/egg/E)
	if(E.ranch_breed)
		breed_id = E.ranch_breed
	gender = NEUTER
	roll_gender()
	happiness += E.ranch_happiness
	apply_breed()
	breed.after_hatch(src, E)

/mob/living/simple_animal/ranch/proc/get_stage_name()
	return name

// The base grow_up() only carries the mind and faction over, so the adult takes the rest of the child's state here
/mob/living/simple_animal/ranch/grow_up(type_override = null)
	// The child is deleted inside the base call, which clears its lists
	var/list/old_friends = friends.Copy()
	var/list/old_shit_list = shit_list.Copy()
	var/mob/living/simple_animal/ranch/old_partner = partner
	var/mob/living/simple_animal/ranch/adult = ..()
	if(!istype(adult))
		return adult
	if(old_partner && !old_partner.gcDestroyed)
		adult.partner = old_partner
		old_partner.partner = adult
	adult.breed_id = breed_id
	adult.gender = gender
	adult.age = age
	adult.happiness = happiness
	adult.hunger = hunger
	adult.xp = xp
	adult.breed_reagent_id = breed_reagent_id
	adult.feed_counts = feed_counts.Copy()
	adult.friends = old_friends
	adult.shit_list = old_shit_list
	adult.named = named
	adult.keep_name = keep_name
	if(keep_name)
		adult.name = name
		adult.real_name = real_name
	adult.apply_breed()
	return adult

/mob/living/simple_animal/ranch/proc/slowed(mult)
	return mult / (named ? RANCH_NAMED_SLOWDOWN : RANCH_NO_SLOWDOWN)

/mob/living/simple_animal/ranch/Life()
	. = ..()
	if(!.)
		return
	var/mult = clamp((world.time - last_ranch_tick) / RANCH_TICK_INTERVAL, RANCH_MIN_TICK_MULT, RANCH_MAX_TICK_MULT)
	last_ranch_tick = world.time
	ranch_tick(mult)
	if(gcDestroyed || stat == DEAD || !isturf(loc))
		return
	// Goals in priority order: fight, flee, eat, produce, follow. The first one that applies wins the tick.
	if(client)
		ranch_goal()
		return
	if(world.time < busy_until)
		stop_automated_movement = TRUE
		walk(src, 0)
		return
	if(!is_child && can_fight() && (hyperaggressive || shit_list.len))
		var/list/enemies = list()
		for(var/mob/living/L in view(RANCH_FIGHT_RANGE, src))
			if(L == src || L.stat == DEAD)
				continue
			if((L in shit_list) || (hyperaggressive && !(L in friends) && L.species_type != species_type && L.faction != faction && faction != "\ref[L]"))
				enemies.Add(L)
		var/mob/living/enemy = nearest_of(enemies)
		if(enemy)
			if(breed_spells.len && prob(RANCH_ABILITY_CHANCE))
				var/spell/S = pick(breed_spells)
				S.perform(src, FALSE, list(S.ai_target(enemy)))
			else if(get_dist(src, enemy) <= RANCH_REACH)
				enemy.attack_animal(src)
				breed.on_melee_hit(src, enemy)
			else
				move_toward_goal(enemy, RANCH_REACH)
			if(hyperaggressive)
				change_happiness(RANCH_FIGHT_HAPPY)
			else
				change_happiness(-RANCH_FIGHT_UNHAPPY)
			return

	var/list/threats = list()
	if(shit_list.len)
		for(var/mob/living/L in view(RANCH_FLEE_DISTANCE, src))
			if(L.stat != DEAD && (L in shit_list))
				threats.Add(L)
	var/mob/living/threat = nearest_of(threats)
	if(threat)
		stop_automated_movement = TRUE
		walk_away(src, threat, RANCH_FLEE_DISTANCE, RANCH_GOAL_STEP_DELAY)
		change_happiness(-RANCH_FLEE_UNHAPPY)
		if(prob(RANCH_GOSSIP_CHANCE))
			visible_message("<span class='warning'>[src] scrambles off in a panic.</span>")
			gossip(threat)
		return

	if(world.time >= next_feed_search && (hunger > RANCH_EAT_HUNGER || (hunger > RANCH_EAT_HUNGER_MAYBE && prob(RANCH_EAT_MAYBE_CHANCE))))
		var/list/meals = list()
		for(var/obj/effect/decal/cleanable/ranch_feed/D in view(RANCH_FEED_SEARCH_RANGE, src))
			if(D.feed)
				meals.Add(D)
			else
				qdel(D)
		var/obj/effect/decal/cleanable/ranch_feed/meal = nearest_of(meals)
		if(!meal)
			next_feed_search = world.time + RANCH_FEED_SEARCH_DELAY
		else
			if(get_dist(src, meal) > RANCH_REACH)
				move_toward_goal(meal, RANCH_REACH)
			else if(world.time >= last_eat_time + RANCH_EAT_COOLDOWN)
				last_eat_time = world.time
				playsound(src, 'sound/items/eatfood.ogg', RANCH_SFX_VOLUME, TRUE)
				eat_feed(meal.feed)
				qdel(meal)
			return

	if(ranch_goal())
		return

	if(is_child)
		var/list/guides = list()
		for(var/mob/living/simple_animal/ranch/R in view(RANCH_FEED_SEARCH_RANGE, src))
			if(R != src && R.stat != DEAD && ((R in friends) || (!R.is_child && R.species_type == species_type)))
				guides.Add(R)
		var/mob/living/simple_animal/ranch/guide = nearest_of(guides)
		if(guide && get_dist(src, guide) > RANCH_FOLLOW_DISTANCE)
			move_toward_goal(guide, RANCH_FOLLOW_DISTANCE)
			return

	stop_automated_movement = FALSE
	walk(src, 0)

/mob/living/simple_animal/ranch/proc/ranch_goal()
	return FALSE

/mob/living/simple_animal/ranch/proc/can_fight()
	return TRUE

/mob/living/simple_animal/ranch/proc/move_toward_goal(atom/target, min_dist)
	stop_automated_movement = TRUE
	walk_to(src, target, min_dist, RANCH_GOAL_STEP_DELAY)

/mob/living/simple_animal/ranch/proc/nearest_of(list/candidates)
	var/atom/nearest
	var/nearest_dist
	for(var/atom/A in candidates)
		var/dist = get_dist(src, A)
		if(isnull(nearest_dist) || dist < nearest_dist)
			nearest = A
			nearest_dist = dist
	return nearest

/mob/living/simple_animal/ranch/proc/ranch_tick(mult)
	age += slowed(mult)
	if(is_child)
		if(age > RANCH_ADULT_AGE)
			grow_up()
			return
	else if(!immortal && !is_senior)
		if(age > clamp(RANCH_SENIOR_AGE_BASE + happiness * RANCH_SENIOR_HAPPY_MULT, RANCH_SENIOR_AGE_MIN, RANCH_SENIOR_AGE_MAX))
			is_senior = TRUE
			visible_message("<span class='notice'>[src] is slowing down with age.</span>")
			breed.on_senior(src)

	hunger = min(hunger + slowed(max(round(mult / RANCH_HUNGER_MULT_DIVISOR, 1), RANCH_HUNGER_MIN_GAIN)), RANCH_HUNGER_MAX)
	if(hunger > RANCH_HUNGER_UNHAPPY && happiness > 0)
		change_happiness(-happiness / RANCH_HUNGER_HAPPY_DIVISOR)

	ranch_ticks++
	crowd_time += mult
	if((ranch_ticks + crowd_offset) % RANCH_CROWD_CHECK_TICKS == 0)
		// Iterating a copy, as Remove() shifts the list under the loop
		for(var/list/social in list(friends, shit_list))
			for(var/mob/M in social.Copy())
				if(M.gcDestroyed)
					social.Remove(M)
		var/crowd = 0
		var/elapsed = crowd_time
		crowd_time = 0
		for(var/mob/living/simple_animal/ranch/R in ranch_animals)
			if(R.stat != DEAD && R.z == z && get_dist(R, src) <= RANCH_CROWD_RADIUS)
				crowd++
		if(crowd > crowded_minimum)
			// One check stands in for the time since the last one, so the rate matches a check every tick
			change_happiness((crowded_minimum - crowd) * RANCH_CROWD_COEFF * elapsed)
			if(prob(RANCH_CROWD_EMOTE_CHANCE))
				visible_message("<span class='notice'>[src] shifts about, jostled by the press of bodies.</span>")

	breed.on_life(src, mult)

/mob/living/simple_animal/ranch/death(gibbed)
	if(stat == DEAD)
		return
	. = ..()
	if(stat == DEAD)
		friends.Cut()
		shit_list.Cut()
		breed.on_death(src, gibbed)
		update_icon()

/mob/living/simple_animal/ranch/proc/change_happiness(amount)
	amount = breed.on_happiness_change(src, amount)
	happiness += amount
	happiness = max(happiness, negative_happiness ? RANCH_HAPPINESS_FLOOR : 0)

/mob/living/simple_animal/ranch/proc/produce_chance(extra = 0)
	var/mood = clamp(happiness, 0, RANCH_PRODUCE_CLAMP)
	var/hunger_penalty = clamp((hunger - RANCH_HUNGER_COMFORT) * RANCH_HUNGER_PENALTY_MULT + extra, 0, RANCH_PRODUCE_CLAMP)
	return max(mood - hunger_penalty, RANCH_MIN_PRODUCE_CHANCE)

/mob/living/simple_animal/ranch/proc/show_bubble(bubble_state)
	var/image/bubble = image('goon/icons/effects/ranch_status_bubble.dmi', src, bubble_state)
	bubble.plane = relative_plane(ABOVE_HUMAN_PLANE)
	var/list/viewer_clients = list()
	for(var/mob/M in viewers(src))
		if(M.client)
			viewer_clients.Add(M.client)
	if(viewer_clients.len)
		flick_overlay(bubble, viewer_clients, RANCH_BUBBLE_TIME)

/mob/living/simple_animal/ranch/proc/eat_feed(datum/ranch_feed/feed, mob/feeder)
	var/list/amounts = list(
		RANCH_AMT_HAPPINESS = feed.happiness_mod + RANCH_FEED_BASE_HAPPY,
		RANCH_AMT_HUNGER = RANCH_FEED_BASE_HUNGER + feed.hunger_mod,
		RANCH_AMT_VOMIT = FALSE,
	)
	var/favorite = FALSE
	for(var/flag in feed.flags)
		feed_counts[flag]++
		special_feed_behavior(flag, amounts)
		if(flag == favorite_flag)
			favorite = TRUE
	var/bubble
	if(favorite)
		amounts[RANCH_AMT_HAPPINESS] = abs(amounts[RANCH_AMT_HAPPINESS]) + RANCH_FAVORITE_BONUS
		amounts[RANCH_AMT_HUNGER] = abs(amounts[RANCH_AMT_HUNGER]) + RANCH_FAVORITE_BONUS
		bubble = RANCH_BUBBLE_LOVE
	else if(amounts[RANCH_AMT_HAPPINESS] >= RANCH_HAPPY_PLUS_THRESHOLD)
		bubble = RANCH_BUBBLE_HAPPY_PLUS
	else if(amounts[RANCH_AMT_HAPPINESS] > 0)
		bubble = RANCH_BUBBLE_HAPPY
	else if(amounts[RANCH_AMT_HAPPINESS] <= RANCH_SICK_THRESHOLD)
		bubble = RANCH_BUBBLE_SICK
	else if(amounts[RANCH_AMT_HAPPINESS] < 0)
		bubble = RANCH_BUBBLE_SAD
	else
		bubble = RANCH_BUBBLE_NEUTRAL
	if(hunger < RANCH_OVERFED_HUNGER)
		bubble = RANCH_BUBBLE_SICK
		amounts[RANCH_AMT_HAPPINESS] = max(RANCH_OVERFED_HAPPY_FLOOR, amounts[RANCH_AMT_HAPPINESS] - RANCH_OVERFED_PENALTY)
		amounts[RANCH_AMT_HUNGER] = 0
		amounts[RANCH_AMT_VOMIT] = TRUE
		visible_message("<span class='warning'>[src] sways, stuffed and queasy.</span>")
	if(amounts[RANCH_AMT_VOMIT])
		addtimer(new /callback(src, nameof(src::vomit())), RANCH_VOMIT_DELAY)
	show_bubble(bubble)
	change_happiness(amounts[RANCH_AMT_HAPPINESS])
	hunger -= amounts[RANCH_AMT_HUNGER]
	if(feeder && befriend_with_feed)
		shit_list.Remove(feeder)
		if(!(feeder in friends))
			friends.Add(feeder)

/mob/living/simple_animal/ranch/proc/special_feed_behavior(flag, list/amounts)
	return

// Vomiting is the only way feed counts drop, and it raises the purple count
/mob/living/simple_animal/ranch/proc/vomit()
	if(gcDestroyed || stat == DEAD)
		return
	visible_message("<span class='warning'>[src] throws up.</span>")
	playsound(src, 'sound/effects/splat.ogg', RANCH_SFX_VOLUME, TRUE)
	var/turf/T = get_turf(src)
	T.add_vomit_floor(src)
	for(var/flag in feed_counts)
		if(feed_counts[flag] > 0)
			feed_counts[flag]--
	feed_counts[RANCH_FLAG_PURPLE]++
	hunger = 0

/mob/living/simple_animal/ranch/proc/was_harmed(mob/attacker)
	if(stat == DEAD || !attacker)
		return
	visible_message("<span class='warning'>[src] flinches away with a startled squawk.</span>")
	gossip(attacker)

// Family that hears about an attacker even from out of sight, and that never turns on one of its own
/mob/living/simple_animal/ranch/proc/relatives()
	var/list/kin = list()
	for(var/mob/living/simple_animal/ranch/R in list(parent, mate, baby, parent ? parent.mate : null))
		if(!(R in kin))
			kin.Add(R)
	return kin

/mob/living/simple_animal/ranch/proc/has_baby()
	return baby && !baby.gcDestroyed && baby.stat != DEAD

/mob/living/simple_animal/ranch/proc/gossip(mob/attacker)
	friends.Remove(attacker)
	var/list/audience = list()
	for(var/mob/living/simple_animal/ranch/R in view(RANCH_GOSSIP_RANGE, src))
		audience.Add(R)
	for(var/mob/living/simple_animal/ranch/R in relatives())
		if(!(R in audience))
			audience.Add(R)
	for(var/mob/living/simple_animal/ranch/R in audience)
		if(R.species_type == species_type && R.stat != DEAD)
			R.friends.Remove(attacker)
			if(!(attacker in R.shit_list) && !(attacker in R.relatives()))
				R.shit_list.Add(attacker)

/mob/living/simple_animal/ranch/proc/sicken_on_feed(list/amounts)
	amounts[RANCH_AMT_HAPPINESS] = min(RANCH_DISGUST_HAPPY_CAP, amounts[RANCH_AMT_HAPPINESS])
	amounts[RANCH_AMT_HUNGER] = 0
	amounts[RANCH_AMT_VOMIT] = TRUE
	visible_message("<span class='warning'>[src] recoils from the meat, gagging.</span>")

/mob/living/simple_animal/ranch/attackby(obj/item/O, mob/user, no_delay = FALSE, originator = null)
	if(stat != DEAD && breed.on_item_given(src, O, user))
		return TRUE
	var/datum/ranch_feed/feed = ranch_feed_from_item(O, FALSE)
	if(feed && feed.hand_feedable && stat != DEAD)
		if(!user.drop_item(O, failmsg = TRUE))
			return
		user.visible_message("<span class='notice'>[user] feeds [O] to [src].</span>", "<span class='notice'>You feed [O] to [src].</span>")
		eat_feed(feed, user)
		qdel(O)
		return TRUE
	. = ..()
	if(O.force)
		was_harmed(user)

/mob/living/simple_animal/ranch/attack_hand(mob/living/carbon/human/M)
	. = ..()
	if(M.a_intent == I_HURT)
		was_harmed(M)
	else if(M.a_intent == I_HELP && stat != DEAD)
		var/chance = produce_chance()
		if(prob(chance))
			visible_message("<span class='notice'>[src] [pick(pet_messages)]</span>")
			change_happiness(rand(RANCH_PET_HAPPY_MIN, RANCH_PET_HAPPY_MAX))
		if(is_child && !client && befriend_with_pets && prob(RANCH_PET_FRIEND_MULT * chance))
			shit_list.Remove(M)
			if(!(M in friends))
				friends.Add(M)

/mob/living/simple_animal/ranch/adjustBruteLoss(damage)
	var/was_alive = stat != DEAD
	var/health_before = health
	. = ..()
	tell_breed_of_damage(was_alive, BRUTE, health_before - health)

/mob/living/simple_animal/ranch/adjustFireLoss(damage)
	var/was_alive = stat != DEAD
	var/health_before = health
	. = ..()
	tell_breed_of_damage(was_alive, BURN, health_before - health)

// The breed hears what was really dealt, and not again while it is busy reacting, as a breed that kills the animal deals damage itself
/mob/living/simple_animal/ranch/proc/tell_breed_of_damage(was_alive, damage_type, dealt)
	if(!was_alive || !breed || reacting_to_damage || dealt <= 0)
		return
	reacting_to_damage = TRUE
	breed.on_damage(src, damage_type, dealt)
	reacting_to_damage = FALSE

/mob/living/simple_animal/ranch/UnarmedAttack(atom/A)
	. = ..()
	if(isliving(A) && a_intent == I_HURT)
		breed.on_melee_hit(src, A)

/mob/living/simple_animal/ranch/attack_animal(mob/living/simple_animal/M)
	. = ..()
	was_harmed(M)

/mob/living/simple_animal/ranch/bullet_act(obj/item/projectile/Proj)
	. = ..()
	if(Proj && ismob(Proj.firer))
		was_harmed(Proj.firer)

/mob/living/simple_animal/ranch/examine(mob/user, size = "", show_name = TRUE, show_icon = TRUE)
	. = ..()
	if(breed.desc && !keep_desc)
		to_chat(user, breed.desc)
	if(stat == DEAD)
		return
	if(is_senior)
		to_chat(user, "<span class='info'>It looks worn out with age.</span>")
	if(hunger > RANCH_HUNGER_UNHAPPY)
		to_chat(user, "<span class='warning'>It looks famished.</span>")
	else if(hunger > RANCH_EAT_HUNGER)
		to_chat(user, "<span class='info'>It looks a little hungry.</span>")
	if(happiness > RANCH_CONTENT_HAPPINESS)
		to_chat(user, "<span class='info'>It looks content.</span>")
