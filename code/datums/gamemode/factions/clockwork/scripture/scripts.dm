/datum/clockwork_scripture/judicial_visor
	id = CLOCK_SCRIPTURE_JUDICIAL_VISOR
	name = "Judicial Visor"
	plain_role = "delayed area smite"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms a judicial visor that can mark an area for judgement."
	consumed = CLOCK_COST_VISOR
	invocation = "S'betr zr neovgre yraf!"
	invocation_mode = CLOCK_INVOKE_WHISPER
	object_path = /obj/item/clothing/glasses/judicial_visor

/datum/clockwork_scripture/ocular_warden
	id = CLOCK_SCRIPTURE_OCULAR_WARDEN
	name = "Ocular Warden"
	plain_role = "turret"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms an automatic short-range turret that attacks nearby non-servants."
	consumed = CLOCK_COST_WARDEN
	channel_time = CLOCK_WARDEN_CHANNEL
	invocation = "Thne'qvnaf bs gur Ratvar, qrs'raq!"
	invocation_mode = CLOCK_INVOKE_SPOKEN
	object_path = /obj/structure/clockwork/warden

/datum/clockwork_scripture/ocular_warden/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	return clockwork_structure_placement_reason(object_path, invoker)

/datum/clockwork_scripture/volt_void
	id = CLOCK_SCRIPTURE_VOLT_VOID
	name = "Volt Void"
	plain_role = "drain machines into yourself"
	tier = CLOCK_TIER_SCRIPT
	desc = "Drains energy from nearby power sources while chanting, burning the caster."
	consumed = CLOCK_COST_VOLT_VOID
	channel_time = CLOCK_VOLT_MAX_CHANNEL
	invocation = "Qenj punetr gb guv'f furyy!"
	invocation_mode = CLOCK_INVOKE_CHANT
	var/energy_absorbed = 0
	var/last_tick_time = 0
	var/channel_start_time = 0
	var/cost_paid = FALSE
	var/absorbed_any = FALSE

/datum/clockwork_scripture/volt_void/get_channel_time(mob/living/invoker, list/invokers)
	channel_start_time = world.time
	if(clockwork_hour_active(get_area(invoker)))
		return channel_time * CLOCK_HOUR_CHANNEL_MULT
	return channel_time

/datum/clockwork_scripture/volt_void/on_channel_tick(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invoker || invoker.stat != CONSCIOUS)
		return FALSE
	var/elapsed = world.time - (last_tick_time ? last_tick_time : channel_start_time)
	last_tick_time = world.time
	if(elapsed <= 0)
		return TRUE
	if(!volt_void_tick(invoker, elapsed))
		return absorbed_any ? CLOCK_CHANNEL_COMPLETED_EARLY : FALSE
	absorbed_any = TRUE
	if(!cost_paid)
		if(consumed && length(consumed))
			var/datum/faction/clockwork/faction = get_clockwork_faction()
			if(!faction || !faction.spend_components(consumed, S))
				return FALSE
			consumed = null
		cost_paid = TRUE
	return TRUE

/datum/clockwork_scripture/volt_void/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	return TRUE

/datum/clockwork_scripture/volt_void/proc/volt_void_tick(mob/living/invoker, elapsed = null)
	if(!invoker || invoker.stat != CONSCIOUS)
		return FALSE
	if(isnull(elapsed))
		elapsed = CLOCK_VOLT_TICK
	var/per_source = round(CLOCK_VOLT_DRAIN_RATE * elapsed / (CLOCK_VOLT_TICK))
	if(per_source <= 0)
		return FALSE
	var/absorbed = 0
	for(var/atom/A in range(CLOCK_VOLT_RANGE, invoker))
		if(A == invoker)
			continue
		if(!istype(A, /obj/machinery/power/apc) && !istype(A, /obj/mecha) && !istype(A, /obj/spacepod) && !istype(A, /mob/living/silicon/robot))
			continue
		var/obj/item/weapon/cell/C = A.get_cell()
		if(!C || C.charge <= 0)
			continue
		var/mob/living/silicon/robot/drained_robot = null
		if(istype(A, /mob/living/silicon/robot))
			drained_robot = A
			if(isclockworkservant(drained_robot))
				continue
		if(istype(A, /obj/mecha))
			var/obj/mecha/M = A
			if(M.occupant && isclockworkservant(M.occupant))
				continue
		var/drained = min(C.charge, per_source)
		if(drained <= 0)
			continue
		if(!C.use(drained))
			continue
		absorbed += drained
		if(drained_robot)
			add_logs(invoker, drained_robot, "drained charge from", object = "Volt Void")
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
	id = CLOCK_SCRIPTURE_REPLICA_FABRICATOR
	name = "Replica Fabricator"
	plain_role = "brass RCD"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms a device that replaces station objects with their Ratvarian equivalents."
	consumed = CLOCK_COST_FABRICATOR
	invocation = "Jvgu guv'f qrivpr, uvf cerfrapr funyy or znqr xabja."
	invocation_mode = CLOCK_INVOKE_WHISPER
	object_path = /obj/item/device/rcd/clockwork

