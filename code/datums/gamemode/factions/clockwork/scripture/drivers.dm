/mob/living
	var/datum/clockwork_vanguard/clockwork_vanguard = null
	var/datum/clockwork_geis/clockwork_geis = null
	var/datum/clockwork_geis_arm/clockwork_geis_arm = null
	var/clockwork_geis_cooldown_until = 0
	var/datum/clockwork_hierophant_link/clockwork_hierophant_link = null

/mob/living/carbon/human
	var/clockwork_wraith_damage = 0

/datum/clockwork_vanguard
	var/mob/living/owner
	var/end_time = 0
	var/stun_absorbed = 0
	var/timer_id

/datum/clockwork_vanguard/New(mob/living/owner)
	if(!istype(owner))
		qdel(src)
		return
	src.owner = owner
	owner.clockwork_vanguard = src
	end_time = world.time + CLOCK_VANGUARD_DURATION
	owner.visible_message("<span class='warning'>[owner] begins to faintly glow!</span>", "<span class='brass'>A golden ward settles around you.</span>")
	timer_id = addtimer(new /callback(src, nameof(src::finish())), CLOCK_VANGUARD_DURATION, TIMER_STOPPABLE)

/datum/clockwork_vanguard/Destroy()
	deltimer(timer_id)
	timer_id = null
	. = ..()

/datum/clockwork_vanguard/proc/absorb(amount)
	if(QDELETED(src) || !owner || world.time >= end_time || amount <= 0)
		return FALSE
	stun_absorbed = max(stun_absorbed, amount)
	return TRUE

/datum/clockwork_vanguard/proc/finish()
	if(QDELETED(src))
		return
	var/mob/living/L = owner
	var/absorbed = stun_absorbed
	owner = null
	if(L && !QDELETED(L))
		if(L.clockwork_vanguard == src)
			L.clockwork_vanguard = null
		if(L.stat != DEAD && absorbed > 0)
			var/recoil = round(absorbed * CLOCK_VANGUARD_RECOIL_PCT / 100)
			if(recoil > 0)
				L.visible_message("<span class='boldwarning'>The weight of the Vanguard's protection crashes down upon [L]!</span>", "<span class='boldwarning'>The weight of the Vanguard's protection crashes down upon you!</span>")
				L.Knockdown(recoil)
	qdel(src)

/mob/living/Stun(amount)
	if(amount > 0 && (status_flags & CANSTUN) && clockwork_vanguard && clockwork_vanguard.absorb(amount))
		return
	return ..()

/mob/living/SetStunned(amount)
	if(amount > 0 && (status_flags & CANSTUN) && clockwork_vanguard && clockwork_vanguard.absorb(amount))
		return
	return ..()

/mob/living/AdjustStunned(amount)
	if(amount > 0 && (status_flags & CANSTUN) && clockwork_vanguard && clockwork_vanguard.absorb(amount))
		return
	return ..()

/mob/living/Knockdown(amount)
	if(amount > 0 && (status_flags & CANKNOCKDOWN) && clockwork_vanguard && clockwork_vanguard.absorb(amount))
		return
	return ..()

/mob/living/SetKnockdown(amount)
	if(amount > 0 && (status_flags & CANKNOCKDOWN) && clockwork_vanguard && clockwork_vanguard.absorb(amount))
		return
	return ..()

/mob/living/AdjustKnockdown(amount)
	if(amount > 0 && (status_flags & CANKNOCKDOWN) && clockwork_vanguard && clockwork_vanguard.absorb(amount))
		return
	return ..()

/mob/living/Paralyse(amount)
	if(amount > 0 && (status_flags & CANPARALYSE) && clockwork_vanguard && clockwork_vanguard.absorb(amount))
		return
	return ..()

/mob/living/SetParalysis(amount)
	if(amount > 0 && (status_flags & CANPARALYSE) && clockwork_vanguard && clockwork_vanguard.absorb(amount))
		return
	return ..()

/mob/living/AdjustParalysis(amount)
	if(amount > 0 && (status_flags & CANPARALYSE) && clockwork_vanguard && clockwork_vanguard.absorb(amount))
		return
	return ..()

/datum/clockwork_geis
	var/mob/living/target
	var/end_time = 0
	var/mute_end_time = 0
	var/damage_taken = 0
	var/applied_stun = 0
	var/applied_silent = 0
	var/timer_id

