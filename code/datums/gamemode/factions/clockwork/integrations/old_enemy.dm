/obj/item/soulstone/proc/ask_shade_body(mob/living/simple_animal/shade/S)
	if(!S.client)
		return null
	return tgui_alert(S, "Ratvar offers you a beholder body. Will you take it?", "The Old Enemy", list("Accept", "Refuse"), CLOCK_SUBMISSION_CONSENT_TIME)

/obj/item/soulstone/attackby(obj/item/W, mob/user)
	if(!istype(W, /obj/item/device/mmi/posibrain/soul_vessel))
		return ..()
	if(!src.shade)
		if(user)
			to_chat(user, "<span class='warning'>The soulstone holds no shade to free.</span>")
		return TRUE
	if(!user || !isclockworkservant(user))
		return ..()
	var/mob/living/simple_animal/shade/S = src.shade
	var/turf/T = get_turf(src)
	var/datum/role/cultist/cult_role = iscultist(S)
	if(cult_role)
		cult_role.Drop()
		to_chat(S, "<span class='brass'>The grip of Nar-Sie falls away from you.</span>")
	S.master = user
	eject_shade(user)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.add_components(CLOCK_GEIS, CLOCK_SHADE_LIBERATION_GEIS)
	if(T)
		playsound(T, 'sound/misc/buzzbeep.ogg', 50, TRUE)
	user.visible_message("<span class='brass'>[user] pries [S]'s spirit loose from the soul stone.</span>", "<span class='brass'>The soul vessel hums and the shade slips free of its prison.</span>")
	log_admin("CLOCKWORK: [key_name(user)] liberated the shade [S.real_name] from a soulstone. [formatJumpTo(src)]")
	message_admins("CLOCKWORK: [key_name(user)] liberated the shade [S.real_name] from a soulstone. [formatJumpTo(src)]")
	add_logs(user, S, "liberated a shade from a soulstone", admin = FALSE, object = src)
	var/datum/mind/M = S.mind
	if(faction && M && ask_shade_body(S) == "Accept")
		var/mob/living/simple_animal/hostile/clockwork/beholder/B = new(get_turf(S))
		M.transfer_to(B)
		if(isclockworkservant(B) || M.clockwork_harvested || faction.add_servant(B, CLOCK_SERVANT_SOURCE_LIBERATED))
			qdel(S)
		else
			M.transfer_to(S)
			qdel(B)
			to_chat(S, "<span class='warning'>The Clockwork will not take you.</span>")
	return TRUE

#ifdef CLOCKWORK_API_BODIES
/obj/item/clockwork_component
	var/next_old_enemy_glare = 0

/obj/item/clockwork_component/New()
	..()
	if(id == CLOCK_BELLIGERENT)
		processing_objects += src

/obj/item/clockwork_component/pickup(mob/user)
	. = ..()
	if(id == CLOCK_BELLIGERENT)
		processing_objects |= src

/obj/item/clockwork_component/Destroy()
	processing_objects -= src
	return ..()

/obj/item/clockwork_component/process()
	if(id != CLOCK_BELLIGERENT)
		return ..()
	var/mob/living/holder = loc
	if(!istype(holder) || !isclockworkservant(holder))
		return ..()
	if(world.time < next_old_enemy_glare)
		return
	var/atom/found = null
	for(var/atom/A in range(CLOCK_OLD_ENEMY_RANGE, holder))
		if(istype(A, /obj/item/soulstone) || istype(A, /obj/item/weapon/tome) || istype(A, /mob/living/simple_animal/shade))
			found = A
			break
		if(ismob(A))
			for(var/atom/movable/AM in get_contents_in_object(A))
				if(istype(AM, /obj/item/soulstone) || istype(AM, /obj/item/weapon/tome) || istype(AM, /mob/living/simple_animal/shade))
					found = AM
					break
		if(found)
			break
	if(!found)
		return
	next_old_enemy_glare = world.time + CLOCK_OLD_ENEMY_GLARE_COOLDOWN
	var/direction = get_dir(holder, found)
	if(direction)
		to_chat(holder, "<span class='sinister'>The belligerent eye glares [dir2text(direction)].</span>")
	else
		to_chat(holder, "<span class='sinister'>The belligerent eye glares right beside you.</span>")
#endif
