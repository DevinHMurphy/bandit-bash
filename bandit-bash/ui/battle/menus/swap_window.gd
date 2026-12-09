# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     swap_window.gd
# Author:
# Created:  November 4, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name SwapWindow
extends PanelContainer
## The opening swap window's panel, before turn 1, as the CCoopSwap board frames it at the top of
## the map: the [SwapIcon], "Opening swap" and under it how to trade two units' deployment tiles,
## then Start (combat UI plan, question 12; always on in M1). Start is the mouse's; keys and pads
## start through End Turn's binding, as the hint bar says.
##
## [BattleController] shows it while the seat may still swap, sets its hint as the player picks
## units, and turns its Start press into a [StartCommand]. Picking the units happens on the board.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## Start was pressed.
signal start_pressed()

# ASSUMPTION: P24 529, the board's frame centred over the map area's top, Start the mouse's only.
@onready var _title: Label = %Title
@onready var _hint: Label = %Hint
@onready var _start_button: Button = %StartButton


func _ready() -> void:
	_start_button.pressed.connect(_on_start_button_pressed)


## Shows [param text] as the hint.
func show_hint(text: String) -> void:
	_hint.text = text
	tooltip_text = text


## The hint shown.
func get_hint() -> String:
	return _hint.text


## The title shown, for tests.
func get_title() -> String:
	return _title.text


## The Start button, for tests that press it.
func get_start_button() -> Button:
	return _start_button


func _on_start_button_pressed() -> void:
	start_pressed.emit()
