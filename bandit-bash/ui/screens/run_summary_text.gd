# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_summary_text.gd
# Author:
# Created:  December 4, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name RunSummaryText
extends RefCounted
## The words a saved run's [CampaignData.RunSummary] shows as, shared by the Main Menu's cards and
## Save Select's: names from the content catalog, where the run was saved, the floor out of the
## map's floor count, and the short date ("Dec 2"). Text only; static, never instantiated.

## The floor shown out of the floor count: "Floor 3 / 18".
const FLOOR_FORMAT: String = "Floor %d / %d"

## Where a run was saved, by the stop's node type name ("Saved at Camp").
const SAVED_AT_FORMAT: String = "Saved at %s"

## Where a run was saved between stops.
const SAVED_ON_MAP: String = "Saved on the map"

## The commander's faction and level: "Mercenary commander · Lv 2".
const COMMANDER_LINE_FORMAT: String = "%s commander · Lv %d"

## The heirlooms carried, their names joined: "Heirlooms: Bent Nail, Old Map".
const HEIRLOOMS_FORMAT: String = "Heirlooms: %s"

## A date as the menus show it: the month's short name and the day, "Dec 2".
const SHORT_DATE_FORMAT: String = "%s %d"

## A short date with its year, for a date outside this year: "Dec 2, 2025".
const YEAR_FORMAT: String = "%s, %d"

## The months' short names, January first; English until the game is localized.
const MONTH_NAMES: PackedStringArray = [
	"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
]


## The run's floor count, from the campaign map rules; 0 when they can't be read.
static func floor_count() -> int:
	var rules: CampaignMapRules = load(CampaignService.MAP_RULES_PATH) as CampaignMapRules
	if rules == null:
		push_error("RunSummaryText: no map rules at %s" % [CampaignService.MAP_RULES_PATH])
		return 0
	return rules.floor_count


## "Floor N / M" for [param floor_number] of [param count] floors; "Floor N" alone with no count.
static func floor_text(floor_number: int, count: int) -> String:
	if count <= 0:
		return "Floor %d" % [floor_number]
	return FLOOR_FORMAT % [floor_number, count]


## Where [param stop] (a [member CampaignData.RunSummary.stop]) says the run was saved.
static func saved_at(stop: String) -> String:
	if stop.is_empty():
		return SAVED_ON_MAP
	var node_type: int = CampaignGraph.NodeType.get(stop.to_upper(), -1)
	if node_type < 0:
		return SAVED_ON_MAP
	return SAVED_AT_FORMAT % [CampaignMapView.TYPE_NAMES.get(node_type, stop.capitalize())]


## The name of unit type [param type_id]; the id itself when the catalog lacks it, so a broken
## save still reads.
static func unit_name(type_id: String) -> String:
	var unit_type: UnitTypeDefinition = EffectCatalog.index().unit_type(type_id)
	if unit_type == null or unit_type.display_name.is_empty():
		return type_id
	return unit_type.display_name


## The name of the faction whose commanders include [param type_id]; empty when none does.
static func faction_name(type_id: String) -> String:
	for resource: Resource in EffectCatalog.index().all_of(EffectCatalog.Kind.FACTION):
		var faction: FactionDefinition = resource as FactionDefinition
		if faction != null and faction.commander_ids.has(type_id):
			return faction.display_name
	return ""


## "Mercenary commander · Lv 2" for [param type_id] at [param level]; "Lv 2" alone with no faction.
static func commander_line(type_id: String, level: int) -> String:
	var faction: String = faction_name(type_id)
	if faction.is_empty():
		return "Lv %d" % [level]
	return COMMANDER_LINE_FORMAT % [faction, level]


## "Heirlooms: …" naming [param heirloom_ids]; empty when there are none.
static func heirlooms_line(heirloom_ids: PackedStringArray) -> String:
	if heirloom_ids.is_empty():
		return ""
	var names: PackedStringArray = []
	for id: String in heirloom_ids:
		var heirloom: HeirloomDefinition = EffectCatalog.index().heirloom(id)
		names.append(heirloom.display_name if heirloom != null else id)
	return HEIRLOOMS_FORMAT % [", ".join(names)]


## [param unix_seconds] (UTC) as a short date in the player's time zone: "Dec 2" in the year of
## [param now_unix] (UTC; below 0: the clock's now), "Dec 2, 2025" in any other. English month
## names until the game is localized.
static func short_date(unix_seconds: int, now_unix: int = -1) -> String:
	if now_unix < 0:
		now_unix = int(Time.get_unix_time_from_system())
	var bias_seconds: int = (Time.get_time_zone_from_system().get("bias", 0) as int) * 60
	var date: Dictionary = Time.get_date_dict_from_unix_time(unix_seconds + bias_seconds)
	var today: Dictionary = Time.get_date_dict_from_unix_time(now_unix + bias_seconds)
	var month: int = date.get("month", 1) as int
	var text: String = SHORT_DATE_FORMAT % [
		MONTH_NAMES[clampi(month, 1, MONTH_NAMES.size()) - 1], date.get("day", 1) as int,
	]
	var year: int = date.get("year", 0) as int
	if year != (today.get("year", 0) as int):
		text = YEAR_FORMAT % [text, year]
	return text
