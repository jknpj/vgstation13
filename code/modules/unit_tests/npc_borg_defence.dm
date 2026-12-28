#define NPC_TEST_DEFENCE_CLEAR 8
#define NPC_TEST_DOCK_OFFSET 4
/// Clear of the walls corner() builds round the unit.
#define NPC_TEST_OPERATOR_OFFSET 3
#define NPC_TEST_BOLT_DEADLINE 20
#define NPC_TEST_HITS_DEADLINE 60
#define NPC_TEST_LORD /mob/living/simple_animal/hostile/asteroid/hivelord
#define NPC_TEST_BROOD /mob/living/simple_animal/hostile/asteroid/hivelordbrood
#define NPC_TEST_GOLIATH /mob/living/simple_animal/hostile/asteroid/goliath

/obj/item/weapon/gun/energy/kinetic_accelerator/cyborg/npc_test
	var/distant_clicks = 0

/obj/item/weapon/gun/energy/kinetic_accelerator/cyborg/npc_test/afterattack(atom/A, mob/living/user, flag, params, struggle = 0)
	if(!flag)
		distant_clicks++
	return ..()

/obj/item/weapon/pickaxe/drill/borg/npc_test
	var/list/hit_times = list()

/obj/item/weapon/pickaxe/drill/borg/npc_test/attack(mob/living/M, mob/living/user, def_zone, var/originator = null)
	hit_times += world.time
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

/proc/npc_test_east(var/turf/T, var/tiles, var/north = 0)
	return locate(T.x + tiles, T.y + north, T.z)

/datum/unit_test/npc_defence
	abstract_type = /datum/unit_test/npc_defence
	var/turf/T
	var/datum/npc_borg_brain/B
	var/list/made = list()

/datum/unit_test/npc_defence/proc/setup(var/job_type = /datum/npc_borg_job/miner)
	T = npc_test_spot(0, 0)
	npc_test_clear(T, NPC_TEST_DEFENCE_CLEAR)
	B = npc_test_defender(T, job_type)

/datum/unit_test/npc_defence/proc/make(var/new_type, var/tiles, var/north = 0)
	var/atom/movable/A = new new_type(npc_test_east(T, tiles, north))
	made += A
	return A

/datum/unit_test/npc_defence/proc/accelerator()
	return B.actor.module_item(/obj/item/weapon/gun/energy/kinetic_accelerator)

/datum/unit_test/npc_defence/proc/dies_in_time(var/mob/living/L)
	var/deadline = world.time + NPC_TEST_BOLT_DEADLINE
	while(world.time < deadline && !QDELETED(L) && L.stat != DEAD)
		sleep(world.tick_lag)
	return (QDELETED(L) || L.stat == DEAD) ? TRUE : FALSE

/// The console closes a window nobody sits at after one action, so each order gets its own.
/datum/unit_test/npc_defence/proc/order_hold_fire(var/obj/machinery/computer/npc_console/manager/C, var/mob/user, var/on)
	var/datum/tgui/ui = new(user, C, "NpcUnitConsole", C.name)
	ui.status = UI_INTERACTIVE
	C.ui_act("hold_fire", list("ref" = ref(B.body), "hold_fire" = on), ui, null)

/datum/unit_test/npc_defence/proc/console()
	var/obj/machinery/computer/npc_console/manager/C = make(/obj/machinery/computer/npc_console/manager, -2)
	C.stat = 0
	npc_units |= B.body
	return C

/datum/unit_test/npc_defence/proc/cleanup()
	for(var/atom/movable/A in made)
		qdel(A)
	npc_units -= B.body
	qdel(B.body.npc_dock)
	qdel(B.body)
	npc_test_clear(T, NPC_TEST_DEFENCE_CLEAR)

