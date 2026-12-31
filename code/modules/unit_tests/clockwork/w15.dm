// #33930: turning a directional window, brass included, must resmooth its neighbours.
/datum/unit_test/clockwork_window_direction_smoothing/start()
	var/turf/T = get_test_centre()
	var/turf/E = locate(T.x + 1, T.y, T.z)
	var/obj/structure/window/reinforced/window = allocate(/obj/structure/window/reinforced, T)
	var/obj/structure/window/reinforced/neighbour = allocate(/obj/structure/window/reinforced, E)
	window.change_dir(NORTH)
	neighbour.change_dir(NORTH)
	window.relativewall()
	neighbour.relativewall()
	window.relativewall_neighbours()
	TEST_ASSERT_EQUAL(neighbour.icon_state, "rwindow8", "the neighbour did not connect to the window")

	window.clockworkify()
	var/obj/structure/window/reinforced/clockwork/converted = locate() in T
	TEST_ASSERT_NOTNULL(converted, "the window was not converted")
	TEST_ASSERT(converted.icon_state in icon_states(converted.icon), "the brass window is invisible")

	converted.change_dir(EAST)
	TEST_ASSERT_EQUAL(neighbour.icon_state, "rwindow0", "the neighbour kept a stale connection after the brass window turned")
