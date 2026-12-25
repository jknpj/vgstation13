/datum/unit_test/stickers
	abstract_type = /datum/unit_test/stickers

/datum/unit_test/stickers/sticks_to_obj/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)

	TEST_ASSERT_EQUAL(sticker.stuck_to, target, "Sticking a decorative sticker onto an obj did not record stuck_to.")
	TEST_ASSERT_NULL(sticker.loc, "A stuck decorative sticker was not moved into nullspace.")
	TEST_ASSERT(target.stuck_stickers && (sticker in target.stuck_stickers), "Sticking a decorative sticker onto an obj did not register it with the target.")
	TEST_ASSERT(sticker in target.vis_contents, "Sticking a decorative sticker onto an obj did not add it to the obj's vis_contents.")
	TEST_ASSERT_EQUAL(sticker.mouse_opacity, 0, "A stuck decorative sticker could still be clicked directly instead of passing clicks through to its host.")

/datum/unit_test/stickers/survives_host_update_icon/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)
	target.update_icon()

	TEST_ASSERT(sticker in target.vis_contents, "A sticker's host calling update_icon() removed it from vis_contents.")

/datum/unit_test/stickers/held_hand_sticking_empties_hand/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	user.put_in_hands(sticker)
	TEST_ASSERT_EQUAL(user.get_active_hand(), sticker, "Test setup failed to put the sticker in the user's hand.")

	sticker.stick_to(target, user)

	TEST_ASSERT_EQUAL(sticker.stuck_to, target, "Sticking a held sticker did not record stuck_to.")
	TEST_ASSERT_NULL(user.get_active_hand(), "Sticking a sticker from a user's hand did not empty that hand.")

/datum/unit_test/stickers/dispenser_refill/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/storage/fancy/sticker_dispenser/sticker_pack/pack = allocate(/obj/item/weapon/storage/fancy/sticker_dispenser/sticker_pack)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)
	pack.take_one(user) // the pack spawns full; free up a slot to refill
	var/slots_before = pack.contents.len

	var/resolved = sticker.preattack(pack, user, 1, null)
	TEST_ASSERT_EQUAL(resolved, 0, "preattack() unexpectedly handled a sticker click onto a dispenser with room to spare.")

	// attackby() itself reads the global usr for an unrelated, pre-existing check (breakable.dm's
	// valid_item_attack) that has no stand-in outside a real click, so this exercises the same tail
	// call (handle_item_insertion) attackby makes once past the dispenser's old blanket sticker refusal.
	TEST_ASSERT(pack.handle_item_insertion(sticker), "Clicking a loose sticker onto its dispenser with room to spare did not insert it.")
	TEST_ASSERT_EQUAL(pack.contents.len, slots_before + 1, "Clicking a loose sticker onto its dispenser did not refill it.")
	TEST_ASSERT_EQUAL(sticker.loc, pack, "Clicking a loose sticker onto its dispenser did not move it into the dispenser's contents.")

/datum/unit_test/stickers/acetone_removal/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/obj/item/weapon/reagent_containers/glass/beaker/bottle = allocate(/obj/item/weapon/reagent_containers/glass/beaker)

	sticker.stick_to(target, null)

	bottle.reagents.add_reagent(ACETONE, 10)
	bottle.reagents.reaction(target, TOUCH)

	TEST_ASSERT(QDELETED(sticker), "Acetone did not destroy a sticker stuck to an obj.")
	TEST_ASSERT(!(sticker in target.vis_contents), "Acetone-dissolved sticker left itself behind in the obj's vis_contents.")

/datum/unit_test/stickers/note_write_length_limit/start()
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	var/long_text = ""
	for(var/i in 1 to 40)
		long_text += "0123456789"

	note.set_note_text(long_text)

	TEST_ASSERT(length(note.info) <= 128, "A sticky note's text was not capped to the 128 character budget (got [length(note.info)] characters).")
	TEST_ASSERT_EQUAL(note.icon_state, "postit_writing", "Writing plain text on a sticky note did not switch it to the written icon state.")