/datum/unit_test/npc_defence/fires_at_weak_mob/start()
	setup()
	var/mob/living/brood = make(NPC_TEST_BROOD, 4)
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 1, "a weak mob in view at range is fired at")
	TEST_ASSERT_EQUAL(B.retreating, FALSE, "the unit does not run from a mob it can fight")
	TEST_ASSERT_EQUAL(dies_in_time(brood), TRUE, "the bolt kills the brood")
	cleanup()

/datum/unit_test/npc_defence/shot_does_not_hold_the_tick/start()
	setup()
	make(NPC_TEST_LORD, 4)
	var/datum/npc_actor/A = B.actor
	var/before = world.time
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 1, "fixture: the unit fires")
	TEST_ASSERT_EQUAL(world.time, before, "the sleep in gun/Fire does not hold the brain's tick")
	TEST_ASSERT_EQUAL(A.busy, TRUE, "the unit is busy while the click is out")
	var/deadline = world.time + NPC_FIRE_BUSY_TIMEOUT
	while(world.time < deadline && A.busy)
		sleep(world.tick_lag)
	TEST_ASSERT_EQUAL(A.busy, FALSE, "and free again when the click returns")
	cleanup()

/datum/unit_test/npc_defence/unit_deleted_during_a_shot/start()
	setup()
	make(NPC_TEST_LORD, 4)
	var/mob/living/silicon/robot/npc_unit/U = B.body
	var/obj/dock = U.npc_dock
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 1, "fixture: the unit fires")
	npc_units -= U
	qdel(U)
	// The click returns into a deleted actor here.
	sleep(NPC_FIRE_BUSY_TIMEOUT)
	TEST_ASSERT_EQUAL(QDELETED(U) ? TRUE : FALSE, TRUE, "fixture: the unit is gone")
	for(var/atom/movable/thing in made)
		qdel(thing)
	qdel(dock)
	npc_test_clear(T, NPC_TEST_DEFENCE_CLEAR)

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
	TEST_ASSERT_EQUAL(dies_in_time(brood), TRUE, "a cornered unit hits the weak mob with its drill")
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
	var/obj/machinery/computer/npc_console/manager/C = console()
	var/mob/living/carbon/human/outsider = make(/mob/living/carbon/human, -NPC_TEST_OPERATOR_OFFSET)
	order_hold_fire(C, outsider, TRUE)
	TEST_ASSERT_EQUAL(B.hold_fire, FALSE, "ui_act from a user without access must not change the order")
	var/mob/living/carbon/human/operator = make(/mob/living/carbon/human, -NPC_TEST_OPERATOR_OFFSET)
	var/obj/item/weapon/card/id/id_card = new(operator)
	id_card.access = list(access_robotics)
	operator.put_in_active_hand(id_card)
	order_hold_fire(C, operator, TRUE)
	TEST_ASSERT_EQUAL(B.hold_fire, TRUE, "ui_act from an operator with access sets hold fire")
	order_hold_fire(C, operator, TRUE)
	TEST_ASSERT_EQUAL(B.hold_fire, TRUE, "the same order twice leaves it set")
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

	order_hold_fire(C, operator, FALSE)
	TEST_ASSERT_EQUAL(B.hold_fire, FALSE, "the order is lifted from the console")
	cleanup()

/datum/unit_test/npc_defence/hold_fire_from_emagged_console/start()
	setup()
	var/obj/machinery/computer/npc_console/manager/C = console()
	var/mob/living/carbon/human/outsider = make(/mob/living/carbon/human, -NPC_TEST_OPERATOR_OFFSET)
	C.emag_act(outsider)
	order_hold_fire(C, outsider, TRUE)
	TEST_ASSERT_EQUAL(B.hold_fire, TRUE, "an emagged console takes the order from anybody")
	order_hold_fire(C, outsider, FALSE)
	TEST_ASSERT_EQUAL(B.hold_fire, FALSE, "and lifts it for anybody")
	cleanup()

