/datum/role/clockwork
	logo_state = "clockwork-logo"
	default_admin_voice = "Ratvar"
	admin_voice_style = "radio"

/datum/role/clockwork/gravekeeper
	name = "clockwork gravekeeper"
	id = CLOCKWORK_GRAVEKEEPER
	required_jobs = list("Mobile MMI")

/datum/role/clockwork/servant
	name = "Servant of Ratvar"
	id = CLOCKWORK_SERVANT
	required_pref = CLOCKWORK_SERVANT
	logo_state = "clockwork-logo"
	stat_datum_type = /datum/stat/role/clockwork
	greets = list(GREET_DEFAULT, GREET_CUSTOM, GREET_ROUNDSTART, GREET_MIDROUND, GREET_CONVERTED, GREET_ADMINTOGGLE)
	var/roundstart = FALSE

/datum/role/clockwork/servant/CanBeAssigned(var/datum/mind/M)
	if(!..())
		return FALSE
	if(!M)
		return FALSE
	if(M.GetRole(CULTIST))
		return FALSE
	if(M.GetRole(HEADREV))
		return FALSE
	if(M.GetRole(MALF))
		return FALSE
	if(M.GetRole(CLOCKWORK_SERVANT))
		return FALSE
	return TRUE

/datum/role/clockwork/servant/OnPostSetup(var/laterole = FALSE)
	. = ..()
	if(!.)
		return

/datum/role/clockwork/servant/Greet(var/greeting, var/custom)
	if(!antag || !antag.current)
		return
	switch(greeting)
		if(GREET_ROUNDSTART)
			to_chat(antag.current, "<span class='sinister'>You awaken with the song of Ratvar in your head. You are a Servant of Ratvar. Take your slab, choose the component it will make, and begin the work. The slabs show what must be done.</span>")
		if(GREET_MIDROUND)
			to_chat(antag.current, "<span class='sinister'>The Clockwork has reached you. You are a Servant of Ratvar. Take your slab, choose the component it will make, and begin the work. The slabs show what must be done.</span>")
		if(GREET_CONVERTED)
			to_chat(antag.current, "<span class='sinister'>The brass light fills your mind. You are a Servant of Ratvar now. Take your slab, choose the component it will make, and begin the work. The slabs show what must be done.</span>")
		else
			..()

/datum/role/clockwork/servant/RemoveFromRole(var/datum/mind/M, var/msg_admins = TRUE)
	if(slab)
		if(istype(slab.loc, /mob))
			var/mob/holder = slab.loc
			holder.drop_from_inventory(slab)
		qdel(slab)
		slab = null
	if(M && M.current)
		to_chat(M.current, "<span class='warning'>The song of Ratvar fades from your mind.</span>")
	return ..()

/datum/role/clockwork/servant/PostMindTransfer(var/mob/living/new_character, var/mob/living/old_character)
	. = ..()
