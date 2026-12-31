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
	var/construct_registered = FALSE
	var/servant_attempted = FALSE

/mob/living/silicon/robot/mommi/cogspider/ratvar/New()
	pick_module(RATVAR_MOMMI)
	..()
	if(!mommi_laws["Ratvar"])
		laws = new /datum/ai_laws/ratvar
	register_construct_once()

/mob/living/silicon/robot/mommi/cogspider/ratvar/Destroy()
	unregister_construct_once()
	var/datum/role/clockwork/servant/R = isclockworkservant(src)
	if(R)
		R.Drop()
	return ..()

/mob/living/silicon/robot/mommi/cogspider/ratvar/death(gibbed)
	unregister_construct_once()
	return ..()

/mob/living/silicon/robot/mommi/cogspider/ratvar/Login()
	..()
	ensure_servant()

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
	if(mind && !isclockworkservant(src) && !servant_attempted)
		ensure_servant()
	if(hasted && tool_state)
		uneq_active()
	return .

/mob/living/silicon/robot/mommi/cogspider/ratvar/proc/register_construct_once()
	if(construct_registered)
		return
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return
	faction.register_construct(src)
	construct_registered = TRUE

/mob/living/silicon/robot/mommi/cogspider/ratvar/proc/unregister_construct_once()
	if(!construct_registered)
		return
	construct_registered = FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.unregister_construct(src)

/mob/living/silicon/robot/mommi/cogspider/ratvar/proc/ensure_servant()
	if(!mind)
		return FALSE
	if(isclockworkservant(src))
		return TRUE
	if(servant_attempted)
		return FALSE
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(!faction)
		return FALSE
	servant_attempted = TRUE
	if(!faction.add_servant(src, CLOCK_SERVANT_SOURCE_CONSTRUCT))
		return FALSE
	log_game("[key_name(src)] was bound as a clockwork cogspider servant.")
	return TRUE

/mob/living/silicon/robot/mommi/cogspider/ratvar/proc/carapace_damage(var/brute, var/burn)
	var/obj/item/weapon/robot_module/mommi/ratvar/M = module
	if(!istype(M) || !M.fabricator || M.fabricator.metal <= 0 || M.fabricator.metal_capacity <= 0)
		return list(brute, burn)
	var/fraction = min(M.fabricator.metal, M.fabricator.metal_capacity) / M.fabricator.metal_capacity
	var/reduction = fraction * CLOCK_COGSPIDER_CARAPACE_MAX_PCT
	if(hasted)
		reduction /= 2
	var/scale = (100 - reduction) / 100
	return list(brute * scale, burn * scale)

/mob/living/silicon/robot/mommi/cogspider/ratvar/take_overall_damage(var/brute = 0, var/burn = 0, var/used_weapon = null)
	var/list/damage = carapace_damage(brute, burn)
	return ..(damage[1], damage[2], used_weapon)

/mob/living/silicon/robot/mommi/cogspider/ratvar/take_organ_damage(var/brute = 0, var/burn = 0, var/ignore_inorganics = FALSE)
	var/list/damage = carapace_damage(brute, burn)
	return ..(damage[1], damage[2], ignore_inorganics)

/mob/living/silicon/robot/mommi/cogspider/ratvar/emag_act(var/mob/user)
	if(user)
		to_chat(user, "<span class='warning'>\The [src]'s brass casing shrugs off the card.</span>")
	playsound(src, 'sound/machines/buzz-sigh.ogg', 50, TRUE)
	return FALSE

/mob/living/silicon/robot/mommi/cogspider/ratvar/updateicon(overlay_layer = ABOVE_LIGHTING_LAYER, overlay_plane = ABOVE_LIGHTING_PLANE)
	..()
	if(eyes && !stat && get_cell())
		eyes.icon_state = has_icon(icon, "eyes-cogspider-ratvar") ? "eyes-cogspider-ratvar" : "eyes-cogspider"

/mob/living/silicon/robot/mommi/cogspider/ratvar/put_in_hands(var/obj/item/W)
	if(hasted && W)
		to_chat(src, "<span class='warning'>Your arms are retracted while the Haste Module is active.</span>")
		return FALSE
	return ..()

/mob/living/silicon/robot/mommi/cogspider/ratvar/Topic(href, href_list)
	if(hasted && href_list && (href_list["act"] || href_list["mod"]))
		to_chat(src, "<span class='warning'>Your arms are retracted while the Haste Module is active.</span>")
		return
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
		movement_speed_modifier *= CLOCK_COGSPIDER_HASTE_SPEED
		hasted = TRUE
		to_chat(src, "<span class='notice'>You retract your legs and lock the Haste Module wheels into place.</span>")
	else
		movement_speed_modifier /= CLOCK_COGSPIDER_HASTE_SPEED
		hasted = FALSE
		to_chat(src, "<span class='notice'>You unfold your legs and stow the Haste Module wheels.</span>")
	return TRUE
