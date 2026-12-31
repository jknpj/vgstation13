/obj/item/soulstone/attackby(obj/item/W, mob/user)
	if(istype(W, /obj/item/device/mmi/posibrain/soul_vessel))
		if(liberate_shade(src, user))
			return TRUE
		if(user && !(src.shade))
			to_chat(user, "<span class='warning'>The soulstone holds no shade to free.</span>")
			return TRUE
	return ..()

/proc/liberate_shade(obj/item/soulstone/stone, mob/living/user)
	if(!stone || !stone.shade || !user || !isclockworkservant(user))
		return FALSE
	var/mob/living/simple_animal/shade/S = stone.shade
	var/turf/T = get_turf(stone)
	stone.eject_shade(user)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.add_components(CLOCK_GEIS, CLOCK_SHADE_LIBERATION_GEIS)
	playsound(T, 'sound/misc/buzzbeep.ogg', 50, TRUE)
	user.visible_message("<span class='brass'>[user] pries [S]'s spirit loose from the soul stone.</span>", "<span class='brass'>The soul vessel hums and the shade slips free of its prison.</span>")
	log_admin("CLOCKWORK: [key_name(user)] liberated the shade [S.real_name] from a soulstone. [formatJumpTo(stone)]")
	message_admins("CLOCKWORK: [key_name(user)] liberated the shade [S.real_name] from a soulstone. [formatJumpTo(stone)]")
	add_logs(user, S, "liberated a shade from a soulstone", admin = FALSE, object = stone)
	if(faction && S.mind && S.client && faction.construct_slots_left() > 0)
		if(tgui_alert(S, "Ratvar offers you a beholder body. Will you take it?", "The Old Enemy", list("Accept", "Refuse"), CLOCK_SUBMISSION_CONSENT_TIME) == "Accept" && !QDELETED(S) && S.mind && faction.construct_slots_left() > 0)
			var/mob/living/simple_animal/hostile/clockwork/beholder/B = new(get_turf(S))
			S.mind.transfer_to(B)
			qdel(S)
	return TRUE

#ifdef CLOCKWORK_API_BODIES
/obj/item/clockwork_component
	var/next_old_enemy_glare = 0

/obj/item/clockwork_component/New()
	..()
	if(id == CLOCK_BELLIGERENT)
		processing_objects += src

/obj/item/clockwork_component/Destroy()
	processing_objects -= src
	return ..()

/obj/item/clockwork_component/process()
	if(id != CLOCK_BELLIGERENT)
		return
	var/mob/living/holder = loc
	if(!istype(holder) || !isclockworkservant(holder))
		return
	if(world.time < next_old_enemy_glare)
		return
	next_old_enemy_glare = world.time + CLOCK_OLD_ENEMY_GLARE_COOLDOWN
	if(!prob(CLOCK_OLD_ENEMY_GLARE_CHANCE))
		return
	for(var/atom/A in range(CLOCK_OLD_ENEMY_RANGE, holder))
		if(!istype(A, /obj/item/soulstone) && !istype(A, /obj/item/weapon/tome) && !istype(A, /mob/living/simple_animal/shade))
			continue
		to_chat(holder, "<span class='sinister'>The belligerent eye glares [dir2text(get_dir(holder, A))].</span>")
		return
#endif
