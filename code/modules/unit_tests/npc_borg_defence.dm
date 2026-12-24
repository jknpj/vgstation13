#define NPC_TEST_DEFENCE_CLEAR 8
#define NPC_TEST_DOCK_OFFSET 4
/// Clear of the walls corner() builds round the unit.
#define NPC_TEST_OPERATOR_OFFSET 3
#define NPC_TEST_BROOD /mob/living/simple_animal/hostile/asteroid/hivelordbrood
#define NPC_TEST_GOLIATH /mob/living/simple_animal/hostile/asteroid/goliath

/obj/item/weapon/gun/energy/kinetic_accelerator/cyborg/npc_test
	var/distant_clicks = 0

/obj/item/weapon/gun/energy/kinetic_accelerator/cyborg/npc_test/afterattack(atom/A, mob/living/user, flag, params, struggle = 0)
	if(!flag)
		distant_clicks++
	return ..()

/// A miner whose accelerator counts the distant clicks it gets, which is what firing is to a player.
/proc/npc_test_defender(var/turf/T, var/job_type = /datum/npc_borg_job/miner)
	var/mob/living/silicon/robot/npc_unit/U = new(T)
	U.pick_module(SUPPLY_MODULE)
	for(var/obj/item/weapon/gun/energy/kinetic_accelerator/old in U.module.modules)
		U.module.modules -= old
		qdel(old)
	U.module.modules += new /obj/item/weapon/gun/energy/kinetic_accelerator/cyborg/npc_test(U.module)
	var/datum/npc_borg_brain/B = new(U, job_type)
	U.npc_brain = B
	// Without a dock the brain halts before it acts.
	U.npc_dock = npc_build_dock(npc_test_east(T, -NPC_TEST_DOCK_OFFSET))
	return B

/proc/npc_test_shots(var/datum/npc_borg_brain/B)
	var/obj/item/weapon/gun/energy/kinetic_accelerator/cyborg/npc_test/KA = B.actor.module_item(/obj/item/weapon/gun/energy/kinetic_accelerator)
	return KA.distant_clicks

/proc/npc_test_east(var/turf/T, var/tiles)
	return locate(T.x + tiles, T.y, T.z)

/datum/unit_test/npc_defence
	abstract_type = /datum/unit_test/npc_defence
	var/turf/T
	var/datum/npc_borg_brain/B
	var/list/made = list()

/datum/unit_test/npc_defence/proc/setup(var/job_type = /datum/npc_borg_job/miner)
	T = npc_test_spot(0, 0)
	npc_test_clear(T, NPC_TEST_DEFENCE_CLEAR)
	B = npc_test_defender(T, job_type)

/datum/unit_test/npc_defence/proc/make(var/new_type, var/tiles)
	var/atom/movable/A = new new_type(npc_test_east(T, tiles))
	made += A
	return A

/datum/unit_test/npc_defence/proc/cleanup()
	for(var/atom/movable/A in made)
		qdel(A)
	qdel(B.body.npc_dock)
	qdel(B.body)
	npc_test_clear(T, NPC_TEST_DEFENCE_CLEAR)

/datum/unit_test/npc_defence/fires_at_weak_mob/start()
	setup()
	var/mob/living/brood = make(NPC_TEST_BROOD, 4)
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 1, "a weak mob in view at range is fired at")
	TEST_ASSERT_EQUAL(B.retreating, FALSE, "the unit does not run from a mob it can fight")
	var/flight = 10
	sleep(flight)
	TEST_ASSERT_EQUAL(!!(QDELETED(brood) || brood.stat == DEAD), TRUE, "the bolt kills the brood")
	cleanup()

/datum/unit_test/npc_defence/hauler_fires_too/start()
	setup(/datum/npc_borg_job/hauler)
	make(NPC_TEST_BROOD, 4)
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 1, "a hauler defends itself by the same rules")
	cleanup()

/datum/unit_test/npc_defence/avoids_goliath/start()
	setup()
	var/mob/living/goliath = make(NPC_TEST_GOLIATH, 4)
	make(NPC_TEST_BROOD, 3)
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "nothing is fired while a goliath is in view, even with a weak mob nearer")
	TEST_ASSERT_EQUAL(B.retreating, TRUE, "a goliath in view is a retreat")
	TEST_ASSERT_EQUAL(goliath.health, goliath.maxHealth, "the goliath is not attacked")
	cleanup()

