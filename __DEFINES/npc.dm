/*
	NPC crew units: shared constants.

	Every threshold below is a named constant with a documented reason so behaviour code
	never carries bare tuning numbers.
*/

/// Structured failure code: the local search found no route (never parse last_error text).
#define NPC_FAIL_NO_ROUTE "no route"
/// Structured failure code: an action's player gate refused the call.
#define NPC_FAIL_GATE "gate"
/// Dig outcomes read through api_dig_result(): the rock gave way, it did not, or none yet.
#define NPC_DIG_DONE "done"
#define NPC_DIG_FAILED "failed"
#define NPC_DIG_NONE "none"
/// `npc_act` results: the action finished, or the object or a gate refused it (the unit's
/// `npc_act_reason` and `npc_act_code` say why).
#define NPC_ACT_DONE "done"
#define NPC_ACT_REFUSED "refused"
/// What a ctrl-drag from the middle of a tile sends (`CtrlMouseDropFrom` reads `ctrl` and the
/// icon offsets, `drag_drop.dm:16,62-64`).
#define NPC_CTRL_DROP_PARAMS "ctrl=1;icon-x=[WORLD_ICON_SIZE / 2];icon-y=[WORLD_ICON_SIZE / 2]"
/// Structured refusal code: the object cannot do what was asked (never parse the reason text).
#define NPC_FAIL_UNSUPPORTED "unsupported"
/// Structured failure code: a module the action needs cannot be held (module lock, too little charge, no slot).
#define NPC_FAIL_NO_TOOL "no tool"
/// A step is blocked by something that can move (a box, a mob); retry later, the goal is not a dead end.
#define NPC_FAIL_BLOCKED "blocked"
/// How often an abandoned goal is re-checked with a fresh local search.
#define NPC_ABANDON_RECHECK_DS 50
/// How far from the line the outpost recharge dock may be placed.
#define NPC_OUTPOST_DOCK_RADIUS 10
/// Orthogonal components of a diagonal direction, for the Adjacent() corner rule.
#define NPC_ORTHOGONALS_OF(d) list((d) & (NORTH|SOUTH), (d) & (EAST|WEST))
/// Binary-heap comparator for `datum/npc_search`: lower f first, higher g breaks ties.
#define NPC_SEARCH_BEFORE(A, B) (f[A] < f[B] || (f[A] == f[B] && g[A] > g[B]))

/// Step classifications for pathfinding (`npc_step_class` and `datum/npc_search/can_pass`).
#define NPC_STEP_BLOCKED 0
#define NPC_STEP_WALK 1
#define NPC_STEP_DIG 2

/// Lane reachability outcomes (`npc_lane_reaches`).
#define NPC_LANE_EXHAUSTED -1
#define NPC_LANE_BLOCKED 0
#define NPC_LANE_REACHABLE 1

/// Machinery weld state used when preparing a recharge dock (`machinery.dm:140`: anchored and welded).
#define NPC_DOCK_STATE_WELDED 2

/// Conveyor switch positions and direction locks (`conveyor2.dm:424,426`).
#define NPC_CONVEYOR_REVERSE -1
#define NPC_CONVEYOR_OFF 0
#define NPC_CONVEYOR_FORWARD 1

/// Admin status popup window dimensions.
#define NPC_STATUS_POPUP_WIDTH 520
#define NPC_STATUS_POPUP_HEIGHT 320

/// Minimum distance from a line input when stepping an empty box clear of it.
#define NPC_STEP_AWAY_DIST 2
/// Opposite walkable sides defining a one-wide passage (`npc_turf_one_wide_passage`).
#define NPC_PASSAGE_OPPOSITE_SIDES 2

/// Miner job state labels.
#define MINER_STATE_RESOLVE "resolving"
#define MINER_STATE_GEAR "gearing up"
#define MINER_STATE_TO_OUTPOST "to outpost"
#define MINER_STATE_GET_BOX "getting a box"
#define MINER_STATE_MINE "mining"
#define MINER_STATE_DUMP "dumping"
#define MINER_STATE_HAUL "hauling"
#define MINER_STATE_DELIVER "delivering"
#define MINER_STATE_RECHARGE "recharging"
#define MINER_STATE_STANDBY "standing by"

