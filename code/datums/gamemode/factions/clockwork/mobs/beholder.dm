/mob/living/simple_animal/hostile/clockwork/beholder
	name = "clockwork beholder"
	desc = "A floating eye in a cage of brass, watching for the unfaithful."
	icon = 'icons/mob/clockwork_mobs.dmi'
	icon_state = "clockwork_beholder"
	icon_living = "clockwork_beholder"
	icon_dead = "clockwork_beholder_dead"
	maxHealth = CLOCK_BEHOLDER_HEALTH
	health = CLOCK_BEHOLDER_HEALTH
	flying = 1
	treadmill_speed = 0
	ranged = 1
	projectiletype = /obj/item/projectile/beam
	projectilesound = 'sound/weapons/Laser.ogg'
	melee_damage_lower = 0
	melee_damage_upper = 0
	min_oxy = 0
	max_oxy = 0
	min_tox = 0
	max_tox = 0
	min_co2 = 0
	max_co2 = 0
	min_n2 = 0
	max_n2 = 0
	minbodytemp = 0
	maxbodytemp = INFINITY
	unsuitable_atmos_damage = 0
	blooded = FALSE
	meat_type = null
	mob_property_flags = MOB_CONSTRUCT
	var/shots_left = CLOCK_BEHOLDER_SHOTS
	var/recharge_until = 0

/mob/living/simple_animal/hostile/clockwork/beholder/New()
	..()
	vision_range += CLOCK_BEHOLDER_VIEW_BONUS
	aggro_vision_range += CLOCK_BEHOLDER_VIEW_BONUS
	idle_vision_range += CLOCK_BEHOLDER_VIEW_BONUS
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.register_construct(src)

/mob/living/simple_animal/hostile/clockwork/beholder/Destroy()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_construct(src)
	return ..()

/mob/living/simple_animal/hostile/clockwork/beholder/Life()
	. = ..()
	if(stat == DEAD)
		return .
	if(shots_left < CLOCK_BEHOLDER_SHOTS && recharge_until && world.time >= recharge_until)
		shots_left++
		if(shots_left < CLOCK_BEHOLDER_SHOTS)
			recharge_until += CLOCK_BEHOLDER_RECHARGE
		else
			recharge_until = 0
	return .

/mob/living/simple_animal/hostile/clockwork/beholder/Shoot(var/target_turf, var/start, var/mob/user, var/bullet = 0)
	if(shots_left <= 0)
		return 0
	. = ..()
	if(. && shots_left > 0)
		if(shots_left == CLOCK_BEHOLDER_SHOTS)
			recharge_until = world.time + CLOCK_BEHOLDER_RECHARGE
		shots_left--

/mob/living/simple_animal/hostile/clockwork/beholder/create_projectile(var/mob/user)
	var/obj/item/projectile/beam/B = ..()
	B.damage = CLOCK_BEHOLDER_DAMAGE
	return B

/mob/living/simple_animal/hostile/clockwork/beholder/death(gibbed)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_construct(src)
	if(mind)
		ghostize()
	return ..(gibbed)

/mob/living/simple_animal/hostile/clockwork/beholder/CanAttack(atom/the_target)
	if(isliving(the_target))
		var/mob/living/L = the_target
		if(isclockworkservant(L) || istype(L, /mob/living/simple_animal/hostile/clockwork) || L.is_clockwork_construct())
			return FALSE
	return ..()
