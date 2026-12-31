var/global/obj/structure/clockwork/ratvar/clockwork_ratvar = null

/obj/structure/clockwork/ratvar
	name = "Ratvar, the Clockwork Justiciar"
	desc = "An impossible engine of brass and light, free at last."
	icon = 'icons/obj/clockwork/ratvar.dmi'
	icon_state = "ratvar"
	pixel_x = -235
	pixel_y = -248
	density = FALSE
	anchored = TRUE
	var/mob/living/prey = null
	var/obj/machinery/singularity/narsie/clash_target = null
	var/spread_timer = null
	var/list/spread_turfs = null
	var/spread_cursor = 1
	var/spread_per_tick = 1

/obj/structure/clockwork/ratvar/New()
	..()
	clockwork_ratvar = src
	play_clockwork_global_sound('sound/effects/ratvar_reveal.ogg', 100)
	for(var/obj/structure/clockwork/S in world)
		S.on_ratvar_awakens()
	for(var/mob/living/simple_animal/hostile/clockwork/M in living_mob_list)
		M.on_ratvar_awakens()
	processing_objects.Add(src)
	start_brass_spread(get_turf(src))

/obj/structure/clockwork/ratvar/proc/start_brass_spread(turf/center)
	if(!center)
		return
	spread_turfs = spiral_block(center, CLOCK_RATVAR_SPREAD_RANGE)
	spread_cursor = 1
	var/ticks = max(1, round(CLOCK_RATVAR_SPREAD_TIME / CLOCK_RATVAR_SPREAD_TICK))
	spread_per_tick = max(1, ceil(length(spread_turfs) / ticks))
	spread_timer = addtimer(new /callback(src, nameof(src::spread_step())), CLOCK_RATVAR_SPREAD_TICK, TIMER_STOPPABLE | TIMER_LOOP)

/obj/structure/clockwork/ratvar/proc/spread_step()
	if(!spread_turfs || !length(spread_turfs))
		stop_spread()
		return
	var/end_index = min(length(spread_turfs), spread_cursor + spread_per_tick - 1)
	for(var/i in spread_cursor to end_index)
		clockworkify_turf(spread_turfs[i])
	spread_cursor = end_index + 1
	if(spread_cursor > length(spread_turfs))
		stop_spread()

/obj/structure/clockwork/ratvar/proc/stop_spread()
	if(spread_timer)
		deltimer(spread_timer)
		spread_timer = null
	spread_turfs = null

/obj/structure/clockwork/ratvar/proc/clockworkify_turf(turf/T)
	if(!T)
		return
	T.clockworkify()
	for(var/obj/O in T)
		O.clockworkify()
	for(var/mob/M in T)
		M.clockworkify()

/obj/structure/clockwork/ratvar/process()
	if(QDELETED(src))
		return
	handle_narsie()
	if(clash_target && QDELETED(src))
		return
	for(var/turf/T in range(CLOCK_RATVAR_CONVERT_RANGE, src))
		clockworkify_turf(T)
	move_ratvar()

/obj/structure/clockwork/ratvar/proc/handle_narsie()
	for(var/obj/machinery/singularity/narsie/N in narsie_list)
		if(QDELETED(N) || N.z != z)
			continue
		clash_target = N
		if(get_dist(src, N) <= CLOCK_RATVAR_CLASH_RANGE)
			resolve_clash(N)
		return
	clash_target = null

/obj/structure/clockwork/ratvar/proc/resolve_clash(obj/machinery/singularity/narsie/N)
	if(!N || QDELETED(N) || QDELETED(src))
		return
	var/datum/faction/clockwork/clockwork = get_clockwork_faction()
	var/datum/faction/bloodcult/blood = find_active_faction_by_type(/datum/faction/bloodcult)
	var/clockwork_roll = rand(1, clockwork ? max(1, clockwork.members.len) : 1)
	var/blood_roll = rand(1, blood ? max(1, blood.members.len) : 1)
	if(clockwork_roll >= blood_roll)
		visible_message("<span class='boldwarning'>Ratvar strikes down Nar-Sie!</span>")
		qdel(N)
	else
		visible_message("<span class='boldwarning'>Nar-Sie overwhelms Ratvar!</span>")
		qdel(src)

/obj/structure/clockwork/ratvar/proc/move_ratvar()
	var/turf/old_turf = get_turf(src)
	if(!old_turf)
		return
	var/direction = 0
	if(clash_target && clash_target.z == z)
		direction = get_dir(src, clash_target)
	else
		if(!prey || QDELETED(prey) || prey.z != z || prey.stat == DEAD || isclockworkservant(prey))
			prey = pick_prey()
		if(prey)
			direction = get_dir(src, prey)
	if(!direction)
		direction = pick(list(NORTH, SOUTH, EAST, WEST))
	if(try_step(direction))
		return
	for(var/try_direction in list(NORTH, SOUTH, EAST, WEST))
		if(try_direction == direction)
			continue
		if(try_step(try_direction))
			return

/obj/structure/clockwork/ratvar/proc/try_step(direction)
	var/turf/old_turf = get_turf(src)
	step(src, direction)
	return get_turf(src) != old_turf

/obj/structure/clockwork/ratvar/proc/pick_prey()
	for(var/mob/living/L in living_mob_list)
		if(L.z != z || L.stat == DEAD || !L.mind)
			continue
		if(isclockworkservant(L))
			continue
		return L
	return null

/obj/structure/clockwork/ratvar/Destroy()
	processing_objects.Remove(src)
	stop_spread()
	prey = null
	clash_target = null
	if(clockwork_ratvar == src)
		clockwork_ratvar = null
	..()
