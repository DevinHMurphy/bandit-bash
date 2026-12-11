# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     combat_results_model.gd
# Author:
# Created:  November 14, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name CombatResultsModel
extends RefCounted
## What the victory sequence shows for one seat after a won combat, or that its co-op map was
## lost ([member is_lost]), read from the run as saved: its combat report
## ([method CampaignRunState.read_combat_report]) and offers (the item pick, its search picks, a
## Key combat's heirloom and recruit pick), with units and items named, and each unit's XP and level before
## the combat, for the recap's bars, and the heals its heirlooms gave after the combat, as saved,
## never read from the run's facts.
##
## Built afresh after every command the sequence sends, so a quit and Continue shows the same
## report and offers. Units are named as the run minted them
## ([method InstanceIdAllocator.label_of]), else by type. Reading only; the text helpers are
## static so other screens can share them.
##
## @tutorial(UL5 plan): docs/plans/2026-11-19-ul5-victory-sequence.md

# ASSUMPTION: (P24 690) the growth in brackets after the points; no board draws the level-up.
## A gained stat's points, then its growth, on the level-up line: [code]MGT +1 (45%)[/code].
const GROWTH_FORMAT: String = "%s (%d%%)"

## The grades and the gold they paid.
var grades: CombatGrades = null

## Each standing unit's XP, in roster order.
var xp_lines: Array[XpLine] = []

## Each unit that fell this combat, in roster order: no award, its stats only. Empty for a report
## saved before stats, which can't tell who fought.
var fallen_lines: Array[XpLine] = []

## Whether the report holds battle stats; false for one saved before them (the recap shows "—").
var has_stats: bool = false

## The seat's gold now, the combat's already added.[br]
## [b]Units:[/b] gold.
var gold_held: int = 0

## The Standout's name; empty when nobody was.
var standout_name: String = ""

## Every level-up, in the order reached.
var level_up_lines: Array[LevelUpLine] = []

## The seat's item pick; null after a Boss, which offers none.
var pick: ItemPick = null

## The definition of each of [member pick]'s offers, in order; null for one not in the catalog.
var offers: Array[ItemDefinition] = []

## The seat's search picks with their offers named, in the order searched; empty with none.
var search_lines: Array[SearchLine] = []

## A Key combat's heirloom offer ([KeyHeirloom]); null after any other combat.
var key_heirloom: KeyHeirloom = null

## The definition of [member key_heirloom]'s heirloom; null with none or one not in the catalog.
var key_heirloom_definition: HeirloomDefinition = null

## A Key combat's recruit pick ([KeyRecruit]), this seat's own; null after any other combat.
var key_recruit: KeyRecruit = null

## Whether this is the Boss's Results, after which the run ends.
var is_boss: bool = false

## Whether the seat's own map failed in a co-op battle that reached its results: no gold, XP, pick
## or Standout, so [member grades] pays nothing and every list is empty but
## [member lost_map_heals].
var is_lost: bool = false

## With [member is_lost], each heirloom's Combat ended heal across the seat's units, in the order
## owned, read from [constant CampaignRunState.LOST_MAP_HEALS_KEY]; empty otherwise. A won seat's
## heals are on its lines ([member XpLine.heals]).
var lost_map_heals: Array[HealLine] = []

## XP needed per level ([member CombatRewardRules.xp_per_level]).[br]
## [b]Units:[/b] XP.
var xp_per_level: int = 0


## Whether every choice is made, so the run can go on: the item pick and every search pick taken
## or skipped, or not offered.
func can_continue() -> bool:
	for line: SearchLine in search_lines:
		if not line.search.pick.is_resolved:
			return false
	return pick == null or pick.is_resolved


## What became of the item pick ([method outcome_of]).
func pick_outcome() -> String:
	return outcome_of(pick, offers)


