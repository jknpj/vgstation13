/datum/artifact_effect/clockwork
	effecttype = "clockworkify"
	valid_artifact_styles = list(ARTIFACT_STYLE_ANOMALY, ARTIFACT_STYLE_ANCIENT, ARTIFACT_STYLE_PRECURSOR, ARTIFACT_STYLE_RELIQUARY)
	effect = list(ARTIFACT_EFFECT_AURA, ARTIFACT_EFFECT_PULSE)
	effect_hint = EFFECT_HINT_ATOMIC_SYNTHESIS
	var/claimed = FALSE
	var/claiming = FALSE
	var/image/claimed_overlay = null
	var/list/dormant_brass = list()

/datum/artifact_effect/clockwork/New(location, generate_trigger = 0, primary_effect = TRUE)
	..()
	if(istype(holder, /obj/machinery/artifact))
		holder.register_event(/event/attackby, src, nameof(src::on_artifact_attackby()))

/datum/artifact_effect/clockwork/Destroy()
	if(claimed_overlay && holder)
		holder.overlays -= claimed_overlay
	claimed_overlay = null
	if(istype(holder, /obj/machinery/artifact))
		holder.unregister_event(/event/attackby, src, nameof(src::on_artifact_attackby()))
	for(var/atom/A in dormant_brass)
		if(!QDELETED(A))
			A.unregister_event(/event/destroyed, src, nameof(src::on_brass_destroyed()))
	dormant_brass.Cut()
	dormant_brass = null
	claimed = FALSE
	claiming = FALSE
	return ..()

/datum/artifact_effect/clockwork/proc/on_brass_destroyed(datum/thing)
	dormant_brass -= thing

/datum/artifact_effect/clockwork/OnToggleActivate()
	if(claimed && holder && claimed_overlay)
		holder.overlays -= claimed_overlay
		holder.overlays += claimed_overlay

/datum/artifact_effect/clockwork/proc/on_artifact_attackby(mob/living/attacker, obj/item/item)
	if(!istype(item, /obj/item/clockwork_slab))
		return
	on_slab_touch(attacker, item)

/datum/artifact_effect/clockwork/on_slab_touch(mob/user, obj/item/clockwork_slab/S)
	if(claimed || claiming || !activated || !holder)
		return FALSE
	if(!user || !S || IsContained() || !isclockworkservant(user) || !user.is_holding_item(S) || !user.Adjacent(holder) || !get_clockwork_faction())
		return FALSE
	claiming = TRUE
	spawn(0)
		var/channelled = FALSE
		if(!QDELETED(src) && !QDELETED(holder) && !QDELETED(user) && !QDELETED(S))
			channelled = do_after(user, holder, CLOCK_ARTIFACT_CLAIM_TIME)
		if(channelled && !QDELETED(src) && !QDELETED(holder) && !QDELETED(user) && !QDELETED(S) && !claimed && activated && !IsContained() && isclockworkservant(user) && user.is_holding_item(S) && user.Adjacent(holder) && get_clockwork_faction())
			claimed = TRUE
			if(!claimed_overlay)
				claimed_overlay = image('icons/effects/clockwork_effects.dmi', holder, "relic_engine")
			holder.overlays += claimed_overlay
			for(var/atom/A in dormant_brass)
				if(QDELETED(A))
					continue
				A.unregister_event(/event/destroyed, src, nameof(src::on_brass_destroyed()))
				A.clockwork_awaken()
				A.clockwork_cv_multiplier = CLOCK_ARTIFACT_CV_MULT
			dormant_brass.Cut()
			playsound(holder, 'sound/misc/timesuit_activate.ogg', 50)
			user.visible_message("<span class='brass'>Gold light rings [holder].</span>", "<span class='brass'>The artifact answers your slab. The brass it makes will be thin stuff, yet it will serve Ratvar.</span>")
			log_admin("CLOCKWORK: [key_name(user)] claimed a clockwork artifact. [formatJumpTo(holder)]")
			message_admins("CLOCKWORK: [key_name(user)] claimed a clockwork artifact. [formatJumpTo(holder)]")
			add_logs(user, holder, "claimed a clockwork artifact", admin = FALSE, object = S)
		claiming = FALSE
	return TRUE

/datum/artifact_effect/clockwork/DoEffectAura()
	make_clockworky(min(3, effectrange))

/datum/artifact_effect/clockwork/DoEffectPulse()
	make_clockworky(min(20, effectrange))

/datum/artifact_effect/clockwork/proc/make_clockworky(var/range)
	if(!holder)
		return
	playsound(holder, 'sound/misc/timesuit_activate.ogg', 50)
	var/list/turfs = spiral_block(get_turf(holder), range)
	for(var/i = 1 to turfs.len)
		var/turf/T = turfs[i]
		var/tx = T.x
		var/ty = T.y
		var/tz = T.z
		var/old_turf_type = T.type
		var/list/before_objs = null
		if(claimed)
			before_objs = list()
			for(var/obj/O in T)
				before_objs += O
		if(claimed)
			T.clockwork_convert()
		else
			T.clockworkify()
		var/turf/brass_turf = locate(tx, ty, tz)
		if(brass_turf)
			for(var/obj/O in brass_turf)
				if(claimed)
					O.clockwork_convert()
				else
					O.clockworkify()
			for(var/mob/M in brass_turf)
				if(claimed)
					M.clockwork_convert()
				else
					M.clockworkify()
			if(claimed)
				if(brass_turf.type != old_turf_type)
					if(brass_turf.is_clockwork_dormant())
						brass_turf.clockwork_awaken()
					brass_turf.clockwork_cv_multiplier = CLOCK_ARTIFACT_CV_MULT
				for(var/obj/O in brass_turf)
					if(O.is_clockwork_dormant())
						O.clockwork_awaken()
					if(brass_turf.type != old_turf_type || !(O in before_objs))
						O.clockwork_cv_multiplier = CLOCK_ARTIFACT_CV_MULT
			else if(brass_turf.type != old_turf_type)
				var/recording = !isnull(get_clockwork_faction())
				brass_turf.clockwork_cv_multiplier = CLOCK_ARTIFACT_CV_MULT_UNCLAIMED
				if(brass_turf.clockwork_artifact_dormantize() && recording)
					dormant_brass |= brass_turf
					brass_turf.register_event(/event/destroyed, src, nameof(src::on_brass_destroyed()))
				for(var/obj/O in brass_turf)
					if(O.clockwork_artifact_dormantize() && recording)
						dormant_brass |= O
						O.register_event(/event/destroyed, src, nameof(src::on_brass_destroyed()))
					O.clockwork_cv_multiplier = CLOCK_ARTIFACT_CV_MULT_UNCLAIMED
		if(i < turfs.len)
			sleep(1)
