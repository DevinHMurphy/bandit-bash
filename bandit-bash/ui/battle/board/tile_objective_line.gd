# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     tile_objective_line.gd
# Author:
# Created:  December 5, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name TileObjectiveLine
extends HBoxContainer
## The objective's line on the [TileInfo] for a tile it marks (CTileOverlays' hover text): the
## tile's icon in its colour ([BadgeGlyph]), its title, such as "Seize tile" or
## "Reinforcements: end of turn 4", and under it the rule, such as "End a unit's turn here to
## win.". Draws one [ObjectiveTileMark]; hidden for none. Holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

@onready var _icon: BadgeGlyph = %Icon
@onready var _title: Label = %Title
@onready var _rule: Label = %Rule


## Shows [param mark]; null hides the line.
func show_mark(mark: ObjectiveTileMark) -> void:
	visible = mark != null
	if mark == null:
		return
	_icon.show_glyph(
			ObjectiveTileMark.GLYPHS[mark.kind], ObjectiveTileMark.COLOR_TOKENS[mark.kind],
	)
	_icon.is_struck = mark.is_struck()
	_title.text = mark.title()
	_rule.text = mark.rule()


## The title and rule shown, for tests; empty while hidden.
func get_texts() -> PackedStringArray:
	if not visible:
		return PackedStringArray()
	return PackedStringArray([_title.text, _rule.text])


## The icon.
func get_icon() -> BadgeGlyph:
	return _icon
