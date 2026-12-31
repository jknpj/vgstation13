/obj/item/clockwork_slab/proc/hierophant_active()
	return hierophant_until > world.time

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
	if(!speech || !hierophant_active())
		return
	var/mob/living/holder = loc
	if(!istype(holder) || !holder.is_holding_item(src) || !isclockworkservant(holder))
		return
	var/relay = FALSE
	if(speech.speaker == holder)
		relay = TRUE
	else if(speech.mode == SPEECH_MODE_WHISPER && !speech.frequency)
		relay = TRUE
	if(!relay || !ismob(speech.speaker) || !speech.message)
		return
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.hierophant_send(speech.speaker, speech.message)
