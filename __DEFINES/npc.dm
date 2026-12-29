#define NPC_FAIL_NO_ROUTE "no route"
#define NPC_FAIL_GATE "gate"
#define NPC_DIG_DONE "done"
#define NPC_DIG_FAILED "failed"
#define NPC_DIG_NONE "none"
#define NPC_ACT_DONE "done"
#define NPC_ACT_REFUSED "refused"
/// What a ctrl-drag from the middle of a tile sends (`CtrlMouseDropFrom` reads `ctrl` and the icon offsets).
#define NPC_CTRL_DROP_PARAMS "ctrl=1;icon-x=[WORLD_ICON_SIZE / 2];icon-y=[WORLD_ICON_SIZE / 2]"
#define NPC_FAIL_UNSUPPORTED "unsupported"
#define NPC_FAIL_NO_TOOL "no tool"
/// Blocked by something that can move: retry later, the goal is not a dead end.
#define NPC_FAIL_BLOCKED "blocked"
#define NPC_ABANDON_RECHECK_DS 50
#define NPC_OUTPOST_DOCK_RADIUS 10
/// Orthogonal components of a diagonal direction, for the Adjacent() corner rule.
#define NPC_ORTHOGONALS_OF(d) list((d) & (NORTH|SOUTH), (d) & (EAST|WEST))
/// Binary-heap comparator for `datum/npc_search`: lower f first, higher g breaks ties.
#define NPC_SEARCH_BEFORE(A, B) (f[A] < f[B] || (f[A] == f[B] && g[A] > g[B]))

#define NPC_STEP_BLOCKED 0
#define NPC_STEP_WALK 1
#define NPC_STEP_DIG 2

#define NPC_LANE_EXHAUSTED -1
#define NPC_LANE_BLOCKED 0
#define NPC_LANE_REACHABLE 1

/// `machinery.state` of an anchored and welded machine.
#define NPC_DOCK_STATE_WELDED 2

/// `conveyor_switch.position` values.
#define NPC_CONVEYOR_REVERSE -1
#define NPC_CONVEYOR_OFF 0
#define NPC_CONVEYOR_FORWARD 1

#define NPC_STATUS_POPUP_WIDTH 520
#define NPC_STATUS_POPUP_HEIGHT 320

#define NPC_STEP_AWAY_DIST 2
#define NPC_PASSAGE_OPPOSITE_SIDES 2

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

/// A player's viewport: 15x15 tiles.
#define NPC_VIEW_RANGE 7
#define NPC_STEP_TICKS NPC_WALK_DS_PER_TILE
#define NPC_OBSTACLE_SETTLE 2
/// Return sentinel: an obstacle is clearing, so the walk waits one fire.
#define NPC_OBSTACLE_WAIT -1
#define NPC_THINK_WAIT 4
#define NPC_UNCONSCIOUS_LIMIT 300
#define NPC_PATHS_PER_THINK 1
#define NPC_PATH_NODE_LIMIT 250
#define NPC_PATH_EXCLUDES 3
/// One, so the client glides tile to tile instead of skipping the middle one.
#define NPC_STEPS_PER_TICK 1
#define NPC_PATHS_PER_FIRE 1
#define NPC_LATEJOIN_CHECK 300
#define NPC_UNREACHABLE_DISTANCE 99999
#define NPC_RETREAT_HEALTH 0.5
#define NPC_RETREAT_SPREAD 4
#define NPC_RETREAT_RECOVER 0.7
#define NPC_THREAT_CLEAR_TICKS 100
#define NPC_THREAT_IGNORE 0
#define NPC_THREAT_ENGAGE 1
#define NPC_THREAT_AVOID 2
/// A click on an adjacent tile is a melee attack, not a shot.
#define NPC_KA_MIN_RANGE 2
/// Above the recharge fraction, so a unit stops fighting before it has to go and charge.
#define NPC_DEFEND_CELL 0.35
/// `gun/Fire` returns a tick after the shot: past this the click is taken for lost and the unit is free again.
#define NPC_FIRE_BUSY_TIMEOUT 10
#define NPC_WALK_TIMEOUT 120 SECONDS
/// About 48 s of thinks without a step.
#define NPC_MAX_PATHING_FAILURES 120
#define NPC_LONG_PATH_DISTANCE 24
/// REALTIMEOFDAY is in deciseconds.
#define NPC_TICK_TO_MS 100
#define NPC_LINE_RADIUS 16
#define NPC_ENDPOINT_CANDIDATES 2
#define NPC_LINE_SWITCH_RADIUS 8
#define NPC_LINE_SWITCH_TRIES 4
#define NPC_SMELTER_CONSOLE_RETRY 300
#define NPC_ORE_BOX_RADIUS 20
#define NPC_PULL_FAIL_LIMIT 3