/// Perception matches a player's viewport: 15x15 tiles.
#define NPC_VIEW_RANGE 7
/// Deciseconds one step takes while walking (`walk_path`): one tile per fire, so the glide is continuous.
#define NPC_STEP_TICKS NPC_WALK_DS_PER_TILE
/// Ticks to wait after bumping or clicking an obstacle.
#define NPC_OBSTACLE_SETTLE 2
/// Return sentinel: an obstacle is clearing, so the walk waits one fire instead of sleeping.
#define NPC_OBSTACLE_WAIT -1
/// Deciseconds between brain fires (the subsystem `wait`).
#define NPC_THINK_WAIT 4
/// Deciseconds an unconscious (but alive) chassis may stay suspended before halting.
#define NPC_UNCONSCIOUS_LIMIT 300
/// Path searches a single unit may request per think.
#define NPC_PATHS_PER_THINK 1
/// Nodes the local A* may expand before giving up (cost paid by us, not by the pool).
#define NPC_PATH_NODE_LIMIT 250
/// Re-searches allowed when an engine route crosses an atom the body cannot cross.
#define NPC_PATH_EXCLUDES 3
/// Tiles an incremental walk moves per subsystem fire: one, so the client glides tile to tile
/// instead of skipping the middle one.
#define NPC_STEPS_PER_TICK 1
/// Engine path searches the NPC subsystem serves per fire.
#define NPC_PATHS_PER_FIRE 1
/// Ticks between job-controller latejoin scans in the dispatcher.
#define NPC_LATEJOIN_CHECK 300
/// Distance used when no route exists (local A* maps use a bounded integer).
#define NPC_UNREACHABLE_DISTANCE 99999
/// Health fraction below which the unit retreats to its dock and stands by.
#define NPC_RETREAT_HEALTH 0.5
/// How far from the retreat turf a unit looks for a free tile when another unit already stands on it.
#define NPC_RETREAT_SPREAD 4
/// Health fraction that clears the damage retreat (hysteresis).
#define NPC_RETREAT_RECOVER 0.7
/// Ticks without a hostile in view before a threat retreat clears.
#define NPC_THREAT_CLEAR_TICKS 100
/// Longest walk command before the actor gives up and re-plans.
#define NPC_WALK_TIMEOUT 120 SECONDS
/// Consecutive thinks without a step before a walk fails: about 48 s at NPC_THINK_WAIT
/// (4 ds per think).
#define NPC_MAX_PATHING_FAILURES 120
/// Reserved for deploy-scale checks; long routes are tried locally first now.
#define NPC_LONG_PATH_DISTANCE 24
/// One decisecond in milliseconds: the engine timer unit (REALTIMEOFDAY) is deciseconds.
#define NPC_TICK_TO_MS 100
/// Radius around an ore processor where its unloading machine is looked for.
#define NPC_LINE_RADIUS 16
/// Candidates whose walking route is measured when choosing a line (the rest rank by distance).
#define NPC_ENDPOINT_CANDIDATES 2
/// Radius around the line's unloading machine where its conveyor switch is looked for.
#define NPC_LINE_SWITCH_RADIUS 8
/// Clicks of the line's conveyor switch before the unit gives up on the forward position.
#define NPC_LINE_SWITCH_TRIES 4
/// Deciseconds to back off before re-trying the outpost smelter console after a fault or missing link.
#define NPC_SMELTER_CONSOLE_RETRY 300
/// Radius of the local search for an ore box at the outpost.
#define NPC_ORE_BOX_RADIUS 20
/// Consecutive failures to move a box before the unit gives the load up and says so.
#define NPC_PULL_FAIL_LIMIT 3

/// Radius around the outpost where the asteroid surface is looked for.
#define NPC_ASTEROID_RADIUS 20
/// Radius searched for the edge of the unmined rock field when no rock is in view.
#define NPC_ROCK_SCAN_RADIUS 40

