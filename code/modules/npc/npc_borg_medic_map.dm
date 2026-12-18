/*
	Medic Automaton map discovery and hard virology exclusion.

	Pure type-based lookups over areas, machines, blood containers, and patients; never
	hardcodes coordinates or map names. Virology is excluded everywhere through one shared
	denylist (`/area/medical/virology*`, `/obj/machinery/disease2`, virus dishes, vials,
	antibody scanners, `VACCINE`, and infected blood).
*/

/// Area types a Medic Automaton may never enter, path through, or resolve targets inside.
/proc/npc_med_forbidden_areas()
	return list(/area/medical/virology, /area/medical/virology_break)

/// TRUE when `A` is a forbidden virology area.
/proc/npc_med_is_forbidden_area(var/area/A)
	return A && is_type_in_list(A, npc_med_forbidden_areas()) ? TRUE : FALSE

/// TRUE when a reagent holder carries a vaccine or virus-bearing blood.
/proc/npc_med_reagents_have_virus(var/datum/reagents/R)
	if(!R || !length(R.reagent_list))
		return FALSE
	if(R.has_reagent(VACCINE))
		return TRUE
	for(var/datum/reagent/RG in R.reagent_list)
		if(RG.id != BLOOD || !islist(RG.data))
			continue
		if(length(RG.data["virus2"]) || length(RG.data["viruses"]))
			return TRUE
	return FALSE

/// Hard target denylist: returns TRUE if `A` belongs to virology or carries viral material.
/proc/npc_med_is_forbidden_atom(var/atom/A)
	if(!A || A.gcDestroyed)
		return TRUE
	if(npc_med_is_forbidden_area(get_area(A)))
		return TRUE
	if(istype(A, /obj/machinery/disease2))
		return TRUE
	if(istype(A, /obj/item/weapon/virusdish))
		return TRUE
	if(istype(A, /obj/item/device/antibody_scanner))
		return TRUE
	if(istype(A, /obj/item/weapon/reagent_containers/glass/beaker/vial))
		return TRUE
	if(A.reagents && npc_med_reagents_have_virus(A.reagents))
		return TRUE
	return FALSE

/// TRUE when `A` is a non-virology medbay area.
/proc/npc_med_is_medbay_area(var/area/A)
	return A && istype(A, /area/medical) && !npc_med_is_forbidden_area(A) ? TRUE : FALSE

/// Blood compatibility check using the recipient's type and `NPC_MED_UNIVERSAL_DONOR` ("O-").
/proc/npc_med_blood_compatible(var/donor_type, var/recipient_type)
	if(!istext(donor_type) || !length(donor_type) || !istext(recipient_type) || !length(recipient_type))
		return FALSE
	return (donor_type == recipient_type || donor_type == NPC_MED_UNIVERSAL_DONOR) ? TRUE : FALSE

/// TRUE when `R` fits an IV drip, holds only blood, carries no virus, and is blood-type compatible with `H`.
/proc/npc_med_container_compatible_blood(var/obj/item/weapon/reagent_containers/R, var/mob/living/carbon/human/H)
	if(!istype(R) || !istype(H) || !H.dna || npc_med_is_forbidden_atom(R))
		return FALSE
	if(!R.fits_in_iv_drip())
		return FALSE
	if(!R.reagents || R.reagents.total_volume <= 0 || length(R.reagents.reagent_list) != 1 || !R.reagents.has_reagent(BLOOD))
		return FALSE
	for(var/datum/reagent/RG in R.reagents.reagent_list)
		if(RG.id != BLOOD || !islist(RG.data))
			return FALSE
		if(length(RG.data["virus2"]) || length(RG.data["viruses"]))
			return FALSE
		if(!npc_med_blood_compatible(RG.data["blood_type"], H.dna.b_type))
			return FALSE
	return TRUE

/// Nearest open walkable non-door floor turf inside non-virology Medbay on `z` (falling back to first free floor).
/proc/npc_med_find_home_turf(var/z)
	if(!z)
		return null
	var/list/preferred = list(/area/medical/medbay, /area/medical/sleeper, /area/medical/exam_room, /area/medical)
	var/turf/fallback = null
	for(var/area_type in preferred)
		for(var/area/A in areas)
			if(!istype(A, area_type) || npc_med_is_forbidden_area(A))
				continue
			for(var/turf/T in A.contents)
				if(T.z != z || npc_turf_has_door(T) || npc_turf_moves_objects(T) || !npc_turf_free(T))
					continue
				if(npc_open_ground(T))
					return T
				if(!fallback)
					fallback = T
	return fallback

