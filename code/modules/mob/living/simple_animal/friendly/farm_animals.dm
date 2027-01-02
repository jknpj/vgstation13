//goat
/mob/living/simple_animal/hostile/retaliate/goat
	name = "goat"
	desc = "Not known for their pleasant disposition."
	icon_state = "goat"
	icon_living = "goat"
	icon_dead = "goat_dead"
	speak = list("EHEHEHEHEH","eh?")
	speak_emote = list("brays")
	emote_hear = list("brays")
	emote_see = list("shakes its head", "stamps a foot", "glares around")
	emote_sound = list("sound/voice/goat.ogg")
	speak_chance = 1
	turns_per_move = 5
	see_in_dark = 6
	response_help  = "pets"
	response_disarm = "gently pushes aside"
	response_harm   = "kicks"
	faction = "goat"
	attacktext = "kicks"
	health = 40
	melee_damage_lower = 1
	melee_damage_upper = 2
	size = SIZE_BIG
	environment_smash_flags = SMASH_LIGHT_STRUCTURES
	speak_override = TRUE
	treadmill_speed = 1.5	//What is a goat if not a tiny horse?

	var/anger_chance = 1

	var/gives_milk = TRUE
	var/datum/reagents/udder = null

/mob/living/simple_animal/hostile/retaliate/goat/splashable()
	return FALSE

/mob/living/simple_animal/hostile/retaliate/goat/New()
	if(gives_milk)
		udder = new(100)
		udder.my_atom = src
	..()

/mob/living/simple_animal/hostile/retaliate/goat/Destroy()
	QDEL_NULL(udder)
	return ..()

/mob/living/simple_animal/hostile/retaliate/goat/Life()
	if(timestopped)
		return 0 //under effects of time magick
	. = ..()
	if(.)
		//chance to go crazy and start wacking stuff
		if(!enemies.len && prob(anger_chance))
			Retaliate()

		if(enemies.len && prob(10))
			Calm()

		if(stat == CONSCIOUS)
			if(udder && prob(15))
				udder.add_reagent(MILK, rand(10, 15))

		if(locate(/obj/effect/plantsegment) in loc)
			var/obj/effect/plantsegment/SV = locate(/obj/effect/plantsegment) in loc
			SV.die_off()
			if(prob(10))
				say("Nom")

		if(!pulledby)
			for(var/direction in shuffle(alldirs))
				var/step = get_step(src, direction)
				if(step)
					if(locate(/obj/effect/plantsegment) in step)
						Move(step)

/mob/living/simple_animal/hostile/retaliate/goat/proc/Calm()
	enemies.Cut()
	LoseTarget()
	src.visible_message("<span class='notice'>[src] calms down.</span>")

/mob/living/simple_animal/hostile/retaliate/goat/Retaliate()
	if(!stat)
		..()
		src.visible_message("<span class='warning'>[src] gets an evil-looking gleam in \his eye.</span>")

/mob/living/simple_animal/hostile/retaliate/goat/Move(NewLoc, Dir = 0, step_x = 0, step_y = 0, glide_size_override = 0)
	..()
	if(!stat)
		if(locate(/obj/effect/plantsegment) in loc)
			var/obj/effect/plantsegment/SV = locate(/obj/effect/plantsegment) in loc
			SV.die_off()
			if(prob(10))
				say("Nom")

/mob/living/simple_animal/hostile/retaliate/goat/attackby(var/obj/item/O as obj, var/mob/user as mob)
	if(stat == CONSCIOUS)
		if(istype(O, /obj/item/weapon/reagent_containers/glass))
			user.visible_message("<span class='notice'>[user] milks [src] using \the [O].</span>")
			var/obj/item/weapon/reagent_containers/glass/G = O
			var/transfered = udder.trans_id_to(G, MILK, rand(15,25))
			if(G.reagents.total_volume >= G.volume)
				to_chat(user, "<span class='warning'>[O] is full.</span>")
			if(!transfered)
				to_chat(user, "<span class='warning'>The udder is dry. Wait a bit longer...</span>")
		else if(istype(O, /obj/item/weapon/reagent_containers/food/snacks/grown/cabbage))
			Calm()
			playsound(src, 'sound/items/eatfood.ogg', rand(10,50), 1)
			visible_message("<span class='notice'>[user] feeds \the [O] to [src].</span>")
			var/image/heart = image('icons/mob/animal.dmi',src,"heart-ani2")
			heart.plane = relative_plane(ABOVE_HUMAN_PLANE)
			flick_overlay(heart, list(user.client), 20)
			qdel(O)
		else
			..()
	else
		..()
