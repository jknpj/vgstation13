/*
	NPC crew units: shared constants.

	Every threshold below is a decision with a reason. Behaviour code must not carry
	bare numbers (project rule: `_rules/npc-sem-numeros-magicos`).
*/

/// Perception matches a player's viewport: 15x15 tiles.
#define NPC_VIEW_RANGE 7
/// Tiles per step while walking. Two ticks glides like a person; one looks like sliding.
#define NPC_STEP_TICKS 2
/// Ticks to wait after bumping or clicking an obstacle.
#define NPC_OBSTACLE_SETTLE 2
/// Ticks between brain iterations.
#define NPC_THINK_TICKS 10
/// Ticks of stagger at startup so units never think in lockstep.
#define NPC_STAGGER_TICKS 50
/// Ticks between engine pathfinder requests, across every NPC in the world. The engine
/// pool has ten tokens and blocks callers with stoplag(3); one request per window keeps a
/// unit from ever starving the pool.
#define NPC_PATH_GATE_TICKS 20
/// Path searches a single unit may request per think.
#define NPC_PATHS_PER_THINK 1
/// Nodes the local A* may expand before giving up (cost paid by us, not by the pool).
#define NPC_PATH_NODE_LIMIT 250
/// Step budget for one engine path search (the deploy route across the station).
#define NPC_LONG_PATH_BUDGET 500
/// Longest walk command before the actor gives up and re-plans.
#define NPC_WALK_TIMEOUT 120 SECONDS
/// Reach used for adjacency checks.
#define NPC_REACH 1
/// Walk distance above which the engine pathfinder is tried first (the deploy route and
/// the walk back to the dock cross the station).
#define NPC_LONG_PATH_DISTANCE 24
/// Radius around an ore processor where its unloading machine is looked for.
#define NPC_LINE_RADIUS 16
/// Radius around the line's unloading machine where its conveyor switch is looked for.
#define NPC_LINE_SWITCH_RADIUS 8
/// Radius of the local search for an ore box at the outpost.
#define NPC_ORE_BOX_RADIUS 20
/// Distance from the line at which the unit stops pulling and pushes the box in.
#define NPC_BOX_PUSH_DISTANCE 2
/// Radius around the outpost where the asteroid surface is looked for.
#define NPC_ASTEROID_RADIUS 20
/// Radius searched for the edge of the unmined rock field when no rock is in view.
#define NPC_ROCK_SCAN_RADIUS 40
/// Ore units a satchel load carries before the unit returns to unload. Ore stacks merge
/// inside the bag, so the entry count is not a usable "full" test.
#define NPC_SATCHEL_FULL_AMOUNT 100
/// Radius to look for an existing NPC recharge dock when attaching a unit.
#define NPC_DOCK_ATTACH_RADIUS 8
/// Fraction of cell charge below which the unit returns to its dock.
#define NPC_RECHARGE_FRACTION 0.25
/// Fraction of cell charge at which the unit leaves the dock and resumes work.
#define NPC_RECHARGED_FRACTION 0.95
/// Charge the unit keeps in reserve: above the game's low-power cutoff
/// (ROBOT_LOW_POWER) so the game never strips the modules on its own.
#define NPC_CELL_RESERVE 250
/// Ticks to wait for the ore box to empty on an unloading machine.
#define NPC_UNLOAD_WAIT 10
/// Ticks to wait for a shuttle to finish moving before checking again.
#define NPC_SHUTTLE_WAIT 5
/// Failed attempts on one objective before it is abandoned for this cycle.
#define NPC_INTENT_TRIES 3
/// Misses on one object before it is blacklisted.
#define NPC_MISS_LIMIT 3
/// How long a blacklisted object stays out of consideration (deciseconds).
#define NPC_BLACKLIST_TIME 3000
/// Accumulated damage that marks a turf as dangerous.
#define NPC_DANGER_THRESHOLD 25
/// Ticks without a turf change before the unit counts as wedged.
#define NPC_STUCK_TIME 300
/// Deciseconds to suppress a repeated failure log line.
#define NPC_FAILURE_LOG_COOLDOWN 300
/// Budget for the path part of a think, in milliseconds. Exceeding it is logged.
#define NPC_PATH_BUDGET_MS 50
/// Budget for a whole think (decision and local actions), in milliseconds.
#define NPC_THINK_BUDGET_MS 200
/// Structured trace line per think. Flip to 0 for production.
#define NPC_TRACE_ENABLED 1
#define NPC_TRACE_PREFIX "NPCTRACE"
/// Charge station subtype used by units (additive; the base station is untouched).
#define NPC_DOCK_TYPE /obj/machinery/recharge_station/npc_dock
/// Chassis mark shown in the unit's examine text.
#define NPC_UNIT_SERVICE_TAG "autonomous operation"

/// Every live unit, so spawn/despawn and the lowpop policy have one registry.
var/global/list/npc_units = list()
/// Most recently deployed unit, for the spawn proc's callers and the unit tests.
var/global/mob/living/silicon/robot/npc_unit/npc_last_spawned = null
