#define CLOCK_BELLIGERENT "belligerent"
#define CLOCK_VANGUARD "vanguard"
#define CLOCK_GEIS "geis"
#define CLOCK_REPLICANT "replicant"
#define CLOCK_HIEROPHANT "hierophant"
#define CLOCK_COMPONENT_IDS list(CLOCK_BELLIGERENT, CLOCK_VANGUARD, CLOCK_GEIS, CLOCK_REPLICANT, CLOCK_HIEROPHANT)

#define CLOCK_SCRIPTURE_BELLIGERENT "scripture_belligerent"
#define CLOCK_SCRIPTURE_SIGIL_OF_TRANSGRESSION "scripture_sigil_of_transgression"
#define CLOCK_SCRIPTURE_VANGUARD "scripture_vanguard"
#define CLOCK_SCRIPTURE_SENTINELS_COMPROMISE "scripture_sentinels_compromise"
#define CLOCK_SCRIPTURE_REPLICANT "scripture_replicant"
#define CLOCK_SCRIPTURE_TINKERERS_CACHE "scripture_tinkerers_cache"
#define CLOCK_SCRIPTURE_HIEROPHANT "scripture_hierophant"
#define CLOCK_SCRIPTURE_WRAITHS_SPECTACLES "scripture_wraiths_spectacles"
#define CLOCK_SCRIPTURE_GEIS "scripture_geis"
#define CLOCK_SCRIPTURE_SIGIL_OF_SUBMISSION "scripture_sigil_of_submission"
#define CLOCK_SCRIPTURE_INTEGRATION_COG "scripture_integration_cog"
#define CLOCK_SCRIPTURE_ABSCOND "scripture_abscond"
#define CLOCK_SCRIPTURE_JUDICIAL_VISOR "scripture_judicial_visor"
#define CLOCK_SCRIPTURE_OCULAR_WARDEN "scripture_ocular_warden"
#define CLOCK_SCRIPTURE_VOLT_VOID "scripture_volt_void"
#define CLOCK_SCRIPTURE_CLOCKWORK_BEHOLDER "scripture_clockwork_beholder"
#define CLOCK_SCRIPTURE_REPLICA_FABRICATOR "scripture_replica_fabricator"
#define CLOCK_SCRIPTURE_FELLOWSHIP_ARMORY "scripture_fellowship_armory"
#define CLOCK_SCRIPTURE_FUNCTION_CALL "scripture_function_call"
#define CLOCK_SCRIPTURE_SPATIAL_GATEWAY "scripture_spatial_gateway"
#define CLOCK_SCRIPTURE_SOUL_VESSEL "scripture_soul_vessel"
#define CLOCK_SCRIPTURE_SCAVENGING_COGSPIDER "scripture_scavenging_cogspider"
#define CLOCK_SCRIPTURE_EMINENCE_SPIRE "scripture_eminence_spire"
#define CLOCK_SCRIPTURE_ANIMA_FRAGMENT "scripture_anima_fragment"
#define CLOCK_SCRIPTURE_SIGILS_OF_TRANSMISSION "scripture_sigils_of_transmission"
#define CLOCK_SCRIPTURE_MEMORY_ALLOCATION "scripture_memory_allocation"
#define CLOCK_SCRIPTURE_INTERDICTION_LENS "scripture_interdiction_lens"
#define CLOCK_SCRIPTURE_MANIA_MOTOR "scripture_mania_motor"
#define CLOCK_SCRIPTURE_RATVARS_GAVEL "scripture_ratvars_gavel"
#define CLOCK_SCRIPTURE_CLOCKWORK_OBELISK "scripture_clockwork_obelisk"
#define CLOCK_SCRIPTURE_MENDING_MOTOR "scripture_mending_motor"
#define CLOCK_SCRIPTURE_VITALITY_MATRIX "scripture_vitality_matrix"
#define CLOCK_SCRIPTURE_TINKERERS_DAEMON "scripture_tinkerers_daemon"
#define CLOCK_SCRIPTURE_CELESTIAL_RIFT "scripture_celestial_rift"
#define CLOCK_SCRIPTURE_NEOVGRE "scripture_neovgre"
#define CLOCK_SCRIPTURE_NEZBERE "scripture_nezbere"
#define CLOCK_SCRIPTURE_SEVTUG "scripture_sevtug"
#define CLOCK_SCRIPTURE_NZCRENTR "scripture_nzcrentr"
#define CLOCK_SCRIPTURE_INATH_NEQ "scripture_inath_neq"
#define CLOCK_SCRIPTURE_ARK_OF_THE_CLOCKWORK_JUSTICIAR "scripture_ark_of_the_clockwork_justiciar"

#define CLOCK_ARK_STATE_FORMING 1
#define CLOCK_ARK_STATE_CHARGING 2
#define CLOCK_ARK_STATE_WAITING 3
#define CLOCK_ARK_STATE_COMPLETE 4
#define CLOCK_ARK_STATE_DESTROYED 5

#define CLOCK_TIER_DRIVER 1
#define CLOCK_TIER_SCRIPT 2
#define CLOCK_TIER_APPLICATION 3
#define CLOCK_TIER_REVENANT 4
#define CLOCK_TIER_JUDGEMENT 5

#define CLOCK_INVOKE_WHISPER 1
#define CLOCK_INVOKE_SPOKEN 2
#define CLOCK_INVOKE_CHANT 3
#define CLOCK_CHANNEL_COMPLETED_EARLY 2 // on_channel_tick return: stop the channel and still finish the recital.

#define CLOCK_RECITE_LOCK_TIMEOUT 5 MINUTES // Recital lock expires if a callback runs away.

#define CLOCK_START_SERVANTS list(2,2,3,3,3,4,4,4,4,4)
#define CLOCK_START_COMPONENTS 2
#define CLOCK_CAP_MIN 5
#define CLOCK_CAP_MAX 10
#define CLOCK_CAP_DIVISOR 4

#define CLOCK_SCRIPTS_CACHES 1
#define CLOCK_SCRIPTS_CV 15
#define CLOCK_APPS_CACHES 3
#define CLOCK_APPS_CV 50
#define CLOCK_APPS_OBELISKS 1
#define CLOCK_REVENANT_CV 100
#define CLOCK_REVENANT_MACHINES 2
#define CLOCK_JUDGEMENT_CV 200

#define CLOCK_MACHINE_INVOKER_RANGE 3
#define CLOCK_MACHINE_INVOKER_WEIGHT 1
#define CLOCK_MIN_LIVING_INVOKERS 1

#define CLOCK_POOL_BASE_CAPACITY 10
#define CLOCK_CACHE_STORAGE 10
#define CLOCK_QUICKBIND_MAX 5

#define CLOCK_CONSTRUCT_CV_PER_SLOT 25
#define CLOCK_CONSTRUCT_MIN 1
#define CLOCK_CONSTRUCT_MAX 6

#define CLOCK_HOLY_DOUBT_MAX 100
#define CLOCK_HOLY_DOUBT_PER_UNIT 2

#define CLOCK_HOLOMAP_FILTER (1<<9)
#define CLOCK_HOLOMAP_ICON 'icons/holomap_markers.dmi'
#define CLOCK_HOLOMAP_MARKER_CACHE "holomap_cache"
#define CLOCK_HOLOMAP_MARKER_OBELISK "holomap_obelisk"
#define CLOCK_HOLOMAP_MARKER_ARK "holomap_ark"
