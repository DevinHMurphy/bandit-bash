# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     controls_group.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ControlsGroup
extends VBoxContainer
## One group of the all-controls overlay ([AllControls]): its heading over a [ControlsRow] per
## action live in its stages.

const _ROW_SCENE: PackedScene = preload("res://ui/battle/controls/controls_row.tscn")

## The group's heading ("Map", "Forecast"), shown in capitals.
@export var title_text: String = "":
	set(value):
		title_text = value
		if is_node_ready():
			_heading.text = title_text

@onready var _heading: Label = %Heading
@onready var _rows: VBoxContainer = %Rows


func _ready() -> void:
	_heading.text = title_text


## Adds a row: [param label] for [param action], its pad column in [param pad_family].
func add_row(label: String, action: StringName, pad_family: ActionKeyChip.Shown) -> ControlsRow:
	var row: ControlsRow = _ROW_SCENE.instantiate()
	row.label_text = label
	row.action = action
	row.pad_family = pad_family
	_rows.add_child(row)
	return row


## The rows, top to bottom.
func get_rows() -> Array[ControlsRow]:
	var rows: Array[ControlsRow] = []
	for child: Node in _rows.get_children():
		var row: ControlsRow = child as ControlsRow
		if row != null:
			rows.append(row)
	return rows
