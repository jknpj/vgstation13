/mob/living/simple_animal/hostile/clockwork
	var/counts_as_construct = TRUE

/mob/living/simple_animal/hostile/clockwork/proc/invoker_weight()
	return 0

/mob/living/simple_animal/hostile/clockwork/proc/on_ratvar_awakens()
	return

/mob/living/simple_animal/hostile/clockwork/is_ratvar_held()
	return TRUE

/mob/living/simple_animal/hostile/clockwork/is_clockwork_construct()
	return counts_as_construct
