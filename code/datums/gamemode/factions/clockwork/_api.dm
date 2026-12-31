/datum/mind
	var/clockwork_harvested = FALSE
	var/clockwork_reciting = FALSE
	var/clockwork_recite_expires = 0

/datum/role/proc/on_loyalty_implant(obj/item/weapon/implant/I)
	return FALSE

/datum/role/clockwork/servant
	var/focus = null
	var/obj/item/clockwork_slab/slab = null
	var/doubt = 0
	var/ascended = FALSE

/datum/role/clockwork/eminence

/mob/proc/is_ratvar_held()
	return FALSE

/obj/item/device/mmi/proc/is_ratvar_held()
	return FALSE

/mob/living/carbon/brain/is_ratvar_held()
	if(istype(loc, /obj/item/device/mmi))
		var/obj/item/device/mmi/container = loc
		return container.is_ratvar_held()
	return ..()

/proc/is_held_by_ratvar(datum/mind/M)
	if(!M || !M.clockwork_harvested)
		return FALSE
	var/mob/body = M.current
	if(!body)
		return FALSE
	return body.is_ratvar_held()

/mob/proc/is_clockwork_construct()
	return FALSE

/atom/proc/clockwork_cv()
	return 0

/atom/proc/is_clockwork_brass()
	return FALSE

/proc/clockwork_cv_location_valid(atom/A)
	var/turf/T = get_turf(A)
	if(!T || T.z != map.zMainStation)
		return FALSE
	var/area/area = get_area(T)
	return area && !isspace(area) && !istype(area, /area/asteroid)

/atom/proc/counts_for_cv()
	return clockwork_cv() > 0 && clockwork_cv_location_valid(src)

/proc/get_clockwork_faction()
	return find_active_faction_by_type(/datum/faction/clockwork)

#ifndef CLOCKWORK_API_BODIES

/datum/faction/clockwork
	var/list/clockwork_stub_pool = list()

/datum/role/clockwork/servant/proc/add_doubt(amount)
	return 0

/datum/faction/clockwork/proc/get_components(id)
	if(!id)
		return 0
	return clockwork_stub_pool[id] || 0

/datum/faction/clockwork/proc/has_components(list/costs, obj/item/clockwork_slab/S)
	if(!costs)
		return FALSE
	for(var/id in costs)
		if(get_components(id) < costs[id])
			return FALSE
	return TRUE

/datum/faction/clockwork/proc/spend_components(list/costs, obj/item/clockwork_slab/S)
	if(!has_components(costs, S))
		return FALSE
	for(var/id in costs)
		clockwork_stub_pool[id] = max(0, get_components(id) - costs[id])
	return TRUE

/datum/faction/clockwork/proc/add_components(id, amount)
	if(!id || amount <= 0)
		return 0
	var/current = get_components(id)
	var/added = min(amount, max(0, CLOCK_POOL_BASE_CAPACITY - current))
	clockwork_stub_pool[id] = current + added
	return added

/datum/faction/clockwork/proc/register_structure(atom/S)
	return

/datum/faction/clockwork/proc/unregister_structure(atom/S)
	return

/datum/faction/clockwork/proc/register_construct(mob/M)
	return

/datum/faction/clockwork/proc/unregister_construct(mob/M)
	return

/datum/faction/clockwork/proc/count_structures(path, powered_only = FALSE)
	return 0

/datum/faction/clockwork/proc/station_cv()
	return 0

/datum/faction/clockwork/proc/tier_unlocked(tier)
	return tier <= CLOCK_TIER_DRIVER

/datum/faction/clockwork/proc/servant_cap()
	return 0

/datum/faction/clockwork/proc/construct_slots_left()
	return 0

/datum/faction/clockwork/proc/can_add_servant(mob/living/M, source)
	return "The Clockwork has not answered."

/datum/faction/clockwork/proc/offer_servitude(mob/living/M, mob/living/offerer, source)
	return FALSE

/datum/faction/clockwork/proc/add_servant(mob/living/M, source)
	return FALSE

/datum/faction/clockwork/proc/remove_servant(datum/mind/M, reason)
	return

/datum/faction/clockwork/proc/hierophant_send(mob/speaker, message)
	return

#endif

#ifndef CLOCKWORK_W10_BODIES

var/global/clockwork_ratvar_round_end_ready = FALSE

/proc/open_reebe(atom/anchor = null)
	return null

/proc/reebe_is_open()
	return FALSE

/proc/is_reebe(atom/A)
	return FALSE

/proc/get_reebe_arrival_turf()
	return null

/proc/get_clockwork_ark() as /obj/structure/clockwork/ark
	return null

#endif

#ifndef CLOCKWORK_W6_BODIES
#if !UNIT_TESTS_ENABLED

/proc/clockwork_hour_active(area/A)
	return FALSE

#endif
#endif

#ifndef CLOCKWORK_W2_BODIES

/obj/item/clockwork_slab/proc/open_hierophant(mob/living/user, duration = CLOCK_HIEROPHANT_OPEN_TIME)
	return FALSE