## Results for seat [param seat] of [param session]'s run. At the run's results a seat with no
## combat report lost its co-op map, and gets a lost model ([member is_lost]); null for a seat
## with no report elsewhere, or an unusable one. [param catalog] null: the loaded one.
## [param rules] null: the shipped ones.
static func build(
		session: CampaignSession,
		seat: int,
		catalog: EffectCatalog.Index = null,
		rules: CombatRewardRules = null
) -> CombatResultsModel:
	var contents: EffectCatalog.Index = catalog if catalog != null else EffectCatalog.index()
	var reward_rules: CombatRewardRules = (
			rules if rules != null else CombatRewardRules.load_default()
	)
	var run: CampaignRunState = session.run
	var seat_run: SeatRun = run.seat_run(seat)
	if seat_run == null or reward_rules == null:
		return null
	var report: CampaignRunState.CombatReport = CampaignRunState.read_combat_report(
			seat_run, reward_rules
	)
	if report == null:
		if (
				run.flow.stage != RunFlow.Stage.RESULTS
				or seat_run.pending_offers.has(CampaignRunState.COMBAT_REPORT_KEY)
		):
			return null
		var lost: CombatResultsModel = CombatResultsModel.new()
		lost.is_lost = true
		lost.grades = CombatGrades.new()
		lost.is_boss = run.is_boss_beaten()
		lost.xp_per_level = reward_rules.xp_per_level
		lost.gold_held = seat_run.gold
		var heals: Dictionary[String, Dictionary] = CampaignRunState.read_lost_map_heals(seat_run)
		lost.lost_map_heals = _total_heals(heals, contents)
		return lost
	var model: CombatResultsModel = CombatResultsModel.new()
	model.grades = report.grades
	model.is_boss = run.is_boss_beaten()
	model.xp_per_level = reward_rules.xp_per_level
	model.has_stats = not report.stats.is_empty()
	model.gold_held = seat_run.gold
	var reached_count: Dictionary[String, int] = {}
	for reached: LevelUp in report.level_ups:
		reached_count[reached.unit_id] = reached_count.get(reached.unit_id, 0) + 1
	var awarded: Dictionary[String, bool] = {}
	for award: XpAward in report.xp:
		var line: XpLine = _line(session.ids, seat_run, award.unit_id, contents, report)
		line.award = award
		var levels: int = reached_count.get(award.unit_id, 0)
		line.level_before = maxi(line.level - levels, 0)
		line.xp_before = maxi(line.xp + levels * model.xp_per_level - award.total, 0)
		model.xp_lines.append(line)
		awarded[award.unit_id] = true
		if award.is_standout:
			model.standout_name = line.name
	for unit: UnitInstance in seat_run.army + seat_run.fallen:
		if report.stats.has(unit.instance_id) and not awarded.has(unit.instance_id):
			var fallen: XpLine = _line(session.ids, seat_run, unit.instance_id, contents, report)
			fallen.is_fallen = true
			model.fallen_lines.append(fallen)
	for reached: LevelUp in report.level_ups:
		var leveled: LevelUpLine = LevelUpLine.new()
		leveled.unit_id = reached.unit_id
		leveled.name = unit_name(session.ids, seat_run, reached.unit_id, contents)
		leveled.level = reached.level
		var leveled_unit: UnitInstance = seat_run.unit(reached.unit_id)
		leveled.gains = gains_text(reached.gains, _growths(leveled_unit, contents))
		model.level_up_lines.append(leveled)
	model.pick = ItemPick.pending(seat_run)
	if model.pick != null:
		for offer: ItemPick.Offer in model.pick.offers:
			model.offers.append(contents.item(offer.definition_id))
	for search: SearchPick in SearchPick.pending(seat_run):
		var search_line: SearchLine = SearchLine.new()
		search_line.search = search
		for offer: ItemPick.Offer in search.pick.offers:
			search_line.offers.append(contents.item(offer.definition_id))
		model.search_lines.append(search_line)
	model.key_heirloom = KeyHeirloom.pending(seat_run)
	if model.key_heirloom != null:
		model.key_heirloom_definition = contents.heirloom(model.key_heirloom.heirloom_id)
	model.key_recruit = KeyRecruit.pending(seat_run)
	return model


## The name [param unit_id] of [param seat_run] shows by: its minted label in [param ids], else
## its unit type's name, else the id itself.
static func unit_name(
		ids: InstanceIdAllocator,
		seat_run: SeatRun,
		unit_id: String,
		catalog: EffectCatalog.Index
) -> String:
	var label: String = ids.label_of(unit_id) if ids != null else ""
	if not label.is_empty():
		return label
	var unit: UnitInstance = seat_run.unit(unit_id)
	var unit_type: UnitTypeDefinition = unit.definition(catalog) if unit != null else null
	if unit_type != null and not unit_type.display_name.is_empty():
		return unit_type.display_name
	return unit_id


