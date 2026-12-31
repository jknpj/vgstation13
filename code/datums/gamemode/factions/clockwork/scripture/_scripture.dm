/datum/clockwork_scripture
	var/id = null
	var/name = "scripture"
	var/plain_role = ""
	var/desc = ""
	var/tier = CLOCK_TIER_DRIVER
	var/list/held = null
	var/list/consumed = null
	var/invokers_required = 1
	var/invokers_max = 0
	var/channel_time = 0
	var/invocation = null
	var/invocation_mode = CLOCK_INVOKE_WHISPER
	var/needs_ghost = FALSE
	var/metal_cost = 0
	var/object_path = null
	var/quickbind_allowed = TRUE
	var/living_invokers_only = FALSE
	var/min_living_invokers = CLOCK_MIN_LIVING_INVOKERS
	var/total_invoker_weight = 0
	var/datum/mind/reciting_mind = null
	var/channel_completed_early = FALSE
	var/mob/dead/observer/ghost = null
	var/datum/recruiter/recruiter = null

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
	var/list/gathered = gather_invokers(invoker)
	var/list/invokers = gathered[1]
	if(gathered[2] < invokers_required)
		return "More servants or machines must join the recital."
	if(invokers.len < min_living_invokers)
		return "Not enough living servants stand in the recital."
	if(held && length(held) && !faction.has_components(held, S))
		return "Not enough components remain."
	if(consumed && length(consumed) && !faction.has_components(consumed, S))
		return "Not enough components remain."
	if(metal_cost > 0 && !find_metal_stack(invoker, metal_cost))
		return "You need more metal."
	return null

/datum/clockwork_scripture/proc/find_metal_stack(mob/living/invoker, amount)
	for(var/obj/item/stack/sheet/metal/M in list(invoker.get_active_hand(), invoker.get_inactive_hand()))
		if(M && M.amount >= amount)
			return M
	return null

/datum/clockwork_scripture/proc/get_channel_time(mob/living/invoker, list/invokers)
	if(clockwork_hour_active(get_area(invoker)))
		return channel_time * CLOCK_HOUR_CHANNEL_MULT
	return channel_time

