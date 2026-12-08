# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pause_menu_item.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name PauseMenuItem
extends Button
## One button of the [PauseMenu]: its label at the left and, in the battle's look, a muted note
## at the right saying where it leads ("What the map marks mean"), never over the label: while
## the note shows, the button is at least as wide as both. Out of battle the note hides and the
## button is the plain menu button it was.

# The least space between the label's end and the note's start. Units: base units.
const _NOTE_GAP: float = 16.0

## Where the button leads, at its right edge while [member is_note_shown].[br]
## [b]Empty:[/b] no note.
@export var note_text: String = "":
	set(value):
		note_text = value
		if is_node_ready():
			_apply_note()

## Whether the note shows: on in the battle's look ([PauseMenu] sets it).
@export var is_note_shown: bool = false:
	set(value):
		is_note_shown = value
		if is_node_ready():
			_apply_note()

@onready var _note: Label = %Note


func _ready() -> void:
	_apply_note()


# A new theme or type (the battle's look) changes the fonts the least width is measured in.
func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_apply_note()


## The note shown; empty while it hides.
func get_note_text() -> String:
	return _note.text if _note.visible else ""


# Shows or hides the note, sized to its text, and keeps the button wide enough for the label, the
# gap and the note.
func _apply_note() -> void:
	_note.text = note_text
	_note.visible = is_note_shown and not note_text.is_empty()
	if not _note.visible:
		custom_minimum_size.x = 0.0
		return
	var note_width: float = ceilf(_note.get_theme_font(&"font").get_string_size(
			note_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _note.get_theme_font_size(&"font_size")
	).x)
	_note.offset_left = _note.offset_right - note_width
	var label_width: float = ceilf(get_theme_font(&"font").get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"font_size")
	).x)
	var left: float = get_theme_stylebox(&"normal").get_margin(SIDE_LEFT)
	custom_minimum_size.x = left + label_width + _NOTE_GAP + note_width - _note.offset_right