/datum/clockwork_scripture/fellowship_armory
	id = CLOCK_SCRIPTURE_FELLOWSHIP_ARMORY
	name = "Fellowship Armory"
	plain_role = "armor for the group"
	tier = CLOCK_TIER_SCRIPT
	desc = "Equips the invoker and nearby servants with Ratvarian armor."
	consumed = CLOCK_COST_ARMORY
	channel_time = CLOCK_ARMORY_MAX_CHANNEL
	invokers_max = CLOCK_CAP_MAX
	living_invokers_only = TRUE
	invocation = "Tenag zr Ratvar sentzrag!"
	invocation_mode = CLOCK_INVOKE_SPOKEN

/datum/clockwork_scripture/fellowship_armory/get_channel_time(mob/living/invoker, list/invokers)
	var/count = invokers ? length(invokers) : 1
	var/duration = max(CLOCK_ARMORY_MAX_CHANNEL - (count - 1) * CLOCK_ARMORY_SPEEDUP_PER_INVOKER, 0)
	if(clockwork_hour_active(get_area(invoker)))
		duration *= CLOCK_HOUR_CHANNEL_MULT
	return duration

/datum/clockwork_scripture/fellowship_armory/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invokers || !length(invokers))
		invokers = list(invoker)
	var/list/armor_slots = list(slot_head, slot_wear_suit, slot_gloves, slot_shoes)
	var/list/armor_paths = list(
		/obj/item/clothing/head/helmet/ratvarian,
		/obj/item/clothing/suit/armor/ratvarian,
		/obj/item/clothing/gloves/ratvarian,
		/obj/item/clothing/shoes/magboots/ratvarian,
	)
	for(var/mob/living/C in invokers)
		if(!C || C.stat != CONSCIOUS || !isclockworkservant(C))
			continue
		var/equipped_any = FALSE
		for(var/i = 1 to armor_slots.len)
			var/slot = armor_slots[i]
			if(C.get_item_by_slot(slot))
				continue
			var/path = armor_paths[i]
			var/obj/item/piece = new path(null)
			C.equip_to_slot_or_del(piece, slot)
			if(C.get_item_by_slot(slot) == piece)
				equipped_any = TRUE
		if(equipped_any)
			C.visible_message("<span class='warning'>Ratvarian armor shimmers into place on [C]!</span>",
				"<span class='heavy_brass'>A bright shimmer runs down your body, equipping you with Ratvarian armor.</span>")
			playsound(C, 'sound/magic/clockwork/fellowship_armory.ogg', 50, TRUE)
		else
			to_chat(C, "<span class='heavy_brass'>The brass shimmer fades; your armor is already whole.</span>")
	return TRUE

/datum/clockwork_scripture/function_call
	id = CLOCK_SCRIPTURE_FUNCTION_CALL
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
		"<span class='brass'>You bind a Ratvarian spear to yourself; it will answer your call.</span>")
	return TRUE

/datum/clockwork_scripture/spatial_gateway
	id = CLOCK_SCRIPTURE_SPATIAL_GATEWAY
	name = "Spatial Gateway"
	plain_role = "portal"
	tier = CLOCK_TIER_SCRIPT
	desc = "Opens a two-way gateway to an obelisk, chronometer, servant's slab, or Nzcrentr."
	consumed = CLOCK_COST_GATEWAY
	invokers_max = CLOCK_GATEWAY_MAX_INVOKERS
	invocation = "Trarengr jenvgu ghaary!"
	invocation_mode = CLOCK_INVOKE_CHANT

/datum/clockwork_scripture/spatial_gateway/get_channel_time(mob/living/invoker, list/invokers)
	var/weight = max(1, total_invoker_weight)
	var/duration = CLOCK_GATEWAY_TIMES[max(1, min(weight, length(CLOCK_GATEWAY_TIMES)))]
	if(clockwork_hour_active(get_area(invoker)))
		duration *= CLOCK_HOUR_CHANNEL_MULT
	return duration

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
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction && islist(faction.structures))
		for(var/obj/structure/clockwork/obelisk/O in faction.structures)
			if(O && !O.gcDestroyed && O.anchored)
				add_gateway_target(targets, O, invoker)
		for(var/obj/structure/clockwork/chronometer/C in faction.structures)
			if(C && !C.gcDestroyed && C.anchored)
				add_gateway_target(targets, C, invoker)
	for(var/mob/living/L in living_mob_list)
		if(!L || L == invoker)
			continue
		if(istype(L, /mob/living/simple_animal/hostile/clockwork/general/nzcrentr))
			add_gateway_target(targets, L, invoker)
			continue
		if(L.stat != CONSCIOUS || !isclockworkservant(L))
			continue
		for(var/obj/item/clockwork_slab/Slab in L)
			add_gateway_target(targets, L, invoker)
			break
	return targets