/// How long the tunnel-aim target is reused before the bounded scan is redone.
#define NPC_ROCK_CACHE_TICKS 100
/// Ore units (satchel plus pulled box) that trigger the haul to the line. Ore stacks merge
/// inside the bag, so the entry count is not a usable "full" test.
#define NPC_BOX_FULL_AMOUNT 100
/// Walkable cardinal neighbours a tile needs before a towed box can turn around on it.
#define NPC_OPEN_GROUND_SIDES 3
/// Free cardinal sides a line input needs: one to walk in over, one to walk out over.
#define NPC_INPUT_MIN_SIDES 2
/// Free cardinal neighbours a tile must keep before it counts as a way out. A single one is a
/// dead end: a unit and its towed box stall there, so docks and steps never leave just one.
#define NPC_MIN_FREE_EXITS 2
/// Passable exits the unit's own tile must keep, besides the box's tile, before it may let go:
/// with none the unit would be stranded beside its own box.
#define NPC_MIN_RELEASE_EXITS 1
/// Failed digs of one face before it is remembered as a dead end.
#define NPC_DIG_RETRIES 3
/// Deciseconds another face is preferred after a failed dig (a stun, a drill cooldown).
#define NPC_DIG_SKIP_TIME 50
/// Haul waits before an input held by another unit's box is treated as a bad line.
#define NPC_LINE_BUSY_WAITS 30
/// Route purposes. The caller declares the purpose; only WORK may dig. Walking is travel,
/// digging is work: every other purpose is walk-only.
#define NPC_ROUTE_WALK "walk"
#define NPC_ROUTE_HAUL "haul"
#define NPC_ROUTE_RECHARGE "recharge"
#define NPC_ROUTE_SHUTTLE "shuttle"
#define NPC_ROUTE_LINE "line"
#define NPC_ROUTE_WORK "work"
/// Deciseconds one walked tile takes (a think moves NPC_STEPS_PER_TICK tiles).
#define NPC_WALK_DS_PER_TILE (NPC_THINK_WAIT / NPC_STEPS_PER_TICK)
/// A walk up to this multiple of the straight line still counts as "walking there"...
#define NPC_DIG_DETOUR_FACTOR 2
/// ...plus this slack, so a short target is walked to within one screen.
#define NPC_DIG_DETOUR_SLACK NPC_VIEW_RANGE
/// How far from its parked ore box a miner may operate. One concept: the travel dig cap is tied to
/// it, and the dump step re-parks the box when the work is farther than this.
#define NPC_WORK_RADIUS_FROM_BOX 6
/// Rock tiles one travel route may dig: as far as work may stray from the box (one concept, one number).
#define NPC_DIG_ROUTE_CAP NPC_WORK_RADIUS_FROM_BOX
/// Nodes the bounded dig search may expand: the padded box around start and goal, about 340.
#define NPC_DIG_SEARCH_NODES ((2 * NPC_DIG_ROUTE_CAP + 1) * (2 * NPC_DIG_ROUTE_CAP + 1) * 2)
/// Walk result channel: callers that only ask "did it not arrive" keep working, and callers
/// that may give a goal up read last_walk_result to tell a definitive failure from a queued or
/// still-moving route.
#define NPC_WALK_FAILED 0
#define NPC_WALK_ARRIVED 1
#define NPC_WALK_MOVING 2
/// Thinks one re-park of the box (the tow to the open ground nearest the work) may take before the unit
/// leaves the box where it is and goes back to work.
#define NPC_REPARK_THINKS 40
/// Nodes the lane search may expand when it asks whether a released box shuts the way to the line input.
#define NPC_LANE_SEARCH_NODES 400
/// A box farther than this from the line input cannot shut the way to it; the lane search is skipped.
#define NPC_LANE_CHECK_RADIUS 16
/// Re-parks of the box a haul may spend on a route that does not exist before the box is given up.
#define NPC_HAUL_REPARK_LIMIT 1
/// Releases of a towed box a blocked recharge may spend before it reports instead.
#define NPC_RECHARGE_UNBLOCK_LIMIT 1
/// Tiles counted as the approach to a line input: the input plus its nearest walkable tiles
/// (up to four, so every cardinal side of an open input is covered). A unit must hold the
/// input claim before its box enters them, so the box never queues on the input.
#define NPC_LINE_APPROACH_TILES 4
/// BFS node budget when stepping a unit out of a line input's approach.
#define NPC_LINE_LEAVE_NODES 40
/// A unit waiting for the input claim re-checks it this often (deciseconds).
#define NPC_LINE_CLAIM_RETRY 20
/// Waiting longer than this for the input claim marks the line bad (deciseconds).
#define NPC_LINE_CLAIM_TIMEOUT 600
/// A line claim that is not renewed for this long is swept (deciseconds), so a stalled holder
/// cannot lock an input forever.
#define NPC_LINE_CLAIM_STALE 300
/// Radius to look for an existing NPC recharge dock when attaching a unit.
#define NPC_DOCK_ATTACH_RADIUS 8
/// Radius of the first dock search ring beside a spawn.
#define NPC_DOCK_NEAR_RADIUS 1
/// Radius to widen the dock search to when the four sides of a spawn are occupied.
#define NPC_DOCK_WIDE_RADIUS 2
/// Radius around a docking port where a walkable dock-side turf is looked for.
#define NPC_PORT_SEARCH_RADIUS 8
/// Extra tile distance allowed when preferring a multi-exit port tile over a dead-end corner.
#define NPC_PORT_OPEN_DETOUR 1
/// Percent conversion for admin readouts.
#define NPC_PERCENT 100
/// Deciseconds between cheap claim-prune passes.
#define NPC_CLAIM_PRUNE_TICKS 100
/// Consecutive obstacle waits allowed before the walk reports the tile blocked.
#define NPC_OBSTACLE_WAIT_LIMIT 5
/// How long after a unit or a loose box blocked a step a stalled haul is not held against the line
/// (deciseconds): twice the stall window.
#define NPC_MOVER_BLOCK_MEMORY (2 * NPC_HAUL_STALL_TICKS * NPC_THINK_WAIT)
/// Thinks a unit may stand still on a one-wide passage before it yields the tile to a unit that needs
/// it: the other unit's obstacle wait, so the waiting unit is given way before that wait runs out.
#define NPC_YIELD_THINKS NPC_OBSTACLE_WAIT_LIMIT
/// Deciseconds a unit that stepped off a passage stays off it, long enough for the other unit to cross.
#define NPC_YIELD_HOLD_DS 100
/// Failed fires on the same step before the tile is excluded and the path re-planned.
#define NPC_STEP_RETRY_EXCLUDE 3
/// Re-plans allowed on one path before the goal is abandoned.
#define NPC_STEP_REPATH_LIMIT 2
/// Deciseconds a goal abandoned after blocked steps is not retried.
#define NPC_GOAL_ABANDON_TIME 600
/// Engine-queue retries for a route rejected by the body's own crossing rules.
#define NPC_PATH_QUEUE_RETRIES 3
/// Deciseconds an actor will not re-queue a goal whose engine route was abandoned.
#define NPC_PATH_QUEUE_BACKOFF 300
/// Shorter backoff (deciseconds) when a long search missed only because a transient movable blocked it.
#define NPC_PATH_QUEUE_MOVABLE_BACKOFF 50
/// Fraction of cell charge below which the unit returns to its dock.
#define NPC_RECHARGE_FRACTION 0.25
/// Fraction of cell charge at which the unit leaves the dock and resumes work.
#define NPC_RECHARGED_FRACTION 0.95
/// Charge the unit keeps in reserve: above the game's low-power cutoff
/// (ROBOT_LOW_POWER) so the game never strips the modules on its own.
#define NPC_CELL_RESERVE 250
/// Time a unit may sit in a dock that is not charging it before it leaves and reports it.
#define NPC_DOCK_POWER_TIMEOUT 30 SECONDS
/// Ticks to wait for the ore box to empty on an unloading machine.
#define NPC_UNLOAD_WAIT 10
/// Empty-waits before the line is marked bad and the unit resumes mining.
#define NPC_UNLOAD_TIMEOUTS 3
/// Deciseconds to wait before re-calling a shuttle that did not start moving.
#define NPC_SHUTTLE_WAIT 50
/// Failed shuttle callbacks before the unit reports the console and gives up this trip.
#define NPC_SHUTTLE_FAIL_LIMIT 3
/// How long a blacklisted object stays out of consideration, in deciseconds (world.time).
#define NPC_BLACKLIST_TIME 3000
/// Thinks a box may fail to get closer to the line before the haul counts as blocked.
#define NPC_HAUL_STALL_TICKS 10
/// How long a bad endpoint stays excluded before it is retried (deciseconds).
#define NPC_ENDPOINT_BAD_TIME 6000
/// Local A* budget for ranking line candidates (no engine search, no sleep).
#define NPC_ENDPOINT_NODES 800
/// How often an unresolved miner retries the line (deciseconds).
#define NPC_ENDPOINT_RETRY 300
/// Route tiles past a blocked stretch that a local detour may rejoin.
#define NPC_PATH_REPAIR_LOOKAHEAD 12
/// Node budget for one local detour around a blocked stretch of an engine route.
#define NPC_PATH_REPAIR_NODES 250
/// Node cap for one long route search (station to dock is about 120 tiles of corridor).
#define NPC_LONG_SEARCH_NODES 20000
/// Nodes a long search may expand per subsystem fire; it also stops early when the tick is full.
#define NPC_SEARCH_NODES_PER_FIRE 400
/// Percent of a tick one search slice may spend before it yields, about 7.5 ms: a fire is one slice,
/// fast enough to resolve asteroid routes in a couple of fires without stalling the tick.
#define NPC_SEARCH_SLICE_TICK_PCT 15
/// Fresh explore scans that must confirm no reachable rock (when faces still exist in range)
/// before the unit permanently declares the mining area exhausted.
#define NPC_EXHAUSTED_RETRIES 2
/// Deciseconds to wait between exhaustion confirmation scans.
#define NPC_EXHAUSTED_RETRY_DS 50
/// Heuristic weight for long searches: a slightly longer route for far fewer nodes.
#define NPC_LONG_SEARCH_WEIGHT 1.2
/// Estimated deciseconds of walking per tile of straight-line distance home (path detours included).
#define NPC_RETURN_DS_PER_TILE 20
/// How long a measured walking route home is trusted before it is measured again (deciseconds).
#define NPC_RETURN_ROUTE_REFRESH 100
/// Deciseconds the walk to the dock may run past its estimate before the unit reports it (a door
/// or a mob in the way is not a fault).
#define NPC_RECHARGE_DEADLINE_SLACK 300
/// Estimated deciseconds for a shuttle hop, waiting included.
#define NPC_SHUTTLE_TRIP_DS 600
/// Head home once the charge is within this factor of the estimated cost of getting there.
#define NPC_RETURN_MARGIN 1.5
/// Weight of the newest sample in the cell drain average.
#define NPC_DRAIN_EMA_WEIGHT 0.2
/// Close enough to the resume point to pick faces again.
#define NPC_RESUME_RADIUS 5
/// Search budget for the nearest open-ground tile to leave a towed box on.
#define NPC_PARK_SEARCH_NODES 200
/// How far a unit may stand from a cached route and still join it with a local walk.
#define NPC_ROUTE_JOIN_RADIUS 12
/// How long a vein the unit has seen stays in its memory (deciseconds), and how many it remembers.
#define NPC_ORE_MEMORY_DS 3000
#define NPC_ORE_MEMORY_MAX 64
/// Rock faces one explore scan keeps, nearest first.
#define NPC_EXPLORE_FACE_LIST 16
/// Rock faces examined per think when choosing a dig target; the rest wait for later.
#define NPC_ROCK_FACES_PER_THINK 12
/// Weight of each step of distance vs one cardinal mineral neighbour when choosing plain rock:
/// keeps mining local while favouring solid rock faces over isolated thin pillars.
#define NPC_PLAIN_FACE_DIST_WEIGHT 2
/// Deciseconds to suppress a repeated failure log line.
#define NPC_FAILURE_LOG_COOLDOWN 300
/// Budget for the path part of a think, in milliseconds. Exceeding it is logged.
#define NPC_PATH_BUDGET_MS 50
/// Budget for the decision (non-walking) part of a think, in milliseconds.
#define NPC_THINK_BUDGET_MS 200
/// Structured trace line per think. Off in production; budget violations log regardless.
#define NPC_TRACE_ENABLED FALSE
#define NPC_TRACE_PREFIX "NPCTRACE"
/// Charge station subtype used by units (additive; the base station is untouched).
#define NPC_DOCK_TYPE /obj/machinery/recharge_station/npc_dock
/// Chassis mark shown in the unit's examine text.
#define NPC_UNIT_SERVICE_TAG "autonomous operation"

