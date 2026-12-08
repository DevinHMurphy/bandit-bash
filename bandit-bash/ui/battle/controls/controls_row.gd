# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     controls_row.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ControlsRow
extends HBoxContainer
## One line of the all-controls overlay ([AllControls]): what an action does, then its keyboard
## binding and its pad binding, each an [ActionKeyChip] read from the [InputMap]. A column with no
## binding stays empty.

## What the action does in the group's stages ("Move", "End turn").
@export var label_text: String = "":
	set(value):
		label_text = value
		if is_node_ready():
			_label.text = label_text

## The action whose bindings the row shows.
@export var action: StringName = &"":
	set(value):
		action = value
		if is_node_ready():
			_apply_action()

## The pad family the pad column names its binding for.
@export var pad_family: ActionKeyChip.Shown = ActionKeyChip.Shown.XBOX:
	set(value):
		pad_family = value
		if is_node_ready():
			_pad_chip.shown_family = pad_family

@onready var _label: Label = %Label
@onready var _key_chip: ActionKeyChip = %KeyChip
@onready var _pad_chip: ActionKeyChip = %PadChip


func _ready() -> void:
	_label.text = label_text
	_pad_chip.shown_family = pad_family
	_apply_action()


## The keyboard column's text; empty with no key bound.
func get_key_text() -> String:
	return _key_chip.get_key_text()


## The pad column's text; empty with no pad binding.
func get_pad_text() -> String:
	return _pad_chip.get_key_text()


func _apply_action() -> void:
	_key_chip.action = action
	_pad_chip.action = action
