/datum/ranch_feed
	var/name = "feed"
	var/list/flags = list()
	var/happiness_mod = 0
	var/hunger_mod = 0
	var/color = "#c9a25c"
	var/hand_feedable = FALSE

/datum/ranch_feed_rule
	var/item_path
	var/reagent_id
	var/list/flags = list()
	var/happiness_mod = 0
	var/hunger_mod = 0
	var/hand_feedable = FALSE

/datum/ranch_feed_rule/proc/matches(obj/item/I)
	if(item_path)
		return istype(I, item_path)
	return I.reagents && I.reagents.has_reagent(reagent_id, RANCH_FEED_REAGENT_MIN)

/datum/ranch_feed_rule/proc/apply_to(datum/ranch_feed/F)
	for(var/flag in flags)
		if(!(flag in F.flags))
			F.flags.Add(flag)
	F.happiness_mod += happiness_mod
	F.hunger_mod += hunger_mod
	F.hand_feedable = F.hand_feedable || hand_feedable

// Item rules are exclusive and come first; every matching reagent rule adds on top
/datum/ranch_feed_rule/item
/datum/ranch_feed_rule/reagent

#define ITEM_RULE(path, rule_flags, happy, hunger, hand) new /datum/ranch_feed_rule/item(path, rule_flags, happy, hunger, hand)
#define REAGENT_RULE(id, rule_flags, happy, hunger) new /datum/ranch_feed_rule/reagent(id, rule_flags, happy, hunger)

/datum/ranch_feed_rule/item/New(path, rule_flags, happy, hunger, hand)
	item_path = path
	flags = rule_flags
	happiness_mod = happy
	hunger_mod = hunger
	hand_feedable = hand

/datum/ranch_feed_rule/reagent/New(id, rule_flags, happy, hunger)
	reagent_id = id
	flags = rule_flags
	happiness_mod = happy
	hunger_mod = hunger

// Specific subtypes go before the types they extend
var/global/list/ranch_item_rules = list(
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/wheat, list(RANCH_FLAG_WHEAT), RANCH_WHEAT_HAPPY, RANCH_WHEAT_HUNGER, TRUE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/ricestalk, list(RANCH_FLAG_RICE), 0, 0, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/goldapple, list(RANCH_FLAG_GOLD), RANCH_GOLD_HAPPY, RANCH_GOLD_HUNGER, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/apple, list(RANCH_FLAG_SILKIE), 0, 0, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/chili, list(RANCH_FLAG_SPICY), -5, -10, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/icepepper, list(RANCH_FLAG_SNOW), -5, 5, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/ghostpepper, list(), -10, 0, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/peanut, list(RANCH_FLAG_PEANUT), 0, 0, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato, list(RANCH_FLAG_TOMATO), 0, 0, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/bloodtomato, list(RANCH_FLAG_TOMATO), 0, 0, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/bluetomato, list(RANCH_FLAG_TOMATO), 0, 0, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/killertomato, list(RANCH_FLAG_TOMATO), 0, 0, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/eggplant, list(RANCH_FLAG_EGGPLANT), 0, 0, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/banana, list(RANCH_FLAG_HONK), 0, 0, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/bluespacebanana, list(RANCH_FLAG_HONK), 0, 0, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/grown/soybeans, list(RANCH_FLAG_PEAS), 5, 7, FALSE),
		ITEM_RULE(/obj/item/stack/sheet/mineral/gold, list(RANCH_FLAG_GOLD), RANCH_GOLD_HAPPY, RANCH_GOLD_HUNGER, FALSE),
		ITEM_RULE(/obj/item/stack/ore/gold, list(RANCH_FLAG_GOLD), RANCH_GOLD_HAPPY, RANCH_GOLD_HUNGER, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/meat/rawchicken, list(RANCH_FLAG_CHICKEN_MEAT, RANCH_FLAG_RAPTOR), RANCH_MEAT_HAPPY, RANCH_MEAT_HUNGER, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/chicken_nuggets, list(RANCH_FLAG_CHICKEN_MEAT, RANCH_FLAG_RAPTOR), RANCH_MEAT_HAPPY, RANCH_MEAT_HUNGER, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/meat/carpmeat, list(RANCH_FLAG_RAPTOR, RANCH_FLAG_FISH), RANCH_MEAT_HAPPY, RANCH_MEAT_HUNGER, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/meat/syntiflesh, list(RANCH_FLAG_SYNTH, RANCH_FLAG_RAPTOR), RANCH_MEAT_HAPPY, RANCH_MEAT_HUNGER, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/meat/animal/lizard, list(RANCH_FLAG_LIZARD, RANCH_FLAG_RAPTOR), RANCH_LIZARD_HAPPY, RANCH_LIZARD_HUNGER, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/meat, list(RANCH_FLAG_RAPTOR), RANCH_MEAT_HAPPY, RANCH_MEAT_HUNGER, FALSE),
		ITEM_RULE(/obj/item/organ/external/tail, list(RANCH_FLAG_LIZARD), RANCH_LIZARD_HAPPY, RANCH_LIZARD_HUNGER, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/icecream, list(RANCH_FLAG_ICECREAM), RANCH_ICECREAM_HAPPY, RANCH_ICECREAM_HUNGER, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/icecreamsandwich, list(RANCH_FLAG_ICECREAM), RANCH_ICECREAM_HAPPY, RANCH_ICECREAM_HUNGER, FALSE),
		ITEM_RULE(/obj/item/weapon/reagent_containers/food/snacks/egg, list(RANCH_FLAG_CHICKEN_EGG), RANCH_EGG_FEED_HAPPY, RANCH_EGG_FEED_HUNGER, FALSE),
	)

