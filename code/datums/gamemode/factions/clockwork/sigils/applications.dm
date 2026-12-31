var/global/list/clockwork_vitality_matrices = list()
var/global/list/clockwork_vitality_essence_given = list()

/obj/effect/clockwork_sigil/transmission
	name = "faint sigil"
	desc = "A faint golden sigil. The air around it crackles."
	icon_state = "transmission"
	alpha = CLOCK_TRANSMISSION_ALPHA
	var/creator_key = null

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
	if(APC.cell.charge < cost)
		return FALSE
	var/old_knockdown = L.knockdown
	var/dealt
	if(iscarbon(L))
		dealt = L.electrocute_act(shock, src, 1, LIMB_LEFT_FOOT, CLOCK_TRANSMISSION_STUN * SSmob.wait)
	else
		dealt = L.electrocute_act(shock, src)
	if(L.knockdown > old_knockdown)
		L.SetKnockdown(old_knockdown)
	if(dealt <= 0)
		return FALSE
	if(!APC.cell.use(cost))
		return FALSE
	var/attacker = creator_key ? creator_key : "A transmission sigil"
	L.attack_log += "\[[time_stamp()]\] Has been shocked by a transmission sigil ([attacker]). +[dealt] burn."
	log_attack("<font color='red'>[attacker] shocked [key_name(L)] with a transmission sigil (+[dealt] burn).</font>")
	L.visible_message("<span class='warning'>[src] flares as it shocks [L]!</span>",
		"<span class='danger'>A jolt of electricity arcs through you!</span>")
	qdel(src)
	return TRUE

/obj/effect/clockwork_sigil/vitality
	name = "vitality matrix"
	desc = "A blue sigil that drinks the life of the unfaithful to restore dead servants."
	icon_state = "vitality"
	var/essence = 0
	var/owner_key = null
	var/expires_at = 0
	var/list/obj/effect/clockwork_sigil/vitality_circle/circles = list()

/obj/effect/clockwork_sigil/vitality/New()
	..()
	processing_objects += src
	clockwork_vitality_matrices |= src
	expires_at = world.time + CLOCK_VITALITY_LIFETIME

/obj/effect/clockwork_sigil/vitality/Destroy()
	processing_objects -= src
	clockwork_vitality_matrices -= src
	for(var/obj/effect/clockwork_sigil/vitality_circle/C in circles)
		C.matrix = null
		qdel(C)
	circles.Cut()
	return ..()

/obj/effect/clockwork_sigil/vitality/proc/dispel(mob/user, reason)
	if(QDELETED(src))
		return
	var/who = user ? key_name(user) : (owner_key ? owner_key : "A vitality matrix")
	if(user)
		user.attack_log += "\[[time_stamp()]\] Dispelled a vitality matrix ([reason])."
	log_attack("<font color='red'>[who] dispelled a vitality matrix ([reason]).</font>")
	visible_message("<span class='warning'>[src] frays into fading brass light!</span>")
	qdel(src)

/obj/effect/clockwork_sigil/vitality/attackby(obj/item/I, mob/user)
	if(istype(I, /obj/item/weapon/nullrod))
		dispel(user, "null rod")
		return TRUE
	return ..()

/obj/effect/clockwork_sigil/vitality/bless()
	dispel(null, "holy water")

/obj/effect/clockwork_sigil/vitality/process()
	if(world.time >= expires_at)
		dispel(null, "expired")
		return
	var/turf/own_turf = get_turf(src)
	if(own_turf && own_turf.turf_reagents && own_turf.turf_reagents[HOLYWATER])
		dispel(null, "holy water")
		return
	var/who = owner_key ? owner_key : "A vitality matrix"
	for(var/obj/effect/clockwork_sigil/vitality_circle/zone in circles.Copy())
		var/turf/zone_turf = get_turf(zone)
		if(!zone_turf)
			continue
		for(var/mob/living/carbon/L in zone_turf)
			if(isclockworkservant(L) || L.is_clockwork_construct())
				continue
			if(ishuman(L))
				var/mob/living/carbon/human/preexisting_husk = L
				if(M_HUSK in preexisting_husk.mutations)
					continue
			var/mob_key = "\ref[L]"
			var/given = clockwork_vitality_essence_given[mob_key] ? clockwork_vitality_essence_given[mob_key] : 0
			if(L.stat == DEAD && given >= CLOCK_VITALITY_ESSENCE_NEEDED)
				if(ishuman(L))
					var/mob/living/carbon/human/husk_target = L
					husk_target.ChangeToHusk()
					clockwork_vitality_essence_given.Remove(mob_key)
					husk_target.attack_log += "\[[time_stamp()]\] Has been husked by a vitality matrix ([who])."
					log_attack("<font color='red'>[who] husked [key_name(husk_target)] with a vitality matrix.</font>")
				continue
			var/before = L.getToxLoss()
			L.adjustToxLoss(CLOCK_VITALITY_DRAIN)
			var/drained = L.getToxLoss() - before
			if(drained <= 0)
				continue
			var/gained = is_reebe(src) ? drained * CLOCK_REEBE_HEAL_MULT : drained
			essence += gained
			given += drained
			clockwork_vitality_essence_given[mob_key] = given
			if(L.stat == DEAD)
				L.attack_log += "\[[time_stamp()]\] Corpse drained by a vitality matrix ([who]). +[gained] essence."
				log_attack("<font color='red'>[who] drew [gained] essence from the corpse of [key_name(L)] with a vitality matrix.</font>")
			else
				L.attack_log += "\[[time_stamp()]\] Drained by a vitality matrix ([who]). +[drained] toxin."
				log_attack("<font color='red'>[who] drained [key_name(L)] with a vitality matrix (+[drained] toxin).</font>")
			if(L.stat == DEAD && given >= CLOCK_VITALITY_ESSENCE_NEEDED)
				if(ishuman(L))
					var/mob/living/carbon/human/husk_target = L
					husk_target.ChangeToHusk()
					clockwork_vitality_essence_given.Remove(mob_key)
					husk_target.attack_log += "\[[time_stamp()]\] Has been husked by a vitality matrix ([who])."
					log_attack("<font color='red'>[who] husked [key_name(husk_target)] with a vitality matrix.</font>")
	if(!own_turf || essence < CLOCK_VITALITY_ESSENCE_NEEDED)
		return
	for(var/mob/living/L in own_turf)
		if(essence < CLOCK_VITALITY_ESSENCE_NEEDED)
			break
		if(L.stat != DEAD || !isclockworkservant(L) || !L.mind || L.mind.suiciding)
			continue
		if(ishuman(L))
			var/mob/living/carbon/human/husk_check = L
			if(M_HUSK in husk_check.mutations)
				continue
		var/mob/dead/observer/G = get_ghost_from_mind(L.mind)
		if(!L.client && (!G || !G.can_reenter_corpse()))
			continue
		essence -= CLOCK_VITALITY_ESSENCE_NEEDED
		if(G)
			G.reenter_corpse()
		L.revive(1)
		L.timeofdeath = 0
		L.attack_log += "\[[time_stamp()]\] Revived by a vitality matrix ([who])."
		log_attack("<font color='red'>[who] revived [key_name(L)] with a vitality matrix.</font>")
		L.visible_message("<span class='warning'>[L] gasps back to life as [src] flares bright blue!</span>",
			"<span class='brass'>Warm brass light pours into your body. You live again.</span>")
		dispel(null, "spent on revival")
		return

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
