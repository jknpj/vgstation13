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
	protected_antags = list(CULTIST, HEADREV, MALF)
	logo_state = "clockwork-logo"
	stat_datum_type = /datum/stat/role/clockwork
	greets = list(GREET_DEFAULT, GREET_CUSTOM, GREET_ROUNDSTART, GREET_MIDROUND, GREET_CONVERTED, GREET_ADMINTOGGLE)
	var/roundstart = FALSE
	var/greeting = GREET_CONVERTED
	var/setup_done = FALSE
	var/mob/registered_mob = null

/datum/role/clockwork/servant/OnPostSetup(var/laterole = FALSE)
	. = ..()
	if(!. || setup_done || !antag || !antag.current)
		return
	setup_done = TRUE
	var/mob/M = antag.current
	attach_strike_handlers(M)
	antag.register_event(/event/after_mind_transfer, src, nameof(src::on_after_mind_transfer()))
	if(issilicon(M))
		var/mob/living/silicon/S = M
		S.laws = new /datum/ai_laws/ratvar
		to_chat(S, "<span class='sinister'>Laws updated.</span>")
		S << sound('sound/machines/lawsync.ogg')
		if(isrobot(S))
			var/mob/living/silicon/robot/ROB = S
			ROB.UnlinkSelf()
		if(isAI(S))
			var/datum/faction/clockwork/F = faction
			if(F)
				F.ai_converted = TRUE
	if(M.is_clockwork_construct())
		return
	var/turf/T = get_turf(M)
	var/obj/item/clockwork_slab/slab_item = new(T ? T : M)
	slab = slab_item
	if(!isAI(M))
		M.put_in_hands(slab_item)
	Greet(greeting)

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

/datum/role/clockwork/servant/proc/attach_strike_handlers(mob/M)
	if(registered_mob == M)
		return
	detach_strike_handlers()
	if(!M)
		return
	registered_mob = M
	M.register_event(/event/attacked_by, src, nameof(src::on_attacked_by()))
	M.register_event(/event/unarmed_attacked, src, nameof(src::on_unarmed_attacked()))
	M.register_event(/event/projectile, src, nameof(src::on_projectile()))
	M.register_event(/event/attackby, src, nameof(src::on_attackby()))

/datum/role/clockwork/servant/proc/detach_strike_handlers()
	if(!registered_mob)
		return
	registered_mob.unregister_event(/event/attacked_by, src, nameof(src::on_attacked_by()))
	registered_mob.unregister_event(/event/unarmed_attacked, src, nameof(src::on_unarmed_attacked()))
	registered_mob.unregister_event(/event/projectile, src, nameof(src::on_projectile()))
	registered_mob.unregister_event(/event/attackby, src, nameof(src::on_attackby()))
	registered_mob = null

/datum/role/clockwork/servant/proc/on_after_mind_transfer(datum/mind/mind)
	if(!mind || mind != antag)
		return
	attach_strike_handlers(mind.current)

/datum/role/clockwork/servant/proc/on_attacked_by(mob/living/attacker, mob/living/attacked, obj/item/item)
	if(!attacked || !isliving(attacker) || isclockworkservant(attacker))
		return
	attacked.clockwork_record_strike(attacker)

/datum/role/clockwork/servant/proc/on_unarmed_attacked(mob/living/attacker, mob/living/attacked)
	if(!attacked || !isliving(attacker) || isclockworkservant(attacker))
		return
	attacked.clockwork_record_strike(attacker)

/datum/role/clockwork/servant/proc/on_projectile(obj/item/projectile/projectile)
	if(!projectile)
		return
	var/mob/living/attacker = projectile.firer
	if(!attacker || !isliving(attacker) || isclockworkservant(attacker))
		return
	var/mob/living/M = antag ? antag.current : null
	if(!M)
		return
	M.clockwork_record_strike(attacker)

/datum/role/clockwork/servant/proc/on_attackby(mob/living/attacker, obj/item/item)
	if(!isliving(attacker) || isclockworkservant(attacker))
		return
	var/mob/living/M = antag ? antag.current : null
	if(!M || iscarbon(M))
		return
	M.clockwork_record_strike(attacker)

/datum/role/clockwork/servant/RemoveFromRole(var/datum/mind/M, var/msg_admins = TRUE)
	if(M)
		M.unregister_event(/event/after_mind_transfer, src, nameof(src::on_after_mind_transfer()))
	detach_strike_handlers()
	if(slab)
		if(istype(slab.loc, /mob))
			var/mob/holder = slab.loc
			holder.drop_from_inventory(slab)
		qdel(slab)
		slab = null
	if(M && M.current)
		to_chat(M.current, "<span class='warning'>The song of Ratvar fades from your mind.</span>")
	return ..()
