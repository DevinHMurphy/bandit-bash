# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     tile_cursor.gd
# Author:
# Created:  November 4, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name TileCursor
extends Node2D
## The board's tile cursor: an outlined square on one tile, drawn under the unit tokens.
##
## [BattleController] moves it with the mouse and the arrow keys ([method show_at]); while a
## target is being picked it shows as the [TargetReticle] ([member is_reticle]), else in
## [member target_color] while [member is_targeting]. Its [SelectedFrame] marks the selected unit's tile apart from the cursor
## ([method show_selected]). Both children are [code]%Reticle[/code] and [code]%Selected[/code] in
## the scene, sized to [member tile_size]. It holds no rules.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

## The outline's colour while picking a tile. Defaults to the [code]accent[/code] token.
@export var color: Color = UiTokens.color(UiTokens.ACCENT):
	set(value):
		color = value
		queue_redraw()

## The outline's colour while picking a target. Defaults to the [code]danger[/code] token.
@export var target_color: Color = UiTokens.color(UiTokens.DANGER):
	set(value):
		target_color = value
		queue_redraw()

## The outline's width, drawn inside the tile.[br]
## [b]Units:[/b] pixels.
# ASSUMPTION: greybox value; the combat UI plan sets no cursor width (Design Basis, Gaps).
@export_range(1.0, 8.0, 0.5) var line_width: float = 2.0:
	set(value):
		line_width = value
		queue_redraw()

## The size of one tile, given to the reticle and the frame. Set by [BattleView] from the map's
## tile set.[br]
## [b]Units:[/b] pixels.
var tile_size: Vector2 = Vector2(32.0, 32.0):
	set(value):
		tile_size = value
		if is_node_ready():
			_reticle.tile_size = value
			_selected.tile_size = value
		queue_redraw()

## The tile the cursor is on; [constant CombatFact.NO_TILE] before [method show_at].
var tile: Vector2i = CombatFact.NO_TILE

## Whether it shows in [member target_color].
var is_targeting: bool = false:
	set(value):
		if is_targeting == value:
			return
		is_targeting = value
		queue_redraw()

## Whether it shows as the [TargetReticle] in place of its outline, as every target pick and its
## forecast do: the reticle is how the current target reads.
var is_reticle: bool = false:
	set(value):
		if is_reticle == value:
			return
		is_reticle = value
		if is_node_ready():
			_reticle.visible = value
		queue_redraw()

# The selected unit's tile centre in the parent's space, where the frame stays as the cursor
# moves; only meaningful while the frame shows.
var _selected_position: Vector2 = Vector2.ZERO

@onready var _reticle: TargetReticle = %Reticle
@onready var _selected: SelectedFrame = %Selected


func _ready() -> void:
	_reticle.tile_size = tile_size
	_selected.tile_size = tile_size
	_reticle.visible = is_reticle


func _draw() -> void:
	if is_reticle:
		return
	var rect: Rect2 = Rect2(-tile_size * 0.5, tile_size).grow(-line_width * 0.5)
	draw_rect(rect, target_color if is_targeting else color, false, line_width)


## Puts the cursor on [param at_tile], whose centre is [param at_position] in the parent's space.
func show_at(at_tile: Vector2i, at_position: Vector2) -> void:
	tile = at_tile
	position = at_position
	visible = true
	_place_selected()


## Shows the selected unit's frame on the tile whose centre is [param at_position] in the parent's
## space, wherever the cursor goes.
func show_selected(at_position: Vector2) -> void:
	_selected_position = at_position
	_selected.visible = true
	_place_selected()


## Hides the selected unit's frame.
func hide_selected() -> void:
	_selected.visible = false


## Whether the selected unit's frame shows.
func is_selected_shown() -> bool:
	return _selected.visible


## The reticle, for tests and for the board's targeting.
func get_reticle() -> TargetReticle:
	return _reticle


## The selected unit's frame, for tests.
func get_selected_frame() -> SelectedFrame:
	return _selected


# The frame is a child, so it is placed relative to the cursor to stay on its own tile.
func _place_selected() -> void:
	if is_node_ready():
		_selected.position = _selected_position - position
