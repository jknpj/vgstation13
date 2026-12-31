/obj/structure/clockwork/warden
	name = "ocular warden"
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "ocular_warden"
	cv_value = CLOCK_CV_WARDEN
	health = CLOCK_WARDEN_HEALTH
	maxHealth = CLOCK_WARDEN_HEALTH
	var/atom/movable/target = null

/obj/structure/clockwork/warden/New()
	. = ..()
	if(QDELETED(src))
		return
	if(!valid_placement())
		qdel(src)
		return
	clockwork_wardens += src
	processing_objects += src

/obj/structure/clockwork/warden/Destroy()
	clockwork_wardens -= src
	target = null
	return ..()

/obj/structure/clockwork/warden/proc/valid_placement()
	if(clockwork_wardens.len >= length(clockwork_caches) * CLOCK_WARDENS_PER_CACHE)
		return FALSE
	for(var/obj/structure/clockwork/warden/W in clockwork_wardens)
		if(W != src && get_dist(src, W) < CLOCK_WARDEN_SPACING)
			return FALSE
	return TRUE

/obj/structure/clockwork/warden/proc/lose_target()
	target = null

/obj/structure/clockwork/warden/proc/find_targets()
	var/list/valid_targets = list()
	for(var/mob/living/L in view(CLOCK_WARDEN_RANGE, src))
		if(L.stat == DEAD || isclockworkservant(L))
			continue
		if(L.sdisabilities & BLIND || L.blinded)
			continue
		valid_targets += L
	return valid_targets

/obj/structure/clockwork/warden/process()
	if(!anchored)
		lose_target()
		return
	var/list/valid_targets = find_targets()
	if(target && !(target in valid_targets))
		lose_target()
	if(!target && valid_targets.len)
		target = pick(valid_targets)
		playsound(src, 'sound/machines/clockcult/ocularwarden-target.ogg', 50, TRUE)
		visible_message("<span class='warning'>[src] swivels to face [target].</span>")
	if(!target)
		return
	if(isliving(target))
		var/mob/living/L = target
		var/damage = CLOCK_WARDEN_DAMAGE
		if(iscultist(L))
			damage *= CLOCK_WARDEN_CULTIST_MULT
		L.adjustFireLoss(damage)
		if(prob(50))
			L.playsound_local(get_turf(L), 'sound/machines/clockcult/ocularwarden-dot1.ogg', 75, 1)
		else
			L.playsound_local(get_turf(L), 'sound/machines/clockcult/ocularwarden-dot2.ogg', 75, 1)
	dir = get_dir(src, target)
