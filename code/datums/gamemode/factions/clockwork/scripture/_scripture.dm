/datum/clockwork_scripture
	var/id = null
	var/name = "scripture"
	var/plain_role = ""
	var/desc = ""
	var/tier = CLOCK_TIER_DRIVER
	var/list/held = null
	var/list/consumed = null
	var/invokers_required = 1
	var/channel_time = 0
	var/invocation = null
	var/invocation_mode = CLOCK_INVOKE_WHISPER
	var/needs_ghost = FALSE
	var/metal_cost = 0
	var/object_path = null
	var/quickbind_allowed = TRUE

/datum/clockwork_scripture/proc/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	if(!invoker || !S)
		return "The recital cannot begin."
	if(!isclockworkservant(invoker))
		return "Only servants of Ratvar may recite scripture."
	if(invoker.stat != CONSCIOUS)
		return "You must be awake to recite."
	if(!invoker.is_holding_item(S))
		return "You must hold your slab to recite."
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return "The Clockwork is silent."
	if(!faction.tier_unlocked(tier))
		return "This scripture is not yet unlocked."
	if(held && length(held) && !faction.has_components(held, S))
		return "Not enough components remain."
	if(consumed && length(consumed) && !faction.has_components(consumed, S))
		return "Not enough components remain."
	return null

/datum/clockwork_scripture/proc/recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = can_recite(invoker, S)
	if(reason)
		if(invoker)
			to_chat(invoker, "<span class='warning'>[reason]</span>")
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	var/list/invokers = gather_invokers(invoker)
	if(invokers.len < invokers_required)
		to_chat(invoker, "<span class='warning'>More servants must join the recital.</span>")
		return FALSE
	if(invocation)
		if(invocation_mode == CLOCK_INVOKE_WHISPER)
			invoker.whisper(invocation)
		else
			invoker.say(invocation)
	if(channel_time > 0 && !do_after(invoker, S, channel_time))
		return FALSE
	if(can_recite(invoker, S))
		to_chat(invoker, "<span class='warning'>The recital falters.</span>")
		return FALSE
	invokers = gather_invokers(invoker)
	if(invokers.len < invokers_required)
		to_chat(invoker, "<span class='warning'>More servants must join the recital.</span>")
		return FALSE
	if(consumed && length(consumed) && !faction.spend_components(consumed, S))
		to_chat(invoker, "<span class='warning'>Not enough components remain.</span>")
		return FALSE
	return invoke(invoker, S, invokers)

/datum/clockwork_scripture/proc/gather_invokers(mob/living/invoker)
	var/list/invokers = list()
	if(!invoker || invoker.stat != CONSCIOUS)
		return invokers
	invokers += invoker
	if(invokers_required <= 1)
		return invokers
	for(var/mob/living/M in range(1, invoker))
		if(M == invoker || M.stat != CONSCIOUS)
			continue
		if(!isclockworkservant(M))
			continue
		invokers += M
	return invokers

/datum/clockwork_scripture/proc/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	return FALSE

var/global/list/clockwork_scriptures = list()

/proc/initialize_clockwork_scriptures()
	if(length(clockwork_scriptures))
		return clockwork_scriptures
	for(var/scripture_type in typesof(/datum/clockwork_scripture))
		if(scripture_type == /datum/clockwork_scripture)
			continue
		var/datum/clockwork_scripture/scripture = new scripture_type
		if(scripture.id)
			clockwork_scriptures[scripture.id] = scripture
	return clockwork_scriptures

/proc/get_clockwork_scripture(id)
	if(!id)
		return null
	initialize_clockwork_scriptures()
	return clockwork_scriptures[id]
