/datum/npc_surgery_order
	var/id = 0
	var/mob/living/carbon/human/patient = null
	var/patient_name = null
	var/op_id = null
	var/zone = null
	var/ordered_by = null
	var/status = NPC_SURG_ORDER_QUEUED
	var/status_detail = null
	var/datum/npc_borg_brain/assigned_brain = null
	var/created_at = 0
	var/finished_at = 0
	var/started_cut = FALSE
	var/swapped_organ = FALSE
	var/auto_sedate = FALSE
	var/target_gender = null

/datum/npc_surgery_order/Destroy()
	patient = null
	assigned_brain = null
	return ..()

/proc/npc_surg_operations()
	return list(
		NPC_SURG_OP_TRAUMA = list(
			"name" = "Trauma Repair",
			"desc" = "Repairs fractures, internal bleeding, damaged organs, embedded items, or brain damage.",
			"needs_zone" = FALSE,
			"destructive" = FALSE,
		),
		NPC_SURG_OP_EYES = list(
			"name" = "Eye Surgery",
			"desc" = "Restores damaged eyes and corrects blindness or nearsightedness.",
			"needs_zone" = FALSE,
			"destructive" = FALSE,
		),
		NPC_SURG_OP_FACE = list(
			"name" = "Facial Reconstruction",
			"desc" = "Repairs a disfigured face and damaged vocal cords.",
			"needs_zone" = FALSE,
			"destructive" = FALSE,
		),
		NPC_SURG_OP_REMOVE_EMBRYO = list(
			"name" = "Remove Alien Embryo",
			"desc" = "Opens the ribcage and extracts an alien larva from the chest.",
			"needs_zone" = FALSE,
			"destructive" = FALSE,
		),
		NPC_SURG_OP_REMOVE_IMPLANT = list(
			"name" = "Remove Implant / Object",
			"desc" = "Extracts an implant or hidden object from the selected limb.",
			"needs_zone" = TRUE,
			"destructive" = FALSE,
		),
		NPC_SURG_OP_PREP_STUMP = list(
			"name" = "Prepare Amputation Stump",
			"desc" = "Prepares a missing limb stump so a prosthetic or replacement limb can be attached.",
			"needs_zone" = TRUE,
			"destructive" = FALSE,
		),
		NPC_SURG_OP_ATTACH_LIMB = list(
			"name" = "Attach Limb / Prosthetic",
			"desc" = "Prepares a missing limb stump if needed and attaches a matching organic limb or robotic prosthetic from Medbay storage.",
			"needs_zone" = TRUE,
			"destructive" = FALSE,
		),
		NPC_SURG_OP_REPLACE_ORGAN = list(
			"name" = "Transplant Internal Organ",
			"desc" = "Replaces or implants an internal organ using a healthy organ from Medbay storage.",
			"needs_zone" = TRUE,
			"destructive" = FALSE,
		),
		NPC_SURG_OP_AMPUTATE = list(
			"name" = "Amputate Limb",
			"desc" = "Severs the selected arm, hand, leg, or foot.",
			"needs_zone" = TRUE,
			"destructive" = TRUE,
		),
		NPC_SURG_OP_GENDER = list(
			"name" = "Gender Reassignment",
			"desc" = "Performs groin reshaping surgery.",
			"needs_zone" = FALSE,
			"destructive" = FALSE,
		),
	)

/proc/npc_surg_order_zone(var/op_id, var/zone)
	switch(op_id)
		if(NPC_SURG_OP_EYES)
			return NPC_SURG_ZONE_EYES
		if(NPC_SURG_OP_FACE)
			return NPC_SURG_ZONE_MOUTH
		if(NPC_SURG_OP_REMOVE_EMBRYO)
			return LIMB_CHEST
		if(NPC_SURG_OP_GENDER)
			return LIMB_GROIN
	return zone

/proc/npc_surg_organ_parent_zone(var/mob/living/carbon/human/H, var/organ_tag, var/obj/item/organ/internal/held = null)
	if(!istype(H) || !organ_tag)
		return null
	var/datum/organ/internal/cur = H.internal_organs_by_name ? H.internal_organs_by_name[organ_tag] : null
	if(cur && cur.parent_organ)
		return cur.parent_organ
	if(held && held.organ_data && held.organ_data.parent_organ)
		return held.organ_data.parent_organ
	if(H.species && H.species.has_organ && (organ_tag in H.species.has_organ))
		var/datum/organ/internal/org_type = H.species.has_organ[organ_tag]
		if(ispath(org_type, /datum/organ/internal))
			return initial(org_type.parent_organ)
	return null

/proc/npc_surg_item_matches(var/obj/item/I, var/mob/living/carbon/human/H, var/op_id, var/zone_or_organ)
	if(!istype(I) || I.gcDestroyed || !istype(H) || !zone_or_organ)
		return FALSE
	switch(op_id)
		if(NPC_SURG_OP_ATTACH_LIMB)
			if(istype(I, /obj/item/organ/external))
				var/obj/item/organ/external/E = I
				if(E.part != zone_or_organ)
					return FALSE
				if(isslimeperson(H) && (!E.species || !istype(E.species, /datum/species/slime)))
					return FALSE
				return TRUE
			if(istype(I, /obj/item/robot_parts) && !istype(I, /obj/item/robot_parts/robot_suit))
				var/obj/item/robot_parts/P = I
				if(isslimeperson(H))
					return FALSE
				return (P.part && (zone_or_organ in P.part)) ? TRUE : FALSE
		if(NPC_SURG_OP_REPLACE_ORGAN)
			if(istype(I, /obj/item/organ/internal))
				var/obj/item/organ/internal/O = I
				if(O.organ_tag != zone_or_organ || O.health <= 0 || !O.organ_data)
					return FALSE
				if(!O.organ_data.CanInsert(H, null, TRUE))
					return FALSE
				return TRUE
	return FALSE

/proc/npc_surg_medbay_stock(var/z)
	var/list/stock = list()
	if(!z)
		return stock
	for(var/area/medical/A in areas)
		if(npc_med_is_forbidden_area(A))
			continue
		for(var/obj/structure/closet/crate/C in A)
			if(C.gcDestroyed || C.z != z || C.welded || npc_med_is_forbidden_atom(C))
				continue
			if(istype(C, /obj/structure/closet/crate/secure))
				var/obj/structure/closet/crate/secure/SC = C
				if(SC.locked)
					continue
			var/is_freezer = istype(C, /obj/structure/closet/crate/freezer/surgery) ? TRUE : FALSE
			var/source_label = is_freezer ? "surgery freezer" : C.name
			for(var/obj/item/I in C.contents)
				if(I.gcDestroyed || (!istype(I, /obj/item/organ) && !istype(I, /obj/item/robot_parts)))
					continue
				if(istype(I, /obj/item/robot_parts/robot_suit))
					continue
				stock.Add(list(list(
					"item" = I,
					"container" = C,
					"prio" = NPC_SURG_STOCK_FREEZER_PRIO,
					"is_freezer" = is_freezer,
					"source" = source_label,
				)))
		for(var/obj/item/organ/OI in A)
			if(OI.gcDestroyed || !isturf(OI.loc) || OI.z != z || npc_med_is_forbidden_atom(OI))
				continue
			stock.Add(list(list(
				"item" = OI,
				"container" = null,
				"prio" = NPC_SURG_STOCK_LOOSE_PRIO,
				"is_freezer" = FALSE,
				"source" = "floor/table",
			)))
		for(var/obj/item/robot_parts/RP in A)
			if(RP.gcDestroyed || !isturf(RP.loc) || RP.z != z || istype(RP, /obj/item/robot_parts/robot_suit) || npc_med_is_forbidden_atom(RP))
				continue
			stock.Add(list(list(
				"item" = RP,
				"container" = null,
				"prio" = NPC_SURG_STOCK_LOOSE_PRIO,
				"is_freezer" = FALSE,
				"source" = "floor/table",
			)))
	return stock

