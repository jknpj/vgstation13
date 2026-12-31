/datum/faction/clockwork
	var/clockwork_rifts_opened = 0

/proc/clockwork_gavel_sees(atom/source, atom/target, sight_range)
	var/turf/start_turf = get_turf(source)
	var/turf/end_turf = get_turf(target)
	if(!start_turf || !end_turf || start_turf.z != end_turf.z)
		return FALSE
	if(get_dist(start_turf, end_turf) > sight_range)
		return FALSE
	var/turf/current = start_turf
	while(current && current != end_turf)
		if(current.opacity)
			return FALSE
		for(var/atom/A in current)
			if(A.opacity)
				return FALSE
		current = locate(current.x + sign(end_turf.x - current.x), current.y + sign(end_turf.y - current.y), current.z)
	return current == end_turf

/datum/clockwork_scripture/anima_fragment
	id = CLOCK_SCRIPTURE_ANIMA_FRAGMENT
	name = "Anima Fragment"
	plain_role = "vessel-piloted brute"
	desc = "Forms an empty anima fragment shell that accepts a soul vessel, posibrain or MMI."
	tier = CLOCK_TIER_APPLICATION
	consumed = CLOCK_COST_ANIMA
	invokers_required = CLOCK_ANIMA_INVOKERS
	channel_time = CLOCK_ANIMA_CHANNEL
	metal_cost = CLOCK_ANIMA_METAL
	invocation_mode = CLOCK_INVOKE_SPOKEN
	object_path = /mob/living/simple_animal/hostile/clockwork/anima_fragment

/datum/clockwork_scripture/sigils_of_transmission
	id = CLOCK_SCRIPTURE_SIGILS_OF_TRANSMISSION
	name = "Sigils of Transmission"
	plain_role = "shock carpet"
	desc = "Scatters faint shock sigils across nearby floors, drawing power from the area APC."
	tier = CLOCK_TIER_APPLICATION
	consumed = CLOCK_COST_TRANSMISSION
	invokers_max = INFINITY
	channel_time = CLOCK_TRANSMISSION_CHANNEL
	invocation_mode = CLOCK_INVOKE_SPOKEN

/datum/clockwork_scripture/sigils_of_transmission/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invoker)
		return FALSE
	var/area/A = get_area(invoker)
	if(!A)
		return FALSE
	var/list/turfs = list()
	for(var/turf/simulated/floor/F in A)
		turfs += F
	if(!length(turfs))
		return FALSE
	var/remaining = round(total_invoker_weight) * CLOCK_TRANSMISSION_PER_INVOKER
	var/placed = 0
	while(remaining > 0 && length(turfs))
		remaining--
		var/turf/picked = pick(turfs)
		turfs -= picked
		if(locate(/obj/effect/clockwork_sigil) in picked)
			continue
		var/obj/effect/clockwork_sigil/transmission/sigil = new(picked)
		sigil.creator_key = key_name(invoker)
		placed++
	return placed > 0

/datum/clockwork_scripture/memory_allocation
	id = CLOCK_SCRIPTURE_MEMORY_ALLOCATION
	name = "Memory Allocation"
	plain_role = "bound warrior spirit"
	desc = "Binds a willing spirit to the caster as a warrior revenant."
	tier = CLOCK_TIER_APPLICATION
	consumed = CLOCK_COST_MEMORY
	channel_time = CLOCK_MEMORY_CHANNEL
	invocation = "Tenag zr zvtug yrtraq xavtug!"
	invocation_mode = CLOCK_INVOKE_WHISPER
	needs_ghost = TRUE

/datum/clockwork_scripture/memory_allocation/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	if(clockwork_revenant_pact_count() >= clockwork_revenant_pact_limit())
		return "The Hierophant Network cannot bind another revenant."
	return null

/datum/clockwork_scripture/memory_allocation/get_channel_time(mob/living/invoker, list/invokers)
	return ..() + clockwork_revenant_recital_penalty()

