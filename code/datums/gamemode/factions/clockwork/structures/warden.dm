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
	clockwork_wardens += src
	processing_objects += src
	set_clockwork_holomap_marker(CLOCK_HOLOMAP_MARKER_WARDEN)

/obj/structure/clockwork/warden/Destroy()
	clear_clockwork_holomap_marker(CLOCK_HOLOMAP_MARKER_WARDEN)
	clockwork_wardens -= src
	target = null
	return ..()

/obj/structure/clockwork/warden/process()
	if(!anchored)
		target = null
		return
	var/list/valid_targets = list()
	for(var/mob/living/L in view(CLOCK_WARDEN_RANGE, src))
		if(L.stat == DEAD || isclockworkservant(L))
			continue
		if(L.sdisabilities & BLIND || L.blinded)
			continue
		valid_targets += L
	if(target && !(target in valid_targets))
		target = null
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
		if(prob(CLOCK_WARDEN_DOT_CHANCE))
			L.playsound_local(get_turf(L), 'sound/machines/clockcult/ocularwarden-dot1.ogg', 75, 1)
		else
			L.playsound_local(get_turf(L), 'sound/machines/clockcult/ocularwarden-dot2.ogg', 75, 1)
	dir = get_dir(src, target)
