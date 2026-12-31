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
	if(!candidate || !brainmob)
		return FALSE
	searching = 0
	brainmob.ckey = candidate.ckey
	brainmob.stat = CONSCIOUS
	name = "[initial(name)] ([brainmob.name])"
	to_chat(brainmob, "<span class='heavy_brass'>You awaken inside a vessel of brass. The cogwheel turns, and the will of Ratvar hums through you.</span>")
	if(brainmob.mind)
		brainmob.mind.assigned_role = "Soul Vessel"
	var/turf/T = get_turf(loc)
	for(var/mob/M in viewers(T))
		M.show_message("<span class='notice'>\The [src] hums and pulses with brass light.</span>")
	playsound(src, 'sound/misc/buzzbeep.ogg', 50, TRUE)
	icon_state = "soulvessel-occupied"
	investigation_log(I_GHOST, "|| has been occupied by: [key_name(brainmob)]")
	return TRUE

/obj/item/device/mmi/posibrain/soul_vessel/radio_for_activation()
	var/turf/T = get_turf(src)
	if(!T)
		return
	var/area/A = get_area(src)
	var/datum/speech/speech = create_speech(message = "A soul vessel lies dormant in [A ? A.name : "an unknown location"].", frequency = SCI_FREQ, transmitter = src)
	speech.name = "[src]"
	speech.job = "Soul Vessel"
	Broadcast_Message(speech, data = 0, compression = 0, level = list(T.z), virtual_z = list(T.get_virtual_z()))
	qdel(speech)

/obj/item/device/mmi/posibrain/soul_vessel/OnMobDeath(mob/living/carbon/brain/B)
	. = ..()
	if(istype(B))
		icon_state = "soulvessel"

/obj/item/device/mmi/posibrain/soul_vessel/attack_self(mob/living/user)
	if(!isclockworkservant(user))
		to_chat(user, "<span class='warning'>You fiddle around with [src], to no avail.</span>")
		return FALSE
	..()

/obj/item/device/mmi/posibrain/soul_vessel/is_ratvar_held()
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
	if(gcDestroyed || !user.is_holding_item(src))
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
	var/harvested_key = key_name(H)
	var/datum/organ/internal/brain/brain = H.internal_organs_by_name["brain"]
	var/datum/organ/external/head = H.get_organ(LIMB_HEAD)
	if(!brain || !head)
		return FALSE
	var/mob/extractor = user || H
	var/obj/item/organ/internal/brain/brain_item = H.remove_internal_organ(extractor, brain, head)
	if(!istype(brain_item))
		return FALSE
	if(extractor.is_holding_item(brain_item))
		extractor.drop_from_inventory(brain_item)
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
	if(H.languages)
		brainmob.languages = H.languages.Copy()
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
	var/harvester = user ? key_name(user) : "a Clockwork Geis"
	log_admin("CLOCKWORK: [harvester] harvested [harvested_key] into a soul vessel. [formatJumpTo(src, "JMP")]")
	message_admins("CLOCKWORK: [harvester] harvested [harvested_key] into a soul vessel. [formatJumpTo(src, "JMP")]")
	if(user)
		add_logs(user, H, "harvested", admin = FALSE, object = src)
	else
		H.attack_log += "\[[time_stamp()]\] Has been harvested into a soul vessel by a Clockwork Geis."
	return TRUE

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
