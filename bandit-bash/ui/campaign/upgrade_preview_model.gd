# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     upgrade_preview_model.gd
# Author:
# Created:  November 30, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name UpgradePreviewModel
extends RefCounted
## What Train's upgrade gives a unit, as one line: the preview of its row in the Camp's
## [UnitPicker] ([member UnitPickEntry.preview]). The upgraded name, the "+" trait, each stat gain,
## the Stance gain, then a big upgrade's new weapon types (with Sidearm) and movement type, such
## as "Archer+: Volley+, +2 MGT, +1 SPD, +1 Stance"
## (unit-roster.md, Upgrades). Every part is read from the type's upgrade fields
## ([member UnitTypeDefinition.upgrade_stat_gains],
## [member UnitTypeDefinition.upgrade_stance_gain] and the rest), so a retuned type's line follows.
## It holds no rule and changes nothing; [UnitInstance] applies the upgrade itself.
##
## @tutorial(Unit roster): docs/design/unit-roster.md

## The line: [code]%s[/code] the type's name, then its parts joined by [constant PART_SEPARATOR].
const LINE_FORMAT: String = "%s+: %s"

## Between the line's parts.
const PART_SEPARATOR: String = ", "

## One gain: [code]%+d[/code] the amount, signed, then the stat's short name.
const GAIN_FORMAT: String = "%+d %s"

## A new weapon type: [code]%s[/code] its name, capitalized.
const WEAPON_TYPE_FORMAT: String = "+%s"

## The Stance gain's name, as the unit detail's Stance row calls it.
const STANCE_NAME: String = "Stance"

## What a new weapon type also grants ([method UnitTypeDefinition.grants_sidearm]).
const SIDEARM_NAME: String = "Sidearm"

## Each stat's short name, in the order the line lists gains (the unit detail's order).
const STAT_NAMES: Dictionary[CombatValue.Stat, String] = {
	CombatValue.Stat.HP: "HP",
	CombatValue.Stat.MGT: "MGT",
	CombatValue.Stat.SPD: "SPD",
	CombatValue.Stat.DEF: "DEF",
	CombatValue.Stat.RES: "RES",
	CombatValue.Stat.CON: "CON",
	CombatValue.Stat.MOV: "MOV",
}


## The line for [param unit_type]'s upgrade; empty for none or a commander, never upgraded.
static func line_of(unit_type: UnitTypeDefinition) -> String:
	if unit_type == null or unit_type.is_commander:
		return ""
	var parts: PackedStringArray = []
	var trait_label: String = unit_type.trait_label(true)
	if not trait_label.is_empty():
		parts.append(trait_label)
	for stat: CombatValue.Stat in STAT_NAMES:
		var gain: int = unit_type.upgrade_stat_gains.get(stat, 0)
		if gain != 0:
			parts.append(GAIN_FORMAT % [gain, STAT_NAMES[stat]])
	if unit_type.upgrade_stance_gain != 0:
		parts.append(GAIN_FORMAT % [unit_type.upgrade_stance_gain, STANCE_NAME])
	# A big upgrade's new weapon types (with Sidearm), movement type and tags are listed
	# after the gains, so Sellsword+, Mage+ and Lancer+ don't read as stat-only upgrades.
	for weapon_type: String in unit_type.upgrade_weapon_types:
		parts.append(WEAPON_TYPE_FORMAT % [weapon_type.capitalize()])
	if unit_type.grants_sidearm():
		parts.append(SIDEARM_NAME)
	if unit_type.upgrade_changes_movement():
		var movement: Variant = CombatGrid.MovementType.find_key(unit_type.upgrade_movement_type)
		if movement is String:
			parts.append((movement as String).capitalize())
	for tag: String in unit_type.upgrade_tags:
		if not parts.has(tag.capitalize()):
			parts.append(tag.capitalize())
	if parts.is_empty():
		return unit_type.display_name + "+"
	return LINE_FORMAT % [unit_type.display_name, PART_SEPARATOR.join(parts)]


## The line of each unit in [param seat_run]'s army that [param eligible] names and isn't upgraded
## yet, by instance id; a unit whose type the catalog lacks has none.
static func lines_for(
		seat_run: SeatRun, catalog: EffectCatalog.Index, eligible: PackedStringArray
) -> Dictionary[String, String]:
	var lines: Dictionary[String, String] = {}
	if seat_run == null:
		return lines
	for unit: UnitInstance in seat_run.army:
		if unit.is_upgraded or not eligible.has(unit.instance_id):
			continue
		var line: String = line_of(unit.definition(catalog))
		if not line.is_empty():
			lines[unit.instance_id] = line
	return lines