var/global/list/ranch_reagent_rules = list(
		REAGENT_RULE(SILICON, list(RANCH_FLAG_GLASS), 0, 0),
		REAGENT_RULE(IRON, list(RANCH_FLAG_METAL), -7, -1),
		REAGENT_RULE(GOLD, list(RANCH_FLAG_GOLD), RANCH_GOLD_HAPPY, RANCH_GOLD_HUNGER),
		REAGENT_RULE(SPACE_DRUGS, list(RANCH_FLAG_STONE), 5, -5),
		REAGENT_RULE(PSILOCYBIN, list(RANCH_FLAG_WIZARD), 5, 0),
		REAGENT_RULE(NANITES, list(RANCH_FLAG_ROBOT), -5, -10),
		REAGENT_RULE(CHLORALHYDRATE, list(RANCH_FLAG_SILKIE_BLACK), 3, -5),
		REAGENT_RULE(METHAMPHETAMINE, list(RANCH_FLAG_SILKIE_WHITE), 2, -5),
		REAGENT_RULE(SUGAR, list(RANCH_FLAG_SUGAR), 3, 3),
		REAGENT_RULE(NICOTINE, list(RANCH_FLAG_NICOTINE), 6, 10),
		REAGENT_RULE(ETHANOL, list(), 5, -5),
		REAGENT_RULE(HYDROGEN, list(RANCH_FLAG_HYDROGEN), -1, 1),
	)

#undef ITEM_RULE
#undef REAGENT_RULE

/proc/ranch_feed_from_item(obj/item/I, proxy_fallback = TRUE)
	var/datum/ranch_feed/F = new
	F.name = I.name
	if(istype(I, /obj/item/weapon/reagent_containers/food/snacks))
		var/obj/item/weapon/reagent_containers/food/snacks/S = I
		if(S.filling_color)
			F.color = S.filling_color
	var/matched = FALSE
	for(var/datum/ranch_feed_rule/R in ranch_item_rules)
		if(R.matches(I))
			R.apply_to(F)
			matched = TRUE
			break
	for(var/datum/ranch_feed_rule/R in ranch_reagent_rules)
		if(R.matches(I))
			R.apply_to(F)
			matched = TRUE
	if(!matched)
		if(!proxy_fallback)
			qdel(F)
			return null
		F.happiness_mod = -(RANCH_PROXY_FORCE_MULT * I.force + I.throwforce)
		F.hunger_mod = -(I.force + RANCH_PROXY_FORCE_MULT * I.throwforce)
	return F

