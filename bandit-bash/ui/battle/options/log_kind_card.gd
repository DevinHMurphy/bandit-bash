# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     log_kind_card.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name LogKindCard
extends OptionTile
## One kind of event log entry in Combat options: an [OptionCheck], the kind's name and what it
## holds. A press (click or ui_accept, [OptionTile]) flips whether the log shows the kind and
## emits [signal toggled_on]; [method set_checked] shows a value without the signal.

## The card was flipped by a press: the log shows the kind when [param is_shown].
signal toggled_on(is_shown: bool)

## The kind the card stands for: one of [constant SettingsData.LOG_KINDS].
@export var kind: String = "combat"

## The kind's name, as the log's "Showing …" line names it.
@export var title_text: String = "Combat":
	set(value):
		title_text = value
		if is_node_ready():
			_title.text = title_text

## What the kind's entries are, under the name.[br]
## [b]Empty:[/b] no note line.
@export var note_text: String = "":
	set(value):
		note_text = value
		if is_node_ready():
			_apply_note()

var _is_checked: bool = true

@onready var _check: OptionCheck = %Check
@onready var _title: Label = %Title
@onready var _note: Label = %Note


func _ready() -> void:
	super()
	_title.text = title_text
	_apply_note()
	_check.is_checked = _is_checked


## Shows [param is_checked] without [signal toggled_on].
func set_checked(is_checked: bool) -> void:
	_is_checked = is_checked
	if is_node_ready():
		_check.is_checked = _is_checked


## Whether it shows checked: the log shows the kind.
func is_checked() -> bool:
	return _is_checked


func _flip() -> void:
	set_checked(not _is_checked)
	toggled_on.emit(_is_checked)


func _apply_note() -> void:
	_note.text = note_text
	_note.visible = not note_text.is_empty()
