#define RANCH_EGG_TELEPORT_RANGE 5
#define RANCH_EGG_SPACE_PERIOD 3
#define RANCH_EGG_SPACE_HOP_RANGE 3
#define RANCH_EGG_EMP_PERIOD 5
#define RANCH_EGG_POPSICLE_THROW_RANGE 3
#define RANCH_EGG_POPSICLE_THROW_SPEED 1
#define RANCH_EGG_MUTE_TICKS 2
#define RANCH_EGG_SLEEP_TICKS 2
#define RANCH_EGG_DREAM_HEAL 10
#define RANCH_EGG_SPICY_HEAL 0.5
#define RANCH_EGG_SPICY_BURP_CHANCE 15
#define RANCH_EGG_PLANT_HEAL 1
#define RANCH_EGG_PLANT_LIGHT 0.3
#define RANCH_EGG_KNIGHT_HEAL 1
#define RANCH_EGG_POWER_HEAL 1.5
#define RANCH_EGG_POWER_METABOLISM 0.1
#define RANCH_EGG_POWER_ACTIVE_TICKS 20
#define RANCH_EGG_EMP_LIGHT_RANGE 0
#define RANCH_EGG_GHOST_NAUSEA_CHANCE 30
#define RANCH_EGG_GHOST_VOMIT_CHANCE 10
#define RANCH_EGG_WIZARD_CASTS 1

// The effect begins on the first tick in a living body and ends once: when the reagent is gone, the body dies, or the effect has run its length, whatever the dose
/datum/reagent/ranch_egg
	id = EXPLICITLY_INVALID_REAGENT_ID
	reagent_state = REAGENT_STATE_LIQUID
	var/mob/living/affected
	var/effect_ticks = 0
	var/max_active_ticks = RANCH_EGG_ACTIVE_TICKS
	var/effect_over = FALSE
	var/list/spell/granted_spells = list()

/datum/reagent/ranch_egg/on_mob_life(mob/living/M)
	if(..())
		return TRUE
	if(effect_over)
		return
	if(!affected)
		affected = M
		effect_ticks = 0
		M.register_event(/event/death, src, nameof(src::affected_died()))
		on_effect_start(M)
	effect_ticks++
	on_effect_tick(M)
	if(effect_ticks >= max_active_ticks)
		effect_over = TRUE
		end_effect(TRUE)

/datum/reagent/ranch_egg/reagent_deleted()
	..()
	if(affected)
		end_effect(TRUE)

/datum/reagent/ranch_egg/Destroy()
	if(affected)
		affected.unregister_event(/event/death, src, nameof(src::affected_died()))
		affected = null
	..()

/datum/reagent/ranch_egg/proc/affected_died(mob/user, body_destroyed)
	end_effect(FALSE)

// The closing effects are skipped when the body died or the effect was cut short, but the cleanup never is
/datum/reagent/ranch_egg/proc/end_effect(completed)
	var/mob/living/M = affected
	affected = null
	M.unregister_event(/event/death, src, nameof(src::affected_died()))
	for(var/spell/S in granted_spells)
		M.remove_spell(S)
		M.spell_list.Remove(S)
	granted_spells.Cut()
	on_effect_end(M, completed && effect_ticks >= RANCH_EGG_MIN_TICKS)

/datum/reagent/ranch_egg/proc/on_effect_start(mob/living/M)
	return

/datum/reagent/ranch_egg/proc/on_effect_tick(mob/living/M)
	return

/datum/reagent/ranch_egg/proc/on_effect_end(mob/living/M, completed)
	return

// Spells the body already has are left alone, so ending the effect never takes away a real one
/datum/reagent/ranch_egg/proc/grant_spell(mob/living/M, spell_type)
	if(locate(spell_type) in M.spell_list)
		return null
	var/spell/S = new spell_type
	S.spell_flags &= ~NEEDSCLOTHES
	if(S.invocation_type != SP_INV_EMOTE)
		S.invocation_type = SP_INV_NONE
	M.add_spell(S)
	granted_spells.Add(S)
	return S

// Egg effects never move anyone who is held, shut in, far away or behind something solid
/datum/reagent/ranch_egg/proc/can_hop_to(mob/living/M, turf/destination)
	var/turf/here = get_turf(M)
	if(!here || !destination || M.loc != here || M.restrained() || M.locked_to)
		return FALSE
	if(here.get_virtual_z() != destination.get_virtual_z() || get_dist(here, destination) > RANCH_EGG_TELEPORT_RANGE)
		return FALSE
	var/area/from_area = here.loc
	var/area/to_area = destination.loc
	if((from_area.flags & NO_TELEPORT) || (to_area.flags & NO_TELEPORT))
		return FALSE
	if(teleport_jam_level(M, TRUE) || teleport_jam_level(destination, TRUE))
		return FALSE
	for(var/turf/between in getline(here, destination))
		if(between != here && is_blocked_turf(between, M))
			return FALSE
	return TRUE

/datum/reagent/ranch_egg/spicy
	name = "Hearth Yolk"
	id = RANCH_EGG_SPICY
	description = "A peppery warmth that settles the stomach."
	color = "#D9571E"