/// How long a remembered walkable area is trusted (deciseconds). A dig of our own retires it at once
/// (npc_map_version), a door or another change of the map only when this runs out.
#define NPC_REACH_CACHE_TTL 600
/// Walkable areas remembered at once.
#define NPC_REACH_CACHE_MAX 6
/// Node cap for the reverse BFS from a missed goal that identifies a small sealed pocket.
#define NPC_POCKET_FLOOD_NODES 200
/// Sealed pockets remembered at once.
#define NPC_POCKET_CACHE_MAX 12
/// How long a walk search that missed is not repeated for the same goal from the same tile (deciseconds).
#define NPC_WALK_MISS_TTL 50
/// Goals whose miss one actor remembers.
#define NPC_WALK_MISS_MAX 8

/// Job id representing an unassigned/idle NPC unit in the control console.
#define NPC_JOB_IDLE "idle"
/// Console status codes reported in TGUI telemetry.
#define NPC_CONSOLE_STATUS_ACTIVE "active"
#define NPC_CONSOLE_STATUS_IDLE "idle"
#define NPC_CONSOLE_STATUS_PAUSED "paused"
#define NPC_CONSOLE_STATUS_RECHARGING "recharging"
#define NPC_CONSOLE_STATUS_RECALLING "recalling"
#define NPC_CONSOLE_STATUS_RETREATING "retreating"
#define NPC_CONSOLE_STATUS_DISABLED "disabled"
#define NPC_CONSOLE_STATUS_LOCKED "locked"
#define NPC_CONSOLE_STATUS_HALTED "halted"
#define NPC_CONSOLE_STATUS_DEAD "dead"
/// Longest the console keeps a unit's flattened picture without making it again (deciseconds).
/// A change of look remakes it at once; this bounds a change the look signature does not see.
#define NPC_CONSOLE_ICON_TTL 600
/// R&D imprinter design costs and tech level for the autonomous unit control console board.
#define NPC_CONSOLE_TECH_PROG 4
#define NPC_CONSOLE_BOARD_GLASS 2000
#define NPC_CONSOLE_BOARD_ACID 20
/// Maximum live autonomous units permitted when activating a player-built Automaton.
#define NPC_MAX_PLAYER_UNITS 4
/// R&D tech levels and material costs for the Autonomous Unit Dock board and Automaton Control Circuit.
#define NPC_DOCK_TECH_POWER 4
#define NPC_AUTOMATON_TECH_PROG 4
#define NPC_AUTOMATON_TECH_MAT 4
#define NPC_AUTOMATON_TECH_ENG 3
#define NPC_AUTOMATON_MAT_IRON 1500
#define NPC_AUTOMATON_MAT_GLASS 1000
#define NPC_AUTOMATON_MAT_GOLD 500

