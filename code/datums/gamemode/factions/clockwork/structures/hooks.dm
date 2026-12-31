var/global/list/clockwork_caches = list()
var/global/list/clockwork_wardens = list()
var/global/list/clockwork_daemons = list()
var/global/list/clockwork_traps = list()
var/global/list/clockwork_relays = list()
var/global/list/clockwork_trap_links = list()

#if UNIT_TESTS_ENABLED
var/global/clockwork_w6_test_growth_allowed = null
var/global/clockwork_w6_test_claimed = null
#endif

/atom/proc/is_clockwork_dormant()
	return FALSE

/atom/proc/clockwork_awaken()
	return FALSE

/atom/proc/refresh_clockwork_cv()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_structure(src)
		faction.register_structure(src)

/atom/proc/clockwork_register()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.register_structure(src)

/atom/proc/clockwork_unregister()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_structure(src)

/proc/clockwork_structure_count(typepath)
#ifdef CLOCKWORK_API_BODIES
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	return faction ? faction.count_structures(typepath) : 0
#else
	var/list/candidates
	if(typepath == /obj/structure/clockwork/cache)
		candidates = clockwork_caches
	else if(typepath == /obj/structure/clockwork/warden)
		candidates = clockwork_wardens
	else if(typepath == /obj/structure/clockwork/daemon)
		candidates = clockwork_daemons
	else if(typepath == /obj/structure/clockwork/trap)
		candidates = clockwork_traps
	if(!candidates)
		return 0
	var/count = 0
	for(var/atom/A in candidates)
		if(!QDELETED(A) && clockwork_cv_location_valid(A))
			count++
	return count
#endif

/proc/clockwork_conversion_allowed(atom/A)
	if(!A)
		return FALSE
	var/turf/T = get_turf(A)
	if(!T)
		return FALSE
	if(istype(T, /turf/simulated/wall/invulnerable) || istype(T, /turf/simulated/wall/shuttle))
		return FALSE
	if(is_on_shuttle(T))
		return FALSE
	var/area/AR = get_area(T)
	if(!AR || is_type_in_list(AR, centcom_areas))
		return FALSE
	return TRUE

/proc/clockwork_growth_permitted(area/A)
#if UNIT_TESTS_ENABLED
	if(!isnull(clockwork_w6_test_growth_allowed))
		return clockwork_w6_test_growth_allowed
#endif
	return clockwork_growth_allowed(A)

/proc/clockwork_structure_placement_reason(structure_type, atom/where)
	if(!structure_type || !ispath(structure_type) || !where)
		return "it needs a place on the floor."
	var/turf/T = get_turf(where)
	if(!T)
		return "it needs a place on the floor."
	if(!clockwork_cv_location_valid(T) || !clockwork_conversion_allowed(T))
		return "it cannot be built here."
	if(ispath(structure_type, /obj/structure/clockwork/cache))
		if(clockwork_structure_count(/obj/structure/clockwork/cache) >= CLOCK_MAX_CACHES)
			return "the cult cannot maintain another cache."
		return null
	var/caches = clockwork_structure_count(/obj/structure/clockwork/cache)
	if(ispath(structure_type, /obj/structure/clockwork/warden))
		if(clockwork_structure_count(/obj/structure/clockwork/warden) >= caches * CLOCK_WARDENS_PER_CACHE)
			return "the cult cannot maintain another warden."
		for(var/obj/structure/clockwork/warden/W in clockwork_wardens)
			if(!QDELETED(W) && get_dist(T, W) < CLOCK_WARDEN_SPACING)
				return "another warden is too close."
		return null
	if(ispath(structure_type, /obj/structure/clockwork/daemon))
		if(clockwork_structure_count(/obj/structure/clockwork/daemon) >= caches * CLOCK_DAEMONS_PER_CACHE)
			return "the cult cannot maintain another daemon."
		return null
	if(ispath(structure_type, /obj/structure/clockwork/trap))
		if(!istype(T, /turf/simulated/floor))
			return "it can only be placed on a floor."
		if(clockwork_structure_count(/obj/structure/clockwork/trap) >= caches * CLOCK_TRAPS_PER_CACHE)
			return "the cult cannot maintain another trap."
		var/obj/structure/clockwork/trap/existing = null
		for(var/obj/structure/clockwork/trap/Other in T)
			if(QDELETED(Other))
				continue
			if(existing)
				return "there is already a trap here."
			existing = Other
		if(existing && (ispath(structure_type, /obj/structure/clockwork/trap/trigger) == istype(existing, /obj/structure/clockwork/trap/trigger)))
			return "there is already a trap here."
		return null
	if(ispath(structure_type, /obj/machinery/mommi_spawner/clockwork))
		if(!istype(T, /turf/simulated/floor))
			return "it can only be placed on a floor."
		for(var/obj/machinery/mommi_spawner/clockwork/F in T)
			if(!QDELETED(F))
				return "there is already a foundry here."
	return null

