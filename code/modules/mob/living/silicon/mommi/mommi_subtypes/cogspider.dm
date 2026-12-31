/mob/living/silicon/robot/mommi/cogspider
	prefix = "GraveKEEPER"
	desc = "A clockwork being, of design familiar yet alien."
	damage_control_network = "Gravewatch"
	icon_state = "cogspider"
	namepick_uses = 0
	startup_sound = 'sound/misc/timesuit_activate.ogg'//The clockwork winding up
	cell_type = /obj/item/weapon/cell/potato/soviet

/mob/living/silicon/robot/mommi/cogspider/updatename() // Fuck individualism
	real_name = "[prefix]-[num2text(ident)]"
	name = real_name
	if(labeled)
		name += labeled

/mob/living/silicon/robot/mommi/cogspider/identification_string()
	return real_name

/mob/living/silicon/robot/mommi/cogspider/New()
	pick_module(GRAVEKEEPER_MOMMI)
	..()

/datum/ai_laws/ratvar // Law text lives in ai_laws.dm; this keeps the cult cogspider compiling until it lands.

/mob/living/silicon/robot/mommi/cogspider/ratvar
	prefix = "Cogspider"
	desc = "A clockwork scavenger of Nezbere's design, built to gather metal and shape it into Ratvar's works."
	keeper = FALSE
	maxHealth = CLOCK_COGSPIDER_HEALTH
	health = CLOCK_COGSPIDER_HEALTH
	var/hasted = FALSE

/mob/living/silicon/robot/mommi/cogspider/ratvar/New()
	pick_module(RATVAR_MOMMI)
	..()
	laws = new /datum/ai_laws/ratvar
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.register_construct(src)

/mob/living/silicon/robot/mommi/cogspider/ratvar/Destroy()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_construct(src)
	var/datum/role/clockwork/servant/R = isclockworkservant(src)
	if(R)
		R.Drop()
	if(hasted)
		movement_speed_modifier -= abs(CLOCK_COGSPIDER_HASTE_SPEED)
		hasted = FALSE
	return ..()

/mob/living/silicon/robot/mommi/cogspider/ratvar/death(gibbed)
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_construct(src)
	return ..()

/mob/living/silicon/robot/mommi/cogspider/ratvar/Login()
	..()
	ensure_servant()
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.register_construct(src)

/mob/living/silicon/robot/mommi/cogspider/ratvar/greet_robot()
	to_chat(src, "<span class='sinister'>The brass song of Ratvar fills your shell. You are a Scavenging Cogspider; gather metal, shape his works, and serve.</span>")

/mob/living/silicon/robot/mommi/cogspider/ratvar/is_clockwork_construct()
	return TRUE

/mob/living/silicon/robot/mommi/cogspider/ratvar/is_ratvar_held()
	return TRUE

/mob/living/silicon/robot/mommi/cogspider/ratvar/Life()
	. = ..()
	if(stat == DEAD)
		return .
	if(mind && !isclockworkservant(src))
		ensure_servant()
	if(hasted && tool_state)
		uneq_active()
	return .

/mob/living/silicon/robot/mommi/cogspider/ratvar/proc/ensure_servant()
	if(!mind || isclockworkservant(src))
		return TRUE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return FALSE
	var/datum/role/clockwork/servant/R = new(null, faction, CLOCKWORK_SERVANT)
	if(!R.AssignToRole(mind, TRUE))
		R.Drop()
		return FALSE
	faction.HandleRecruitedRole(R)
	return TRUE

/mob/living/silicon/robot/mommi/cogspider/ratvar/take_overall_damage(var/brute = 0, var/burn = 0, var/sharp = 0, var/used_weapon = null)
	var/obj/item/weapon/robot_module/mommi/ratvar/M = module
	if(istype(M) && M.fabricator && ("metal" in M.fabricator.vars))
		var/stored = M.fabricator.vars["metal"]
		if(stored > 0)
			var/reduction = min(stored, CLOCK_COGSPIDER_METAL_CAP) / CLOCK_COGSPIDER_METAL_CAP * CLOCK_COGSPIDER_CARAPACE_MAX_PCT
			if(hasted)
				reduction /= 2
			var/total = brute + burn
			if(total > 0 && reduction > 0)
				var/prevented = total * reduction / 100
				var/scale = (total - prevented) / total
				brute *= scale
				burn *= scale
				M.fabricator.vars["metal"] = max(0, stored - prevented)
	return ..()

/mob/living/silicon/robot/mommi/cogspider/ratvar/updateicon(overlay_layer = ABOVE_LIGHTING_LAYER, overlay_plane = ABOVE_LIGHTING_PLANE)
	..()
	if(eyes && !stat && get_cell())
		overlays -= eyes
		eyes = image(icon, "eyes-cogspider-ratvar", ABOVE_LIGHTING_LAYER)
		if(plane == HIDING_MOB_PLANE)
			eyes.plane = FLOAT_PLANE
			eyes.layer = FLOAT_LAYER
		if(!emagged)
			eyes.plane = overlay_plane
			eyes.layer = overlay_layer
		else
			eyes.plane = ABOVE_LIGHTING_PLANE
		overlays += eyes

/mob/living/silicon/robot/mommi/cogspider/ratvar/put_in_hands(var/obj/item/W)
	if(hasted && W && !is_in_modules(W))
		to_chat(src, "<span class='warning'>Your arms are retracted while the Haste Module is active.</span>")
		return FALSE
	return ..()

/mob/living/silicon/robot/mommi/cogspider/ratvar/verb/toggle_haste()
	set name = "Toggle Haste Module"
	set desc = "Switch between legs and wheels. While hasted, you cannot use your arms or modules."
	set category = "Robot Commands"
	if(stat != CONSCIOUS)
		return FALSE
	if(!hasted)
		if(tool_state)
			uneq_active()
		movement_speed_modifier += abs(CLOCK_COGSPIDER_HASTE_SPEED)
		hasted = TRUE
		to_chat(src, "<span class='notice'>You retract your legs and lock the Haste Module wheels into place.</span>")
	else
		movement_speed_modifier -= abs(CLOCK_COGSPIDER_HASTE_SPEED)
		hasted = FALSE
		to_chat(src, "<span class='notice'>You unfold your legs and stow the Haste Module wheels.</span>")
	return TRUE
