# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     defeat_mark.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name DefeatMark
extends Control
## A forecast's defeat on a map token (MapUnits7): the tile glows red and a skull sits over the
## sprite, pulsing as the [HpBar]'s loss does (1.0 to [member flash_low] each
## [member flash_period]), held at [member reduced_level] under reduced motion. Its rect is the
## tile; [UnitInfo] shows it while the open forecast ends the unit at 0 HP.
##
## @tutorial(Bars): docs/design/ui-redesign/revision-5.md

# The glow inside the tile's edge: each ring's inset, in units, and its alpha at full pulse.
const _GLOW_RINGS: Array[Vector2] = [Vector2(1.0, 1.0), Vector2(2.5, 0.55), Vector2(4.0, 0.25)]

## One pulse, as [member HpBar.flash_period].[br]
## [b]Units:[/b] seconds.
@export_range(0.1, 4.0, 0.05) var flash_period: float = 1.0

## The opacity mid-pulse, as [member HpBar.flash_low].
@export_range(0.0, 1.0, 0.05) var flash_low: float = 0.25

## The opacity held under reduced motion, as [member HpBar.reduced_level].
@export_range(0.0, 1.0, 0.05) var reduced_level: float = 0.55

## The glow rings' width.[br]
## [b]Units:[/b] pixels at the token's scale. [b]0.0:[/b] no glow, the skull alone.
@export_range(0.0, 4.0, 0.5) var glow_width: float = 1.5

var _level: float = 1.0:
	set(value):
		_level = value
		_skull.modulate.a = value
		queue_redraw()

var _tween: Tween = null

@onready var _skull: TextureRect = %Skull


func _ready() -> void:
	visible = false
	# The skull is drawn white; the defeat's red tints it exactly.
	_skull.self_modulate = UiTokens.combat_color(UiTokens.BAR_DEFEAT)
	var motion: Node = _motion()
	if motion != null:
		motion.connect(&"reduced_changed", _on_motion_reduced_changed)


func _draw() -> void:
	if glow_width <= 0.0:
		return
	var color: Color = UiTokens.combat_color(UiTokens.BAR_DEFEAT)
	for ring: Vector2 in _GLOW_RINGS:
		var rect: Rect2 = Rect2(Vector2.ZERO, size).grow(-ring.x)
		draw_rect(rect, Color(color, ring.y * _level), false, glow_width)


## Shows the mark while [param is_shown], restarting its pulse so it keeps step with the bars a
## forecast flashes at the same moment.
func show_defeat(is_shown: bool) -> void:
	if is_instance_valid(_tween):
		_tween.kill()
	_tween = null
	visible = is_shown
	if not is_shown:
		_level = 1.0
		return
	if _is_reduced():
		_level = reduced_level
		return
	_level = 1.0
	_tween = create_tween().set_loops()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, ^"_level", flash_low, flash_period * 0.5)
	_tween.tween_property(self, ^"_level", 1.0, flash_period * 0.5)


## How opaque the mark is now: 1.0 full, [member flash_low] mid-pulse.
func get_level() -> float:
	return _level


# Whether reduced motion is on: off with no Motion autoload, as in a suite run before autoloads.
func _is_reduced() -> bool:
	var motion: Node = _motion()
	if motion == null:
		return false
	var is_on: bool = motion.get(&"reduced")
	return is_on


# The Motion autoload, reached as a node, as BattleController does: a script naming it can't
# compile in a suite run before autoloads (tests/case_files.gd). Null outside the tree.
func _motion() -> Node:
	return get_node_or_null(^"/root/Motion") if is_inside_tree() else null


func _on_motion_reduced_changed(_now_reduced: bool) -> void:
	if visible:
		show_defeat(true)
