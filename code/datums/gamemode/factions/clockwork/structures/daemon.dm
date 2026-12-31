/obj/structure/clockwork/daemon
	name = "tinkerer's daemon"
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "tinkerers_daemon"
	cv_value = CLOCK_CV_DAEMON
	health = CLOCK_DAEMON_HEALTH
	maxHealth = CLOCK_DAEMON_HEALTH
	var/component_type = CLOCK_BELLIGERENT
	var/metal_fed = 0
	var/next_production_at = 0

/obj/structure/clockwork/daemon/New()
	..()
	if(QDELETED(src))
		return
	if(length(clockwork_daemons) >= length(clockwork_caches) * CLOCK_DAEMONS_PER_CACHE)
		qdel(src)
		return
	clockwork_daemons += src
	processing_objects += src

/obj/structure/clockwork/daemon/Destroy()
	clockwork_daemons -= src
	return ..()

/obj/structure/clockwork/daemon/proc/can_operate()
	if(!counts_for_cv())
		return FALSE
	if(metal_fed < CLOCK_DAEMON_METAL)
		return FALSE
	if(!length(clockwork_caches))
		return FALSE
	if(length(clockwork_daemons) > length(clockwork_caches) * CLOCK_DAEMONS_PER_CACHE)
		return FALSE
	for(var/obj/structure/clockwork/cache/C in clockwork_caches)
		if(C.stored < CLOCK_CACHE_STORAGE)
			return TRUE
	return FALSE

/obj/structure/clockwork/daemon/process()
	if(!can_operate())
		next_production_at = 0
		return
	if(!next_production_at)
		next_production_at = world.time + CLOCK_DAEMON_PRODUCTION_TIME
	if(world.time < next_production_at)
		return
	next_production_at = world.time + CLOCK_DAEMON_PRODUCTION_TIME
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return
	for(var/obj/structure/clockwork/cache/C in clockwork_caches)
		if(C.stored >= CLOCK_CACHE_STORAGE)
			continue
		if(faction.add_components(component_type, 1) > 0)
			C.stored++
			metal_fed -= CLOCK_DAEMON_METAL
			break

/obj/structure/clockwork/daemon/attackby(obj/item/I, mob/living/user)
	if(istype(I, /obj/item/stack/sheet/metal))
		var/obj/item/stack/sheet/metal/M = I
		var/amount = M.amount
		if(amount <= 0)
			return TRUE
		if(M.use(amount))
			metal_fed += amount
			user.visible_message("<span class='notice'>[user] feeds metal into [src].</span>", "<span class='notice'>You feed metal into [src].</span>")
		return TRUE
	return ..()