/datum/clockwork_scripture/spatial_gateway/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invoker || !S)
		return FALSE
	var/turf/origin_turf = get_turf(invoker)
	if(!origin_turf || !isturf(invoker.loc))
		return FALSE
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
	if(!invoker || invoker.stat != CONSCIOUS || !invoker.is_holding_item(S) || !isturf(invoker.loc) || get_turf(invoker) != origin_turf)
		return FALSE
	if(can_recite(invoker, S))
		return FALSE
	if(!target || target.gcDestroyed || !isturf(target.loc))
		return FALSE
	var/list/current_targets = list_gateway_targets(invoker)
	var/target_valid = FALSE
	for(var/current_key in current_targets)
		if(current_targets[current_key] == target)
			target_valid = TRUE
			break
	if(!target_valid)
		return FALSE
	var/weight = total_invoker_weight
	if(weight <= 0)
		weight = invokers ? length(invokers) : 1
	return !!open_clockwork_gateway(invoker, target, weight)

/datum/clockwork_scripture/soul_vessel
	id = CLOCK_SCRIPTURE_SOUL_VESSEL
	name = "Soul Vessel"
	plain_role = "mind trap"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms a soul vessel that can trap a mind for Ratvar."
	consumed = CLOCK_COST_SOUL_VESSEL
	invocation = "Ub'hfr gur fbhy bs gur ureqrq harayv'tugrarq!"
	invocation_mode = CLOCK_INVOKE_WHISPER
	object_path = /obj/item/device/mmi/posibrain/soul_vessel

/datum/clockwork_scripture/eminence_spire
	id = CLOCK_SCRIPTURE_EMINENCE_SPIRE
	name = "Eminence Spire"
	plain_role = "commander election"
	tier = CLOCK_TIER_SCRIPT
	desc = "Raises a spire where servants may elect an Eminence."
	consumed = CLOCK_COST_SPIRE
	invocation_mode = CLOCK_INVOKE_WHISPER
	object_path = /obj/structure/clockwork/eminence_spire

/datum/clockwork_scripture/eminence_spire/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	return clockwork_structure_placement_reason(object_path, invoker)

/datum/clockwork_scripture/construct
	needs_ghost = TRUE
	var/mob_path = null
	var/obj/item/device/mmi/posibrain/soul_vessel/selected_vessel = null
	var/vessel_asked = FALSE
	var/vessel_accepted = FALSE

/datum/clockwork_scripture/construct/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	if(mob_path)
		reason = clockwork_structure_placement_reason(mob_path, invoker)
		if(reason)
			return reason
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction || faction.construct_slots_left() <= 0)
		return "The Clockwork cannot sustain another construct."
	var/obj/item/device/mmi/posibrain/soul_vessel/V = find_held_soul_vessel(invoker)
	if(!vessel_asked || V != selected_vessel)
		selected_vessel = V
		vessel_asked = TRUE
		vessel_accepted = V ? ask_vessel(V) : FALSE
	needs_ghost = !vessel_accepted
	return null

/datum/clockwork_scripture/construct/proc/ask_vessel(obj/item/device/mmi/posibrain/soul_vessel/V)
	if(!V || !V.brainmob)
		return FALSE
	if(V.brainmob.client)
		return alert(V.brainmob, "You are offered the shape of \a [name]. Will you answer?", name, "Yes", "No") == "Yes"
	if(V.brainmob.ckey)
		return FALSE
	return TRUE

/datum/clockwork_scripture/construct/proc/spawn_construct_mob(turf/T)
	if(!mob_path)
		return null
	return new mob_path(T)

/datum/clockwork_scripture/construct/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/turf/T = get_turf(invoker)
	if(!T)
		return FALSE
	if(vessel_accepted)
		var/obj/item/device/mmi/posibrain/soul_vessel/V = find_held_soul_vessel(invoker)
		if(!V || V != selected_vessel)
			return FALSE
		var/mob/M = spawn_construct_mob(T)
		if(!M)
			return FALSE
		if(!V.transfer_mind_to(M))
			qdel(M)
			return FALSE
		after_construct(invoker, M)
		return TRUE
	if(!ghost)
		return FALSE
	var/mob/M = spawn_construct_mob(T)
	if(!M)
		return FALSE
	M.key = ghost.key
	ghost = null
	after_construct(invoker, M)
	return TRUE

/datum/clockwork_scripture/construct/proc/after_construct(mob/living/invoker, mob/M)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.register_construct(M)
	if(invoker && M)
		invoker.visible_message("<span class='warning'>[M] takes shape from the brass!</span>",
			"<span class='brass'>The Clockwork shapes [M] into being.</span>")