/proc/npc_surg_validate_order(var/mob/living/carbon/human/H, var/op_id, var/zone = null)
	if(!istype(H) || H.gcDestroyed)
		return "patient is gone"
	if(H.stat == DEAD)
		return "patient is dead"
	if(npc_med_is_forbidden_atom(H))
		return "patient is in a restricted area"
	if(!npc_med_is_medbay_area(get_area(H)))
		return "patient must be inside Medbay"
	var/list/ops = npc_surg_operations()
	if(!(op_id in ops))
		return "unknown operation"
	var/resolved_zone = npc_surg_order_zone(op_id, zone)
	switch(op_id)
		if(NPC_SURG_OP_TRAUMA)
			if(resolved_zone)
				var/datum/organ/external/TO = H.get_organ(resolved_zone)
				if(!TO || (TO.status & (ORGAN_ROBOT | ORGAN_PEG | ORGAN_DESTROYED)))
					return "invalid limb for trauma repair"
			return null
		if(NPC_SURG_OP_EYES)
			if(!H.internal_organs_by_name || !H.internal_organs_by_name["eyes"])
				return "patient has no eyes"
			return null
		if(NPC_SURG_OP_FACE)
			if(!H.get_organ(LIMB_HEAD))
				return "patient has no head"
			return null
		if(NPC_SURG_OP_REMOVE_EMBRYO)
			if(!(locate(/obj/item/alien_embryo) in H))
				return "no alien embryo detected"
			return null
		if(NPC_SURG_OP_REMOVE_IMPLANT)
			if(!resolved_zone)
				return "select a limb"
			var/datum/organ/external/IO = H.get_organ(resolved_zone)
			if(!IO || (IO.status & ORGAN_DESTROYED))
				return "invalid limb"
			if(!length(IO.implants) && !IO.hidden)
				return "no implant or embedded object in that limb"
			var/datum/organ/internal/brain/sponge = H.internal_organs_by_name ? H.internal_organs_by_name["brain"] : null
			// `cavity/implant_removal` refuses while brain damage is present (`implant.dm:185`).
			if(sponge && sponge.damage > 0)
				return "repair brain damage first before removing implants"
			return null
		if(NPC_SURG_OP_PREP_STUMP)
			if(!resolved_zone)
				return "select a missing limb"
			var/datum/organ/external/SO = H.get_organ(resolved_zone)
			if(!SO || SO.name == LIMB_HEAD)
				return "cannot prepare that stump"
			if(!(SO.status & ORGAN_DESTROYED))
				return "limb is not missing"
			if(SO.status & ORGAN_ATTACHABLE)
				return "stump is already prepared"
			if(SO.parent && (SO.parent.status & ORGAN_DESTROYED))
				return "prepare the parent limb first"
			return null
		if(NPC_SURG_OP_ATTACH_LIMB)
			if(!resolved_zone)
				return "select a missing limb"
			var/datum/organ/external/LO = H.get_organ(resolved_zone)
			if(!LO || LO.name == LIMB_HEAD)
				return "cannot attach that limb"
			if(!(LO.status & ORGAN_DESTROYED))
				return "limb is not missing"
			if(LO.parent && (LO.parent.status & ORGAN_DESTROYED))
				return "attach the parent limb first"
			return null
		if(NPC_SURG_OP_REPLACE_ORGAN)
			if(!resolved_zone)
				return "select an organ"
			if(resolved_zone == "brain")
				return "brain transplants are not supported"
			if(!H.species || !H.species.has_organ || !(resolved_zone in H.species.has_organ))
				return "patient cannot accept that organ"
			var/parent_zone = npc_surg_organ_parent_zone(H, resolved_zone)
			var/datum/organ/external/PO = parent_zone ? H.get_organ(parent_zone) : null
			if(!PO || (PO.status & ORGAN_DESTROYED))
				return "parent limb is missing"
			return null
		if(NPC_SURG_OP_AMPUTATE)
			if(!resolved_zone || (resolved_zone in list(LIMB_HEAD, LIMB_CHEST, LIMB_GROIN)))
				return "cannot amputate head, chest, or groin"
			var/datum/organ/external/AO = H.get_organ(resolved_zone)
			if(!AO || (AO.status & ORGAN_DESTROYED))
				return "limb is already missing"
			return null
		if(NPC_SURG_OP_GENDER)
			if(H.species && (H.species.anatomy_flags & NO_SKIN))
				return "patient cannot undergo gender reassignment"
			if(!H.get_organ(LIMB_GROIN))
				return "patient has no groin"
			return null
	return "unsupported operation"

/proc/npc_surg_order_open(var/mob/living/carbon/human/H, var/op_id, var/zone = null)
	if(!istype(H) || H.gcDestroyed || H.stat == DEAD)
		return FALSE
	if(op_id == NPC_SURG_OP_EYES && H.op_stage && H.op_stage.eyes > 0)
		return TRUE
	if(op_id == NPC_SURG_OP_FACE && H.op_stage && H.op_stage.face > 0)
		return TRUE
	var/resolved_zone = npc_surg_order_zone(op_id, zone)
	if(op_id == NPC_SURG_OP_REPLACE_ORGAN)
		var/parent_zone = npc_surg_organ_parent_zone(H, resolved_zone)
		var/datum/organ/external/PO = parent_zone ? H.get_organ(parent_zone) : null
		return (PO && PO.open > 0) ? TRUE : FALSE
	var/datum/organ/external/O = resolved_zone ? H.get_organ(resolved_zone) : null
	if(!O)
		return FALSE
	if(op_id == NPC_SURG_OP_PREP_STUMP || op_id == NPC_SURG_OP_ATTACH_LIMB)
		return ((O.status & ORGAN_DESTROYED) && !(O.status & ORGAN_ATTACHABLE) && (O.open > 0 || (O.status & ORGAN_CUT_AWAY))) ? TRUE : FALSE
	return (O.open > 0) ? TRUE : FALSE

