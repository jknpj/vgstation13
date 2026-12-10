/*
	NPC unit module: server-side controllers for lowpop station jobs.

	Borg-only. No human crewmember code, no game-logic patches.

	Include order matters: DM resolves a var's type path at parse time, so types used in
	var declarations must be declared before the file that declares them. The three
	cross-links that form a cycle (unit.npc_brain, actor.owner, job.brain) are kept
	untyped on purpose.
*/

#include "npc_defines.dm"
#include "npc_subsystem.dm"
#include "npc_path.dm"
#include "npc_search.dm"
#include "npc_memory.dm"
#include "npc_intent.dm"
#include "npc_dock.dm"
#include "npc_unit.dm"
#include "npc_actor.dm"
#include "npc_api.dm"
#include "npc_act.dm"
#include "npc_borg_job.dm"
#include "npc_borg_brain.dm"
#include "npc_borg_map.dm"
#include "npc_borg_miner.dm"
#include "npc_borg_admin.dm"
