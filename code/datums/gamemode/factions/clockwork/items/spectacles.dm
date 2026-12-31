/obj/item/clothing/glasses/wraith_spectacles
	name = "wraith spectacles"
	desc = "Unnerving glasses with opaque yellow lenses."
	icon = 'icons/obj/clothing/glasses.dmi'
	icon_state = "wraith_specs"
	item_state = "wraith_specs"
	flammable = FALSE
	var/next_damage_tick = 0

/obj/item/clothing/glasses/wraith_spectacles/equipped(mob/living/user, slot)
	..()
	if(slot != slot_glasses || !ishuman(user))
		return
	var/mob/living/carbon/human/H = user
	if(iscultist(H))
		var/datum/organ/internal/eyes/eyes = H.internal_organs_by_name["eyes"]
		to_chat(H, "<span class='heavy_brass'>\"It looks like Nar'Sie's dogs really don't value their eyes.\"</span>")
		to_chat(H, "<span class='userdanger'>Your eyes explode with horrific pain!</span>")
		H.emote("scream")
		if(eyes)
			eyes.damage = max(eyes.damage, eyes.min_broken_damage)
		H.sdisabilities |= BLIND
		vision_flags = BLIND
		H.handle_regular_hud_updates()
		return
	if(isclockworkservant(H))
		vision_flags = SEE_MOBS
		next_damage_tick = 0
		to_chat(H, "<span class='heavy_brass'>As you put on the spectacles, all is revealed to you. Your eyes begin to itch - you cannot do this for long.</span>")
	else
		vision_flags = BLIND
		to_chat(H, "<span class='heavy_brass'>You put on the spectacles, but you can't see through the glass.</span>")
	H.handle_regular_hud_updates()

/obj/item/clothing/glasses/wraith_spectacles/unequipped(mob/user, from_slot)
	..()
	if(from_slot == slot_glasses)
		vision_flags = 0
		next_damage_tick = 0
		if(ishuman(user))
			var/mob/living/carbon/human/H = user
			H.handle_regular_hud_updates()

/obj/item/clothing/glasses/wraith_spectacles/dropped(mob/user)
	..()
	vision_flags = 0
	next_damage_tick = 0
	if(ishuman(user))
		var/mob/living/carbon/human/H = user
		H.handle_regular_hud_updates()

/obj/item/clothing/glasses/wraith_spectacles/OnMobLife(mob/holder)
	if(!ishuman(holder))
		return
	var/mob/living/carbon/human/H = holder
	if(H.glasses != src || !isclockworkservant(H))
		return
	if(world.time < next_damage_tick)
		return
	next_damage_tick = world.time + CLOCK_WRAITH_TICK
	var/datum/organ/internal/eyes/eyes = H.internal_organs_by_name["eyes"]
	if(!eyes)
		return
	eyes.damage += CLOCK_WRAITH_EYE_DAMAGE
	if(eyes.damage >= CLOCK_WRAITH_BLUR_AT)
		H.eye_blurry = max(H.eye_blurry, CLOCK_WRAITH_BLUR_AMOUNT)
	if(eyes.damage >= CLOCK_WRAITH_NEARSIGHT_AT)
		if(!(H.disabilities & NEARSIGHTED))
			to_chat(H, "<span class='warning'>Your vision doubles, then trembles. Darkness begins to close in. You can't keep this up!</span>")
		H.disabilities |= NEARSIGHTED
	if(eyes.damage >= CLOCK_WRAITH_BLIND_AT)
		if(!(H.sdisabilities & BLIND))
			to_chat(H, "<span class='userdanger'>A piercing white light floods your vision. Suddenly, all goes dark!</span>")
		H.sdisabilities |= BLIND
