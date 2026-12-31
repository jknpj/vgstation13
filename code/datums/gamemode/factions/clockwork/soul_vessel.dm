/obj/item/device/mmi/posibrain/soul_vessel
	name = "soul vessel"

/obj/item/device/mmi/posibrain/soul_vessel/is_ratvar_held()
	return TRUE

/obj/item/device/mmi/posibrain/soul_vessel/proc/extract(mob/living/carbon/human/H, mob/user)
	return FALSE
