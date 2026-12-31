/obj/effect/clockwork_sigil/transmission
	name = "faint sigil"
	desc = "A faint golden sigil. The air around it crackles."
	icon_state = "transmission"
	alpha = CLOCK_TRANSMISSION_ALPHA
	var/mob/living/creator = null

/obj/effect/clockwork_sigil/transmission/Destroy()
	creator = null
	return ..()

/obj/effect/clockwork_sigil/transmission/on_trigger(mob/living/L)
	if(!L || L.stat == DEAD || isclockworkservant(L))
		return FALSE
	var/area/A = get_area(src)
	if(!A || !A.powered(EQUIP))
		return FALSE
	var/obj/machinery/power/apc/APC = A.areaapc
	if(!APC || !APC.cell)
		return FALSE
	var/shock = CLOCK_TRANSMISSION_SHOCK
	if(iscultist(L))
		shock *= CLOCK_TRANSMISSION_CULTIST_MULT
	var/cost = shock * CLOCK_TRANSMISSION_POWER_PER_SHOCK
	if(APC.cell.charge < cost || !APC.cell.use(cost))
		return FALSE
	add_logs(creator ? creator : L, L, "shocked by a transmission sigil", 1, null, "+[shock] burn")
	L.visible_message("<span class='warning'>[src] flares as it shocks [L]!</span>",
		"<span class='danger'>A jolt of electricity arcs through you!</span>")
	L.electrocute_act(shock, src)
	qdel(src)
	return TRUE

/obj/effect/clockwork_sigil/vitality
	name = "vitality matrix"
	desc = "A blue sigil that drinks the life of the unfaithful to restore dead servants."
	icon_state = "vitality"
	var/essence = 0
	var/mob/living/owner = null
	var/list/obj/effect/clockwork_sigil/vitality_circle/circles = list()

/obj/effect/clockwork_sigil/vitality/New()
	..()
	processing_objects += src

/obj/effect/clockwork_sigil/vitality/Destroy()
	processing_objects -= src
	owner = null
	for(var/obj/effect/clockwork_sigil/vitality_circle/C in circles)
		C.matrix = null
		qdel(C)
	circles.Cut()
	return ..()

/obj/effect/clockwork_sigil/vitality/process()
	if(QDELETED(src))
		return
	var/list/zones = circles.Copy()
	zones += src
	for(var/obj/effect/clockwork_sigil/zone in zones)
		var/turf/zone_turf = get_turf(zone)
		if(!zone_turf)
			continue
		for(var/mob/living/L in zone_turf)
			if(isclockworkservant(L))
				continue
			if(L.clockwork_vitality_drains >= CLOCK_VITALITY_MAX_USES)
				continue
			if(ishuman(L))
				var/mob/living/carbon/human/H = L
				if(M_HUSK in H.mutations)
					continue
			if(L.stat != DEAD)
				var/before = L.getToxLoss()
				L.adjustToxLoss(CLOCK_VITALITY_DRAIN)
				var/drained = L.getToxLoss() - before
				if(drained <= 0)
					continue
				if(is_reebe(src))
					essence += drained * CLOCK_REEBE_HEAL_MULT
				else
					essence += drained
				add_logs(owner ? owner : L, L, "drained by a vitality matrix", 1, null, "+[CLOCK_VITALITY_DRAIN] toxin")
			else
				if(is_reebe(src))
					essence += CLOCK_VITALITY_DRAIN * CLOCK_REEBE_HEAL_MULT
				else
					essence += CLOCK_VITALITY_DRAIN
			L.clockwork_vitality_drains++
			if(L.clockwork_vitality_drains >= CLOCK_VITALITY_MAX_USES)
				if(ishuman(L))
					var/mob/living/carbon/human/husk_target = L
					husk_target.ChangeToHusk()
				else
					L.visible_message("<span class='warning'>[L] collapses into a husk!</span>")
	var/turf/own_turf = get_turf(src)
	if(!own_turf || essence < CLOCK_VITALITY_ESSENCE_NEEDED)
		return
	for(var/mob/living/L in own_turf)
		if(essence < CLOCK_VITALITY_ESSENCE_NEEDED)
			break
		if(L.stat != DEAD || !isclockworkservant(L) || !L.mind || L.mind.suiciding)
			continue
		if(ishuman(L))
			var/mob/living/carbon/human/H = L
			if(M_HUSK in H.mutations)
				continue
		essence -= CLOCK_VITALITY_ESSENCE_NEEDED
		var/mob/dead/observer/G = get_ghost_from_mind(L.mind)
		if(G)
			G.reenter_corpse()
		L.revive(1)
		L.timeofdeath = 0
		L.visible_message("<span class='warning'>[L] gasps back to life as [src] flares bright blue!</span>",
			"<span class='brass'>Warm brass light pours into your body. You live again.</span>")

/obj/effect/clockwork_sigil/vitality_circle
	name = "vitality circle"
	desc = "A magenta circle tied to a vitality matrix."
	icon_state = "vitality_circle"
	var/obj/effect/clockwork_sigil/vitality/matrix = null

/obj/effect/clockwork_sigil/vitality_circle/Destroy()
	if(matrix)
		matrix.circles -= src
		matrix = null
	return ..()