/proc/npc_surg_plan_order_step(var/mob/living/silicon/robot/U, var/mob/living/carbon/human/H, var/datum/npc_surgery_order/order, var/closing_only = FALSE)
	if(!istype(U) || !istype(H) || !order)
		return null
	var/resolved_zone = npc_surg_order_zone(order.op_id, order.zone)
	var/list/open_types = list(
		/datum/surgery_step/generic/incision_manager,
		/datum/surgery_step/generic/cut_with_laser,
		/datum/surgery_step/generic/cut_open,
		/datum/surgery_step/generic/retract_skin,
		/datum/surgery_step/open_encased/saw,
		/datum/surgery_step/open_encased/retract,
	)
	var/list/close_types = list(
		/datum/surgery_step/open_encased/close,
		/datum/surgery_step/open_encased/mend,
		/datum/surgery_step/generic/cauterize,
	)
	switch(order.op_id)
		if(NPC_SURG_OP_TRAUMA)
			var/target_zone = resolved_zone
			if(!target_zone)
				var/datum/organ/external/TL = npc_med_find_surgery_limb(H)
				target_zone = TL ? TL.name : null
			return target_zone ? npc_med_plan_surgery_step(U, H, target_zone, closing_only) : null
		if(NPC_SURG_OP_REMOVE_EMBRYO)
			return npc_med_plan_surgery_step(U, H, LIMB_CHEST, closing_only)
		if(NPC_SURG_OP_EYES)
			// `eye/cauterize` only runs at stage 3 (`eye.dm:148`), so closing advances stages 1-2 first.
			if(H.op_stage.eyes == NPC_SURG_STAGE_EYES_DONE)
				return _npc_med_pick_step_in_types(U, H, NPC_SURG_ZONE_EYES, list(/datum/surgery_step/eye/cauterize))
			if(H.op_stage.eyes == 2)
				return _npc_med_pick_step_in_types(U, H, NPC_SURG_ZONE_EYES, list(/datum/surgery_step/eye/mend_eyes))
			if(H.op_stage.eyes == 1)
				return _npc_med_pick_step_in_types(U, H, NPC_SURG_ZONE_EYES, list(/datum/surgery_step/eye/lift_eyes))
			if(!closing_only && !order.started_cut)
				return _npc_med_pick_step_in_types(U, H, NPC_SURG_ZONE_EYES, list(/datum/surgery_step/eye/cut_open))
			return null
		if(NPC_SURG_OP_FACE)
			if(closing_only)
				return H.op_stage.face > 0 ? _npc_med_pick_step_in_types(U, H, NPC_SURG_ZONE_MOUTH, list(/datum/surgery_step/face/cauterize)) : null
			if(H.op_stage.face == NPC_SURG_STAGE_FACE_DONE)
				return _npc_med_pick_step_in_types(U, H, NPC_SURG_ZONE_MOUTH, list(/datum/surgery_step/face/cauterize))
			if(H.op_stage.face == 2)
				return _npc_med_pick_step_in_types(U, H, NPC_SURG_ZONE_MOUTH, list(/datum/surgery_step/face/fix_face))
			if(H.op_stage.face == 1)
				return _npc_med_pick_step_in_types(U, H, NPC_SURG_ZONE_MOUTH, list(/datum/surgery_step/face/mend_vocal))
			if(!order.started_cut)
				return _npc_med_pick_step_in_types(U, H, NPC_SURG_ZONE_MOUTH, list(/datum/surgery_step/generic/cut_face))
			return null
		if(NPC_SURG_OP_REMOVE_IMPLANT)
			var/datum/organ/external/IO = resolved_zone ? H.get_organ(resolved_zone) : null
			if(!IO || (IO.status & ORGAN_DESTROYED))
				return null
			var/need_open = IO.encased ? NPC_MED_SURGERY_OPEN_ENCASED : NPC_MED_SURGERY_OPEN_RETRACTED
			if(!closing_only && (length(IO.implants) || IO.hidden))
				if(IO.open >= need_open && !(IO.status & ORGAN_BLEEDING))
					var/list/rem = _npc_med_pick_step_in_types(U, H, resolved_zone, list(/datum/surgery_step/cavity/implant_removal))
					if(rem)
						return rem
				if(IO.open > 0 && (IO.status & ORGAN_BLEEDING))
					var/list/clamp = _npc_med_pick_step_in_types(U, H, resolved_zone, list(/datum/surgery_step/generic/clamp_bleeders))
					if(clamp)
						return clamp
				if(IO.open < need_open)
					return _npc_med_pick_step_in_types(U, H, resolved_zone, open_types)
			if(IO.open > 0)
				return _npc_med_pick_step_in_types(U, H, resolved_zone, close_types)
			return null
		if(NPC_SURG_OP_PREP_STUMP)
			var/datum/organ/external/SO = resolved_zone ? H.get_organ(resolved_zone) : null
			if(!SO || !(SO.status & ORGAN_DESTROYED) || (SO.status & ORGAN_ATTACHABLE))
				return null
			if(SO.open == NPC_MED_SURGERY_OPEN_ENCASED)
				return _npc_med_pick_step_in_types(U, H, resolved_zone, list(/datum/surgery_step/limb/prepare))
			if(SO.status & ORGAN_CUT_AWAY)
				return _npc_med_pick_step_in_types(U, H, resolved_zone, list(/datum/surgery_step/limb/mend))
			if(!closing_only)
				return _npc_med_pick_step_in_types(U, H, resolved_zone, list(/datum/surgery_step/limb/cut))
			return null
		if(NPC_SURG_OP_ATTACH_LIMB)
			var/datum/organ/external/LO = resolved_zone ? H.get_organ(resolved_zone) : null
			if(!LO || !(LO.status & ORGAN_DESTROYED))
				return null
			if(!(LO.status & ORGAN_ATTACHABLE))
				if(LO.open == NPC_MED_SURGERY_OPEN_ENCASED)
					return _npc_med_pick_step_in_types(U, H, resolved_zone, list(/datum/surgery_step/limb/prepare))
				if(LO.status & ORGAN_CUT_AWAY)
					return _npc_med_pick_step_in_types(U, H, resolved_zone, list(/datum/surgery_step/limb/mend))
				if(!closing_only)
					return _npc_med_pick_step_in_types(U, H, resolved_zone, list(/datum/surgery_step/limb/cut))
				return null
			if(!closing_only)
				return _npc_med_pick_step_in_types(U, H, resolved_zone, list(/datum/surgery_step/limb/attach_flesh, /datum/surgery_step/limb/attach))
			return null
		if(NPC_SURG_OP_REPLACE_ORGAN)
			var/obj/item/organ/internal/held_org = null
			if(U.module)
				for(var/obj/item/weapon/gripper/organ/OG in U.module.modules)
					if(istype(OG.wrapped, /obj/item/organ/internal))
						held_org = OG.wrapped
						break
			var/parent_zone = npc_surg_organ_parent_zone(H, resolved_zone, held_org)
			var/datum/organ/external/PO = parent_zone ? H.get_organ(parent_zone) : null
			if(!PO || (PO.status & ORGAN_DESTROYED))
				return null
			var/need_open = PO.encased ? NPC_MED_SURGERY_OPEN_ENCASED : NPC_MED_SURGERY_OPEN_RETRACTED
			var/datum/organ/internal/cur = H.internal_organs_by_name ? H.internal_organs_by_name[resolved_zone] : null
			if(closing_only)
				if(cur && order.swapped_organ && (cur.status & ORGAN_CUT_AWAY) && PO.open >= need_open)
					var/list/fin_att = _npc_med_pick_step_in_types(U, H, parent_zone, list(/datum/surgery_step/internal/attach_organ), resolved_zone)
					if(fin_att)
						return fin_att
				return PO.open > 0 ? _npc_med_pick_step_in_types(U, H, parent_zone, close_types) : null
			if(cur && order.swapped_organ)
				if(cur.status & ORGAN_CUT_AWAY)
					if(PO.open >= need_open && !(PO.status & ORGAN_BLEEDING))
						var/list/att = _npc_med_pick_step_in_types(U, H, parent_zone, list(/datum/surgery_step/internal/attach_organ), resolved_zone)
						if(att)
							return att
					if(PO.open > 0 && (PO.status & ORGAN_BLEEDING))
						return _npc_med_pick_step_in_types(U, H, parent_zone, list(/datum/surgery_step/generic/clamp_bleeders))
					if(PO.open < need_open)
						return _npc_med_pick_step_in_types(U, H, parent_zone, open_types)
					return null
				return PO.open > 0 ? _npc_med_pick_step_in_types(U, H, parent_zone, close_types) : null
			if(PO.open < need_open)
				if(PO.open > 0 && (PO.status & ORGAN_BLEEDING))
					var/list/cl = _npc_med_pick_step_in_types(U, H, parent_zone, list(/datum/surgery_step/generic/clamp_bleeders))
					if(cl)
						return cl
				return _npc_med_pick_step_in_types(U, H, parent_zone, open_types)
			if(PO.status & ORGAN_BLEEDING)
				var/list/cl2 = _npc_med_pick_step_in_types(U, H, parent_zone, list(/datum/surgery_step/generic/clamp_bleeders))
				if(cl2)
					return cl2
			if(cur)
				if(cur.status & ORGAN_CUT_AWAY)
					return _npc_med_pick_step_in_types(U, H, parent_zone, list(/datum/surgery_step/internal/remove_organ), resolved_zone)
				return _npc_med_pick_step_in_types(U, H, parent_zone, list(/datum/surgery_step/internal/detatch_organ), resolved_zone)
			return _npc_med_pick_step_in_types(U, H, parent_zone, list(/datum/surgery_step/internal/replace_organ))
		if(NPC_SURG_OP_AMPUTATE)
			if(closing_only)
				return null
			var/datum/organ/external/AO = resolved_zone ? H.get_organ(resolved_zone) : null
			if(!AO || (AO.status & ORGAN_DESTROYED))
				return null
			return _npc_med_pick_step_in_types(U, H, resolved_zone, list(/datum/surgery_step/generic/cut_limb))
		if(NPC_SURG_OP_GENDER)
			var/datum/organ/external/GO = H.get_organ(LIMB_GROIN)
			if(!GO || (GO.status & ORGAN_DESTROYED))
				return null
			if(!closing_only && order.target_gender && H.gender != order.target_gender)
				if(H.op_stage.genitals == NPC_SURG_STAGE_GENITALS_READY)
					var/list/resh = _npc_med_pick_step_in_types(U, H, LIMB_GROIN, list(/datum/surgery_step/reshape_genitals))
					if(resh)
						return resh
				if(GO.open >= NPC_MED_SURGERY_OPEN_RETRACTED && !H.op_stage.genitals)
					var/list/prep = _npc_med_pick_step_in_types(U, H, LIMB_GROIN, list(/datum/surgery_step/prepare_genitals))
					if(prep)
						return prep
				if(GO.open > 0 && (GO.status & ORGAN_BLEEDING))
					var/list/clamp = _npc_med_pick_step_in_types(U, H, LIMB_GROIN, list(/datum/surgery_step/generic/clamp_bleeders))
					if(clamp)
						return clamp
				if(GO.open < NPC_MED_SURGERY_OPEN_RETRACTED)
					return _npc_med_pick_step_in_types(U, H, LIMB_GROIN, open_types)
			if(GO.open > 0)
				return _npc_med_pick_step_in_types(U, H, LIMB_GROIN, list(/datum/surgery_step/generic/cauterize))
			return null
	return null