/datum/unit_test/stickers/ribbon_name_prefix/start()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/ribbon/first_place/ribbon = allocate(/obj/item/weapon/sticker/ribbon/first_place)
	subject.real_name = "Test Dummy"
	subject.name = "Test Dummy"

	ribbon.stick_to(subject, null)
	TEST_ASSERT_EQUAL(subject.name, "1st-Place Test Dummy", "Sticking a 1st place ribbon onto a mob did not add its name prefix.")
	TEST_ASSERT_EQUAL(subject.sticker_ribbon, ribbon, "Sticking a ribbon onto a mob did not record it as the mob's active ribbon.")

	ribbon.destroy_while_stuck()
	TEST_ASSERT_EQUAL(subject.name, "Test Dummy", "Removing a ribbon did not restore the mob's original name.")
	TEST_ASSERT_NULL(subject.sticker_ribbon, "Removing a ribbon did not clear the mob's active ribbon reference.")

/datum/unit_test/stickers/ribbon_name_prefix_obj/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/ribbon/first_place/ribbon = allocate(/obj/item/weapon/sticker/ribbon/first_place)
	target.name = "crate"

	ribbon.stick_to(target, null)
	TEST_ASSERT_EQUAL(target.name, "1st-Place crate", "Sticking a 1st place ribbon onto an obj did not add its name prefix.")

	ribbon.destroy_while_stuck()
	TEST_ASSERT_EQUAL(target.name, "crate", "Removing a ribbon did not restore the obj's original name.")
	TEST_ASSERT_NULL(target.sticker_ribbon, "Removing a ribbon did not clear the obj's active ribbon reference.")

/datum/unit_test/stickers/triage_one_tag_per_mob/start()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/note/triage/first = allocate(/obj/item/weapon/sticker/note/triage)
	var/obj/item/weapon/sticker/note/triage/second = allocate(/obj/item/weapon/sticker/note/triage)

	first.set_level_by_name("Minor")
	first.stick_to(subject, null)
	TEST_ASSERT_EQUAL(first.stuck_to, subject, "Sticking a triage tag onto a mob did not record stuck_to.")

	second.set_level_by_name("Immediate")
	second.stick_to(subject, null)

	TEST_ASSERT(QDELETED(second), "Sticking a second triage tag onto an already-tagged mob did not consume the new tag.")
	TEST_ASSERT_EQUAL(first.level_name(), "Immediate", "Sticking a second triage tag onto an already-tagged mob did not update the existing tag's level.")
	TEST_ASSERT_EQUAL(first.icon_state, "triage_immediate", "Updating an existing triage tag's level did not update its icon.")

	var/tag_count = 0
	for(var/obj/item/weapon/sticker/note/triage/T in subject.stuck_stickers)
		tag_count++
	TEST_ASSERT_EQUAL(tag_count, 1, "An already-tagged mob ended up with more than one triage tag.")

/datum/unit_test/stickers/note_examine_shows_written_text/start()
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	note.set_note_text("Meet at the bar")

	TEST_ASSERT(findtext(note.note_text_line(), "Meet at the bar"), "A sticky note's examine text did not contain what was written on it.")

/datum/unit_test/stickers/note_second_stamp_refused/start()
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	var/obj/item/weapon/stamp/denied/first_stamp = allocate(/obj/item/weapon/stamp/denied)
	var/obj/item/weapon/stamp/captain/second_stamp = allocate(/obj/item/weapon/stamp/captain)

	note.stamp_note(first_stamp, null)
	TEST_ASSERT_EQUAL(note.icon_state, "postit_denied", "Stamping a blank sticky note did not set its icon.")

	note.stamp_note(second_stamp, null)
	TEST_ASSERT_EQUAL(note.stamped_with, "DENIED", "Stamping an already-stamped sticky note overwrote its stamp.")
	TEST_ASSERT_EQUAL(note.icon_state, "postit_denied", "Stamping an already-stamped sticky note changed its icon.")

/datum/unit_test/stickers/note_text_no_double_encoding/start()
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)

	note.set_note_text("it's a test")
	TEST_ASSERT_EQUAL(html_decode(note.info), "it's a test", "Writing an apostrophe onto a sticky note did not round-trip through encode/decode intact.")

	note.set_note_text(html_decode(note.info))
	TEST_ASSERT_EQUAL(html_decode(note.info), "it's a test", "Re-writing a sticky note with its own decoded text double-encoded the apostrophe.")

