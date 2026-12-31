/proc/create_clockwork_object(path, mob/living/invoker)
	if(!path || !invoker)
		return null
	var/turf/T = get_turf(invoker)
	if(!T)
		return null
	var/atom/movable/M = new path(T)
	if(istype(M, /obj/item))
		invoker.put_in_hands(M)
	return M

/datum/clockwork_scripture/judicial_visor
	id = "judicial_visor"
	name = "Judicial Visor"
	plain_role = "delayed area smite"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms a judicial visor that can mark an area for judgement."
	consumed = CLOCK_COST_VISOR
	invocation = "S'betr zr neovgre yraf!"
	invocation_mode = CLOCK_INVOKE_WHISPER

/datum/clockwork_scripture/judicial_visor/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/obj/item/I = create_clockwork_object(/obj/item/clothing/glasses/judicial_visor, invoker)
	if(!I)
		return FALSE
	invoker.visible_message("<span class='warning'>A strange purple-lensed visor forms in [invoker]'s hands.</span>",
		"<span class='brass'>You form a judicial visor, which is capable of smiting a small area.</span>")
	return TRUE

/datum/clockwork_scripture/ocular_warden
	id = "ocular_warden"
	name = "Ocular Warden"
	plain_role = "turret"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms an automatic short-range turret that attacks nearby non-servants."
	consumed = CLOCK_COST_WARDEN
	channel_time = CLOCK_WARDEN_CHANNEL
	invocation = "Thne'qvnaf bs gur Ratvar, qrs'raq!"
	invocation_mode = CLOCK_INVOKE_SPOKEN

/datum/clockwork_scripture/ocular_warden/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/obj/structure/clockwork/warden/W = create_clockwork_object(/obj/structure/clockwork/warden, invoker)
	if(!W)
		return FALSE
	invoker.visible_message("<span class='warning'>A brass eye takes shape and slowly rises into the air, its red iris glaring!</span>",
		"<span class='brass'>You form an ocular warden, which will focus its searing gaze upon nearby unenlightened.</span>")
	return TRUE

/datum/clockwork_scripture/volt_void
	id = "volt_void"
	name = "Volt Void"
	plain_role = "drain machines into yourself"
	tier = CLOCK_TIER_SCRIPT
	desc = "Drains energy from nearby power sources while chanting, burning the caster."
	consumed = CLOCK_COST_VOLT_VOID
	channel_time = CLOCK_VOLT_MAX_CHANNEL
	invocation = "Qenj punetr gb guv'f furyy!"
	invocation_mode = CLOCK_INVOKE_CHANT
	var/energy_absorbed = 0

/datum/clockwork_scripture/volt_void/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	return volt_void_tick(invoker)

/datum/clockwork_scripture/volt_void/proc/volt_void_tick(mob/living/invoker)
	if(!invoker || invoker.stat != CONSCIOUS)
		return FALSE
	var/absorbed = 0
	for(var/atom/A in range(CLOCK_VOLT_RANGE, invoker))
		if(A == invoker)
			continue
		var/obj/item/weapon/cell/C = A.get_cell()
		if(!C || C.charge <= 0)
			continue
		if(isliving(A))
			var/mob/living/AL = A
			if(isclockworkservant(AL))
				continue
		if(istype(A, /obj/mecha))
			var/obj/mecha/M = A
			if(M.occupant && isclockworkservant(M.occupant))
				continue
		var/drained = min(C.charge, CLOCK_VOLT_DRAIN_RATE)
		if(drained <= 0)
			continue
		if(!C.use(drained))
			continue
		absorbed += drained
	if(absorbed <= 0)
		return FALSE
	invoker.visible_message("<span class='warning'>[invoker] flares a brilliant orange!</span>",
		"<span class='warning'>You feel the warmth of electricity running into your body.</span>")
	var/burn = absorbed * CLOCK_VOLT_BURN_PER_UNIT / CLOCK_VOLT_UNIT_CHARGE
	var/remaining = burn
	if(ishuman(invoker))
		var/mob/living/carbon/human/H = invoker
		for(var/datum/organ/external/O in H.organs)
			if(remaining <= 0)
				break
			if(!O.is_robotic() || !O.is_existing())
				continue
			var/heal_burn = min(remaining, O.burn_dam)
			if(heal_burn > 0)
				O.heal_damage(0, heal_burn, robo_repair = TRUE)
				remaining -= heal_burn
			if(remaining <= 0)
				break
			var/heal_brute = min(remaining, O.brute_dam)
			if(heal_brute > 0)
				O.heal_damage(heal_brute, 0, robo_repair = TRUE)
				remaining -= heal_brute
	if(remaining > 0)
		invoker.adjustFireLoss(remaining)
	energy_absorbed += absorbed
	var/components = 0
	while(energy_absorbed >= CLOCK_VOLT_ENERGY_PER_COMPONENT)
		energy_absorbed -= CLOCK_VOLT_ENERGY_PER_COMPONENT
		components++
	if(components > 0)
		var/datum/role/clockwork/servant/R = isclockworkservant(invoker)
		var/focus = R ? R.focus : null
		var/datum/faction/clockwork/faction = get_clockwork_faction()
		if(focus && faction)
			faction.add_components(focus, components)
	return TRUE

