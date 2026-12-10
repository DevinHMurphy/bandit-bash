# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     option_choice.gd
# Author:
# Created:  December 8, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name OptionChoice
extends PanelContainer
## A one-of-several setting of Combat options, and its tab strip: a row of segments, the chosen
## one lit. The segments are focusable buttons, so left and right move between them by key, d-pad
## or stick, and a press (click, ui_accept) chooses one and emits [signal chosen].
## [method choose] shows a value without the signal.

## A segment was pressed: [param index] is the choice now.
signal chosen(index: int)

const _SEGMENT_SCENE: PackedScene = preload("res://ui/battle/options/option_segment.tscn")

## Each segment's text, left to right; a choice's index is its place here.[br]
## [b]Empty:[/b] no segments.
@export var choices: PackedStringArray = []:
	set(value):
		choices = value
		if is_node_ready():
			_build()

## Whether keys and pads can focus the segments. The tab strip turns it off: its tabs change by
## their own keys, so up and down skip it.
@export var is_focusable: bool = true:
	set(value):
		is_focusable = value
		if is_node_ready():
			_apply_focus()

var _chosen: int = 0
var _group: ButtonGroup = ButtonGroup.new()
var _segments: Array[Button] = []

@onready var _row: HBoxContainer = %Segments


func _ready() -> void:
	_build()


## Shows [param index] as chosen without [signal chosen]; clamped to the choices. Every other
## segment is released here: the button group releases them only for a press.
func choose(index: int) -> void:
	_chosen = clampi(index, 0, maxi(choices.size() - 1, 0))
	for other: int in _segments.size():
		_segments[other].set_pressed_no_signal(other == _chosen)


## The choice shown.
func get_chosen() -> int:
	return _chosen


## The segment at [param index]; null outside the choices.
func get_segment(index: int) -> Button:
	if index < 0 or index >= _segments.size():
		return null
	return _segments[index]


## Focuses the chosen segment.
func focus_chosen() -> void:
	var segment: Button = get_segment(_chosen)
	if segment != null:
		segment.grab_focus()


func _build() -> void:
	for segment: Button in _segments:
		segment.queue_free()
	_segments.clear()
	for i: int in choices.size():
		var segment: Button = _SEGMENT_SCENE.instantiate()
		segment.text = choices[i]
		segment.button_group = _group
		_row.add_child(segment)
		segment.pressed.connect(_on_segment_pressed.bind(i))
		_segments.append(segment)
	_apply_focus()
	choose(_chosen)


func _apply_focus() -> void:
	for segment: Button in _segments:
		segment.focus_mode = Control.FOCUS_ALL if is_focusable else Control.FOCUS_NONE


func _on_segment_pressed(index: int) -> void:
	_chosen = index
	chosen.emit(index)
