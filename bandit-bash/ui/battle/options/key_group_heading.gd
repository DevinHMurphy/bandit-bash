# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_group_heading.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name KeyGroupHeading
extends HBoxContainer
## A group's heading on Key mapping ("ACTION MENU", "FORECAST", "MAP"): its title in capitals at
## the left, a short note at the right.

## The group's name; shown in capitals.
@export var title_text: String = "":
	set(value):
		title_text = value
		if is_node_ready():
			_apply()

## The note at the right.[br]
## [b]Empty:[/b] no note.
@export var note_text: String = "":
	set(value):
		note_text = value
		if is_node_ready():
			_apply()

@onready var _title: Label = %Title
@onready var _note: Label = %Note


func _ready() -> void:
	_apply()


## The title as shown, in capitals.
func get_title() -> String:
	return _title.text


func _apply() -> void:
	_title.text = title_text.to_upper()
	_note.text = note_text
	_note.visible = not note_text.is_empty()
