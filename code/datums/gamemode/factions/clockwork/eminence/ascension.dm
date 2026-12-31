/obj/structure/clockwork/eminence_spire/proc/ascend_check(mob/living/carbon/human/H, mob/user, use_user_turf, Location, atom/target, target_location, needhand, held, tk)
	if(QDELETED(src) || !H || QDELETED(H))
		return FALSE
	if(!do_after_default_checks(H, use_user_turf, Location, target, target_location, needhand, held, tk))
		return FALSE
	if(!channeling || !awaiting_ascension || winner_mind != H.mind)
		return FALSE
	if(H.stat != CONSCIOUS || H.restrained() || !isclockworkservant(H))
		return FALSE
	if(ascend_damage >= CLOCK_EMINENCE_ASCEND_BREAK_DAMAGE)
		return FALSE
	if(get_dist(H, src) > 1)
		return FALSE
	return TRUE

/obj/structure/clockwork/eminence_spire/proc/on_ascend_damaged(kind, amount)
	if(!channeling || QDELETED(src))
		return FALSE
	if(amount > 0)
		ascend_damage += amount
	return FALSE

/obj/structure/clockwork/eminence_spire/proc/ascend(mob/living/carbon/human/H)
	if(QDELETED(src) || !H || QDELETED(H))
		return FALSE
	if(!awaiting_ascension || !winner_mind || H.mind != winner_mind || channeling)
		return FALSE
	if(clockwork_eminence && !QDELETED(clockwork_eminence))
		return FALSE
	channeling = TRUE
	ascend_damage = 0
	icon_state = "eminence_spire-ascend"
	var/turf/start_turf = get_turf(H)
	var/atom/start_target_loc = loc
	var/channel_ok = FALSE
	if(start_turf && ascend_check(H, H, TRUE, start_turf, src, start_target_loc, FALSE, null, null))
		H.register_event(/event/damaged, src, nameof(src::on_ascend_damaged()))
		var/callback/check = new /callback(src, nameof(src::ascend_check()), H)
		channel_ok = do_after(H, src, ascend_channel_time, 10, FALSE, TRUE, check)
		if(!QDELETED(H))
			H.unregister_event(/event/damaged, src, nameof(src::on_ascend_damaged()))
	if(channel_ok && !QDELETED(src) && !QDELETED(H))
		channel_ok = ascend_check(H, H, TRUE, start_turf, src, start_target_loc, FALSE, null, null)
	else
		channel_ok = FALSE
	if(!channel_ok)
		channeling = FALSE
		ascend_damage = 0
		if(!QDELETED(src))
			icon_state = sealed_body ? "eminence_spire-occupied" : initial(icon_state)
			if(!QDELETED(H) && awaiting_ascension && winner_mind == H.mind)
				if(ascend_retries_left > 0)
					ascend_retries_left--
					to_chat(H, "<span class='warning'>The channel breaks! The vote stands; try again.</span>")
				else
					awaiting_ascension = FALSE
					winner_mind = null
					winner_name = ""
					next_election_at = world.time + CLOCK_EMINENCE_REELECT_COOLDOWN
					var/datum/faction/clockwork/faction = get_clockwork_faction()
					if(faction)
						faction.announce_to_servants(H, "The chosen servant failed to ascend. The spire falls silent.")
		return FALSE
	channeling = FALSE
	ascend_damage = 0
	var/datum/mind/M = H.mind
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	var/datum/role/clockwork/servant/R = M ? M.GetRole(CLOCKWORK_SERVANT) : null
	if(!M || !R || !faction || (clockwork_eminence && !QDELETED(clockwork_eminence)))
		icon_state = initial(icon_state)
		return FALSE
	var/turf/T = get_turf(src)
	if(!T)
		icon_state = initial(icon_state)
		return FALSE
	if(R.slab && !H.is_holding_item(R.slab))
		H.put_in_hands(R.slab)
	var/mob/camera/eminence/E = new(T)
	E.body = H
	E.spire = src
	E.clockwork_faction = faction
	E.release_turf = T
	clockwork_eminence = E
	E.setup_eminence()
	sealed_body = H
	sealed_body_turf = T
	M.transfer_to(E)
	H.mind = M
	R.ascended = TRUE
	H.forceMove(null)
	processing_objects += src
	icon_state = "eminence_spire-occupied"
	awaiting_ascension = FALSE
	winner_mind = null
	winner_name = ""
	candidates = list()
	votes = list()
	election_opener = null
	INVOKE_EVENT(faction, /event/clockwork_eminence_changed, E, TRUE)
	faction.announce_to_servants(E, "[H.real_name] has ascended into the Eminence!", 'sound/machines/clockcult/eminence_selected.ogg')
	log_game("[key_name(H)] ascended into the Eminence.")
	message_admins("[key_name(H)] ascended into the Eminence.")
	return TRUE

/mob/camera/eminence/proc/descend(forced = FALSE)
	if(QDELETED(src))
		return FALSE
	var/mob/living/carbon/human/H = body
	if(!H || QDELETED(H))
		return FALSE
	var/obj/structure/clockwork/eminence_spire/S = spire
	var/datum/mind/M = mind
	if(!M)
		return FALSE
	var/datum/role/clockwork/servant/R = M.GetRole(CLOCKWORK_SERVANT)
	if(!forced && !ratvar_awoken)
		var/awoken = (clockwork_faction && ("ratvar_awoken" in clockwork_faction.vars) && clockwork_faction.vars["ratvar_awoken"])
		if(!awoken && M.clockwork_descends_used >= CLOCK_EMINENCE_DESCENDS)
			to_chat(src, "<span class='warning'>You have already returned to your body as often as you can.</span>")
			return FALSE
	var/datum/faction/clockwork/faction = clockwork_faction || get_clockwork_faction()
	var/free_descent = forced || ratvar_awoken
	if(!free_descent && faction && ("ratvar_awoken" in faction.vars) && faction.vars["ratvar_awoken"])
		free_descent = TRUE
	var/turf/T = null
	if(S && !QDELETED(S))
		T = get_turf(S)
		S.sealed_body = null
		S.sealed_body_turf = null
		processing_objects -= S
		S.icon_state = initial(S.icon_state)
		S.next_election_at = world.time + CLOCK_EMINENCE_REELECT_COOLDOWN
	if(!T)
		T = release_turf || get_turf(src)
	body = null
	spire = null
	if(clockwork_eminence == src)
		clockwork_eminence = null
	if(ssd_timer)
		deltimer(ssd_timer)
		ssd_timer = null
	if(recall_timer)
		deltimer(recall_timer)
		recall_timer = null
	recall_pending = FALSE
	if(T)
		H.forceMove(T)
		if(H.client)
			new /obj/effect/eminence_cradle_open(T)
	M.transfer_to(H)
	if(R)
		R.ascended = FALSE
	if(!free_descent)
		M.clockwork_descends_used = (M.clockwork_descends_used || 0) + 1
	H.Stun(CLOCK_EMINENCE_DESCEND_STUN)
	H.visible_message("<span class='warning'>The brass cradle opens and [H] slips free!</span>", "<span class='notice'>You wake in your own body, dazed.</span>")
	if(faction)
		INVOKE_EVENT(faction, /event/clockwork_eminence_changed, null, FALSE)
		faction.announce_to_servants(H, "The Eminence has descended.", 'sound/machines/clockcult/eminence_selected.ogg')
	log_game("[key_name(H)] descended from the Eminence (forced=[forced]).")
	message_admins("[key_name(H)] descended from the Eminence[forced ? " (forced)" : ""].")
	qdel(src)
	return TRUE