#define NPC_ASTEROID_RADIUS 20
#define NPC_ROCK_SCAN_RADIUS 40

#define NPC_ROCK_CACHE_TICKS 100
#define NPC_BOX_FULL_AMOUNT 100
#define NPC_OPEN_GROUND_SIDES 3
#define NPC_INPUT_MIN_SIDES 2
#define NPC_MIN_FREE_EXITS 2
#define NPC_MIN_RELEASE_EXITS 1
#define NPC_DIG_RETRIES 3
#define NPC_DIG_SKIP_TIME 50
#define NPC_LINE_BUSY_WAITS 30
#define NPC_ROUTE_WALK "walk"
#define NPC_ROUTE_HAUL "haul"
#define NPC_ROUTE_RECHARGE "recharge"
#define NPC_ROUTE_SHUTTLE "shuttle"
#define NPC_ROUTE_LINE "line"
#define NPC_ROUTE_WORK "work"
#define NPC_WALK_DS_PER_TILE (NPC_THINK_WAIT / NPC_STEPS_PER_TICK)
/// A walk up to this multiple of the straight line, plus the slack, still counts as walking there.
#define NPC_DIG_DETOUR_FACTOR 2
#define NPC_DIG_DETOUR_SLACK NPC_VIEW_RANGE
#define NPC_WORK_RADIUS_FROM_BOX 6
/// As far as work may stray from the box.
#define NPC_DIG_ROUTE_CAP NPC_WORK_RADIUS_FROM_BOX
/// The padded box around start and goal, about 340 nodes.
#define NPC_DIG_SEARCH_NODES ((2 * NPC_DIG_ROUTE_CAP + 1) * (2 * NPC_DIG_ROUTE_CAP + 1) * 2)
#define NPC_WALK_FAILED 0
#define NPC_WALK_ARRIVED 1
#define NPC_WALK_MOVING 2
#define NPC_REPARK_THINKS 40
#define NPC_LANE_SEARCH_NODES 400
#define NPC_LANE_CHECK_RADIUS 16
#define NPC_HAUL_REPARK_LIMIT 1
#define NPC_RECHARGE_UNBLOCK_LIMIT 1
#define NPC_LINE_APPROACH_TILES 4
#define NPC_LINE_LEAVE_NODES 40
#define NPC_LINE_CLAIM_RETRY 20
#define NPC_LINE_CLAIM_TIMEOUT 600
/// A claim not renewed for this long is swept, so a stalled holder cannot lock an input forever.
#define NPC_LINE_CLAIM_STALE 300
#define NPC_DOCK_ATTACH_RADIUS 8
#define NPC_DOCK_NEAR_RADIUS 1
#define NPC_DOCK_WIDE_RADIUS 2
#define NPC_PORT_SEARCH_RADIUS 8
#define NPC_PORT_OPEN_DETOUR 1
#define NPC_PERCENT 100
#define NPC_CLAIM_PRUNE_TICKS 100
#define NPC_OBSTACLE_WAIT_LIMIT 5
/// Twice the stall window.
#define NPC_MOVER_BLOCK_MEMORY (2 * NPC_HAUL_STALL_TICKS * NPC_THINK_WAIT)
#define NPC_YIELD_THINKS NPC_OBSTACLE_WAIT_LIMIT
/// Long enough for the other unit to cross.
#define NPC_YIELD_HOLD_DS 100
#define NPC_STEP_RETRY_EXCLUDE 3
#define NPC_STEP_REPATH_LIMIT 2
#define NPC_GOAL_ABANDON_TIME 600
#define NPC_PATH_QUEUE_RETRIES 3
#define NPC_PATH_QUEUE_BACKOFF 300
#define NPC_PATH_QUEUE_MOVABLE_BACKOFF 50
#define NPC_RECHARGE_FRACTION 0.25
#define NPC_RECHARGED_FRACTION 0.95
/// Above the game's low-power cutoff, so the game never strips the modules on its own.
#define NPC_CELL_RESERVE 250
#define NPC_DOCK_POWER_TIMEOUT 30 SECONDS
#define NPC_UNLOAD_WAIT 10
#define NPC_UNLOAD_TIMEOUTS 3
#define NPC_SHUTTLE_WAIT 50
#define NPC_SHUTTLE_FAIL_LIMIT 3
#define NPC_BLACKLIST_TIME 3000
#define NPC_HAUL_STALL_TICKS 10
#define NPC_ENDPOINT_BAD_TIME 6000
#define NPC_ENDPOINT_NODES 800
#define NPC_ENDPOINT_RETRY 300
#define NPC_PATH_REPAIR_LOOKAHEAD 12
#define NPC_PATH_REPAIR_NODES 250
/// Station to dock is about 120 tiles of corridor.
#define NPC_LONG_SEARCH_NODES 20000
#define NPC_SEARCH_NODES_PER_FIRE 400
/// About 7.5 ms.
#define NPC_SEARCH_SLICE_TICK_PCT 15
#define NPC_EXHAUSTED_RETRIES 2
#define NPC_EXHAUSTED_RETRY_DS 50
/// A slightly longer route for far fewer nodes.
#define NPC_LONG_SEARCH_WEIGHT 1.2
/// Per tile of straight-line distance, path detours included.
#define NPC_RETURN_DS_PER_TILE 20
#define NPC_RETURN_ROUTE_REFRESH 100
#define NPC_RECHARGE_DEADLINE_SLACK 300
#define NPC_SHUTTLE_TRIP_DS 600
#define NPC_RETURN_MARGIN 1.5
#define NPC_DRAIN_EMA_WEIGHT 0.2
#define NPC_RESUME_RADIUS 5
#define NPC_PARK_SEARCH_NODES 200
#define NPC_ROUTE_JOIN_RADIUS 12
#define NPC_ORE_MEMORY_DS 3000
#define NPC_ORE_MEMORY_MAX 64
#define NPC_EXPLORE_FACE_LIST 16
#define NPC_ROCK_FACES_PER_THINK 12
#define NPC_PLAIN_FACE_DIST_WEIGHT 2
#define NPC_FAILURE_LOG_COOLDOWN 300
#define NPC_PATH_BUDGET_MS 50
#define NPC_THINK_BUDGET_MS 200
/// Off in production; budget violations log regardless.
#define NPC_TRACE_ENABLED FALSE
#define NPC_TRACE_PREFIX "NPCTRACE"
#define NPC_DOCK_TYPE /obj/machinery/recharge_station/npc_dock
#define NPC_UNIT_SERVICE_TAG "autonomous operation"
/// Remaps any cyborg eye sprite (red, green, teal) to autonomous-vehicle blue.
#define NPC_AUTOMATON_EYE_COLOR list(0, 0.65, 1, 0, 0.65, 1, 0, 0.65, 1)

