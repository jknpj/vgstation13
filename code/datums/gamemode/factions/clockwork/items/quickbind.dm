/datum/action/item_action/clockwork_quickbind
	name = "Quickbind"
	desc = "Recite this scripture from your slab."
	background_icon_state = CLOCK_QUICKBIND_BG_IDLE
	button_icon = 'icons/mob/actions_clockwork.dmi'
	icon_icon = 'icons/mob/actions_clockwork.dmi'
	button_icon_state = null
	var/scripture_id = null

/datum/action/item_action/clockwork_quickbind/IsAvailable()
	if(!..())
		return FALSE
	var/mob/living/M = owner
	if(!isliving(M))
		return FALSE
	if(isclockworkservant(M))
		return TRUE
	return FALSE

/datum/action/item_action/clockwork_quickbind/UpdateButtonIcon()
	var/obj/item/clockwork_slab/slab = target
	var/datum/clockwork_scripture/scripture = get_clockwork_scripture(scripture_id)
	if(scripture && istype(slab) && isliving(owner) && !scripture.can_recite(owner, slab))
		background_icon_state = CLOCK_QUICKBIND_BG_READY
	else
		background_icon_state = CLOCK_QUICKBIND_BG_IDLE
	return ..()

/datum/action/item_action/clockwork_quickbind/Trigger()
	if(!IsAvailable())
		return FALSE
	var/obj/item/clockwork_slab/slab = target
	var/datum/clockwork_scripture/scripture = get_clockwork_scripture(scripture_id)
	if(!istype(slab) || !scripture)
		return FALSE
	scripture.recite(owner, slab)
	return TRUE

/datum/action/item_action/clockwork_holomap
	name = "Brass Holomap"
	desc = "Shows a map of the station marked with the works of Ratvar."
	background_icon_state = CLOCK_QUICKBIND_BG_IDLE
	button_icon = 'icons/mob/actions_clockwork.dmi'
	icon_icon = 'icons/mob/actions_clockwork.dmi'
	button_icon_state = "clockwork_obelisk"

/datum/action/item_action/clockwork_holomap/IsAvailable()
	if(!..())
		return FALSE
	var/mob/living/M = owner
	if(!isliving(M))
		return FALSE
	if(isclockworkservant(M))
		return TRUE
	return FALSE

/datum/action/item_action/clockwork_holomap/Trigger()
	if(!IsAvailable())
		return FALSE
	var/obj/item/clockwork_slab/slab = target
	if(!istype(slab))
		return FALSE
	slab.toggle_holomap(owner)
	return TRUE
