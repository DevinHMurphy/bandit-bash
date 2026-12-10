# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     swap_window.gd
# Author:
# Created:  November 4, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name SwapWindow
extends PanelContainer
## The opening swap window's panel, before turn 1, as the CCoopSwap board frames it at the top of
## the map: the [SwapIcon], "Opening swap" and under it how to trade two units' deployment tiles.
## Start is the [TurnBar]'s button, in End Turn's place, and End Turn's binding.[br]
## [method set_tucked] slides it up until its foot meets the map's top while the pointer or tile
## cursor is near it ([BattleHud] decides), so the tiles under it stay reachable.
##
## [BattleController] shows it while the seat may still swap and sets its hint as the player picks
## units. Picking the units happens on the board.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

const MotionScript = preload("res://scripts/autoload/motion.gd")

# Its home's top, in its parent's space, from the scene's layout; the tuck moves it up from here.
var _home_top: float = 0.0
# How far up it sits now. [b]Units:[/b] pixels.
var _rise: float = 0.0
var _is_tucked: bool = false
var _tuck_tween: Tween = null

@onready var _title: Label = %Title
@onready var _hint: Label = %Hint


func _ready() -> void:
	_home_top = position.y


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


## Slides it up while [param is_tucked] until its foot is at [param foot_y] (the map's top, in its
## parent's space), and back home while not: over Motion's Panel token with the Move ease; under
## reduced motion it fades out, moves and fades in; instant moves it at once.
func set_tucked(is_tucked: bool, foot_y: float = 0.0) -> void:
	# ASSUMPTION: (P24 623) the Panel token and the Move ease, as the dock's crossfade.
	if _is_tucked == is_tucked:
		return
	_is_tucked = is_tucked
	if _tuck_tween != null and _tuck_tween.is_valid():
		_tuck_tween.kill()
	_tuck_tween = null
	var to: float = maxf(_home_top + size.y - foot_y, 0.0) if is_tucked else 0.0
	var motion: Node = get_node_or_null(^"/root/Motion") if is_inside_tree() else null
	if motion == null or motion.get(&"instant") == true or not is_visible_in_tree():
		_end_tuck(to)
		return
	_tuck_tween = motion.call(&"tween", self) as Tween
	if motion.get(&"reduced") == true:
		var half: float = motion.call(&"seconds", MotionScript.REDUCED_DURATION)
		_tuck_tween.tween_property(self, ^"modulate:a", 0.0, half)
		_tuck_tween.tween_callback(_set_rise.bind(to))
		_tuck_tween.tween_property(self, ^"modulate:a", 1.0, half)
	else:
		var length: float = motion.call(&"seconds", MotionScript.Duration.PANEL)
		motion.call(&"apply_ease", _tuck_tween.tween_method(
				_set_rise, _rise, to, length
		), MotionScript.Ease.MOVE)
	_tuck_tween.tween_callback(_end_tuck.bind(to))


## Whether it is tucked, or sliding up to be ([method set_tucked]).
func is_tucked() -> bool:
	return _is_tucked


## The tween moving it now; null when none plays. For tests.
func get_tuck_tween() -> Tween:
	return _tuck_tween


## Where it sits when not tucked, in global coordinates: what "near" is measured from, so it
## doesn't slide back as it moves away.
func get_home_rect() -> Rect2:
	var rect: Rect2 = get_global_rect()
	rect.position.y += _rise
	return rect


func _set_rise(rise: float) -> void:
	_rise = rise
	position.y = _home_top - rise


func _end_tuck(rise: float) -> void:
	_set_rise(rise)
	modulate.a = 1.0
	_tuck_tween = null