/datum/clockwork_scripture/replica_fabricator
	id = "replica_fabricator"
	name = "Replica Fabricator"
	plain_role = "brass RCD"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms a device that replaces station objects with their Ratvarian equivalents."
	consumed = CLOCK_COST_FABRICATOR
	invocation = "Jvgu guv'f qrivpr, uvf cerfrapr funyy or znqr xabja."
	invocation_mode = CLOCK_INVOKE_WHISPER

/datum/clockwork_scripture/replica_fabricator/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/obj/item/I = create_clockwork_object(/obj/item/device/rcd/clockwork, invoker)
	if(!I)
		return FALSE
	invoker.visible_message("<span class='warning'>A small brass device forms in [invoker]'s hands.</span>",
		"<span class='brass'>You form a replica fabricator.</span>")
	return TRUE

/datum/clockwork_scripture/fellowship_armory
	id = "fellowship_armory"
	name = "Fellowship Armory"
	plain_role = "armor for the group"
	tier = CLOCK_TIER_SCRIPT
	desc = "Equips the invoker and nearby servants with Ratvarian armor."
	consumed = CLOCK_COST_ARMORY
	channel_time = CLOCK_ARMORY_MAX_CHANNEL
	invocation = "Tenag zr Ratvar sentzrag!"
	invocation_mode = CLOCK_INVOKE_SPOKEN

/datum/clockwork_scripture/fellowship_armory/proc/get_channel_time(list/invokers)
	var/count = invokers ? length(invokers) : 1
	return max(CLOCK_ARMORY_MAX_CHANNEL - (count - 1) * CLOCK_ARMORY_SPEEDUP_PER_INVOKER, 0)

/datum/clockwork_scripture/fellowship_armory/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invokers || !length(invokers))
		invokers = list(invoker)
	for(var/mob/living/C in invokers)
		if(!C || C.stat != CONSCIOUS || !isclockworkservant(C))
			continue
		C.visible_message("<span class='warning'>Strange armor appears on [C]!</span>",
			"<span class='heavy_brass'>A bright shimmer runs down your body, equipping you with Ratvarian armor.</span>")
		playsound(C, 'sound/magic/clockwork/fellowship_armory.ogg', 50, TRUE)
		C.equip_to_slot_or_del(new /obj/item/clothing/head/helmet/ratvarian(null), slot_head)
		C.equip_to_slot_or_del(new /obj/item/clothing/suit/armor/ratvarian(null), slot_wear_suit)
		C.equip_to_slot_or_del(new /obj/item/clothing/gloves/ratvarian(null), slot_gloves)
		C.equip_to_slot_or_del(new /obj/item/clothing/shoes/magboots/ratvarian(null), slot_shoes)
	return TRUE

/datum/clockwork_scripture/function_call
	id = "function_call"
	name = "Function Call"
	plain_role = "summonable spear"
	tier = CLOCK_TIER_SCRIPT
	desc = "Binds a Ratvarian spear to the invoker's soul."
	consumed = CLOCK_COST_FUNCTION_CALL
	channel_time = CLOCK_FUNCTION_CALL_CHANNEL
	invocation = "Tenag zr zvtug ybat oynq'r!"
	invocation_mode = CLOCK_INVOKE_WHISPER

/datum/clockwork_scripture/function_call/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	if(invoker)
		for(var/datum/action/function_call/A in invoker.actions)
			return "You have already bound a Ratvarian spear to yourself!"
	return null

