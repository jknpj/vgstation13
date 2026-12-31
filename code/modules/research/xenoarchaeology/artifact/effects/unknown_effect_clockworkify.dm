/datum/artifact_effect/clockwork
	effecttype = "clockworkify"
	valid_artifact_styles = list(ARTIFACT_STYLE_ANOMALY, ARTIFACT_STYLE_ANCIENT, ARTIFACT_STYLE_PRECURSOR, ARTIFACT_STYLE_RELIQUARY)
	effect = list(ARTIFACT_EFFECT_AURA, ARTIFACT_EFFECT_PULSE)
	effect_hint = EFFECT_HINT_ATOMIC_SYNTHESIS
	var/claimed = FALSE
	var/image/claimed_overlay = null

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
	claimed = FALSE
	return ..()

/datum/artifact_effect/clockwork/OnToggleActivate()
	if(claimed && holder && claimed_overlay)
		holder.overlays -= claimed_overlay
		holder.overlays += claimed_overlay

/datum/artifact_effect/clockwork/proc/on_artifact_attackby(mob/living/attacker, obj/item/item)
	if(!istype(item, /obj/item/clockwork_slab))
		return
	on_slab_touch(attacker, item)

/datum/artifact_effect/clockwork/on_slab_touch(mob/user, obj/item/clockwork_slab/S)
	if(claimed || !activated || !holder || !user || !S)
		return FALSE
	if(IsContained() || !isclockworkservant(user) || !user.is_holding_item(S) || !get_clockwork_faction())
		return FALSE
	if(!do_after(user, S, CLOCK_ARTIFACT_CLAIM_TIME))
		return FALSE
	if(QDELETED(src) || QDELETED(holder) || QDELETED(user))
		return FALSE
	return claim_artifact(user, S)

/datum/artifact_effect/clockwork/proc/claim_artifact(mob/user, obj/item/clockwork_slab/S)
	if(claimed || !activated || !holder || !user || !S)
		return FALSE
	if(IsContained() || !isclockworkservant(user) || !user.is_holding_item(S) || !get_clockwork_faction())
		return FALSE
	claimed = TRUE
	if(!claimed_overlay)
		claimed_overlay = image('icons/effects/clockwork_effects.dmi', holder, "relic_engine")
	holder.overlays += claimed_overlay
	playsound(holder, 'sound/misc/timesuit_activate.ogg', 50)
	user.visible_message("<span class='brass'>Gold light rings [holder].</span>", "<span class='brass'>The artifact answers your slab. The brass it makes will be thin stuff, yet it will serve Ratvar.</span>")
	log_admin("CLOCKWORK: [key_name(user)] claimed a clockwork artifact. [formatJumpTo(holder)]")
	message_admins("CLOCKWORK: [key_name(user)] claimed a clockwork artifact. [formatJumpTo(holder)]")
	add_logs(user, holder, "claimed a clockwork artifact", admin = FALSE, object = S)
	return TRUE

/datum/artifact_effect/clockwork/DoEffectAura()
	make_clockworky(min(3, effectrange))

/datum/artifact_effect/clockwork/DoEffectPulse()
	make_clockworky(min(20, effectrange))

/datum/artifact_effect/clockwork/proc/make_clockworky(var/range)
	if(holder)
		playsound(holder, 'sound/misc/timesuit_activate.ogg', 50)
		for(var/turf/T in spiral_block(get_turf(holder), range))
			clockworkify_turf(T)
			sleep(1)

/datum/artifact_effect/clockwork/proc/clockworkify_turf(var/turf/T)
	if(!T)
		return
	var/tx = T.x
	var/ty = T.y
	var/tz = T.z
	var/old_turf_type = T.type
	var/list/before_objs = list()
	for(var/obj/O in T)
		before_objs += O
	T.clockworkify()
	var/turf/brass_turf = locate(tx, ty, tz)
	if(!brass_turf)
		return
	for(var/obj/O in brass_turf)
		O.clockworkify()
	for(var/mob/M in brass_turf)
		M.clockworkify()
	if(!claimed)
		return
	if(brass_turf.type != old_turf_type && brass_turf.is_clockwork_brass())
		brass_turf.clockwork_cv_multiplier = CLOCK_ARTIFACT_CV_MULT
	for(var/obj/O in brass_turf)
		if(O.is_clockwork_brass() && !(O in before_objs))
			O.clockwork_cv_multiplier = CLOCK_ARTIFACT_CV_MULT