/// Hauler job state labels.
#define HAULER_STATE_RESOLVE "resolving"
#define HAULER_STATE_GEAR "gearing up"
#define HAULER_STATE_TO_OUTPOST "to outpost"
#define HAULER_STATE_COLLECT "collecting sheets"
#define HAULER_STATE_PACK "packing crate"
#define HAULER_STATE_TO_STATION "to station"
#define HAULER_STATE_DELIVER "delivering"
#define HAULER_STATE_MULE_VERIFY "dispatching mule"
#define HAULER_STATE_RECHARGE "recharging"
#define HAULER_STATE_STANDBY "standing by"

/// MULEbot `npc_act` action constants.
#define NPC_MULE_ACT_POWER "power"
#define NPC_MULE_ACT_DISPATCH "dispatch"
#define NPC_MULE_ACT_UNLOAD "unload"

/// Max consecutive conveyor tiles traced from `stacking_machine.out_dir`.
#define NPC_STACKER_BELT_MAX_STEPS 8
/// Scan radius around stacker output landing tile for loose material sheets.
#define NPC_HAULER_SHEET_RADIUS 4
/// Scan radius for unclaimed usable crates at outpost or station.
#define NPC_HAULER_CRATE_RADIUS 20
/// Deciseconds a "no crate here" answer stands before the 41x41 block is scanned again.
#define NPC_HAULER_CRATE_RESCAN 50
/// Scan radius on station z-level for idle MULEbots.
#define NPC_HAULER_MULE_RADIUS 40
/// Minimum distance from MULEbot to destination navbeacon so it is not dispatched to its own tile.
#define NPC_MULE_MIN_DIST 2
/// Thinks to confirm a MULEbot accepted a navbeacon order before falling back.
#define NPC_MULE_VERIFY_THINKS 10
/// Thinks the hauler may stall entering or leaving an open crate tile before it gives the crate up.
#define NPC_HAULER_PACK_STALL_LIMIT 10
/// Sheet count threshold triggering immediate hauler departure once output is clear.
#define NPC_HAULER_DISPATCH_SHEETS 50
/// Buffered sheet threshold to release partial stacks from `stacking_machine` when output is clear.
#define NPC_HAULER_STACKER_RELEASE_MIN 10
/// Deciseconds with no loose sheets before releasing remaining buffered sheets from stacker.
#define NPC_HAULER_STACKER_IDLE_DS 200
/// Deciseconds between stacker console release requests.
#define NPC_STACKER_RELEASE_COOLDOWN 50
/// Deciseconds with no newly collected sheets before departing with a partial load.
#define NPC_HAULER_BATCH_WAIT_DS 150
/// Maximum distance from station `delivery_turf` to unload a crate.
#define NPC_HAULER_DELIVER_DIST 2
/// Minimum steps to pull an open crate off unloaded sheets before closing it empty.
#define NPC_HAULER_UNLOAD_CLEAR_DIST 1
/// MULEbot navbeacon destination priority tiers.
#define NPC_MULE_BEACON_PRIORITY_SCIENCE 1
#define NPC_MULE_BEACON_PRIORITY_CARGO 2
#define NPC_MULE_BEACON_PRIORITY_ENGINEERING 3
#define NPC_MULE_BEACON_PRIORITY_OTHER 4