#define NPC_REACH_CACHE_TTL 600
#define NPC_REACH_CACHE_MAX 6
#define NPC_POCKET_FLOOD_NODES 200
#define NPC_POCKET_CACHE_MAX 12
#define NPC_WALK_MISS_TTL 50
#define NPC_WALK_MISS_MAX 8

#define NPC_JOB_IDLE "idle"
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
#define NPC_CONSOLE_ICON_TTL 600
#define NPC_CONSOLE_TECH_PROG 4
#define NPC_CONSOLE_BOARD_GLASS 2000
#define NPC_CONSOLE_BOARD_ACID 20
#define NPC_MAX_PLAYER_UNITS 4
#define NPC_DOCK_TECH_POWER 4
#define NPC_AUTOMATON_TECH_PROG 4
#define NPC_AUTOMATON_TECH_MAT 4
#define NPC_AUTOMATON_TECH_ENG 3
#define NPC_AUTOMATON_MAT_IRON 1500
#define NPC_AUTOMATON_MAT_GLASS 1000
#define NPC_AUTOMATON_MAT_GOLD 500

#define HAULER_STATE_RESOLVE "resolving"
#define HAULER_STATE_GEAR "gearing up"
#define HAULER_STATE_TO_OUTPOST "to outpost"
#define HAULER_STATE_COLLECT "collecting sheets"
#define HAULER_STATE_PACK "packing crate"
#define HAULER_STATE_TO_STATION "to station"
#define HAULER_STATE_DELIVER "delivering"
#define HAULER_STATE_MULE_VERIFY "dispatching mule"
#define HAULER_STATE_CARGO_TASK "handling cargo"
#define HAULER_STATE_RECHARGE "recharging"
#define HAULER_STATE_STANDBY "standing by"
#define NPC_HAULER_METHOD_AUTO "auto"
#define NPC_HAULER_METHOD_MULE "mule"
#define NPC_HAULER_METHOD_DISPOSALS "disposals"
#define NPC_HAULER_DISP_WORKING 0
#define NPC_HAULER_DISP_DONE 1
#define NPC_HAULER_DISP_FAILED -1
#define NPC_CARGO_DELIV_QUEUED "queued"
#define NPC_CARGO_DELIV_ACTIVE "in_progress"
#define NPC_CARGO_DELIV_DONE "done"
#define NPC_CARGO_DELIV_FAILED "failed"
#define NPC_CARGO_DELIV_CANCELED "canceled"
#define NPC_CARGO_MAX_DELIVERIES 20
#define NPC_CARGO_WRAP_CRATE_COST 3
#define NPC_CARGO_WRAP_ITEM_COST 1
#define NPC_CARGO_TASK_SCAN_INTERVAL 20
#define NPC_CARGO_SWITCH_RADIUS 8
#define NPC_HAULER_SYNC_AUTO "auto"
#define NPC_HAULER_SYNC_PATROL "patrol"
#define NPC_HAULER_SYNC_CARGO_ONLY "cargo_only"
#define NPC_HAULER_MIN_PICKUP_DEFAULT 20
#define NPC_HAULER_MIN_PICKUP_MAX 200
#define NPC_HAULER_OUTPOST_IDLE_RETURN 200
#define NPC_HAULER_SYNC_SCAN_INTERVAL 30