## What became of [param item_pick], whose offers' definitions are [param definitions]: empty
## while it is open or null, else what was taken, or that it was skipped.
static func outcome_of(item_pick: ItemPick, definitions: Array[ItemDefinition]) -> String:
	if item_pick == null or not item_pick.is_resolved:
		return ""
	if item_pick.taken == ItemPick.NOT_TAKEN:
		return "Skipped."
	var taken_offer: ItemPick.Offer = item_pick.offers[item_pick.taken]
	var definition: ItemDefinition = (
			definitions[item_pick.taken] if item_pick.taken < definitions.size() else null
	)
	return "Took %s." % [item_name(definition, taken_offer.definition_id)]


## [param definition]'s name; [param fallback] (its content id) when it is null or unnamed.
static func item_name(definition: ItemDefinition, fallback: String = "") -> String:
	if definition == null or definition.display_name.is_empty():
		return fallback
	return definition.display_name


## [param definition]'s rarity and kind, and a weapon's type and numbers, on two lines:
## [code]Rare weapon · sword[/code] then [code]Dmg 5 · Hit 80 · Crit 5 · Rng 1-2[/code].
static func item_details(definition: ItemDefinition) -> String:
	if definition == null:
		return "Not in the catalog"
	var rarity: String = (ItemDefinition.Rarity.find_key(definition.rarity) as String).capitalize()
	var line: String = "%s %s" % [rarity, definition.kind]
	if not definition is WeaponDefinition:
		return line
	var weapon: WeaponDefinition = definition
	# NOTE: the weapon's own range, not ExchangeResolver.weapon_range's: an offer has no holder and
	# Results has no combat engine, so a Short Quiver's bows show their reach in battle.
	var reach: String = (
			str(weapon.range_min) if weapon.range_min == weapon.range_max
			else "%d-%d" % [weapon.range_min, weapon.range_max]
	)
	return "%s · %s\nDmg %d · Hit %d · Crit %d · Rng %s" % [
		line, weapon.weapon_type, weapon.damage, weapon.hit, weapon.crit, reach,
	]


## [param line], one heirloom's heal on one unit, as its recap row reads it:
## [code]+9 HP · Blood Mead[/code].
static func heal_text(line: HealLine) -> String:
	return "+%d HP · %s" % [line.amount, line.name]


## [param line], one heirloom's heal across a lost map's units, as its screen reads it:
## [code]Blood Mead: your units heal, 18 HP in all[/code].
static func lost_map_heal_text(line: HealLine) -> String:
	return "%s: your units heal, %d HP in all" % [line.name, line.amount]


## [param gains] as text, in stat order, each stat in [param growths] (percent by stat) with its
## growth beside its points: [code]HP +1 (70%), MGT +2[/code]; [code]no gains[/code] when empty.
static func gains_text(gains: Dictionary[int, int], growths: Dictionary[int, int] = {}) -> String:
	var parts: PackedStringArray = []
	var stats: Array[int] = []
	stats.assign(gains.keys())
	stats.sort()
	for stat: int in stats:
		var stat_name: Variant = CombatValue.Stat.find_key(stat)
		var part: String = "%s +%d" % [stat_name if stat_name != null else str(stat), gains[stat]]
		if growths.has(stat):
			part = GROWTH_FORMAT % [part, growths[stat]]
		parts.append(part)
	return "no gains" if parts.is_empty() else ", ".join(parts)


# A line for unit_id of seat_run: its name, its level, XP and HP now, and its stats from report.
static func _line(
		ids: InstanceIdAllocator,
		seat_run: SeatRun,
		unit_id: String,
		catalog: EffectCatalog.Index,
		report: CampaignRunState.CombatReport
) -> XpLine:
	var line: XpLine = XpLine.new()
	line.unit_id = unit_id
	line.name = unit_name(ids, seat_run, unit_id, catalog)
	var unit: UnitInstance = seat_run.unit(unit_id)
	line.unit_type_id = unit.unit_type_id if unit != null else ""
	line.level = unit.level if unit != null else 0
	line.xp = unit.xp if unit != null else 0
	if unit != null:
		line.max_hp = unit.stats(catalog).get_int(CombatValue.Key.HP)
		line.hp = line.max_hp if unit.hp == UnitInstance.FULL_HP else unit.hp
	line.level_before = line.level
	line.xp_before = line.xp
	line.stats = report.stats.get(unit_id, PackedInt32Array())
	for heirloom_id: String in report.heals:
		var by_unit: Dictionary = report.heals[heirloom_id]
		if by_unit.has(unit_id):
			line.heals.append(_heal_line(heirloom_id, by_unit[unit_id] as int, catalog))
	return line