#endif

/obj/item/clothing/glasses/wraith_spectacles

#ifndef CLOCKWORK_W4_BODIES

/obj/item/device/mmi/posibrain/soul_vessel/proc/can_extract(mob/living/carbon/human/H, mob/living/user, bound = FALSE)
	return FALSE

/obj/item/device/mmi/posibrain/soul_vessel/proc/extract(mob/living/carbon/human/H, mob/user, bound = FALSE)
	return FALSE

/proc/open_clockwork_gateway(atom/movable/origin, atom/movable/target, invokers_count = 1)
	return null

/obj/effect/clockwork_gateway

#endif

#ifndef CLOCKWORK_W7_BODIES

/proc/clockwork_revenant_pact_count()
	return 0

/proc/clockwork_revenant_pact_limit()
	return CLOCK_REVENANT_PACT_MIN

/proc/clockwork_revenant_recital_penalty()
	return 0

/mob/living/simple_animal/hostile/clockwork/warrior_revenant/proc/bind_host(mob/living/H)
	return FALSE

#endif

#ifndef CLOCKWORK_W3_BODIES

/datum/clockwork_vanguard

/datum/clockwork_geis

#endif

#ifndef CLOCKWORK_W6_BODIES

/obj/item/device/rcd/clockwork
	var/metal = 0
	var/metal_capacity = 0

/proc/clockwork_structure_placement_reason(structure_type, atom/where)
	return null

#endif

#ifndef CLOCKWORK_W16_BODIES

/mob/proc/clockwork_growth_cap_lifted()
	return FALSE

#endif

#ifndef CLOCKWORK_W8_BODIES

/proc/clockwork_nzcrentr_manifested()
	return FALSE

/proc/clockwork_nezbere_growth_multiplier(area/A)
	return 1

#endif

#ifndef CLOCKWORK_API_BODIES

/datum/faction/clockwork
	var/list/structures = list()

#endif

#ifndef CLOCKWORK_W16_BODIES

/proc/clockwork_growth_record(area/A)
	return

/proc/clockwork_claim_setup(datum/faction/clockwork/faction)
	return

/proc/clockwork_claim_process()
	return

/proc/clockwork_claim_shutdown(datum/faction/clockwork/faction = null)
	return

#endif

#ifndef CLOCKWORK_W11_BODIES

/atom
	var/clockwork_cv_multiplier = 1

/proc/get_clockwork_religion()
	return null

/proc/get_clockwork_schism_line()
	return null

/datum/religion/proc/on_clockwork_doubt(mob/living/M, amount)

#endif

/atom/proc/clockworkify()
	return

/atom/proc/clockwork_convert()
	return clockworkify()

#ifndef CLOCKWORK_W8_BODIES

/mob/living
	var/clockwork_servant_strikes = 0

/mob/living/proc/clockwork_record_strike(mob/living/attacker)
	return FALSE

#endif

#ifndef CLOCKWORK_API_BODIES

/datum/faction/clockwork
	var/ratvar_awoken = FALSE
	var/ark_state = null
	var/ark_z = null

/datum/objective/target/clockwork_harvest
	var/list/datum/mind/targets = list()

#endif

#ifndef CLOCKWORK_W10_BODIES

/obj/structure/clockwork/ark
	var/state = null

#endif

#ifndef CLOCKWORK_API_BODIES

/obj/item/clockwork_component
	var/id = null
	var/plain_role = ""

/obj/item/clockwork_slab
	var/list/stored_components = list()

/datum/faction/clockwork/proc/count_servants()
	return 0

#endif

#ifndef CLOCKWORK_W2_BODIES

/obj/item/clockwork_slab/proc/hierophant_active()
	return FALSE

/proc/get_clockwork_claim_overlay(var/z)
	return null

/proc/clockwork_holomap_changed()
	return

#endif

#ifndef CLOCKWORK_W3_BODIES

/mob/living
	var/datum/clockwork_vanguard/clockwork_vanguard = null

#endif

#ifndef CLOCKWORK_W6_BODIES

/atom/proc/is_clockwork_dormant()
	return FALSE

/atom/proc/clockwork_awaken()
	return FALSE

/atom/proc/refresh_clockwork_cv()
	return

/obj/structure/clockwork/proc/counts_for_claim()
	return FALSE

/turf/simulated/wall/mineral/clockwork
	var/dormant = FALSE

/turf/simulated/wall/r_wall/mineral/clockwork
	var/dormant = FALSE

/turf/simulated/floor/mineral/clockwork
	var/dormant = FALSE

/obj/structure/window/reinforced/clockwork
	var/dormant = FALSE

/obj/structure/window/full/reinforced/clockwork
	var/dormant = FALSE

/obj/structure/table/reinforced/clockwork
	var/dormant = FALSE

/obj/machinery/door/airlock/clockwork
	var/dormant = FALSE

/proc/register_radio_jammer_source(atom/A)
	return

/proc/unregister_radio_jammer_source(atom/A)
	return

#endif