/datum/clockwork_scripture/proc/on_channel_tick(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	return TRUE

/datum/clockwork_scripture/proc/channel_check(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers, mob/user, use_user_turf, user_original_location, atom/target, target_original_location, needhand, obj/item/originally_held_item, obj/item/tk_item)
	if(!do_after_default_checks(user, use_user_turf, user_original_location, target, target_original_location, needhand, originally_held_item, tk_item))
		return FALSE
	var/tick_result = FALSE
	try
		tick_result = on_channel_tick(invoker, S, invokers)
	catch
		return FALSE
	if(tick_result == CLOCK_CHANNEL_COMPLETED_EARLY)
		channel_completed_early = TRUE
		return FALSE
	return tick_result

/datum/clockwork_scripture/proc/clear_reciting_lock()
	if(!reciting_mind)
		return
	reciting_mind.clockwork_reciting = FALSE
	reciting_mind.clockwork_recite_expires = 0
	reciting_mind = null

/datum/clockwork_scripture/proc/recite(mob/living/invoker, obj/item/clockwork_slab/S)
	if(!invoker || !invoker.mind)
		return FALSE
	var/datum/mind/M = invoker.mind
	if(M.clockwork_reciting && M.clockwork_recite_expires && M.clockwork_recite_expires <= world.time)
		M.clockwork_reciting = FALSE
		M.clockwork_recite_expires = 0
	if(M.clockwork_reciting)
		return FALSE
	reciting_mind = M
	M.clockwork_reciting = TRUE
	M.clockwork_recite_expires = world.time + CLOCK_RECITE_LOCK_TIMEOUT
	channel_completed_early = FALSE
	try
		var/reason = can_recite(invoker, S)
		if(reason)
			clear_reciting_lock()
			to_chat(invoker, "<span class='warning'>[reason]</span>")
			return FALSE
		var/list/gathered = gather_invokers(invoker)
		var/list/invokers = gathered[1]
		if(gathered[2] < invokers_required || invokers.len < min_living_invokers)
			clear_reciting_lock()
			to_chat(invoker, "<span class='warning'>The chorus is not yet complete.</span>")
			return FALSE
		total_invoker_weight = gathered[2]
		if(invocation)
			if(invocation_mode == CLOCK_INVOKE_WHISPER)
				invoker.whisper(invocation)
			else if(invocation_mode == CLOCK_INVOKE_CHANT)
				for(var/mob/living/chorus_member in invokers)
					chorus_member.say(invocation)
			else
				invoker.say(invocation)
		var/channel_duration = get_channel_time(invoker, invokers)
		if(channel_duration > 0)
			var/callback/check = new /callback(src, nameof(src::channel_check()), invoker, S, invokers)
			if(!do_after(invoker, S, channel_duration, 10, TRUE, FALSE, check))
				if(!channel_completed_early)
					clear_reciting_lock()
					return FALSE
		reason = can_recite(invoker, S)
		if(reason)
			clear_reciting_lock()
			to_chat(invoker, "<span class='warning'>The recital falters.</span>")
			return FALSE
		gathered = gather_invokers(invoker)
		invokers = gathered[1]
		if(gathered[2] < invokers_required || invokers.len < min_living_invokers)
			clear_reciting_lock()
			to_chat(invoker, "<span class='warning'>The chorus is not yet complete.</span>")
			return FALSE
		total_invoker_weight = gathered[2]
		if(needs_ghost)
			M.clockwork_recite_expires = world.time + CLOCK_RECITE_LOCK_TIMEOUT
			recruiter = new /datum/recruiter(invoker)
			recruiter.display_name = name
			recruiter.role = ROLE_MINOR
			recruiter.jobban_roles = list(ROLE_MINOR)
			recruiter.player_volunteering = new /callback(src, nameof(src::ghost_volunteering()), invoker)
			recruiter.player_not_volunteering = new /callback(src, nameof(src::ghost_not_volunteering()), invoker)
			recruiter.recruited = new /callback(src, nameof(src::ghost_recruited()), invoker, S, invokers)
			recruiter.request_player()
			return TRUE
		. = finish_recital(invoker, S, invokers)
		clear_reciting_lock()
		return .
	catch
		clear_reciting_lock()
		return FALSE

/datum/clockwork_scripture/proc/finish_recital(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/invoked = FALSE
	try
		invoked = invoke(invoker, S, invokers)
	catch
		invoked = FALSE
	if(!invoked)
		if(invoker)
			to_chat(invoker, "<span class='warning'>The recital fails.</span>")
		return FALSE
	if((held && length(held)) || (consumed && length(consumed)))
		var/datum/faction/clockwork/faction = get_clockwork_faction()
		if(!faction || (held && length(held) && !faction.has_components(held, S)) || (consumed && length(consumed) && (!faction.has_components(consumed, S) || !faction.spend_components(consumed, S))))
			if(invoker)
				to_chat(invoker, "<span class='warning'>Not enough components remain.</span>")
			return FALSE
	if(metal_cost > 0)
		var/obj/item/stack/sheet/metal/M = find_metal_stack(invoker, metal_cost)
		if(!M)
			if(invoker)
				to_chat(invoker, "<span class='warning'>You need more metal.</span>")
			return FALSE
		M.use(metal_cost)
	if(object_path)
		new object_path(get_turf(invoker))
	return TRUE

/datum/clockwork_scripture/proc/ghost_volunteering(mob/living/invoker, mob/dead/observer/player, controls)
	to_chat(player, "<span class='recruit'>You are a possible candidate for [name]. Get ready. ([controls])</span>")

/datum/clockwork_scripture/proc/ghost_not_volunteering(mob/living/invoker, mob/dead/observer/player, controls)
	if(player.client)
		to_chat(player, "<span class='recruit'>A [name] awaits a spirit. ([controls])</span>")

/datum/clockwork_scripture/proc/ghost_recruited(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers, mob/dead/observer/player)
	QDEL_NULL(recruiter)
	. = FALSE
	try
		if(!player)
			if(invoker && invoker.mind)
				to_chat(invoker, "<span class='warning'>No spirit answers.</span>")
		else if(!invoker || !invoker.mind || invoker.stat != CONSCIOUS)
			. = FALSE
		else
			var/reason = can_recite(invoker, S)
			if(reason)
				to_chat(invoker, "<span class='warning'>[reason]</span>")
			else
				var/list/gathered = gather_invokers(invoker)
				invokers = gathered[1]
				if(gathered[2] < invokers_required || invokers.len < min_living_invokers)
					to_chat(invoker, "<span class='warning'>The chorus is not yet complete.</span>")
				else
					total_invoker_weight = gathered[2]
					ghost = player
					. = finish_recital(invoker, S, invokers)
	catch
		. = FALSE
	clear_reciting_lock()
	return .

/datum/clockwork_scripture/proc/gather_invokers(mob/living/invoker)
	var/list/invokers = list()
	if(!invoker)
		return list(invokers, 0)
	if(invoker.stat == CONSCIOUS && isclockworkservant(invoker))
		invokers += invoker
	var/max_invokers = invokers_max > 0 ? invokers_max : invokers_required
	var/max_living = max_invokers > 0 ? max_invokers : 1
	if(invoker.stat == CONSCIOUS)
		for(var/mob/living/M in range(1, invoker))
			if(invokers.len >= max_living)
				break
			if(M == invoker || M.stat != CONSCIOUS)
				continue
			if(!isclockworkservant(M))
				continue
			invokers += M
	var/weight = invokers.len
	if(!living_invokers_only && invoker.stat == CONSCIOUS)
		for(var/obj/structure/clockwork/S in range(CLOCK_MACHINE_INVOKER_RANGE, invoker))
			if(!isnull(S.health) && S.health <= 0)
				continue
			if(S.needs_apc_power)
				var/area/A = get_area(S)
				if(!A || !A.powered(EQUIP))
					continue
			weight += S.invoker_weight()
		for(var/mob/living/simple_animal/hostile/clockwork/C in range(CLOCK_MACHINE_INVOKER_RANGE, invoker))
			if(C.stat != CONSCIOUS)
				continue
			weight += C.invoker_weight()
	if(max_invokers > 0 && weight > max_invokers)
		weight = max_invokers
	return list(invokers, weight)

/datum/clockwork_scripture/proc/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	return !isnull(object_path)

var/global/list/clockwork_scriptures = list()

/proc/initialize_clockwork_scriptures()
	if(length(clockwork_scriptures))
		return clockwork_scriptures
	for(var/scripture_type in typesof(/datum/clockwork_scripture))
		if(scripture_type == /datum/clockwork_scripture)
			continue
		var/datum/clockwork_scripture/scripture = new scripture_type
		if(!scripture.id)
			continue
		if(clockwork_scriptures[scripture.id])
			stack_trace("Duplicate clockwork scripture id: [scripture.id]")
			continue
		clockwork_scriptures[scripture.id] = scripture
	return clockwork_scriptures

/proc/get_clockwork_scripture(id)
	if(!id)
		return null
	initialize_clockwork_scriptures()
	var/datum/clockwork_scripture/prototype = clockwork_scriptures[id]
	if(!prototype)
		return null
	return new prototype.type