/datum/clockwork_scripture/memory_allocation/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invoker || !ghost)
		if(invoker)
			to_chat(invoker, "<span class='warning'>No spirit answers the call.</span>")
		return FALSE
	if(!ghost.key)
		to_chat(invoker, "<span class='warning'>No spirit answers the call.</span>")
		return FALSE
	var/mob/living/simple_animal/hostile/clockwork/warrior_revenant/R = new(get_turf(invoker))
	R.key = ghost.key
	if(!R.bind_host(invoker))
		qdel(R)
		to_chat(invoker, "<span class='warning'>The pact cannot be bound.</span>")
		return FALSE
	invoker.visible_message("<span class='warning'>A clockwork revenant takes shape beside [invoker]!</span>",
		"<span class='sevtug'>A warrior spirit settles into your mind, bound to your soul.</span>")
	return TRUE

/datum/clockwork_scripture/interdiction_lens
	id = CLOCK_SCRIPTURE_INTERDICTION_LENS
	name = "Interdiction Lens"
	plain_role = "sabotage totem"
	desc = "Builds a powered lens that sabotages machines, cameras, radios or gravity in its range."
	tier = CLOCK_TIER_APPLICATION
	consumed = CLOCK_COST_LENS
	invokers_required = CLOCK_LENS_INVOKERS
	channel_time = CLOCK_LENS_CHANNEL
	invocation_mode = CLOCK_INVOKE_SPOKEN
	object_path = /obj/structure/clockwork/interdiction_lens

/datum/clockwork_scripture/interdiction_lens/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	return clockwork_structure_placement_reason(object_path, invoker)

/datum/clockwork_scripture/mania_motor
	id = CLOCK_SCRIPTURE_MANIA_MOTOR
	name = "Mania Motor"
	plain_role = "madness field"
	desc = "Builds a powered motor that whispers madness into nearby non-servants."
	tier = CLOCK_TIER_APPLICATION
	consumed = CLOCK_COST_MANIA
	invokers_required = CLOCK_MANIA_INVOKERS
	channel_time = CLOCK_MANIA_CHANNEL
	invocation_mode = CLOCK_INVOKE_SPOKEN
	object_path = /obj/structure/clockwork/mania_motor

/datum/clockwork_scripture/mania_motor/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	return clockwork_structure_placement_reason(object_path, invoker)

/datum/clockwork_scripture/ratvars_gavel
	id = CLOCK_SCRIPTURE_RATVARS_GAVEL
	name = "Ratvar's Gavel"
	plain_role = "named smite"
	desc = "Names a visible target and smites their mind with brain damage and hallucinations."
	tier = CLOCK_TIER_APPLICATION
	consumed = CLOCK_COST_GAVEL
	invokers_required = CLOCK_GAVEL_INVOKERS
	channel_time = CLOCK_GAVEL_CHANNEL
	invocation = "Chav'fu urngura urnil!"
	invocation_mode = CLOCK_INVOKE_CHANT
	var/target_name = null

/datum/clockwork_scripture/ratvars_gavel/get_channel_time(mob/living/invoker, list/invokers)
	if(isnull(target_name) && invoker && invoker.client)
		var/entered = input(invoker, "Speak the name of the one Ratvar shall judge.", name) as text
		target_name = entered ? trim(entered) : ""
	if(!length(target_name))
		return 0
	return ..()