# unit's growth by stat, in percent, as unit detail shows it (UnitDetailViewModel._add_progress):
# a stat its type grows, or one with any growth; empty for no unit or one whose type isn't in
# catalog, so its gains show alone. Read now, after the level-up, as unit detail reads it.
static func _growths(unit: UnitInstance, catalog: EffectCatalog.Index) -> Dictionary[int, int]:
	var growths: Dictionary[int, int] = {}
	var unit_type: UnitTypeDefinition = unit.definition(catalog) if unit != null else null
	if unit_type == null:
		return growths
	for stat: int in CombatValue.Stat.values():
		var growth: int = unit.growth(catalog, stat)
		if growth > 0 or unit_type.growths.has(stat):
			growths[stat] = growth
	return growths


# A heal line for each heirloom in heals (a report's heals shape), its HP summed over the units.
static func _total_heals(
		heals: Dictionary[String, Dictionary], catalog: EffectCatalog.Index
) -> Array[HealLine]:
	var lines: Array[HealLine] = []
	for heirloom_id: String in heals:
		var total: int = 0
		for amount: Variant in heals[heirloom_id].values():
			total += amount as int
		lines.append(_heal_line(heirloom_id, total, catalog))
	return lines


# A heal line of amount HP by heirloom_id, named and drawn from catalog; a heirloom missing from
# it shows its id and no icon.
static func _heal_line(heirloom_id: String, amount: int, catalog: EffectCatalog.Index) -> HealLine:
	var line: HealLine = HealLine.new()
	line.heirloom_id = heirloom_id
	line.amount = amount
	line.name = heirloom_id
	var definition: HeirloomDefinition = catalog.heirloom(heirloom_id)
	if definition == null:
		return line
	if not definition.display_name.is_empty():
		line.name = definition.display_name
	line.icon = definition.icon
	line.is_curse = definition is CurseDefinition
	return line


## One unit's recap line: its XP for a standing unit, its stats alone for a fallen one.
class XpLine:
	extends RefCounted

	## Instance id of the unit.
	var unit_id: String = ""
	## The unit's name.
	var name: String = ""
	## Content id of its unit type, for its sprite; empty for a unit no longer in the run.
	var unit_type_id: String = ""
	## What it earned; null for a unit that fell, which earns none.
	var award: XpAward = null
	## Its level now, after any level-ups.
	var level: int = 0
	## Its XP toward the next level now.
	var xp: int = 0
	## Its level before this combat's XP; [member level] for a fallen unit.
	var level_before: int = 0
	## Its XP toward the next level before this combat's XP, worked out from the report: the rest
	## carries and there is no level cap, so it is exact.
	var xp_before: int = 0
	## Its battle stats, indexed by [enum BattleStats.Stat]; empty when the report has none.
	var stats: PackedInt32Array = []
	## Whether it fell this combat.
	var is_fallen: bool = false
	## Its HP now, as saved after the combat and its heals; 0 for a fallen unit.[br]
	## [b]Units:[/b] HP.
	var hp: int = 0
	## Its maximum HP now, after any level-ups; 0 for a unit no longer in the run.[br]
	## [b]Units:[/b] HP.
	var max_hp: int = 0
	## What each Combat ended heal gave it after the combat, one per heirloom in the order owned;
	## empty when none healed it, or the report predates heals.
	var heals: Array[HealLine] = []


## One heirloom's Combat ended heal: on one unit ([member XpLine.heals]), or summed over a lost
## map's units ([member CombatResultsModel.lost_map_heals]).
class HealLine:
	extends RefCounted

	## Content id of the heirloom.
	var heirloom_id: String = ""
	## Its name; its id when it isn't in the catalog.
	var name: String = ""
	## Its symbol; null when it has none or isn't in the catalog.
	var icon: Texture2D = null
	## Whether it is a curse.
	var is_curse: bool = false
	## The HP it gave.[br]
	## [b]Units:[/b] HP, above 0.
	var amount: int = 0


## One level-up's line.
class LevelUpLine:
	extends RefCounted

	## Instance id of the unit.
	var unit_id: String = ""
	## The unit's name.
	var name: String = ""
	## The level it reached.
	var level: int = 0
	## The stat points gained, each with the unit's growth % where it has one to read, as
	## [method CombatResultsModel.gains_text] writes them.
	var gains: String = ""


## One search pick with its offers' definitions.
class SearchLine:
	extends RefCounted

	## The saved pick, its source and offers.
	var search: SearchPick = null
	## The definition of each offer, in order; null for one not in the catalog.
	var offers: Array[ItemDefinition] = []