/// Nearest powered, non-forbidden, reachable machine of `machine_type` inside non-virology Medbay on `z`.
/proc/npc_med_find_machine(var/machine_type, var/z, var/turf/from_turf = null, var/datum/npc_borg_brain/B = null, var/skip_mancrowave = TRUE)
	if(!machine_type || !z)
		return null
	var/list/candidates = list()
	for(var/obj/machinery/M in machines)
		if(!istype(M, machine_type) || M.gcDestroyed || !isturf(M.loc) || M.z != z)
			continue
		if(skip_mancrowave && istype(M, /obj/machinery/sleeper/mancrowave))
			continue
		if(M.stat & (NOPOWER|BROKEN|FORCEDISABLE))
			continue
		if(npc_med_is_forbidden_atom(M) || !npc_med_is_medbay_area(get_area(M)))
			continue
		if(B && B.memory && B.memory.is_blacklisted(M))
			continue
		var/turf/stand = npc_standable_near(get_turf(M))
		if(!stand || npc_med_is_forbidden_area(get_area(stand)))
			continue
		if(B && B.memory && B.memory.is_blacklisted(stand))
			continue
		candidates.Add(M)
	if(!length(candidates))
		return null
	if(!from_turf || !B || !B.body)
		return candidates[1]
	// Deterministic distance order before walking-path measurement of top candidates.
	var/list/ranked = list()
	for(var/obj/machinery/C in candidates)
		var/inserted = FALSE
		var/cd = get_dist(from_turf, C)
		for(var/i = 1 to length(ranked))
			var/obj/machinery/E = ranked[i]
			var/ed = get_dist(from_turf, E)
			if(cd < ed || (cd == ed && (C.y < E.y || (C.y == E.y && C.x < E.x))))
				ranked.Insert(i, C)
				inserted = TRUE
				break
		if(!inserted)
			ranked.Add(C)
	var/obj/machinery/best = null
	var/best_len = NPC_UNREACHABLE_DISTANCE
	var/limit = min(length(ranked), NPC_MED_ENDPOINT_CANDIDATES)
	for(var/i = 1 to limit)
		var/obj/machinery/M = ranked[i]
		var/turf/stand = npc_standable_near(get_turf(M))
		var/list/path = stand ? npc_find_path(B.body, stand, NPC_MED_ENDPOINT_NODES, B.body) : null
		if(length(path) && length(path) < best_len)
			best_len = length(path)
			best = M
	return best || ranked[1]

/// Nearest non-forbidden, unclaimed IV drip in non-virology Medbay on `z`.
/proc/npc_med_find_iv_drip(var/z, var/turf/near = null, var/datum/npc_borg_brain/B = null, var/mob/living/carbon/human/patient = null)
	if(!z)
		return null
	var/obj/machinery/iv_drip/best = null
	var/turf/anchor = near || (B && B.body ? get_turf(B.body) : null)
	for(var/obj/machinery/iv_drip/IV in machines)
		if(IV.gcDestroyed || !isturf(IV.loc) || IV.z != z)
			continue
		if(npc_med_is_forbidden_atom(IV) || !npc_med_is_medbay_area(get_area(IV)))
			continue
		if(IV.attached && IV.attached != patient)
			continue
		if(npc_box_taken(IV, B))
			continue
		if(B && B.memory && B.memory.is_blacklisted(IV))
			continue
		if(!npc_standable_near(get_turf(IV)))
			continue
		if(!best || (anchor && get_dist(anchor, IV) < get_dist(anchor, best)))
			best = IV
	return best

/// Nearest reachable, compatible, virus-free blood pack or beaker within `NPC_MED_BLOOD_SCAN_RADIUS`.
/proc/npc_med_find_blood_container(var/mob/living/carbon/human/H, var/turf/near, var/z, var/datum/npc_borg_brain/B = null)
	if(!istype(H) || !near || !z)
		return null
	var/obj/item/weapon/reagent_containers/best = null
	for(var/obj/item/weapon/reagent_containers/R in range(NPC_MED_BLOOD_SCAN_RADIUS, near))
		if(R.gcDestroyed || R.z != z || !isturf(R.loc))
			continue
		if(npc_box_taken(R, B))
			continue
		if(B && B.memory && B.memory.is_blacklisted(R))
			continue
		if(!npc_med_container_compatible_blood(R, H))
			continue
		if(!npc_standable_near(get_turf(R)))
			continue
		if(!best || get_dist(near, R) < get_dist(near, best))
			best = R
	return best