/datum/reagent/ranch_egg/spicy/on_effect_tick(mob/living/M)
	M.heal_overall_damage(RANCH_EGG_SPICY_HEAL, RANCH_EGG_SPICY_HEAL)
	if(prob(RANCH_EGG_SPICY_BURP_CHANCE))
		M.visible_message("<span class='notice'>[M] lets out a burp that smells faintly of woodsmoke.</span>")

/datum/reagent/ranch_egg/plant
	name = "Leafy Yolk"
	id = RANCH_EGG_PLANT
	description = "Green and slightly sweet. It does its work where there is light."
	color = "#5FB04A"

/datum/reagent/ranch_egg/plant/on_effect_tick(mob/living/M)
	var/turf/T = get_turf(M)
	if(T && T.get_lumcount() >= RANCH_EGG_PLANT_LIGHT)
		M.heal_overall_damage(RANCH_EGG_PLANT_HEAL, RANCH_EGG_PLANT_HEAL)

/datum/reagent/ranch_egg/robot
	name = "Static Yolk"
	id = RANCH_EGG_ROBOT
	description = "It tingles on the tongue, and nearby machines do not like it."
	color = "#8E9BA8"

/datum/reagent/ranch_egg/robot/on_effect_tick(mob/living/M)
	if(effect_ticks % RANCH_EGG_EMP_PERIOD)
		return
	M.visible_message("<span class='warning'>A crackle of static jumps off [M].</span>")
	empulse(get_turf(M), RANCH_EMP_NO_HEAVY_RANGE, RANCH_EGG_EMP_LIGHT_RANGE)

/datum/reagent/ranch_egg/purple
	name = "Void Yolk"
	id = RANCH_EGG_PURPLE
	description = "Whoever swallows it feels thin enough to slip under furniture."
	color = "#6A3D9A"
	var/added_passtable = FALSE

/datum/reagent/ranch_egg/purple/on_effect_start(mob/living/M)
	if(!(M.pass_flags & PASSTABLE))
		M.pass_flags |= PASSTABLE
		added_passtable = TRUE

/datum/reagent/ranch_egg/purple/on_effect_end(mob/living/M, completed)
	if(added_passtable)
		M.pass_flags &= ~PASSTABLE
		added_passtable = FALSE

/datum/reagent/ranch_egg/dream
	name = "Dream Yolk"
	id = RANCH_EGG_DREAM
	description = "A drowsy, milky sweetness. It leaves the sleeper better than it found them."
	color = "#B9A7E8"

/datum/reagent/ranch_egg/dream/on_effect_start(mob/living/M)
	to_chat(M, "<span class='notice'>Your eyelids grow heavy.</span>")

/datum/reagent/ranch_egg/dream/on_effect_tick(mob/living/M)
	M.Sleeping(RANCH_EGG_SLEEP_TICKS)

/datum/reagent/ranch_egg/dream/on_effect_end(mob/living/M, completed)
	if(M.sleeping <= RANCH_EGG_SLEEP_TICKS)
		M.SetSleeping(0)
	if(!completed)
		return
	M.heal_overall_damage(RANCH_EGG_DREAM_HEAL, RANCH_EGG_DREAM_HEAL)
	to_chat(M, "<span class='notice'>You surface from a deep, restful dream.</span>")

/datum/reagent/ranch_egg/popsicle
	name = "Frozen Treat Yolk"
	id = RANCH_EGG_POPSICLE
	description = "Sweet, cold and fizzy, and it leaves you feeling oddly springy."
	color = "#63C5E8"

/datum/reagent/ranch_egg/popsicle/on_effect_end(mob/living/M, completed)
	if(!completed || !isturf(M.loc) || M.locked_to)
		return
	M.visible_message("<span class='warning'>[M] pops off in a random direction!</span>")
	M.throw_at(get_edge_target_turf(M, pick(alldirs)), RANCH_EGG_POPSICLE_THROW_RANGE, RANCH_EGG_POPSICLE_THROW_SPEED)

/datum/reagent/ranch_egg/wizard
	name = "Arcane Yolk"
	id = RANCH_EGG_WIZARD
	description = "It fizzes with a single spark of something magical."
	color = "#3F5BD9"

/datum/reagent/ranch_egg/wizard/on_effect_start(mob/living/M)
	var/spell/S = grant_spell(M, /spell/targeted/projectile/magic_missile/ranch)
	if(S)
		// One cast, so an egg cannot turn a meal into a weapon
		S.charge_type = SP_CHARGES
		S.charge_cooldown_max = RANCH_EGG_WIZARD_CASTS
		S.charge_counter = RANCH_EGG_WIZARD_CASTS

/datum/reagent/ranch_egg/ghost
	name = "Haunted Yolk"
	id = RANCH_EGG_GHOST
	description = "Cold going down, and it does not stay down."
	color = "#C9D6E2"

