/mob/living/simple_animal/hostile/clockwork
	var/counts_as_construct = TRUE
	var/construct_registered = FALSE
	wander = 0

/mob/living/simple_animal/hostile/clockwork/New()
	..()
	register_as_construct()

/mob/living/simple_animal/hostile/clockwork/Destroy()
	unregister_as_construct()
	return ..()

/mob/living/simple_animal/hostile/clockwork/death(gibbed)
	unregister_as_construct()
	if(mind)
		ghostize()
	return ..(gibbed)

/mob/living/simple_animal/hostile/clockwork/Life()
	. = ..()
	if(stat != DEAD && is_clockwork_construct() && !construct_registered)
		register_as_construct()
	return .

/mob/living/simple_animal/hostile/clockwork/proc/register_as_construct()
	if(construct_registered || !is_clockwork_construct())
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return FALSE
	faction.register_construct(src)
	construct_registered = TRUE
	return TRUE

/mob/living/simple_animal/hostile/clockwork/proc/unregister_as_construct()
	if(!construct_registered)
		return
	construct_registered = FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_construct(src)

/mob/living/simple_animal/hostile/clockwork/FindTarget()
	if(!mind)
		return null
	return ..()

/mob/living/simple_animal/hostile/clockwork/CanAttack(atom/the_target)
	if(!mind)
		return FALSE
	if(isliving(the_target))
		var/mob/living/L = the_target
		if(isclockworkservant(L) || istype(L, /mob/living/simple_animal/hostile/clockwork) || L.is_clockwork_construct())
			return FALSE
	return ..()

/mob/living/simple_animal/hostile/clockwork/proc/invoker_weight()
	return 0

/mob/living/simple_animal/hostile/clockwork/proc/on_ratvar_awakens()
	return

/mob/living/simple_animal/hostile/clockwork/is_ratvar_held()
	return TRUE

/mob/living/simple_animal/hostile/clockwork/is_clockwork_construct()
	return counts_as_construct

/proc/clockwork_occupant_eligible(mob/living/occupant)
	if(!istype(occupant) || !occupant.mind)
		return FALSE
	if(isclockworkservant(occupant))
		return TRUE
	return occupant.mind.clockwork_harvested

/mob/proc/clockwork_consent(title, message)
	if(!client)
		return FALSE
	return tgui_alert(src, message, title, list("Accept", "Decline")) == "Accept"
