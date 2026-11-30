# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     fast_forward_wait.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name FastForwardWait
extends PanelContainer
## Who a held fast-forward waits for in co-op: "Fast-forward: waiting for Player 2" while this
## player holds on a map teammates have units on and one of them doesn't hold there too
## ([method BattleController.get_forward_waits]). Only the holder's machine shows it; it hides once
## every teammate there holds, the hold ends, or the view moves to a map where nobody is waited on.
## [BattleHud] shows it. Reading only.
##
## @tutorial(Co-op combat plan): docs/plans/2026-11-20-coop-combat.md

# ============================================================
# INPUT MAP SETUP: none read here; nothing here takes focus, and the mouse passes through.
# ============================================================

## The line: [code]%s[/code] the seats waited for by name, as a sentence lists them
## ("Player 2", "Player 2 and Player 3").
@export var wait_format: String = "Fast-forward: waiting for %s"

# The seats the line names; empty while hidden.
var _seats: PackedInt32Array = []

@onready var _text: Label = %Text


func _ready() -> void:
	visible = false


## Shows the wait for [param seats], in the order given; empty hides it. The same seats again
## change nothing, so [BattleHud] may call it every frame.
func show_waits(seats: PackedInt32Array) -> void:
	if seats == _seats:
		return
	_seats = seats.duplicate()
	visible = not seats.is_empty()
	if visible:
		_text.text = wait_format % [EventScreenModel.seat_names(seats)]


## The seats the line names, ascending as given; empty while hidden.
func get_seats() -> PackedInt32Array:
	return _seats.duplicate()


## The line shown; empty while hidden.
func get_text() -> String:
	return _text.text if visible else ""
