// `NPC_MED_CLONE_BIOMASS` is the game's `CLONE_BIOMASS`, a define of `code/modules/medical/cloning.dm`.
#ifndef CLONE_BIOMASS
#error NPC medic: CLONE_BIOMASS is not defined here (cloning.dm must be compiled first and must not undef it)
#endif

/proc/npc_med_forbidden_areas()
	return list(/area/medical/virology, /area/medical/virology_break)

/proc/npc_med_is_forbidden_area(var/area/A)
	return A && is_type_in_list(A, npc_med_forbidden_areas()) ? TRUE : FALSE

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
	if(A.reagents && length(A.reagents.reagent_list))
		if(A.reagents.has_reagent(VACCINE))
			return TRUE
		for(var/datum/reagent/RG in A.reagents.reagent_list)
			if(RG.id != BLOOD || !islist(RG.data))
				continue
			if(length(RG.data["virus2"]) || length(RG.data["viruses"]))
				return TRUE
	return FALSE

/proc/npc_med_is_medbay_area(var/area/A)
	return A && istype(A, /area/medical) && !npc_med_is_forbidden_area(A) ? TRUE : FALSE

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
		var/donor_type = RG.data["blood_type"]
		var/recipient_type = H.dna.b_type
		if(!istext(donor_type) || !length(donor_type) || !istext(recipient_type) || !length(recipient_type))
			return FALSE
		if(donor_type != recipient_type && donor_type != NPC_MED_UNIVERSAL_DONOR)
			return FALSE
	return TRUE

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

/proc/npc_med_standable_for(var/atom/target, var/atom/from = null)
	if(!target)
		return null
	var/turf/T = get_turf(target)
	if(!T)
		return null
	if(!target.density && npc_turf_walkable(T) && !npc_med_is_forbidden_area(get_area(T)))
		return T
	var/area/target_area = get_area(T)
	var/turf/best = null
	var/best_same_area = FALSE
	for(var/dir in cardinal)
		var/turf/N = get_step(T, dir)
		if(!N || !npc_turf_walkable(N) || npc_med_is_forbidden_area(get_area(N)))
			continue
		if(!N.Adjacent(target))
			continue
		var/same_area = (get_area(N) == target_area) ? TRUE : FALSE
		if(!best || (same_area && !best_same_area) || (same_area == best_same_area && from && get_dist(from, N) < get_dist(from, best)))
			best = N
			best_same_area = same_area
	return best


var/global/list/npc_med_machine_index = null
var/global/npc_med_machine_index_stamp = null
var/global/npc_med_machine_index_time = 0

/// `all_machines` holds every pipe on the station, so it is walked once for all machine types, not once for each.
/proc/npc_med_machines()
	var/count = length(all_machines)
	var/stamp = count ? "[count]/\ref[all_machines[count]]" : "0"
	if(npc_med_machine_index && stamp == npc_med_machine_index_stamp && world.time < npc_med_machine_index_time + NPC_MED_MACHINE_CACHE_TIME)
		return npc_med_machine_index
	var/list/in_medbay = list()
	for(var/area/medical/A in areas)
		if(npc_med_is_forbidden_area(A))
			continue
		for(var/obj/machinery/M in A)
			in_medbay += M
	var/list/found = list()
	for(var/obj/machinery/sleeper/M in in_medbay)
		found += M
	for(var/obj/machinery/bodyscanner/M in in_medbay)
		found += M
	for(var/obj/machinery/chem_dispenser/M in in_medbay)
		found += M
	for(var/obj/machinery/chem_master/M in in_medbay)
		found += M
	for(var/obj/machinery/reagentgrinder/M in in_medbay)
		found += M
	for(var/obj/machinery/iv_drip/M in in_medbay)
		found += M
	for(var/obj/machinery/atmospherics/unary/cryo_cell/M in in_medbay)
		found += M
	for(var/obj/machinery/optable/M in in_medbay)
		found += M
	for(var/obj/machinery/computer/cloning/M in in_medbay)
		found += M
	npc_med_machine_index = found
	npc_med_machine_index_stamp = stamp
	npc_med_machine_index_time = world.time
	return found

/proc/npc_med_find_machine(var/machine_type, var/z, var/turf/from_turf = null, var/datum/npc_borg_brain/B = null, var/skip_mancrowave = TRUE)
	if(!machine_type || !z)
		return null
	var/list/candidates = list()
	for(var/obj/machinery/M in npc_med_machines())
		if(!istype(M, machine_type) || M.gcDestroyed || !isturf(M.loc) || M.z != z)
			continue
		if(skip_mancrowave && istype(M, /obj/machinery/sleeper/mancrowave))
			continue
		if(istype(M, /obj/machinery/chem_master))
			var/obj/machinery/chem_master/CM = M
			if(CM.condi || CM.windowtype != "chem_master")
				continue
		if(istype(M, /obj/machinery/chem_dispenser))
			var/obj/machinery/chem_dispenser/CD = M
			if(!islist(CD.dispensable_reagents) || !(OXYGEN in CD.dispensable_reagents))
				continue
		if(M.stat & (NOPOWER|BROKEN|FORCEDISABLE))
			continue
		if(npc_med_is_forbidden_atom(M) || !npc_med_is_medbay_area(get_area(M)))
			continue
		if(B && B.memory && B.memory.is_blacklisted(M))
			continue
		var/turf/stand = npc_med_standable_for(M, from_turf)
		if(!stand || npc_med_is_forbidden_area(get_area(stand)))
			continue
		if(B && B.memory && B.memory.is_blacklisted(stand))
			continue
		candidates.Add(M)
	if(!length(candidates))
		return null
	if(!from_turf || !B || !B.body)
		return candidates[1]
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
	// Walking distance refines the straight-line order only inside the unit's per-think path budget.
	var/obj/machinery/best = null
	var/best_len = NPC_UNREACHABLE_DISTANCE
	var/limit = min(length(ranked), NPC_MED_ENDPOINT_CANDIDATES)
	for(var/i = 1 to limit)
		if(length(ranked) < 2 || !B.actor || B.actor.paths_this_think >= NPC_PATHS_PER_THINK)
			break
		B.actor.paths_this_think++
		var/obj/machinery/M = ranked[i]
		var/turf/stand = npc_med_standable_for(M, from_turf)
		var/list/path = stand ? npc_find_path(B.body, stand, NPC_MED_ENDPOINT_NODES, B.body) : null
		if(length(path) && length(path) < best_len)
			best_len = length(path)
			best = M
	return best || ranked[1]

/proc/npc_med_find_blood_container(var/mob/living/carbon/human/H, var/turf/near, var/z, var/datum/npc_borg_brain/B = null)
	if(!istype(H) || !near || !z)
		return null
	var/obj/item/weapon/reagent_containers/best = null
	for(var/obj/item/weapon/reagent_containers/R in range(NPC_MED_BLOOD_SCAN_RADIUS, near))
		if(R.gcDestroyed || R.z != z || !isturf(R.loc))
			continue
		if(npc_med_is_forbidden_atom(R) || !npc_med_is_medbay_area(get_area(R)))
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

/// Mirrors the spacesuit coverage rule of the medical stacks.
/proc/npc_med_limb_accessible(var/mob/living/carbon/human/H, var/datum/organ/external/O)
	if(!istype(H) || !istype(O) || (O.status & (ORGAN_ROBOT | ORGAN_PEG | ORGAN_DESTROYED)) || O.open)
		return FALSE
	if(O.name == LIMB_HEAD || O.display_name == LIMB_HEAD)
		if(H.head && istype(H.head, /obj/item/clothing/head/helmet/space))
			return FALSE
	else if(H.wear_suit && istype(H.wear_suit, /obj/item/clothing/suit/space))
		return FALSE
	return TRUE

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

