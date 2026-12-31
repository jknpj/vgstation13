/datum/clockwork_scripture/general
	tier = CLOCK_TIER_REVENANT
	invokers_required = CLOCK_GENERAL_INVOKERS
	channel_time = CLOCK_GENERAL_CHANNEL
	invocation_mode = CLOCK_INVOKE_CHANT
	needs_ghost = TRUE
	var/mob_path = null

/datum/clockwork_scripture/general/proc/get_host_vessel(mob/living/invoker)
	if(!invoker)
		return null
	for(var/obj/item/I in invoker.held_items)
		if(!istype(I, /obj/item/device/mmi/posibrain/soul_vessel))
			continue
		var/obj/item/device/mmi/posibrain/soul_vessel/V = I
		if(V.brainmob && (V.brainmob.mind || V.brainmob.key))
			return V
	return null

/datum/clockwork_scripture/general/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	. = ..()
	if(.)
		return
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return "The Clockwork is silent."
	if(clockwork_manifested_general_count() >= CLOCK_GENERALS_ACTIVE_MAX)
		return "Another general already walks the station."
	var/invocations = faction.clockwork_general_invocations[type] || 0
	if(invocations >= CLOCK_GENERAL_INVOCATIONS)
		return "[name] has already answered this round."
	needs_ghost = !get_host_vessel(invoker)
	return null

/datum/clockwork_scripture/general/proc/has_required_components(datum/faction/clockwork/faction, obj/item/clockwork_slab/S)
	if(!faction)
		return FALSE
	if(held && length(held) && !faction.has_components(held, S))
		return FALSE
	if(consumed && length(consumed) && !faction.has_components(consumed, S))
		return FALSE
	return TRUE

/datum/clockwork_scripture/general/proc/start_ghost_fallback(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(recruiter)
		QDEL_NULL(recruiter)
	recruiter = new /datum/recruiter(invoker)
	recruiter.display_name = name
	recruiter.role = ROLE_MINOR
	recruiter.jobban_roles = list(ROLE_MINOR)
	recruiter.player_volunteering = new /callback(src, nameof(src::ghost_volunteering()), invoker)
	recruiter.player_not_volunteering = new /callback(src, nameof(src::ghost_not_volunteering()), invoker)
	recruiter.recruited = new /callback(src, nameof(src::ghost_recruited()), invoker, S, invokers)
	recruiter.request_player()

/datum/clockwork_scripture/general/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/mob/dead/observer/chosen_ghost = ghost
	ghost = null
	if(!invoker || !mob_path)
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return FALSE
	if(!has_required_components(faction, S))
		return FALSE
	if(clockwork_manifested_general_count() >= CLOCK_GENERALS_ACTIVE_MAX)
		return FALSE
	var/invocations = faction.clockwork_general_invocations[type] || 0
	if(invocations >= CLOCK_GENERAL_INVOCATIONS)
		return FALSE
	var/turf/T = get_turf(invoker)
	if(!T)
		return FALSE
	if(chosen_ghost)
		var/mob/living/simple_animal/hostile/clockwork/general/G = new mob_path(T)
		if(!G)
			return FALSE
		if(chosen_ghost.key)
			G.key = chosen_ghost.key
		faction.clockwork_general_invocations[type] = invocations + 1
		if(!G.manifest(CLOCK_GENERAL_DURATION))
			faction.clockwork_general_invocations[type] = invocations
			qdel(G)
			return FALSE
		return TRUE
	var/obj/item/device/mmi/posibrain/soul_vessel/V = get_host_vessel(invoker)
	if(!V)
		return FALSE
	if(!V.brainmob || !V.brainmob.mind)
		return FALSE
	if(V.brainmob.client)
		var/answer = alert(V.brainmob, "The Clockwork calls you to manifest as [name]. Do you answer?", "Manifestation", "Accept", "Refuse")
		if(QDELETED(src) || QDELETED(invoker) || !invoker.is_holding_item(V))
			return FALSE
		if(get_clockwork_faction() != faction)
			return FALSE
		if(answer != "Accept")
			start_ghost_fallback(invoker, S, invokers)
			return FALSE
		invocations = faction.clockwork_general_invocations[type] || 0
		if(invocations >= CLOCK_GENERAL_INVOCATIONS)
			return FALSE
		if(clockwork_manifested_general_count() >= CLOCK_GENERALS_ACTIVE_MAX)
			return FALSE
		if(!V.brainmob || !V.brainmob.mind)
			return FALSE
		if(!has_required_components(faction, S))
			return FALSE
	var/datum/mind/M = V.brainmob.mind
	var/mob/living/simple_animal/hostile/clockwork/general/G = new mob_path(T)
	if(!G)
		return FALSE
	G.host_mind = M
	G.set_host_vessel(V)
	invoker.drop_from_inventory(V)
	V.forceMove(T)
	M.transfer_to(G)
	faction.clockwork_general_invocations[type] = invocations + 1
	if(!G.manifest(CLOCK_GENERAL_DURATION))
		faction.clockwork_general_invocations[type] = invocations
		G.host_mind = null
		G.set_host_vessel(null)
		qdel(G)
		return FALSE
	return TRUE

/datum/clockwork_scripture/neovgre
	id = CLOCK_SCRIPTURE_NEOVGRE
	name = "Neovgre, the Anima Bulwark"
	plain_role = "anima warmachine"
	desc = "Forges the Anima Bulwark, a brass war machine that only mortals may pilot."
	tier = CLOCK_TIER_REVENANT
	consumed = CLOCK_COST_NEOVGRE
	invokers_required = CLOCK_NEOVGRE_INVOKERS
	channel_time = CLOCK_NEOVGRE_CHANNEL
	metal_cost = CLOCK_NEOVGRE_METAL
	invocation_mode = CLOCK_INVOKE_CHANT
	object_path = /obj/mecha/combat/neovgre

/datum/clockwork_scripture/neovgre/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	. = ..()
	if(.)
		return
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction && faction.clockwork_neovgre_forged >= CLOCK_NEOVGRE_MAX)
		return "The Anima Bulwark has already been forged this round."
	return null