/datum/clockwork_scripture/ratvars_gavel/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invoker)
		return FALSE
	if(!length(target_name))
		to_chat(invoker, "<span class='warning'>No name was spoken.</span>")
		return FALSE
	var/recheck = can_recite(invoker, S)
	if(recheck)
		to_chat(invoker, "<span class='warning'>[recheck]</span>")
		return FALSE
	var/lower_name = lowertext(target_name)
	var/mob/living/target = null
	var/unseen = FALSE
	for(var/mob/living/M in living_mob_list)
		if(isclockworkservant(M))
			continue
		if(!iscarbon(M) || !M.has_brain())
			continue
		if(!M.real_name || lowertext(M.real_name) != lower_name)
			continue
		var/seen = FALSE
		for(var/mob/living/watcher in range(CLOCK_GAVEL_SIGHT_RANGE, M))
			if(watcher.stat != CONSCIOUS || !isclockworkservant(watcher))
				continue
			if(clockwork_gavel_sees(watcher, M, CLOCK_GAVEL_SIGHT_RANGE))
				seen = TRUE
				break
		if(!seen)
			for(var/obj/structure/clockwork/warden/W in range(CLOCK_WARDEN_RANGE, M))
				if(clockwork_gavel_sees(W, M, CLOCK_WARDEN_RANGE))
					seen = TRUE
					break
		if(!seen)
			for(var/obj/structure/clockwork/obelisk/O in range(CLOCK_GAVEL_RELAY_RANGE, M))
				if(clockwork_gavel_sees(O, M, CLOCK_GAVEL_RELAY_RANGE))
					seen = TRUE
					break
		if(!seen)
			for(var/obj/structure/clockwork/chronometer/C in range(CLOCK_GAVEL_RELAY_RANGE, M))
				if(clockwork_gavel_sees(C, M, CLOCK_GAVEL_RELAY_RANGE))
					seen = TRUE
					break
		if(!seen)
			unseen = TRUE
			continue
		target = M
		break
	if(!target)
		if(unseen)
			to_chat(invoker, "<span class='warning'>Ratvar's gaze does not reach [target_name].</span>")
		else
			to_chat(invoker, "<span class='warning'>No such soul is known to Ratvar.</span>")
		return FALSE
	target.adjustBrainLoss(CLOCK_GAVEL_BRAIN)
	target.hallucination = max(target.hallucination, CLOCK_GAVEL_HALLUCINATION)
	add_logs(invoker, target, "smote with Ratvar's Gavel", 1, null, "+[CLOCK_GAVEL_BRAIN] brain damage, +[CLOCK_GAVEL_HALLUCINATION] hallucination")
	if(iscultist(target))
		target.adjustFireLoss(CLOCK_GAVEL_CULTIST_BURN)
		add_logs(invoker, target, "burned with Ratvar's Gavel", 1, null, "+[CLOCK_GAVEL_CULTIST_BURN] burn")
	target.visible_message("<span class='warning'>A thunderous bell tolls over [target]!</span>",
		"<span class='userdanger'>A terrible bell tolls inside your skull!</span>")
	return TRUE

/datum/clockwork_scripture/clockwork_obelisk
	id = CLOCK_SCRIPTURE_CLOCKWORK_OBELISK
	name = "Clockwork Obelisk"
	plain_role = "relay and gateway anchor"
	desc = "Builds a relay obelisk that broadcasts for the cult and anchors Spatial Gateways."
	tier = CLOCK_TIER_APPLICATION
	consumed = CLOCK_COST_OBELISK
	channel_time = CLOCK_OBELISK_CHANNEL
	invocation_mode = CLOCK_INVOKE_SPOKEN
	metal_cost = CLOCK_OBELISK_METAL
	object_path = /obj/structure/clockwork/obelisk

/datum/clockwork_scripture/clockwork_obelisk/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	return clockwork_structure_placement_reason(object_path, invoker)

/datum/clockwork_scripture/mending_motor
	id = CLOCK_SCRIPTURE_MENDING_MOTOR
	name = "Mending Motor"
	plain_role = "repairs and brasses an area"
	desc = "Builds a powered motor that mends constructs and turns the area to brass."
	tier = CLOCK_TIER_APPLICATION
	consumed = CLOCK_COST_MENDING
	invokers_required = CLOCK_MENDING_INVOKERS
	channel_time = CLOCK_MENDING_CHANNEL
	invocation_mode = CLOCK_INVOKE_SPOKEN
	metal_cost = CLOCK_MENDING_METAL
	object_path = /obj/structure/clockwork/mending_motor

/datum/clockwork_scripture/mending_motor/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	return clockwork_structure_placement_reason(object_path, invoker)

/datum/clockwork_scripture/vitality_matrix
	id = CLOCK_SCRIPTURE_VITALITY_MATRIX
	name = "Vitality Matrix"
	plain_role = "life-drain revival sigil"
	desc = "Places a draining matrix that revives dead servants with the life it steals."
	tier = CLOCK_TIER_APPLICATION
	consumed = CLOCK_COST_VITALITY
	living_invokers_only = TRUE
	invokers_required = CLOCK_VITALITY_MIN_INVOKERS
	invokers_max = CLOCK_VITALITY_MAX_INVOKERS
	channel_time = CLOCK_VITALITY_CHANNEL
	invocation = "Tvir gurve yvirf... gb gur snvgushy!"
	invocation_mode = CLOCK_INVOKE_CHANT