/datum/unit_test/npc_defence/avoids_buried_rockernaut/start()
	setup()
	var/turf/rock = npc_test_east(T, 3)
	rock.ChangeTurf(/turf/unsimulated/mineral)
	make(/mob/living/simple_animal/hostile/asteroid/rockernaut, 3)
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "a rockernaut in a rock face is not fired at")
	TEST_ASSERT_EQUAL(B.retreating, TRUE, "a rockernaut in a rock face is a retreat")
	cleanup()

/datum/unit_test/npc_defence/holds_fire_with_somebody_in_the_way/start()
	setup()
	var/mob/living/brood = make(NPC_TEST_BROOD, 5)
	for(var/blocker_type in list(/mob/living/carbon/human, /mob/living/simple_animal/cow, /mob/living/silicon/robot/npc_unit, /obj/structure/ore_box))
		var/atom/movable/blocker = make(blocker_type, 2)
		B.tick()
		TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "no shot with \a [blocker] on the line of fire")
		made -= blocker
		qdel(blocker)
	var/mob/living/carbon/human/beside = new(get_turf(brood))
	made += beside
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "no shot with a crewmember on the target's tile")
	TEST_ASSERT_EQUAL(B.retreating, FALSE, "a blocked shot is not a reason to run")
	var/turf/wall = npc_test_east(T, 2)
	wall.ChangeTurf(/turf/simulated/wall)
	TEST_ASSERT_EQUAL(npc_line_of_fire_clear(B.body, brood), FALSE, "a wall blocks the line of fire")
	cleanup()

/datum/unit_test/npc_defence/steps_away_before_firing/start()
	setup()
	var/mob/living/brood = make(NPC_TEST_BROOD, 1)
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "an adjacent mob is not fired at")
	TEST_ASSERT_EQUAL(get_dist(B.body, brood) >= NPC_KA_MIN_RANGE, TRUE, "the unit steps away from an adjacent mob")
	TEST_ASSERT_EQUAL(brood.stat, CONSCIOUS, "with room to step away the drill is not used")
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 1, "and fires once there is a tile between them")
	cleanup()

/datum/unit_test/npc_defence/proc/corner()
	for(var/dir in list(NORTH, SOUTH, WEST))
		var/turf/wall = get_step(T, dir)
		wall.ChangeTurf(/turf/simulated/wall)

/datum/unit_test/npc_defence/cornered_uses_drill/start()
	setup()
	corner()
	var/mob/living/brood = make(NPC_TEST_BROOD, 1)
	B.tick()
	TEST_ASSERT_EQUAL(get_turf(B.body), T, "fixture: the unit has nowhere to step")
	TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "an adjacent mob is not fired at")
	TEST_ASSERT_EQUAL(!!(QDELETED(brood) || brood.stat == DEAD), TRUE, "a cornered unit hits the weak mob with its drill")
	cleanup()

/datum/unit_test/npc_defence/cornered_never_melees_goliath/start()
	setup()
	corner()
	var/mob/living/goliath = make(NPC_TEST_GOLIATH, 1)
	B.tick()
	TEST_ASSERT_EQUAL(goliath.health, goliath.maxHealth, "a goliath is never hit, cornered or not")
	TEST_ASSERT_EQUAL(B.retreating, TRUE, "a goliath is a retreat")
	cleanup()

/datum/unit_test/npc_defence/retreats_when_weak/start()
	setup()
	make(NPC_TEST_BROOD, 4)
	var/obj/item/weapon/cell/cell = B.body.get_cell()
	cell.charge = cell.maxcharge * NPC_DEFEND_CELL
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "a unit low on charge does not fight")
	TEST_ASSERT_EQUAL(B.retreating, TRUE, "a unit low on charge retreats from a weak mob")
	cell.charge = cell.maxcharge
	B.threat_last_seen = 0
	B.body.health = B.body.maxHealth * NPC_RETREAT_HEALTH - 1
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "a damaged unit does not fight")
	TEST_ASSERT_EQUAL(B.retreating, TRUE, "a damaged unit retreats")
	cleanup()

/datum/unit_test/npc_defence/unarmed_unit_retreats/start()
	T = npc_test_spot(0, 0)
	npc_test_clear(T, NPC_TEST_DEFENCE_CLEAR)
	var/datum/npc_borg_job/medic/J = npc_test_medic(T)
	B = J.brain
	make(NPC_TEST_BROOD, 4)
	TEST_ASSERT_EQUAL(B.should_retreat(), TRUE, "a unit with no accelerator retreats from a weak mob")
	TEST_ASSERT_EQUAL(B.defend_target, null, "and picks no target")
	cleanup()