/datum/clockwork_geis/New(mob/living/target)
	if(!istype(target) || target.clockwork_geis)
		qdel(src)
		return
	src.target = target
	target.clockwork_geis = src
	end_time = world.time + CLOCK_GEIS_BIND_TIME
	mute_end_time = world.time + CLOCK_GEIS_MUTE_TIME
	target.clockwork_geis_cooldown_until = world.time + CLOCK_GEIS_COOLDOWN
	applied_stun = round(CLOCK_GEIS_BIND_TIME / CLOCK_LIFE_TICK)
	applied_silent = round(CLOCK_GEIS_MUTE_TIME / CLOCK_LIFE_TICK)
	target.Stun(applied_stun)
	target.Silent(applied_silent)
	target.register_event(/event/damaged, src, nameof(src::on_damaged()))
	target.visible_message("<span class='sevtug'>A ring of brass light snaps around [target]!</span>", "<span class='userdanger'>You are bound by a ring of brass light!</span>")
	timer_id = addtimer(new /callback(src, nameof(src::expire())), CLOCK_GEIS_BIND_TIME, TIMER_STOPPABLE)

/datum/clockwork_geis/proc/on_damaged(kind, amount)
	if(QDELETED(src) || amount <= 0)
		return FALSE
	damage_taken += amount
	if(damage_taken >= CLOCK_GEIS_BREAK_DAMAGE)
		finish(TRUE)
	return FALSE

/datum/clockwork_geis/proc/expire()
	if(QDELETED(src))
		return
	finish(FALSE)

/datum/clockwork_geis/proc/finish(broken)
	if(QDELETED(src))
		return
	var/mob/living/L = target
	target = null
	if(L)
		if(!QDELETED(L))
			L.unregister_event(/event/damaged, src, nameof(src::on_damaged()))
			if(L.clockwork_geis == src)
				L.clockwork_geis = null
			if(broken)
				var/remaining_stun = max(0, round((end_time - world.time) / CLOCK_LIFE_TICK))
				if(remaining_stun && !QDELETED(L))
					L.AdjustStunned(-remaining_stun)
				var/remaining_mute = max(0, round((mute_end_time - world.time) / CLOCK_LIFE_TICK))
				if(remaining_mute && !QDELETED(L))
					L.silent = max((L.silent || 0) - remaining_mute, 0)
				L.visible_message("<span class='warning'>The ring of brass light around [L] shatters!</span>", "<span class='notice'>The ring of brass light around you shatters!</span>")
	qdel(src)

/datum/clockwork_geis/Destroy()
	deltimer(timer_id)
	timer_id = null
	if(target)
		if(!QDELETED(target))
			target.unregister_event(/event/damaged, src, nameof(src::on_damaged()))
			if(target.clockwork_geis == src)
				target.clockwork_geis = null
		target = null
	. = ..()

/datum/clockwork_geis_arm
	var/mob/living/holder
	var/obj/item/clockwork_slab/slab
	var/mob/living/bound_target
	var/end_time = 0
	var/timer_id
	var/shackling = FALSE

/datum/clockwork_geis_arm/New(mob/living/holder, obj/item/clockwork_slab/slab)
	if(!istype(holder) || !slab || holder.clockwork_geis_arm)
		qdel(src)
		return
	src.holder = holder
	src.slab = slab
	holder.clockwork_geis_arm = src
	end_time = world.time + CLOCK_GEIS_CHARGE_TIME
	holder.register_event(/event/clickon, src, nameof(src::on_clickon()))
	timer_id = addtimer(new /callback(src, nameof(src::expire())), CLOCK_GEIS_CHARGE_TIME, TIMER_STOPPABLE)

/datum/clockwork_geis_arm/proc/expire()
	if(!QDELETED(src))
		qdel(src)

/datum/clockwork_geis_arm/Destroy()
	deltimer(timer_id)
	timer_id = null
	if(holder)
		if(!QDELETED(holder))
			holder.unregister_event(/event/clickon, src, nameof(src::on_clickon()))
			if(holder.clockwork_geis_arm == src)
				holder.clockwork_geis_arm = null
		holder = null
	slab = null
	bound_target = null
	. = ..()