/datum/unit_test/npc_defence/empty_accelerator_retreats/start()
	setup()
	var/mob/living/brood = make(NPC_TEST_BROOD, 4)
	var/obj/item/weapon/gun/energy/KA = accelerator()
	KA.power_supply.charge = 0
	TEST_ASSERT_EQUAL(B.actor.api_fire(KA, brood), FALSE, "api_fire reports that no shot left an empty accelerator")
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "a unit with an empty accelerator does not stand there clicking")
	TEST_ASSERT_EQUAL(B.retreating, TRUE, "it retreats from the weak mob instead")
	cleanup()

/datum/unit_test/npc_defence/shots_respect_the_delay/start()
	setup()
	var/mob/living/lord = make(NPC_TEST_LORD, 4)
	var/obj/item/weapon/gun/energy/KA = accelerator()
	TEST_ASSERT_EQUAL(B.actor.api_fire(KA, lord), TRUE, "api_fire reports the shot that left")
	TEST_ASSERT_EQUAL(B.actor.api_fire(KA, lord), FALSE, "a second shot before the delay is over is refused")
	TEST_ASSERT_EQUAL(npc_test_shots(B), 1, "and never reaches the accelerator")
	cleanup()

/datum/unit_test/npc_defence/drill_hits_respect_the_delay/start()
	setup()
	corner()
	for(var/obj/item/weapon/pickaxe/old in B.body.module.modules)
		B.body.module.modules -= old
		qdel(old)
	var/obj/item/weapon/pickaxe/drill/borg/npc_test/drill = new(B.body.module)
	B.body.module.modules += drill
	var/mob/living/lord = make(NPC_TEST_LORD, 1)
	var/turf/beside = npc_test_east(T, 1)
	var/deadline = world.time + NPC_TEST_HITS_DEADLINE
	while(world.time < deadline && length(drill.hit_times) < 2)
		if(lord.loc != beside)
			lord.forceMove(beside)
		B.tick()
		sleep(world.tick_lag)
	TEST_ASSERT_EQUAL(length(drill.hit_times), 2, "a cornered unit keeps hitting a sturdy mob")
	TEST_ASSERT_EQUAL(drill.hit_times[2] - drill.hit_times[1] >= drill.attack_delay, TRUE, "two hits are spaced by the drill's attack delay")
	lord.forceMove(beside)
	TEST_ASSERT_EQUAL(B.actor.api_use_with(drill, lord), FALSE, "a hit before the delay is over is refused")
	TEST_ASSERT_EQUAL(length(drill.hit_times), 2, "and never lands")
	cleanup()

/datum/unit_test/npc_defence/fights_a_mob_that_follows/start()
	setup()
	var/mob/living/brood = make(NPC_TEST_BROOD, 1)
	B.tick()
	var/turf/stood = get_turf(B.body)
	TEST_ASSERT_EQUAL(stood == T, FALSE, "the unit gives ground once")
	brood.forceMove(get_step(stood, EAST))
	B.tick()
	TEST_ASSERT_EQUAL(get_turf(B.body), stood, "it does not give ground a second time to a mob that follows")
	TEST_ASSERT_EQUAL(dies_in_time(brood), TRUE, "it fights the mob with its drill")
	cleanup()

/datum/unit_test/npc_defence/bolt_path_is_the_projectile_path/start()
	setup()
	var/turf/aim = npc_test_east(T, 3, 1)
	var/turf/on_bolt_path = npc_test_east(T, 1, 1)
	var/turf/on_getline = npc_test_east(T, 2, 0)
	var/list/path = npc_bolt_path(T, aim)
	TEST_ASSERT_EQUAL((aim in path) ? TRUE : FALSE, TRUE, "the bolt's path reaches the tile aimed at")
	TEST_ASSERT_EQUAL((on_bolt_path in path) ? TRUE : FALSE, TRUE, "the bolt's path turns the corner a projectile turns")
	TEST_ASSERT_EQUAL((on_getline in path) ? TRUE : FALSE, FALSE, "and skips the tile only getline visits")
	// A real bolt drills the rock it meets.
	on_bolt_path.ChangeTurf(/turf/unsimulated/mineral)
	var/obj/item/weapon/gun/energy/KA = accelerator()
	KA.afterattack(aim, B.body, FALSE)
	var/deadline = world.time + NPC_TEST_BOLT_DEADLINE
	while(world.time < deadline && istype(npc_test_east(T, 1, 1), /turf/unsimulated/mineral))
		sleep(world.tick_lag)
	TEST_ASSERT_EQUAL(istype(npc_test_east(T, 1, 1), /turf/unsimulated/mineral), FALSE, "a real bolt crosses the tile npc_bolt_path says it does")
	cleanup()