/datum/clockwork_scripture/vitality_matrix/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invoker)
		return FALSE
	var/turf/origin = get_turf(invoker)
	if(!origin)
		return FALSE
	var/owner_key = key_name(invoker)
	var/obj/effect/clockwork_sigil/vitality/replaced = null
	for(var/obj/effect/clockwork_sigil/vitality/existing in clockwork_vitality_matrices)
		if(existing.owner_key == owner_key)
			replaced = existing
			break
	for(var/obj/effect/clockwork_sigil/other in origin)
		if(QDELETED(other) || other == replaced)
			continue
		return FALSE
	if(replaced)
		replaced.dispel(invoker, "replaced")
	var/obj/effect/clockwork_sigil/vitality/matrix = new(origin)
	matrix.owner_key = owner_key
	var/list/used_turfs = list(origin)
	for(var/mob/living/helper in invokers)
		if(!helper || helper == invoker || helper.stat != CONSCIOUS || !isclockworkservant(helper))
			continue
		var/turf/helper_turf = get_turf(helper)
		if(!helper_turf || (helper_turf in used_turfs))
			continue
		var/occupied = FALSE
		for(var/obj/effect/clockwork_sigil/other in helper_turf)
			if(!QDELETED(other))
				occupied = TRUE
				break
		if(occupied)
			continue
		used_turfs += helper_turf
		var/obj/effect/clockwork_sigil/vitality_circle/circle = new(helper_turf)
		circle.matrix = matrix
		matrix.circles += circle
	invoker.visible_message("<span class='warning'>A blue sigil spreads beneath [invoker] as magenta circles ring the chorus!</span>",
		"<span class='brass'>A vitality matrix awakens beneath you.</span>")
	return TRUE

/datum/clockwork_scripture/tinkerers_daemon
	id = CLOCK_SCRIPTURE_TINKERERS_DAEMON
	name = "Tinkerer's Daemon"
	plain_role = "component factory"
	desc = "Builds a daemon that produces components into the caches."
	tier = CLOCK_TIER_APPLICATION
	consumed = CLOCK_COST_DAEMON
	channel_time = CLOCK_DAEMON_CHANNEL
	invocation_mode = CLOCK_INVOKE_SPOKEN
	metal_cost = CLOCK_DAEMON_METAL
	object_path = /obj/structure/clockwork/daemon

/datum/clockwork_scripture/tinkerers_daemon/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	return clockwork_structure_placement_reason(object_path, invoker)

/datum/clockwork_scripture/celestial_rift
	id = CLOCK_SCRIPTURE_CELESTIAL_RIFT
	name = "Celestial Rift"
	plain_role = "rift to Reebe"
	desc = "Tears open a stable two-way rift to the City of Cogs."
	tier = CLOCK_TIER_APPLICATION
	consumed = CLOCK_COST_RIFT
	invokers_required = CLOCK_RIFT_INVOKERS
	channel_time = CLOCK_RIFT_CHANNEL
	invocation = "Bcra gur jnl... gb gur Pvgl bs Pbtf!"
	invocation_mode = CLOCK_INVOKE_CHANT

/datum/clockwork_scripture/celestial_rift/proc/open_rift(mob/living/invoker)
	// Overridden by tests to simulate a successful Reebe load without the dungeon.
	return open_reebe(get_turf(invoker))

/datum/clockwork_scripture/celestial_rift/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return "The Clockwork is silent."
	if(reebe_is_open() || faction.clockwork_rifts_opened >= CLOCK_RIFT_MAX)
		return "The City of Cogs already touches the station."
	return null

/datum/clockwork_scripture/celestial_rift/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invoker)
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return FALSE
	if(reebe_is_open() || faction.clockwork_rifts_opened >= CLOCK_RIFT_MAX)
		to_chat(invoker, "<span class='warning'>The City of Cogs already touches the station.</span>")
		return FALSE
	faction.clockwork_rifts_opened++
	if(!open_rift(invoker))
		faction.clockwork_rifts_opened--
		to_chat(invoker, "<span class='warning'>The way to the City of Cogs will not open.</span>")
		return FALSE
	return TRUE