/datum/clockwork_geis_arm/proc/on_clickon(mob/user, list/modifiers, atom/target)
	if(QDELETED(src) || !holder)
		return FALSE
	if(modifiers["shift"] || modifiers["ctrl"] || modifiers["alt"] || modifiers["middle"] || modifiers["right"] || modifiers["xbutton1"] || modifiers["xbutton2"])
		return FALSE
	if(holder.incapacitated() || holder.restrained())
		return FALSE
	if(world.time >= end_time || !holder.is_holding_item(slab) || holder.stat == DEAD)
		qdel(src)
		return FALSE
	if(shackling || !isliving(target) || target == holder || !holder.Adjacent(target))
		return FALSE
	var/mob/living/L = target
	if(isclockworkservant(L) || L.stat == DEAD)
		return FALSE
	if(bound_target && QDELETED(bound_target))
		bound_target = null
	if(bound_target && bound_target != L)
		to_chat(holder, "<span class='warning'>Your slab is already linked to [bound_target].</span>")
		return FALSE
	if(L.find_held_item_by_type(/obj/item/weapon/nullrod))
		to_chat(holder, "<span class='warning'>The null rod wards [L] against the Geis.</span>")
		return FALSE
	if(L.clockwork_geis && world.time < L.clockwork_geis.end_time)
		if(!iscarbon(L))
			to_chat(holder, "<span class='warning'>[L] cannot be shackled.</span>")
			return FALSE
		var/mob/living/carbon/C = L
		if(C.handcuffed || C.mutual_handcuffs)
			to_chat(holder, "<span class='warning'>[C] is already restrained.</span>")
			return FALSE
		if(ishuman(C) && !C.has_organ_for_slot(slot_handcuffed))
			to_chat(holder, "<span class='warning'>[C] has no wrists to bind.</span>")
			return FALSE
		shackling = TRUE
		modifiers["xbutton1"] = TRUE
		shackle_target(C)
		return TRUE
	if(world.time < L.clockwork_geis_cooldown_until)
		to_chat(holder, "<span class='warning'>[L] is still warded against the Geis.</span>")
		return FALSE
	if(L.clockwork_geis)
		qdel(L.clockwork_geis)
	new /datum/clockwork_geis(L)
	bound_target = L
	holder.visible_message("<span class='sevtug'>[holder] binds [L] in a ring of brass light!</span>", "<span class='sevtug'>You bind [L] in a ring of brass light!</span>")
	add_logs(holder, L, "bound with Geis")
	modifiers["xbutton1"] = TRUE
	return TRUE

/datum/clockwork_geis_arm/proc/shackle_target(mob/living/carbon/C)
	set waitfor = FALSE
	var/mob/living/Lholder = holder
	if(QDELETED(Lholder) || QDELETED(C))
		return
	playsound(Lholder, 'sound/weapons/handcuffs.ogg', 30, TRUE, -2)
	Lholder.attack_log += text("\[[time_stamp()]\] Attempted to restrain [C.name] ([C.ckey]) with brass manacles.")
	C.attack_log += text("\[[time_stamp()]\] Has been restrained (attempt) by [Lholder.name] ([Lholder.ckey]) with brass manacles.")
	C.assaulted_by(Lholder)
	log_attack("[Lholder.name] ([Lholder.ckey]) Attempted to restrain [C.name] ([C.ckey]) with brass manacles.")
	Lholder.visible_message("<span class='warning'>[Lholder] begins shaping brass manacles around [C]'s wrists!</span>", "<span class='notice'>You begin shaping brass manacles around [C]'s wrists...</span>")
	if(!do_mob(Lholder, C, CLOCK_MANACLES_TIME))
		to_chat(Lholder, "<span class='warning'>You fail to shackle [C].</span>")
		if(!QDELETED(src))
			shackling = FALSE
		return
	if(QDELETED(src))
		to_chat(Lholder, "<span class='warning'>The Geis fades before the manacles close!</span>")
		return
	if(QDELETED(Lholder) || QDELETED(C) || !Lholder.Adjacent(C) || C.handcuffed || C.mutual_handcuffs || C.stat == DEAD || isclockworkservant(C) || !Lholder.is_holding_item(slab))
		to_chat(Lholder, "<span class='warning'>You fail to shackle [C].</span>")
		shackling = FALSE
		return
	if(!C.clockwork_geis || world.time >= C.clockwork_geis.end_time)
		to_chat(Lholder, "<span class='warning'>The Geis has already faded from [C].</span>")
		shackling = FALSE
		return
	if(C.find_held_item_by_type(/obj/item/weapon/nullrod))
		to_chat(Lholder, "<span class='warning'>The null rod wards [C] against the Geis.</span>")
		shackling = FALSE
		return
	var/obj/item/weapon/handcuffs/clockwork/M = new(C)
	if(!C.equip_to_slot_or_del(M, slot_handcuffed))
		to_chat(Lholder, "<span class='warning'>You fail to shackle [C].</span>")
		shackling = FALSE
		return
	M.on_restraint_apply(C)
	add_logs(Lholder, C, "shackled with brass manacles")
	to_chat(Lholder, "<span class='notice'>You snap the brass manacles shut around [C].</span>")
	qdel(src)

