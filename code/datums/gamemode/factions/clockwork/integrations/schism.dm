/datum/religion/proc/on_clockwork_doubt(mob/living/M, amount)
	return amount

/proc/get_clockwork_religion()
	if(!ticker)
		return null
	for(var/datum/religion/clockworkcult/R in ticker.religions)
		return R
	return null

/datum/faction/clockwork
	var/schism_active = FALSE
	var/schism_line = null

/datum/faction/clockwork/proc/update_clockwork_schism()
	var/datum/religion/clockworkcult/R = get_clockwork_religion()
	schism_active = !isnull(R)
	schism_line = schism_active ? CLOCK_SCHISM_LINE : null
	return schism_active

/proc/get_clockwork_schism_line()
	var/datum/faction/clockwork/F = get_clockwork_faction()
	if(F)
		F.update_clockwork_schism()
		return F.schism_line
	if(get_clockwork_religion())
		return CLOCK_SCHISM_LINE
	return null

/datum/religion/clockworkcult/proc/deconsecrate_turf(turf/T, mob/user)
	if(!T || !istype(T))
		return FALSE
	var/new_turf = null
	if(istype(T, /turf/simulated/wall/r_wall/mineral/clockwork))
		new_turf = /turf/simulated/wall/r_wall
	else if(istype(T, /turf/simulated/wall/mineral/clockwork))
		new_turf = /turf/simulated/wall
	else if(istype(T, /turf/simulated/floor/mineral/clockwork))
		new_turf = /turf/simulated/floor/plating
	if(!new_turf)
		return FALSE
	if(next_deconsecrate > world.time)
		if(user)
			to_chat(user, "<span class='warning'>The covenant has not yet gathered the strength to strip more brass.</span>")
		return FALSE
	next_deconsecrate = world.time + CLOCK_SCHISM_DECONSECRATE_COOLDOWN
	playsound(T, 'sound/machines/clockcult/hour_tick_reverse.ogg', 50, TRUE)
	T.ChangeTurf(new_turf)
	if(user)
		user.visible_message("<span class='notice'>[user]'s slab-bible tolls, and the brass gives way to plain metal.</span>", "<span class='notice'>The brass loses its glow and turns back to mundane metal.</span>")
	return TRUE

/obj/item/weapon/storage/bible/slab
	desc = "A bizarre, ticking device... That looks broken."

/obj/item/weapon/storage/bible/slab/afterattack(atom/A, mob/user, proximity_flag)
	. = ..()
	if(!proximity_flag || !user || !my_rel || !isturf(A))
		return
	if(!my_rel.leadsThisReligion(user))
		return
	var/datum/religion/clockworkcult/clockwork_religion = my_rel
	if(!istype(clockwork_religion))
		return
	clockwork_religion.deconsecrate_turf(A, user)