/datum/reagent/ranch_egg/ghost/on_effect_tick(mob/living/M)
	if(prob(RANCH_EGG_GHOST_NAUSEA_CHANCE))
		to_chat(M, "<span class='warning'>Something cold turns over in your stomach.</span>")
	if(prob(RANCH_EGG_GHOST_VOMIT_CHANCE) && ishuman(M))
		var/mob/living/carbon/human/H = M
		H.vomit()

/datum/reagent/ranch_egg/knight
	name = "Stalwart Yolk"
	id = RANCH_EGG_KNIGHT
	description = "Dense and hearty. Bruises seem to think twice."
	color = "#8F96A3"

/datum/reagent/ranch_egg/knight/on_effect_tick(mob/living/M)
	M.heal_overall_damage(RANCH_EGG_KNIGHT_HEAL, 0)

/datum/reagent/ranch_egg/mime
	name = "Hushed Yolk"
	id = RANCH_EGG_MIME
	description = "Swallowing it leaves your lips sealed and your hands looking for a wall."
	color = "#E8E8E8"

/datum/reagent/ranch_egg/mime/on_effect_start(mob/living/M)
	grant_spell(M, /spell/aoe_turf/conjure/forcewall/mime)

/datum/reagent/ranch_egg/mime/on_effect_tick(mob/living/M)
	M.Mute(RANCH_EGG_MUTE_TICKS)

/datum/reagent/ranch_egg/mime/on_effect_end(mob/living/M, completed)
	if(M.say_mute <= RANCH_EGG_MUTE_TICKS)
		M.say_mute = 0

/datum/reagent/ranch_egg/time
	name = "Tick Yolk"
	id = RANCH_EGG_TIME
	description = "It tastes like a moment you have already had."
	color = "#D9B44A"
	var/turf/origin

/datum/reagent/ranch_egg/time/on_effect_start(mob/living/M)
	origin = get_turf(M)

/datum/reagent/ranch_egg/time/on_effect_end(mob/living/M, completed)
	var/turf/back_to = origin
	origin = null
	if(!completed || back_to == get_turf(M))
		return
	if(can_hop_to(M, back_to) && do_teleport(M, back_to, FALSE))
		to_chat(M, "<span class='notice'>The moment skips, and you are back where you began.</span>")
	else
		to_chat(M, "<span class='notice'>The moment tugs at you, but the way back is shut.</span>")

/datum/reagent/ranch_egg/space
	name = "Starlit Yolk"
	id = RANCH_EGG_SPACE
	description = "Swallowing it feels like standing in two places at once."
	color = "#1B1F4B"

/datum/reagent/ranch_egg/space/on_effect_tick(mob/living/M)
	if(effect_ticks % RANCH_EGG_SPACE_PERIOD)
		return
	var/turf/here = get_turf(M)
	var/list/options = list()
	for(var/turf/simulated/floor/T in orange(RANCH_EGG_SPACE_HOP_RANGE, here))
		if(can_hop_to(M, T))
			options.Add(T)
	if(options.len && do_teleport(M, pick(options), FALSE))
		M.visible_message("<span class='notice'>[M] blinks and is suddenly standing a few steps away.</span>")

/datum/reagent/ranch_egg/power
	name = "Vigor Yolk"
	id = RANCH_EGG_POWER
	description = "A rich, heavy warmth that mends what ails you."
	color = "#E8C547"
	custom_metabolism = RANCH_EGG_POWER_METABOLISM
	max_active_ticks = RANCH_EGG_POWER_ACTIVE_TICKS

/datum/reagent/ranch_egg/power/on_effect_tick(mob/living/M)
	M.heal_overall_damage(RANCH_EGG_POWER_HEAL, RANCH_EGG_POWER_HEAL)
	M.adjustToxLoss(-RANCH_EGG_POWER_HEAL)
	M.adjustOxyLoss(-RANCH_EGG_POWER_HEAL)

#undef RANCH_EGG_TELEPORT_RANGE
#undef RANCH_EGG_SPACE_PERIOD
#undef RANCH_EGG_SPACE_HOP_RANGE
#undef RANCH_EGG_EMP_PERIOD
#undef RANCH_EGG_POPSICLE_THROW_RANGE
#undef RANCH_EGG_POPSICLE_THROW_SPEED
#undef RANCH_EGG_MUTE_TICKS
#undef RANCH_EGG_SLEEP_TICKS
#undef RANCH_EGG_DREAM_HEAL
#undef RANCH_EGG_SPICY_HEAL
#undef RANCH_EGG_SPICY_BURP_CHANCE
#undef RANCH_EGG_PLANT_HEAL
#undef RANCH_EGG_PLANT_LIGHT
#undef RANCH_EGG_KNIGHT_HEAL
#undef RANCH_EGG_POWER_HEAL
#undef RANCH_EGG_POWER_METABOLISM
#undef RANCH_EGG_POWER_ACTIVE_TICKS
#undef RANCH_EGG_EMP_LIGHT_RANGE
#undef RANCH_EGG_GHOST_NAUSEA_CHANCE
#undef RANCH_EGG_GHOST_VOMIT_CHANCE
#undef RANCH_EGG_WIZARD_CASTS