/datum/clockwork_hierophant_link
	var/mob/living/holder
	var/obj/item/clockwork_slab/slab
	var/end_time = 0
	var/timer_id

/datum/clockwork_hierophant_link/New(mob/living/holder, obj/item/clockwork_slab/slab)
	if(!istype(holder) || !slab || holder.clockwork_hierophant_link)
		qdel(src)
		return
	src.holder = holder
	src.slab = slab
	holder.clockwork_hierophant_link = src
	end_time = world.time + CLOCK_HIEROPHANT_OPEN_TIME
	holder.register_event(/event/hear, src, nameof(src::on_hear()))
	timer_id = addtimer(new /callback(src, nameof(src::expire())), CLOCK_HIEROPHANT_OPEN_TIME, TIMER_STOPPABLE)
	to_chat(holder, "<span class='brass'>The Hierophant Network opens around your slab.</span>")

/datum/clockwork_hierophant_link/proc/expire()
	if(!QDELETED(src))
		qdel(src)

/datum/clockwork_hierophant_link/Destroy()
	deltimer(timer_id)
	timer_id = null
	if(holder)
		if(!QDELETED(holder))
			holder.unregister_event(/event/hear, src, nameof(src::on_hear()))
			if(holder.clockwork_hierophant_link == src)
				holder.clockwork_hierophant_link = null
		holder = null
	slab = null
	. = ..()

/datum/clockwork_hierophant_link/proc/on_hear(datum/speech/speech)
	if(QDELETED(src) || !holder || !speech)
		return
	if(world.time >= end_time || !holder.is_holding_item(slab))
		qdel(src)
		return
	if(speech.speaker != holder && !(speech.mode == SPEECH_MODE_WHISPER && !speech.frequency))
		return
	if(!ismob(speech.speaker) || !speech.message)
		return
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.hierophant_send(speech.speaker, speech.message)

/obj/item/clothing/glasses/wraith_spectacles
	name = "antique spectacles"
	desc = "Unnerving glasses with opaque yellow lenses."
	icon = 'icons/obj/clothing/glasses.dmi'
	icon_state = "wraith_specs"
	item_state = "glasses"
	slot_flags = SLOT_EYES
	body_parts_covered = EYES
	w_class = W_CLASS_SMALL
	var/next_tick = 0

/obj/item/clothing/glasses/wraith_spectacles/Destroy()
	processing_objects -= src
	. = ..()

/obj/item/clothing/glasses/wraith_spectacles/equipped(mob/M, slot)
	if(slot != slot_glasses || !istype(M, /mob/living/carbon/human))
		return ..()
	var/mob/living/carbon/human/H = M
	if(iscultist(H))
		var/datum/organ/internal/eyes/E = H.internal_organs_by_name["eyes"]
		if(E)
			E.damage = max(E.damage, E.min_broken_damage)
		H.eye_blind = max(H.eye_blind || 0, 11)
		H.emote("scream")
		to_chat(H, "<span class='userdanger'>Your eyes explode with horrific pain!</span>")
		vision_flags = BLIND
	else if(isclockworkservant(H))
		vision_flags = SEE_MOBS | SEE_TURFS | SEE_OBJS
		darkness_view = 3
		see_in_dark = 8
		see_invisible = SEE_INVISIBLE_LEVEL_TWO
		to_chat(H, "<span class='heavy_brass'>As you put on the spectacles, all is revealed to you. Your eyes begin to itch - you cannot do this for long.</span>")
		next_tick = world.time + CLOCK_WRAITH_TICK
		if(!(src in processing_objects))
			processing_objects += src
	else
		vision_flags = BLIND
		to_chat(H, "<span class='heavy_brass'>You put on the spectacles, but you can't see through the glass.</span>")
	return ..()

