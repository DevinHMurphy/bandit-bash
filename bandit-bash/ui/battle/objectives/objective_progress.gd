# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     objective_progress.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name ObjectiveProgress
extends Control
## A count's segmented bar on the [ObjectivePanel] (HudScreen2): one segment per thing counted,
## filled from the left by those done, such as the marked enemies defeated of "Marked left: 1 of
## 2" or the turns held of "Turns left: 4 of 6". Draws only; the detail scene gives the numbers.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The gap between two segments.[br]
## [b]Units:[/b] pixels at the base size. [b]0.0:[/b] one unbroken bar.
@export_range(0.0, 8.0, 1.0) var gap: float = 2.0

# ASSUMPTION: done segments in gold, the objective's colour on the HUD; the board names no token
# (P24 231).
## The filled segments' colour token ([method UiTokens.combat_color]).
@export var fill_token: StringName = UiTokens.COMBAT_GOLD

var _done: int = 0
var _total: int = 0


func _draw() -> void:
	if _total <= 0:
		return
	var width: float = (size.x - gap * float(_total - 1)) / float(_total)
	for i: int in _total:
		var rect: Rect2 = Rect2(Vector2(float(i) * (width + gap), 0.0), Vector2(width, size.y))
		var token: StringName = fill_token if i < _done else UiTokens.COMBAT_CHIP
		draw_rect(rect, UiTokens.combat_color(token))


## Shows [param done] of [param total] filled; a total of 0 or below hides the bar.
func show_progress(done: int, total: int) -> void:
	_total = maxi(total, 0)
	_done = clampi(done, 0, _total)
	visible = _total > 0
	queue_redraw()


## The segments filled, for tests.
func get_done() -> int:
	return _done


## The segments drawn, for tests.
func get_total() -> int:
	return _total