/datum/unit_test/npc_defence/hold_fire_from_console/start()
	setup()
	var/obj/machinery/computer/npc_manager/C = make(/obj/machinery/computer/npc_manager, -2)
	C.stat = 0
	npc_units |= B.body
	var/mob/living/carbon/human/outsider = make(/mob/living/carbon/human, -NPC_TEST_OPERATOR_OFFSET)
	var/datum/tgui/outsider_ui = new(outsider, C, "NpcUnitConsole", C.name)
	outsider_ui.status = UI_INTERACTIVE
	C.ui_act("hold_fire", list("ref" = ref(B.body)), outsider_ui, null)
	TEST_ASSERT_EQUAL(B.hold_fire, FALSE, "ui_act from a user without access must not change the order")
	var/mob/living/carbon/human/operator = make(/mob/living/carbon/human, -NPC_TEST_OPERATOR_OFFSET)
	var/obj/item/weapon/card/id/id_card = new(operator)
	id_card.access = list(access_robotics)
	operator.put_in_active_hand(id_card)
	var/datum/tgui/operator_ui = new(operator, C, "NpcUnitConsole", C.name)
	operator_ui.status = UI_INTERACTIVE
	C.ui_act("hold_fire", list("ref" = ref(B.body)), operator_ui, null)
	TEST_ASSERT_EQUAL(B.hold_fire, TRUE, "ui_act from an operator with access sets hold fire")
	var/list/shown = C.serialize_unit(B.body)
	TEST_ASSERT_EQUAL(shown["hold_fire"], TRUE, "the console shows the order")

	var/mob/living/brood = make(NPC_TEST_BROOD, 4)
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "a unit holding fire does not shoot")
	TEST_ASSERT_EQUAL(B.retreating, TRUE, "a unit holding fire retreats from a weak mob")
	corner()
	brood.forceMove(npc_test_east(T, 1))
	B.body.forceMove(T)
	B.actor.stop_walk()
	B.tick()
	TEST_ASSERT_EQUAL(brood.stat, CONSCIOUS, "a unit holding fire does not use its drill either")

	// The console closes a window nobody sits at after its first action: the second needs its own.
	var/datum/tgui/second_ui = new(operator, C, "NpcUnitConsole", C.name)
	second_ui.status = UI_INTERACTIVE
	C.ui_act("hold_fire", list("ref" = ref(B.body)), second_ui, null)
	TEST_ASSERT_EQUAL(B.hold_fire, FALSE, "the same action lifts the order")
	npc_units -= B.body
	cleanup()

/datum/unit_test/npc_defence/threat_table_is_complete/start()
	for(var/mob_type in typesof(/mob/living/simple_animal/hostile/asteroid))
		if(isnull(npc_threat_table[mob_type]))
			fail("[mob_type] has no entry in npc_threat_table: read its attacks and class it")
	for(var/mob_type in npc_threat_table)
		if(!ispath(mob_type, /mob/living/simple_animal/hostile))
			fail("[mob_type] in npc_threat_table is not a hostile mob type")
	TEST_ASSERT_EQUAL(npc_threat_table[NPC_TEST_BROOD], NPC_THREAT_ENGAGE, "broods are fought")
	TEST_ASSERT_EQUAL(npc_threat_table[/mob/living/simple_animal/hostile/asteroid/hivelord], NPC_THREAT_ENGAGE, "hivelords are fought")
	TEST_ASSERT_EQUAL(npc_threat_table[NPC_TEST_GOLIATH], NPC_THREAT_AVOID, "goliaths are avoided")
	TEST_ASSERT_EQUAL(npc_threat_table[/mob/living/simple_animal/hostile/asteroid/rockernaut], NPC_THREAT_AVOID, "rockernauts are avoided")
	var/mob/living/simple_animal/hostile/viscerator/unlisted = new(null)
	TEST_ASSERT_EQUAL(npc_threat_class(unlisted), NPC_THREAT_AVOID, "a hostile that is not listed is avoided")
	qdel(unlisted)

#undef NPC_TEST_DEFENCE_CLEAR
#undef NPC_TEST_DOCK_OFFSET
#undef NPC_TEST_OPERATOR_OFFSET
#undef NPC_TEST_BROOD
#undef NPC_TEST_GOLIATH