/obj/item/clothing/glasses/wraith_spectacles/unequipped(mob/living/carbon/human/M, from_slot)
	if(from_slot == slot_glasses)
		vision_flags = initial(vision_flags)
		darkness_view = initial(darkness_view)
		see_in_dark = initial(see_in_dark)
		see_invisible = initial(see_invisible)
		processing_objects -= src
	return ..()

/obj/item/clothing/glasses/wraith_spectacles/process()
	if(world.time < next_tick)
		return
	next_tick = world.time + CLOCK_WRAITH_TICK
	if(!istype(loc, /mob/living/carbon/human))
		processing_objects -= src
		return
	var/mob/living/carbon/human/H = loc
	if(H.glasses != src || !isclockworkservant(H))
		processing_objects -= src
		return
	H.clockwork_wraith_damage += CLOCK_WRAITH_EYE_DAMAGE
	if(H.clockwork_wraith_damage >= CLOCK_WRAITH_BLUR_AT)
		H.eye_blurry = max(H.eye_blurry || 0, 10)
	if(H.clockwork_wraith_damage >= CLOCK_WRAITH_NEARSIGHT_AT)
		H.disabilities |= NEARSIGHTED
	if(H.clockwork_wraith_damage >= CLOCK_WRAITH_BLIND_AT && !(H.sdisabilities & BLIND))
		to_chat(H, "<span class='nzcrentr_large'>A piercing white light floods your vision. Suddenly, all goes dark!</span>")
		H.sdisabilities |= BLIND
		H.blinded = 1

/datum/clockwork_scripture/belligerent
	id = CLOCK_SCRIPTURE_BELLIGERENT
	name = "Belligerent"
	plain_role = "force walk"
	desc = "Channels a loud chant that forces non-servants who hear it to walk and burns blood cultists."
	tier = CLOCK_TIER_DRIVER
	consumed = CLOCK_COST_BELLIGERENT
	channel_time = CLOCK_BELLIGERENT_MAX_CHANNEL
	invocation = "Chant with me, and kneel!"
	invocation_mode = CLOCK_INVOKE_CHANT
	var/list/mob/living/forced_walk = list()
	var/restore_timer

/datum/clockwork_scripture/belligerent/Destroy()
	restore_forced_walk()
	return ..()

/datum/clockwork_scripture/belligerent/on_channel_tick(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invoker || invoker.stat == DEAD)
		return FALSE
	for(var/mob/living/M in hearers(CLOCK_BELLIGERENT_RANGE, invoker))
		if(M.stat == DEAD || isclockworkservant(M))
			continue
		if(iscultist(M))
			M.adjustFireLoss(CLOCK_BELLIGERENT_CULTIST_DAMAGE)
			add_logs(invoker, M, "burned with Belligerent")
		if(M.m_intent != M_INTENT_WALK)
			M.m_intent = M_INTENT_WALK
			if(iscarbon(M))
				var/mob/living/carbon/C = M
				if(C.hud_used && C.hud_used.move_intent)
					C.hud_used.move_intent.icon_state = "walking"
			if(!(M in forced_walk))
				forced_walk += M
	if(restore_timer)
		deltimer(restore_timer)
	restore_timer = addtimer(new /callback(src, nameof(src::restore_forced_walk())), CLOCK_BELLIGERENT_WALK_LINGER, TIMER_STOPPABLE)
	return TRUE

/datum/clockwork_scripture/belligerent/proc/restore_forced_walk()
	if(restore_timer)
		deltimer(restore_timer)
		restore_timer = null
	for(var/mob/living/M in forced_walk)
		if(QDELETED(M) || M.m_intent != M_INTENT_WALK)
			continue
		M.m_intent = M_INTENT_RUN
		if(iscarbon(M))
			var/mob/living/carbon/C = M
			if(C.hud_used && C.hud_used.move_intent)
				C.hud_used.move_intent.icon_state = "running"
	forced_walk.Cut()

