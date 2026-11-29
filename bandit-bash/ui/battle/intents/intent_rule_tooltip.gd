# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     intent_rule_tooltip.gd
# Author:
# Created:  November 5, 2026
# Modified: November 29, 2026
# ==============================================================================

class_name IntentRuleTooltip
extends Node2D
## What the hovered enemy will do this turn, beside its intent icon, such as "Attack Archer" or
## "Loot the chest" ([method IntentViewModel.action_lines]). Its target rule shows in its unit
## detail instead.
##
## A [GameTooltip] authored in the scene: [member heading_text] as its name, the text as its body,
## at most 320 units wide at the HUD's scale whatever the camera's zoom; its origin is the enemy's
## tile centre, and it sits centred above it. It stays inside the board's
## [member BattleView.map_area] (its [BattleView] ancestor's), so the HUD's columns never cover it,
## or the viewport's visible rect without one: where the top would leave it (an enemy in the top
## row) it sits below instead, [member lift] under the centre, and it slides sideways at the left
## and right edges. [IntentDisplay] shows and hides it.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

# ASSUMPTION: the heading's wording; the playtest notes word only the lines under it.
## The tooltip's name line, over what the enemy will do.[br]
## [b]Empty:[/b] only that text shows.
@export var heading_text: String = "This turn"

## How far above the enemy's tile centre the tooltip's bottom edge sits, clear of its token; below
## it instead, the top edge sits as far under the centre.[br]
## [b]Units:[/b] pixels on the board.
@export_range(0.0, 128.0, 1.0) var lift: float = 32.0

## The enemy whose text shows; empty while hidden.
var enemy_id: String = ""

var _text: String = ""

# The canvas transform and bounds the tip was last placed for: the camera moving while it shows
# (a pan, a zoom on a resize) or the map area resizing places it again.
var _placed_for: Transform2D = Transform2D()
var _placed_in: Rect2 = Rect2()

@onready var _tip: GameTooltip = %Tip


func _ready() -> void:
	_tip.resized.connect(_on_tip_resized)
	hide_rule()


func _process(_delta: float) -> void:
	if not is_inside_tree():
		return
	if get_viewport().get_canvas_transform() != _placed_for or _bounds() != _placed_in:
		_place_tip()


## Shows [param text], what [param shown_id] will do, at [param board_position], the enemy's tile
## centre in the board's space.
func show_rule(shown_id: String, text: String, board_position: Vector2) -> void:
	enemy_id = shown_id
	_text = text
	_tip.show_tip(heading_text, text)
	position = board_position
	visible = true
	set_process(true)
	_place_tip()


## Hides the tooltip.
func hide_rule() -> void:
	enemy_id = ""
	visible = false
	set_process(false)


## The text shown; empty while hidden.
func get_text() -> String:
	return _text if visible else ""


## The tooltip, for tests that read its lines and width.
func get_tip() -> GameTooltip:
	return _tip


# The tooltip sits centred above its anchor, however wide or tall the text makes it, or below it
# where the top would leave its bounds ([method _bounds]), then is clamped inside them. It lives
# on the board, so it undoes the camera's zoom to draw at the HUD's size, its 320-unit cap
# included; the bounds are judged in the viewport's canvas space, where the tip is as large as its
# own size.
func _place_tip() -> void:
	if not is_inside_tree():
		_tip.scale = Vector2.ONE
		_tip.position = Vector2(-_tip.size.x * 0.5, -lift - _tip.size.y)
		return
	var canvas: Transform2D = get_viewport().get_canvas_transform()
	_placed_for = canvas
	var zoom: Vector2 = canvas.get_scale()
	zoom = Vector2(maxf(zoom.x, 0.01), maxf(zoom.y, 0.01))
	_tip.scale = Vector2(1.0 / zoom.x, 1.0 / zoom.y)
	var tip_size: Vector2 = _tip.size
	var bounds: Rect2 = _bounds()
	_placed_in = bounds
	var anchor: Vector2 = get_global_transform_with_canvas().origin
	var top_left: Vector2 = Vector2(
			anchor.x - tip_size.x * 0.5, anchor.y - lift * zoom.y - tip_size.y
	)
	if top_left.y < bounds.position.y:
		top_left.y = anchor.y + lift * zoom.y
	# A tip larger than the bounds keeps its top-left corner inside.
	var far_corner: Vector2 = bounds.end - tip_size
	top_left.x = maxf(minf(top_left.x, far_corner.x), bounds.position.x)
	top_left.y = maxf(minf(top_left.y, far_corner.y), bounds.position.y)
	_tip.position = (top_left - anchor) / zoom


# Where the tip may sit, in the viewport's canvas space: the nearest [BattleView] ancestor's map
# area, the HUD's free space, as it is drawn and cut to the visible rect; else, with no board, no
# map area or one with no size yet, the whole visible rect.
func _bounds() -> Rect2:
	var visible_rect: Rect2 = get_viewport().get_visible_rect()
	var node: Node = get_parent()
	while node != null and not (node is BattleView):
		node = node.get_parent()
	if node == null:
		return visible_rect
	var area: Control = (node as BattleView).map_area
	if not is_instance_valid(area) or not area.is_inside_tree():
		return visible_rect
	var drawn: Transform2D = area.get_global_transform_with_canvas()
	var rect: Rect2 = Rect2(drawn.origin, area.size * drawn.get_scale()).intersection(visible_rect)
	return rect if rect.has_area() else visible_rect


# A wrapped tooltip refits a frame later; it is placed again for its new size.
func _on_tip_resized() -> void:
	_place_tip()