/datum/unit_test/stickers/postit_pad_refill/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad/pad = allocate(/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad)
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	pad.take_one(user) // the pad spawns full; free up a slot to refill
	var/slots_before = pad.contents.len

	TEST_ASSERT(pad.handle_item_insertion(note), "Clicking a loose sticky note onto its pad with room to spare did not insert it.")
	TEST_ASSERT_EQUAL(pad.contents.len, slots_before + 1, "Clicking a loose sticky note onto its pad did not refill it.")
	TEST_ASSERT_EQUAL(note.loc, pad, "Clicking a loose sticky note onto its pad did not move it into the pad's contents.")

/datum/unit_test/stickers/postit_pad_accepts_near_full_refill/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad/pad = allocate(/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad)

	pad.take_one(user) // pad is now at 19/20; user holds the 20th note
	var/obj/item/weapon/sticker/note/note = user.get_active_hand()
	TEST_ASSERT_EQUAL(pad.contents.len, 19, "Test setup failed to bring the pad down to 19/20 notes.")

	TEST_ASSERT(pad.can_be_inserted(note, 1), "A sticky note pad at 19/20 refused accepting its 20th note back.")
	TEST_ASSERT(pad.handle_item_insertion(note), "Clicking a loose sticky note onto a pad at 19/20 did not insert it.")
	TEST_ASSERT_EQUAL(pad.contents.len, 20, "Inserting the 20th note into a pad at 19/20 did not fill it back up.")

/datum/unit_test/stickers/triage_examine_shows_level/start()
	var/obj/item/weapon/sticker/note/triage/tag = allocate(/obj/item/weapon/sticker/note/triage)
	tag.set_level_by_name("Immediate")

	var/line = tag.triage_text_line()
	TEST_ASSERT(findtext(line, "Immediate"), "A triage tag's examine text did not show its priority level.")
	TEST_ASSERT(!findtext(line, "triage tag"), "A triage tag's examine text redundantly repeated its own name.")

/datum/unit_test/stickers/bug_sticker_detective_frequency_lock/start()
	var/obj/item/weapon/sticker/bug/detective/bug = allocate(/obj/item/weapon/sticker/bug/detective)

	TEST_ASSERT_EQUAL(bug.internal_radio.frequency, SEC_FREQ, "A detective bug sticker did not default to the security frequency.")

	bug.internal_radio.set_frequency(COMMON_FREQ)
	TEST_ASSERT_EQUAL(bug.internal_radio.frequency, SEC_FREQ, "A detective bug sticker's frequency could be changed away from the security frequency.")

/obj/item/device/radio/bug_sticker/unit_test
	var/talk_into_calls = 0

/obj/item/device/radio/bug_sticker/unit_test/talk_into(datum/speech/speech_orig, channel=null)
	talk_into_calls++
	return ..()

/obj/item/weapon/sticker/bug/unit_test
	internal_radio_type = /obj/item/device/radio/bug_sticker/unit_test

/datum/unit_test/stickers/bug_sticker_hears_nearby_speech/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/speaker = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/bug/unit_test/bug = allocate(/obj/item/weapon/sticker/bug/unit_test)

	bug.stick_to(host, null)
	var/obj/item/device/radio/bug_sticker/unit_test/radio = bug.internal_radio
	TEST_ASSERT(radio.broadcasting, "An audio bug sticker's internal radio was not switched on while stuck.")
	TEST_ASSERT(!radio.listening, "An audio bug sticker's internal radio could still act as a speaker.")
	TEST_ASSERT_EQUAL(get_turf(radio), get_turf(host), "An audio bug's internal radio was not placed on its host's turf.")

	speaker.say("testing, one, two, three")

	TEST_ASSERT_EQUAL(radio.talk_into_calls, 1, "An audio bug's internal radio did not rebroadcast speech heard near its host through the real say pipeline.")

/datum/unit_test/stickers/cap_refuses_ninth/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	for(var/i in 1 to 8)
		var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)
		sticker.stick_to(target, null)

	var/obj/item/weapon/sticker/decorative/heart/ninth = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/refusal = ninth.get_stick_refusal(target, null)

	TEST_ASSERT(refusal, "A host already at the 8-sticker cap did not refuse a 9th sticker.")
	TEST_ASSERT_EQUAL(length(target.stuck_stickers), 8, "A host's sticker count changed while probing the cap with a refused sticker.")