/datum/clockwork_scripture/belligerent/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	restore_forced_walk()
	if(invoker && !QDELETED(invoker))
		var/recoil = round(CLOCK_BELLIGERENT_RECOIL / CLOCK_LIFE_TICK)
		if(recoil > 0)
			invoker.Knockdown(recoil)
	return TRUE

/datum/clockwork_scripture/sigil_of_transgression
	id = CLOCK_SCRIPTURE_SIGIL_OF_TRANSGRESSION
	name = "Sigil of Transgression"
	plain_role = "stun ward"
	desc = "Wards a tile with a sigil that will briefly stun the next non-servant to cross it."
	tier = CLOCK_TIER_DRIVER
	consumed = CLOCK_COST_TRANSGRESSION
	held = CLOCK_HOLD_TRANSGRESSION
	channel_time = CLOCK_TRANSGRESSION_CHANNEL
	invocation = "Divinity, smite those who trespass here!"
	invocation_mode = CLOCK_INVOKE_WHISPER

/datum/clockwork_scripture/sigil_of_transgression/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/turf/T = get_turf(invoker)
	if(!T)
		return FALSE
	var/obj/effect/clockwork_sigil/transgression/sigil = new(T)
	sigil.creator = invoker
	return TRUE

/datum/clockwork_scripture/vanguard
	id = CLOCK_SCRIPTURE_VANGUARD
	name = "Vanguard"
	plain_role = "stun immunity"
	desc = "Blesses you with a short ward that absorbs stuns and then crashes down upon you."
	tier = CLOCK_TIER_DRIVER
	consumed = CLOCK_COST_VANGUARD
	channel_time = CLOCK_VANGUARD_CHANNEL
	invocation = "Shield me from darkness!"
	invocation_mode = CLOCK_INVOKE_SPOKEN

/datum/clockwork_scripture/vanguard/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	. = ..()
	if(.)
		return
	if(invoker.clockwork_vanguard && world.time < invoker.clockwork_vanguard.end_time)
		return "You are already shielded by a Vanguard!"

/datum/clockwork_scripture/vanguard/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(invoker.clockwork_vanguard && world.time < invoker.clockwork_vanguard.end_time)
		return FALSE
	new /datum/clockwork_vanguard(invoker)
	return TRUE

/datum/clockwork_scripture/sentinels_compromise
	id = CLOCK_SCRIPTURE_SENTINELS_COMPROMISE
	name = "Sentinel's Compromise"
	plain_role = "trade wounds for poison"
	desc = "Mends a servant's bruises and burns, turning part of the harm into toxin and pain."
	tier = CLOCK_TIER_DRIVER
	held = CLOCK_HOLD_COMPROMISE
	consumed = CLOCK_COST_COMPROMISE
	channel_time = CLOCK_COMPROMISE_CHANNEL
	invocation = "Mend the wounds of my inferior flesh."
	invocation_mode = CLOCK_INVOKE_SPOKEN

/datum/clockwork_scripture/sentinels_compromise/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/list/candidates = list()
	if(isclockworkservant(invoker))
		candidates += invoker
	for(var/mob/living/M in view(CLOCK_COMPROMISE_RANGE, get_turf(invoker)))
		if(M != invoker && M.stat != DEAD && isclockworkservant(M))
			candidates += M
	if(!candidates.len)
		to_chat(invoker, "<span class='warning'>No servant is in view.</span>")
		return FALSE
	var/mob/living/L = null
	if(invoker.client)
		if(candidates.len == 1)
			L = candidates[1]
		else
			var/chosen = input(invoker, "Choose a servant to mend.", "Sentinel's Compromise") as null|anything in candidates
			if(ismob(chosen))
				L = chosen
	else
		for(var/mob/living/candidate in candidates)
			if(candidate.getBruteLoss() + candidate.getFireLoss() > 0)
				L = candidate
				break
		if(!L)
			L = candidates[1]
	if(!istype(L) || L.stat == DEAD || !isclockworkservant(L))
		return FALSE
	if(!invoker.is_holding_item(S))
		to_chat(invoker, "<span class='warning'>You must hold your slab to recite.</span>")
		return FALSE
	var/turf/invoker_turf = get_turf(invoker)
	if(!invoker_turf || !(L in view(CLOCK_COMPROMISE_RANGE, invoker_turf)))
		return FALSE
	var/brute = L.getBruteLoss()
	var/burn = L.getFireLoss()
	var/total = brute + burn
	if(total <= 0)
		to_chat(invoker, "<span class='warning'>[L] has no wounds to mend.</span>")
		return FALSE
	L.adjustBruteLoss(-brute)
	L.adjustFireLoss(-burn)
	L.adjustToxLoss(total * CLOCK_COMPROMISE_TOX_PCT / 100)
	L.adjustHalLoss(total * CLOCK_COMPROMISE_PAIN_PCT / 100)
	L.updatehealth()
	L.visible_message("<span class='warning'>A blue light washes over [L], mending their bruises and burns!</span>", "<span class='heavy_brass'>You feel the wounds knit shut, but a deep nausea overcomes you.</span>")
	add_logs(invoker, L, "healed with Sentinel's Compromise")
	return TRUE

