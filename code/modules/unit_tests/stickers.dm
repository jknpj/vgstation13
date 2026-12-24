/datum/unit_test/stickers
	abstract_type = /datum/unit_test/stickers

/datum/unit_test/stickers/sticks_to_obj/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/overlay_count_before = target.overlays.len

	sticker.stick_to(target, null)

	TEST_ASSERT_EQUAL(sticker.stuck_to, target, "Sticking a decorative sticker onto an obj did not record stuck_to.")
	TEST_ASSERT_EQUAL(sticker.loc, target, "Sticking a decorative sticker onto an obj did not move it into the obj's contents.")
	TEST_ASSERT_NOTNULL(sticker.stuck_overlay, "Sticking a decorative sticker onto an obj did not keep a reference to its overlay.")
	TEST_ASSERT_EQUAL(target.overlays.len, overlay_count_before + 1, "Sticking a decorative sticker onto an obj did not add an overlay to the obj.")
	TEST_ASSERT_EQUAL(sticker.invisibility, INVISIBILITY_MAXIMUM, "A stuck decorative sticker was not made invisible.")

/datum/unit_test/stickers/acetone_removal/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/obj/item/weapon/reagent_containers/glass/beaker/bottle = allocate(/obj/item/weapon/reagent_containers/glass/beaker)

	sticker.stick_to(target, null)
	var/overlay_count_stuck = target.overlays.len

	bottle.reagents.add_reagent(ACETONE, 10)
	bottle.reagents.reaction(target, TOUCH)

	TEST_ASSERT(QDELETED(sticker), "Acetone did not destroy a sticker stuck to an obj.")
	TEST_ASSERT(target.overlays.len < overlay_count_stuck, "Acetone-dissolved sticker left its overlay behind on the obj.")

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

	ribbon.fall_off()
	TEST_ASSERT_EQUAL(subject.name, "Test Dummy", "Removing a ribbon did not restore the mob's original name.")
	TEST_ASSERT_NULL(subject.sticker_ribbon, "Removing a ribbon did not clear the mob's active ribbon reference.")

/datum/unit_test/stickers/ribbon_name_prefix_obj/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/ribbon/first_place/ribbon = allocate(/obj/item/weapon/sticker/ribbon/first_place)
	target.name = "crate"

	ribbon.stick_to(target, null)
	TEST_ASSERT_EQUAL(target.name, "1st-Place crate", "Sticking a 1st place ribbon onto an obj did not add its name prefix.")

	ribbon.fall_off()
	TEST_ASSERT_EQUAL(target.name, "crate", "Removing a ribbon did not restore the obj's original name.")
	TEST_ASSERT_NULL(target.sticker_ribbon, "Removing a ribbon did not clear the obj's active ribbon reference.")
