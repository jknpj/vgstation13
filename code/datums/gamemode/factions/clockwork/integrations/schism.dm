/datum/religion/proc/on_clockwork_doubt(mob/living/M, amount)
	return amount

/proc/get_clockwork_religion()
	if(!ticker)
		return null
	for(var/datum/religion/clockworkcult/R in ticker.religions)
		return R
	return null

/datum/faction/clockwork
	var/schism_line = null

/proc/get_clockwork_schism_line()
	var/line = get_clockwork_religion() ? CLOCK_SCHISM_LINE : null
	var/datum/faction/clockwork/F = get_clockwork_faction()
	if(F)
		F.schism_line = line
	return line

/obj/item/weapon/storage/bible/slab/afterattack(atom/A, mob/user, proximity_flag)
	. = ..()
	if(!proximity_flag || !user || !my_rel || !isturf(A))
		return
	if(!my_rel.leadsThisReligion(user))
		return
	var/datum/religion/clockworkcult/clockwork_religion = my_rel
	if(!istype(clockwork_religion))
		return
	if(!get_clockwork_faction())
		return
	var/new_turf = null
	if(istype(A, /turf/simulated/wall/r_wall/mineral/clockwork))
		new_turf = /turf/simulated/wall/r_wall
	else if(istype(A, /turf/simulated/wall/mineral/clockwork))
		new_turf = /turf/simulated/wall
	if(!new_turf)
		return
	if(clockwork_religion.next_deconsecrate > world.time)
		to_chat(user, "<span class='warning'>The covenant has not yet gathered the strength to strip more brass.</span>")
		return
	clockwork_religion.next_deconsecrate = world.time + CLOCK_SCHISM_DECONSECRATE_COOLDOWN
	var/turf/brass_turf = A
	playsound(brass_turf, 'sound/machines/clockcult/hour_tick_reverse.ogg', 50, TRUE)
	brass_turf.ChangeTurf(new_turf)
	user.visible_message("<span class='notice'>[user]'s slab-bible tolls, and the brass gives way to plain metal.</span>", "<span class='notice'>The brass loses its glow and turns back to mundane metal.</span>")
	log_admin("CLOCKWORK: [key_name(user)] deconsecrated a brass wall. [formatJumpTo(A)]")
	message_admins("CLOCKWORK: [key_name(user)] deconsecrated a brass wall. [formatJumpTo(A)]")
