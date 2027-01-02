#define RANCH_CLOWN_MASK_COOLDOWN (10 SECONDS)
#define RANCH_CLOWN_MASK_COOLDOWN_MIN (2 SECONDS)
#define RANCH_EMP_COOLDOWN (15 SECONDS)
#define RANCH_EMP_COOLDOWN_MIN (5 SECONDS)
#define RANCH_EMP_LIGHT_RANGE 1
#define RANCH_CLOWN_MASK_RANGE 1
#define RANCH_MISSILE_COOLDOWN (5 SECONDS)
#define RANCH_MISSILE_COOLDOWN_MIN (3 SECONDS)
#define RANCH_MISSILE_BURN 5
#define RANCH_MISSILE_KNOCKDOWN 1

/spell/targeted/equip_item/clown_mask
	name = "Clown Mask"
	desc = "Slip a clown mask over the face of someone who is standing close."
	user_type = USER_TYPE_OTHER
	charge_type = SP_RECHARGE
	charge_cooldown_max = RANCH_CLOWN_MASK_COOLDOWN
	cooldown_min = RANCH_CLOWN_MASK_COOLDOWN_MIN
	range = RANCH_CLOWN_MASK_RANGE
	max_targets = 1
	selection_type = "range"
	spell_flags = WAIT_FOR_CLICK
	valid_targets = list(/mob/living/carbon/human)
	hud_state = "wiz_horse"

/spell/targeted/equip_item/clown_mask/New()
	..()
	equipped_summons = list("[slot_wear_mask]" = /obj/item/clothing/mask/gas/clown_hat)

/spell/targeted/equip_item/clown_mask/cast(list/targets, mob/user = usr)
	for(var/mob/M in targets.Copy())
		if(!istype(M, /mob/living/carbon/human) || M.wear_mask || !M.Adjacent(user))
			targets.Remove(M)
	..()
	for(var/mob/living/carbon/human/H in targets)
		H.visible_message("<span class='warning'>A clown mask lands on [H]'s face out of nowhere.</span>")

// One bolt at one target, in place of the wizard's volley
/spell/targeted/projectile/magic_missile/ranch
	name = "Force Bolt"
	desc = "Hurl a single bolt of force at someone, enough to knock them off their feet."
	user_type = USER_TYPE_OTHER
	spell_flags = IS_HARMFUL | WAIT_FOR_CLICK
	max_targets = 1
	cast_prox_range = 0
	charge_cooldown_max = RANCH_MISSILE_COOLDOWN
	cooldown_min = RANCH_MISSILE_COOLDOWN_MIN
	amt_knockdown = RANCH_MISSILE_KNOCKDOWN
	amt_stunned = 0
	amt_dam_fire = RANCH_MISSILE_BURN

// A small pulse in place of the wizard's room-sized one
/spell/aoe_turf/disable_tech/chicken
	name = "Static Burst"
	desc = "Throw off a crackle of static that upsets nearby machines."
	user_type = USER_TYPE_OTHER
	charge_cooldown_max = RANCH_EMP_COOLDOWN
	cooldown_min = RANCH_EMP_COOLDOWN_MIN
	emp_heavy = RANCH_EMP_NO_HEAVY_RANGE
	emp_light = RANCH_EMP_LIGHT_RANGE

#undef RANCH_CLOWN_MASK_COOLDOWN
#undef RANCH_CLOWN_MASK_COOLDOWN_MIN
#undef RANCH_EMP_COOLDOWN
#undef RANCH_EMP_COOLDOWN_MIN
#undef RANCH_EMP_LIGHT_RANGE
#undef RANCH_CLOWN_MASK_RANGE
#undef RANCH_MISSILE_COOLDOWN
#undef RANCH_MISSILE_COOLDOWN_MIN
#undef RANCH_MISSILE_BURN
#undef RANCH_MISSILE_KNOCKDOWN