#define NPC_MULE_ACT_POWER "power"
#define NPC_MULE_ACT_DISPATCH "dispatch"
#define NPC_MULE_ACT_UNLOAD "unload"

#define NPC_STACKER_BELT_MAX_STEPS 8
#define NPC_HAULER_SHEET_RADIUS 4
#define NPC_HAULER_CRATE_RADIUS 20
#define NPC_HAULER_CRATE_RESCAN 50
#define NPC_HAULER_MULE_RADIUS 40
#define NPC_MULE_MIN_DIST 2
#define NPC_MULE_VERIFY_THINKS 10
#define NPC_HAULER_PACK_STALL_LIMIT 10
#define NPC_HAULER_DISPATCH_SHEETS 50
#define NPC_HAULER_STACKER_RELEASE_MIN 10
#define NPC_HAULER_STACKER_IDLE_DS 200
#define NPC_STACKER_RELEASE_COOLDOWN 50
#define NPC_HAULER_BATCH_WAIT_DS 150
#define NPC_HAULER_DELIVER_DIST 2
#define NPC_HAULER_DEPT_MEDICAL "medical"
#define NPC_HAULER_DEPT_SCIENCE "science"
#define NPC_HAULER_DEPT_MECHANICS "mechanics"
#define NPC_HAULER_DEPT_ENGINEERING "engineering"
#define NPC_HAULER_DEPT_CARGO "cargo"
#define NPC_HAULER_LOC_MEDICAL "@medical"
#define NPC_HAULER_LOC_SCIENCE "@science"
#define NPC_HAULER_LOC_MECHANICS "@mechanics"
#define NPC_HAULER_LOC_ENGINEERING "@engineering"
#define NPC_HAULER_LOC_CARGO "@cargo"
#define NPC_HAULER_MAT_OTHER "*"
#define NPC_HAULER_LIMIT_UNLIMITED -1
#define NPC_HAULER_LIMIT_MAX 500
#define NPC_HAULER_MAX_RULES 20
#define NPC_HAULER_DEFAULT_NEW_LIMIT 20
#define NPC_HAULER_PLASMA_DEFAULT_MEDICAL 10
#define NPC_HAULER_PLASMA_DEFAULT_SCIENCE 50
#define NPC_HAULER_PLASMA_DEFAULT_MECHANICS 20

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

