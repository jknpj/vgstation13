// Mecha defines shared across the chassis, equipment and unit tests.

/// Extra deciseconds before the scheduled ready refresh, so the world.time
/// cooldown timestamp has definitely expired when is_ready() reads it.
#define MECHA_COOLDOWN_REFRESH_GRACE 1

/// Any value above 0 makes a busy module's button draw the empty base icon.
#define MECHA_BUTTON_BUSY_COOLDOWN 1

// Slot keys used by mecha equipment and the UI.
#define MECHA_SLOT_WEAPON "weapon"
#define MECHA_SLOT_UTILITY "utility"
#define MECHA_SLOT_MEDICAL "medical"
#define MECHA_SLOT_SPECIAL "special"

// Bolt states used across the chassis, interaction and UI files.
#define STATE_BOLTSHIDDEN 0
#define STATE_BOLTSEXPOSED 1
#define STATE_BOLTSOPENED 2

#define MECH_PAI_COPILOT 1
#define MECH_PAI_PILOT 2

#define MECHA_PAI_MMI_INSERT_DELAY (4 SECONDS)

// Deciseconds a wormhole stays open on top of the generator's cooldown.
#define WORMHOLE_LIFETIME_MIN 150
#define WORMHOLE_LIFETIME_MAX 300

// Exosuit boosts. A better burn gives more thrust: further, faster, and a shorter cooldown.
/// Moles taken from the fuel tank and burnt by a Quick Boost.
#define MECHA_QUICK_BOOST_CHARGE 1
/// Moles taken from the fuel tank and burnt by an Assault Boost.
#define MECHA_ASSAULT_BOOST_CHARGE 4
/// Litres of the combustion chamber a boost charge burns in.
#define MECHA_BOOST_CHAMBER_VOLUME 70
/// Joules released per mole of charge by the best mix (55% plasma, 45% oxygen). Full thrust.
#define MECHA_BOOST_REFERENCE_ENERGY 220000
/// Joules per mole the ZAS fuel energy release was set to when the reference energy was measured.
#define MECHA_BOOST_REFERENCE_FUEL_RELEASE 2000000
/// Thrust (0 to 1) below which the burn fizzles and the exosuit doesn't move.
#define MECHA_BOOST_FIZZLE_THRUST 0.1
/// Thrust (0 to 1) from which a boost fires cleanly. Below it the thrusters cough and sputter.
#define MECHA_BOOST_CLEAN_THRUST 0.5
/// Thrust (0 to 1) from which the thrusters roar.
#define MECHA_BOOST_ROAR_THRUST 0.9
/// Brute damage a boost's ram deals at zero thrust.
#define MECHA_BOOST_RAM_MIN_DAMAGE 5
/// Brute damage a boost's ram deals at full thrust.
#define MECHA_BOOST_RAM_MAX_DAMAGE 15
/// Tiles a Quick Boost covers at zero thrust.
#define MECHA_QUICK_BOOST_MIN_TILES 1
/// Extra tiles a Quick Boost covers at full thrust.
#define MECHA_QUICK_BOOST_EXTRA_TILES 2
/// Tiles an Assault Boost covers at zero thrust.
#define MECHA_ASSAULT_BOOST_MIN_TILES 3
/// Extra tiles an Assault Boost covers at full thrust.
#define MECHA_ASSAULT_BOOST_EXTRA_TILES 6
/// Deciseconds per boost step at zero thrust.
#define MECHA_BOOST_SLOWEST_STEP 3
/// Deciseconds per boost step at full thrust.
#define MECHA_BOOST_FASTEST_STEP 1
/// Deciseconds a Quick Boost takes to recharge at full thrust.
#define MECHA_QUICK_BOOST_MIN_COOLDOWN (1 SECONDS)
/// Deciseconds a Quick Boost takes to recharge at zero thrust.
#define MECHA_QUICK_BOOST_MAX_COOLDOWN (3 SECONDS)
/// Deciseconds an Assault Boost takes to recharge at full thrust.
#define MECHA_ASSAULT_BOOST_MIN_COOLDOWN (4 SECONDS)
/// Deciseconds an Assault Boost takes to recharge at zero thrust.
#define MECHA_ASSAULT_BOOST_MAX_COOLDOWN (10 SECONDS)
/// Deciseconds an armed Quick Boost waits for a direction.
#define MECHA_QUICK_BOOST_ARM_TIME (2 SECONDS)
/// Cell charge units drawn to ignite the thrusters.
#define MECHA_BOOST_IGNITION_POWER 20
/// Pixels from the exosuit's centre to the exhaust, for a boost along the screen's vertical.
#define MECHA_BOOST_EXHAUST_END 28
/// Pixels from the exosuit's centre to the exhaust, for a boost along the screen's horizontal.
#define MECHA_BOOST_EXHAUST_SIDE 24
/// Deciseconds a Quick Boost exhaust stays on the exosuit.
#define MECHA_QUICK_BOOST_EXHAUST_TIME 5
/// Deciseconds a fizzle's exhaust stays on the exosuit.
#define MECHA_BOOST_FIZZLE_EXHAUST_TIME 4
/// Moles in a full fuel tank: 10 atm in 70 L at 20C.
#define MECHA_BOOST_FULL_TANK_MOLES (10 * ONE_ATMOSPHERE * 70 / (R_IDEAL_GAS_EQUATION * T20C))
/// Colour of the fuel gauge on the boost buttons while a burn is still possible.
#define MECHA_BOOST_FUEL_COLOUR "#a280b2"
/// Deciseconds the wake lingers on the tile the exosuit left.
#define MECHA_BOOST_WAKE_TIME 5