/datum/clockwork_scripture/function_call/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/datum/action/function_call/A = new()
	A.Grant(invoker)
	invoker.visible_message("<span class='warning'>A shimmer of yellow light infuses [invoker]!</span>",
		"<span class='brass'>You bind a Ratvarian spear to yourself. Use Function Call to summon it.</span>")
	return TRUE

/datum/clockwork_scripture/spatial_gateway
	id = "spatial_gateway"
	name = "Spatial Gateway"
	plain_role = "portal"
	tier = CLOCK_TIER_SCRIPT
	desc = "Opens a two-way gateway to an obelisk, chronometer, servant's slab, or Nzcrentr."
	consumed = CLOCK_COST_GATEWAY
	channel_time = CLOCK_GATEWAY_BASE_CHANNEL
	invocation = "Trarengr jenvgu ghaary!"
	invocation_mode = CLOCK_INVOKE_CHANT

/datum/clockwork_scripture/spatial_gateway/proc/get_channel_time(list/invokers)
	var/count = invokers ? length(invokers) : 1
	return CLOCK_GATEWAY_TIMES[max(1, min(count, length(CLOCK_GATEWAY_TIMES)))]

/datum/clockwork_scripture/spatial_gateway/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	if(!length(list_gateway_targets(invoker)))
		return "There are no other eligible targets for a Spatial Gateway!"
	return null

/datum/clockwork_scripture/spatial_gateway/proc/add_gateway_target(list/targets, atom/movable/target, mob/living/invoker)
	if(!target || target == invoker)
		return
	var/area/A = get_area(target)
	var/key = "[target.name] ([A ? A.name : "unknown"])"
	var/base_key = key
	var/suffix = 2
	while(targets[key])
		key = "[base_key] [suffix]"
		suffix++
	targets[key] = target

/datum/clockwork_scripture/spatial_gateway/proc/list_gateway_targets(mob/living/invoker)
	var/list/targets = list()
	if(!invoker)
		return targets
	for(var/obj/structure/clockwork/obelisk/O in world)
		if(O && O.anchored)
			add_gateway_target(targets, O, invoker)
	for(var/obj/structure/clockwork/chronometer/C in world)
		if(C && C.anchored)
			add_gateway_target(targets, C, invoker)
	for(var/mob/living/L in living_mob_list)
		if(!L || L == invoker || L.stat != CONSCIOUS || !isclockworkservant(L))
			continue
		for(var/obj/item/clockwork_slab/Slab in L)
			add_gateway_target(targets, L, invoker)
			break
	for(var/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/N in living_mob_list)
		if(N)
			add_gateway_target(targets, N, invoker)
	return targets

/datum/clockwork_scripture/spatial_gateway/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/list/targets = list_gateway_targets(invoker)
	if(!length(targets))
		return FALSE
	var/target_key = null
	if(invoker.client)
		target_key = input(invoker, "Choose a target to form a rift to.", "Spatial Gateway") as null|anything in targets
	else
		for(var/key in targets)
			target_key = key
			break
	if(!target_key)
		return FALSE
	var/atom/movable/target = targets[target_key]
	if(!target || target.gcDestroyed)
		return FALSE
	var/count = invokers ? length(invokers) : 1
	return !!open_clockwork_gateway(invoker, target, count)

/datum/clockwork_scripture/soul_vessel
	id = "soul_vessel"
	name = "Soul Vessel"
	plain_role = "mind trap"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms a soul vessel that can trap a mind for Ratvar."
	consumed = CLOCK_COST_SOUL_VESSEL
	invocation = "Ub'hfr gur fbhy bs gur ureqrq harayv'tugrarq!"
	invocation_mode = CLOCK_INVOKE_WHISPER

/datum/clockwork_scripture/soul_vessel/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/obj/item/I = create_clockwork_object(/obj/item/device/mmi/posibrain/soul_vessel, invoker)
	if(!I)
		return FALSE
	invoker.visible_message("<span class='warning'>A heavy brass cube with a single cogwheel forms in [invoker]'s hands.</span>",
		"<span class='brass'>You form a soul vessel.</span>")
	return TRUE

