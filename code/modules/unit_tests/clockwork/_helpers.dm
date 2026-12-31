/datum/unit_test/clockwork_api_stubs/start()
	var/list/expected_scriptures = list(
		"belligerent", "sigil_of_transgression", "vanguard", "sentinels_compromise",
		"replicant", "tinkerers_cache", "hierophant", "wraiths_spectacles",
		"geis", "sigil_of_submission", "integration_cog", "abscond",
		"judicial_visor", "ocular_warden", "volt_void", "clockwork_beholder",
		"replica_fabricator", "fellowship_armory", "function_call", "spatial_gateway",
		"soul_vessel", "scavenging_cogspider", "eminence_spire",
		"anima_fragment", "sigils_of_transmission", "memory_allocation", "interdiction_lens",
		"mania_motor", "ratvars_gavel", "clockwork_obelisk", "mending_motor",
		"vitality_matrix", "tinkerers_daemon", "celestial_rift",
		"neovgre", "nezbere", "sevtug", "nzcrentr", "inath_neq",
		"ark_of_the_clockwork_justiciar",
	)
	for(var/id in expected_scriptures)
		var/datum/clockwork_scripture/S = get_clockwork_scripture(id)
		if(isnull(S))
			TEST_FAIL("scripture registry is missing [id]")
		else if(S.id != id)
			TEST_FAIL("scripture registry returned [S.id] for [id]")

	var/datum/faction/clockwork/faction = allocate(/datum/faction/clockwork)
	factions_with_hud_icons -= faction

	var/list/stub_types = list(
		/datum/role/clockwork/servant,
		/datum/role/clockwork/eminence,
		/datum/ai_laws/ratvar,
		/datum/clockwork_scripture,
		/datum/objective/clockwork_escape,
		/datum/objective/clockwork_silicons,
		/datum/objective/target/clockwork_harvest,
		/datum/stat/role/clockwork,
		/datum/map_element/dungeon/reebe,
		/datum/find/ratvar_relic,
		/datum/rcd_schematic/clockwork,
		/datum/rcd_schematic/clockwork/convert,
		/datum/rcd_schematic/clockwork/brass,
		/datum/rcd_schematic/clockwork/repair,
		/obj/item/clockwork_component,
		/obj/item/clockwork_slab,
		/obj/item/clockwork_integration_cog,
		/obj/item/device/mmi/posibrain/soul_vessel,
		/obj/item/device/rcd/clockwork,
		/obj/structure/clockwork,
		/obj/structure/clockwork/cache,
		/obj/structure/clockwork/warden,
		/obj/structure/clockwork/obelisk,
		/obj/structure/clockwork/chronometer,
		/obj/structure/clockwork/mania_motor,
		/obj/structure/clockwork/mending_motor,
		/obj/structure/clockwork/interdiction_lens,
		/obj/structure/clockwork/daemon,
		/obj/structure/clockwork/ark,
		/obj/structure/clockwork/eminence_spire,
		/obj/effect/clockwork_sigil,
		/obj/effect/clockwork_sigil/submission,
		/obj/effect/clockwork_sigil/transgression,
		/obj/effect/clockwork_sigil/transmission,
		/obj/effect/clockwork_sigil/vitality,
		/mob/living/simple_animal/hostile/clockwork,
		/mob/living/simple_animal/hostile/clockwork/anima_fragment,
		/mob/living/simple_animal/hostile/clockwork/beholder,
		/mob/living/simple_animal/hostile/clockwork/warrior_revenant,
		/mob/living/simple_animal/hostile/clockwork/general,
		/mob/living/simple_animal/hostile/clockwork/general/nezbere,
		/mob/living/simple_animal/hostile/clockwork/general/inath_neq,
		/mob/living/simple_animal/hostile/clockwork/general/sevtug,
		/mob/living/simple_animal/hostile/clockwork/general/nzcrentr,
		/mob/camera/eminence,
		/obj/mecha/combat/neovgre,
	)
	for(var/type in stub_types)
		var/instance = allocate(type)
		if(isnull(instance))
			TEST_FAIL("[type] could not be instantiated")
	var/obj/item/clockwork_slab/quickbind_target = allocate(/obj/item/clockwork_slab)
	var/datum/action/item_action/clockwork_quickbind/quickbind = allocate(/datum/action/item_action/clockwork_quickbind, quickbind_target)
	TEST_ASSERT_NOTNULL(quickbind, "quickbind action could not be instantiated")
	qdel(quickbind)