/datum/clockwork_scripture/replicant
	id = CLOCK_SCRIPTURE_REPLICANT
	name = "Replicant"
	plain_role = "new slab"
	desc = "Forms a new clockwork slab at your feet."
	tier = CLOCK_TIER_DRIVER
	consumed = CLOCK_COST_REPLICANT
	invocation = "Metal, become greater!"
	invocation_mode = CLOCK_INVOKE_WHISPER
	object_path = /obj/item/clockwork_slab

/datum/clockwork_scripture/tinkerers_cache
	id = CLOCK_SCRIPTURE_TINKERERS_CACHE
	name = "Tinkerer's Cache"
	plain_role = "storage and production"
	desc = "Builds a cache that stores components and produces them over time."
	tier = CLOCK_TIER_DRIVER
	held = CLOCK_HOLD_CACHE
	consumed = CLOCK_COST_CACHE
	channel_time = CLOCK_CACHE_CHANNEL
	invocation = "Constructing a cache!"
	invocation_mode = CLOCK_INVOKE_SPOKEN
	object_path = /obj/structure/clockwork/cache

/datum/clockwork_scripture/tinkerers_cache/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	. = ..()
	if(.)
		return
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction && faction.count_structures(/obj/structure/clockwork/cache) >= CLOCK_MAX_CACHES)
		return "The cult cannot maintain another cache."

/datum/clockwork_scripture/hierophant
	id = CLOCK_SCRIPTURE_HIEROPHANT
	name = "Hierophant"
	plain_role = "open voice link"
	desc = "Opens a short-lived voice link from your slab to every servant."
	tier = CLOCK_TIER_DRIVER
	consumed = CLOCK_COST_HIEROPHANT
	invocation = "Hear my voice!"
	invocation_mode = CLOCK_INVOKE_WHISPER

/datum/clockwork_scripture/hierophant/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	. = ..()
	if(.)
		return
	if(invoker.clockwork_hierophant_link)
		return "The Hierophant Network is already open on your slab."

/datum/clockwork_scripture/hierophant/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	new /datum/clockwork_hierophant_link(invoker, S)
	return TRUE

/datum/clockwork_scripture/wraiths_spectacles
	id = CLOCK_SCRIPTURE_WRAITHS_SPECTACLES
	name = "Wraith's Spectacles"
	plain_role = "x-ray, hurts eyes"
	desc = "Forms a pair of spectacles that grant true sight but slowly ruin the wearer's eyes."
	tier = CLOCK_TIER_DRIVER
	held = CLOCK_HOLD_SPECTACLES
	consumed = CLOCK_COST_SPECTACLES
	invocation = "Show the truth of this world to me!"
	invocation_mode = CLOCK_INVOKE_WHISPER
	object_path = /obj/item/clothing/glasses/wraith_spectacles

/datum/clockwork_scripture/geis
	id = CLOCK_SCRIPTURE_GEIS
	name = "Geis"
	plain_role = "bind and mute"
	desc = "Charges your slab with a binding touch for a time. Touch an adjacent non-servant to bind them, or touch a bound one again to snap on brass manacles."
	tier = CLOCK_TIER_DRIVER
	consumed = CLOCK_COST_GEIS
	channel_time = CLOCK_GEIS_CHANNEL
	invocation = "Divinity, grant me strength to bind the heathen!"
	invocation_mode = CLOCK_INVOKE_CHANT

/datum/clockwork_scripture/geis/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	. = ..()
	if(.)
		return
	if(invoker.clockwork_geis_arm)
		return "Your slab is already charged with a Geis."