#define NPC_MED_RESOLVE_RETRY 300
#define NPC_MED_MACHINE_CACHE_TIME 600
#define NPC_MED_SCAN_INTERVAL 20
#define NPC_MED_CHORE_RECHECK 150
#define NPC_MED_ENDPOINT_CANDIDATES 3
#define NPC_MED_ENDPOINT_NODES 800
#define NPC_MED_MAX_PIPELINE_TRIES 3
#define NPC_MED_PIPELINE_FAIL_TIME 50
#define NPC_MED_WALK_BLOCKED_WAIT 150
#define NPC_MED_MOVER_BLACKLIST_TIME 150
#define NPC_MED_STANDBY_TIME 100
#define NPC_MED_CRIT_HEALTH 0
#define NPC_MED_CRIT_RETRY_HEALTH 10
/// Under the 100 s that 10u of inaprovaline lasts, so a held patient is dosed again before it runs out.
#define NPC_MED_CRIT_CHECK_INTERVAL 600
#define NPC_MED_DOCTOR_CALL_INTERVAL 3000
/// What a player types in front of a message to speak on the medical channel.
#define NPC_RADIO_KEY_MEDICAL ":m"
#define NPC_MED_TREAT_DAMAGE 5
#define NPC_MED_HYPO_INAPROVALINE_TARGET 10
#define NPC_MED_HYPO_TRICORD_TARGET 10
#define NPC_MED_HYPO_SPACEACILLIN_TARGET 5
#define NPC_MED_HYPO_SHOT_MIN 5
/// Below the 20u overdose.
#define NPC_MED_SLEEPER_CHEM_CAP 15
/// One of the sleeper's own dose buttons.
#define NPC_MED_SLEEPER_DOSE 10
#define NPC_MED_SLEEPER_WAIT 150
#define NPC_MED_SLEEPER_DONE_DAMAGE 5
#define NPC_MED_BLOOD_SCAN_RADIUS 16
#define NPC_MED_IV_SCAN_RADIUS 20
#define NPC_MED_UNIVERSAL_DONOR "O-"
#define NPC_MED_BUSY_TIMEOUT 100
/// The dispenser's largest single amount.
#define NPC_MED_DISPENSE_AMOUNT 30
/// Units dispensed per point of dispenser energy.
#define NPC_MED_DISPENSER_ENERGY_RATIO 10
#define NPC_MED_ENERGY_WAIT 5
#define NPC_MED_ENERGY_TIMEOUTS 6
#define NPC_MED_RECIPE_DEPTH 6
#define NPC_MED_RECIPE_MAX_SCALE 30
#define NPC_MED_RECIPE_EPSILON 0.001
#define NPC_MED_PILL_TARGET 5
#define NPC_MED_PILL_BATCH_VOLUME 50
#define NPC_MED_PILL_UNITS 5
/// Half the standard overdose.
#define NPC_MED_PILL_MAX_UNITS (REAGENTS_OVERDOSE / 2)
#define NPC_MED_PILL_CONTAINER_W W_CLASS_SMALL
#define NPC_MED_BEAKER_SCAN_RADIUS 16
#define NPC_MED_PILL_STOCK_RADIUS 12
#define NPC_MED_PILL_BACKOFF_TIME 300
#define NPC_MED_CRYO_VOLUME 50
#define NPC_MED_CRYO_LOW_VOLUME 25
/// Catalyst units the dexalin and clonexadone reactions need.
#define NPC_MED_CRYO_PLASMA_CATALYST 5
/// Least gas `cryo_cell/process_occupant()` works with.
#define NPC_MED_CRYO_MIN_MOLES 10
#define NPC_MED_CRYO_CLONE_DONE 0
#define NPC_MED_CRYO_DAMAGE_DONE 5
/// Offset above `T0C` of the cryo cell's own temperature threshold.
#define NPC_MED_CRYO_MIN_BODYTEMP 31
#define NPC_MED_CRYO_TIMEOUT 1800
#define NPC_MED_EJECT_TRIES 3
#define NPC_MED_CRYO_BACKOFF_TIME 300
/// `CRYOXADONE` stoichiometry: 1 dexalin + 1 water + 1 oxygen -> 3 cryoxadone.
#define NPC_MED_CRYO_REAGENT_DIVISOR 3
/// `DEXALIN` stoichiometry: 2 oxygen -> 1 dexalin with plasma catalyst.
#define NPC_MED_CRYO_DEXALIN_OXY_RATIO 2
/// Yields up to 90u cryoxadone in a 100u beaker.
#define NPC_MED_CRYO_DEXALIN_MAX_STAGE 30
#define NPC_MED_SURGERY_MAX_STEPS 12
#define NPC_MED_SURGERY_FAIL_LIMIT 2
/// Covers the longest surgery step, 11 s.
#define NPC_MED_SURGERY_STEP_WAIT 150
/// `organ/external.open` after cut and retract.
#define NPC_MED_SURGERY_OPEN_RETRACTED 2
/// `organ/external.open` right after the first incision.
#define NPC_MED_SURGERY_OPEN_CUT 1
/// `organ/external.open` after retracting it.
#define NPC_MED_SURGERY_OPEN_ENCASED 3
/// Long enough not to hurt the patient every think.
#define NPC_MED_SURGERY_RETRY 100
/// `organ/internal.robotic` at or above which the organic `fix_organ` step refuses.
#define NPC_MED_SURGERY_ROBOTIC_ORG_THRESHOLD 2
#define NPC_MED_CLONE_RETRY_LIMIT 3
#define NPC_MED_CLONE_RETRY 100
#define NPC_MED_CLONE_TIMEOUT 1800
#define NPC_MED_CORPSE_STEP_TRIES 5
/// The game's own figure.
#define NPC_MED_CLONE_BIOMASS CLONE_BIOMASS
#define NPC_MED_CORPSE_INELIGIBLE "ineligible"
#define NPC_MED_CORPSE_NO_CLIENT "no_client"
#define NPC_MED_CORPSE_READY "ready"
/// A corpse that can be scanned now, then one whose player is away, then the rest (which go to the morgue).
#define NPC_MED_CORPSE_PRIO_READY 3
#define NPC_MED_CORPSE_PRIO_NO_CLIENT 2
#define NPC_MED_CORPSE_PRIO_OTHER 1
/// A surgery room first, a morgue last.
#define NPC_MED_OPTABLE_TIER_SURGERY 3
#define NPC_MED_OPTABLE_TIER_WARD 2
#define NPC_MED_OPTABLE_TIER_MORGUE 1
/// An incision already open first, then internal bleeding, a damaged organ, a broken bone.
#define NPC_MED_SURGERY_PRIO_OPEN 5
#define NPC_MED_SURGERY_PRIO_BLEED 4
#define NPC_MED_SURGERY_PRIO_ORGAN 3
#define NPC_MED_SURGERY_PRIO_BONE 2
#define NPC_MED_SURGERY_PRIO_OTHER 1
#define NPC_MED_CRYO_STAGE_TRIM_PLASMA "trim_plasma"
#define NPC_MED_CRYO_STAGE_DEXALIN "dexalin"
#define NPC_MED_CRYO_STAGE_STRIP_PLASMA "strip_plasma"
#define NPC_MED_CRYO_STAGE_CRYOXADONE "cryoxadone"
/// The machines test that the key is set, not what it holds.
#define NPC_HREF_ON "1"

