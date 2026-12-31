/datum/clockwork_scripture/ark_of_the_clockwork_justiciar
	id = CLOCK_SCRIPTURE_ARK_OF_THE_CLOCKWORK_JUSTICIAR
	name = "Ark of the Clockwork Justiciar"
	plain_role = "summon the Ark"
	desc = "Forms the Ark, which must be defended and fed components to summon Ratvar."
	tier = CLOCK_TIER_JUDGEMENT
	consumed = CLOCK_ARK_SUMMON_COST
	invokers_required = CLOCK_ARK_INVOKERS
	invokers_max = INFINITY
	min_living_invokers = CLOCK_ARK_MIN_LIVING_INVOKERS
	channel_time = CLOCK_ARK_CHANNEL
	invocation = "Arise, Ark of the Clockwork Justiciar!"
	invocation_mode = CLOCK_INVOKE_CHANT

/datum/clockwork_scripture/ark_of_the_clockwork_justiciar/can_recite(mob/living/invoker, obj/item/clockwork_slab/S)
	var/reason = ..()
	if(reason)
		return reason
	if(clockwork_ark_attempts >= CLOCK_ARK_ATTEMPTS || get_clockwork_ark())
		return "The Ark has already been called."
	return clockwork_ark_location_refusal(get_turf(invoker))

/datum/clockwork_scripture/ark_of_the_clockwork_justiciar/invoke(mob/living/invoker, obj/item/clockwork_slab/S, list/invokers)
	if(!invoker)
		return FALSE
	if(clockwork_ark_attempts >= CLOCK_ARK_ATTEMPTS || get_clockwork_ark())
		to_chat(invoker, "<span class='warning'>The Ark has already been called.</span>")
		return FALSE
	var/turf/T = get_turf(invoker)
	var/reason = clockwork_ark_location_refusal(T)
	if(reason)
		to_chat(invoker, "<span class='warning'>[reason]</span>")
		return FALSE
	var/obj/structure/clockwork/ark/A = new /obj/structure/clockwork/ark(T)
	if(QDELETED(A))
		return FALSE
	clockwork_ark_attempts++
	message_admins("Clockwork Cult: Ark summoned by [key_name(invoker)] at [T.x],[T.y],[T.z] ([get_area_name(T)]).")
	log_game("Clockwork Cult: Ark summoned by [key_name(invoker, FALSE)] at [T.x],[T.y],[T.z] ([get_area_name(T)]).")
	return TRUE