/datum/clockwork_scripture/geis/on_channel_tick(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invoker || invoker.stat == DEAD || invoker.clockwork_geis_arm)
		return FALSE
	return ..()

/datum/clockwork_scripture/geis/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(QDELETED(invoker) || invoker.clockwork_geis_arm)
		return FALSE
	new /datum/clockwork_geis_arm(invoker, S)
	return TRUE

/datum/clockwork_scripture/sigil_of_submission
	id = CLOCK_SCRIPTURE_SIGIL_OF_SUBMISSION
	name = "Sigil of Submission"
	plain_role = "conversion"
	desc = "Places a luminous sigil that offers servitude to non-servants held upon it."
	tier = CLOCK_TIER_DRIVER
	held = CLOCK_HOLD_SUBMISSION
	consumed = CLOCK_COST_SUBMISSION
	channel_time = CLOCK_SUBMISSION_CHANNEL
	invocation = "Divinity, enlighten those who trespass here!"
	invocation_mode = CLOCK_INVOKE_WHISPER
	living_invokers_only = TRUE

/datum/clockwork_scripture/sigil_of_submission/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/turf/T = get_turf(invoker)
	if(!T)
		return FALSE
	for(var/mob/living/silicon/ai/AI in range(1, invoker))
		if(AI.stat == DEAD || isclockworkservant(AI))
			continue
		var/turf/ai_turf = get_turf(AI)
		if(ai_turf)
			new /obj/effect/clockwork_sigil/submission(ai_turf)
			to_chat(invoker, "<span class='brass'>The luminous sigil forms beneath [AI].</span>")
			return TRUE
	new /obj/effect/clockwork_sigil/submission(T)
	return TRUE

/datum/clockwork_scripture/integration_cog
	id = CLOCK_SCRIPTURE_INTEGRATION_COG
	name = "Integration Cog"
	plain_role = "cog in an APC"
	desc = "Forms an integration cog that can be seated in an APC to siphon power into components."
	tier = CLOCK_TIER_DRIVER
	consumed = CLOCK_COST_INTEGRATION_COG
	invocation = "Take that which sustains them!"
	invocation_mode = CLOCK_INVOKE_WHISPER

/datum/clockwork_scripture/integration_cog/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/turf/T = get_turf(invoker)
	if(!T)
		return FALSE
	var/obj/item/clockwork_integration_cog/C = new(T)
	var/datum/role/clockwork/servant/R = invoker.mind ? invoker.mind.GetRole(CLOCKWORK_SERVANT) : null
	if(istype(R) && R.focus)
		C.focus = R.focus
	to_chat(invoker, "<span class='brass'>You form an integration cog, which can be seated in an APC to passively siphon power.</span>")
	return TRUE

/datum/clockwork_scripture/abscond
	id = CLOCK_SCRIPTURE_ABSCOND
	name = "Abscond"
	plain_role = "return to Reebe"
	desc = "Yanks you through space, returning you to Reebe while the rift is open."
	tier = CLOCK_TIER_DRIVER
	consumed = CLOCK_COST_ABSCOND
	invocation = "As we bid farewell, and return to the stars, we shall find our way home."
	invocation_mode = CLOCK_INVOKE_WHISPER

/datum/clockwork_scripture/abscond/proc/get_landing_turf()
	for(var/datum/map_element/dungeon/reebe/R in existing_dungeons)
		if(R.location)
			return R.location
	return null

/datum/clockwork_scripture/abscond/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	. = ..()
	if(.)
		return
	var/turf/T = get_landing_turf()
	if(!T)
		return "Reebe is not open."
	var/turf/invoker_turf = get_turf(invoker)
	if(invoker_turf && invoker_turf.z == T.z)
		return "You are already in Reebe."

/datum/clockwork_scripture/abscond/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	var/turf/T = get_landing_turf()
	if(!T)
		return FALSE
	var/turf/invoker_turf = get_turf(invoker)
	if(!invoker_turf || invoker_turf.z == T.z)
		return FALSE
	invoker.visible_message("<span class='warning'>[invoker] flickers and phases out of existence!</span>", "<span class='bold sevtug_small'>You feel a dizzying sense of vertigo as you are yanked back to Reebe!</span>")
	invoker.forceMove(T)
	T.visible_message("<span class='warning'>[invoker] flickers and phases into existence!</span>")
	return TRUE
