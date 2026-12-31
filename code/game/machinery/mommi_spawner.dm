/obj/machinery/mommi_spawner
	name = "\improper MoMMI fabricator"
	desc = "A large pad sunk into the ground."
	icon = 'icons/obj/robotics.dmi'
	icon_state = "mommispawner-idle"
	density = TRUE
	anchored = TRUE
	var/building = FALSE
	var/metal = 0
	var/const/metalPerMoMMI = 10
	var/const/metalPerTick = 1
	var/mommi_type = /mob/living/silicon/robot/mommi/soviet
	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = 20
	active_power_usage = 5000
	var/recharge_time = 60 SECONDS
	var/locked_to_vlevel = TRUE // Whether to lock the spawned MoMMIs to the v-level
	var/locked_law = "You belong to the station where you were created; do not leave it."
	var/dorf = FALSE

/obj/machinery/mommi_spawner/dorf
	name = "dorf fabricator"
	mommi_type = /mob/living/silicon/robot/mommi/nt
	locked_to_vlevel = FALSE

/obj/machinery/mommi_spawner/dorf/PostMoMMIMaking(var/mob/living/silicon/robot/mommi/M)
	..()
	M.laws = new /datum/ai_laws/dorf
	M.keeper = FALSE

/obj/machinery/mommi_spawner/clockwork
	name = "cogspider foundry"
	desc = "A brass cradle threaded with clockwork armatures."
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "cogspider_foundry"
	mommi_type = /mob/living/silicon/robot/mommi/cogspider/ratvar
	locked_to_vlevel = FALSE
	var/datum/recruiter/recruiter = null
	var/consent_pending = FALSE

/obj/machinery/mommi_spawner/clockwork/Destroy()
	QDEL_NULL(recruiter)
	return ..()

/obj/machinery/mommi_spawner/clockwork/update_icon()
	if(stat & (FORCEDISABLE|NOPOWER))
		icon = 'icons/obj/robotics.dmi'
		icon_state = "mommispawner-nopower"
	else if(metal < metalPerMoMMI)
		icon = 'icons/obj/robotics.dmi'
		icon_state = "mommispawner-recharging"
	else
		icon = 'icons/obj/clockwork/structures.dmi'
		icon_state = building ? "cogspider_foundry-active" : "cogspider_foundry"

/obj/machinery/mommi_spawner/clockwork/is_valid_user(var/mob/user)
	if(!..())
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		to_chat(user, "<span class='warning'>\The [src] is silent. The Clockwork must be listening.</span>")
		return FALSE
	if(faction.construct_slots_left() <= 0)
		to_chat(user, "<span class='warning'>\The [src] cannot shape another of Ratvar's constructs right now.</span>")
		return FALSE
	return TRUE

/obj/machinery/mommi_spawner/clockwork/proc/make_recruiter()
	var/datum/recruiter/R = new(src)
	R.display_name = "Scavenging Cogspider"
	R.role = CLOCKWORK_SERVANT
	R.jobban_roles = list(CLOCKWORK_SERVANT)
	R.logging = TRUE
	R.player_volunteering = new /callback(src, nameof(src::recruiter_volunteering()))
	R.player_not_volunteering = new /callback(src, nameof(src::recruiter_not_volunteering()))
	R.recruited = new /callback(src, nameof(src::recruiter_recruited()))
	return R

/obj/machinery/mommi_spawner/clockwork/proc/recruiter_volunteering(mob/dead/observer/player, controls)
	to_chat(player, "<span class='recruit'>You are a possible candidate for a Scavenging Cogspider. Get ready. ([controls])</span>")

/obj/machinery/mommi_spawner/clockwork/proc/recruiter_not_volunteering(mob/dead/observer/player, controls)
	if(player.client)
		to_chat(player, "<span class='recruit'>A Scavenging Cogspider awaits a spirit. ([controls])</span>")

