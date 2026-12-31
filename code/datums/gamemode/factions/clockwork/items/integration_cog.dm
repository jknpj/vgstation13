/obj/item/clockwork_integration_cog
	name = "integration cog"
	desc = "A small cogwheel that fits in the palm of your hand."
	icon = 'icons/obj/clockwork/items.dmi'
	icon_state = "integration_cog"
	w_class = W_CLASS_TINY
	var/focus = CLOCK_REPLICANT
	var/obj/machinery/power/apc/apc
	var/production_progress = 0
	var/last_process_time = 0

/obj/item/clockwork_integration_cog/Destroy()
	detach()
	. = ..()

/obj/item/clockwork_integration_cog/proc/detach()
	if(apc)
		var/obj/machinery/power/apc/old_apc = apc
		apc = null
		if(!QDELETED(old_apc))
			old_apc.unregister_event(/event/examined, src, nameof(src::on_apc_examined()))
			old_apc.unregister_event(/event/attackby, src, nameof(src::on_apc_attackby()))
			old_apc.unregister_event(/event/destroyed, src, nameof(src::on_apc_destroyed()))
			if(!old_apc.wires.IsIndexCut(APC_WIRE_AI_CONTROL))
				old_apc.enable_AI_control()
	processing_objects -= src
	production_progress = 0

/obj/item/tool/screwdriver/apc_insert(obj/machinery/power/apc/A, mob/user)
	if(!istype(A) || !user || !A.opened)
		return FALSE
	var/obj/item/clockwork_integration_cog/cog = locate(/obj/item/clockwork_integration_cog) in A
	if(!cog || QDELETED(cog))
		return FALSE
	return INVOKE_EVENT(A, /event/attackby, "attacker" = user, "item" = src)

/obj/item/clockwork_integration_cog/apc_insert(obj/machinery/power/apc/A, mob/user)
	if(!istype(A) || !user)
		return FALSE
	if(!isclockworkservant(user))
		to_chat(user, "<span class='warning'>The cog refuses your touch.</span>")
		return TRUE
	if(A.stat & BROKEN)
		to_chat(user, "<span class='warning'>The APC is damaged beyond use.</span>")
		return TRUE
	if(!A.opened)
		to_chat(user, "<span class='warning'>The APC's cover is closed.</span>")
		return TRUE
	if(locate(/obj/item/clockwork_integration_cog) in A)
		to_chat(user, "<span class='warning'>There is already a cog in this APC.</span>")
		return TRUE
	if(!user.drop_item(src, A, failmsg = TRUE))
		return TRUE
	apc = A
	A.disable_AI_control(disrupt = FALSE)
	A.register_event(/event/examined, src, nameof(src::on_apc_examined()))
	A.register_event(/event/attackby, src, nameof(src::on_apc_attackby()))
	A.register_event(/event/destroyed, src, nameof(src::on_apc_destroyed()))
	last_process_time = world.time
	production_progress = 0
	if(!(src in processing_objects))
		processing_objects += src
	playsound(A, 'sound/machines/clockcult/integration_cog_install.ogg', 50, 1)
	user.visible_message("<span class='notice'>[user] seats \the [src] among \the [A]'s wiring.</span>", "<span class='notice'>You seat \the [src] among \the [A]'s wiring.</span>")
	return TRUE

/obj/item/clockwork_integration_cog/proc/on_apc_examined(mob/user)
	if(apc && !QDELETED(apc))
		to_chat(user, "<span class='warning'>A tiny brass cog is fitted among \the [apc]'s wiring.</span>")

/obj/item/clockwork_integration_cog/proc/on_apc_attackby(mob/attacker, obj/item/item)
	if(!apc || QDELETED(apc) || !attacker || !item)
		return FALSE
	if(!item.is_screwdriver(attacker) || !apc.opened)
		return FALSE
	var/obj/machinery/power/apc/old_apc = apc
	old_apc.visible_message("<span class='warning'>[attacker] pries a tiny brass cog out of \the [old_apc].</span>", "<span class='notice'>You pry \the [src] out of \the [old_apc].</span>")
	detach()
	if(!attacker.put_in_hands(src))
		src.forceMove(get_turf(attacker))
	return TRUE

/obj/item/clockwork_integration_cog/proc/on_apc_destroyed(datum/thing)
	if(thing == apc)
		detach()

/obj/item/clockwork_integration_cog/process()
	if(!apc || QDELETED(apc) || loc != apc)
		detach()
		return
	if(!(apc.stat & NOAICONTROL))
		apc.disable_AI_control(disrupt = FALSE)
	var/delta = world.time - last_process_time
	last_process_time = world.time
	if(delta <= 0)
		return
	var/turf/T = get_turf(apc)
	if(!T || T.z != map.zMainStation || !apc.operating || (apc.stat & (BROKEN|MAINT)))
		return
	var/obj/item/weapon/cell/cell = apc.cell
	if(!cell || cell.exact_percent() <= CLOCK_COG_DRAIN_FLOOR_PCT)
		return
	cell.use(CLOCK_COG_DRAIN)
	production_progress += delta
	while(production_progress >= CLOCK_COG_PRODUCTION_TIME)
		production_progress -= CLOCK_COG_PRODUCTION_TIME
		var/datum/faction/clockwork/faction = get_clockwork_faction()
		if(faction)
			faction.add_components(focus || CLOCK_REPLICANT, 1)
