/datum/unit_test/sticker_bug
	abstract_type = /datum/unit_test/sticker_bug

/datum/unit_test/sticker_bug/follows_moved_host_immediately/start()
	var/obj/structure/closet/crate/host = allocate(/obj/structure/closet/crate)
	var/turf/destination = get_test_turf(3, 0)
	var/obj/item/weapon/sticker/bug/bug = allocate(/obj/item/weapon/sticker/bug)

	bug.stick_to(host, null)
	TEST_ASSERT_EQUAL(get_turf(bug.internal_radio), get_turf(host), "Test setup failed to anchor the bug's radio on its host's turf.")

	host.forceMove(destination)

	TEST_ASSERT_EQUAL(get_turf(bug.internal_radio), destination, "Moving a bug's host with forceMove did not immediately resync the radio's turf through the moved event.")

/datum/unit_test/sticker_bug/process_resyncs_host_in_moved_closet/start()
	var/obj/structure/closet/crate/closet = allocate(/obj/structure/closet/crate)
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/turf/destination = get_test_turf(3, 0)
	var/obj/item/weapon/sticker/bug/bug = allocate(/obj/item/weapon/sticker/bug)

	host.forceMove(closet)
	bug.stick_to(host, null)
	TEST_ASSERT_EQUAL(get_turf(bug.internal_radio), get_turf(closet), "Test setup failed to anchor the bug's radio on its closeted host's turf.")

	closet.forceMove(destination)
	TEST_ASSERT_NOTEQUAL(get_turf(bug.internal_radio), destination, "Moving a closet fired the moved event on a host riding inside it, which should only be caught by process().")

	bug.process()
	TEST_ASSERT_EQUAL(get_turf(bug.internal_radio), destination, "process() did not resync a host's radio after the container it was riding in moved.")

/datum/unit_test/sticker_bug/explosion_destroys_bug/start()
	var/obj/structure/closet/crate/host = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/bug/bug = allocate(/obj/item/weapon/sticker/bug)

	bug.stick_to(host, null)
	var/obj/item/device/radio/bug_sticker/radio = bug.internal_radio

	radio.ex_act(1)

	TEST_ASSERT(QDELETED(bug), "An explosion on a bug's exposed radio did not destroy the whole bug sticker.")
	TEST_ASSERT(QDELETED(radio), "An explosion on a bug's exposed radio did not destroy the radio itself.")

/datum/unit_test/sticker_bug/qdel_radio_cleaned_up_by_process/start()
	var/obj/structure/closet/crate/host = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/bug/bug = allocate(/obj/item/weapon/sticker/bug)

	bug.stick_to(host, null)
	qdel(bug.internal_radio)

	bug.process()

	TEST_ASSERT(QDELETED(bug), "process() did not clean up a bug sticker after its radio was destroyed out from under it.")

/datum/unit_test/sticker_bug/trash_bag_cannot_store_radio/start()
	var/obj/structure/closet/crate/host = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/bug/bug = allocate(/obj/item/weapon/sticker/bug)
	var/obj/item/weapon/storage/bag/trash/bag = allocate(/obj/item/weapon/storage/bag/trash)

	bug.stick_to(host, null)

	TEST_ASSERT(!bag.can_be_inserted(bug.internal_radio, 1), "A trash bag was able to store a bug sticker's anchored radio.")