/obj/machinery/mommi_spawner/clockwork/proc/recruiter_recruited(mob/dead/observer/player)
	QDEL_NULL(recruiter)
	if(!player || QDELETED(src) || !is_valid_user(player))
		return
	makeMoMMI(player)

/obj/machinery/mommi_spawner/clockwork/attack_ghost(var/mob/dead/observer/user)
	if(recruiter)
		return
	if(!is_valid_user(user))
		return
	recruiter = make_recruiter()
	recruiter.request_player()

/obj/machinery/mommi_spawner/clockwork/attackby(var/obj/item/O, var/mob/user)
	if(!istype(O, /obj/item/device/mmi))
		return ..()
	var/obj/item/device/mmi/M = O
	if(!M.brainmob || !M.brainmob.mind)
		return ..()
	if(consent_pending)
		to_chat(user, "<span class='warning'>Someone is already offering a mind to \the [src].</span>")
		return TRUE
	var/mob/living/carbon/brain/occupant_mob = M.brainmob
	if(!clockwork_occupant_eligible(occupant_mob))
		to_chat(user, "<span class='warning'>\The [M] refuses the foundry; only a servant of Ratvar or a mind claimed by Ratvar may enter.</span>")
		return TRUE
	if(!is_valid_user(user))
		return TRUE
	var/datum/mind/occupant = occupant_mob.mind
	consent_pending = TRUE
	var/accepted = occupant_mob.clockwork_consent("Cogspider Foundry", "Do you accept the cogspider shell?")
	consent_pending = FALSE
	if(!accepted || QDELETED(src) || QDELETED(M) || QDELETED(user))
		if(!accepted && user)
			to_chat(user, "<span class='warning'>The mind inside \the [M] refuses the foundry.</span>")
		return TRUE
	if(M.loc != user || !user.is_holding_item(M) || M.brainmob != occupant_mob || occupant_mob.mind != occupant || !clockwork_occupant_eligible(occupant_mob))
		to_chat(user, "<span class='warning'>The mind inside \the [M] is no longer ready.</span>")
		return TRUE
	if(!is_valid_user(user) || !is_valid_user(occupant_mob))
		return TRUE
	return ..()

/obj/machinery/mommi_spawner/clockwork/PostMoMMIMaking(var/mob/living/silicon/robot/mommi/M)
	if(!M || !M.mind)
		return
	..()
	var/datum/faction/clockwork/clockwork = get_clockwork_faction()
	if(istype(M, /mob/living/silicon/robot/mommi/cogspider/ratvar))
		var/mob/living/silicon/robot/mommi/cogspider/ratvar/C = M
		C.ensure_servant()
		return
	var/datum/role/clockwork/gravekeeper/GK = new
	if(!GK.AssignToRole(M.mind, 1))
		GK.Drop()
		return
	if(clockwork)
		clockwork.HandleRecruitedRole(GK)
	else
		GK.Drop()

/obj/machinery/mommi_spawner/power_change()
	if(powered())
		stat &= ~NOPOWER
	else
		stat |= NOPOWER
	update_icon()

/obj/machinery/mommi_spawner/proc/canSpawn()
	return !(stat & (FORCEDISABLE|NOPOWER)) && !building && metal >= metalPerMoMMI

/obj/machinery/mommi_spawner/process()
	if(stat & (FORCEDISABLE|NOPOWER) || building || metal >= metalPerMoMMI)
		return
	metal += metalPerTick
	if(metal >= metalPerMoMMI)
		update_icon()