/datum/clockwork_scripture/construct/clockwork_beholder
	id = CLOCK_SCRIPTURE_CLOCKWORK_BEHOLDER
	name = "Clockwork Beholder"
	plain_role = "ghost-played flying turret"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms a player-controlled eye sentry that hovers and shoots heretics."
	consumed = CLOCK_COST_BEHOLDER
	channel_time = CLOCK_BEHOLDER_CHANNEL
	invocation = "S'betr yraf chav'fu urnguraf!"
	invocation_mode = CLOCK_INVOKE_SPOKEN
	mob_path = /mob/living/simple_animal/hostile/clockwork/beholder

/datum/clockwork_scripture/construct/scavenging_cogspider
	id = CLOCK_SCRIPTURE_SCAVENGING_COGSPIDER
	name = "Scavenging Cogspider"
	plain_role = "ghost-played builder"
	tier = CLOCK_TIER_SCRIPT
	desc = "Forms a MoMMI-like construct with a built-in replica fabricator."
	consumed = CLOCK_COST_COGSPIDER
	channel_time = CLOCK_COGSPIDER_CHANNEL
	invocation = "S'betr phyg gval nezbere."
	invocation_mode = CLOCK_INVOKE_SPOKEN
	mob_path = /mob/living/silicon/robot/mommi/cogspider/ratvar

/proc/open_clockwork_gateway(atom/movable/origin, atom/movable/target, invokers_count = 1)
	if(!origin || !target)
		return null
	var/turf/T1 = get_turf(origin)
	var/turf/T2 = get_turf(target)
	if(!T1 || !T2)
		return null
	var/count = clamp(invokers_count, 1, length(CLOCK_GATEWAY_TIMES))
	var/duration = CLOCK_GATEWAY_DURATION * count
	var/unsafe = count >= CLOCK_GATEWAY_UNSAFE_INVOKERS
	var/obj/effect/clockwork_gateway/G1 = new(T1)
	var/obj/effect/clockwork_gateway/G2 = new(T2)
	G1.linked_gateway = G2
	G2.linked_gateway = G1
	G1.unsafe = unsafe
	G2.unsafe = unsafe
	G1.timerid = addtimer(new /callback(G1, nameof(G1::expire_gateway())), duration, TIMER_STOPPABLE)
	G2.timerid = addtimer(new /callback(G2, nameof(G2::expire_gateway())), duration, TIMER_STOPPABLE)
	return list(G1, G2)

/obj/effect/clockwork_gateway
	name = "spatial gateway"
	desc = "A gently thrumming tear in reality."
	icon = 'icons/effects/clockwork_effects.dmi'
	icon_state = "spatial_gateway"
	density = TRUE
	var/obj/effect/clockwork_gateway/linked_gateway = null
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
	var/list/mob/living/victims = list()
	if(isliving(A))
		victims += A
	for(var/mob/living/L in A)
		victims += L
	var/unsafe_teleport = FALSE
	if(unsafe)
		for(var/mob/living/L in victims)
			if(!isclockworkservant(L))
				unsafe_teleport = TRUE
				break
	if(unsafe_teleport)
		var/turf/dest = null
		for(var/i = 1 to CLOCK_GATEWAY_RANDOM_TURF_ATTEMPTS)
			var/turf/T = locate(rand(1, world.maxx), rand(1, world.maxy), map.zMainStation)
			if(!T || !istype(T, /turf/simulated/floor) || T.density)
				continue
			var/area/AR = get_area(T)
			if(!AR || AR == get_space_area())
				continue
			var/blocked = FALSE
			for(var/atom/movable/AM in T)
				if(AM.density)
					blocked = TRUE
					break
			if(blocked)
				continue
			dest = T
			break
		if(dest && do_teleport(A, dest, FALSE, TRUE))
			for(var/mob/living/L in victims)
				if(isclockworkservant(L))
					continue
				L.adjustBrainLoss(CLOCK_GATEWAY_TRAUMA)
				var/log_message = "[key_name(L)] was thrown by an unsafe Spatial Gateway to [formatJumpTo(dest)]."
				log_attack(log_message)
				message_admins(log_message)
			return TRUE
	var/turf/destination = get_turf(linked_gateway)
	if(!destination)
		return FALSE
	if(!do_teleport(A, destination, FALSE, TRUE))
		return FALSE
	for(var/mob/living/L in victims)
		if(isclockworkservant(L))
			continue
		L.adjustBrainLoss(CLOCK_GATEWAY_TRAUMA)
	return TRUE
// W7 supplies the cogspider body; the bare type keeps W4 compiling until W7 merges.
/mob/living/silicon/robot/mommi/cogspider/ratvar
