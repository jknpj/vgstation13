/obj/item/device/radio_jammer/clockwork_pulse
	name = "interdiction pulse"
	on = 1
	jam_radius = CLOCK_NZCRENTR_PULSE_RANGE
	invisibility = INVISIBILITY_MAXIMUM
	mouse_opacity = 0

/obj/item/device/radio_jammer/clockwork_pulse/New()
	..()
	radio_jammer_list += src

/obj/item/device/radio_jammer/clockwork_pulse/Destroy()
	radio_jammer_list -= src
	on = 0
	return ..()

/obj/item/device/radio_jammer/clockwork_pulse/process()
	return

/proc/clockwork_nzcrentr_manifested()
	for(var/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/N in living_mob_list)
		if(N.manifested && !QDELETED(N))
			return TRUE
	return FALSE

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr
	name = "Nzcrentr, the Primordial Thunderbolt"
	icon_state = "nzcrentr"
	icon_living = "nzcrentr"
	icon_dead = "nzcrentr"
	health = CLOCK_GENERAL_HEALTH_MEDIOCRE
	maxHealth = CLOCK_GENERAL_HEALTH_MEDIOCRE
	speed = CLOCK_GENERAL_SPEED_INCREDIBLE
	attacktext = "shocks"
	var/cable_diving = FALSE
	var/datum/powernet/cable_net = null
	var/obj/machinery/power/apc/cable_apc = null
	var/obj/item/device/radio_jammer/clockwork_pulse/pulse_jammer = null
	var/pulse_timer = null
	var/next_volt_void = 0

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/Destroy()
	end_pulse()
	clear_cable_state()
	cable_net = null
	cable_apc = null
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/abilities_blocked()
	return cable_diving

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/emp_act(severity)
	adjustBruteLoss(CLOCK_NZCRENTR_EMP_DRAIN)
	spark(src, 3, FALSE)
	return

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/Life()
	. = ..()
	if(stat == DEAD)
		return .
	if(health > maxHealth * CLOCK_NZCRENTR_TRUESIGHT_PCT / 100)
		see_invisible = SEE_INVISIBLE_LEVEL_TWO
	else
		see_invisible = SEE_INVISIBLE_LIVING
	if(cable_diving && cable_net)
		heal_overall_damage(CLOCK_NZCRENTR_CABLE_REGEN, 0)
	return .

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/say(message, bubble_type)
	if(!message || stat == DEAD)
		return
	message = sanitize_speech(message)
	message = capitalize(message)
	if(!message)
		return
	var/turf/T = get_turf(src)
	log_say("[key_name(src)] [T ? "(@[T.x],[T.y],[T.z])" : ""]: [message]")
	var/datum/faction/clockwork/faction = get_clockwork_faction()
	if(faction)
		faction.hierophant_send(src, message)
	if(T)
		T.visible_message("<span class='warning'>[pick("KRRRZSK", "BZZZT-CRACK", "THUNK-KRRR", "ZZZT-CHK")]!</span>", blind_message="<span class='warning'>You hear a crackling peal of thunder.</span>")

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/grant_abilities()
	add_general_action(new /datum/action/clockwork_general/nzcrentr_gateway(src))
	add_general_action(new /datum/action/clockwork_general/nzcrentr_shock(src))
	add_general_action(new /datum/action/clockwork_general/nzcrentr_volt_void(src))
	add_general_action(new /datum/action/clockwork_general/nzcrentr_pulse(src))
	add_general_action(new /datum/action/clockwork_general/nzcrentr_cable_diver(src))

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/proc/spend_health(cost)
	if(stat == DEAD || cost <= 0)
		return FALSE
	if(health <= cost)
		to_chat(src, "<span class='warning'>You lack the energy.</span>")
		return FALSE
	adjustBruteLoss(cost)
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/proc/direct_transmission(mob/living/target)
	if(!manifested || stat == DEAD || !target || QDELETED(target) || target == src || target.stat == DEAD || isclockworkservant(target))
		return FALSE
	if(get_dist(src, target) > CLOCK_GENERAL_ABILITY_RANGE)
		return FALSE
	if(!spend_health(CLOCK_NZCRENTR_SHOCK_COST))
		return FALSE
	target.adjustFireLoss(CLOCK_NZCRENTR_SHOCK)
	target.visible_message("<span class='warning'>Lightning arcs from [src] into [target]!</span>", "<span class='userdanger'>A bolt of lightning tears through you!</span>")
	add_attacklogs(src, target, "shocked with Direct Transmission", admin_warn = FALSE)
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/proc/volt_void()
	if(!manifested || stat == DEAD)
		return FALSE
	if(world.time < next_volt_void)
		return FALSE
	next_volt_void = world.time + CLOCK_NZCRENTR_VOLT_VOID_COOLDOWN
	var/drained_total = 0
	for(var/atom/A in range(CLOCK_VOLT_RANGE, src))
		if(A == src)
			continue
		var/obj/item/weapon/cell/C = A.get_cell()
		if(!C || C.charge <= 0)
			continue
		if(isliving(A))
			var/mob/living/AL = A
			if(isclockworkservant(AL))
				continue
		if(istype(A, /obj/mecha))
			var/obj/mecha/M = A
			if(M.occupant && isclockworkservant(M.occupant))
				continue
		var/drained = min(C.charge, CLOCK_VOLT_DRAIN_RATE)
		if(drained <= 0 || !C.use(drained))
			continue
		drained_total += drained
	if(drained_total <= 0)
		return FALSE
	var/heal_amount = round(drained_total / CLOCK_NZCRENTR_VOLT_HEAL_DIVISOR)
	heal_overall_damage(heal_amount, 0)
	visible_message("<span class='warning'>[src] drinks deeply from the power around it!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/proc/spatial_gateway()
	if(!manifested || stat == DEAD)
		return FALSE
	var/list/targets = list()
	for(var/obj/structure/clockwork/obelisk/O in world)
		if(O.anchored)
			targets += O
	for(var/obj/structure/clockwork/chronometer/C in world)
		if(C.anchored)
			targets += C
	for(var/mob/living/L in living_mob_list)
		if(L != src && L.stat == CONSCIOUS && isclockworkservant(L))
			targets += L
	if(!targets.len)
		to_chat(src, "<span class='warning'>There is nowhere to open a gateway.</span>")
		return FALSE
	var/atom/target = null
	if(client)
		target = input(src, "Choose a gateway destination.", "Spatial Gateway") as null|anything in targets
	else
		target = targets[1]
	if(!target)
		return FALSE
	if(!spend_health(CLOCK_NZCRENTR_GATEWAY_COST))
		return FALSE
	if(!open_clockwork_gateway(src, target, CLOCK_NZCRENTR_GATEWAY_INVOKERS))
		return FALSE
	visible_message("<span class='warning'>[src] tears open a gateway to [target]!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/proc/interdiction_pulse()
	if(!manifested || stat == DEAD)
		return FALSE
	if(!spend_health(CLOCK_NZCRENTR_PULSE_COST))
		return FALSE
	end_pulse()
	var/turf/T = get_turf(src)
	if(T)
		pulse_jammer = new /obj/item/device/radio_jammer/clockwork_pulse(T)
		pulse_timer = addtimer(new /callback(src, nameof(src::end_pulse())), CLOCK_NZCRENTR_PULSE_TIME, TIMER_STOPPABLE)
	visible_message("<span class='warning'>[src] releases a roaring wave of static!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/proc/end_pulse()
	if(pulse_timer)
		deltimer(pulse_timer)
		pulse_timer = null
	QDEL_NULL(pulse_jammer)

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/update_canmove()
	. = ..()
	if(cable_diving)
		canmove = FALSE
		lying = FALSE
		. = FALSE
	return .

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/Move(NewLoc, Dir = 0, step_x = 0, step_y = 0, glide_size_override = 0)
	if(cable_diving)
		return FALSE
	return ..()

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/proc/clear_cable_state()
	cable_diving = FALSE
	cable_net = null
	cable_apc = null
	invisibility = initial(invisibility)
	setDensity(TRUE)
	canmove = TRUE
	update_canmove()

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/proc/enter_cable(obj/machinery/power/apc/APC)
	if(!manifested || stat == DEAD || !istype(APC) || !APC.terminal)
		return FALSE
	var/datum/powernet/net = APC.terminal.get_powernet()
	if(!net)
		to_chat(src, "<span class='warning'>That APC is not connected to a powernet.</span>")
		return FALSE
	var/turf/T = get_turf(APC)
	if(!T)
		return FALSE
	cable_diving = TRUE
	cable_net = net
	cable_apc = APC
	invisibility = INVISIBILITY_MAXIMUM
	setDensity(FALSE)
	canmove = FALSE
	update_canmove()
	forceMove(T)
	visible_message("<span class='warning'>[src] collapses into the power lines!</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/proc/exit_cable(atom/destination)
	if(!cable_diving)
		return FALSE
	var/safe = FALSE
	var/datum/powernet/net = cable_net
	var/turf/T = get_turf(cable_apc) || get_turf(src)
	if(istype(destination, /obj/machinery/power/apc))
		var/obj/machinery/power/apc/APC = destination
		if(net && APC.terminal && APC.terminal.get_powernet() == net)
			safe = TRUE
			T = get_turf(APC) || T
	var/damage = CLOCK_NZCRENTR_CABLE_EXIT_DAMAGE
	clear_cable_state()
	if(T)
		forceMove(T)
	if(!safe)
		adjustBruteLoss(damage)
		visible_message("<span class='warning'>[src] is thrown out of the power lines in a shower of sparks!</span>")
		add_attacklogs(src, src, "thrown from the powernet", admin_warn = FALSE)
	else
		visible_message("<span class='notice'>[src] steps out of the power lines.</span>")
	return TRUE

/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/proc/cable_diver_activate()
	if(!manifested || stat == DEAD)
		return FALSE
	if(cable_diving)
		var/list/candidates = list()
		if(cable_net)
			for(var/obj/machinery/power/terminal/term in cable_net.nodes)
				if(istype(term.master, /obj/machinery/power/apc) && term.master != cable_apc)
					candidates += term.master
		if(!candidates.len)
			return FALSE
		var/atom/destination = null
		if(client)
			destination = input(src, "Choose an APC to exit from.", "Cable Diver") as null|anything in candidates
			if(!destination)
				return FALSE
		else
			destination = candidates[1]
		return exit_cable(destination)
	var/obj/machinery/power/apc/APC = null
	for(var/obj/machinery/power/apc/candidate in range(1, src))
		if(candidate.terminal && candidate.terminal.get_powernet())
			APC = candidate
			break
	if(!APC)
		to_chat(src, "<span class='warning'>You need an adjacent powered APC.</span>")
		return FALSE
	return enter_cable(APC)

/datum/action/clockwork_general/nzcrentr_gateway
	name = "Spatial Gateway"
	desc = "Tear open a gateway to a servant, obelisk or chronometer."
	button_icon_state = "nzcrentr_gateway"

/datum/action/clockwork_general/nzcrentr_gateway/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/N = get_general()
	if(!N)
		return FALSE
	return N.spatial_gateway()

/datum/action/clockwork_general/nzcrentr_shock
	name = "Direct Transmission"
	desc = "Shock a target with stored energy."
	button_icon_state = "nzcrentr_shock"

/datum/action/clockwork_general/nzcrentr_shock/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/N = get_general()
	if(!N)
		return FALSE
	var/mob/living/target = N.select_target(CLOCK_GENERAL_ABILITY_RANGE, FALSE, FALSE)
	return N.direct_transmission(target)

/datum/action/clockwork_general/nzcrentr_volt_void
	name = "Volt Void"
	desc = "Drain nearby power cells and machines to restore your health."
	button_icon_state = "nzcrentr_volt_void"
	cooldown = CLOCK_NZCRENTR_VOLT_VOID_COOLDOWN

/datum/action/clockwork_general/nzcrentr_volt_void/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/N = get_general()
	if(!N)
		return FALSE
	if(!N.volt_void())
		return FALSE
	start_cooldown()
	return TRUE

/datum/action/clockwork_general/nzcrentr_pulse
	name = "Interdiction Pulse"
	desc = "Jam communications around you for a time."
	button_icon_state = "nzcrentr_pulse"

/datum/action/clockwork_general/nzcrentr_pulse/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/N = get_general()
	if(!N)
		return FALSE
	return N.interdiction_pulse()

/datum/action/clockwork_general/nzcrentr_cable_diver
	name = "Cable Diver"
	desc = "Enter an adjacent APC and ride the powernet."
	button_icon_state = "nzcrentr_cable_diver"
	ignore_haze = TRUE

/datum/action/clockwork_general/nzcrentr_cable_diver/activate_action()
	var/mob/living/simple_animal/hostile/clockwork/general/nzcrentr/N = get_general()
	if(!N)
		return FALSE
	return N.cable_diver_activate()