//cow
/mob/living/simple_animal/cow
	name = "cow"
	desc = "Known for their milk, just don't tip them over."
	icon_state = "cow"
	icon_living = "cow"
	icon_dead = "cow_dead"
	icon_gib = "cow_gib"
	speak = list("moo?","moo","MOOOOOO")
	speak_emote = list("moos","moos hauntingly")
	emote_hear = list("brays")
	emote_see = list("shakes its head")
	emote_sound = list("sound/voice/cow.ogg")
	speak_chance = 1
	turns_per_move = 5
	see_in_dark = 6
	response_help  = "pets"
	response_disarm = "gently pushes aside"
	response_harm   = "kicks"
	attacktext = "kicks"
	health = 50
	speak_override = TRUE
	treadmill_speed = 1		//What is a cow if not a large goat?

	size = SIZE_BIG
	holder_type = /obj/item/weapon/holder/animal/cow
	var/milktype = MILK
	var/datum/reagents/milkable_reagents
	var/min_reagent_regen_per_tick = 10
	var/max_reagent_regen_per_tick = 15
	var/reagent_regen_chance_per_tick = 25

/mob/living/simple_animal/cow/splashable()
	return FALSE

/mob/living/simple_animal/cow/New()
	..()
	milkable_reagents = new(150)
	milkable_reagents.my_atom = src

/mob/living/simple_animal/cow/Destroy()
	QDEL_NULL(milkable_reagents)
	return ..()

/mob/living/simple_animal/cow/attackby(var/obj/item/O as obj, var/mob/user as mob)
	if(stat == CONSCIOUS && istype(O, /obj/item/weapon/reagent_containers/glass))
		user.visible_message("<span class='notice'>[user] milks [src] using \the [O].</span>")
		var/obj/item/weapon/reagent_containers/glass/G = O
		var/transfered = milkable_reagents.trans_id_to(G, milktype, rand(15,25))
		if(G.reagents.total_volume >= G.volume)
			to_chat(user, "<span class='warning'>[O] is full.</span>")
		if(!transfered)
			to_chat(user, "<span class='warning'>The udder is dry. Wait a bit longer...</span>")
	else
		..()

/mob/living/simple_animal/cow/Life()
	if(timestopped)
		return 0 //under effects of time magick
	. = ..()
	if(stat == CONSCIOUS)
		if(milkable_reagents && prob(reagent_regen_chance_per_tick))
			milkable_reagents.add_reagent(milktype, rand(min_reagent_regen_per_tick, max_reagent_regen_per_tick))
	if(src.reagents.has_reagent(PHAZON) && milktype != PHAZON) //if you roll the 1 in around 540 chances, you deserve your fountain of infinite phazon, godspeed
		var/list/blocked_chems = list(ADMINORDRAZINE, PROCIZINE)
		milktype = pick((chemical_reagents_list - blocked_chems)) //paismoke reacts instantly inside the cow, so it just constantly makes a smoke cloud harmlessly
		name = "[lowertext(milktype)] cow"
		desc = "It smells faintly of grass and [milktype]."
		milkable_reagents.clear_reagents()

/mob/living/simple_animal/cow/attack_hand(mob/living/carbon/M as mob)
	if(!stat && M.a_intent == I_DISARM && icon_state != icon_dead)
		M.visible_message("<span class='warning'>[M] tips over [src].</span>","<span class='notice'>You tip over [src].</span>")
		Knockdown(30)
		icon_state = icon_dead
		spawn(rand(20,50))
			if(!stat && M)
				icon_state = icon_living
				var/list/responses = list(	"[src] looks at you imploringly.",
											"[src] looks at you pleadingly",
											"[src] looks at you with a resigned expression.",
											"[src] seems resigned to its fate.")
				to_chat(M, pick(responses))
	else
		..()