/turf/simulated/wall/mineral/clockwork/is_clockwork_brass()
	return TRUE

/turf/simulated/wall/mineral/clockwork/New()
	. = ..()
	if(ticker && ticker.current_state >= GAME_STATE_PLAYING)
		dormant = FALSE
	clockwork_register()

/turf/simulated/wall/mineral/clockwork/is_clockwork_dormant()
	return dormant

/turf/simulated/wall/mineral/clockwork/clockwork_cv()
	return dormant ? 0 : CLOCK_CV_WALL

/turf/simulated/wall/mineral/clockwork/clockwork_awaken()
	if(!dormant)
		return FALSE
	dormant = FALSE
	refresh_clockwork_cv()
	return TRUE

/turf/simulated/wall/mineral/clockwork/ChangeTurf(var/turf/N, var/tell_universe=1, var/force_lighting_update=0, var/allow=1, var/defer_edges=FALSE)
	clockwork_unregister()
	return ..()

/turf/simulated/wall/r_wall/mineral/clockwork
	var/dormant = TRUE

/turf/simulated/wall/r_wall/mineral/clockwork/is_clockwork_brass()
	return TRUE

/turf/simulated/wall/r_wall/mineral/clockwork/New()
	. = ..()
	if(ticker && ticker.current_state >= GAME_STATE_PLAYING)
		dormant = FALSE
	clockwork_register()

/turf/simulated/wall/r_wall/mineral/clockwork/is_clockwork_dormant()
	return dormant

/turf/simulated/wall/r_wall/mineral/clockwork/clockwork_cv()
	return dormant ? 0 : CLOCK_CV_WALL

/turf/simulated/wall/r_wall/mineral/clockwork/clockwork_awaken()
	if(!dormant)
		return FALSE
	dormant = FALSE
	refresh_clockwork_cv()
	return TRUE

/turf/simulated/wall/r_wall/mineral/clockwork/ChangeTurf(var/turf/N, var/tell_universe=1, var/force_lighting_update=0, var/allow=1, var/defer_edges=FALSE)
	clockwork_unregister()
	return ..()

/turf/simulated/floor/mineral/clockwork
	var/dormant = TRUE

/turf/simulated/floor/mineral/clockwork/is_clockwork_brass()
	return TRUE

/turf/simulated/floor/mineral/clockwork/New()
	. = ..()
	if(ticker && ticker.current_state >= GAME_STATE_PLAYING)
		dormant = FALSE
	clockwork_register()

/turf/simulated/floor/mineral/clockwork/is_clockwork_dormant()
	return dormant

/turf/simulated/floor/mineral/clockwork/clockwork_awaken()
	if(!dormant)
		return FALSE
	dormant = FALSE
	refresh_clockwork_cv()
	return TRUE

/turf/simulated/floor/mineral/clockwork/ChangeTurf(var/turf/N, var/tell_universe=1, var/force_lighting_update=0, var/allow=1, var/defer_edges=FALSE)
	processing_objects -= src
	clockwork_unregister()
	return ..()

/turf/simulated/floor/mineral/clockwork/Crossed(atom/movable/AM)
	. = ..()
	if(isliving(AM))
		processing_objects |= src

/turf/simulated/floor/mineral/clockwork/process()
	var/area/A = get_area(src)
	if(dormant || !A)
		processing_objects -= src
		return
	var/has_living = FALSE
	for(var/mob/living/L in src)
		has_living = TRUE
		if(isclockworkservant(L) && L.stunned)
			L.AdjustStunned(-CLOCK_BRASS_FLOOR_REGEN)
	if(!has_living)
		processing_objects -= src

/obj/structure/window/reinforced/clockwork/is_clockwork_brass()
	return TRUE

/obj/structure/window/reinforced/clockwork/New(loc)
	. = ..(loc)
	if(ticker && ticker.current_state >= GAME_STATE_PLAYING)
		dormant = FALSE
	clockwork_register()

/obj/structure/window/reinforced/clockwork/Destroy()
	clockwork_unregister()
	return ..()

/obj/structure/window/reinforced/clockwork/is_clockwork_dormant()
	return dormant

/obj/structure/window/reinforced/clockwork/clockwork_cv()
	return dormant ? 0 : CLOCK_CV_WINDOW

/obj/structure/window/reinforced/clockwork/clockwork_awaken()
	if(!dormant)
		return FALSE
	dormant = FALSE
	refresh_clockwork_cv()
	return TRUE

/obj/structure/window/full/reinforced/clockwork
	var/dormant = TRUE

/obj/structure/window/full/reinforced/clockwork/is_clockwork_brass()
	return TRUE

/obj/structure/window/full/reinforced/clockwork/New(loc)
	. = ..(loc)
	if(ticker && ticker.current_state >= GAME_STATE_PLAYING)
		dormant = FALSE
	clockwork_register()

