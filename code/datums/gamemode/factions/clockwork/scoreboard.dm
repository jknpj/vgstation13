/datum/faction/clockwork/GetScoreboard()
	var/dat = ""
	if(ratvar_awoken || stage == FACTION_VICTORY)
		dat += "<br><font color='green'><B>Ratvar has awoken!</B></font>"
	else if(stage == FACTION_DEFEATED)
		dat += "<br><font color='red'><B>The Ark of the Clockwork Justiciar has been destroyed.</B></font>"
	else
		dat += "<br><B>The Ark of the Clockwork Justiciar was never completed.</B>"

	var/silicons_converted = 0
	var/silicons_tracked = 0
	var/harvested = 0
	var/harvest_targets = 0
	dat += "<ul>"
	for(var/datum/objective/O in objective_holder.GetObjectives())
		if(istype(O, /datum/objective/clockwork_escape))
			var/datum/objective/clockwork_escape/E = O
			E.update_needed()
			var/grade
			if(ratvar_awoken || stage == FACTION_VICTORY)
				grade = "<span class='notice'>The shuttle never came.</span>"
			else
				var/escaped = E.count_escaped()
				if(E.force_success || escaped >= E.enlightened_needed)
					grade = "<font color='green'><B>Success!</B> Enough of the Enlightened escaped.</font>"
				else if(escaped > 0)
					grade = "<font color='orange'><B>Partial.</B> Only some of the Enlightened escaped.</font>"
				else
					grade = "<font color='red'><B>Fail.</B> None of the Enlightened escaped.</font>"
			dat += "<li><B>[E.explanation_text]</B> [grade]</li>"
		else if(istype(O, /datum/objective/clockwork_silicons))
			var/datum/objective/clockwork_silicons/SO = O
			var/list/results = SO.count_silicons()
			silicons_converted = results[1]
			silicons_tracked = results[2]
			var/grade
			if(SO.force_success || silicons_tracked == 0 || silicons_converted >= silicons_tracked)
				grade = "<font color='green'><B>Success!</B> Every silicon serves Ratvar.</font>"
			else if(silicons_converted > 0)
				grade = "<font color='orange'><B>Partial.</B> Some silicons serve Ratvar.</font>"
			else
				grade = "<font color='red'><B>Fail.</B> No silicon serves Ratvar.</font>"
			dat += "<li><B>[SO.explanation_text]</B> [grade]</li>"
		else if(istype(O, /datum/objective/target/clockwork_harvest))
			var/datum/objective/target/clockwork_harvest/HO = O
			harvest_targets = HO.targets.len
			harvested = HO.count_harvested()
			var/grade
			if(HO.force_success || (harvest_targets > 0 && harvested >= harvest_targets))
				grade = "<font color='green'><B>Success!</B> Every chosen mind belongs to Ratvar.</font>"
			else if(harvested > 0)
				grade = "<font color='orange'><B>Partial.</B> Some of the chosen minds belong to Ratvar.</font>"
			else
				grade = "<font color='red'><B>Fail.</B> None of the chosen minds belong to Ratvar.</font>"
			dat += "<li><B>[HO.explanation_text]</B> [grade]</li>"
		else
			dat += "<li><B>[O.explanation_text]</B> [O.IsFulfilled() ? "<font color='green'><B>Success!</B></font>" : "<font color='red'><B>Fail.</B></font>"]</li>"
	dat += "</ul>"

	dat += "<br>Peak servants: [peak_servants]"
	dat += "<br>Silicons converted: [silicons_converted] of [silicons_tracked] tracked"
	dat += "<br>Harvested targets: [harvested] of [harvest_targets]"
	dat += "<br>Machines built: [count_structures(/obj/structure/clockwork)]"
	dat += "<br>Claimed areas: [claimed_areas.len]"
	dat += "<br>Peak construction value: [peak_cv]"
	dat += "<br>Tier reached: [highest_tier]"
	var/ark_location = ark_z
	if(isnull(ark_location))
		for(var/obj/structure/clockwork/S in structures)
			if(istype(S, /obj/structure/clockwork/ark))
				var/turf/T = get_turf(S)
				if(T)
					ark_location = T.z
					break
	dat += "<br>Ark: [ratvar_awoken || stage == FACTION_VICTORY ? "completed" : (stage == FACTION_DEFEATED ? "destroyed" : "never completed")]"
	if(!isnull(ark_location))
		dat += ", z-level [ark_location]"

	dat += "<br><FONT size = 2><B>Servants of Ratvar:</B></FONT><br>"
	for(var/datum/role/R in members)
		var/results = R.GetScoreboard()
		if(results)
			dat += results

	stat_collection.add_faction(src)
	return dat

/datum/stat/role/clockwork
	var/peak_servants = 0
	var/peak_cv = 0
	var/tier_reached = CLOCK_TIER_DRIVER
	var/silicons_tracked = 0
	var/silicons_converted = 0
	var/harvested = 0
	var/harvest_targets = 0
	var/machines_built = 0
	var/claimed_areas = 0
	var/ark_z = null
	var/list/components_spent = list()

/datum/stat/role/clockwork/generate_statistics(var/datum/role/R, var/victorious)
	..()
	var/datum/faction/clockwork/F = R.faction
	if(!istype(F))
		return
	peak_servants = F.peak_servants
	peak_cv = F.peak_cv
	tier_reached = F.highest_tier
	ark_z = F.ark_z
	machines_built = F.count_structures(/obj/structure/clockwork)
	claimed_areas = F.claimed_areas.len
	components_spent = F.components_spent.Copy()
	for(var/datum/objective/O in F.objective_holder.GetObjectives())
		if(istype(O, /datum/objective/clockwork_silicons))
			var/datum/objective/clockwork_silicons/SO = O
			var/list/results = SO.count_silicons()
			silicons_converted = results[1]
			silicons_tracked = results[2]
		else if(istype(O, /datum/objective/target/clockwork_harvest))
			var/datum/objective/target/clockwork_harvest/HO = O
			harvested = HO.count_harvested()
			harvest_targets = HO.targets.len