/mob/living/simple_animal/cow/Cross(atom/movable/mover, turf/target, height, air_group)
	if(istype(mover, /obj/mecha/combat/roswell))
		return 1
	return ..()

/mob/living/simple_animal/cow/chocolate
	name = "chocolate cow"
	desc = "Where did you think chocolate milk came from? We don't talk about strawberry milk."
	icon_state = "choco_cow"
	icon_living = "choco_cow"
	icon_dead = "choco_cow_dead"
	icon_gib = "choco_cow_gib"
	holder_type = /obj/item/weapon/holder/animal/chocolatecow
	milktype = CHOCOLATEMILK

/mob/living/simple_animal/chick
	parent_type = /mob/living/simple_animal/ranch
	name = "chick"
	desc = "Adorable! They make such a racket though."
	icon_state = "chick"
	icon_living = "chick"
	icon_dead = "chick_dead"
	speak = list("Cherp.","Cherp?","Chirrup.","Cheep!")
	speak_emote = list("cheeps")
	emote_hear = list("cheeps")
	emote_see = list("pecks at the ground","flaps its tiny wings")
	emote_sound = list("sound/voice/chick.ogg")
	speak_chance = 2
	turns_per_move = 2
	meat_type = /obj/item/weapon/reagent_containers/food/snacks/meat/rawchicken
	species_type = /mob/living/simple_animal/chicken
	response_help  = "pets"
	response_disarm = "gently pushes aside"
	response_harm   = "kicks"
	attacktext = "kicks"
	health = 1
	is_child = TRUE
	pass_flags = PASSTABLE | PASSGRILLE
	size = SIZE_TINY
	speak_override = TRUE
	treadmill_speed = 0
	pet_messages = list("cheeps happily.", "nestles against your hand.")

/mob/living/simple_animal/chick/New()
	..()
	pixel_x = rand(-6, 6) * PIXEL_MULTIPLIER
	pixel_y = rand(0, 10) * PIXEL_MULTIPLIER

/mob/living/simple_animal/chick/get_stage_name()
	return breed.chick_name

/mob/living/simple_animal/chick/update_icon()
	if(!breed)
		return
	set_ranch_icon(breed.icon, "chick-[breed.id]", "chick-[breed.id]-dead")

/mob/living/simple_animal/chicken
	parent_type = /mob/living/simple_animal/ranch
	name = "chicken"
	desc = "Hopefully the eggs are good this season."
	icon_state = "chicken"
	icon_living = "chicken"
	icon_dead = "chicken_dead"
	speak = list("Cluck!","BWAAAAARK BWAK BWAK BWAK!","Bwaak bwak.")
	speak_emote = list("clucks","croons")
	emote_hear = list("clucks")
	emote_see = list("pecks at the ground","flaps its wings viciously")
	emote_sound = list("sound/voice/chicken.ogg")
	speak_chance = 2
	turns_per_move = 3
	meat_type = /obj/item/weapon/reagent_containers/food/snacks/meat/rawchicken
	species_type = /mob/living/simple_animal/chicken
	response_help  = "pets"
	response_disarm = "gently pushes aside"
	response_harm   = "kicks"
	attacktext = "pecks"
	melee_damage_lower = RANCH_PECK_DAMAGE_MIN
	melee_damage_upper = RANCH_PECK_DAMAGE_MAX
	health = 10
	gender = FEMALE
	age = RANCH_ADULT_AGE
	var/mob/master
	var/plucked = FALSE
	var/feather_regen_ends = 0
	var/egg_breed
	var/datum/ranch_evolution/current_evolution
	var/egg_timer = 0
	var/egg_cooldown = RANCH_EGG_COOLDOWN_HEN
	var/egg_pity_count = 0
	var/egg_ready = FALSE
	var/warm_start = 0
	// Hens of the white breed wear one of vg's older looks, or the breed's own. Null means the breed's own.
	var/hen_skin
	var/feather_color
	pass_flags = PASSTABLE
	size = SIZE_SMALL
	speak_override = TRUE
	pet_messages = list("clucks happily.", "cocks its head happily.", "spreads out its wings.")

/mob/living/simple_animal/chicken/rooster
	gender = MALE

/mob/living/simple_animal/chicken/pomf
	name = "Pomf chicken"
	keep_name = TRUE
	hen_skin = "white"

