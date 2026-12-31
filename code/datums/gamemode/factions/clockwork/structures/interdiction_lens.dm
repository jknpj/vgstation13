/obj/structure/clockwork/interdiction_lens
	name = "interdiction lens"
	icon = 'icons/obj/clockwork/structures.dmi'
	icon_state = "interdictionlens"
	cv_value = CLOCK_CV_LENS
	health = CLOCK_LENS_HEALTH
	maxHealth = CLOCK_LENS_HEALTH
	needs_apc_power = TRUE
	var/mode = CLOCK_LENS_MODE_BORGS
	var/gravity_off = FALSE
	var/next_gravity_at = 0

/obj/structure/clockwork/interdiction_lens/New()
	..()
	processing_objects += src

/obj/structure/clockwork/interdiction_lens/Destroy()
	restore_gravity()
	radio_jammer_extra_sources -= src
	return ..()

/obj/structure/clockwork/interdiction_lens/attack_hand(mob/living/user)
	if(user && isliving(user) && isclockworkservant(user) && user.a_intent != I_HURT)
		if(mode == CLOCK_LENS_MODE_BORGS)
			set_mode(CLOCK_LENS_MODE_CAMERAS)
		else if(mode == CLOCK_LENS_MODE_CAMERAS)
			set_mode(CLOCK_LENS_MODE_RADIO)
		else if(mode == CLOCK_LENS_MODE_RADIO)
			set_mode(CLOCK_LENS_MODE_GRAVITY)
		else
			set_mode(CLOCK_LENS_MODE_BORGS)
		to_chat(user, "<span class='notice'>[src] clicks to a new setting.</span>")
		return TRUE
	return ..()

/obj/structure/clockwork/interdiction_lens/proc/restore_gravity()
	if(!gravity_off)
		return
	gravity_off = FALSE
	var/area/A = get_area(src)
	if(A)
		A.gravitychange(1, A)

/obj/structure/clockwork/interdiction_lens/proc/set_mode(new_mode)
	if(mode == CLOCK_LENS_MODE_GRAVITY && new_mode != CLOCK_LENS_MODE_GRAVITY)
		restore_gravity()
	mode = new_mode
	if(mode == CLOCK_LENS_MODE_GRAVITY)
		next_gravity_at = 0
	update_jammer()

/obj/structure/clockwork/interdiction_lens/proc/update_jammer()
	if(mode == CLOCK_LENS_MODE_RADIO && anchored && has_apc_power())
		if(!(src in radio_jammer_extra_sources))
			radio_jammer_extra_sources += src
	else
		radio_jammer_extra_sources -= src

/obj/structure/clockwork/interdiction_lens/process()
	if(!anchored || !has_apc_power())
		restore_gravity()
		update_jammer()
		return
	update_jammer()
	switch(mode)
		if(CLOCK_LENS_MODE_BORGS)
			for(var/mob/living/silicon/robot/R in range(CLOCK_LENS_RANGE, src))
				var/obj/item/weapon/cell/C = R.get_cell()
				if(C)
					C.use(CLOCK_LENS_BORG_DRAIN)
		if(CLOCK_LENS_MODE_CAMERAS)
			for(var/obj/machinery/camera/C in range(CLOCK_LENS_RANGE, src))
				if(C.status)
					C.deactivate(null, TRUE, TRUE)
		if(CLOCK_LENS_MODE_GRAVITY)
			if(world.time >= next_gravity_at)
				var/area/A = get_area(src)
				if(A)
					gravity_off = !gravity_off
					A.gravitychange(gravity_off ? 0 : 1, A)
					next_gravity_at = world.time + CLOCK_LENS_GRAVITY_PERIOD
