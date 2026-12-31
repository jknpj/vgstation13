/obj/structure/clockwork/eminence_spire
	name = "eminence spire"
	desc = "A hulking machine of brass and power, with a sealed cradle in its center."
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "eminence_spire"
	anchored = TRUE
	density = TRUE
	health = CLOCK_SPIRE_HEALTH
	maxHealth = CLOCK_SPIRE_HEALTH
	breakable_flags = BREAKABLE_HIT
	breaks_text = "collapses into scrap"

	var/mob/living/carbon/human/sealed_body = null
	var/turf/sealed_body_turf = null
	var/list/candidates = list()
	var/list/votes = list()
	var/list/vote_actions = list()
	var/election_open = FALSE
	var/election_timer = null
	var/election_opener = null
	var/datum/recruiter/eminence/recruiter = null
	var/awaiting_ascension = FALSE
	var/datum/mind/winner_mind = null
	var/winner_name = ""
	var/ascend_retries_left = 0
	var/ascend_channel_time = CLOCK_EMINENCE_ASCEND_CHANNEL
	var/banish_channel_time = CLOCK_EMINENCE_BANISH_CHANNEL
	var/channeling = FALSE
	var/ascend_damage = 0
	var/next_election_at = 0

/obj/structure/clockwork/eminence_spire/process()
	if(sealed_body && QDELETED(sealed_body))
		handle_body_destroyed()

/obj/structure/clockwork/eminence_spire/examine(mob/user)
	..()
	if(sealed_body)
		to_chat(user, "<span class='brass'>Someone sleeps within the brass, still and silent.</span>")
	else if(awaiting_ascension)
		to_chat(user, "<span class='brass'>The spire hums, waiting for [winner_name] to ascend.</span>")
	else if(election_open)
		to_chat(user, "<span class='brass'>The spire hums with an open election.</span>")

/obj/structure/clockwork/eminence_spire/attack_hand(mob/user)
	if(isliving(user) && user.a_intent == I_HURT)
		return ..()
	if(!isliving(user) || !isclockworkservant(user))
		if(user)
			to_chat(user, "<span class='warning'>The spire's gears turn in patterns you cannot follow.</span>")
		return TRUE
	var/mob/living/L = user
	if(L.stat != CONSCIOUS)
		return TRUE
	if(awaiting_ascension)
		if(L.mind != winner_mind)
			to_chat(L, "<span class='warning'>The spire is waiting for [winner_name] to ascend.</span>")
			return TRUE
		if(!ishuman(L))
			to_chat(L, "<span class='warning'>Only a living human servant can channel here.</span>")
			return TRUE
		ascend(L)
		return TRUE
	if(election_open)
		if(nominate(L))
			to_chat(L, "<span class='notice'>You nominate yourself for the Eminence.</span>")
		else
			to_chat(L, "<span class='warning'>You cannot run for the Eminence right now.</span>")
		return TRUE
	if(clockwork_eminence && !QDELETED(clockwork_eminence))
		to_chat(L, "<span class='warning'>An Eminence already leads the servants.</span>")
		return TRUE
	if(world.time < next_election_at)
		to_chat(L, "<span class='warning'>The spire is still cooling from the last election.</span>")
		return TRUE
	if(open_election(L))
		to_chat(L, "<span class='notice'>The spire begins an election for the Eminence.</span>")
	return TRUE

/obj/structure/clockwork/eminence_spire/attackby(obj/item/I, mob/user)
	if(istype(I, /obj/item/weapon/nullrod) && isliving(user) && user.mind && user.mind.assigned_role == "Chaplain")
		var/mob/camera/eminence/E = clockwork_eminence
		if(E && !QDELETED(E))
			if(E.body)
				to_chat(user, "<span class='warning'>The Eminence is sealed in the brass. The rite cannot reach it.</span>")
				return TRUE
			attempt_banish(user, I)
			return TRUE
	return ..()

