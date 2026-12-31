/obj/item/device/mmi/posibrain/soul_vessel
	name = "soul vessel"
	desc = "A heavy brass cube with a single protruding cogwheel."
	icon = 'icons/obj/assemblies.dmi'
	icon_state = "soulvessel"
	req_access = list()

/obj/item/device/mmi/posibrain/soul_vessel/New()
	..()
	icon_state = "soulvessel"

/obj/item/device/mmi/posibrain/soul_vessel/search_for_candidates()
	. = ..()
	if(searching)
		icon_state = "soulvessel-searching"

/obj/item/device/mmi/posibrain/soul_vessel/reset_search()
	. = ..()
	if(!brainmob || !brainmob.mind)
		icon_state = "soulvessel"

/obj/item/device/mmi/posibrain/soul_vessel/transfer_personality(mob/candidate)
	. = ..()
	if(.)
		icon_state = "soulvessel-occupied"
		if(brainmob)
			name = "[initial(name)] ([brainmob.name])"

/obj/item/device/mmi/posibrain/soul_vessel/OnMobDeath(mob/living/carbon/brain/B)
	. = ..()
	if(istype(B))
		icon_state = "soulvessel"

/obj/item/device/mmi/posibrain/soul_vessel/attack_self(mob/living/user)
	if(!isclockworkservant(user))
		to_chat(user, "<span class='warning'>You fiddle around with [src], to no avail.</span>")
		return FALSE
	..()

/obj/item/device/mmi/posibrain/soul_vessel/proc/is_held_by_ratvar()
	return TRUE

/obj/item/device/mmi/posibrain/soul_vessel/attack(mob/living/target, mob/living/user, def_zone, originator)
	if(!user || !ishuman(target))
		return ..()
	if(!isclockworkservant(user))
		to_chat(user, "<span class='warning'>You fiddle around with [src], to no avail.</span>")
		return FALSE
	if(!can_extract(target, user))
		return TRUE
	user.visible_message("<span class='warning'>[user] presses [src] against [target]'s head, the cogwheel grinding.</span>",
		"<span class='brass'>You press [src] to [target]'s head and begin drawing out their consciousness.</span>")
	if(!do_after(user, target, CLOCK_SOUL_VESSEL_CHANNEL))
		return TRUE
	if(!src || !user.is_holding_item(src))
		return TRUE
	extract(target, user)
	return TRUE

/obj/item/device/mmi/posibrain/soul_vessel/proc/can_extract(mob/living/carbon/human/H, mob/living/user, bound = FALSE)
	if(!istype(H))
		return FALSE
	if(brainmob)
		if(brainmob.mind || brainmob.key)
			if(user)
				to_chat(user, "<span class='warning'>\The [src] is already occupied.</span>")
			return FALSE
	if(!bound && (!user || !isclockworkservant(user)))
		if(user)
			to_chat(user, "<span class='warning'>You fiddle around with [src], to no avail.</span>")
		return FALSE
	if(isclockworkservant(H))
		if(user)
			to_chat(user, "<span class='brass'>It would be more wise to revive your allies, friend.</span>")
		return FALSE
	if(!bound && H.stat == CONSCIOUS)
		to_chat(user, "<span class='warning'>[H] must be dead or unconscious for you to claim their mind!</span>")
		return FALSE
	if(!H.mind)
		if(user)
			to_chat(user, "<span class='warning'>[H] has no mind to claim!</span>")
		return FALSE
	if(!H.internal_organs_by_name["brain"] || !H.get_organ(LIMB_HEAD))
		if(user)
			to_chat(user, "<span class='warning'>[H] has no brain, and thus no mind to claim!</span>")
		return FALSE
	return TRUE

/obj/item/device/mmi/posibrain/soul_vessel/proc/extract(mob/living/carbon/human/H, mob/user, bound = FALSE)
	if(!can_extract(H, user, bound))
		return FALSE
	var/datum/organ/internal/brain/brain = H.internal_organs_by_name["brain"]
	var/datum/organ/external/head = H.get_organ(LIMB_HEAD)
	if(!brain || !head)
		return FALSE
	var/obj/item/organ/internal/brain/brain_item = brain.remove(H)
	if(!brain_item)
		return FALSE
	H.internal_organs_by_name["brain"] = null
	H.internal_organs_by_name -= "brain"
	H.internal_organs -= brain
	head.internal_organs -= brain
	brain_item.removed(H, user)
	if(!brain_item.brainmob || !brain_item.brainmob.mind)
		qdel(brain_item)
		return FALSE
	var/datum/mind/M = brain_item.brainmob.mind
	M.transfer_to(brainmob)
	brainmob.name = H.real_name
	brainmob.real_name = H.real_name
	if(H.dna)
		brainmob.dna = H.dna.Clone()
	brainmob.timeofhostdeath = H.timeofdeath ? H.timeofdeath : world.time
	brainmob.stat = CONSCIOUS
	brainmob.silent = 0
	brainmob.container = src
	brainmob.forceMove(src)
	brainmob.languages = H.languages
	brainmob.default_language = H.default_language
	brain_item.brainmob.key = null
	QDEL_NULL(brain_item.brainmob)
	qdel(brain_item)
	M.clockwork_harvested = TRUE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		INVOKE_EVENT(faction, /event/clockwork_harvested, "M" = M)
	if(H.stat != DEAD)
		H.death()
	icon_state = "soulvessel-occupied"
	name = "[initial(name)] ([brainmob.name])"
	playsound(H, 'sound/misc/buzzbeep.ogg', 50, TRUE, -1)
	return TRUE

/obj/item/device/mmi/posibrain/soul_vessel/proc/extract_bound_target(mob/living/carbon/human/H, mob/user)
	return extract(H, user, TRUE)

/obj/item/device/mmi/posibrain/soul_vessel/proc/transfer_mind_to(mob/new_character)
	if(!new_character || !brainmob || !brainmob.mind)
		return FALSE
	var/datum/mind/M = brainmob.mind
	M.transfer_to(new_character)
	qdel(src)
	return TRUE

/proc/find_held_soul_vessel(mob/living/M)
	if(!M)
		return null
	for(var/obj/item/I in M.held_items)
		if(!istype(I, /obj/item/device/mmi/posibrain/soul_vessel))
			continue
		var/obj/item/device/mmi/posibrain/soul_vessel/V = I
		if(V.brainmob && (V.brainmob.mind || V.brainmob.key))
			return V
	return null
