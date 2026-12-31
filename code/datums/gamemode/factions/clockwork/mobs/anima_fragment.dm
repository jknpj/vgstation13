/mob/living/simple_animal/hostile/clockwork/anima_fragment
	name = "anima fragment"
	desc = "A hulking brass shell built to house a bound soul."
	icon = 'icons/mob/clockwork_mobs.dmi'
	icon_state = "anima_shell"
	icon_living = "anima_fragment"
	icon_dead = "anima_fragment_dead"
	maxHealth = CLOCK_ANIMA_HEALTH
	health = CLOCK_ANIMA_HEALTH
	melee_damage_lower = CLOCK_ANIMA_DAMAGE
	melee_damage_upper = CLOCK_ANIMA_DAMAGE
	attacktext = "smashes"
	attack_sound = 'sound/magic/clockwork/anima_fragment_attack.ogg'
	speed = CLOCK_ANIMA_SPEED
	move_to_delay = CLOCK_ANIMA_SPEED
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
	var/ratvar_awoken = FALSE

/mob/living/simple_animal/hostile/clockwork/anima_fragment/New()
	..()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.register_construct(src)

/mob/living/simple_animal/hostile/clockwork/anima_fragment/Destroy()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_construct(src)
	return ..()

/mob/living/simple_animal/hostile/clockwork/anima_fragment/Life()
	. = ..()
	if(stat != DEAD)
		if(health < maxHealth)
			var/regen = CLOCK_ANIMA_REGEN
			if(ratvar_awoken)
				regen *= CLOCK_ANIMA_AWAKE_REGEN_MULT
			health = min(maxHealth, health + regen * (SSmob.wait / (1 SECONDS)))
		if(mind && icon_state == "anima_shell")
			icon_state = icon_living
	return .

/mob/living/simple_animal/hostile/clockwork/anima_fragment/Login()
	..()
	if(mind)
		icon_state = icon_living

/mob/living/simple_animal/hostile/clockwork/anima_fragment/attackby(var/obj/item/O, var/mob/user, var/no_delay = FALSE, var/originator = null)
	if(istype(O, /obj/item/device/mmi))
		var/obj/item/device/mmi/M = O
		if(mind)
			to_chat(user, "<span class='warning'>\The [src] already houses a mind.</span>")
			return TRUE
		if(!M.brainmob || !M.brainmob.mind)
			to_chat(user, "<span class='warning'>\The [M] holds no mind to bind.</span>")
			return TRUE
		var/datum/mind/occupant = M.brainmob.mind
		if(M.brainmob.client && alert(M.brainmob, "Do you accept this brass shell?", "Anima Fragment", "Yes", "No") != "Yes")
			return TRUE
		occupant.transfer_to(src)
		qdel(M)
		icon_state = icon_living
		visible_message("<span class='warning'>\The [src] closes around the mind with a heavy click.</span>")
		return TRUE
	return ..()

/mob/living/simple_animal/hostile/clockwork/anima_fragment/on_ratvar_awakens()
	if(ratvar_awoken)
		return
	ratvar_awoken = TRUE
	melee_damage_lower *= CLOCK_ANIMA_AWAKE_DAMAGE_MULT
	melee_damage_upper *= CLOCK_ANIMA_AWAKE_DAMAGE_MULT

/mob/living/simple_animal/hostile/clockwork/anima_fragment/invoker_weight()
	return CLOCK_MACHINE_INVOKER_WEIGHT

/mob/living/simple_animal/hostile/clockwork/anima_fragment/death(gibbed)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_construct(src)
	if(mind)
		ghostize()
	playsound(src, 'sound/magic/clockwork/anima_fragment_death.ogg', 75, TRUE)
	return ..(gibbed)

/mob/living/simple_animal/hostile/clockwork/anima_fragment/CanAttack(atom/the_target)
	if(isliving(the_target))
		var/mob/living/L = the_target
		if(isclockworkservant(L) || istype(L, /mob/living/simple_animal/hostile/clockwork) || L.is_clockwork_construct())
			return FALSE
	return ..()
