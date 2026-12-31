/proc/clockwork_armor_reject(mob/living/M, obj/item/clothing/piece)
	if(!M || !piece)
		return
	if(iscultist(M))
		to_chat(M, "<span class='heavy_brass'>\"I think this armor is too hot for you to handle.\"</span>")
		M.emote("scream")
		switch(piece.type)
			if(/obj/item/clothing/head/helmet/ratvarian)
				to_chat(M, "<span class='userdanger'>The helmet tries to drive a spike through your head as you scramble to remove it!</span>")
				M.apply_damage(CLOCK_ARMOR_CULTIST_HELMET_BRUTE, BRUTE, LIMB_HEAD)
				M.adjustBrainLoss(CLOCK_ARMOR_CULTIST_HELMET_BRAIN)
			if(/obj/item/clothing/suit/armor/ratvarian)
				to_chat(M, "<span class='userdanger'>The cuirass emits a burst of flame as you scramble to get it off!</span>")
				M.apply_damage(CLOCK_ARMOR_CULTIST_CUIRASS_BURN, BURN, LIMB_CHEST)
				M.adjust_fire_stacks(CLOCK_ARMOR_CULTIST_CUIRASS_FIRE_STACKS)
				M.ignite()
			if(/obj/item/clothing/gloves/ratvarian)
				to_chat(M, "<span class='userdanger'>The gauntlets suddenly squeeze tight, crushing your arms before you manage to get them off!</span>")
				M.apply_damage(CLOCK_ARMOR_CULTIST_GAUNTLET_BRUTE, BRUTE, LIMB_LEFT_ARM)
				M.apply_damage(CLOCK_ARMOR_CULTIST_GAUNTLET_BRUTE, BRUTE, LIMB_RIGHT_ARM)
			if(/obj/item/clothing/shoes/magboots/ratvarian)
				to_chat(M, "<span class='userdanger'>The treads turn searing hot as you scramble to get them off!</span>")
				M.apply_damage(CLOCK_ARMOR_CULTIST_GREAVES_BURN, BURN, LIMB_LEFT_LEG)
				M.apply_damage(CLOCK_ARMOR_CULTIST_GREAVES_BURN, BURN, LIMB_RIGHT_LEG)
		return
	to_chat(M, "<span class='heavy_brass'>\"Now now, this is for my servants, not you.\"</span>")
	M.visible_message("<span class='warning'>As [M] tries to put on [piece], it flickers away!</span>",
		"<span class='warning'>The [piece] flickers away, leaving only nausea!</span>")
	if(ishuman(M))
		var/mob/living/carbon/human/H = M
		H.vomit(0, TRUE)

/obj/item/clothing/head/helmet/ratvarian
	name = "ratvarian helmet"
	desc = "A heavy helmet made of brass."
	icon = 'icons/mob/head.dmi'
	icon_state = "ratvarian_helmet"
	item_state = "ratvarian_helmet"
	w_class = W_CLASS_MEDIUM
	body_parts_covered = HEAD|EARS|EYES|MASKHEADHAIR
	heat_conductivity = ARMOUR_HEAT_CONDUCTIVITY
	flammable = FALSE
	armor = list(melee = CLOCK_ARMOR_MELEE, bullet = CLOCK_ARMOR_BULLET, laser = CLOCK_ARMOR_LASER, energy = CLOCK_ARMOR_ENERGY, bomb = CLOCK_ARMOR_BOMB, bio = CLOCK_ARMOR_BIO, rad = CLOCK_ARMOR_RAD)

/obj/item/clothing/head/helmet/ratvarian/mob_can_equip(mob/M, slot, disable_warning = 0, automatic = 0)
	if(M && iscarbon(M) && !isclockworkservant(M))
		clockwork_armor_reject(M, src)
		return CANNOT_EQUIP
	return ..()

/obj/item/clothing/head/helmet/ratvarian/equipped(mob/living/user, slot)
	..()
	if(slot == slot_head && !isclockworkservant(user))
		clockwork_armor_reject(user, src)
		if(ishuman(user))
			user.drop_from_inventory(src)

