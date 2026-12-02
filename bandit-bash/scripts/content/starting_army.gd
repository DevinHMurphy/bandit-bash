# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     starting_army.gd
# Author:
# Created:  October 30, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name StartingArmy
extends RefCounted
## A commander's starting army as run data: the commander and its starting units as
## [UnitInstance]s (game-vision.md, Run structure).
##
## [method build] reads the [FactionDefinition] and the commander's [UnitTypeDefinition] from the
## [EffectCatalog.Index] it is given and mints every id from the allocator it is given, so the run
## start and tests build the same army. The commander comes first, then its
## [member UnitTypeDefinition.starting_unit_type_ids] in order. Every unit starts on its default
## ([method UnitInstance.default_weapon]) and holds no item: its Weapon, Equipment and Pouch slots
## are empty. Every unit starts at level 1 and full HP, with no prefix and no upgrade.[br]
## Bad data (an unknown id, a commander the faction doesn't list) is reported in [member problems]
## and skipped, never guessed at. Plain data: the run flow copies it into its roster, and nothing
## here is saved by itself.
##
## @tutorial(Commanders plan): docs/plans/2026-11-30-commanders.md

## The units in roster order, the commander first.
var units: Array[UnitInstance] = []

## The item instances [member units] carry, by instance id: none, since every unit starts on its
## default. Kept so the run start copies an army's items whatever it holds.
var items: Dictionary[String, ItemInstance] = {}

## Instance id of the commander. [b]Empty:[/b] the commander isn't in the catalog or the faction.
var commander_id: String = ""

## Content ids of the army's heirlooms at run start: the commander's Commander Heirloom, such as
## [code]iron_heart[/code]. [b]Empty:[/b] none.
var heirloom_ids: PackedStringArray = []

## What was wrong with the data, one line each. The army still builds, without the bad part.
var problems: PackedStringArray = []


## Builds the starting army of the commander [param commander_type_id] of the faction
## [param faction_id] from [param catalog], ids from [param ids]. [b]Empty commander:[/b] the
## faction's default ([method FactionDefinition.default_commander_id]). An unknown faction, or a
## commander it doesn't list, gives an empty army with one problem.
static func build(
		catalog: EffectCatalog.Index,
		faction_id: String,
		commander_type_id: String,
		ids: InstanceIdAllocator
) -> StartingArmy:
	var army: StartingArmy = StartingArmy.new()
	var faction: FactionDefinition = catalog.faction(faction_id)
	if faction == null:
		army.problems.append("faction \"%s\" is not in the catalog" % [faction_id])
		return army
	var picked: String = commander_type_id
	if picked.is_empty():
		picked = faction.default_commander_id()
	if not faction.commander_ids.has(picked):
		army.problems.append("faction \"%s\" has no commander \"%s\"" % [faction_id, picked])
		return army

	var commander: UnitInstance = _add_unit(army, catalog, picked, ids)
	if commander == null:
		return army
	army.commander_id = commander.instance_id
	var commander_type: UnitTypeDefinition = catalog.unit_type(picked)
	if not commander_type.commander_heirloom_id.is_empty():
		army.heirloom_ids.append(commander_type.commander_heirloom_id)
	for type_id: String in commander_type.starting_unit_type_ids:
		_add_unit(army, catalog, type_id, ids)
	return army


# A new unit of the type type_id, on its default (its Weapon slot empty), appended to the army;
# null, reported, when the catalog has no such type.
static func _add_unit(
		army: StartingArmy, catalog: EffectCatalog.Index, type_id: String, ids: InstanceIdAllocator
) -> UnitInstance:
	var unit_type: UnitTypeDefinition = catalog.unit_type(type_id)
	if unit_type == null:
		army.problems.append("unit type \"%s\" is not in the catalog" % [type_id])
		return null
	var unit: UnitInstance = UnitInstance.new(ids.next_unit_id(unit_type.display_name), type_id)
	army.units.append(unit)
	return unit