/// Medic job state labels.
#define MED_STATE_RESOLVE "resolving"
#define MED_STATE_TRIAGE "triage"
#define MED_STATE_STABILIZE "stabilizing"
#define MED_STATE_SCAN "scanning"
#define MED_STATE_SLEEPER "sleeper care"
#define MED_STATE_IV "blood transfusion"
#define MED_STATE_MANUAL "treating"
#define MED_STATE_PILL_PREP "preparing pills"
#define MED_STATE_PILL_DISPENSE "dispensing pills"
#define MED_STATE_PILL_MIX "mixing pills"
#define MED_STATE_PILL_MAKE "creating pills"
#define MED_STATE_PILL_GATHER "gathering pills"
#define MED_STATE_PILL_DELIVER "delivering pills"
#define MED_STATE_CRYO_PREP "preparing cryomix"
#define MED_STATE_CRYO_GRIND "grinding plasma"
#define MED_STATE_CRYO_DISPENSE "dispensing cryomix"
#define MED_STATE_CRYO_MIX "separating cryomix"
#define MED_STATE_CRYO_LOAD "loading cryo cell"
#define MED_STATE_CRYO_ON "cryo care"
#define MED_STATE_SURGERY_SETUP "preparing surgery"
#define MED_STATE_SURGERY_STEP "operating"
#define MED_STATE_CLONE_SCAN "scanning corpse"
#define MED_STATE_CLONE_START "starting clone"
#define MED_STATE_CLONE_WAIT "watching clone pod"
#define MED_STATE_POST_CLONE "post-clone care"
#define MED_STATE_MORGUE "storing corpse"
#define MED_STATE_STANDBY "standing by"