/datum/unit_test/npc_defence/holds_fire_off_axis_and_beyond/start()
	setup()
	var/mob/living/brood = make(NPC_TEST_BROOD, 3, 1)
	var/mob/living/carbon/human/crew = make(/mob/living/carbon/human, 2, 0)
	TEST_ASSERT_EQUAL(npc_line_of_fire_clear(B.body, brood), TRUE, "a crewmember beside the bolt's path is not in the way")
	crew.forceMove(npc_test_east(T, 1, 1))
	TEST_ASSERT_EQUAL(npc_line_of_fire_clear(B.body, brood), FALSE, "a crewmember on the bolt's off-axis path is")
	var/list/path = npc_bolt_path(T, get_turf(brood))
	var/beyond = path.Find(get_turf(brood)) + 2
	TEST_ASSERT_EQUAL(beyond <= length(path), TRUE, "fixture: the path goes on past the target")
	crew.forceMove(path[beyond])
	TEST_ASSERT_EQUAL(npc_line_of_fire_clear(B.body, brood), FALSE, "a crewmember behind the target would take a bolt that misses")
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "no shot with a crewmember behind the target")
	made -= crew
	qdel(crew)
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 1, "the off-axis shot is taken once the line is clear")
	cleanup()

/datum/unit_test/npc_defence/holds_fire_with_mech_behind_target/start()
	setup()
	var/mob/living/brood = make(NPC_TEST_BROOD, 3)
	var/obj/mecha/working/ripley/mech = make(/obj/mecha/working/ripley, 5)
	TEST_ASSERT_EQUAL(npc_line_of_fire_clear(B.body, brood), FALSE, "a mech behind the target blocks the line of fire")
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 0, "no shot with a mech behind the target")
	made -= mech
	qdel(mech)
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 1, "shot is taken once the mech is gone")
	cleanup()

/datum/unit_test/npc_defence/objects_on_the_end_tiles_block/start()
	setup()
	var/mob/living/brood = make(NPC_TEST_BROOD, 4)
	var/obj/structure/window/pane = make(/obj/structure/window, 0)
	pane.dir = EAST
	TEST_ASSERT_EQUAL(npc_line_of_fire_clear(B.body, brood), FALSE, "a window on the unit's own tile facing the target blocks")
	pane.dir = WEST
	TEST_ASSERT_EQUAL(npc_line_of_fire_clear(B.body, brood), TRUE, "a window at the unit's back does not")
	made -= pane
	qdel(pane)
	for(var/cover_type in list(/obj/structure/window, /obj/structure/grille, /obj/structure/ore_box))
		var/atom/movable/cover = make(cover_type, 4)
		TEST_ASSERT_EQUAL(npc_line_of_fire_clear(B.body, brood), FALSE, "\a [cover] on the target's tile blocks")
		made -= cover
		qdel(cover)
	B.tick()
	TEST_ASSERT_EQUAL(npc_test_shots(B), 1, "fixture: the shot is taken with the covers gone")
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
#undef NPC_TEST_BOLT_DEADLINE
#undef NPC_TEST_HITS_DEADLINE
#undef NPC_TEST_LORD
#undef NPC_TEST_BROOD
#undef NPC_TEST_GOLIATH
