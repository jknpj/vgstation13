/mob/living/silicon/pai
	var/clockwork_scanner_timer = null
	var/clockwork_scanner_alerted = FALSE

/mob/living/silicon/pai/proc/start_clockwork_scanner()
	if(clockwork_scanner_timer)
		return
	clockwork_scanner_timer = addtimer(new /callback(src, nameof(src::clockwork_scanner_tick())), SSmob.wait, TIMER_LOOP | TIMER_STOPPABLE)

/mob/living/silicon/pai/proc/stop_clockwork_scanner()
	if(clockwork_scanner_timer)
		deltimer(clockwork_scanner_timer)
		clockwork_scanner_timer = null
	clockwork_scanner_alerted = FALSE

/mob/living/silicon/pai/proc/clockwork_scanner_tick()
	if(QDELETED(src) || !(SOFT_CLOCKWORK_SCANNER in software))
		if(clockwork_scanner_timer)
			deltimer(clockwork_scanner_timer)
			clockwork_scanner_timer = null
		return FALSE
	return clockwork_scanner_scan()

/mob/living/silicon/pai/proc/clockwork_scanner_scan()
	if(!(SOFT_CLOCKWORK_SCANNER in software))
		return FALSE
	var/turf/centre = get_turf(src)
	if(!centre)
		return FALSE
	var/detected = FALSE
	for(var/mob/living/M in range(CLOCK_PAI_SCANNER_RANGE, centre))
		if(M.stat == DEAD || !M.mind || !M.mind.clockwork_reciting)
			continue
		if(M.mind.clockwork_recite_expires && M.mind.clockwork_recite_expires <= world.time)
			continue
		detected = TRUE
		break
#ifdef CLOCKWORK_W2_BODIES
	if(!detected)
		for(var/obj/item/clockwork_slab/slab in range(CLOCK_PAI_SCANNER_RANGE, centre))
			if(slab.hierophant_active())
				detected = TRUE
				break
#endif
	if(detected && !clockwork_scanner_alerted)
		playsound(centre, 'sound/machines/chime.ogg', 30, TRUE)
		to_chat(src, "<span class='notice'>The resonance scanner chirps: clockwork resonance nearby.</span>")
	clockwork_scanner_alerted = detected
	return detected

/mob/living/silicon/pai/proc/softwareClockworkScanner()
	var/dat = "<h3>Resonance Scanner</h3>"
	dat += "A salvaged brass coil that listens for clockwork resonance.<br><br>"
	dat += "It chirps when a recital is underway or a Hierophant link is open nearby.<br>"
	return dat