/obj/machinery/mommi_spawner/proc/is_valid_user(var/mob/user)
	if(!user)
		return FALSE

	if(building)
		to_chat(user, "<span class='warning'>\The [src] is busy building something already.</span>")
		return FALSE

	if(metal < metalPerMoMMI)
		to_chat(user, "<span class='warning'>\The [name] doesn't have enough metal to complete this task.</span>")
		return FALSE

	if(user.client)
		var/timedifference = world.time - user.client.time_died_as_mouse
		if(user.client.time_died_as_mouse && timedifference <= mouse_respawn_time * 600)
			var/timedifference_text
			timedifference_text = time2text(mouse_respawn_time * 600 - timedifference,"mm:ss")
			to_chat(user, "<span class='warning'>You may only spawn again as a mouse or MoMMI more than [mouse_respawn_time] minutes after your death. You have [timedifference_text] left.</span>")
			return FALSE

	if(jobban_isbanned(user, "Mobile MMI"))
		to_chat(user, "<span class='warning'>\The [name] lets out an annoyed buzz.</span>")
		return FALSE

	return TRUE

/obj/machinery/mommi_spawner/attack_ghost(var/mob/dead/observer/user)
	if(is_valid_user(user))
		if(alert(user, "Do you wish to be turned into a MoMMI at this position?", "Confirm", "Yes", "No") != "Yes")
			return
		makeMoMMI(user)

/obj/machinery/mommi_spawner/attackby(var/obj/item/O as obj, var/mob/user as mob)
	if(!..())
		if(istype(O,/obj/item/device/mmi))
			var/obj/item/device/mmi/mmi = O
			if(!mmi.brainmob)
				to_chat(user, "<span class='warning'>\The [mmi] appears to be devoid of any soul.</span>")
				return TRUE

			if(!mmi.brainmob.key)
				if(!mind_can_reenter(mmi.brainmob.mind))
					to_chat(user, "<span class='notice'>\The [src] indicates that [O.name]'s mind is completely unresponsive; there's no point.</span>")
					return TRUE

			if(mmi.brainmob.stat == DEAD)
				to_chat(user, "<span class='warning'>Yeah, good idea. Give something deader than the pizza in your fridge legs.  Mom would be so proud.</span>")
				return TRUE

			if(!is_valid_user(mmi.brainmob))
				return TRUE

			if(user.drop_item(O, src))
				makeMoMMI(mmi.brainmob, mmi)
				return TRUE

/obj/machinery/mommi_spawner/proc/makeMoMMI(var/mob/user, var/obj/item/device/mmi/use_mmi)
	building = TRUE
	update_icon()

	if(!user || !istype(user) || !user.client)
		// Player has already been made into another mob before this one spawned, so let's reset the spawner
		building = FALSE
		update_icon()
		return

	spawn(50)
		if(!user || !istype(user) || !user.client)
			// Player disappeared between clicking on the spawner and now, so we have no one to give a MoMMI to!
			building = FALSE
			update_icon()
			return

		// Make the MoMMI!
		log_admin("([user.ckey]/[user]) became a MoMMI as a ghost.")
		var/mob/living/silicon/robot/mommi/M = new mommi_type(loc)
		if(locked_to_vlevel)
			M.add_ion_law("[locked_law]")
			var/turf/T = get_turf(src)
			M.locked_to_v = T.get_virtual_z()
		M.key = user.key

		PostMoMMIMaking(M)

		if(use_mmi)
			M.mmi = use_mmi
			use_mmi.forceMove(M)
		else
			qdel(user)

		metal = 0
		building = FALSE
		update_icon()


/obj/machinery/mommi_spawner/proc/PostMoMMIMaking(var/mob/living/silicon/robot/mommi/M)
	if(!M)
		return

	M.invisibility = 0

	if(M.mind.special_role)
		M.mind.store_memory("In case you look at this after being borged, the objectives are only here until I find a way to make them not show up for you, as I can't simply delete them without screwing up round-end reporting.") //>signing your shit

	spawn()
		M.Namepick()

/obj/machinery/mommi_spawner/update_icon()
	if(stat & (FORCEDISABLE|NOPOWER))
		icon_state="mommispawner-nopower"
	else if(metal < metalPerMoMMI)
		icon_state="mommispawner-recharging"
	else if(building)
		icon_state="mommispawner-building"
	else
		icon_state="mommispawner-idle"