/mob/living/simple_animal/chicken/New()
	if(name == initial(name) && prob(RANCH_POMF_CHANCE))
		name = "Pomf chicken"
		keep_name = TRUE
		hen_skin = "white"
	if(!hen_skin)
		hen_skin = pick(list(null, "white", "brown", "black"))
	..() //call this after the look is chosen to generate the proper static overlays
	pixel_x = rand(-6, 6) * PIXEL_MULTIPLIER
	pixel_y = rand(0, 10) * PIXEL_MULTIPLIER

	init_butchering_list()

/mob/living/simple_animal/chicken/Destroy()
	master = null
	return ..()

/mob/living/simple_animal/chicken/get_stage_name()
	return gender == MALE ? breed.rooster_name : breed.hen_name

/mob/living/simple_animal/chicken/apply_breed()
	..()
	if(!current_evolution)
		egg_breed = breed.id
	egg_cooldown = gender == MALE ? breed.rooster_egg_cooldown : breed.hen_egg_cooldown

/mob/living/simple_animal/chicken/update_icon()
	if(!breed)
		return
	var/vg_skin = hen_skin && gender == FEMALE && breed.id == RANCH_BREED_WHITE
	feather_color = vg_skin ? hen_skin : breed.feather_color
	if(plucked)
		set_ranch_icon('icons/mob/animal.dmi', "chicken_plucked", "chicken_plucked_dead")
	else if(vg_skin)
		set_ranch_icon('icons/mob/animal.dmi', "chicken_[hen_skin]", "chicken_[hen_skin]_dead")
	else
		var/role = gender == MALE ? "rooster" : "hen"
		set_ranch_icon(breed.icon, "[role]-[breed.id]", "[role]-[breed.id]-dead")

/mob/living/simple_animal/chicken/can_fight()
	return gender == MALE || hens_fight

/mob/living/simple_animal/chicken/special_feed_behavior(flag, list/amounts)
	if(flag == RANCH_FLAG_CHICKEN_MEAT && favorite_flag != RANCH_FLAG_CHICKEN_MEAT)
		sicken_on_feed(amounts)
	else
		..()

/mob/living/simple_animal/chicken/attack_hand(mob/living/carbon/M as mob)
	if(!stat && M.a_intent == I_GRAB)
		// Only allow if there are feathers left to pluck
		for(var/datum/butchering_product/feathers/chicken/F in butchering_drops)
			if(F.amount > 0)
				M.visible_message("<span class='warning'>[M] plucks a feather from [src]!</span>", "<span class='notice'>You pluck a feather from [src].</span>")
				F.spawn_result(get_turf(src), src)
				return
		to_chat(M, "<span class='notice'>[src] has no feathers left to pluck!</span>")
		return
	. = ..()
	react_to_touch(M)
	M.delayNextAttack(RANCH_PET_DELAY)

/mob/living/simple_animal/chicken/proc/react_to_touch(mob/M)
	if(M && !isUnconscious())
		switch(M.a_intent)
			if(I_HELP)
				var/image/heart = image('icons/mob/animal.dmi',src,"heart-ani2")
				heart.plane = relative_plane(ABOVE_HUMAN_PLANE)
				flick_overlay(heart, list(M.client), RANCH_HEART_TIME)
				playsound(loc, 'sound/voice/chick.ogg', RANCH_PET_SOUND_VOLUME, TRUE)
				if(prob(RANCH_MASTER_CHANCE))
					master = M
					to_chat(M, "[src] seems closer to you now. At least until somebody else gives them attention, anyway.")
			if(I_HURT)
				playsound(loc, 'sound/voice/chicken.ogg', RANCH_PET_SOUND_VOLUME, TRUE)
				emote("me", EMOTE_AUDIBLE, "clucks.")

/mob/living/simple_animal/chicken/attackby(var/obj/item/O as obj, var/mob/user as mob)
	if(istype(O, /obj/item/weapon/dnainjector))
		var/obj/item/weapon/dnainjector/I = O
		I.inject(src, user)
		return
	return ..()