/obj/structure/clockwork/eminence_spire/proc/attempt_banish(mob/living/user, obj/item/weapon/nullrod/rod)
	if(!user || !rod || !user.mind || user.mind.assigned_role != "Chaplain")
		return FALSE
	if(!user.Adjacent(src) || !user.is_holding_item(rod))
		return FALSE
	var/mob/camera/eminence/E = clockwork_eminence
	if(!E || QDELETED(E) || E.body)
		return FALSE
	user.visible_message("<span class='notice'>[user] begins reciting a banishing rite over [src], holding the null rod aloft.</span>", "<span class='notice'>You begin reciting the banishing rite.</span>")
	if(!do_after(user, src, banish_channel_time, 10, TRUE))
		return FALSE
	if(QDELETED(src) || QDELETED(user) || !user.mind || user.mind.assigned_role != "Chaplain")
		return FALSE
	if(!user.is_holding_item(rod) || !user.Adjacent(src))
		return FALSE
	if(clockwork_eminence != E || QDELETED(E) || E.body)
		return FALSE
	if(E.end_ghost_eminence("banished by [key_name(user)]"))
		user.visible_message("<span class='notice'>The Eminence is cast out by the ringing of the null rod!</span>", "<span class='notice'>The Eminence is cast out!</span>")
		log_game("[key_name(user)] banished the Eminence with a null rod.")
		message_admins("[key_name(user)] banished the Eminence with a null rod.")
		return TRUE
	return FALSE

/obj/structure/clockwork/eminence_spire/proc/release_body(forced = FALSE)
	if(!sealed_body)
		return FALSE
	if(QDELETED(sealed_body))
		handle_body_destroyed()
		return FALSE
	var/mob/camera/eminence/E = clockwork_eminence
	if(E && !QDELETED(E) && E.body == sealed_body && E.spire == src)
		return E.descend(forced)
	var/mob/living/carbon/human/H = sealed_body
	var/turf/T = get_turf(src) || sealed_body_turf
	sealed_body = null
	sealed_body_turf = null
	processing_objects -= src
	icon_state = initial(icon_state)
	if(T)
		H.forceMove(T)
	return TRUE

/obj/structure/clockwork/eminence_spire/proc/handle_body_destroyed()
	if(!sealed_body)
		return FALSE
	var/mob/camera/eminence/E = clockwork_eminence
	sealed_body = null
	sealed_body_turf = null
	processing_objects -= src
	icon_state = initial(icon_state)
	if(!E || QDELETED(E) || !E.body)
		return FALSE
	var/datum/faction/clockwork/faction = E.clockwork_faction || get_clockwork_faction()
	var/datum/mind/M = E.mind
	E.body = null
	E.spire = null
	if(clockwork_eminence == E)
		clockwork_eminence = null
	var/turf/T = get_turf(src)
	if(M)
		var/mob/dead/observer/O = new /mob/dead/observer(T)
		M.transfer_to(O)
		if(faction)
			faction.remove_servant(M, "body destroyed")
	E.key = null
	if(faction)
		INVOKE_EVENT(faction, /event/clockwork_eminence_changed, null, FALSE)
	log_game("[M ? M.name : "Unknown"] lost their body in the Eminence spire.")
	message_admins("An ascended servant's body was destroyed with the Eminence spire; the servant became a ghost.")
	qdel(E)
	return TRUE

/obj/structure/clockwork/eminence_spire/Destroy()
	if(election_timer)
		deltimer(election_timer)
		election_timer = null
	QDEL_NULL(recruiter)
	remove_vote_actions()
	candidates = list()
	votes = list()
	election_opener = null
	election_open = FALSE
	awaiting_ascension = FALSE
	winner_mind = null
	winner_name = ""
	channeling = FALSE
	var/mob/camera/eminence/E = clockwork_eminence
	if(sealed_body)
		var/obj/body_ref = sealed_body
		if(QDELETED(body_ref))
			handle_body_destroyed()
		else
			var/released = FALSE
			if(E && !QDELETED(E) && E.body == body_ref && E.spire == src)
				released = release_body(TRUE)
				if(released)
					log_game("Eminence spire destroyed; the occupant was ejected and forced to descend.")
					message_admins("The Eminence spire was destroyed; its occupant was ejected and forced to descend.")
			if(!released && sealed_body)
				var/mob/living/carbon/human/H = sealed_body
				var/turf/T = get_turf(src) || sealed_body_turf
				sealed_body = null
				sealed_body_turf = null
				if(T)
					H.forceMove(T)
				log_game("Eminence spire destroyed; the sealed body was ejected.")
	else if(E && !QDELETED(E) && E.spire == src)
		E.spire = null
	sealed_body = null
	sealed_body_turf = null
	processing_objects -= src
	return ..()
