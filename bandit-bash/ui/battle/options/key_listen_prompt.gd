# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_listen_prompt.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name KeyListenPrompt
extends HBoxContainer
## A Key mapping row's listening state, in place of its keys: "Press a key…" (or "Press a
## button…" on the Controller tab) in gold, then the cancel key's chip, read from the [InputMap]
## for the family shown, and "cancels". Shows only; [KeyMappingPage] reads the press.

## The prompt on the Keyboard tab.
@export var key_text: String = "Press a key…"

## The prompt on the Controller tab.
@export var button_text: String = "Press a button…"

## The words after the cancel key's chip.
@export var cancel_text: String = "cancels"

@onready var _prompt: Label = %Prompt
@onready var _chip: ActionKeyChip = %CancelChip
@onready var _cancels: Label = %Cancels


func _ready() -> void:
	_cancels.text = cancel_text
	show_for(KeyBindings.Family.KEYBOARD, ActionKeyChip.Shown.KEYBOARD_MOUSE)


## Words the prompt for [param family], the cancel chip naming its binding for [param shown].
func show_for(family: KeyBindings.Family, shown: ActionKeyChip.Shown) -> void:
	_prompt.text = key_text if family == KeyBindings.Family.KEYBOARD else button_text
	_chip.shown_family = shown


## The prompt, the cancel key and "cancels", as shown.
func get_text() -> String:
	return "%s %s %s" % [_prompt.text, _chip.get_key_text(), _cancels.text]