/mob/living/simple_animal/chicken/ranch_tick(mult)
	. = ..()
	if(gcDestroyed || stat == DEAD)
		return
	// Not slowed(): a name tag must not cost the hen her eggs
	egg_timer = max(0, egg_timer - mult)

	for(var/datum/ranch_evolution/E in breed.evolutions)
		if(E == current_evolution || !E.conditions(src))
			continue
		if(E.changes_self)
			current_evolution = null
			breed_id = E.result_breed
			apply_breed()
			return
		if(!current_evolution || current_evolution.priority < E.priority)
			current_evolution = E
			egg_breed = E.result_breed
	if(current_evolution && !current_evolution.conditions(src))
		current_evolution = null
		egg_breed = breed.id

	for(var/datum/butchering_product/feathers/chicken/F in butchering_drops)
		if(F.amount > RANCH_FEATHERS_LOW)
			continue
		if(!feather_regen_ends)
			feather_regen_ends = world.time + RANCH_FEATHER_REGEN_TIME
			visible_message("<span class='notice'>[src] starts to regrow some feathers.</span>")
		else if(world.time >= feather_regen_ends)
			F.amount = F.initial_amount
			visible_message("<span class='notice'>[src] regrows their feathers.</span>")
			feather_regen_ends = 0
			plucked = FALSE
			update_icon()

/mob/living/simple_animal/chicken/ranch_goal()
	if(is_senior || egg_timer > 0 || (gender != MALE && hunger > RANCH_LAY_MAX_HUNGER))
		return FALSE
	if(!egg_ready)
		if(!prob(produce_chance()) && egg_pity_count < RANCH_EGG_PITY_LIMIT)
			egg_timer = egg_cooldown
			egg_pity_count++
			return FALSE
		egg_ready = TRUE
		goal_deadline = world.time + RANCH_GOAL_TIMEOUT

	if(gender != MALE)
		if(!client)
			var/list/open_boxes = list()
			var/full_box_seen = FALSE
			for(var/obj/structure/nesting_box/B in view(RANCH_NEST_SEARCH_RANGE, src))
				if(B.is_full())
					full_box_seen = TRUE
				else
					open_boxes.Add(B)
			var/obj/structure/nesting_box/box = nearest_of(open_boxes)
			if(!box && full_box_seen)
				visible_message("<span class='notice'>[src] fusses around a packed nesting box and gives up.</span>")
				egg_timer = egg_cooldown * RANCH_NEST_FULL_PENALTY
				egg_ready = FALSE
				return FALSE
			if(box && loc != box.loc && world.time < goal_deadline)
				move_toward_goal(box, 0)
				return TRUE
		egg_ready = FALSE
		egg_pity_count = 0
		egg_timer = egg_cooldown
		var/datum/ranch_breed/egg_type = get_ranch_breed(egg_breed)
		var/obj/item/laid = egg_type.make_egg(src, get_turf(src))
		laid.pixel_x = rand(-RANCH_EGG_PIXEL_JITTER, RANCH_EGG_PIXEL_JITTER) * PIXEL_MULTIPLIER
		laid.pixel_y = rand(-RANCH_EGG_PIXEL_JITTER, RANCH_EGG_PIXEL_JITTER) * PIXEL_MULTIPLIER
		visible_message("[src] [pick("lays an egg.","squats down and croons.","begins making a huge racket.","begins clucking raucously.")]")
		return TRUE

	var/turf/spot
	if(client)
		spot = loc
	else
		var/list/nest_eggs = list()
		var/list/floor_eggs = list()
		for(var/obj/item/weapon/reagent_containers/food/snacks/egg/E in view(RANCH_NEST_SEARCH_RANGE, src))
			if(E.ranch_breed && isturf(E.loc))
				if(locate(/obj/structure/nesting_box) in E.loc)
					nest_eggs.Add(E)
				else
					floor_eggs.Add(E)
		var/obj/item/weapon/reagent_containers/food/snacks/egg/nearest_egg = nearest_of(nest_eggs) || nearest_of(floor_eggs)
		if(nearest_egg)
			spot = nearest_egg.loc
	var/list/warmable = list()
	if(spot)
		for(var/obj/item/weapon/reagent_containers/food/snacks/egg/E in spot)
			if(E.ranch_breed)
				warmable.Add(E)
	if(!warmable.len)
		warm_start = 0
		egg_ready = FALSE
		egg_timer = egg_cooldown
		return FALSE
	if(loc != spot)
		if(world.time < goal_deadline)
			move_toward_goal(spot, 0)
			return TRUE
		egg_ready = FALSE
		egg_timer = egg_cooldown
		return FALSE
	var/obj/structure/nesting_box/nest = locate() in loc
	if(nest && nest.is_full())
		visible_message("<span class='notice'>[src] shuffles irritably around the crowded nesting box.</span>")
		change_happiness(-happiness / RANCH_FRUSTRATION_DIVISOR)
		egg_timer = egg_cooldown
		egg_ready = FALSE
		return FALSE
	if(!warm_start)
		warm_start = world.time
		stop_automated_movement = TRUE
		walk(src, 0)
		visible_message("<span class='notice'>[src] settles down over the eggs.</span>")
		return TRUE
	if(world.time < warm_start + RANCH_WARM_TIME)
		return TRUE
	warm_start = 0
	egg_ready = FALSE
	var/eggs_left = RANCH_WARM_MAX_EGGS
	for(var/obj/item/weapon/reagent_containers/food/snacks/egg/E in warmable)
		if(!eggs_left)
			break
		eggs_left--
		var/special_breed = breed.special_hatch(E)
		if(special_breed)
			E.set_ranch_breed(special_breed, E.ranch_happiness)
		else if(prob(RANCH_DAD_SWAP_CHANCE))
			E.set_ranch_breed(egg_breed, E.ranch_happiness + happiness / RANCH_EGG_HAPPY_DIVISOR)
		if(!E.population_full())
			E.hatch()
	egg_pity_count = 0
	egg_timer += egg_cooldown
	return TRUE

