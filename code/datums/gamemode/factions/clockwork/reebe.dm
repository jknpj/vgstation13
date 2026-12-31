/area/reebe
	name = "City of Cogs"
	requires_power = FALSE
	dynamic_lighting = FALSE
	flags = NO_PERSISTENCE
	ambient_sounds = list(/datum/ambience/reebe1, /datum/ambience/reebe2, /datum/ambience/reebe3)

/datum/ambience/reebe1
	sound = 'sound/ambience/ambireebe1.ogg'
	length = 30 SECONDS

/datum/ambience/reebe2
	sound = 'sound/ambience/ambireebe2.ogg'
	length = 30 SECONDS

/datum/ambience/reebe3
	sound = 'sound/ambience/ambireebe3.ogg'
	length = 30 SECONDS

/obj/effect/reebe_rift_marker
	name = "reebe rift marker"
	icon = 'icons/effects/clockwork_effects.dmi'
	icon_state = "city_of_cogs_rift"
	invisibility = INVISIBILITY_MAXIMUM

/datum/map_element/dungeon/reebe
	name = "Reebe, the City of Cogs"
	file_path = "maps/misc/reebe.dmm"
	unique = TRUE

var/global/datum/map_element/dungeon/reebe/loaded_reebe = null
var/global/turf/reebe_landing_turf = null
var/global/obj/effect/clockwork/celestial_rift/reebe_station_rift = null
var/global/obj/effect/clockwork/celestial_rift/reebe_city_rift = null

/proc/is_reebe(z_level)
	if(isnull(reebe_landing_turf))
		return FALSE
	return z_level == reebe_landing_turf.z

/proc/reebe_is_open()
	return !isnull(loaded_reebe)

/proc/get_reebe_arrival_turf()
	if(!loaded_reebe)
		return null
	if(reebe_city_rift && reebe_city_rift.arrival_turf)
		return reebe_city_rift.arrival_turf
	return reebe_landing_turf

/proc/open_reebe(atom/anchor = null)
	if(loaded_reebe)
		return null
	var/turf/anchor_turf = null
	if(anchor)
		anchor_turf = istype(anchor, /turf) ? anchor : get_turf(anchor)
		if(!anchor_turf)
			return null
	var/list/loaded = load_dungeon(/datum/map_element/dungeon/reebe, 0, FALSE, FALSE)
	if(!islist(loaded) || !length(loaded))
		return null
	loaded_reebe = locate(/datum/map_element/dungeon/reebe) in existing_dungeons
	var/obj/effect/reebe_rift_marker/marker = locate() in loaded
	if(!marker)
		return null
	reebe_landing_turf = get_turf(marker)
	if(!anchor_turf)
		return reebe_landing_turf
	var/obj/effect/clockwork/celestial_rift/station_rift = new(anchor_turf)
	var/obj/effect/clockwork/celestial_rift/city_rift = new(reebe_landing_turf)
	station_rift.link_rift(city_rift)
	reebe_station_rift = station_rift
	reebe_city_rift = city_rift
	command_alert("A celestial rift has torn open at [get_area_name(anchor_turf)], leading to the City of Cogs!", "Anomalous Activity", FALSE, null, TRUE)
	return station_rift

/obj/effect/clockwork/celestial_rift
	name = "celestial rift"
	desc = "A stable, shimmering tear in reality that leads to the City of Cogs."
	icon = 'icons/effects/clockwork_effects.dmi'
	icon_state = "city_of_cogs_rift"
	anchored = TRUE
	density = FALSE
	var/obj/effect/clockwork/celestial_rift/linked_rift = null
	var/turf/arrival_turf = null

/obj/effect/clockwork/celestial_rift/proc/link_rift(obj/effect/clockwork/celestial_rift/other)
	if(!other)
		return
	linked_rift = other
	other.linked_rift = src
	arrival_turf = find_arrival_turf(get_turf(src))
	other.arrival_turf = find_arrival_turf(get_turf(other))

/obj/effect/clockwork/celestial_rift/proc/find_arrival_turf(turf/center)
	if(!center)
		return null
	for(var/direction in list(NORTH, SOUTH, EAST, WEST, NORTHEAST, NORTHWEST, SOUTHEAST, SOUTHWEST))
		var/turf/candidate = get_step(center, direction)
		if(!candidate || candidate.density)
			continue
		if(locate(/obj/effect/clockwork/celestial_rift) in candidate)
			continue
		return candidate
	return null

/obj/effect/clockwork/celestial_rift/Crossed(atom/movable/AM)
	..()
	if(!linked_rift || !arrival_turf || !AM || QDELETED(AM))
		return
	if(AM.anchored || istype(AM, /obj/effect))
		return
	var/turf/destination = linked_rift.arrival_turf
	if(!destination)
		return
	AM.forceMove(destination)
	if(isliving(AM))
		to_chat(AM, "<span class='boldnotice'>You pass through the celestial rift.</span>")

/obj/effect/clockwork/celestial_rift/Destroy()
	if(linked_rift && linked_rift.linked_rift == src)
		linked_rift.linked_rift = null
		linked_rift.arrival_turf = null
	linked_rift = null
	arrival_turf = null
	if(reebe_station_rift == src)
		reebe_station_rift = null
	if(reebe_city_rift == src)
		reebe_city_rift = null
	..()