/// Sample count for the wormhole lifetime range check (unit test).
#define MECHA_RANDOM_TEST_SAMPLES 30

// Pile bunker: a melee exosuit weapon that drives a stake through its target.
/// Stakes in a full magazine.
#define MECHA_PILE_BUNKER_MAGAZINE 4
/// Cell charge units to feed one stake into the magazine.
#define MECHA_PILE_BUNKER_STAKE_COST 400
/// Deciseconds of hydraulic wind-up before an armed bunker is ready.
#define MECHA_PILE_BUNKER_ARM_TIME (0.6 SECONDS)
/// When each still of the Arm button's wind-up starts, from the start of the wind-up.
#define MECHA_PILE_BUNKER_ARM_FRAME_STARTS list(0, 0.1 SECONDS, 0.3 SECONDS, 0.5 SECONDS)
/// Deciseconds between strikes. The bunker disarms after each.
#define MECHA_PILE_BUNKER_COOLDOWN (3 SECONDS)
/// Cell charge units drawn each second while armed.
#define MECHA_PILE_BUNKER_ARMED_DRAIN 15
/// Brute damage to a mob, before armour.
#define MECHA_PILE_BUNKER_MOB_DAMAGE 45
/// Damage to an exosuit, before its deflection and absorption.
#define MECHA_PILE_BUNKER_MECH_DAMAGE 80
/// Damage to an object that isn't a window, grille, door or wall.
#define MECHA_PILE_BUNKER_OBJ_DAMAGE 80
/// Armour a stake ignores on a mob.
#define MECHA_PILE_BUNKER_ARMOR_PENETRATION 30
/// Fewest and most tiles a struck mob is thrown back.
#define MECHA_PILE_BUNKER_THROW_MIN 1
#define MECHA_PILE_BUNKER_THROW_MAX 2
/// Deciseconds after an Assault Boost ends in which a strike still carries its momentum.
#define MECHA_PILE_BUNKER_COMBO_WINDOW (1 SECONDS)

/// Spam-guarded occupant messages are dropped inside this window of the last one.
#define OCCUPANT_MESSAGE_INTERVAL (0.5 SECONDS)
/// Extra damage fraction at full thrust for a strike inside the combo window.
#define MECHA_PILE_BUNKER_COMBO_BONUS 0.5
/// Deciseconds the strike effect lingers on the target tile.
#define MECHA_PILE_BUNKER_STRIKE_TIME 4
