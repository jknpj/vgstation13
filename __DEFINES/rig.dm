// Rigsuit module complexity budget and capacity tiers.

// Module cost grades. Legacy modules are deliberately cheap: the full
// mechfab-buildable set has to keep fitting every rig subtype, including the
// civilian hardsuit, so that no existing combination is lost.
#define RIG_MODULE_COST_MINOR  4
#define RIG_MODULE_COST_LOW    5
#define RIG_MODULE_COST_MEDIUM 6

// Deliberately expensive modules that the budget is meant to gate.
#define RIG_MODULE_COST_MAJOR   25
#define RIG_MODULE_COST_EXTREME 30

// Capacity tiers. CIVILIAN and DEPARTMENTAL share a value on purpose: the
// lowest real suit must still carry the whole legacy buildable set, which costs
// RIG_MODULE_COST_LEGACY_SET below.
#define RIG_CAPACITY_CIVILIAN     30
#define RIG_CAPACITY_DEPARTMENTAL 30
#define RIG_CAPACITY_FIELD        35
#define RIG_CAPACITY_ADVANCED     40
#define RIG_CAPACITY_ELITE        45
#define RIG_CAPACITY_PRIME        50
#define RIG_CAPACITY_MAXIMUM      55

// Cost of the full legacy buildable set (heavier radiation module):
// health_readout + tank_refiller + speed_boost + plasma_proof + emp_shield +
// rad_shield/adv. Kept as a named value for the balance unit test.
#define RIG_MODULE_COST_LEGACY_SET (RIG_MODULE_COST_MINOR + RIG_MODULE_COST_LOW * 4 + RIG_MODULE_COST_MEDIUM)

// Servo overdrive module.
#define RIG_OVERDRIVE_POWER_USAGE 60

// Capacity expansion module: enough headroom to add one heavy module (overdrive
// is 25) to a full legacy loadout on a departmental suit.
#define RIG_EXPANSION_CAPACITY 25

// Integrated intelligence (pAI) module: cell charge and cooldown per driven step.
#define RIG_AI_MOVE_DELAY 10 // deciseconds between AI-driven steps
#define RIG_AI_MOVE_POWER 5  // cell charge per AI-driven step

// Neural-link power draw (pAI slotted with SOFT_NL + wearer implant + live cell).
// Passive: 1 charge per 2-second object process tick (rig.dm process_rig_modules),
// the same as the helmet light (RIG_LIGHT_POWER_USAGE 1) and the emp/rad shield
// modules (active_power_usage 1): 1800/h, ~18% of the 10000 sundowner cell per hour.
// Per action: 5 charge per forwarded body-control click or throw, matching one
// AI-driven step (RIG_AI_MOVE_POWER 5); movement keeps its own 5/step cost.
#define RIG_NL_PASSIVE_POWER 1
#define RIG_NL_ACTION_POWER 5