/// Re-resolution retry interval for missing medbay machines (deciseconds).
#define NPC_MED_RESOLVE_RETRY 300
/// Longest the shared index of medic machine types is trusted without a rebuild (deciseconds).
/// It is rebuilt at once when a machine is created or destroyed; this only bounds a missed change.
#define NPC_MED_MACHINE_CACHE_TIME 600
/// Deciseconds between looks for patients, corpses and clone pods by a unit that is idle or busy
/// with a chore: a critical patient waits at most this much longer than one think.
#define NPC_MED_SCAN_INTERVAL 20
/// Deciseconds a "nothing to do" answer from a chore check (pill stock, cryomix stock, transfusion
/// supplies) stands before the room is scanned again.
#define NPC_MED_CHORE_RECHECK 150
/// Top medbay machine candidates ranked by walking route length.
#define NPC_MED_ENDPOINT_CANDIDATES 3
/// Local A* node budget for ranking medbay machines.
#define NPC_MED_ENDPOINT_NODES 800
/// How long a refusing medbay machine stays blacklisted (deciseconds).
#define NPC_MED_MACHINE_BAD_TIME 6000
/// Consecutive pipeline failures before dropping claim and entering standby.
#define NPC_MED_MAX_PIPELINE_TRIES 3
/// Deciseconds a step must have been failing, besides the count above, before the job is given up.
/// The count alone is reached in three thinks (1.2 s); somebody pausing in a doorway takes longer
/// than that and is no reason to drop a patient.
#define NPC_MED_PIPELINE_FAIL_TIME 50
/// Deciseconds the unit keeps re-trying a walk that somebody is standing in the way of before it
/// gives the job up. Long enough for a person to notice the unit and step aside, short next to the
/// time a patient in critical condition has.
#define NPC_MED_WALK_BLOCKED_WAIT 150
/// Deciseconds a patient or corpse is left alone after being given up because somebody stood in the
/// way: they will have moved on long before `NPC_BLACKLIST_TIME` is up.
#define NPC_MED_MOVER_BLACKLIST_TIME 150
/// Deciseconds held in standby after repeated pipeline failures.
#define NPC_MED_STANDBY_TIME 100
/// Health at or below which a living patient counts as critical for triage.
#define NPC_MED_CRIT_HEALTH 0
/// A change of this much in a critical patient's health is reason to try again a machine that did
/// nothing for them: a tenth of full health, well clear of one tick's drift.
#define NPC_MED_CRIT_RETRY_HEALTH 10
/// Minimum damage sum triggering non-critical medical treatment.
#define NPC_MED_TREAT_DAMAGE 5
/// Reagent unit thresholds for hypospray administration.
#define NPC_MED_HYPO_INAPROVALINE_TARGET 10
#define NPC_MED_HYPO_TRICORD_TARGET 10
#define NPC_MED_HYPO_SPACEACILLIN_TARGET 5
/// Minimum hypospray shot volume required to use a mode without waiting.
#define NPC_MED_HYPO_SHOT_MIN 5
/// Maximum allowed unit concentration before avoiding another sleeper dose (below 20u overdose guard).
#define NPC_MED_SLEEPER_CHEM_CAP 15
/// Standard dose injected via sleeper UI actions (`amounts = list(5, 10, 20)`).
#define NPC_MED_SLEEPER_DOSE 10
/// Deciseconds to wait on a sleeper occupant who can be given nothing more before ejecting them.
/// In time, not thinks: a think count changes meaning whenever NPC_THINK_WAIT does.
#define NPC_MED_SLEEPER_WAIT 150
/// Maximum damage threshold below which sleeper treatment is considered finished.
#define NPC_MED_SLEEPER_DONE_DAMAGE 5
/// Scan radius for finding compatible virus-free blood containers for IV drips.
#define NPC_MED_BLOOD_SCAN_RADIUS 16
/// Scan radius for locating an available IV drip near a patient or medbay home.
#define NPC_MED_IV_SCAN_RADIUS 20
/// Universal donor blood type permitted by IV compatibility check.
#define NPC_MED_UNIVERSAL_DONOR "O-"
/// Watchdog timeout (deciseconds) for async `api_drag_into` / `api_use_async` coroutines.
#define NPC_MED_BUSY_TIMEOUT 100
/// Maximum reagent units dispensed in a single dispenser step (`chem_dispenser.dm:18`).
#define NPC_MED_DISPENSE_AMOUNT 30
/// Units dispensed per point of dispenser energy (`chem_dispenser.dm:307-308`).
#define NPC_MED_DISPENSER_ENERGY_RATIO 10
/// Thinks between dispenser recharge checks when waiting for energy.
#define NPC_MED_ENERGY_WAIT 5
/// Consecutive energy-wait intervals before dropping a stalled pill batch.
#define NPC_MED_ENERGY_TIMEOUTS 6
/// Recursion depth cap for walking `/datum/chemical_reaction` trees.
#define NPC_MED_RECIPE_DEPTH 6
/// Maximum integer base multiplier searched by the recipe planner.
#define NPC_MED_RECIPE_MAX_SCALE 30
/// Floating-point tolerance for exact integer ratio scaling in the recipe planner.
#define NPC_MED_RECIPE_EPSILON 0.001
/// Minimum pills kept stocked per target medicine before starting another batch.
#define NPC_MED_PILL_TARGET 5
/// Target volume (units) synthesized per pill batch (clamped to the beaker's capacity).
#define NPC_MED_PILL_BATCH_VOLUME 50
/// Units of medicine in each pill a unit makes: a 50u batch becomes ten pills.
#define NPC_MED_PILL_UNITS 5
/// Strongest pill a unit will ever make (units): half the standard overdose (`REAGENTS_OVERDOSE`,
/// bicaridine's). A batch the machine's pill-count cap would press into stronger pills is not made.
#define NPC_MED_PILL_MAX_UNITS (REAGENTS_OVERDOSE / 2)
/// Maximum beaker `w_class` accepted by chem dispensers and ChemMasters (`W_CLASS_SMALL`).
#define NPC_MED_PILL_CONTAINER_W W_CLASS_SMALL
/// Scan radius around chemistry machines / home for free beakers.
#define NPC_MED_BEAKER_SCAN_RADIUS 16
/// Scan radius around delivery table / ChemMaster for counting existing pill stock.
#define NPC_MED_PILL_STOCK_RADIUS 12
/// Backoff (deciseconds) before retrying pill production after a failed/unavailable batch.
#define NPC_MED_PILL_BACKOFF_TIME 300
/// Target cryomix units kept in the cryo cell beaker.
#define NPC_MED_CRYO_VOLUME 50
/// Cryomix volume below which the cryo cell beaker is restocked (`NPC_MED_CRYO_VOLUME / 2`).
#define NPC_MED_CRYO_LOW_VOLUME 25
/// Plasma catalyst units required for `DEXALIN` and `CLONEXADONE` reactions (`Chemistry-Recipes.dm:465,540`).
#define NPC_MED_CRYO_PLASMA_CATALYST 5
/// Minimum gas moles required for `cryo_cell/process_occupant()` (`cryo.dm:486`).
#define NPC_MED_CRYO_MIN_MOLES 10
/// Clone loss threshold considered healed in cryo.
#define NPC_MED_CRYO_CLONE_DONE 0
/// Total brute+fire+tox+oxy damage threshold considered healed in cryo.
#define NPC_MED_CRYO_DAMAGE_DONE 5
/// Offset above `T0C` matching `cryo.dm:289,565` temperature regulation cycle threshold.
#define NPC_MED_CRYO_MIN_BODYTEMP 31
/// Deciseconds without improvement in cryo before leaving occupant inside and reporting once.
#define NPC_MED_CRYO_TIMEOUT 1800
/// Maximum eject attempts before yielding.
#define NPC_MED_EJECT_TRIES 3
/// Backoff (deciseconds) before retrying cryomix stocking after an aborted batch.
#define NPC_MED_CRYO_BACKOFF_TIME 300
/// `CRYOXADONE` stoichiometry: 1 dexalin + 1 water + 1 oxygen -> 3 cryoxadone.
#define NPC_MED_CRYO_REAGENT_DIVISOR 3
/// `DEXALIN` stoichiometry: 2 oxygen -> 1 dexalin with plasma catalyst.
#define NPC_MED_CRYO_DEXALIN_OXY_RATIO 2
/// Maximum dexalin produced per cryomix batch (yields up to 90u cryoxadone in a 100u beaker).
#define NPC_MED_CRYO_DEXALIN_MAX_STAGE 30
/// Maximum surgical steps per patient per pass.
#define NPC_MED_SURGERY_MAX_STEPS 12
/// Failed surgical steps before stopping, cauterizing, and reporting.
#define NPC_MED_SURGERY_FAIL_LIMIT 2
/// Deciseconds watchdog for a single `do_surgery` / `do_mob` coroutine (covers up to 11s steps).
#define NPC_MED_SURGERY_STEP_WAIT 150
/// `affected.open` level after cut + retract (required for bone, vein, and non-encased internal surgery).
#define NPC_MED_SURGERY_OPEN_RETRACTED 2
/// `datum/organ/external.open` right after the first incision (`generic.dm`, cut_open).
#define NPC_MED_SURGERY_OPEN_CUT 1
/// `affected.open` level after sawing/closing encased ribcage or skull.
#define NPC_MED_SURGERY_OPEN_ENCASED_CUT 2.5
/// `affected.open` level after retracting encased ribcage or skull (required for encased internal organs/implants).
#define NPC_MED_SURGERY_OPEN_ENCASED 3
/// Deciseconds between attempts to close an open incision that could not be closed (no step
/// available, or the close keeps failing): long enough not to hurt the patient every think.
#define NPC_MED_SURGERY_RETRY 100
/// `datum/organ/internal.robotic` threshold at/above which organic `fix_organ` refuses (`organs_internal.dm:76`).
#define NPC_MED_SURGERY_ROBOTIC_ORG_THRESHOLD 2
/// Failed DNA scans for a missing client before routing corpse to morgue (Decision §7.8).
#define NPC_MED_CLONE_RETRY_LIMIT 3
/// Deciseconds between scan retries while waiting for a player ghost to re-enter corpse.
#define NPC_MED_CLONE_RETRY 100
/// Deciseconds watching an active clone pod before yielding and reporting once.
#define NPC_MED_CLONE_TIMEOUT 1800
/// Attempts one corpse-handling action (a drag into the scanner or onto the tray, a tray click)
/// gets before the corpse is given up. These actions take effect at once, so the first attempt
/// either works or never will; the spare ones cover a think lost to the unit's action delay.
#define NPC_MED_CORPSE_STEP_TRIES 5
/// Biomass required per clone cycle: the game's own figure (`code/modules/medical/cloning.dm:6`),
/// which is compiled before any file that uses this name. If the game drops or renames it the
/// build fails here instead of the unit working from a stale copy.
#define NPC_MED_CLONE_BIOMASS CLONE_BIOMASS
/// Read-only corpse cloning eligibility classifications (`computer/cloning.dm:415-462`).
#define NPC_MED_CORPSE_INELIGIBLE "ineligible"
#define NPC_MED_CORPSE_NO_CLIENT "no_client"
#define NPC_MED_CORPSE_READY "ready"
/// Which corpse is handled first: one that can be scanned now, then one whose player is away,
/// then the rest (which go to the morgue).
#define NPC_MED_CORPSE_PRIO_READY 3
#define NPC_MED_CORPSE_PRIO_NO_CLIENT 2
#define NPC_MED_CORPSE_PRIO_OTHER 1
/// Operating table preference by the area it stands in: a surgery room first, a morgue last.
#define NPC_MED_OPTABLE_TIER_SURGERY 3
#define NPC_MED_OPTABLE_TIER_WARD 2
#define NPC_MED_OPTABLE_TIER_MORGUE 1
/// Which limb is operated on first: an incision already open, then internal bleeding, a damaged
/// organ, a broken bone, and anything else last.
#define NPC_MED_SURGERY_PRIO_OPEN 5
#define NPC_MED_SURGERY_PRIO_BLEED 4
#define NPC_MED_SURGERY_PRIO_ORGAN 3
#define NPC_MED_SURGERY_PRIO_BONE 2
#define NPC_MED_SURGERY_PRIO_OTHER 1
/// Stages of a cryomix batch (`cryo_stage`), in the order they run.
/// A catalyst beaker holding more plasma than the catalyst needs is trimmed down first.
#define NPC_MED_CRYO_STAGE_TRIM_PLASMA "trim_plasma"
/// Dexalin is dispensed and reacted over the plasma catalyst.
#define NPC_MED_CRYO_STAGE_DEXALIN "dexalin"
/// The plasma catalyst is taken out of the reacted Dexalin.
#define NPC_MED_CRYO_STAGE_STRIP_PLASMA "strip_plasma"
/// Cryoxadone is dispensed and reacted on the plasma-free Dexalin.
#define NPC_MED_CRYO_STAGE_CRYOXADONE "cryoxadone"
/// Value sent with a Topic link that is a plain switch ("eject=1"): the machines test that the key
/// is set, not what it holds.
#define NPC_HREF_ON "1"