/obj/item/clothing/suit/armor/ratvarian
	name = "ratvarian cuirass"
	desc = "A bulky cuirass made of brass."
	icon = 'icons/mob/suit.dmi'
	icon_state = "ratvarian_cuirass"
	item_state = "ratvarian_cuirass"
	w_class = W_CLASS_LARGE
	body_parts_covered = FULL_TORSO|LEGS
	heat_conductivity = ARMOUR_HEAT_CONDUCTIVITY
	flammable = FALSE
	armor = list(melee = CLOCK_ARMOR_MELEE, bullet = CLOCK_ARMOR_BULLET, laser = CLOCK_ARMOR_LASER, energy = CLOCK_ARMOR_ENERGY, bomb = CLOCK_ARMOR_BOMB, bio = CLOCK_ARMOR_BIO, rad = CLOCK_ARMOR_RAD)

/obj/item/clothing/suit/armor/ratvarian/mob_can_equip(mob/M, slot, disable_warning = 0, automatic = 0)
	if(M && iscarbon(M) && !isclockworkservant(M))
		clockwork_armor_reject(M, src)
		return CANNOT_EQUIP
	return ..()

/obj/item/clothing/suit/armor/ratvarian/equipped(mob/living/user, slot)
	..()
	if(slot == slot_wear_suit && !isclockworkservant(user))
		clockwork_armor_reject(user, src)
		if(ishuman(user))
			user.drop_from_inventory(src)

/obj/item/clothing/gloves/ratvarian
	name = "ratvarian gauntlets"
	desc = "Heavy, shock-resistant gauntlets with brass reinforcement."
	icon = 'icons/obj/clothing/gloves.dmi'
	icon_state = "ratvarian_gauntlets"
	item_state = "ratvarian_gauntlets"
	body_parts_covered = HANDS
	siemens_coefficient = 0
	permeability_coefficient = CLOCK_ARMOR_GAUNTLET_PERMEABILITY
	flammable = FALSE
	armor = list(melee = CLOCK_ARMOR_GAUNTLET_MELEE, bullet = CLOCK_ARMOR_BULLET, laser = CLOCK_ARMOR_LASER, energy = CLOCK_ARMOR_ENERGY, bomb = CLOCK_ARMOR_BOMB, bio = CLOCK_ARMOR_BIO, rad = CLOCK_ARMOR_RAD)

/obj/item/clothing/gloves/ratvarian/mob_can_equip(mob/M, slot, disable_warning = 0, automatic = 0)
	if(M && iscarbon(M) && !isclockworkservant(M))
		clockwork_armor_reject(M, src)
		return CANNOT_EQUIP
	return ..()

/obj/item/clothing/gloves/ratvarian/equipped(mob/living/user, slot)
	..()
	if(slot == slot_gloves && !isclockworkservant(user))
		clockwork_armor_reject(user, src)
		if(ishuman(user))
			user.drop_from_inventory(src)

/obj/item/clothing/shoes/magboots/ratvarian
	name = "ratvarian greaves"
	desc = "Industrial boots made of brass. They are very heavy."
	icon = 'icons/mob/feet.dmi'
	icon_state = "ratvarian_greaves"
	item_state = "ratvarian_greaves"
	actions_types = list()
	clothing_flags = NOSLIP
	w_class = W_CLASS_MEDIUM
	body_parts_covered = FEET
	siemens_coefficient = 0
	flammable = FALSE

/obj/item/clothing/shoes/magboots/ratvarian/attack_self()
	return

/obj/item/clothing/shoes/magboots/ratvarian/togglemagpulse(mob/user = usr)
	return

/obj/item/clothing/shoes/magboots/ratvarian/mob_can_equip(mob/M, slot, disable_warning = 0, automatic = 0)
	if(M && iscarbon(M) && !isclockworkservant(M))
		clockwork_armor_reject(M, src)
		return CANNOT_EQUIP
	return ..()

/obj/item/clothing/shoes/magboots/ratvarian/equipped(mob/living/user, slot)
	..()
	if(slot == slot_shoes && !isclockworkservant(user))
		clockwork_armor_reject(user, src)
		if(ishuman(user))
			user.drop_from_inventory(src)