/datum/npc_borg_job/surgeon
	job_id = "surgeon"
	job_name = "Surgeon"
	job_desc = "Operates on anesthetized patients in Medbay according to the Surgical Order Console, and handles trauma surgery when idle (strictly excluding Virology)."
	required_module_name = MEDICAL_MODULE
	station_job_path = /datum/job/doctor

	var/turf/home_turf = null
	var/atom/optable = null
	var/obj/machinery/sleeper/sedate_sleeper = null
	var/sedate_since = 0
	var/obj/structure/bed/roller/deployed_bed = null
	var/mob/last_bed_patient = null
	var/list/bed_state = list("bed" = null, "patient" = null)
	var/obj/item/fetch_item = null
	var/obj/structure/closet/fetch_container = null
	var/obj/structure/closet/opened_freezer = null
	var/last_step_zone = null
	var/step_is_replace = FALSE
	var/datum/npc_surgery_order/active_order = null
	var/mob/living/carbon/human/patient = null
	var/state = SURG_STATE_RESOLVE
	var/resolved = FALSE
	var/next_resolve_time = 0
	var/next_patient_scan = 0
	var/steps_done = 0
	var/fails = 0
	var/closing_only = FALSE
	var/step_is_clamp = FALSE
	var/prev_sig = null
	var/retry_time = 0
	var/list/warned = list()
	var/return_route_len = 0
	var/return_route_time = 0
	var/obj/machinery/recharge_station/npc_dock/return_route_dock = null

/datum/npc_borg_job/surgeon/Destroy()
	if(body && !body.gcDestroyed && patient && body.pulling == patient)
		body.stop_pulling()
	release_order()
	if(body && !body.gcDestroyed)
		body.forbidden_areas = null
	home_turf = null
	optable = null
	sedate_sleeper = null
	sedate_since = 0
	if(deployed_bed)
		npc_release_box(deployed_bed, brain)
	deployed_bed = null
	last_bed_patient = null
	bed_state = null
	fetch_item = null
	fetch_container = null
	opened_freezer = null
	last_step_zone = null
	step_is_replace = FALSE
	warned = null
	return_route_dock = null
	return ..()

/datum/npc_borg_job/surgeon/trace_job()
	return job_id

/datum/npc_borg_job/surgeon/trace_phase()
	return state

/datum/npc_borg_job/surgeon/on_deployed()
	if(!body || body.gcDestroyed)
		return
	body.forbidden_areas = npc_med_forbidden_areas()
	body.a_intent = I_HELP
	if(body.module && !(/obj/item/borg/upgrade/organ_gripper in body.module.upgrades))
		var/obj/item/borg/upgrade/organ_gripper/U = new(body)
		U.attempt_action(body, body, ignore_cover = TRUE)
		if(!(/obj/item/borg/upgrade/organ_gripper in body.module.upgrades))
			qdel(U)
		else
			body.module.fix_modules()
	if(brain && brain.actor)
		brain.actor.api_set_zone(LIMB_CHEST)

/datum/npc_borg_job/surgeon/proc/warn_once(var/key, var/message)
	if(warned[key])
		return
	warned[key] = TRUE
	message_admins("[NPC_TRACE_PREFIX] unit [body ? body.name : "?"] [message]")

/datum/npc_borg_job/surgeon/deploy_check(var/turf/T)
	if(!T)
		return "no spawn turf"
	if(!npc_med_find_home_turf(T.z))
		return "no non-virology medbay floor on z[T.z]"
	return null

/datum/npc_borg_job/surgeon/proc/resolve()
	var/z = body ? body.z : 0
	if(!z)
		return FALSE
	if(resolved && home_turf && !home_turf.gcDestroyed)
		next_resolve_time = world.time + NPC_MED_RESOLVE_RETRY
		return TRUE
	if(resolved && world.time < next_resolve_time)
		return FALSE
	resolved = TRUE
	next_resolve_time = world.time + NPC_MED_RESOLVE_RETRY
	body.forbidden_areas = npc_med_forbidden_areas()
	home_turf = npc_med_find_home_turf(z)
	optable = npc_med_find_optable(z, get_turf(body), brain, patient)
	return home_turf ? TRUE : FALSE

/datum/npc_borg_job/surgeon/proc/is_patient_open()
	if(!active_order || !patient || patient.gcDestroyed)
		return FALSE
	return npc_surg_order_open(patient, active_order.op_id, active_order.zone)