/mob/living/simple_animal/chicken/get_butchering_products()
	return list(/datum/butchering_product/feathers/chicken)

#define BOX_GROWTH_BAR 200
/mob/living/simple_animal/hostile/retaliate/box
	name = "box"
	desc = "A distant descendent of the common domesticated Earth pig, corrupted by generations of splicing and genetic decay."
	icon_state = "box"
	icon_living = "box"
	icon_dead = "box"
	speak = list("SQUEEEEE!","Oink...","Oink, oink", "Oink, oink, oink", "Oink!", "Oiiink.")
	emote_hear = list("squeals hauntingly")
	emote_see = list("roots about","squeals hauntingly")
	emote_sound = list("sound/voice/pigsnort.ogg","sound/voice/pigsqueal.ogg")
	speak_chance = 1
	turns_per_move = 6
	meat_type = /obj/item/weapon/reagent_containers/food/snacks/meat/box
	response_help  = "pets"
	response_disarm = "gently pushes aside"
	response_harm   = "kicks"
	attacktext = "kicks"
	health = 60
	melee_damage_lower = 10
	melee_damage_upper = 12 //Those tusk will maul you!
	size = SIZE_SMALL
	min_oxy = 0
	max_oxy = 1
	min_n2 = 5
	max_n2 = 0
	treadmill_speed = 1.5
	var/fat = 0
	speak_override = TRUE

/mob/living/simple_animal/hostile/retaliate/box/New()
	..()
	icon_state = "[initial(icon_state)]_2"
	icon_living = "[initial(icon_living)]_2"
	icon_dead = "[initial(icon_dead)]_2_dead"

/mob/living/simple_animal/hostile/retaliate/box/proc/updatefat()
	if(size<SIZE_BIG)
		size++
		meat_amount = size
		fat = 0
	update_icon()

/mob/living/simple_animal/hostile/retaliate/box/update_icon()
	icon_state = "[initial(icon_state)]_[size]"
	icon_living = "[initial(icon_living)]_[size]"
	icon_dead = "[initial(icon_dead)]_[size]_dead"

/mob/living/simple_animal/hostile/retaliate/box/examine(mob/user)
	..()
	switch(size)
		if(SIZE_SMALL)
			to_chat(user, "<span class='info'>It's a [name] baby.</span>")
		if(SIZE_NORMAL)
			to_chat(user, "<span class='info'>It's a respectable size.</span>")
		if(SIZE_BIG)
			to_chat(user, "<span class='info'>It's huge - a prize winning porker!</span>")

