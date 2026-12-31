/obj/structure/clockwork/daemon
	name = "tinkerer's daemon"
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "tinkerers_daemon"
	cv_value = CLOCK_CV_DAEMON
	health = CLOCK_DAEMON_HEALTH
	maxHealth = CLOCK_DAEMON_HEALTH
	needs_apc_power = TRUE
	var/component_type = CLOCK_BELLIGERENT
	var/metal_fed = 0
	var/next_production_at = 0

/obj/structure/clockwork/daemon/New()
	..()
	clockwork_daemons += src
	processing_objects += src

/obj/structure/clockwork/daemon/Destroy()
	clockwork_daemons -= src
	return ..()

/obj/structure/clockwork/daemon/process()
	var/area/A = get_area(src)
	if(!anchored || !A || !A.powered(EQUIP))
		next_production_at = 0
		return
	A.use_power(CLOCK_MACHINE_POWER, EQUIP)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction || !counts_for_cv() || metal_fed < CLOCK_DAEMON_METAL)
		next_production_at = 0
		return
	var/caches = clockwork_structure_count(/obj/structure/clockwork/cache)
	var/daemons = clockwork_structure_count(/obj/structure/clockwork/daemon)
	if(!caches)
		next_production_at = 0
		return
	var/cap = caches * CLOCK_DAEMONS_PER_CACHE
	if(daemons > cap)
		var/index = 0
		var/active = FALSE
		for(var/obj/structure/clockwork/daemon/D in clockwork_daemons)
			if(QDELETED(D) || !D.counts_for_cv())
				continue
			index++
			if(D == src)
				active = index <= cap
				break
		if(!active)
			next_production_at = 0
			return
	if(faction.get_components(component_type) >= CLOCK_POOL_BASE_CAPACITY + caches * CLOCK_CACHE_STORAGE)
		next_production_at = 0
		return
	if(!next_production_at)
		next_production_at = world.time + CLOCK_DAEMON_PRODUCTION_TIME
	if(world.time < next_production_at)
		return
	next_production_at = world.time + CLOCK_DAEMON_PRODUCTION_TIME
	if(faction.add_components(component_type, 1) > 0)
		metal_fed -= CLOCK_DAEMON_METAL

/obj/structure/clockwork/daemon/attackby(obj/item/I, mob/living/user)
	if(istype(I, /obj/item/stack/sheet/metal))
		if(!user || !isclockworkservant(user))
			to_chat(user, "<span class='warning'>[src] refuses to take metal from you.</span>")
			return TRUE
		var/obj/item/stack/sheet/metal/M = I
		var/space = CLOCK_DAEMON_METAL - metal_fed
		if(space <= 0)
			to_chat(user, "<span class='warning'>[src] is fully fed.</span>")
			return TRUE
		var/amount = min(space, M.amount)
		if(amount > 0 && M.use(amount))
			metal_fed += amount
			user.visible_message("<span class='notice'>[user] feeds metal into [src].</span>", "<span class='notice'>You feed metal into [src].</span>")
		return TRUE
	return ..()
