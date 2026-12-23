/*
	Medic Automaton map discovery and hard virology exclusion.

	Pure type-based lookups over areas, machines, blood containers, and patients; never
	hardcodes coordinates or map names. Virology is excluded everywhere through one shared
	denylist (`/area/medical/virology*`, `/obj/machinery/disease2`, virus dishes, vials,
	antibody scanners, `VACCINE`, and infected blood).
*/

// `NPC_MED_CLONE_BIOMASS` is the game's `CLONE_BIOMASS`, a define of `code/modules/medical/cloning.dm`.
#ifndef CLONE_BIOMASS
#error NPC medic: CLONE_BIOMASS is not defined here (cloning.dm must be compiled first and must not undef it)
#endif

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

/// Nearest walkable, non-forbidden `Adjacent()` tile to interact with `target` (preferring same area).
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

/// Every machine of a type a medic uses that stands in non-virology Medbay. `all_machines` holds
/// every pipe on the station: walking it once per machine type, per unit, per resolve is what made
/// a resolve cost hundreds of milliseconds. Only the Medbay areas are walked, once for all medics,
/// and again when `all_machines` changes (machines are appended on creation, `machinery.dm:174`,
/// so its length and newest entry tell) or after `NPC_MED_MACHINE_CACHE_TIME`, which is also when
/// a machine wheeled into Medbay is noticed. Entries can be stale; the finders check each one.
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
	// One typed loop per machine type a medic looks for: the engine does the filtering.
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

/// Nearest powered, non-forbidden, reachable machine of `machine_type` inside non-virology Medbay on `z`.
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
	// Walking distance refines the straight-line order only inside the unit's per-think path
	// budget: a resolve asks for several machine types, and a search per candidate per type in
	// one think is what the budget exists to prevent. Out of budget, the nearest candidate stands.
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

/// Nearest non-forbidden, unclaimed IV drip in non-virology Medbay on `z`.
/proc/npc_med_find_iv_drip(var/z, var/turf/near = null, var/datum/npc_borg_brain/B = null, var/mob/living/carbon/human/patient = null)
	if(!z)
		return null
	var/obj/machinery/iv_drip/best = null
	var/turf/anchor = near || (B && B.body ? get_turf(B.body) : null)
	for(var/obj/machinery/iv_drip/IV in npc_med_machines())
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
		if(!npc_med_standable_for(IV, anchor))
			continue
		if(!best || (anchor && get_dist(anchor, IV) < get_dist(anchor, best)))
			best = IV
	return best

/// Nearest reachable, compatible, virus-free blood pack or beaker in non-virology Medbay within
/// `NPC_MED_BLOOD_SCAN_RADIUS`. The radius alone reaches through walls into other departments.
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

/// TRUE when `H` may be taken to and put into a machine (sleeper, cryo cell): unconscious, in
/// critical condition, lying down, or already inside one. Somebody up and about in Medbay, a doctor with a scratch included,
/// is treated where they stand and never grabbed.
/proc/npc_med_patient_can_be_moved(var/mob/living/carbon/human/H)
	if(!istype(H))
		return FALSE
	if(H.stat != CONSCIOUS || H.lying || H.health <= NPC_MED_CRIT_HEALTH)
		return TRUE
	return istype(H.loc, /obj/machinery) ? TRUE : FALSE

/// Highest-priority unclaimed alive patient in non-virology Medbay on `z` (CRIT first, then total damage).
/proc/npc_med_find_patient(var/z, var/datum/npc_borg_brain/B = null, var/mob/living/carbon/human/current = null, var/list/deferred = null)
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
		// Somebody the unit could do nothing more for a moment ago waits their turn, unless critical.
		if(!is_crit && deferred && world.time < deferred[H])
			continue
		var/dmg = npc_med_total_damage(H) + H.getCloneLoss()
		if(!best || (is_crit && !best_crit) || (is_crit == best_crit && dmg > best_dmg))
			best = H
			best_crit = is_crit
			best_dmg = dmg
	return best

