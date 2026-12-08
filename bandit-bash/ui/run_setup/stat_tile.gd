# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     stat_tile.gd
# Author:
# Created:  December 4, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name StatTile
extends PanelContainer
## One number in a tile: its name, small and muted, over the value, large ("HP" over "40"), with
## an optional "/ N" after the value in 16-unit muted text ("4 / 4"). The commander select's stat
## line draws them as bordered panels, the value 24 in text (NewRun); the Main Menu's run card as
## [code]bg[/code] wells, the value 28, gold's in the accent (Main): the scene that places a tile
## sets its panel type and [member value_type]. Shows what it is given; takes no input or focus.

## The name over the value ("HP", "Gold").
@export var label_text: String = "":
	set(value):
		label_text = value
		if not is_node_ready():
			return
		_name_label.text = label_text

## The value, as text, so a tile can show a word as well as a number.
@export var value_text: String = "0":
	set(value):
		value_text = value
		if not is_node_ready():
			return
		_value_label.text = value_text

## What follows the value, smaller ("/ 18").[br]
## [b]Empty:[/b] nothing follows it.
@export var suffix_text: String = "":
	set(value):
		suffix_text = value
		if not is_node_ready():
			return
		_apply_suffix()

## Whether the name and value are centred in the tile, as the stat line draws them; off, they
## start at its left edge, as the run card's do.
@export var is_centred: bool = true:
	set(value):
		is_centred = value
		if not is_node_ready():
			return
		_apply_alignment()

## The theme type of the value: [code]StatValueLabel[/code] (24, text) as the commander select
## draws it, [code]BigNumberLabel[/code] (28, text) or [code]BigNumberAccentLabel[/code] (28,
## accent, a gold amount) as the run card's. Any Label type in the project theme.
@export var value_type: StringName = &"StatValueLabel":
	set(value):
		value_type = value
		if not is_node_ready():
			return
		_value_label.theme_type_variation = value_type

@onready var _name_label: Label = %Name
@onready var _row: HBoxContainer = %ValueRow
@onready var _value_label: Label = %Value
@onready var _suffix_label: Label = %Suffix


func _ready() -> void:
	_name_label.text = label_text
	_value_label.text = value_text
	_value_label.theme_type_variation = value_type
	_apply_suffix()
	_apply_alignment()


## Shows [param value] under [param stat_name], [param suffix] after it (empty: none).
func show_stat(stat_name: String, value: String, suffix: String = "") -> void:
	label_text = stat_name
	value_text = value
	suffix_text = suffix


func _apply_suffix() -> void:
	_suffix_label.text = suffix_text
	_suffix_label.visible = not suffix_text.is_empty()


func _apply_alignment() -> void:
	_name_label.horizontal_alignment = (
			HORIZONTAL_ALIGNMENT_CENTER if is_centred else HORIZONTAL_ALIGNMENT_LEFT
	)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER if is_centred else BoxContainer.ALIGNMENT_BEGIN