/datum/npc_borg_job/surgeon/proc/release_order(var/new_status = null, var/detail = null)
	if(body && !body.gcDestroyed && patient && body.pulling == patient && brain && brain.actor)
		brain.actor.api_release()
	if(sedate_sleeper && !sedate_sleeper.gcDestroyed && patient && sedate_sleeper.occupant == patient && body && !body.gcDestroyed && body.Adjacent(sedate_sleeper) && brain && brain.actor)
		brain.actor.api_ui(sedate_sleeper, list("eject" = NPC_HREF_ON))
	if(new_status && new_status != NPC_SURG_ORDER_DONE && body && !body.gcDestroyed && brain && brain.actor && fetch_item)
		var/obj/item/weapon/gripper/organ/OG = brain.actor.module_item(/obj/item/weapon/gripper/organ)
		if(OG && OG.wrapped == fetch_item)
			brain.actor.hold_module(OG)
			brain.actor.api_gripper_drop()
	if(patient)
		npc_release_box(patient, brain)
	if(active_order)
		if(active_order.id > 0)
			if(new_status)
				active_order.status = new_status
				active_order.status_detail = detail
				if(new_status in list(NPC_SURG_ORDER_DONE, NPC_SURG_ORDER_FAILED, NPC_SURG_ORDER_CANCELED))
					active_order.finished_at = world.time
			else if(active_order.status == NPC_SURG_ORDER_ACTIVE)
				active_order.status = NPC_SURG_ORDER_QUEUED
				active_order.status_detail = null
			active_order.assigned_brain = null
		else
			qdel(active_order)
	if(new_status == NPC_SURG_ORDER_DONE && patient && !patient.gcDestroyed && patient.stat != DEAD && SSnpc_units)
		for(var/datum/npc_borg_brain/MB in SSnpc_units.units)
			if(!MB || QDELETED(MB.body) || MB.body.z != patient.z || !istype(MB.job, /datum/npc_borg_job/medic))
				continue
			var/datum/npc_borg_job/medic/MJ = MB.job
			MJ.deferred -= patient
			MJ.next_patient_scan = 0
	active_order = null
	patient = null
	sedate_sleeper = null
	sedate_since = 0
	fetch_item = null
	fetch_container = null
	opened_freezer = null
	last_step_zone = null
	step_is_replace = FALSE
	steps_done = 0
	fails = 0
	closing_only = FALSE
	step_is_clamp = FALSE
	prev_sig = null
	retry_time = 0

/datum/npc_borg_job/surgeon/proc/claim_order(var/datum/npc_surgery_order/order)
	active_order = order
	patient = order.patient
	order.assigned_brain = brain
	order.status = NPC_SURG_ORDER_ACTIVE
	order.status_detail = null
	if(order.op_id == NPC_SURG_OP_GENDER && !order.target_gender && patient)
		order.target_gender = (patient.gender == FEMALE) ? MALE : FEMALE
	steps_done = 0
	fails = 0
	closing_only = FALSE
	step_is_clamp = FALSE
	prev_sig = null
	retry_time = 0
	npc_claim_box(patient, brain)

/datum/npc_borg_job/surgeon/proc/hold_open_patient(var/reason)
	warn_once("surg_open_[ref(patient)]", "CANNOT CLOSE the open incision on [patient ? patient.name : "its patient"] ([reason]); staying with the patient. A surgeon is needed.")
	retry_time = world.time + NPC_MED_SURGERY_RETRY

/datum/npc_borg_job/surgeon/work()
	if(stopped() || !brain.actor)
		return
	if(body.forbidden_areas != npc_med_forbidden_areas() && !length(body.forbidden_areas))
		body.forbidden_areas = npc_med_forbidden_areas()
	switch(state)
		if(SURG_STATE_RESOLVE)
			st_resolve()
		if(SURG_STATE_IDLE)
			st_idle()
		if(SURG_STATE_FETCH)
			st_fetch()
		if(SURG_STATE_SEDATE)
			st_sedate()
		if(SURG_STATE_SETUP)
			st_setup()
		if(SURG_STATE_STEP)
			st_step()

/datum/npc_borg_job/surgeon/proc/st_resolve()
	resolve()
	state = SURG_STATE_IDLE

/datum/npc_borg_job/surgeon/proc/st_idle()
	if(!resolved)
		resolve()
	var/datum/npc_surgery_order/queued = null
	if(SSnpc_units && SSnpc_units.dispatcher && body)
		var/list/orders = SSnpc_units.dispatcher.surgery_orders
		for(var/i = length(orders) to 1 step -1)
			var/datum/npc_surgery_order/O = orders[i]
			if(!O || O.gcDestroyed)
				orders.Cut(i, i + 1)
				continue
			if((O.status in list(NPC_SURG_ORDER_QUEUED, NPC_SURG_ORDER_WAITING)) && (!O.patient || O.patient.gcDestroyed || O.patient.stat == DEAD || npc_med_is_forbidden_atom(O.patient)))
				O.status = NPC_SURG_ORDER_FAILED
				O.status_detail = "patient unavailable"
				O.finished_at = world.time
		for(var/datum/npc_surgery_order/O in orders)
			if(!(O.status in list(NPC_SURG_ORDER_QUEUED, NPC_SURG_ORDER_WAITING)))
				continue
			if(O.assigned_brain && O.assigned_brain != brain)
				continue
			var/mob/living/carbon/human/H = O.patient
			if(!H || H.z != body.z || !npc_med_is_medbay_area(get_area(H)))
				continue
			if(npc_box_taken(H, brain))
				continue
			var/is_open = npc_surg_order_open(H, O.op_id, O.zone)
			if(!is_open && !npc_med_patient_anesthetized(H) && !O.auto_sedate)
				O.status = NPC_SURG_ORDER_WAITING
				O.status_detail = "waiting for anaesthesia"
				continue
			var/err = npc_surg_validate_order(H, O.op_id, O.zone)
			if(err && !is_open)
				O.status = NPC_SURG_ORDER_FAILED
				O.status_detail = err
				O.finished_at = world.time
				continue
			queued = O
			break
	if(queued)
		claim_order(queued)
		state = SURG_STATE_SETUP
		return
	if(deployed_bed)
		var/obj/structure/bed/roller/bed_ref = deployed_bed
		if(!npc_med_stow_roller_bed(brain, bed_ref, last_bed_patient))
			return
		if(optable == bed_ref)
			optable = null
		deployed_bed = null
		last_bed_patient = null
		bed_state["bed"] = null
		bed_state["patient"] = null
	if(npc_med_restock_roller_bed(brain, bed_state))
		return
	if(world.time < next_patient_scan)
		return
	next_patient_scan = world.time + NPC_MED_SCAN_INTERVAL
	var/mob/living/carbon/human/best = null
	var/best_on_table = FALSE
	var/best_prio = 0
	for(var/mob/living/carbon/human/H in living_mob_list)
		if(H.gcDestroyed || H.z != body.z || H.stat == DEAD)
			continue
		if(!npc_med_is_medbay_area(get_area(H)) || npc_med_is_forbidden_atom(H))
			continue
		if(npc_box_taken(H, brain))
			continue
		if(brain && brain.memory && brain.memory.is_blacklisted(H))
			continue
		var/datum/organ/external/limb = npc_med_find_surgery_limb(H)
		if(!limb)
			continue
		if(limb.open <= 0 && !npc_med_patient_anesthetized(H))
			continue
		var/on_table = npc_med_on_surgery_surface(H)
		var/prio = (limb.open > 0) ? NPC_MED_SURGERY_PRIO_OPEN : NPC_MED_SURGERY_PRIO_OTHER
		if(!best || (on_table && !best_on_table) || (on_table == best_on_table && prio > best_prio))
			best = H
			best_on_table = on_table
			best_prio = prio
	if(best)
		var/datum/organ/external/target_limb = npc_med_find_surgery_limb(best)
		var/datum/npc_surgery_order/trauma = new()
		trauma.patient = best
		trauma.patient_name = best.real_name
		trauma.op_id = NPC_SURG_OP_TRAUMA
		trauma.zone = target_limb ? target_limb.name : null
		trauma.ordered_by = "autonomous triage"
		trauma.created_at = world.time
		claim_order(trauma)
		state = SURG_STATE_SETUP

