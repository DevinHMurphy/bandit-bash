# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_select_model.gd
# Author:
# Created:  November 30, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name CommanderSelectModel
extends RefCounted
## A faction's commanders as the commander select shows them: [method build] reads the faction's
## [member FactionDefinition.commander_ids], in order, and each commander's [UnitTypeDefinition]
## and Commander Heirloom through the catalog, and never changes them. Every effect line is the
## carrier's own [method EffectCarrierDefinition.describe_marked] text, keywords marked for
## [EffectText]; nothing here is worded by hand. A listed id the catalog lacks is left out, and
## the catalog's problems say why.
##
## @tutorial(Commanders plan): docs/plans/2026-11-30-commanders.md

## The default weapon's line under its name: [code]%d[/code] damage, [code]%d[/code] hit,
## [code]%s[/code] the profile's name ("Dmg 7 · Hit 80 · Balance"), as the New Run board words it.
const WEAPON_LINE_FORMAT: String = "Dmg %d · Hit %d · %s"

## The stats the stat line shows, in its order: HP / MGT / SPD / DEF / RES / MOV / CON. Each is
## named by its [enum CombatValue.Stat] key.
const STAT_ORDER: Array[CombatValue.Stat] = [
	CombatValue.Stat.HP,
	CombatValue.Stat.MGT,
	CombatValue.Stat.SPD,
	CombatValue.Stat.DEF,
	CombatValue.Stat.RES,
	CombatValue.Stat.MOV,
	CombatValue.Stat.CON,
]

## The faction's content id.
var faction_id: String = ""

## The faction's name, as players read it; empty when the catalog lacks the faction.
var faction_name: String = ""

## The faction's commanders, in [member FactionDefinition.commander_ids]' order.
var entries: Array[Entry] = []


## The commanders of [param faction] in the catalog ([param catalog], or the game's when null).
## Empty, reported, when the catalog lacks the faction.
static func build(faction: String, catalog: EffectCatalog.Index = null) -> CommanderSelectModel:
	var definitions: EffectCatalog.Index = catalog if catalog != null else EffectCatalog.index()
	var model: CommanderSelectModel = CommanderSelectModel.new()
	model.faction_id = faction
	var definition: FactionDefinition = definitions.faction(faction)
	if definition == null:
		push_error("CommanderSelectModel: no faction - %s" % [faction])
		return model
	model.faction_name = definition.display_name
	for type_id: String in definition.commander_ids:
		var commander: UnitTypeDefinition = definitions.unit_type(type_id)
		if commander == null:
			continue
		model.entries.append(_entry_of(commander, definitions))
	return model


## The place of [param type_id] in [member entries]; -1 when the faction doesn't list it.
func index_of(type_id: String) -> int:
	for i: int in entries.size():
		if entries[i].type_id == type_id:
			return i
	return -1


## The entry at [param index], wrapped into [member entries]' range; null when there are none.
func entry_at(index: int) -> Entry:
	if entries.is_empty():
		return null
	return entries[posmod(index, entries.size())]


## The commanders' type ids, in order.
func type_ids() -> PackedStringArray:
	var ids: PackedStringArray = []
	for entry: Entry in entries:
		ids.append(entry.type_id)
	return ids


## The commanders' names, in order.
func names() -> PackedStringArray:
	var shown: PackedStringArray = []
	for entry: Entry in entries:
		shown.append(entry.display_name)
	return shown


static func _entry_of(
		commander: UnitTypeDefinition, catalog: EffectCatalog.Index
) -> Entry:
	var entry: Entry = Entry.new()
	entry.type_id = commander.id
	entry.display_name = commander.display_name
	for weapon_type: String in commander.weapon_types:
		entry.weapon_names.append(weapon_type.capitalize())
	entry.stance = commander.stance
	var weapon: WeaponDefinition = catalog.weapon(commander.starting_weapon_id)
	if weapon != null:
		entry.weapon = weapon
		entry.weapon_line = WEAPON_LINE_FORMAT % [
			weapon.damage, weapon.hit, WeaponProfile.name_of(weapon.profile),
		]
	for stat: CombatValue.Stat in STAT_ORDER:
		var value: int = commander.base_stats.get(stat, 0)
		entry.stat_names.append(CombatValue.Stat.find_key(stat) as String)
		entry.stat_values.append(value)
	entry.trait_name = commander.trait_label(false)
	entry.trait_marked_text = "\n".join(commander.describe_marked())
	var heirloom: HeirloomDefinition = catalog.heirloom(commander.commander_heirloom_id)
	if heirloom != null:
		entry.heirloom_id = heirloom.id
		entry.heirloom_name = heirloom.display_name
		entry.heirloom_icon = heirloom.icon
		entry.heirloom_marked_text = "\n".join(heirloom.describe_marked())
	for unit_type_id: String in commander.starting_unit_type_ids:
		var unit_type: UnitTypeDefinition = catalog.unit_type(unit_type_id)
		entry.army_type_ids.append(unit_type_id)
		entry.army_names.append(unit_type.display_name if unit_type != null else unit_type_id)
	return entry


## One commander as the select shows it.
class Entry:
	extends RefCounted

	## The commander's unit type content id, the pick a run is started with.
	var type_id: String = ""
	## Its name, as players read it.
	var display_name: String = ""
	## Its weapon types' names ("Sword"), in the definition's order.
	var weapon_names: PackedStringArray = []
	## Its Stance, the base the stat line shows.
	var stance: int = 0
	## Its default weapon, the type's starting weapon; null when the catalog lacks it.
	var weapon: WeaponDefinition = null
	## [member weapon]'s line ([constant CommanderSelectModel.WEAPON_LINE_FORMAT]); empty
	## without one.
	var weapon_line: String = ""
	## The stat line's names, in [constant CommanderSelectModel.STAT_ORDER]'s order.
	var stat_names: PackedStringArray = []
	## The base value of each stat in [member stat_names], 0 for one the definition lacks.
	var stat_values: PackedInt32Array = []
	## Its trait's name; empty when it has none.
	var trait_name: String = ""
	## Its trait's effect text, one line per effect, keywords marked.
	var trait_marked_text: String = ""
	## Its Commander Heirloom's content id; empty when the catalog lacks it.
	var heirloom_id: String = ""
	## Its Commander Heirloom's name.
	var heirloom_name: String = ""
	## Its Commander Heirloom's icon, the category's shared one; null when it has none.
	var heirloom_icon: Texture2D = null
	## Its Commander Heirloom's effect text, keywords marked.
	var heirloom_marked_text: String = ""
	## Its starting army's unit type ids, in order.
	var army_type_ids: PackedStringArray = []
	## Its starting army's type names, in [member army_type_ids]' order.
	var army_names: PackedStringArray = []