/proc/npc_med_find_splintable_limb(var/mob/living/carbon/human/H)
	if(!istype(H) || !length(H.organs))
		return null
	for(var/datum/organ/external/O in H.organs)
		if(!npc_med_limb_accessible(H, O))
			continue
		if((O.status & ORGAN_BROKEN) && !(O.status & ORGAN_SPLINTED))
			return O
	return null

/proc/npc_med_total_damage(var/mob/living/carbon/human/H)
	if(!istype(H))
		return 0
	return H.getBruteLoss() + H.getFireLoss() + H.getToxLoss() + H.getOxyLoss()

/proc/npc_med_human_needs_care(var/mob/living/carbon/human/H)
	if(!istype(H) || H.gcDestroyed || H.stat == DEAD)
		return FALSE
	if(npc_med_is_forbidden_area(get_area(H)))
		return FALSE
	if(H.health <= NPC_MED_CRIT_HEALTH || npc_med_total_damage(H) >= NPC_MED_TREAT_DAMAGE)
		return TRUE
	if(H.getCloneLoss() > NPC_MED_CRYO_CLONE_DONE)
		return TRUE
	if(H.germ_level >= INFECTION_LEVEL_ONE)
		return TRUE
	if(H.vessel && H.vessel.get_reagent_amount(BLOOD) < BLOOD_VOLUME_SAFE)
		return TRUE
	if(npc_med_find_bandagable_limb(H) || npc_med_find_salvable_limb(H) || npc_med_find_splintable_limb(H))
		return TRUE
	var/datum/organ/external/surgery_limb = npc_med_find_surgery_limb(H)
	// An open incision always needs care, awake or not: it must be closed.
	if(surgery_limb && (surgery_limb.open > 0 || npc_med_patient_anesthetized(H) || npc_med_find_splintable_limb(H)))
		return TRUE
	return FALSE

/// Somebody up and about is never put into a machine.
/proc/npc_med_patient_can_be_moved(var/mob/living/carbon/human/H)
	if(!istype(H))
		return FALSE
	if(H.stat != CONSCIOUS || H.lying || H.health <= NPC_MED_CRIT_HEALTH)
		return TRUE
	return istype(H.loc, /obj/machinery) ? TRUE : FALSE

/proc/npc_med_find_patient(var/z, var/datum/npc_borg_brain/B = null, var/mob/living/carbon/human/current = null, var/list/deferred = null, var/list/held = null)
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
		// A clone still growing in its pod is the pod's business until it steps out.
		if(istype(H.loc, /obj/machinery/cloning/clonepod))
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
		var/datum/npc_dispatcher/D = SSnpc_units ? SSnpc_units.dispatcher : null
		if(!is_crit && H != current && D && D.med_surgeon_handoff && D.active_surgeon_count(z) > 0 && D.has_active_surgery_order(H, FALSE))
			continue
		// Somebody the unit could do nothing more for a moment ago waits their turn, unless critical.
		if(!is_crit && deferred && world.time < deferred[H])
			continue
		if(held && held[H])
			continue
		var/dmg = npc_med_total_damage(H) + H.getCloneLoss()
		if(!best || (is_crit && !best_crit) || (is_crit == best_crit && dmg > best_dmg))
			best = H
			best_crit = is_crit
			best_dmg = dmg
	return best

/proc/npc_med_pill_targets()
	return list(BICARIDINE, KELOTANE, ANTI_TOXIN, TRICORDRAZINE)

var/global/list/npc_med_reactions_by_result = null

/proc/_npc_med_resolve_steps(var/reagent_id, var/units, var/list/dispensable, var/depth, var/list/visited, var/list/steps_out, var/list/catalysts_out, var/allow_catalysts = FALSE)
	if(!reagent_id || reagent_id == VACCINE || depth > NPC_MED_RECIPE_DEPTH || (reagent_id in visited))
		return FALSE
	if(reagent_id in dispensable)
		steps_out += list(list("id" = reagent_id, "amount" = units))
		return TRUE
	// Excludes heated, container-locked, cold-only and virology-related reactions.
	if(!npc_med_reactions_by_result)
		if(!chemical_reactions_list)
			var/datum/reagents/init_holder = new(1)
			qdel(init_holder)
		npc_med_reactions_by_result = list()
		for(var/key in chemical_reactions_list)
			for(var/datum/chemical_reaction/D in chemical_reactions_list[key])
				if(!D.result || D.result_amount <= 0 || D.required_temp || D.required_container || D.is_cold_recipe || D.result == VACCINE)
					continue
				if(!npc_med_reactions_by_result[D.result])
					npc_med_reactions_by_result[D.result] = list()
				if(!(D in npc_med_reactions_by_result[D.result]))
					npc_med_reactions_by_result[D.result] += D
	var/list/candidates = npc_med_reactions_by_result[reagent_id]
	if(!length(candidates))
		return FALSE
	var/list/next_visited = visited + list(reagent_id)
	for(var/datum/chemical_reaction/R in candidates)
		var/cat_ok = TRUE
		var/list/local_cats = list()
		if(length(R.required_catalysts))
			for(var/cat in R.required_catalysts)
				if(cat == VACCINE)
					cat_ok = FALSE
					break
				if(!allow_catalysts && !(cat in dispensable))
					cat_ok = FALSE
					break
				local_cats[cat] = max(local_cats[cat] || 0, R.required_catalysts[cat])
		if(!cat_ok)
			continue
		var/list/branch_steps = list()
		var/list/branch_cats = local_cats.Copy()
		var/all_ok = TRUE
		for(var/req in R.required_reagents)
			var/req_units = units * R.required_reagents[req] / R.result_amount
			if(islist(req))
				var/list/opts = req
				var/picked = FALSE
				for(var/opt in opts)
					if(opt != VACCINE && (opt in dispensable))
						branch_steps += list(list("id" = opt, "amount" = req_units))
						picked = TRUE
						break
				if(!picked)
					for(var/opt in opts)
						if(_npc_med_resolve_steps(opt, req_units, dispensable, depth + 1, next_visited, branch_steps, branch_cats, allow_catalysts))
							picked = TRUE
							break
				if(!picked)
					all_ok = FALSE
					break
			else
				if(!_npc_med_resolve_steps(req, req_units, dispensable, depth + 1, next_visited, branch_steps, branch_cats, allow_catalysts))
					all_ok = FALSE
					break
		if(all_ok)
			steps_out += branch_steps
			for(var/c in branch_cats)
				catalysts_out[c] = max(catalysts_out[c] || 0, branch_cats[c])
			return TRUE
	return FALSE

/// With `yield_unit` the batch is the largest whose yield is a whole number of that unit.
/proc/npc_med_plan_recipe(var/target_id, var/list/dispensable, var/max_volume = NPC_MED_PILL_BATCH_VOLUME, var/allow_catalysts = FALSE, var/yield_unit = 0)
	if(!target_id || !islist(dispensable) || !length(dispensable))
		return null
	var/list/raw_steps = list()
	var/list/catalysts = list()
	if(!_npc_med_resolve_steps(target_id, 1, dispensable, 0, list(), raw_steps, catalysts, allow_catalysts))
		return null
	if(!length(raw_steps))
		return null
	var/list/merged = list()
	var/unit_sum = 0
	for(var/list/S in raw_steps)
		var/id = S["id"]
		var/amt = S["amount"]
		merged[id] = (merged[id] || 0) + amt
		unit_sum += amt
	if(unit_sum <= 0)
		return null
	var/base_yield = 0
	for(var/scale = 1 to NPC_MED_RECIPE_MAX_SCALE)
		var/exact = TRUE
		for(var/id in merged)
			var/val = merged[id] * scale
			if(abs(val - round(val)) > NPC_MED_RECIPE_EPSILON)
				exact = FALSE
				break
		if(exact)
			base_yield = scale
			break
	if(!base_yield)
		return null
	var/cap = min(max_volume > 0 ? max_volume : NPC_MED_PILL_BATCH_VOLUME, NPC_MED_PILL_BATCH_VOLUME)
	var/mult = max(1, round(cap / (unit_sum * base_yield)))
	if(yield_unit > 0)
		for(var/whole = mult to 1 step -1)
			if(!((base_yield * whole) % yield_unit))
				mult = whole
				break
	var/list/steps = list()
	var/list/inputs = list()
	for(var/id in merged)
		inputs += id
		var/total = round(merged[id] * base_yield * mult)
		while(total > 0)
			var/chunk = min(total, NPC_MED_DISPENSE_AMOUNT)
			steps += list(list("id" = id, "amount" = chunk))
			total -= chunk
	return list("target" = target_id, "steps" = steps, "inputs" = inputs, "catalysts" = catalysts, "yield" = base_yield * mult)