/datum/npc_borg_job/surgeon/proc/st_fetch()
	if(!active_order || !patient || patient.gcDestroyed || patient.stat == DEAD || npc_med_is_forbidden_atom(patient))
		release_order(NPC_SURG_ORDER_FAILED, "patient unavailable")
		state = SURG_STATE_IDLE
		return
	if(active_order.status == NPC_SURG_ORDER_CANCELED)
		release_order(NPC_SURG_ORDER_CANCELED, active_order.status_detail)
		state = SURG_STATE_IDLE
		return
	var/obj/item/weapon/gripper/organ/OG = brain.actor.module_item(/obj/item/weapon/gripper/organ)
	if(!OG)
		release_order(NPC_SURG_ORDER_WAITING, "needs organ gripper upgrade")
		state = SURG_STATE_IDLE
		return
	if(OG.wrapped && OG.wrapped.loc == OG)
		if(npc_surg_item_matches(OG.wrapped, patient, active_order.op_id, active_order.zone))
			if(opened_freezer && !opened_freezer.gcDestroyed && opened_freezer.opened)
				if(!body.Adjacent(opened_freezer))
					brain.actor.api_walk_beside(opened_freezer, NPC_ROUTE_WALK)
					return
				brain.actor.api_click_empty(opened_freezer)
				opened_freezer = null
			state = SURG_STATE_SETUP
			return
		brain.actor.hold_module(OG)
		brain.actor.api_gripper_drop()
		return
	if(!fetch_item || fetch_item.gcDestroyed || !npc_surg_item_matches(fetch_item, patient, active_order.op_id, active_order.zone))
		fetch_item = null
		fetch_container = null
		var/best_prio = 0
		var/best_freezer = FALSE
		var/best_dist = INFINITY
		var/turf/anchor = get_turf(body)
		for(var/list/entry in npc_surg_medbay_stock(body.z))
			var/obj/item/cand = entry["item"]
			if(!npc_surg_item_matches(cand, patient, active_order.op_id, active_order.zone))
				continue
			if(brain.memory && brain.memory.is_blacklisted(cand))
				continue
			var/obj/structure/closet/cont = entry["container"]
			if(cont && brain.memory && brain.memory.is_blacklisted(cont))
				continue
			var/atom/dest = cont ? cont : cand
			var/prio = entry["prio"]
			var/is_frz = entry["is_freezer"]
			var/d = anchor ? get_dist(anchor, dest) : 0
			if(!fetch_item || prio > best_prio || (prio == best_prio && is_frz && !best_freezer) || (prio == best_prio && is_frz == best_freezer && d < best_dist))
				fetch_item = cand
				fetch_container = cont
				best_prio = prio
				best_freezer = is_frz
				best_dist = d
		if(!fetch_item)
			release_order(NPC_SURG_ORDER_WAITING, "no replacement [active_order.op_id == NPC_SURG_OP_REPLACE_ORGAN ? active_order.zone : parse_zone(active_order.zone)] in Medbay")
			state = SURG_STATE_IDLE
			return
	if(fetch_container && !fetch_container.gcDestroyed && fetch_item.loc == fetch_container && !fetch_container.opened)
		if(!body.Adjacent(fetch_container))
			brain.actor.api_walk_beside(fetch_container, NPC_ROUTE_WALK)
			return
		if(HAS_MODULE_QUIRK(body, fetch_container.required_quirk))
			brain.actor.api_click_empty(fetch_container)
		else if(brain.actor.hold_module(OG))
			brain.actor.api_use_with(OG, fetch_container)
		if(fetch_container.opened && istype(fetch_container, /obj/structure/closet/crate/freezer/surgery))
			opened_freezer = fetch_container
		if(!fetch_container.opened && brain.memory)
			brain.memory.note_unreachable(fetch_container)
			fetch_item = null
			fetch_container = null
		return
	if(isturf(fetch_item.loc))
		if(!body.Adjacent(fetch_item))
			brain.actor.api_walk_beside(fetch_item, NPC_ROUTE_WALK)
			return
		if(brain.actor.hold_module(OG))
			brain.actor.api_use_gripper(fetch_item)
		return
	fetch_item = null
	fetch_container = null

