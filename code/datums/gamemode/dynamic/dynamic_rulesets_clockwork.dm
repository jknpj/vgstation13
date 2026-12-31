/datum/dynamic_ruleset/roundstart/clockwork
	name = "Clockwork Cult"
	role_category = /datum/role/clockwork/servant
	restricted_from_jobs = list("Merchant","AI", "Cyborg", "Mobile MMI", "Security Officer", "Warden", "Detective",
							"Head of Security", "Captain", "Chaplain", "Head of Personnel", "Internal Affairs Agent",
							"Chief Engineer", "Chief Medical Officer", "Research Director", "Brig Medic")
	enemy_jobs = list("Security Officer","Warden", "Detective","Head of Security", "Captain")
	required_pop = list(30,30,25,25,25,20,20,20,15,15)
	required_candidates = 2
	required_enemies = list(2,2,2,2,2,2,2,2,2,2)
	weight = 5
	weight_category = "Cult"
	cost = 35
	requirements = list(90,90,70,40,30,20,10,10,10,10)
	high_population_requirement = 50
	flags = HIGHLANDER_RULESET
	exclusion_group = CLOCK_CULT_EXCLUSION_GROUP

/datum/dynamic_ruleset/roundstart/clockwork/ready(var/forced = 0)
	var/indice_pop = min(10, round(mode.roundstart_pop_ready / 5) + 1)
	required_candidates = forced ? 1 : CLOCK_START_SERVANTS[indice_pop]
	return ..()

/datum/dynamic_ruleset/roundstart/clockwork/choose_candidates()
	var/indice_pop = min(10, round(mode.roundstart_pop_ready / 5) + 1)
	var/servants = CLOCK_START_SERVANTS[indice_pop]
	for(var/i = 1 to servants)
		if(!candidates.len)
			break
		var/mob/M = pick(candidates)
		assigned += M
		candidates -= M
	return assigned.len > 0

/datum/dynamic_ruleset/roundstart/clockwork/execute()
	if(!assigned.len)
		return 0
	var/datum/faction/clockwork/cult = find_active_faction_by_type(/datum/faction/clockwork)
	if(!cult)
		cult = ticker.mode.CreateFaction(/datum/faction/clockwork, null, 1)
	if(!cult)
		return 0
	for(var/mob/M in assigned)
		if(!M.mind)
			continue
		var/datum/role/clockwork/servant/new_servant = new
		new_servant.roundstart = TRUE
		new_servant.greeting = GREET_ROUNDSTART
		if(!new_servant.AssignToRole(M.mind))
			new_servant.Drop()
			continue
		cult.HandleRecruitedRole(new_servant)
		INVOKE_EVENT(cult, /event/clockwork_servant_added, "M" = M.mind, "source" = CLOCK_SERVANT_SOURCE_ROUNDSTART)
	return cult.members.len ? 1 : 0

/datum/dynamic_ruleset/midround/clockwork
	name = "Clockwork Awakening"
	role_category = /datum/role/clockwork/servant
	restricted_from_jobs = list("Merchant","AI", "Cyborg", "Mobile MMI", "Security Officer", "Warden", "Detective",
							"Head of Security", "Captain", "Chaplain", "Head of Personnel", "Internal Affairs Agent",
							"Chief Engineer", "Chief Medical Officer", "Research Director", "Brig Medic")
	enemy_jobs = list("Security Officer","Warden", "Detective","Head of Security", "Captain")
	required_pop = list(30,30,25,25,25,20,20,20,15,15)
	required_candidates = CLOCK_MIDROUND_SERVANTS
	required_enemies = list(2,2,2,2,2,2,2,2,2,2)
	weight = 3
	weight_category = "Cult"
	cost = 25
	requirements = list(90,90,80,60,40,30,20,10,10,10)
	high_population_requirement = 50
	flags = HIGHLANDER_RULESET
	exclusion_group = CLOCK_CULT_EXCLUSION_GROUP

/datum/dynamic_ruleset/midround/clockwork/trim_candidates()
	..()
	for(var/mob/M in living_players)
		if(!ishuman(M) || !M.mind || M.mind.antag_roles.len)
			living_players -= M

/datum/dynamic_ruleset/midround/clockwork/ready(var/forced = 0)
	if(!forced && roundstart_timestamp && (world.time - roundstart_timestamp) > CLOCK_MIDROUND_LATEST)
		return FALSE
	if(living_players.len < required_candidates)
		return FALSE
	return ..()

/datum/dynamic_ruleset/midround/clockwork/choose_candidates()
	if(!living_players.len)
		return FALSE
	for(var/i = 1 to CLOCK_MIDROUND_SERVANTS)
		if(!living_players.len)
			break
		var/mob/M = pick(living_players)
		living_players -= M
		assigned += M
	return assigned.len > 0

/datum/dynamic_ruleset/midround/clockwork/execute()
	if(!assigned.len)
		return 0
	var/datum/faction/clockwork/cult = find_active_faction_by_type(/datum/faction/clockwork)
	if(!cult)
		cult = ticker.mode.CreateFaction(/datum/faction/clockwork, null, 1)
	if(!cult)
		return 0
	for(var/mob/M in assigned)
		cult.add_servant(M, CLOCK_SERVANT_SOURCE_MIDROUND)
	if(!cult.count_servants())
		return 0
	cult.forgeObjectives()
	cult.OnPostSetup()
	return 1
