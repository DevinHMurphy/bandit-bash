# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     upgrade_preview_line.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name UpgradePreviewLine
extends Label
## One unit's upgrade preview under its button in Train's [UnitChoicePanel], such as
## "Archer+: Volley+, +2 MGT, +1 SPD, +1 Stance" ([UpgradePreviewModel]). Muted while another
## choice holds focus, and in the text colour while its own button does, so the focused unit's line
## stands out with a pad or keyboard. It never takes focus or a click, so the column's focus order
## stays the buttons'. Holds no rules.

## The theme type while its button doesn't hold focus: a [Label] variation in game_theme.tres.
## Keep its font size [member focused_type]'s, so the column doesn't shift as focus moves.[br]
## [b]Empty:[/b] the plain Label style.
@export var muted_type: StringName = &"MutedLabel"

## The theme type while its button holds focus: a [Label] variation in game_theme.tres, the same
## font size as [member muted_type].[br]
## [b]Empty:[/b] the plain Label style.
@export var focused_type: StringName = &"SmallLabel"

## The unit it previews: its instance id; empty before [method show_line].
var unit_id: String = ""

var _button: Button = null


func _ready() -> void:
	theme_type_variation = muted_type


## Shows [param line] for the unit [param for_unit], following [param button]'s focus; a null
## button leaves it muted. Call it once: the panel builds a new line per showing.
func show_line(line: String, for_unit: String, button: Button) -> void:
	text = line
	unit_id = for_unit
	_button = button
	if button != null:
		button.focus_entered.connect(_on_button_focus_changed)
		button.focus_exited.connect(_on_button_focus_changed)
	_on_button_focus_changed()


## Whether it shows in [member focused_type], its button holding focus.
func is_highlighted() -> bool:
	return theme_type_variation == focused_type


func _on_button_focus_changed() -> void:
	var has_focus: bool = is_instance_valid(_button) and _button.has_focus()
	theme_type_variation = focused_type if has_focus else muted_type