/datum/npc_borg_job/surgeon/proc/st_sedate()
	if(!active_order || !patient || patient.gcDestroyed || patient.stat == DEAD || npc_med_is_forbidden_atom(patient))
		release_order(NPC_SURG_ORDER_FAILED, "patient unavailable")
		state = SURG_STATE_IDLE
		return
	if(active_order.status == NPC_SURG_ORDER_CANCELED)
		if(sedate_sleeper && !sedate_sleeper.gcDestroyed && sedate_sleeper.occupant == patient && !body.Adjacent(sedate_sleeper))
			brain.actor.api_walk_beside(sedate_sleeper, NPC_ROUTE_WALK)
			return
		release_order(NPC_SURG_ORDER_CANCELED, active_order.status_detail)
		state = SURG_STATE_IDLE
		return
	var/in_sleeper = (sedate_sleeper && !sedate_sleeper.gcDestroyed && sedate_sleeper.occupant == patient)
	if(npc_med_patient_anesthetized(patient) && (!in_sleeper || patient.sleeping >= NPC_SURG_SEDATE_READY_SLEEP || patient.stat != CONSCIOUS || !patient.feels_pain()))
		if(in_sleeper)
			if(!npc_in_reach(body, sedate_sleeper))
				brain.actor.api_walk_beside(sedate_sleeper, NPC_ROUTE_WALK)
				return
			brain.actor.api_ui(sedate_sleeper, list("eject" = NPC_HREF_ON))
			return
		sedate_sleeper = null
		sedate_since = 0
		state = SURG_STATE_SETUP
		return
	if(istype(patient.loc, /obj/machinery/sleeper))
		var/obj/machinery/sleeper/cur_sl = patient.loc
		if(!(cur_sl.stat & (NOPOWER|BROKEN|FORCEDISABLE)) && (STOXIN2 in cur_sl.available_options))
			sedate_sleeper = cur_sl
	if(!sedate_sleeper || sedate_sleeper.gcDestroyed || (sedate_sleeper.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || (sedate_sleeper.occupant && sedate_sleeper.occupant != patient) || !(STOXIN2 in sedate_sleeper.available_options))
		sedate_sleeper = null
		var/turf/anchor = get_turf(body)
		var/best_dist = INFINITY
		for(var/obj/machinery/sleeper/SL in npc_med_machines())
			if(SL.gcDestroyed || !isturf(SL.loc) || SL.z != body.z || istype(SL, /obj/machinery/sleeper/mancrowave))
				continue
			if((SL.stat & (NOPOWER|BROKEN|FORCEDISABLE)) || (SL.occupant && SL.occupant != patient))
				continue
			if(!(STOXIN2 in SL.available_options) || npc_med_is_forbidden_atom(SL) || !npc_med_is_medbay_area(get_area(SL)))
				continue
			if(brain.memory && brain.memory.is_blacklisted(SL))
				continue
			var/turf/stand = npc_med_standable_for(SL, anchor)
			if(!stand || npc_med_is_forbidden_area(get_area(stand)))
				continue
			if(brain.memory && brain.memory.is_blacklisted(stand))
				continue
			var/d = anchor ? get_dist(anchor, SL) : 0
			if(!sedate_sleeper || d < best_dist)
				sedate_sleeper = SL
				best_dist = d
	if(!sedate_sleeper)
		release_order(NPC_SURG_ORDER_WAITING, "no sleeper available for sedation")
		state = SURG_STATE_IDLE
		return
	if(sedate_sleeper.occupant != patient)
		if(!npc_med_patient_can_be_moved(patient))
			if(body.pulling == patient)
				brain.actor.api_release()
			release_order(NPC_SURG_ORDER_WAITING, "waiting for patient to lie down for sedation")
			state = SURG_STATE_IDLE
			return
		bed_state["bed"] = deployed_bed
		bed_state["patient"] = last_bed_patient
		var/move_res = npc_med_move_patient_to(brain, patient, sedate_sleeper, bed_state)
		deployed_bed = bed_state["bed"]
		last_bed_patient = bed_state["patient"]
		if(move_res == NPC_MED_MOVE_DELIVERED)
			sedate_since = world.time
		else if(move_res == NPC_MED_MOVE_FAILED)
			release_order(NPC_SURG_ORDER_WAITING, "could not move patient to sleeper")
			state = SURG_STATE_IDLE
		return
	if(deployed_bed)
		if(!npc_med_stow_roller_bed(brain, deployed_bed))
			return
		deployed_bed = null
		last_bed_patient = null
		bed_state["bed"] = null
		bed_state["patient"] = null
	if(!sedate_since)
		sedate_since = world.time
	if(!npc_in_reach(body, sedate_sleeper))
		brain.actor.api_walk_beside(sedate_sleeper, NPC_ROUTE_WALK)
		return
	if(world.time >= sedate_since + NPC_SURG_SEDATE_TIMEOUT)
		brain.actor.api_ui(sedate_sleeper, list("eject" = NPC_HREF_ON))
		release_order(NPC_SURG_ORDER_WAITING, "sedation timed out")
		state = SURG_STATE_IDLE
		return
	if(sedate_sleeper.sedativeblock)
		return
	if(patient.reagents && patient.reagents.get_reagent_amount(STOXIN2) < NPC_SURG_SEDATE_MIN_AMOUNT)
		brain.actor.api_ui(sedate_sleeper, list("chemical" = STOXIN2, "amount" = "[NPC_SURG_SEDATE_DOSE]"))

/datum/npc_borg_job/surgeon/proc/st_setup()
	if(!active_order || !patient || patient.gcDestroyed || patient.stat == DEAD || npc_med_is_forbidden_atom(patient))
		release_order(NPC_SURG_ORDER_FAILED, "patient unavailable")
		state = SURG_STATE_IDLE
		return
	var/is_open = is_patient_open()
	if(active_order.status == NPC_SURG_ORDER_CANCELED)
		if(!is_open)
			release_order(NPC_SURG_ORDER_CANCELED, active_order.status_detail)
			state = SURG_STATE_IDLE
			return
		closing_only = TRUE
	if(world.time < retry_time)
		return
	var/done_zone = npc_surg_order_zone(active_order.op_id, active_order.zone)
	var/datum/organ/external/done_organ = done_zone ? patient.get_organ(done_zone) : null
	var/is_done = FALSE
	switch(active_order.op_id)
		if(NPC_SURG_OP_TRAUMA)
			is_done = done_organ ? (!npc_med_limb_needs_surgery(patient, done_organ) && done_organ.open <= 0) : !npc_med_find_surgery_limb(patient)
		if(NPC_SURG_OP_EYES)
			is_done = active_order.started_cut && patient.op_stage.eyes == 0
		if(NPC_SURG_OP_FACE)
			is_done = active_order.started_cut && patient.op_stage.face == 0
		if(NPC_SURG_OP_REMOVE_EMBRYO)
			is_done = !(locate(/obj/item/alien_embryo) in patient) && (!done_organ || done_organ.open <= 0)
		if(NPC_SURG_OP_REMOVE_IMPLANT)
			is_done = done_organ && !length(done_organ.implants) && !done_organ.hidden && done_organ.open <= 0
		if(NPC_SURG_OP_PREP_STUMP)
			is_done = done_organ && (done_organ.status & ORGAN_ATTACHABLE) && done_organ.open <= 0
		if(NPC_SURG_OP_ATTACH_LIMB)
			is_done = done_organ && !(done_organ.status & ORGAN_DESTROYED)
		if(NPC_SURG_OP_REPLACE_ORGAN)
			var/parent_zone = npc_surg_organ_parent_zone(patient, done_zone)
			var/datum/organ/external/PO = parent_zone ? patient.get_organ(parent_zone) : null
			var/datum/organ/internal/cur_org = patient.internal_organs_by_name ? patient.internal_organs_by_name[done_zone] : null
			is_done = active_order.swapped_organ && cur_org && !(cur_org.status & ORGAN_CUT_AWAY) && (!PO || PO.open <= 0)
		if(NPC_SURG_OP_AMPUTATE)
			is_done = done_organ && (done_organ.status & ORGAN_DESTROYED)
		if(NPC_SURG_OP_GENDER)
			is_done = active_order.target_gender && patient.gender == active_order.target_gender && !patient.op_stage.genitals && (!done_organ || done_organ.open <= 0)
	if(is_done)
		release_order(NPC_SURG_ORDER_DONE, "completed")
		state = SURG_STATE_IDLE
		return
	if(!closing_only && (active_order.op_id == NPC_SURG_OP_ATTACH_LIMB || (active_order.op_id == NPC_SURG_OP_REPLACE_ORGAN && !active_order.swapped_organ)))
		var/obj/item/weapon/gripper/organ/OG = brain.actor.module_item(/obj/item/weapon/gripper/organ)
		if(!OG)
			release_order(NPC_SURG_ORDER_WAITING, "needs organ gripper upgrade")
			state = SURG_STATE_IDLE
			return
		var/has_match = (OG.wrapped && OG.wrapped.loc == OG && npc_surg_item_matches(OG.wrapped, patient, active_order.op_id, active_order.zone)) ? TRUE : FALSE
		if(!has_match)
			if(is_open)
				closing_only = TRUE
			else
				state = SURG_STATE_FETCH
				return
	if(!npc_med_patient_anesthetized(patient))
		if(!is_open)
			if(active_order.auto_sedate)
				sedate_since = 0
				state = SURG_STATE_SEDATE
				return
			warn_once("surg_awake_[ref(patient)]", "[patient.name] is conscious; waiting for anaesthesia before operating.")
			release_order(NPC_SURG_ORDER_WAITING, "waiting for anaesthesia")
			state = SURG_STATE_IDLE
			return
		warn_once("surg_woke_[ref(patient)]", "[patient.name] woke with an open incision; closing it without anaesthesia.")
		closing_only = TRUE
	if(deployed_bed && (deployed_bed.gcDestroyed || !isturf(deployed_bed.loc) || deployed_bed.z != body.z))
		npc_release_box(deployed_bed, brain)
		if(optable == deployed_bed)
			optable = null
		deployed_bed = null
		bed_state["bed"] = null
		bed_state["scan_at"] = 0
	if(optable)
		var/optable_invalid = (optable.gcDestroyed || !isturf(optable.loc) || optable.z != body.z)
		if(!optable_invalid && istype(optable, /obj/machinery/optable))
			var/obj/machinery/optable/OT = optable
			if(OT.stat & (BROKEN|FORCEDISABLE))
				optable_invalid = TRUE
		if(!optable_invalid)
			for(var/mob/living/carbon/human/occ in optable.loc)
				if(occ != patient)
					optable_invalid = TRUE
					break
		if(optable_invalid)
			optable = null
	if(!optable)
		optable = npc_med_find_optable(body.z, get_turf(body), brain, patient)
	if(!optable || optable.gcDestroyed)
		if(deployed_bed && !deployed_bed.gcDestroyed && isturf(deployed_bed.loc) && deployed_bed.z == body.z && npc_med_is_medbay_area(get_area(deployed_bed)) && !npc_med_is_forbidden_atom(deployed_bed))
			var/list/b_occ = deployed_bed.get_locked(deployed_bed.mob_lock_type)
			if(!length(b_occ) || (length(b_occ) == 1 && b_occ[1] == patient))
				optable = deployed_bed
	if(!optable || optable.gcDestroyed)
		var/obj/item/robot_rack/bed/rack = brain.actor.module_item(/obj/item/robot_rack/bed)
		if(rack && !length(rack.held) && npc_med_restock_roller_bed(brain, bed_state))
			return
		if(rack && length(rack.held) > 0)
			if(!body.Adjacent(patient))
				brain.actor.api_walk_beside(patient, NPC_ROUTE_WALK)
				return
			var/turf/drop_t = get_turf(body)
			if(drop_t && npc_med_is_medbay_area(get_area(drop_t)) && !npc_med_is_forbidden_atom(drop_t))
				var/obj/structure/bed/roller/candidate = rack.held[length(rack.held)]
				if(brain.actor.hold_module(rack))
					brain.actor.api_use_in_hand(rack)
				if(candidate && isturf(candidate.loc))
					npc_claim_box(candidate, brain)
					deployed_bed = candidate
					optable = candidate
					last_bed_patient = patient
				return
	if(!optable || optable.gcDestroyed)
		if(is_open)
			hold_open_patient("no operating table")
			return
		release_order(NPC_SURG_ORDER_FAILED, "no operating table available")
		state = SURG_STATE_IDLE
		return
	var/using_roller = istype(optable, /obj/structure/bed/roller) ? TRUE : FALSE
	if(!npc_med_on_surgery_surface(patient, using_roller))
		if(!npc_med_patient_can_be_moved(patient))
			if(is_open)
				hold_open_patient("patient left the table")
				return
			release_order(NPC_SURG_ORDER_WAITING, "waiting for patient on table")
			state = SURG_STATE_IDLE
			return
		if(using_roller)
			if(last_bed_patient != patient && optable == deployed_bed)
				last_bed_patient = patient
			if(npc_med_load_onto_roller_bed(brain, patient, optable, NPC_ROUTE_WALK) == NPC_MED_MOVE_FAILED)
				if(is_open)
					hold_open_patient("could not move patient to bed")
					return
				release_order(NPC_SURG_ORDER_FAILED, "could not move patient to bed")
				state = SURG_STATE_IDLE
			return
		bed_state["bed"] = deployed_bed
		bed_state["patient"] = last_bed_patient
		var/move_opt = npc_med_move_patient_to(brain, patient, optable, bed_state)
		deployed_bed = bed_state["bed"]
		last_bed_patient = bed_state["patient"]
		if(move_opt == NPC_MED_MOVE_FAILED)
			if(is_open)
				hold_open_patient("could not move patient to table")
				return
			release_order(NPC_SURG_ORDER_FAILED, "could not move patient to table")
			state = SURG_STATE_IDLE
		return
	if(!using_roller && !is_open && deployed_bed && deployed_bed != optable)
		if(!npc_med_stow_roller_bed(brain, deployed_bed))
			return
		deployed_bed = null
		last_bed_patient = null
		bed_state["bed"] = null
		bed_state["patient"] = null
	if(!npc_in_reach(body, patient))
		brain.actor.api_walk_beside(patient, NPC_ROUTE_WALK)
		return
	if(steps_done >= NPC_MED_SURGERY_MAX_STEPS || fails >= NPC_MED_SURGERY_FAIL_LIMIT)
		closing_only = TRUE
		if(!is_open)
			release_order(NPC_SURG_ORDER_FAILED, "surgery safety cap reached")
			state = SURG_STATE_IDLE
			return
	var/list/plan = npc_surg_plan_order_step(body, patient, active_order, closing_only)
	if(!plan)
		if(is_open && !closing_only)
			closing_only = TRUE
			plan = npc_surg_plan_order_step(body, patient, active_order, TRUE)
		if(!plan)
			if(is_open)
				hold_open_patient("no closing step available")
				return
			if(closing_only)
				if(active_order.auto_sedate && !npc_med_patient_anesthetized(patient) && fails < NPC_MED_SURGERY_FAIL_LIMIT && steps_done < NPC_MED_SURGERY_MAX_STEPS && active_order.status != NPC_SURG_ORDER_CANCELED)
					closing_only = FALSE
					sedate_since = 0
					state = SURG_STATE_SEDATE
					return
				if(!npc_med_patient_anesthetized(patient))
					release_order(NPC_SURG_ORDER_WAITING, "closed incision; waiting for anaesthesia")
				else
					release_order(NPC_SURG_ORDER_FAILED, "closed incision; could not complete surgery")
				state = SURG_STATE_IDLE
				return
			release_order(NPC_SURG_ORDER_FAILED, "no surgery step available")
			state = SURG_STATE_IDLE
			return
	if(is_open && fails >= NPC_MED_SURGERY_FAIL_LIMIT)
		hold_open_patient("closing the wound keeps failing")
	var/plan_zone = plan["zone"]
	last_step_zone = plan_zone
	prev_sig = npc_med_limb_surgery_sig(patient, plan_zone)
	step_is_clamp = istype(plan["step"], /datum/surgery_step/generic/clamp_bleeders) ? TRUE : FALSE
	step_is_replace = istype(plan["step"], /datum/surgery_step/internal/replace_organ) ? TRUE : FALSE
	if(!brain.actor.api_surgery_step(plan["tool"], patient, plan_zone, closing_only && is_open, using_roller, plan["organ"]))
		fails++
		if(fails >= NPC_MED_SURGERY_FAIL_LIMIT)
			closing_only = TRUE
		return
	state = SURG_STATE_STEP

/datum/npc_borg_job/surgeon/proc/st_step()
	if(brain.actor.busy)
		return
	if(!active_order || !patient || patient.gcDestroyed)
		release_order(NPC_SURG_ORDER_FAILED, "patient lost during operation")
		state = SURG_STATE_IDLE
		return
	if(step_is_replace && active_order.op_id == NPC_SURG_OP_REPLACE_ORGAN && patient.internal_organs_by_name && patient.internal_organs_by_name[active_order.zone])
		active_order.swapped_organ = TRUE
	step_is_replace = FALSE
	if(active_order.op_id == NPC_SURG_OP_EYES && patient.op_stage.eyes > 0)
		active_order.started_cut = TRUE
	else if(active_order.op_id == NPC_SURG_OP_FACE && patient.op_stage.face > 0)
		active_order.started_cut = TRUE
	var/cur_sig = last_step_zone ? npc_med_limb_surgery_sig(patient, last_step_zone) : ""
	var/progressed = (cur_sig != prev_sig) ? TRUE : FALSE
	if(!progressed && step_is_clamp && last_step_zone && !npc_med_limb_is_bleeding(patient, last_step_zone))
		progressed = TRUE
	if(progressed)
		steps_done++
	else
		fails++
		if(fails >= NPC_MED_SURGERY_FAIL_LIMIT)
			warn_once("surg_fail_[ref(patient)]", "surgery on [patient.name] hit failure limit ([fails]); switching to close.")
			closing_only = TRUE
	state = SURG_STATE_SETUP

/datum/npc_borg_job/surgeon/at_recharge_area()
	return body && home_z() && body.z == home_z()

/datum/npc_borg_job/surgeon/home_z()
	if(body && body.npc_dock && !body.npc_dock.gcDestroyed)
		return body.npc_dock.z
	return body ? body.z : 0

/datum/npc_borg_job/surgeon/retreat_turf()
	return home_turf

/datum/npc_borg_job/surgeon/return_time_ds()
	if(!body || !body.npc_dock)
		return 0
	if(body.z == body.npc_dock.z)
		var/obj/machinery/recharge_station/npc_dock/dock = body.npc_dock
		if(return_route_dock != dock || world.time >= return_route_time + NPC_RETURN_ROUTE_REFRESH)
			return_route_dock = dock
			return_route_time = world.time
			var/turf/stand = npc_standable_near(get_turf(dock))
			var/list/route = (stand && isturf(body.loc)) ? npc_find_path(body, stand, NPC_PATH_NODE_LIMIT, body) : null
			return_route_len = length(route)
		var/tiles = return_route_len ? return_route_len : get_dist(body, dock) * NPC_DIG_DETOUR_FACTOR
		return tiles * NPC_RETURN_DS_PER_TILE
	return 0

/datum/npc_borg_job/surgeon/defers_recharge()
	return is_patient_open()
