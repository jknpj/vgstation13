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
	var/area/gravity_area = null
	var/previous_gravity = null
	var/list/disabled_cameras = list()

/obj/structure/clockwork/interdiction_lens/New()
	..()
	processing_objects += src

/obj/structure/clockwork/interdiction_lens/Destroy()
	restore_gravity()
	restore_cameras()
	radio_jammer_extra_sources -= src
	return ..()

/obj/structure/clockwork/interdiction_lens/attack_hand(mob/living/user)
	if(user && isliving(user) && isclockworkservant(user) && user.a_intent != I_HURT)
		switch(mode)
			if(CLOCK_LENS_MODE_BORGS)
				set_mode(CLOCK_LENS_MODE_CAMERAS)
			if(CLOCK_LENS_MODE_CAMERAS)
				set_mode(CLOCK_LENS_MODE_RADIO)
			if(CLOCK_LENS_MODE_RADIO)
				set_mode(CLOCK_LENS_MODE_GRAVITY)
			else
				set_mode(CLOCK_LENS_MODE_BORGS)
		to_chat(user, "<span class='notice'>[src] clicks to a new setting.</span>")
		return TRUE
	return ..()

/obj/structure/clockwork/interdiction_lens/proc/restore_gravity()
	if(!gravity_area)
		gravity_off = FALSE
		return
	var/area/A = gravity_area
	gravity_area = null
	gravity_off = FALSE
	if(A && A.gravity != previous_gravity)
		A.gravitychange(previous_gravity, A)

/obj/structure/clockwork/interdiction_lens/proc/restore_cameras()
	for(var/obj/machinery/camera/C in disabled_cameras)
		if(!QDELETED(C) && !C.status)
			C.deactivate(null, TRUE, TRUE)
	disabled_cameras.Cut()

/obj/structure/clockwork/interdiction_lens/proc/set_mode(new_mode)
	if(mode == new_mode)
		return
	if(mode == CLOCK_LENS_MODE_GRAVITY)
		restore_gravity()
	if(mode == CLOCK_LENS_MODE_CAMERAS)
		restore_cameras()
	mode = new_mode
	if(mode == CLOCK_LENS_MODE_GRAVITY)
		next_gravity_at = 0
	update_jammer()

/obj/structure/clockwork/interdiction_lens/proc/update_jammer()
	var/area/A = get_area(src)
	if(mode == CLOCK_LENS_MODE_RADIO && anchored && A && A.powered(EQUIP))
		if(!(src in radio_jammer_extra_sources))
			radio_jammer_extra_sources += src
	else
		radio_jammer_extra_sources -= src

/obj/structure/clockwork/interdiction_lens/process()
	var/area/A = get_area(src)
	if(!anchored || !A || !A.powered(EQUIP))
		restore_gravity()
		restore_cameras()
		radio_jammer_extra_sources -= src
		return
	A.use_power(CLOCK_MACHINE_POWER, EQUIP)
	update_jammer()
	switch(mode)
		if(CLOCK_LENS_MODE_BORGS)
			for(var/mob/living/silicon/robot/R in range(CLOCK_LENS_RANGE, src))
				if(isclockworkservant(R))
					continue
				var/obj/item/weapon/cell/C = R.get_cell()
				if(C)
					C.use(CLOCK_LENS_BORG_DRAIN)
		if(CLOCK_LENS_MODE_CAMERAS)
			for(var/obj/machinery/camera/C in range(CLOCK_LENS_RANGE, src))
				if(C.status)
					C.deactivate(null, TRUE, TRUE)
					disabled_cameras |= C
		if(CLOCK_LENS_MODE_GRAVITY)
			if(world.time >= next_gravity_at)
				if(!gravity_area)
					gravity_area = A
					previous_gravity = A.gravity
				gravity_off = !gravity_off
				gravity_area.gravitychange(gravity_off ? FALSE : previous_gravity, gravity_area)
				next_gravity_at = world.time + CLOCK_LENS_GRAVITY_PERIOD