/datum/clockwork_scripture/eminence_spire
	id = "eminence_spire"
	name = "Eminence Spire"
	plain_role = "commander election"
	tier = CLOCK_TIER_SCRIPT
	desc = "Raises a spire where servants may elect an Eminence."
	consumed = CLOCK_COST_SPIRE
	invocation_mode = CLOCK_INVOKE_WHISPER

/datum/clockwork_scripture/eminence_spire/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/obj/structure/clockwork/eminence_spire/E = create_clockwork_object(/obj/structure/clockwork/eminence_spire, invoker)
	if(!E)
		return FALSE
	invoker.visible_message("<span class='warning'>A tall brass spire rises from the floor!</span>",
		"<span class='brass'>You raise an eminence spire.</span>")
	return TRUE

/datum/clockwork_scripture/construct
	needs_ghost = TRUE
	var/mob_path = null
	var/datum/recruiter/recruiter = null
	var/mob/living/pending_invoker = null

/datum/clockwork_scripture/construct/Destroy()
	QDEL_NULL(recruiter)
	pending_invoker = null
	return ..()

/datum/clockwork_scripture/construct/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	if(recruiter && recruiter.searching)
		return "A spirit is already answering the call."
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction || faction.construct_slots_left() <= 0)
		return "The Clockwork cannot sustain another construct."
	if(!find_held_soul_vessel(invoker) && !ticker)
		return "No spirits can hear the call."
	return null

/datum/clockwork_scripture/construct/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/obj/item/device/mmi/posibrain/soul_vessel/V = find_held_soul_vessel(invoker)
	if(V)
		var/turf/T = get_turf(invoker)
		if(!T)
			return FALSE
		var/mob/M = new mob_path(T)
		if(!M)
			return FALSE
		if(!V.transfer_mind_to(M))
			qdel(M)
			return FALSE
		notice_construct(invoker, M)
		return TRUE
	start_ghost_recruit(invoker)
	return TRUE

/datum/clockwork_scripture/construct/proc/notice_construct(mob/living/invoker, mob/M)
	if(invoker && M)
		invoker.visible_message("<span class='warning'>[M] takes shape from the brass!</span>",
			"<span class='brass'>The Clockwork shapes [M] into being.</span>")

/datum/clockwork_scripture/construct/proc/start_ghost_recruit(mob/living/invoker)
	pending_invoker = invoker
	recruiter = new /datum/recruiter(invoker)
	recruiter.display_name = name
	recruiter.role = ROLE_POSIBRAIN
	recruiter.jobban_roles = list(ROLE_POSIBRAIN)
	recruiter.logging = TRUE
	recruiter.recruited = new /callback(src, nameof(src::recruiter_recruited()))
	recruiter.request_player()

/datum/clockwork_scripture/construct/proc/recruiter_recruited(mob/dead/observer/player)
	var/mob/living/invoker = pending_invoker
	pending_invoker = null
	QDEL_NULL(recruiter)
	if(!player || !invoker || invoker.gcDestroyed)
		return
	var/turf/T = get_turf(invoker)
	if(!T)
		return
	var/mob/M = new mob_path(T)
	if(!M)
		return
	M.key = player.key
	notice_construct(invoker, M)

/datum/clockwork_scripture/clockwork_beholder
	parent_type = /datum/clockwork_scripture/construct
	id = "clockwork_beholder"
	name = "Clockwork Beholder"
	plain_role = "ghost-played flying turret"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms a player-controlled eye sentry that hovers and shoots heretics."
	consumed = CLOCK_COST_BEHOLDER
	channel_time = CLOCK_BEHOLDER_CHANNEL
	invocation = "S'betr yraf chav'fu urnguraf!"
	invocation_mode = CLOCK_INVOKE_SPOKEN
	mob_path = /mob/living/simple_animal/hostile/clockwork/beholder

/datum/clockwork_scripture/scavenging_cogspider
	parent_type = /datum/clockwork_scripture/construct
	id = "scavenging_cogspider"
	name = "Scavenging Cogspider"
	plain_role = "ghost-played builder"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms a MoMMI-like construct with a built-in replica fabricator."
	consumed = CLOCK_COST_COGSPIDER
	channel_time = CLOCK_COGSPIDER_CHANNEL
	invocation = "S'betr phyg gval nezbere."
	invocation_mode = CLOCK_INVOKE_SPOKEN
	mob_path = /mob/living/silicon/robot/mommi/cogspider