/*
	Phase 2: Recipe walker, beaker/table discovery, and pill stock counting.
*/

/// Standard pill medicines stocked by the Medic Automaton (`design.md` §7.4).
/proc/npc_med_pill_targets()
	return list(BICARIDINE, KELOTANE, ANTI_TOXIN, TRICORDRAZINE)

var/global/list/npc_med_reactions_by_result = null

/// Lazily indexes `/datum/chemical_reaction` by `result`, excluding heated, container-locked,
/// cold-only, or virology-related reactions.
/proc/npc_med_get_reactions_for(var/reagent_id)
	if(!reagent_id || reagent_id == VACCINE)
		return null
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
	return npc_med_reactions_by_result[reagent_id]

/// Recursively resolves `units` of `reagent_id` into `dispensable` inputs and `catalysts_out`.
/proc/_npc_med_resolve_steps(var/reagent_id, var/units, var/list/dispensable, var/depth, var/list/visited, var/list/steps_out, var/list/catalysts_out, var/allow_catalysts = FALSE)
	if(!reagent_id || reagent_id == VACCINE || depth > NPC_MED_RECIPE_DEPTH || (reagent_id in visited))
		return FALSE
	if(reagent_id in dispensable)
		steps_out += list(list("id" = reagent_id, "amount" = units))
		return TRUE
	var/list/candidates = npc_med_get_reactions_for(reagent_id)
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

/// Plans a clean integer-scaled dispenser sequence for `target_id` up to `max_volume`, or null.
/// With `yield_unit` the batch is the largest whose yield is a whole number of that unit (the pill
/// size), so that the ChemMaster, which divides its buffer evenly, makes pills of exactly that size.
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

/// TRUE when `B` is a non-vial, open, small-or-smaller glass beaker outside Virology.
/proc/npc_med_beaker_usable(var/obj/item/weapon/reagent_containers/glass/beaker/B)
	if(!istype(B) || B.gcDestroyed || B.w_class > NPC_MED_PILL_CONTAINER_W || !B.is_open_container())
		return FALSE
	if(npc_med_is_forbidden_atom(B))
		return FALSE
	return TRUE

/// TRUE when `B` is usable and verified empty: the only state in which a batch may start in it.
/// A beaker with anything in it is somebody's chemistry, and whatever it holds would end up in
/// the pills or the cryo cell.
/proc/npc_med_beaker_empty(var/obj/item/weapon/reagent_containers/glass/beaker/B)
	if(!npc_med_beaker_usable(B))
		return FALSE
	return (!B.reagents || !B.reagents.total_volume) ? TRUE : FALSE

/// TRUE when holder `R` is not empty and holds nothing outside `allowed` (reagent ids).
/proc/npc_med_holder_only(var/datum/reagents/R, var/list/allowed)
	if(!R || !R.total_volume || !length(allowed))
		return FALSE
	for(var/datum/reagent/RG in R.reagent_list)
		if(!(RG.id in allowed))
			return FALSE
	return TRUE

/// Nearest reachable, unclaimed, verified-empty usable beaker in non-virology Medbay on `z`
/// (largest volume first). The radius alone reaches through walls: the nearest empty beaker may be
/// in the R&D lab next door, and that one is not the medic's to take.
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

/// Nearest reachable `/obj/structure/table` in non-virology Medbay on `z`.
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

/// Adds one to `counts[id]` for every id in `counts` that pill `P` contains.
/proc/_npc_med_tally_pill(var/obj/item/weapon/reagent_containers/pill/P, var/list/counts)
	if(!P || P.gcDestroyed || !P.reagents)
		return
	for(var/id in counts)
		if(P.reagents.has_reagent(id))
			counts[id]++

