# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     reinforcement_status.gd
# Author:
# Created:  November 7, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name ReinforcementStatus
extends ObjectiveDetail
## The map's reinforcement points on the HUD, under any objective, in one line: the soonest turn
## one sends on while any is open, else that none will. The open points are drawn on the board, so
## the line leaves their count out, keeping the HUD's left column inside 1280×720 on a Key map.
## Shown only on a map that has points.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

## The count line, shown only while points are open and none has a turn to send on:
## [code]%d[/code] the points open, then every point on the map.
@export var open_format: String = "Reinforcement points open: %d of %d"

## The line while points are open: [code]%d[/code] the turn whose enemy phase the soonest wave
## arrives after. At most 208 units wide at body size, or it wraps to a second line.
@export var next_format: String = "Reinforcements: end of turn %d"

## The line once every point is closed.
@export var closed_text: String = "No more reinforcements"

@onready var _open: Label = %Open
@onready var _next: Label = %Next


func is_shown_for(view: HudViewModel.ObjectiveView) -> bool:
	return not view.points.is_empty()


func show_objective(view: HudViewModel.ObjectiveView) -> void:
	var open: int = view.open_point_tiles().size()
	_open.text = closed_text if open == 0 else open_format % [open, view.points.size()]
	var turn: int = view.next_arrival_turn()
	_next.text = next_format % [turn] if turn >= 0 else ""
	_next.visible = turn >= 0
	# ASSUMPTION: one line, its count left to the board's marks, with no tooltip (the HUD's panels
	# take no focus, so a tooltip would reach the mouse only); the decision row asks.
	_open.visible = turn < 0