/datum/clockwork_scripture/neovgre/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction || faction.clockwork_neovgre_forged >= CLOCK_NEOVGRE_MAX)
		return FALSE
	if(!invoker || !S || !get_turf(invoker))
		return FALSE
	if(consumed && length(consumed) && !faction.has_components(consumed, S))
		return FALSE
	if(metal_cost > 0 && !find_metal_stack(invoker, metal_cost))
		return FALSE
	faction.clockwork_neovgre_forged++
	return TRUE

/datum/clockwork_scripture/nezbere
	parent_type = /datum/clockwork_scripture/general
	id = CLOCK_SCRIPTURE_NEZBERE
	name = "Nezbere, the Brass Eidolon"
	plain_role = "brass builder"
	desc = "Calls Nezbere, the Brass Eidolon, builder of Ratvar's greatest machines."
	tier = CLOCK_TIER_REVENANT
	consumed = CLOCK_COST_NEZBERE
	mob_path = /mob/living/simple_animal/hostile/clockwork/general/nezbere

/datum/clockwork_scripture/sevtug
	parent_type = /datum/clockwork_scripture/general
	id = CLOCK_SCRIPTURE_SEVTUG
	name = "Sevtug, the Formless Pariah"
	plain_role = "mind pariah"
	desc = "Calls Sevtug, the Formless Pariah, a creature that wears down the minds of men."
	tier = CLOCK_TIER_REVENANT
	consumed = CLOCK_COST_SEVTUG
	mob_path = /mob/living/simple_animal/hostile/clockwork/general/sevtug

/datum/clockwork_scripture/nzcrentr
	parent_type = /datum/clockwork_scripture/general
	id = CLOCK_SCRIPTURE_NZCRENTR
	name = "Nzcrentr, the Primordial Thunderbolt"
	plain_role = "primordial thunderbolt"
	desc = "Calls Nzcrentr, the Primordial Thunderbolt, a being of raw energy and thunder."
	tier = CLOCK_TIER_REVENANT
	consumed = CLOCK_COST_NZCRENTR
	mob_path = /mob/living/simple_animal/hostile/clockwork/general/nzcrentr

/datum/clockwork_scripture/inath_neq
	parent_type = /datum/clockwork_scripture/general
	id = CLOCK_SCRIPTURE_INATH_NEQ
	name = "Inath-Neq, the Resonant Cogwheel"
	plain_role = "resonant support"
	desc = "Calls Inath-Neq, the Resonant Cogwheel, a shield and voice for the faithful."
	tier = CLOCK_TIER_REVENANT
	consumed = CLOCK_COST_INATH_NEQ
	mob_path = /mob/living/simple_animal/hostile/clockwork/general/inath_neq