/proc/open_clockwork_gateway(atom/movable/origin, atom/movable/target, invokers_count = 1)
	if(!origin || !target)
		return null
	var/turf/T1 = get_turf(origin)
	var/turf/T2 = get_turf(target)
	if(!T1 || !T2)
		return null
	var/count = clamp(invokers_count, 1, length(CLOCK_GATEWAY_TIMES))
	var/lifetime = CLOCK_GATEWAY_DURATION * count
	var/unsafe = count >= CLOCK_GATEWAY_UNSAFE_INVOKERS
	var/obj/effect/clockwork_gateway/G1 = new(T1)
	var/obj/effect/clockwork_gateway/G2 = new(T2)
	G1.link_gateways(G2, lifetime, unsafe)
	return list(G1, G2)

/obj/effect/clockwork_gateway
	name = "spatial gateway"
	desc = "A gently thrumming tear in reality."
	icon = 'icons/effects/clockwork_effects.dmi'
	icon_state = "spatial_gateway"
	density = TRUE
	var/obj/effect/clockwork_gateway/linked_gateway = null
	var/lifetime = 0
	var/unsafe = FALSE
	var/timerid = null

/obj/effect/clockwork_gateway/Destroy()
	if(timerid)
		deltimer(timerid)
		timerid = null
	if(linked_gateway)
		var/obj/effect/clockwork_gateway/other = linked_gateway
		linked_gateway = null
		if(other && !other.gcDestroyed)
			other.linked_gateway = null
			if(other.timerid)
				deltimer(other.timerid)
				other.timerid = null
			qdel(other)
	return ..()

/obj/effect/clockwork_gateway/proc/link_gateways(obj/effect/clockwork_gateway/other, set_lifetime, set_unsafe)
	if(!other)
		return FALSE
	linked_gateway = other
	other.linked_gateway = src
	lifetime = set_lifetime
	other.lifetime = set_lifetime
	unsafe = set_unsafe
	other.unsafe = set_unsafe
	timerid = addtimer(new /callback(src, nameof(src::expire_gateway())), lifetime, TIMER_STOPPABLE)
	other.timerid = addtimer(new /callback(other, nameof(src::expire_gateway())), lifetime, TIMER_STOPPABLE)
	return TRUE

/obj/effect/clockwork_gateway/proc/expire_gateway()
	if(gcDestroyed)
		return
	visible_message("<span class='warning'>[src] closes with a soft chime.</span>")
	qdel(src)

/obj/effect/clockwork_gateway/Bumped(atom/movable/AM)
	if(AM && !AM.gcDestroyed)
		pass_through(AM)

/obj/effect/clockwork_gateway/attack_hand(mob/living/user)
	if(user && user.Adjacent(src) && pass_through(user))
		user.visible_message("<span class='warning'>[user] climbs through [src]!</span>",
			"<span class='danger'>You brace yourself and step through [src]...</span>")
		return TRUE
	return ..()

/obj/effect/clockwork_gateway/proc/pass_through(atom/movable/A)
	if(gcDestroyed || !linked_gateway || !A || A.gcDestroyed)
		return FALSE
	var/mob/AM = ismob(A) ? A : null
	if(AM && !isclockworkservant(AM) && unsafe)
		var/turf/dest = null
		for(var/i = 1 to CLOCK_GATEWAY_RANDOM_TURF_ATTEMPTS)
			var/turf/T = locate(rand(1, world.maxx), rand(1, world.maxy), map.zMainStation)
			if(!T || !istype(T, /turf/simulated/floor) || T.density)
				continue
			var/area/AR = get_area(T)
			if(!AR || AR == get_space_area())
				continue
			dest = T
			break
		if(dest)
			if(do_teleport(A, dest, FALSE, TRUE))
				if(isliving(A))
					var/mob/living/L = A
					L.adjustBrainLoss(CLOCK_GATEWAY_TRAUMA)
				return TRUE
	var/turf/destination = get_turf(linked_gateway)
	if(!destination)
		return FALSE
	if(!do_teleport(A, destination, FALSE, TRUE))
		return FALSE
	var/mob/TM = ismob(A) ? A : null
	if(TM && !isclockworkservant(TM) && isliving(TM))
		var/mob/living/L = A
		L.adjustBrainLoss(CLOCK_GATEWAY_TRAUMA)
	return TRUE