/// Counts, for every reagent in `reagent_ids` at once, the pills containing it near `anchor`, in
/// `bag`, and in `CM?.loaded_pill_bottle`. One pass over the area for all reagents: the stock check
/// used to scan the same block twice per reagent.
/proc/npc_med_count_pills_by_reagent(var/list/reagent_ids, var/z, var/turf/anchor, var/obj/item/weapon/storage/bag/chem/bag = null, var/obj/machinery/chem_master/CM = null)
	var/list/counts = list()
	for(var/id in reagent_ids)
		counts[id] = 0
	if(!length(counts))
		return counts
	if(z && anchor)
		for(var/obj/item/weapon/W in range(NPC_MED_PILL_STOCK_RADIUS, anchor))
			if(W.gcDestroyed || W.z != z)
				continue
			if(istype(W, /obj/item/weapon/reagent_containers/pill))
				_npc_med_tally_pill(W, counts)
			else if(istype(W, /obj/item/weapon/storage/pill_bottle))
				for(var/obj/item/weapon/reagent_containers/pill/P in W.contents)
					_npc_med_tally_pill(P, counts)
	if(CM && !CM.gcDestroyed && CM.loaded_pill_bottle)
		for(var/obj/item/weapon/reagent_containers/pill/P in CM.loaded_pill_bottle.contents)
			_npc_med_tally_pill(P, counts)
	if(bag && !bag.gcDestroyed)
		for(var/obj/item/weapon/reagent_containers/pill/P in bag.contents)
			_npc_med_tally_pill(P, counts)
	return counts

/// Counts pills containing `reagent_id` near `anchor`, in `bag`, and in `CM?.loaded_pill_bottle`.
/proc/npc_med_count_pills(var/reagent_id, var/z, var/turf/anchor, var/obj/item/weapon/storage/bag/chem/bag = null, var/obj/machinery/chem_master/CM = null)
	if(!reagent_id)
		return 0
	var/list/counts = npc_med_count_pills_by_reagent(list(reagent_id), z, anchor, bag, CM)
	return counts[reagent_id]

/*
	Phase 3: Cryo cell and plasma catalyst discovery.
*/

/// TRUE when `C` is powered, plumbed, has enough gas moles, and is cold (`<= T0C`).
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

/// Total cryomix (`CRYOXADONE` + `CLONEXADONE`) currently inside `C.beaker`.
/proc/npc_med_cryo_mix_volume(var/obj/machinery/atmospherics/unary/cryo_cell/C)
	if(!C || C.gcDestroyed || !C.beaker || C.beaker.gcDestroyed || !C.beaker.reagents)
		return 0
	return C.beaker.reagents.get_reagent_amount(CRYOXADONE) + C.beaker.reagents.get_reagent_amount(CLONEXADONE)

