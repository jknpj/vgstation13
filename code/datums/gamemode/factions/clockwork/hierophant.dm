var/global/clockwork_last_relayed_speech = null

/obj/item/clockwork_slab/proc/hierophant_active()
	return (hierophant_until > world.time || clockwork_nzcrentr_manifested()) ? TRUE : FALSE

/obj/item/clockwork_slab/proc/open_hierophant(mob/living/user, duration = CLOCK_HIEROPHANT_OPEN_TIME)
	if(duration <= 0)
		return FALSE
	if(!hierophant_active())
		hierophant_started = world.time
	hierophant_until = max(hierophant_until, world.time + duration)
	update_icon()
	if(user)
		to_chat(user, "<span class='brass'>The clock face on \the [src] glows. The Hierophant link is open.</span>")
	return TRUE

/obj/item/clockwork_slab/Hear(var/datum/speech/speech, var/rendered_speech = "")
	if(!speech || !hierophant_active() || !speech.message)
		return
	var/mob/living/holder = loc
	if(!istype(holder) || holder.stat != CONSCIOUS || !holder.is_holding_item(src) || !isclockworkservant(holder))
		return
	if(speech.frequency || !ismob(speech.speaker))
		return
	var/mob/speaker = speech.speaker
	if(speaker.mind && speaker.mind.clockwork_reciting)
		return
	var/relay = FALSE
	if(speaker == holder)
		relay = TRUE
	else if(speech.mode == SPEECH_MODE_WHISPER)
		if(findtext(speech.message, "*"))
			return
		relay = TRUE
	if(!relay || !holder.say_understands(speaker, speech.language))
		return
	var/speech_key = "\ref[speech]"
	if(clockwork_last_relayed_speech == speech_key)
		return
	var/message = speech.message
	if(speech.language)
		var/datum/speech/prepared = speech.clone()
		speech.language.filter_speech(prepared)
		message = prepared.message
		qdel(prepared)
	clockwork_last_relayed_speech = speech_key
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.hierophant_send(holder, message)