/mob/living/simple_animal/hostile/retaliate/box/CanAttack(atom/A)
	if(!target_check(A))
		return FALSE
	else
		..()

/mob/living/simple_animal/hostile/retaliate/box/proc/target_check(atom/A)
	if(ishuman(A))
		var/mob/living/carbon/human/H = A
		if(isvox(H))
			return FALSE //Won't attack Vox
	return TRUE

/mob/living/simple_animal/hostile/retaliate/box/Life()
	if(!..())
		return 0
	if(size<SIZE_BIG)
		fat += rand(2)
	if(fat>BOX_GROWTH_BAR)
		updatefat()

/mob/living/simple_animal/hostile/retaliate/box/death(var/gibbed = FALSE)
	..(gibbed)
	playsound(src, 'sound/effects/box_scream.ogg', 100, 1)

/mob/living/simple_animal/hostile/retaliate/box/attackby(var/obj/item/O as obj, var/mob/user as mob)
	if(istype(O, /obj/item/weapon/reagent_containers/food/snacks/grown/mushroom/chickenshroom)) //Pigs like mushrooms
		if(!stat && size < SIZE_BIG)
			if(!user.drop_item(O, failmsg = TRUE))
				return

			user.visible_message("<span class='notice'>[user] feeds [O] to [name].</span>","<span class='notice'>You feed [O] to [name].</span>")
			qdel(O)
			fat += rand(15,25)
	else
		..()

/mob/living/simple_animal/hostile/retaliate/box/pig
	name = "pig"
	desc = "A common pig, not useful for much besides meat."
	icon_state = "pig"
	icon_living = "pig"
	icon_dead = "pig"
	meat_type = /obj/item/weapon/reagent_containers/food/snacks/meat/box/pig
	min_oxy = 5
	max_oxy = 0
	min_n2 = 0

/mob/living/simple_animal/hostile/retaliate/box/pig/target_check(atom/A)
	return TRUE	//Will attack anyone.

//Rabbits
/mob/living/simple_animal/rabbit
	name = "rabbit"
	desc = "Their behavior has attracted the attention of space law enforcement and are considered illegal in many sectors of the galaxy." //"Breed like rabbits" and ERP being illegal joke.
	icon_state = "rabbit_white"
	icon_living = "rabbit_white"
	icon_dead = "rabbit_white_dead"
	speak = list("...","..!","..?")
	speak_emote = list("sniffles","grunts")
	emote_hear = list("sniffles","grunts")
	emote_see = list("hops","twitches it's ears")
	speak_chance = 2
	turns_per_move = 3
	response_help = "pets"
	response_disarm = "flips"
	response_harm = "kicks"
	attacktext = "kicks"
	health = 10
	pass_flags = PASSTABLE
	size = SIZE_SMALL
	speak_override = TRUE
	var/body_type = "rabbit"
	can_breed = TRUE
	childtype = /mob/living/simple_animal/rabbit/bunny
	species_type = /mob/living/simple_animal/rabbit


/mob/living/simple_animal/rabbit/New()
	if(!colour)
		colour = pick(list("white","grey","brown"))
	update_icon()
	if(can_breed)
		gender = pick(MALE, FEMALE)
	..()

/mob/living/simple_animal/rabbit/Life()
	if(timestopped)
		return FALSE
	..()

/mob/living/simple_animal/rabbit/get_butchering_products()
	return list(/datum/butchering_product/rabbit_ears, /datum/butchering_product/rabbit_foot)

/mob/living/simple_animal/rabbit/update_icon()
	icon_state = "[body_type]_[colour]"
	icon_living = "[body_type]_[colour]"
	icon_dead = "[body_type]_[colour]_dead"


/mob/living/simple_animal/rabbit/bunny
	name = "bunny"
	desc = "Seeing them makes you feel hoppy on the inside."
	icon_state = "bunny_white"
	icon_living = "bunny_white"
	icon_dead = "bunny_white_dead"
	health = 5
	size = SIZE_TINY
	body_type = "bunny"
	can_breed = FALSE
	var/amount_grown = 0

/mob/living/simple_animal/rabbit/bunny/Life()
	..()
	if(!stat && !ckey)
		amount_grown += rand(1,5)
		if(amount_grown >= 100)
			grow_up()