/datum/unit_test/stickers/keep_together_cleared_when_empty/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/first = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/obj/item/weapon/sticker/decorative/heart/second = allocate(/obj/item/weapon/sticker/decorative/heart)

	first.stick_to(target, null)
	second.stick_to(target, null)
	TEST_ASSERT(target.appearance_flags & KEEP_TOGETHER, "Sticking stickers onto an obj did not set KEEP_TOGETHER.")

	first.destroy_while_stuck()
	TEST_ASSERT(target.appearance_flags & KEEP_TOGETHER, "Removing one of two stuck stickers cleared KEEP_TOGETHER while one sticker was still stuck.")

	second.destroy_while_stuck()
	TEST_ASSERT(!(target.appearance_flags & KEEP_TOGETHER), "Removing the last stuck sticker did not clear KEEP_TOGETHER.")

/datum/unit_test/stickers/host_qdel_deletes_stickers/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)
	qdel(target)

	TEST_ASSERT(QDELETED(sticker), "Deleting a sticker's host did not delete the sticker stuck to it.")

/datum/unit_test/stickers/changeturf_clears_stickers/start()
	var/turf/target = get_test_centre()
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)
	target.ChangeTurf(target.type)

	TEST_ASSERT(QDELETED(sticker), "ChangeTurf on a turf with a stuck sticker did not destroy the sticker.")

/datum/unit_test/stickers/triage_tagger_updates_capped_host/start()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/medic = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/triage_tagger/tagger = allocate(/obj/item/weapon/triage_tagger)
	var/obj/item/weapon/sticker/note/triage/first = allocate(/obj/item/weapon/sticker/note/triage)
	first.set_level_by_name("Minor")
	first.stick_to(subject, null)
	for(var/i in 1 to 7)
		var/obj/item/weapon/sticker/decorative/heart/filler = allocate(/obj/item/weapon/sticker/decorative/heart)
		filler.stick_to(subject, null)
	TEST_ASSERT_EQUAL(length(subject.stuck_stickers), 8, "Test setup failed to bring the subject to the 8-sticker cap.")

	tagger.selected_level_name = "Immediate"
	tagger.afterattack(subject, medic, 1, null)

	TEST_ASSERT_EQUAL(first.level_name(), "Immediate", "The triage tagger did not update an existing tag's level on a host at the sticker cap.")
	TEST_ASSERT_EQUAL(length(subject.stuck_stickers), 8, "Updating an existing triage tag on a capped host changed its sticker count.")

// Can't assert pixels from a unit test; this only proves the sticker gets the layer/plane/flag setup that live
// client testing showed renders and stays clickable on a turf (FLOAT_LAYER, VIS_INHERIT_PLANE, BLEND_INSET_OVERLAY,
// and critically no KEEP_TOGETHER on the turf, which was confirmed live to make BYOND drop the sticker from
// rendering entirely regardless of layer/plane/blend_mode).
/datum/unit_test/stickers/turf_host_renders_without_keep_together/start()
	var/turf/target = get_test_centre()
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)

	TEST_ASSERT_EQUAL(sticker.layer, FLOAT_LAYER, "A sticker stuck to a turf did not float above the turf's own layer.")
	TEST_ASSERT(sticker.vis_flags & VIS_INHERIT_PLANE, "A sticker stuck to a turf did not inherit the turf's plane.")
	TEST_ASSERT_EQUAL(sticker.blend_mode, BLEND_INSET_OVERLAY, "A sticker stuck to a turf was not clipped to its host with BLEND_INSET_OVERLAY.")
	TEST_ASSERT(!(target.appearance_flags & KEEP_TOGETHER), "Sticking a sticker onto a turf set KEEP_TOGETHER on it, which makes BYOND drop the sticker from rendering.")
	TEST_ASSERT(sticker in target.vis_contents, "Sticking a sticker onto a turf did not add it to the turf's vis_contents.")

/datum/unit_test/stickers/heat_destroys_stuck_stickers/start()
	var/turf/target = get_test_centre()
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)
	target.destroy_heat_stuck_stickers(T0C + 20)
	TEST_ASSERT(!QDELETED(sticker), "A sticker was destroyed by heat well below the 120C threshold.")

	target.destroy_heat_stuck_stickers(T0C + 121)
	TEST_ASSERT(QDELETED(sticker), "Calling the turf heat hook above 120C did not destroy a sticker stuck to the turf.")
