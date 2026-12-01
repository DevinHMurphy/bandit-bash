# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     faction_definition.gd
# Author:
# Created:  October 29, 2026
# Modified: November 30, 2026
# ==============================================================================

@tool
class_name FactionDefinition
extends EffectCarrierDefinition
## A player faction: the commanders a run may start with, max army size and starting gold
## (game-vision.md, Run structure). Each commander brings its own starting army
## ([member UnitTypeDefinition.starting_unit_type_ids]).
##
## Lives in [code]res://data/factions/[/code]. The run start reads it to build the army. Every id
## it names must exist in the catalog; the content test checks them.
##
## @tutorial(Content catalog plan): docs/plans/2026-10-29-content-catalog.md
## @tutorial(Commanders plan): docs/plans/2026-11-30-commanders.md

## Content ids of the commanders' unit types, in the commander select's order, such as
## [code]drengr[/code]; each must be a commander. The first is the default pick, which every run
## takes when no pick is given ([method default_commander_id]).
@export var commander_ids: PackedStringArray = []

## The army's size limit at run start, commander included. Heirlooms and events raise it, never
## past the hard ceiling of 8.[br]
## [b]Units:[/b] units. The Mercenary's is 4, and it starts full.
@export_range(1, 8) var max_army_size: int = 4

## Gold the army starts a run with (game-vision.md, the faction table: Mercenary 100).[br]
## [b]Units:[/b] gold. [b]0:[/b] the run starts with none.
@export_range(0, 1000, 1, "or_greater") var starting_gold: int = 0


## The commander a run takes with no pick: the first of [member commander_ids]. Empty when the
## faction lists none.
func default_commander_id() -> String:
	return "" if commander_ids.is_empty() else commander_ids[0]
