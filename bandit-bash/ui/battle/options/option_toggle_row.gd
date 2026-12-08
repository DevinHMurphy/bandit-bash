# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     option_toggle_row.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name OptionToggleRow
extends OptionTile
## One on/off setting of Combat options: its title, "On" or "Off" and an [OptionSwitch] on one
## line, its note wrapped under them. A press (click or ui_accept, [OptionTile]) flips it and
## emits [signal toggled_on]; [method set_on] shows a value without the signal.

## The row was flipped by a press to [param is_on].
signal toggled_on(is_on: bool)

## The setting's name, on the row's first line.
@export var title_text: String = "Setting":
	set(value):
		title_text = value
		if is_node_ready():
			_title.text = title_text

## What the setting does, wrapped under the title.[br]
## [b]Empty:[/b] no note line.
@export_multiline var note_text: String = "":
	set(value):
		note_text = value
		if is_node_ready():
			_apply_note()

## The word beside the switch while on.
@export var on_text: String = "On"

## The word beside the switch while off.
@export var off_text: String = "Off"

var _is_on: bool = false

@onready var _title: Label = %Title
@onready var _state: Label = %State
@onready var _switch: OptionSwitch = %Switch
@onready var _note: Label = %Note


func _ready() -> void:
	super()
	_title.text = title_text
	_apply_note()
	_apply_state()


## Shows [param is_on] without [signal toggled_on].
func set_on(is_on: bool) -> void:
	_is_on = is_on
	if is_node_ready():
		_apply_state()


## Whether it shows on.
func is_on() -> bool:
	return _is_on


## The word shown beside the switch.
func get_state_text() -> String:
	return _state.text


## The note shown under the title; empty while it shows none.
func get_note_text() -> String:
	return _note.text if _note.visible else ""


func _flip() -> void:
	set_on(not _is_on)
	toggled_on.emit(_is_on)


func _apply_state() -> void:
	_state.text = on_text if _is_on else off_text
	_switch.is_on = _is_on


func _apply_note() -> void:
	_note.text = note_text
	_note.visible = not note_text.is_empty()
