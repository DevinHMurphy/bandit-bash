# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     tile_info.gd
# Author:
# Created:  November 5, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name TileInfo
extends PanelContainer
## The tile under the cursor: its terrain, on a tile the objective marks its [TileObjectiveLine]
## (mark, title, rule), the avoid and armor it gives, who or what stands on it (Godot_FE
## FR-UI-3's tile info), and under them, on a door a
## Sapper's lever could move, its warning ([member HudViewModel.TileView.door_warning]). Its DEF
## and RES bonus is armor in each exchange (profiles-and-defense.md, Terrain): one figure when
## both match, else one per damage type. No tile heals, so no heal line.
##
## Draws a [HudViewModel.TileView]; [BattleHud] builds one each time the cursor moves or the board
## settles. Holds no rules. Off the map it hides.
##
## @tutorial(Profiles and defense): docs/design/profiles-and-defense.md

# The bonus line's wording ("+N armor"); the design names the rule, not the words.
## The bonuses line when the tile's DEF and RES bonuses match: [code]%d[/code] avoid, then
## [code]%+d[/code] the armor it adds against every damage type.
@export var bonus_format: String = "Avoid %d · %+d armor"

## The bonuses line when they differ: [code]%d[/code] avoid, then [code]%+d[/code] the armor it
## adds against Physical damage (its DEF bonus) and against Magic (its RES bonus). One line: the
## HUD's left column has no room for a second at 1280×720.
@export var split_bonus_format: String = "Avoid %d · %+d armor, %+d vs Magic"

## The occupant line: [code]%s[/code] the unit's name, then its side ("player", "enemy").
@export var occupant_format: String = "%s (%s)"

## The occupant line on a tile with no unit and no object.
@export var empty_text: String = "Empty"

var _view: HudViewModel.TileView = null

@onready var _terrain: Label = %Terrain
@onready var _objective_line: TileObjectiveLine = %ObjectiveLine
@onready var _bonuses: Label = %Bonuses
@onready var _occupant: Label = %Occupant
@onready var _warning: Label = %Warning


## Shows [param view]; hides on a tile off the map or a null view.
func show_tile(view: HudViewModel.TileView) -> void:
	_view = view
	visible = view != null and view.is_on_map
	if not visible:
		return
	_terrain.text = view.terrain_name
	_objective_line.show_mark(view.objective_mark)
	if view.defense == view.resistance:
		_bonuses.text = bonus_format % [view.avoid, view.defense]
	else:
		_bonuses.text = split_bonus_format % [view.avoid, view.defense, view.resistance]
	var parts: PackedStringArray = []
	if not view.occupant_name.is_empty():
		if view.occupant_side == CombatFact.CombatSide.NONE:
			parts.append(view.occupant_name)
		else:
			var side: String = (CombatFact.CombatSide.find_key(view.occupant_side) as String)
			parts.append(occupant_format % [view.occupant_name, side.to_lower()])
	parts.append_array(view.object_names)
	_occupant.text = " · ".join(parts) if not parts.is_empty() else empty_text
	_warning.text = view.door_warning
	_warning.visible = not view.door_warning.is_empty()


## The door's warning shown, for tests; empty when hidden.
func get_warning_text() -> String:
	return _warning.text if visible and _warning.visible else ""


## The view shown; null before [method show_tile].
func get_view() -> HudViewModel.TileView:
	return _view


## The objective's title and rule shown, for tests; empty on a tile it doesn't mark.
func get_objective_texts() -> PackedStringArray:
	return _objective_line.get_texts() if visible else PackedStringArray()


## The three lines shown, for tests: terrain, bonuses, occupant.
func get_texts() -> PackedStringArray:
	return PackedStringArray([_terrain.text, _bonuses.text, _occupant.text])