/// TRUE when `C` is powered, plumbed, and its beaker is missing or below `NPC_MED_CRYO_LOW_VOLUME`.
/proc/npc_med_cryo_needs_stock(var/obj/machinery/atmospherics/unary/cryo_cell/C)
	if(!C || C.gcDestroyed || (C.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || !C.node1)
		return FALSE
	return (npc_med_cryo_mix_volume(C) < NPC_MED_CRYO_LOW_VOLUME) ? TRUE : FALSE

/// Nearest powered, non-forbidden, reachable cryo cell in non-virology Medbay on `z`.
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

/// Nearest unclaimed, reachable plasma sheet stack in non-virology Medbay within `NPC_MED_BEAKER_SCAN_RADIUS`.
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

/// Nearest unclaimed, reachable usable beaker holding at least `NPC_MED_CRYO_PLASMA_CATALYST` units of
/// plasma and nothing else (a catalyst source whose whole contents are verified).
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

/*
	Phase 4: Surgery surface discovery and data-driven step planner.
*/

/// TRUE when `H` is lying on `/obj/machinery/optable` or `/obj/structure/bed/roller/surgery`
/// (100% surface rule, never plain tables or plain rollers).
/proc/npc_med_on_surgery_surface(var/mob/living/carbon/human/H)
	if(!istype(H) || H.gcDestroyed || !H.lying || !isturf(H.loc))
		return FALSE
	if(locate(/obj/machinery/optable) in H.loc)
		return TRUE
	if(locate(/obj/structure/bed/roller/surgery) in H.loc)
		return TRUE
	return FALSE

/// TRUE when `H` is unconscious, sleeping, or cannot feel pain (`surgery.dm:37-44`).
/proc/npc_med_patient_anesthetized(var/mob/living/carbon/human/H)
	if(!istype(H) || H.gcDestroyed)
		return FALSE
	return (H.stat != CONSCIOUS || H.sleeping > 0 || !H.feels_pain()) ? TRUE : FALSE

/// Nearest reachable `/obj/machinery/optable` (preferring `/area/medical/surgery`, never morgue
/// first) or `/obj/structure/bed/roller/surgery` fallback in non-virology Medbay on `z`.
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

/// TRUE when external limb `O` contains at least one damaged organic internal organ.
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

/// TRUE when external limb `O` has an internal bleeding wound.
/proc/npc_med_limb_has_internal_bleed(var/datum/organ/external/O)
	if(!istype(O) || !length(O.wounds))
		return FALSE
	for(var/datum/wound/W in O.wounds)
		if(W && W.internal)
			return TRUE
	return FALSE

/// TRUE when external limb `O` holds an embedded/hidden foreign object (non-implant).
/proc/npc_med_limb_has_embedded(var/datum/organ/external/O)
	if(!istype(O))
		return FALSE
	if(O.hidden && !istype(O.hidden, /obj/item/weapon/implant))
		return TRUE
	for(var/obj/item/I in O.implants)
		if(I && !istype(I, /obj/item/weapon/implant))
			return TRUE
	return FALSE

/// TRUE when external limb `O` is surgically accessible (ignoring `O.open`) and needs surgery.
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
	if(npc_med_limb_has_damaged_organ(O) || npc_med_limb_has_internal_bleed(O) || npc_med_limb_has_embedded(O))
		return TRUE
	return FALSE

/// Highest-priority operable external limb on `H` (open incisions first, then internal bleed,
/// damaged internal organ, broken bone, embedded foreign object).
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

/// Compact deterministic state signature for `zone_name` to detect whether a surgical step changed state.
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
	return "[O.open]|[O.stage]|[!!(O.status & ORGAN_BROKEN)]|[has_int_dmg]|[int_wounds]|[emb]|[O.cavity]"

/// TRUE when `zone_name` on `H` has `ORGAN_BLEEDING` set.
/proc/npc_med_limb_is_bleeding(var/mob/living/carbon/human/H, var/zone_name)
	if(!istype(H) || !zone_name)
		return FALSE
	var/datum/organ/external/O = H.get_organ(zone_name)
	return (O && (O.status & ORGAN_BLEEDING)) ? TRUE : FALSE

/// Returns the first non-prompting `/datum/surgery_step` in `surgery_steps` that `do_surgery()`
/// would select for `(tool, zone_name)` on `H`, or null if none / prompting.
/proc/npc_med_first_safe_step(var/mob/living/silicon/robot/U, var/mob/living/carbon/human/H, var/zone_name, var/obj/item/tool)
	if(!U || !H || !zone_name || !tool)
		return null
	for(var/datum/surgery_step/S in surgery_steps)
		if(istype(S, /datum/surgery_step/internal/detatch_organ) || istype(S, /datum/surgery_step/internal/remove_organ) || istype(S, /datum/surgery_step/internal/attach_organ))
			continue
		if(!S.tool_quality(tool, U))
			continue
		if(S.can_use(U, H, zone_name, tool) > 0 && S.is_valid_mutantrace(H) && !(H in S.doing_surgery))
			return S
	return null

/// Walks `surgery_steps` in priority order for `allowed_types` and picks the highest-quality
/// available module tool on `U` that `do_surgery()` will dispatch to that exact step.
/proc/_npc_med_pick_step_in_types(var/mob/living/silicon/robot/U, var/mob/living/carbon/human/H, var/zone_name, var/list/allowed_types)
	if(!U || !U.module || !length(U.module.modules) || !H || !zone_name || !length(allowed_types))
		return null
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
			if(istype(T, /obj/item/stack))
				var/obj/item/stack/ST = T
				if(ST.amount <= 0)
					continue
			var/qual = S.tool_quality(T, U)
			if(qual <= best_qual)
				continue
			if(S.can_use(U, H, zone_name, T) <= 0)
				continue
			if(npc_med_first_safe_step(U, H, zone_name, T) != S)
				continue
			best_tool = T
			best_qual = qual
		if(best_tool)
			return list("step" = S, "tool" = best_tool, "zone" = zone_name)
	return null

/// Data-driven surgical step planner (`design.md` §7.5): queries `surgery_steps` + `can_use()`
/// + `tool_quality()` to choose the next safe restorative step for `zone_name`, or null.
/proc/npc_med_plan_surgery_step(var/mob/living/silicon/robot/U, var/mob/living/carbon/human/H, var/zone_name, var/closing_only = FALSE)
	if(!istype(U) || !istype(H) || !zone_name)
		return null
	var/datum/organ/external/O = H.get_organ(zone_name)
	if(!O || (O.status & (ORGAN_ROBOT | ORGAN_PEG | ORGAN_DESTROYED)))
		return null

	var/has_organ_dmg = npc_med_limb_has_damaged_organ(O)
	var/has_embedded = npc_med_limb_has_embedded(O)
	var/has_bleed = npc_med_limb_has_internal_bleed(O)
	var/need_deep = (!closing_only && (has_organ_dmg || has_embedded)) ? TRUE : FALSE
	var/need_mid = (!closing_only && (need_deep || has_bleed || (O.status & ORGAN_BROKEN) || O.stage > 0 || O.cavity)) ? TRUE : FALSE
	var/need_open = need_deep ? (O.encased ? NPC_MED_SURGERY_OPEN_ENCASED : NPC_MED_SURGERY_OPEN_RETRACTED) : (need_mid ? NPC_MED_SURGERY_OPEN_RETRACTED : 0)

	if(need_mid)
		var/list/repair_types = list(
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

/*
	Phase 5: Cloning and morgue discovery + read-only eligibility checks.
*/

/// Read-only mirror of `computer/cloning.dm:415-462` eligibility checks (never decides or forces).
/proc/npc_med_corpse_clonable_state(var/mob/living/carbon/human/H)
	if(!istype(H) || H.gcDestroyed || H.stat != DEAD || !H.dna || ismanifested(H))
		return NPC_MED_CORPSE_INELIGIBLE
	if(!H.has_brain() || !H.mind || H.mind.suiciding || (M_NOCLONE in H.mutations))
		return NPC_MED_CORPSE_INELIGIBLE
	if(!H.client || !H.ckey)
		return NPC_MED_CORPSE_NO_CLIENT
	return NPC_MED_CORPSE_READY

/// Read-only mirror of the first refusals of `growclone` (`cloning.dm:196-204`), for the record of
/// a corpse the unit is handling: the record's mind exists, it is that corpse's mind, and it is not
/// in a living body. The pod still decides; this only keeps the unit from asking for a clone the
/// game is certain to refuse.
/proc/npc_med_record_clonable(var/datum/dna2/record/R, var/mob/living/carbon/human/corpse)
	if(!istype(R) || !R.ckey || !istype(corpse) || corpse.gcDestroyed || corpse.stat != DEAD)
		return FALSE
	var/datum/mind/clonemind = locate(R.mind)
	if(!istype(clonemind) || clonemind != corpse.mind)
		return FALSE
	if(clonemind.current && clonemind.current.stat != DEAD)
		return FALSE
	return TRUE

/// Nearest powered, reachable `/obj/machinery/computer/cloning` in non-virology Medbay on `z`.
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

/// First powered, non-forbidden, standable `/obj/machinery/dna_scannernew` linked to `C`.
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

/// First powered, non-forbidden `/obj/machinery/cloning/clonepod` linked to `C`.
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

/// First non-forbidden `/obj/machinery/cloning/clonepod` linked to `C` with an active cycle.
/proc/npc_med_find_active_clone_pod(var/obj/machinery/computer/cloning/C)
	if(!istype(C) || C.gcDestroyed)
		return null
	for(var/obj/machinery/cloning/clonepod/P in C.pods)
		if(!P || P.gcDestroyed || npc_med_is_forbidden_atom(P))
			continue
		if(length(P.occupants) > 0 || P.working)
			return P
	return null

/// Where a unit stands to open morgue `M`: an `Adjacent()` walkable tile around it that is NOT
/// the tile its tray slides onto. `open_up()` (`morgue.dm:127-140`) steps the dense tray out and
/// deletes it when the step is blocked, so a unit on that tile can never open the morgue.
/// Diagonals count because in a stacked morgue column every free neighbour is a diagonal.
/// Preference: same area as the morgue, then a straight (cardinal) side, then nearest to `from`.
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

/// Nearest empty, reachable `/obj/structure/morgue` outside Virology on `z`.
/proc/npc_med_find_morgue(var/z, var/turf/from_turf = null, var/datum/npc_borg_brain/B = null, var/mob/living/carbon/human/corpse = null)
	if(!z)
		return null
	var/obj/structure/morgue/best = null
	var/best_in_morgue = FALSE
	for(var/obj/structure/morgue/M in morgue_list)
		if(!M || M.gcDestroyed || !isturf(M.loc) || M.z != z)
			continue
		if(npc_med_is_forbidden_atom(M) || !npc_med_is_medbay_area(get_area(M)))
			continue
		if(B && B.memory && B.memory.is_blacklisted(M))
			continue
		if(length(M.contents))
			continue
		var/turf/tray_turf = get_step(M, M.dir)
		if(!tray_turf || npc_med_is_forbidden_area(get_area(tray_turf)))
			continue
		if(M.connected)
			var/mob/occ = locate(/mob) in M.connected.loc
			if(occ && occ != corpse)
				continue
		else if(!npc_turf_walkable(tray_turf))
			continue
		if(!npc_med_morgue_stand_turf(M, from_turf) || !npc_med_standable_for(M.connected ? M.connected : tray_turf, from_turf))
			continue
		var/in_morgue = istype(get_area(M), /area/medical/morgue) ? TRUE : FALSE
		var/better = FALSE
		if(!best || (in_morgue && !best_in_morgue))
			better = TRUE
		else if(in_morgue == best_in_morgue && from_turf)
			var/cd = get_dist(from_turf, M)
			var/bd = get_dist(from_turf, best)
			if(cd < bd || (cd == bd && (M.y < best.y || (M.y == best.y && M.x < best.x))))
				better = TRUE
		if(better)
			best = M
			best_in_morgue = in_morgue
	return best

/// TRUE when somebody else is visibly dealing with corpse `H`, and the unit keeps its hands off:
/// it is being pulled by anybody but `own_body`, is buckled to something, lies on an operating
/// table or a surgery roller bed, or has an incision open. A doctor dragging a fresh corpse to the
/// defibrillator, or taking the brain out of a husk, is not to be robbed of it.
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

/// Highest-priority unclaimed corpse outside Virology (not already in a morgue):
/// `NPC_MED_CORPSE_READY` -> `NPC_MED_CORPSE_NO_CLIENT` -> `NPC_MED_CORPSE_INELIGIBLE`.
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