/// Checks whether external limb `O` is accessible under spacesuit coverage rules (`stacks/medical.dm:33-48`).
/proc/npc_med_limb_accessible(var/mob/living/carbon/human/H, var/datum/organ/external/O)
	if(!istype(H) || !istype(O) || (O.status & (ORGAN_ROBOT | ORGAN_PEG | ORGAN_DESTROYED)) || O.open)
		return FALSE
	if(O.name == LIMB_HEAD || O.display_name == LIMB_HEAD)
		if(H.head && istype(H.head, /obj/item/clothing/head/helmet/space))
			return FALSE
	else if(H.wear_suit && istype(H.wear_suit, /obj/item/clothing/suit/space))
		return FALSE
	return TRUE

/// First external limb on `H` with an unbandaged brute/cut wound.
/proc/npc_med_find_bandagable_limb(var/mob/living/carbon/human/H)
	if(!istype(H) || !length(H.organs))
		return null
	for(var/datum/organ/external/O in H.organs)
		if(!npc_med_limb_accessible(H, O))
			continue
		for(var/datum/wound/W in O.wounds)
			if(!W.internal && !W.bandaged && (W.damage_type == CUT || W.damage_type == BRUISE))
				return O
	return null

/// First external limb on `H` with an unsalved burn wound.
/proc/npc_med_find_salvable_limb(var/mob/living/carbon/human/H)
	if(!istype(H) || !length(H.organs))
		return null
	for(var/datum/organ/external/O in H.organs)
		if(!npc_med_limb_accessible(H, O))
			continue
		for(var/datum/wound/W in O.wounds)
			if(!W.internal && !W.salved && (W.damage_type == BURN))
				return O
	return null

/// First broken, unsplinted external limb on `H`.
/proc/npc_med_find_splintable_limb(var/mob/living/carbon/human/H)
	if(!istype(H) || !length(H.organs))
		return null
	for(var/datum/organ/external/O in H.organs)
		if(!npc_med_limb_accessible(H, O))
			continue
		if((O.status & ORGAN_BROKEN) && !(O.status & ORGAN_SPLINTED))
			return O
	return null

/// Total treatable damage across brute, burn, toxin, and oxygen.
/proc/npc_med_total_damage(var/mob/living/carbon/human/H)
	if(!istype(H))
		return 0
	return H.getBruteLoss() + H.getFireLoss() + H.getToxLoss() + H.getOxyLoss()

/// TRUE when `H` is alive inside non-virology Medbay (or already claimed in a machine) and needs Phase 1 care.
/proc/npc_med_human_needs_care(var/mob/living/carbon/human/H)
	if(!istype(H) || H.gcDestroyed || H.stat == DEAD)
		return FALSE
	if(npc_med_is_forbidden_area(get_area(H)))
		return FALSE
	if(H.health <= NPC_MED_CRIT_HEALTH || npc_med_total_damage(H) >= NPC_MED_TREAT_DAMAGE)
		return TRUE
	if(H.germ_level >= INFECTION_LEVEL_ONE)
		return TRUE
	if(H.vessel && H.vessel.get_reagent_amount(BLOOD) < BLOOD_VOLUME_SAFE)
		return TRUE
	if(npc_med_find_bandagable_limb(H) || npc_med_find_salvable_limb(H) || npc_med_find_splintable_limb(H))
		return TRUE
	return FALSE

/// Highest-priority unclaimed alive patient in non-virology Medbay on `z` (CRIT first, then total damage).
/proc/npc_med_find_patient(var/z, var/datum/npc_borg_brain/B = null, var/mob/living/carbon/human/current = null)
	if(!z)
		return null
	var/mob/living/carbon/human/best = null
	var/best_crit = FALSE
	var/best_dmg = -1
	for(var/mob/living/carbon/human/H in living_mob_list)
		if(H.gcDestroyed || H.z != z)
			continue
		if(!npc_med_is_medbay_area(get_area(H)) && H != current)
			continue
		if(!npc_med_human_needs_care(H))
			continue
		if(npc_box_taken(H, B))
			continue
		if(B && B.memory && B.memory.is_blacklisted(H))
			continue
		var/turf/stand = isturf(H.loc) ? npc_nearest_standable(get_turf(H), B && B.body ? get_turf(B.body) : null) : npc_standable_near(get_turf(H))
		if(!stand || npc_med_is_forbidden_area(get_area(stand)))
			continue
		var/is_crit = (H.health <= NPC_MED_CRIT_HEALTH) ? TRUE : FALSE
		var/dmg = npc_med_total_damage(H)
		if(!best || (is_crit && !best_crit) || (is_crit == best_crit && dmg > best_dmg))
			best = H
			best_crit = is_crit
			best_dmg = dmg
	return best
