# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     grade_row.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name GradeRow
extends PanelContainer
## One line of the victory's Grades panel, on the board's inset row: a grade or a gold part on the
## left, what it paid on the right in the accent. A grade not earned reads "Not earned" in muted
## text, so colour is never the only sign. Not focusable: the panel has nothing to choose.
##
## @tutorial(UL5 plan): docs/plans/2026-11-19-ul5-victory-sequence.md

@onready var _label: Label = %Label
@onready var _value: Label = %Value


## Shows [param label] with [param value]: in the accent, or muted when not [param is_earned].
func show_row(label: String, value: String, is_earned: bool = true) -> void:
	_label.text = label
	_value.text = value
	# ASSUMPTION: (P24 654) the board's bold accent value on TagLabel, the theme's nearest type.
	_value.theme_type_variation = &"TagLabel" if is_earned else &"MutedLabel"


## The row as one line, for tests: [code]Under par: +8 gold[/code].
func get_text() -> String:
	return "%s: %s" % [_label.text, _value.text]