/obj/effect/decal/cleanable/ranch_feed
	name = "animal feed"
	desc = "Scattered feed. Some animal will want it."
	icon = 'goon/icons/obj/ranch/ranch_obj.dmi'
	icon_state = "feed_tile_1"
	persistence_type = null
	var/datum/ranch_feed/feed

// Feed datums are never changed after they are made, so bags and decals share them
/obj/effect/decal/cleanable/ranch_feed/New(loc, age, datum/ranch_feed/source)
	..(loc, age)
	icon_state = "feed_tile_[rand(1, RANCH_FEED_TILE_VARIANTS)]"
	if(source)
		feed = source
		color = feed.color

/obj/effect/decal/cleanable/ranch_feed/Destroy()
	feed = null
	return ..()

// Bags and tags act on a ranch animal through preattack, so the animal's own attackby stays untouched
/obj/item/ranch_feed_bag
	name = "feed bag"
	desc = "A paper bag of animal feed. Sprinkle it on the floor, or hold it out to an animal."
	icon = 'goon/icons/obj/ranch/ranch_obj.dmi'
	icon_state = "feed_bag"
	w_class = W_CLASS_SMALL
	var/datum/ranch_feed/feed
	var/uses = RANCH_FEED_BAG_USES
	var/prefill_path

/obj/item/ranch_feed_bag/New(loc, datum/ranch_feed/source)
	..()
	if(prefill_path)
		var/obj/item/I = new prefill_path
		source = ranch_feed_from_item(I)
		qdel(I)
	if(source)
		feed = source
		name = "feed bag ([feed.name])"
		update_icon()

/obj/item/ranch_feed_bag/Destroy()
	feed = null
	return ..()

/obj/item/ranch_feed_bag/update_icon()
	overlays.Cut()
	if(feed)
		var/image/tint = image(icon, src, "feed_bag-overlay")
		tint.color = feed.color
		overlays += tint

/obj/item/ranch_feed_bag/proc/use_charge(mob/user)
	uses--
	if(uses <= 0)
		to_chat(user, "<span class='notice'>The last of the feed spills out and the empty bag crumbles away.</span>")
		qdel(src)

/obj/item/ranch_feed_bag/proc/sprinkle(turf/T, mob/user)
	if(!feed || !isturf(T))
		return FALSE
	new /obj/effect/decal/cleanable/ranch_feed(T, null, feed)
	playsound(src, 'sound/effects/rustle3.ogg', RANCH_SFX_VOLUME, TRUE)
	use_charge(user)
	return TRUE

/obj/item/ranch_feed_bag/attack_self(mob/user)
	if(sprinkle(get_turf(user), user))
		to_chat(user, "<span class='notice'>You sprinkle a little feed about.</span>")

/obj/item/ranch_feed_bag/afterattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(!proximity_flag)
		return
	if(sprinkle(get_turf(target), user))
		to_chat(user, "<span class='notice'>You sprinkle a little feed about.</span>")

/obj/item/ranch_feed_bag/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(!proximity_flag || !feed || !istype(target, /mob/living/simple_animal/ranch))
		return FALSE
	var/mob/living/simple_animal/ranch/R = target
	if(R.stat == DEAD)
		return FALSE
	user.visible_message("<span class='notice'>[user] holds out some feed to [R].</span>", "<span class='notice'>You hold out some feed to [R].</span>")
	R.eat_feed(feed, user)
	use_charge(user)
	return TRUE

/obj/item/ranch_feed_bag/wheat
	name = "feed bag (wheat)"
	prefill_path = /obj/item/weapon/reagent_containers/food/snacks/grown/wheat
