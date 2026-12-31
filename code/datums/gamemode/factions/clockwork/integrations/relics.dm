/datum/find/ratvar_relic
	find_ID = "ratvar_relic"
	anomaly_factor = 3
	apply_prefix = FALSE
	apply_material_decorations = FALSE
	apply_image_decorations = FALSE
	item_type = "relic"
	responsive_reagent = IRON

/datum/find/ratvar_relic/spawn_item()
	return new /obj/item/weapon/ratvar_relic

/obj/item/weapon/ratvar_relic
	name = "rusted brass fragment"
	desc = "A pitted, tarnished fragment of brass. It lies dead and silent."
	icon = 'icons/obj/clockwork/items.dmi'
	icon_state = "relic_belligerent"
	w_class = W_CLASS_SMALL

/obj/item/weapon/ratvar_relic/New()
	..()
	icon_state = "relic_[pick(CLOCK_COMPONENT_IDS)]"

/obj/item/weapon/ratvar_relic/attackby(obj/item/W, mob/user)
	if(istype(W, /obj/item/clockwork_slab))
		if(isclockworkservant(user))
			var/id = input(user, "Which aspect of Ratvar will the relic yield?", "Relic attunement") as null|anything in CLOCK_COMPONENT_IDS
			if(id)
				attune(user, W, id)
		return TRUE
	var/obj/item/tool/weldingtool/welder = W
	if(istype(welder) && welder.isOn() && user && user.mind && user.mind.assigned_role == "Chaplain")
		melt_to_slag(user)
		return TRUE
	return ..()

/obj/item/weapon/ratvar_relic/proc/attune(mob/living/user, obj/item/clockwork_slab/S, id)
	if(!id || !(id in CLOCK_COMPONENT_IDS))
		return FALSE
	if(!user || !S || !isclockworkservant(user) || !user.is_holding_item(S))
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return FALSE
	var/added = faction.add_components(id, CLOCK_RELIC_COMPONENTS)
	if(added <= 0)
		to_chat(user, "<span class='warning'>The relic shudders, but there is no room for its gifts.</span>")
		return FALSE
	playsound(src, 'sound/misc/buzzbeep.ogg', 50, TRUE)
	user.visible_message("<span class='brass'>The brass fragment crumbles in [user]'s hands.</span>", "<span class='brass'>The relic unwinds into threads of brass.</span>")
	log_admin("CLOCKWORK: [key_name(user)] attuned a Ratvarian relic into [added] [id] components.")
	message_admins("CLOCKWORK: [key_name(user)] attuned a Ratvarian relic into [added] [id] components. [formatJumpTo(src)]")
	qdel(src)
	return TRUE

/obj/item/weapon/ratvar_relic/proc/melt_to_slag(mob/user)
	var/turf/T = get_turf(src)
	if(!T)
		return FALSE
	new /obj/effect/decal/slag(T)
	playsound(T, 'sound/items/Welder2.ogg', 50, TRUE)
	if(user)
		user.visible_message("<span class='warning'>[user] melts [src] down into a puddle of slag.</span>", "<span class='warning'>You melt the brass fragment into worthless slag.</span>")
	log_admin("CLOCKWORK: [user ? key_name(user) : "something"] melted a Ratvarian relic to slag.")
	message_admins("CLOCKWORK: [user ? key_name(user) : "something"] melted a Ratvarian relic to slag. [formatJumpTo(src)]")
	qdel(src)
	return TRUE