/obj/structure/window/full/reinforced/clockwork/Destroy()
	clockwork_unregister()
	return ..()

/obj/structure/window/full/reinforced/clockwork/is_clockwork_dormant()
	return dormant

/obj/structure/window/full/reinforced/clockwork/clockwork_cv()
	return dormant ? 0 : CLOCK_CV_WINDOW

/obj/structure/window/full/reinforced/clockwork/clockwork_awaken()
	if(!dormant)
		return FALSE
	dormant = FALSE
	refresh_clockwork_cv()
	return TRUE

/obj/structure/table/reinforced/clockwork/is_clockwork_brass()
	return TRUE

/obj/structure/table/reinforced/clockwork/New()
	. = ..()
	if(ticker && ticker.current_state >= GAME_STATE_PLAYING)
		dormant = FALSE
	clockwork_register()

/obj/structure/table/reinforced/clockwork/Destroy()
	clockwork_unregister()
	return ..()

/obj/structure/table/reinforced/clockwork/is_clockwork_dormant()
	return dormant

/obj/structure/table/reinforced/clockwork/clockwork_cv()
	return dormant ? 0 : CLOCK_CV_TABLE

/obj/structure/table/reinforced/clockwork/clockwork_awaken()
	if(!dormant)
		return FALSE
	dormant = FALSE
	refresh_clockwork_cv()
	return TRUE

/obj/machinery/door/airlock/clockwork
	health = CLOCK_AIRLOCK_HEALTH
	maxHealth = CLOCK_AIRLOCK_HEALTH
	breakable_flags = BREAKABLE_HIT
	breaks_text = "breaks apart"
	breaks_sound = 'sound/items/Deconstruct.ogg'

/obj/machinery/door/airlock/clockwork/is_clockwork_brass()
	return TRUE

/obj/machinery/door/airlock/clockwork/New()
	. = ..()
	if(ticker && ticker.current_state >= GAME_STATE_PLAYING)
		dormant = FALSE
	clockwork_register()

/obj/machinery/door/airlock/clockwork/Destroy()
	clockwork_unregister()
	return ..()

/obj/machinery/door/airlock/clockwork/is_clockwork_dormant()
	return dormant

/obj/machinery/door/airlock/clockwork/clockwork_cv()
	return dormant ? 0 : CLOCK_CV_AIRLOCK

/obj/machinery/door/airlock/clockwork/clockwork_awaken()
	if(!dormant)
		return FALSE
	dormant = FALSE
	refresh_clockwork_cv()
	return TRUE

/obj/machinery/door/airlock/clockwork/allowed(mob/M)
	if(!M)
		return ..(M)
	if(dormant || !get_clockwork_faction())
		return ..(M)
	return isclockworkservant(M)

/obj/machinery/door/window/clockwork/is_clockwork_brass()
	return TRUE

/obj/structure/clockwork
	anchored = TRUE
	density = TRUE
	health = CLOCK_STRUCTURE_HEALTH
	maxHealth = CLOCK_STRUCTURE_HEALTH
	breakable_flags = BREAKABLE_HIT
	breaks_text = "falls apart"
	breaks_sound = 'sound/items/Deconstruct.ogg'

/obj/structure/clockwork/New()
	..()
	clockwork_register()

/obj/structure/clockwork/Destroy()
	processing_objects -= src
	clockwork_unregister()
	return ..()

/obj/structure/clockwork/ex_act(severity)
	var/damage_mult = CLOCK_EXPLOSION_LIGHT_DAMAGE_MULT
	switch(severity)
		if(1)
			damage_mult = CLOCK_EXPLOSION_SEVERE_DAMAGE_MULT
		if(2)
			damage_mult = CLOCK_EXPLOSION_MEDIUM_DAMAGE_MULT
	take_damage(maxHealth * damage_mult, "bomb")
	return

/obj/structure/clockwork/attack_hand(mob/user)
	if(user && isliving(user) && user.a_intent == I_HURT)
		var/mob/living/L = user
		L.do_attack_animation(src)
		visible_message("<span class='warning'>[L] strikes [src].</span>", "<span class='warning'>You strike [src].</span>")
		take_damage(L.get_unarmed_damage(src))
		return TRUE
	return FALSE

/obj/structure/clockwork/proc/set_clockwork_holomap_marker(marker_id)
	var/turf/T = get_turf(src)
	if(!T || !marker_id)
		return
	var/datum/holomap_marker/marker = new()
	marker.id = marker_id
	marker.icon = CLOCK_HOLOMAP_ICON
	marker.filter = CLOCK_HOLOMAP_FILTER
	marker.x = T.x
	marker.y = T.y
	marker.z = T.z
	holomap_markers[marker_id + "_\ref[src]"] = marker

/obj/structure/clockwork/proc/clear_clockwork_holomap_marker(marker_id)
	if(marker_id)
		holomap_markers -= marker_id + "_\ref[src]"