#define SURG_STATE_RESOLVE "resolving"
#define SURG_STATE_IDLE "standing by"
#define SURG_STATE_FETCH "fetching replacement"
#define SURG_STATE_SEDATE "sedating patient"
#define SURG_STATE_SETUP "preparing surgery"
#define SURG_STATE_STEP "operating"

#define NPC_SURG_OP_TRAUMA "trauma"
#define NPC_SURG_OP_EYES "eyes"
#define NPC_SURG_OP_FACE "face"
#define NPC_SURG_OP_REMOVE_EMBRYO "remove_embryo"
#define NPC_SURG_OP_REMOVE_IMPLANT "remove_implant"
#define NPC_SURG_OP_PREP_STUMP "prep_stump"
#define NPC_SURG_OP_ATTACH_LIMB "attach_limb"
#define NPC_SURG_OP_REPLACE_ORGAN "replace_organ"
#define NPC_SURG_OP_AMPUTATE "amputate"
#define NPC_SURG_OP_GENDER "gender"

#define NPC_SURG_ORDER_QUEUED "queued"
#define NPC_SURG_ORDER_WAITING "waiting"
#define NPC_SURG_ORDER_ACTIVE "in_progress"
#define NPC_SURG_ORDER_DONE "done"
#define NPC_SURG_ORDER_FAILED "failed"
#define NPC_SURG_ORDER_CANCELED "canceled"

#define NPC_SURG_MAX_ORDERS 24
#define NPC_SURG_CONSOLE_TECH_BIO 2
#define NPC_SURG_STAGE_EYES_DONE 3
#define NPC_SURG_STAGE_FACE_DONE 3
#define NPC_SURG_STAGE_GENITALS_READY 1
#define NPC_SURG_ZONE_EYES "eyes"
#define NPC_SURG_ZONE_MOUTH "mouth"
#define NPC_SURG_STOCK_FREEZER_PRIO 2
#define NPC_SURG_STOCK_LOOSE_PRIO 1
#define NPC_SURG_SEDATE_DOSE 20
#define NPC_SURG_SEDATE_MIN_AMOUNT 10
#define NPC_SURG_SEDATE_READY_SLEEP 10
#define NPC_SURG_SEDATE_TIMEOUT 600
#define NPC_MED_MOVE_WORKING 0
#define NPC_MED_MOVE_DELIVERED 1
#define NPC_MED_MOVE_FAILED -1
#define NPC_MED_BED_PRIO_BORG 3
#define NPC_MED_BED_PRIO_ROLLER 2
#define NPC_MED_BED_PRIO_SURGERY 1