/proc/npc_med_beaker_usable(var/obj/item/weapon/reagent_containers/glass/beaker/B)
	if(!istype(B) || B.gcDestroyed || B.w_class > NPC_MED_PILL_CONTAINER_W || !B.is_open_container())
		return FALSE
	if(npc_med_is_forbidden_atom(B))
		return FALSE
	return TRUE

/proc/npc_med_beaker_empty(var/obj/item/weapon/reagent_containers/glass/beaker/B)
	if(!npc_med_beaker_usable(B))
		return FALSE
	return (!B.reagents || !B.reagents.total_volume) ? TRUE : FALSE

/proc/npc_med_holder_only(var/datum/reagents/R, var/list/allowed)
	if(!R || !R.total_volume || !length(allowed))
		return FALSE
	for(var/datum/reagent/RG in R.reagent_list)
		if(!(RG.id in allowed))
			return FALSE
	return TRUE

/// The radius alone reaches through walls: the nearest empty beaker may be in the R&D lab next door.
/proc/npc_med_find_beaker(var/z, var/turf/near, var/datum/npc_borg_brain/B = null)
	if(!z || !near)
		return null
	var/obj/item/weapon/reagent_containers/glass/beaker/best = null
	var/best_vol = -1
	for(var/obj/item/weapon/reagent_containers/glass/beaker/BK in range(NPC_MED_BEAKER_SCAN_RADIUS, near))
		if(BK.z != z || !isturf(BK.loc) || !npc_med_beaker_empty(BK))
			continue
		if(npc_med_is_forbidden_atom(BK) || !npc_med_is_medbay_area(get_area(BK)))
			continue
		if(npc_box_taken(BK, B))
			continue
		if(B && B.memory && B.memory.is_blacklisted(BK))
			continue
		if(!npc_med_standable_for(BK, near))
			continue
		if(!best || BK.volume > best_vol || (BK.volume == best_vol && get_dist(near, BK) < get_dist(near, best)))
			best = BK
			best_vol = BK.volume
	return best

/proc/npc_med_find_pill_table(var/z, var/turf/near = null, var/datum/npc_borg_brain/B = null)
	if(!z)
		return null
	var/obj/structure/table/best = null
	var/turf/anchor = near || (B && B.body ? get_turf(B.body) : null)
	for(var/obj/structure/table/TB in range(NPC_MED_BEAKER_SCAN_RADIUS, anchor || locate(1, 1, z)))
		if(TB.gcDestroyed || !isturf(TB.loc) || TB.z != z)
			continue
		if(npc_med_is_forbidden_atom(TB) || !npc_med_is_medbay_area(get_area(TB)))
			continue
		if(!npc_med_standable_for(TB, anchor))
			continue
		if(!best || (anchor && get_dist(anchor, TB) < get_dist(anchor, best)))
			best = TB
	return best

/proc/_npc_med_tally_pill(var/obj/item/weapon/reagent_containers/pill/P, var/list/counts)
	if(!P || P.gcDestroyed || !P.reagents)
		return
	for(var/id in counts)
		if(P.reagents.has_reagent(id))
			counts[id]++

/proc/npc_med_cryo_is_cold(var/obj/machinery/atmospherics/unary/cryo_cell/C)
	if(!C || C.gcDestroyed || (C.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		return FALSE
	if(!C.node1 || !C.air_contents)
		return FALSE
	if(C.air_contents.total_moles() < NPC_MED_CRYO_MIN_MOLES)
		return FALSE
	if(C.air_contents.temperature > T0C)
		return FALSE
	return TRUE

/proc/npc_med_cryo_mix_volume(var/obj/machinery/atmospherics/unary/cryo_cell/C)
	if(!C || C.gcDestroyed || !C.beaker || C.beaker.gcDestroyed || !C.beaker.reagents)
		return 0
	return C.beaker.reagents.get_reagent_amount(CRYOXADONE) + C.beaker.reagents.get_reagent_amount(CLONEXADONE)

/proc/npc_med_find_cryo_cell(var/z, var/turf/from_turf = null, var/datum/npc_borg_brain/B = null, var/mob/living/carbon/human/patient = null)
	if(!z)
		return null
	var/obj/machinery/atmospherics/unary/cryo_cell/best = null
	var/best_has_patient = FALSE
	var/best_cold = FALSE
	var/best_plumbed = FALSE
	var/best_stocked = FALSE
	for(var/obj/machinery/atmospherics/unary/cryo_cell/C in npc_med_machines())
		if(C.gcDestroyed || !isturf(C.loc) || C.z != z)
			continue
		if(C.stat & (NOPOWER|BROKEN|FORCEDISABLE))
			continue
		if(C.panel_open && !C.on && C.occupant != patient)
			continue
		if(npc_med_is_forbidden_atom(C) || !npc_med_is_medbay_area(get_area(C)))
			continue
		if(C.occupant && C.occupant != patient)
			continue
		if(B && B.memory && B.memory.is_blacklisted(C))
			continue
		var/turf/stand = npc_med_standable_for(C, from_turf)
		if(!stand || npc_med_is_forbidden_area(get_area(stand)))
			continue
		if(B && B.memory && B.memory.is_blacklisted(stand))
			continue
		var/has_patient = (patient && C.occupant == patient) ? TRUE : FALSE
		var/is_cold = npc_med_cryo_is_cold(C)
		var/is_plumbed = C.node1 ? TRUE : FALSE
		var/is_stocked = (npc_med_cryo_mix_volume(C) >= NPC_MED_CRYO_LOW_VOLUME) ? TRUE : FALSE
		var/better = FALSE
		if(!best)
			better = TRUE
		else if(has_patient != best_has_patient)
			better = has_patient
		else if(is_cold != best_cold)
			better = is_cold
		else if(is_plumbed != best_plumbed)
			better = is_plumbed
		else if(is_stocked != best_stocked)
			better = is_stocked
		else if(from_turf)
			var/cd = get_dist(from_turf, C)
			var/bd = get_dist(from_turf, best)
			if(cd < bd || (cd == bd && (C.y < best.y || (C.y == best.y && C.x < best.x))))
				better = TRUE
		if(better)
			best = C
			best_has_patient = has_patient
			best_cold = is_cold
			best_plumbed = is_plumbed
			best_stocked = is_stocked
	return best

/proc/npc_med_find_plasma_sheet(var/z, var/turf/near, var/datum/npc_borg_brain/B = null)
	if(!z || !near)
		return null
	var/obj/item/stack/sheet/mineral/plasma/best = null
	for(var/obj/item/stack/sheet/mineral/plasma/P in range(NPC_MED_BEAKER_SCAN_RADIUS, near))
		if(P.gcDestroyed || P.z != z || !isturf(P.loc) || P.amount < 1)
			continue
		if(npc_med_is_forbidden_atom(P) || !npc_med_is_medbay_area(get_area(P)))
			continue
		if(npc_box_taken(P, B))
			continue
		if(B && B.memory && B.memory.is_blacklisted(P))
			continue
		if(!npc_med_standable_for(P, near))
			continue
		if(!best || get_dist(near, P) < get_dist(near, best))
			best = P
	return best

/proc/npc_med_find_plasma_beaker(var/z, var/turf/near, var/datum/npc_borg_brain/B = null)
	if(!z || !near)
		return null
	var/obj/item/weapon/reagent_containers/glass/beaker/best = null
	for(var/obj/item/weapon/reagent_containers/glass/beaker/BK in range(NPC_MED_BEAKER_SCAN_RADIUS, near))
		if(BK.z != z || !isturf(BK.loc) || !npc_med_beaker_usable(BK))
			continue
		if(!BK.reagents || BK.reagents.get_reagent_amount(PLASMA) < NPC_MED_CRYO_PLASMA_CATALYST)
			continue
		if(!npc_med_holder_only(BK.reagents, list(PLASMA)))
			continue
		if(npc_med_is_forbidden_atom(BK) || !npc_med_is_medbay_area(get_area(BK)))
			continue
		if(npc_box_taken(BK, B))
			continue
		if(B && B.memory && B.memory.is_blacklisted(BK))
			continue
		if(!npc_med_standable_for(BK, near))
			continue
		if(!best || get_dist(near, BK) < get_dist(near, best))
			best = BK
	return best

/proc/npc_med_on_surgery_surface(var/mob/living/carbon/human/H, var/allow_roller = FALSE)
	if(!istype(H) || H.gcDestroyed || !H.lying || !isturf(H.loc))
		return FALSE
	if(locate(/obj/machinery/optable) in H.loc)
		return TRUE
	if(locate(/obj/structure/bed/roller/surgery) in H.loc)
		return TRUE
	if(allow_roller && (locate(/obj/structure/bed/roller) in H.loc))
		return TRUE
	return FALSE

/// Mirrors the game's own check before surgery: unconscious, sleeping, or cannot feel pain.
/proc/npc_med_patient_anesthetized(var/mob/living/carbon/human/H)
	if(!istype(H) || H.gcDestroyed)
		return FALSE
	return (H.stat != CONSCIOUS || H.sleeping > 0 || !H.feels_pain()) ? TRUE : FALSE

/// Prefers a table in `/area/medical/surgery`, never one in the morgue first; a surgery roller is the fallback.
/proc/npc_med_find_optable(var/z, var/turf/from_turf = null, var/datum/npc_borg_brain/B = null, var/mob/living/carbon/human/patient = null)
	if(!z)
		return null
	var/obj/machinery/optable/best = null
	var/best_tier = 0
	for(var/obj/machinery/optable/OT in npc_med_machines())
		if(OT.gcDestroyed || !isturf(OT.loc) || OT.z != z)
			continue
		if(OT.stat & (BROKEN|FORCEDISABLE))
			continue
		if(npc_med_is_forbidden_atom(OT) || !npc_med_is_medbay_area(get_area(OT)))
			continue
		if(B && B.memory && B.memory.is_blacklisted(OT))
			continue
		var/mob/living/carbon/human/occ = locate(/mob/living/carbon/human) in OT.loc
		if(occ && occ != patient)
			continue
		var/turf/stand = npc_med_standable_for(OT, from_turf)
		if(!stand || npc_med_is_forbidden_area(get_area(stand)))
			continue
		if(B && B.memory && B.memory.is_blacklisted(stand))
			continue
		var/area/A = get_area(OT)
		var/tier = istype(A, /area/medical/surgery) ? NPC_MED_OPTABLE_TIER_SURGERY : (!istype(A, /area/medical/morgue) ? NPC_MED_OPTABLE_TIER_WARD : NPC_MED_OPTABLE_TIER_MORGUE)
		var/better = FALSE
		if(!best || tier > best_tier)
			better = TRUE
		else if(tier == best_tier && from_turf)
			var/cd = get_dist(from_turf, OT)
			var/bd = get_dist(from_turf, best)
			if(cd < bd || (cd == bd && (OT.y < best.y || (OT.y == best.y && OT.x < best.x))))
				better = TRUE
		if(better)
			best = OT
			best_tier = tier
	if(best)
		return best

	var/obj/structure/bed/roller/surgery/best_bed = null
	var/turf/anchor = from_turf || (B && B.body ? get_turf(B.body) : null)
	for(var/obj/structure/bed/roller/surgery/SB in range(NPC_MED_IV_SCAN_RADIUS, anchor || locate(1, 1, z)))
		if(SB.gcDestroyed || !isturf(SB.loc) || SB.z != z)
			continue
		if(npc_med_is_forbidden_atom(SB) || !npc_med_is_medbay_area(get_area(SB)))
			continue
		if(B && B.memory && B.memory.is_blacklisted(SB))
			continue
		var/mob/living/carbon/human/occ = locate(/mob/living/carbon/human) in SB.loc
		if(occ && occ != patient)
			continue
		if(!npc_med_standable_for(SB, anchor))
			continue
		if(!best_bed || (anchor && get_dist(anchor, SB) < get_dist(anchor, best_bed)))
			best_bed = SB
	return best_bed

/proc/npc_med_limb_has_damaged_organ(var/datum/organ/external/O)
	if(!istype(O) || !length(O.internal_organs))
		return FALSE
	for(var/datum/organ/internal/I in O.internal_organs)
		if(!I || I.robotic >= NPC_MED_SURGERY_ROBOTIC_ORG_THRESHOLD)
			continue
		if(I.damage > 0)
			return TRUE
		if(istype(I, /datum/organ/internal/brain))
			var/datum/organ/internal/brain/BR = I
			for(var/dmg_key in BR.specific_damages)
				if(BR.specific_damages[dmg_key] > 0)
					return TRUE
	return FALSE

/proc/npc_med_limb_has_internal_bleed(var/datum/organ/external/O)
	if(!istype(O) || !length(O.wounds))
		return FALSE
	for(var/datum/wound/W in O.wounds)
		if(W && W.internal)
			return TRUE
	return FALSE

/proc/npc_med_limb_has_embedded(var/datum/organ/external/O)
	if(!istype(O))
		return FALSE
	if(O.hidden && !istype(O.hidden, /obj/item/weapon/implant))
		return TRUE
	for(var/obj/item/I in O.implants)
		if(I && !istype(I, /obj/item/weapon/implant))
			return TRUE
	return FALSE

/proc/npc_med_limb_needs_surgery(var/mob/living/carbon/human/H, var/datum/organ/external/O)
	if(!istype(H) || !istype(O) || (O.status & (ORGAN_ROBOT | ORGAN_PEG | ORGAN_DESTROYED)))
		return FALSE
	if(O.name == LIMB_HEAD || O.display_name == LIMB_HEAD)
		if(H.head && istype(H.head, /obj/item/clothing/head/helmet/space))
			return FALSE
	else if(H.wear_suit && istype(H.wear_suit, /obj/item/clothing/suit/space))
		return FALSE
	if(O.open > 0 || O.stage > 0 || (O.status & ORGAN_BROKEN))
		return TRUE
	if(O.name == LIMB_CHEST && (locate(/obj/item/alien_embryo) in H))
		return TRUE
	if(npc_med_limb_has_damaged_organ(O) || npc_med_limb_has_internal_bleed(O) || npc_med_limb_has_embedded(O))
		return TRUE
	return FALSE

/proc/npc_med_find_surgery_limb(var/mob/living/carbon/human/H)
	if(!istype(H) || !length(H.organs))
		return null
	var/datum/organ/external/best = null
	var/best_prio = 0
	for(var/datum/organ/external/O in H.organs)
		if(!npc_med_limb_needs_surgery(H, O))
			continue
		var/prio = NPC_MED_SURGERY_PRIO_OTHER
		if(O.open > 0)
			prio = NPC_MED_SURGERY_PRIO_OPEN
		else if(npc_med_limb_has_internal_bleed(O))
			prio = NPC_MED_SURGERY_PRIO_BLEED
		else if(npc_med_limb_has_damaged_organ(O))
			prio = NPC_MED_SURGERY_PRIO_ORGAN
		else if(O.status & ORGAN_BROKEN)
			prio = NPC_MED_SURGERY_PRIO_BONE
		if(!best || prio > best_prio)
			best = O
			best_prio = prio
	return best

/proc/npc_med_limb_surgery_sig(var/mob/living/carbon/human/H, var/zone_name)
	if(!istype(H) || !zone_name)
		return ""
	var/datum/organ/external/O = H.get_organ(zone_name)
	if(!O)
		return ""
	var/has_int_dmg = npc_med_limb_has_damaged_organ(O) ? TRUE : FALSE
	var/int_wounds = 0
	for(var/datum/wound/W in O.wounds)
		if(W && W.internal)
			int_wounds++
	var/emb = length(O.implants)
	if(O.hidden)
		emb++
	var/has_embryo = (O.name == LIMB_CHEST && (locate(/obj/item/alien_embryo) in H)) ? TRUE : FALSE
	var/int_count = length(O.internal_organs)
	var/int_cut = 0
	for(var/datum/organ/internal/I in O.internal_organs)
		if(I && (I.status & ORGAN_CUT_AWAY))
			int_cut++
	var/datum/organ/internal/brain/sponge = H.internal_organs_by_name["brain"]
	var/brain_dmg = sponge ? sponge.damage : 0
	return "[O.open]|[O.stage]|[!!(O.status & ORGAN_BROKEN)]|[!!(O.status & (ORGAN_CUT_AWAY|ORGAN_ATTACHABLE|ORGAN_DESTROYED))]|[has_int_dmg]|[int_wounds]|[emb]|[O.cavity]|[has_embryo]|[brain_dmg]|[H.gender]|[H.op_stage.eyes]|[H.op_stage.face]|[H.op_stage.genitals]|[int_count]|[int_cut]"

/proc/npc_med_limb_is_bleeding(var/mob/living/carbon/human/H, var/zone_name)
	if(!istype(H) || !zone_name)
		return FALSE
	var/datum/organ/external/O = H.get_organ(zone_name)
	return (O && (O.status & ORGAN_BLEEDING)) ? TRUE : FALSE

/proc/_npc_med_pick_step_in_types(var/mob/living/silicon/robot/U, var/mob/living/carbon/human/H, var/zone_name, var/list/allowed_types, var/surgery_organ = null)
	if(!U || !U.module || !length(U.module.modules) || !H || !zone_name || !length(allowed_types))
		return null
	var/mob/living/silicon/robot/npc_unit/npc_u = istype(U, /mob/living/silicon/robot/npc_unit) ? U : null
	var/prev_organ = npc_u ? npc_u.pending_surgery_organ : null
	if(surgery_organ && npc_u)
		npc_u.pending_surgery_organ = surgery_organ
	var/list/picked = null
	for(var/datum/surgery_step/S in surgery_steps)
		if(!is_type_in_list(S, allowed_types))
			continue
		if(!S.is_valid_mutantrace(H) || (H in S.doing_surgery))
			continue
		var/obj/item/best_tool = null
		var/best_qual = 0
		for(var/obj/item/T in U.module.modules)
			if(!istype(T) || T.gcDestroyed)
				continue
			var/obj/item/eff = T
			if(isgripper(T))
				var/obj/item/weapon/gripper/G = T
				if(!G.wrapped || G.wrapped.loc != G)
					continue
				eff = G.wrapped
			if(istype(eff, /obj/item/stack))
				var/obj/item/stack/ST = eff
				if(ST.amount <= 0)
					continue
			var/qual = S.tool_quality(eff, U)
			if(qual <= best_qual)
				continue
			if(S.can_use(U, H, zone_name, eff) <= 0)
				continue
			// Match the first safe step `do_surgery()` would pick for `(eff, zone_name)`.
			var/datum/surgery_step/first_safe = null
			for(var/datum/surgery_step/C in surgery_steps)
				if(!surgery_organ && (istype(C, /datum/surgery_step/internal/detatch_organ) || istype(C, /datum/surgery_step/internal/remove_organ) || istype(C, /datum/surgery_step/internal/attach_organ)))
					continue
				if(!C.tool_quality(eff, U))
					continue
				if(C.can_use(U, H, zone_name, eff) > 0 && C.is_valid_mutantrace(H) && !(H in C.doing_surgery))
					first_safe = C
					break
			if(first_safe != S)
				continue
			best_tool = T
			best_qual = qual
		if(best_tool)
			picked = list("step" = S, "tool" = best_tool, "zone" = zone_name, "organ" = surgery_organ)
			break
	if(surgery_organ && npc_u)
		npc_u.pending_surgery_organ = prev_organ
	return picked

/proc/npc_med_plan_surgery_step(var/mob/living/silicon/robot/U, var/mob/living/carbon/human/H, var/zone_name, var/closing_only = FALSE)
	if(!istype(U) || !istype(H) || !zone_name)
		return null
	var/datum/organ/external/O = H.get_organ(zone_name)
	if(!O || (O.status & (ORGAN_ROBOT | ORGAN_PEG | ORGAN_DESTROYED)))
		return null

	var/has_organ_dmg = npc_med_limb_has_damaged_organ(O)
	var/has_embedded = npc_med_limb_has_embedded(O)
	var/has_bleed = npc_med_limb_has_internal_bleed(O)
	var/has_embryo = (O.name == LIMB_CHEST && (locate(/obj/item/alien_embryo) in H)) ? TRUE : FALSE
	var/need_deep = (!closing_only && (has_organ_dmg || has_embedded || has_embryo)) ? TRUE : FALSE
	var/need_mid = (!closing_only && (need_deep || has_bleed || (O.status & ORGAN_BROKEN) || O.stage > 0 || O.cavity)) ? TRUE : FALSE
	var/need_open = need_deep ? (O.encased ? NPC_MED_SURGERY_OPEN_ENCASED : NPC_MED_SURGERY_OPEN_RETRACTED) : (need_mid ? NPC_MED_SURGERY_OPEN_RETRACTED : 0)

	if(need_mid)
		var/list/repair_types = list(
			/datum/surgery_step/brain/hematoma,
			/datum/surgery_step/brain/bone_chips,
			/datum/surgery_step/internal/remove_embryo,
			/datum/surgery_step/internal/fix_organ,
			/datum/surgery_step/fix_vein,
			/datum/surgery_step/glue_bone,
			/datum/surgery_step/set_bone,
			/datum/surgery_step/mend_skull,
			/datum/surgery_step/finish_bone,
			/datum/surgery_step/bone_mender,
		)
		if(has_embedded)
			repair_types += /datum/surgery_step/cavity/implant_removal
		if(O.cavity)
			repair_types += /datum/surgery_step/cavity/close_space
		var/list/picked = _npc_med_pick_step_in_types(U, H, zone_name, repair_types)
		if(picked)
			return picked

	if(need_mid && O.open > 0 && (O.status & ORGAN_BLEEDING))
		var/list/clamp = _npc_med_pick_step_in_types(U, H, zone_name, list(/datum/surgery_step/generic/clamp_bleeders))
		if(clamp)
			return clamp

	if(need_mid && O.open < need_open)
		var/list/open_types = list(
			/datum/surgery_step/generic/incision_manager,
			/datum/surgery_step/generic/cut_with_laser,
			/datum/surgery_step/generic/cut_open,
			/datum/surgery_step/generic/retract_skin,
			/datum/surgery_step/open_encased/saw,
			/datum/surgery_step/open_encased/retract,
		)
		var/list/open_pick = _npc_med_pick_step_in_types(U, H, zone_name, open_types)
		if(open_pick)
			return open_pick

	if((!need_mid || closing_only) && O.open > 0)
		var/list/close_types = list(
			/datum/surgery_step/open_encased/close,
			/datum/surgery_step/open_encased/mend,
			/datum/surgery_step/generic/cauterize,
		)
		return _npc_med_pick_step_in_types(U, H, zone_name, close_types)

	return null

/// Read-only mirror of the cloning console's scan checks.
/proc/npc_med_corpse_clonable_state(var/mob/living/carbon/human/H)
	if(!istype(H) || H.gcDestroyed || H.stat != DEAD || !H.dna || ismanifested(H))
		return NPC_MED_CORPSE_INELIGIBLE
	if(!H.has_brain() || !H.mind || H.mind.suiciding || (M_NOCLONE in H.mutations))
		return NPC_MED_CORPSE_INELIGIBLE
	if(!H.client || !H.ckey)
		return NPC_MED_CORPSE_NO_CLIENT
	return NPC_MED_CORPSE_READY

/// Read-only mirror of the first refusals of `clonepod/growclone`.
/proc/npc_med_record_clonable(var/datum/dna2/record/R, var/mob/living/carbon/human/corpse)
	if(!istype(R) || !R.ckey || !istype(corpse) || corpse.gcDestroyed || corpse.stat != DEAD)
		return FALSE
	var/datum/mind/clonemind = locate(R.mind)
	if(!istype(clonemind) || clonemind != corpse.mind)
		return FALSE
	if(clonemind.current && clonemind.current.stat != DEAD)
		return FALSE
	return TRUE

/proc/npc_med_find_cloning_console(var/z, var/turf/from_turf = null, var/datum/npc_borg_brain/B = null)
	if(!z)
		return null
	var/obj/machinery/computer/cloning/best = null
	var/best_linked = FALSE
	for(var/obj/machinery/computer/cloning/C in npc_med_machines())
		if(C.gcDestroyed || !isturf(C.loc) || C.z != z)
			continue
		if(C.stat & (NOPOWER|BROKEN|FORCEDISABLE))
			continue
		if(npc_med_is_forbidden_atom(C) || !npc_med_is_medbay_area(get_area(C)))
			continue
		if(B && B.memory && B.memory.is_blacklisted(C))
			continue
		var/turf/stand = npc_med_standable_for(C, from_turf)
		if(!stand || npc_med_is_forbidden_area(get_area(stand)))
			continue
		if(B && B.memory && B.memory.is_blacklisted(stand))
			continue
		if(!length(C.scanners) || !length(C.pods))
			C.updatemodules()
		var/linked = (length(C.scanners) > 0 && length(C.pods) > 0) ? TRUE : FALSE
		var/better = FALSE
		if(!best || (linked && !best_linked))
			better = TRUE
		else if(linked == best_linked && from_turf)
			var/cd = get_dist(from_turf, C)
			var/bd = get_dist(from_turf, best)
			if(cd < bd || (cd == bd && (C.y < best.y || (C.y == best.y && C.x < best.x))))
				better = TRUE
		if(better)
			best = C
			best_linked = linked
	return best

/proc/npc_med_find_clone_scanner(var/obj/machinery/computer/cloning/C, var/mob/living/carbon/human/corpse = null)
	if(!istype(C) || C.gcDestroyed)
		return null
	if(!length(C.scanners))
		C.updatemodules()
	for(var/obj/machinery/dna_scannernew/S in C.scanners)
		if(!S || S.gcDestroyed || !isturf(S.loc) || (S.stat & (NOPOWER|BROKEN|FORCEDISABLE)))
			continue
		if(npc_med_is_forbidden_atom(S) || !npc_med_is_medbay_area(get_area(S)))
			continue
		if(S.occupant && S.occupant != corpse)
			continue
		if(!npc_med_standable_for(S))
			continue
		return S
	return null

/proc/npc_med_find_clone_pod(var/obj/machinery/computer/cloning/C, var/require_biomass = FALSE, var/require_empty = FALSE)
	if(!istype(C) || C.gcDestroyed)
		return null
	if(!length(C.pods))
		C.updatemodules()
	for(var/obj/machinery/cloning/clonepod/P in C.pods)
		if(!P || P.gcDestroyed || !isturf(P.loc) || (P.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || P.mess)
			continue
		if(!C.canLink(P) || npc_med_is_forbidden_atom(P))
			continue
		if(require_empty && (length(P.occupants) > 0 || P.working))
			continue
		if(require_biomass && P.biomass < NPC_MED_CLONE_BIOMASS)
			continue
		return P
	return null

/proc/npc_med_find_active_clone_pod(var/obj/machinery/computer/cloning/C, var/list/exclude = null)
	if(!istype(C) || C.gcDestroyed)
		return null
	for(var/obj/machinery/cloning/clonepod/P in C.pods)
		if(!P || P.gcDestroyed || npc_med_is_forbidden_atom(P) || (exclude && exclude[P]))
			continue
		if(length(P.occupants) > 0 || P.working)
			return P
	return null

/// A tile beside the morgue that is NOT the one its tray slides onto.
/proc/npc_med_morgue_stand_turf(var/obj/structure/morgue/M, var/atom/from = null)
	if(!istype(M) || M.gcDestroyed)
		return null
	var/turf/T = get_turf(M)
	if(!T)
		return null
	var/turf/tray_turf = get_step(M, M.dir)
	var/area/morgue_area = get_area(T)
	var/turf/best = null
	var/best_same_area = FALSE
	var/best_straight = FALSE
	for(var/dir in alldirs)
		var/turf/N = get_step(T, dir)
		if(!N || N == tray_turf || !npc_turf_walkable(N) || npc_med_is_forbidden_area(get_area(N)))
			continue
		if(!N.Adjacent(M))
			continue
		var/same_area = (get_area(N) == morgue_area) ? TRUE : FALSE
		var/straight = (dir in cardinal) ? TRUE : FALSE
		var/better = FALSE
		if(!best)
			better = TRUE
		else if(same_area != best_same_area)
			better = same_area
		else if(straight != best_straight)
			better = straight
		else if(from && get_dist(from, N) < get_dist(from, best))
			better = TRUE
		if(better)
			best = N
			best_same_area = same_area
			best_straight = straight
	return best

/proc/npc_med_corpse_in_use(var/mob/living/carbon/human/H, var/mob/own_body = null)
	if(!istype(H))
		return FALSE
	if(H.pulledby && H.pulledby != own_body)
		return TRUE
	if(H.locked_to)
		return TRUE
	if(isturf(H.loc) && ((locate(/obj/machinery/optable) in H.loc) || (locate(/obj/structure/bed/roller/surgery) in H.loc)))
		return TRUE
	for(var/datum/organ/external/O in H.organs)
		if(O.open > 0)
			return TRUE
	return FALSE

/proc/npc_med_find_corpse(var/z, var/datum/npc_borg_brain/B = null, var/mob/living/carbon/human/current = null, var/obj/machinery/dna_scannernew/scanner = null)
	if(!z)
		return null
	var/mob/living/carbon/human/best = null
	var/best_prio = 0
	for(var/mob/living/carbon/human/H in dead_mob_list)
		if(!H || H.gcDestroyed || H.z != z || H.stat != DEAD)
			continue
		if(istype(H.loc, /obj/structure/morgue))
			continue
		var/in_our_scanner = (scanner && H.loc == scanner) ? TRUE : FALSE
		if(!isturf(H.loc) && !in_our_scanner)
			continue
		if(npc_med_corpse_in_use(H, B ? B.body : null))
			continue
		if(!npc_med_is_medbay_area(get_area(H)) && H != current)
			continue
		if(npc_box_taken(H, B))
			continue
		if(B && B.memory && B.memory.is_blacklisted(H))
			continue
		var/turf/stand = isturf(H.loc) ? npc_nearest_standable(get_turf(H), B && B.body ? get_turf(B.body) : null) : npc_med_standable_for(H.loc)
		if(!stand || npc_med_is_forbidden_area(get_area(stand)))
			continue
		var/cstate = npc_med_corpse_clonable_state(H)
		var/prio = (cstate == NPC_MED_CORPSE_READY) ? NPC_MED_CORPSE_PRIO_READY : ((cstate == NPC_MED_CORPSE_NO_CLIENT) ? NPC_MED_CORPSE_PRIO_NO_CLIENT : NPC_MED_CORPSE_PRIO_OTHER)
		if(!best || prio > best_prio)
			best = H
			best_prio = prio
	return best

/proc/npc_med_stow_roller_bed(var/datum/npc_borg_brain/brain, var/obj/structure/bed/roller/bed, var/mob/allowed_occupant = null)
	if(!brain || !brain.body || !brain.actor || !bed || bed.gcDestroyed || !isturf(bed.loc) || bed.z != brain.body.z)
		npc_release_box(bed, brain)
		return TRUE
	var/mob/living/silicon/robot/npc_unit/body = brain.body
	var/list/occ = bed.get_locked(bed.mob_lock_type)
	if(length(occ) && !(length(occ) == 1 && occ[1] == allowed_occupant))
		npc_release_box(bed, brain)
		return TRUE
	var/obj/item/robot_rack/bed/rack = brain.actor.module_item(/obj/item/robot_rack/bed)
	if(!rack || length(rack.held) >= rack.capacity)
		npc_release_box(bed, brain)
		return TRUE
	if(!body.Adjacent(bed))
		if(body.pulling == bed)
			brain.actor.api_release()
		if(!brain.actor.api_walk_beside(bed, NPC_ROUTE_WALK) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
			if(brain.memory)
				brain.memory.note_unreachable(bed)
			npc_release_box(bed, brain)
			return TRUE
		return FALSE
	if(body.pulling == bed)
		brain.actor.api_release()
	if(body.attack_delayer.blocked())
		return FALSE
	if(brain.actor.hold_module(rack))
		brain.actor.api_use_with(rack, bed)
	if(bed.gcDestroyed || bed.loc == rack)
		npc_release_box(bed, brain)
		return TRUE
	if(brain.memory)
		brain.memory.note_unreachable(bed)
	npc_release_box(bed, brain)
	return TRUE

/// Picks up a folded or unused roller bed in Medbay into the bed rack; TRUE while it is busy doing so.
/proc/npc_med_restock_roller_bed(var/datum/npc_borg_brain/brain, var/list/bed_state = null)
	if(!brain || !brain.body || !brain.actor)
		return FALSE
	var/mob/living/silicon/robot/npc_unit/body = brain.body
	var/obj/item/robot_rack/bed/rack = brain.actor.module_item(/obj/item/robot_rack/bed)
	if(!rack || length(rack.held) >= rack.capacity)
		return FALSE
	if(islist(bed_state) && bed_state["scan_at"] && world.time < bed_state["scan_at"])
		return FALSE
	var/turf/anchor = get_turf(body)
	var/obj/best = null
	var/best_prio = 0
	var/best_dist = INFINITY
	for(var/obj/structure/bed/roller/RB in anchor)
		if(npc_med_roller_bed_free(RB, brain))
			best = RB
			break
	if(!best)
		for(var/area/medical/A in areas)
			if(npc_med_is_forbidden_area(A))
				continue
			for(var/obj/structure/bed/roller/RB in A)
				if(!npc_med_roller_bed_free(RB, brain))
					continue
				var/turf/stand = npc_med_standable_for(RB, anchor)
				if(!stand || (brain.memory && brain.memory.is_blacklisted(stand)))
					continue
				var/prio = (istype(RB, /obj/structure/bed/roller/borg) || istype(RB, /obj/structure/bed/roller/surgery/borg/syndie)) ? NPC_MED_BED_PRIO_BORG : (istype(RB, /obj/structure/bed/roller/surgery) ? NPC_MED_BED_PRIO_SURGERY : NPC_MED_BED_PRIO_ROLLER)
				var/d = get_dist(anchor, RB)
				if(!best || prio > best_prio || (prio == best_prio && d < best_dist))
					best = RB
					best_prio = prio
					best_dist = d
			for(var/obj/item/roller/FR in A)
				if(FR.gcDestroyed || !isturf(FR.loc) || FR.z != body.z || npc_med_is_forbidden_atom(FR))
					continue
				if((FR.pulledby && FR.pulledby != body) || npc_box_taken(FR, brain) || (brain.memory && brain.memory.is_blacklisted(FR)))
					continue
				var/turf/stand_f = npc_med_standable_for(FR, anchor)
				if(!stand_f || (brain.memory && brain.memory.is_blacklisted(stand_f)))
					continue
				var/prio_f = istype(FR, /obj/item/roller/borg) ? NPC_MED_BED_PRIO_BORG : (istype(FR, /obj/item/roller/surgery) ? NPC_MED_BED_PRIO_SURGERY : NPC_MED_BED_PRIO_ROLLER)
				var/d_f = get_dist(anchor, FR)
				if(!best || prio_f > best_prio || (prio_f == best_prio && d_f < best_dist))
					best = FR
					best_prio = prio_f
					best_dist = d_f
	if(!best)
		if(islist(bed_state))
			bed_state["scan_at"] = world.time + NPC_MED_SCAN_INTERVAL
		return FALSE
	if(islist(bed_state))
		bed_state["scan_at"] = 0
	if(!body.Adjacent(best))
		if(body.pulling && body.pulling != best)
			brain.actor.api_release()
		if(!brain.actor.api_walk_beside(best, NPC_ROUTE_WALK) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
			if(brain.memory)
				brain.memory.note_unreachable(best)
			return FALSE
		return TRUE
	if(body.pulling == best)
		brain.actor.api_release()
	if(body.attack_delayer.blocked())
		return TRUE
	if(brain.actor.hold_module(rack))
		brain.actor.api_use_with(rack, best)
	if(!best.gcDestroyed && best.loc != rack && brain.memory)
		brain.memory.note_unreachable(best)
	return TRUE

/proc/npc_med_roller_bed_free(var/obj/structure/bed/roller/RB, var/datum/npc_borg_brain/brain)
	if(RB.gcDestroyed || !isturf(RB.loc) || RB.z != brain.body.z || npc_med_is_forbidden_atom(RB))
		return FALSE
	if(RB.is_locking(RB.mob_lock_type) || RB.is_locking(RB.iv_lock_type))
		return FALSE
	if((RB.pulledby && RB.pulledby != brain.body) || npc_box_taken(RB, brain) || (brain.memory && brain.memory.is_blacklisted(RB)))
		return FALSE
	for(var/mob/living/M in RB.loc)
		if(M != brain.body)
			return FALSE
	return TRUE

/proc/npc_med_load_onto_roller_bed(var/datum/npc_borg_brain/brain, var/mob/living/carbon/human/target, var/obj/structure/bed/roller/bed, var/purpose = NPC_ROUTE_WALK)
	if(!brain || !brain.body || !brain.actor || !istype(target) || !istype(bed) || bed.gcDestroyed)
		return NPC_MED_MOVE_FAILED
	var/mob/living/silicon/robot/npc_unit/body = brain.body
	var/turf/bed_t = get_turf(bed)
	if(!bed_t)
		return NPC_MED_MOVE_FAILED
	if(get_turf(target) == bed_t)
		if(body.pulling == target)
			brain.actor.api_release()
		if(!body.Adjacent(bed))
			if(!brain.actor.api_walk_beside(bed, purpose) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
				return NPC_MED_MOVE_FAILED
			return NPC_MED_MOVE_WORKING
		brain.actor.api_drag_into(bed, target)
		return (target.locked_to == bed) ? NPC_MED_MOVE_DELIVERED : NPC_MED_MOVE_WORKING
	if(get_dist(target, bed_t) == 1 && body.Adjacent(target) && body.Adjacent(bed_t) && (get_turf(body) != bed_t || !target.density))
		if(brain.actor.api_drag(target, bed_t))
			return NPC_MED_MOVE_WORKING
	if(!body.Adjacent(target))
		if(body.pulling == target)
			brain.actor.api_release()
		if(!brain.actor.api_walk_beside(target, purpose) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
			return NPC_MED_MOVE_FAILED
		return NPC_MED_MOVE_WORKING
	if(body.pulling != target && !brain.actor.api_pull(target))
		return NPC_MED_MOVE_FAILED
	if(get_turf(body) != bed_t)
		if(!brain.actor.api_walk_to(bed_t, FALSE, FALSE, purpose) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
			return NPC_MED_MOVE_FAILED
		return NPC_MED_MOVE_WORKING
	// Prefer a step out of reach of target so the move drags them onto bed_t instead of ping-ponging beside them.
	for(var/turf/step_t in orange(1, bed_t))
		if(get_dist(step_t, target) <= 1 || !npc_turf_free(step_t) || !npc_med_is_medbay_area(get_area(step_t)) || npc_med_is_forbidden_atom(step_t))
			continue
		if(brain.actor.api_step(step_t))
			return NPC_MED_MOVE_WORKING
	for(var/turf/step_f in orange(1, bed_t))
		if(step_f == get_turf(target) || !npc_turf_free(step_f) || !npc_med_is_medbay_area(get_area(step_f)) || npc_med_is_forbidden_atom(step_f))
			continue
		if(brain.actor.api_step(step_f))
			return NPC_MED_MOVE_WORKING
	return NPC_MED_MOVE_WORKING

/proc/npc_med_move_patient_to(var/datum/npc_borg_brain/brain, var/mob/living/carbon/human/target, var/atom/dest, var/list/bed_state, var/purpose = NPC_ROUTE_WALK)
	if(!brain || !brain.body || !brain.actor || !istype(target) || !dest || !islist(bed_state))
		return NPC_MED_MOVE_FAILED
	var/mob/living/silicon/robot/npc_unit/body = brain.body
	var/obj/structure/bed/roller/bed = bed_state["bed"]
	if(bed && (bed.gcDestroyed || !isturf(bed.loc) || bed.z != body.z))
		npc_release_box(bed, brain)
		bed = null
		bed_state["bed"] = null
		bed_state["patient"] = null
		bed_state["scan_at"] = 0
	if(bed)
		var/list/b_occ = bed.get_locked(bed.mob_lock_type)
		if(length(b_occ) && !(length(b_occ) == 1 && b_occ[1] == target))
			npc_release_box(bed, brain)
			bed = null
			bed_state["bed"] = null
			bed_state["patient"] = null
	if(istype(target.locked_to, /obj/structure/bed/roller))
		bed = target.locked_to
	if(bed && target.locked_to == bed)
		if(!body.Adjacent(bed))
			if(body.pulling == bed)
				brain.actor.api_release()
			if(!brain.actor.api_walk_beside(bed, purpose) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
				return NPC_MED_MOVE_FAILED
			return NPC_MED_MOVE_WORKING
		if(!body.Adjacent(dest))
			if(body.pulling && body.pulling != bed)
				brain.actor.api_release()
			if(body.pulling != bed && !brain.actor.api_pull(bed))
				return NPC_MED_MOVE_FAILED
			if(!brain.actor.api_walk_beside(dest, purpose) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
				return NPC_MED_MOVE_FAILED
			return NPC_MED_MOVE_WORKING
		if(body.pulling == bed)
			brain.actor.api_release()
		// `m_tray/MouseDropTo` does not unlock a roller-buckled mob.
		if(istype(dest, /obj/structure/m_tray))
			brain.actor.api_click_empty(bed)
			return NPC_MED_MOVE_WORKING
		return brain.actor.api_drag_into(dest, target) ? NPC_MED_MOVE_DELIVERED : NPC_MED_MOVE_FAILED
	if(body.Adjacent(target) && body.Adjacent(dest))
		if(body.pulling)
			brain.actor.api_release()
		return brain.actor.api_drag_into(dest, target) ? NPC_MED_MOVE_DELIVERED : NPC_MED_MOVE_FAILED
	var/obj/item/robot_rack/bed/rack = brain.actor.module_item(/obj/item/robot_rack/bed)
	if(bed || (rack && length(rack.held) > 0))
		if(!bed)
			var/turf/target_t = get_turf(target)
			if(target_t && npc_turf_free(target_t) && !body.area_is_forbidden(target_t))
				if(get_dist(body, target_t) > 1)
					if(body.pulling)
						brain.actor.api_release()
					if(!brain.actor.api_walk_beside(target, purpose) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
						return NPC_MED_MOVE_FAILED
					return NPC_MED_MOVE_WORKING
				if(get_turf(body) != target_t)
					if(body.pulling)
						brain.actor.api_release()
					if(!brain.actor.api_walk_to(target_t, FALSE, FALSE, purpose) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
						return NPC_MED_MOVE_FAILED
					return NPC_MED_MOVE_WORKING
				var/obj/structure/bed/roller/candidate = rack.held[length(rack.held)]
				if(brain.actor.hold_module(rack))
					brain.actor.api_use_in_hand(rack)
				if(candidate && isturf(candidate.loc))
					npc_claim_box(candidate, brain)
					bed_state["bed"] = candidate
					bed_state["patient"] = target
				return NPC_MED_MOVE_WORKING
			if(!body.Adjacent(target))
				if(body.pulling == target)
					brain.actor.api_release()
				if(!brain.actor.api_walk_beside(target, purpose) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
					return NPC_MED_MOVE_FAILED
				return NPC_MED_MOVE_WORKING
			var/turf/drop_t = get_turf(body)
			if(drop_t && npc_med_is_medbay_area(get_area(drop_t)) && !npc_med_is_forbidden_atom(drop_t))
				var/obj/structure/bed/roller/candidate2 = rack.held[length(rack.held)]
				if(brain.actor.hold_module(rack))
					brain.actor.api_use_in_hand(rack)
				if(candidate2 && isturf(candidate2.loc))
					npc_claim_box(candidate2, brain)
					bed_state["bed"] = candidate2
					bed_state["patient"] = target
				return NPC_MED_MOVE_WORKING
		else
			bed_state["patient"] = target
			var/load_res = npc_med_load_onto_roller_bed(brain, target, bed, purpose)
			return (load_res == NPC_MED_MOVE_FAILED) ? NPC_MED_MOVE_FAILED : NPC_MED_MOVE_WORKING
	if(rack && length(rack.held) < rack.capacity && npc_med_restock_roller_bed(brain, bed_state))
		return NPC_MED_MOVE_WORKING
	if(!body.Adjacent(target))
		if(body.pulling == target)
			brain.actor.api_release()
		if(!brain.actor.api_walk_beside(target, purpose) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
			return NPC_MED_MOVE_FAILED
		return NPC_MED_MOVE_WORKING
	if(!body.Adjacent(dest))
		if(body.pulling != target && !brain.actor.api_pull(target))
			return NPC_MED_MOVE_FAILED
		if(!brain.actor.api_walk_beside(dest, purpose) && brain.actor.last_error_code == NPC_FAIL_NO_ROUTE)
			return NPC_MED_MOVE_FAILED
		return NPC_MED_MOVE_WORKING
	return brain.actor.api_drag_into(dest, target) ? NPC_MED_MOVE_DELIVERED : NPC_MED_MOVE_FAILED
