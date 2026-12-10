# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     tile_cursor.gd
# Author:
# Created:  November 4, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name TileCursor
extends Node2D
## The board's tile cursor on one tile, drawn under the unit tokens: Godot_FE's grid sprites,
## animated as Godot_FE plays them ([code]combat_map_selector.tscn[/code]), white art tinted here.
##
## [BattleController] moves it with the mouse and the arrow keys ([method show_at]). Picking a
## tile it plays [constant PICK_ANIMATION] in [member color]; while a target is picked it plays
## the crosshair, [constant TARGET_ANIMATION] ([member is_reticle]), in [member target_color], as
## it is also while [member is_targeting]. Under reduced motion or instant it holds the first
## frame. Its [SelectedFrame] marks the selected unit's tile apart from the cursor
## ([method show_selected]). Both children are [code]%Sprite[/code] and [code]%Selected[/code] in
## the scene, sized to [member tile_size]. It holds no rules.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

## The animation shown while picking a tile: Godot_FE's selector, two frames.
const PICK_ANIMATION: StringName = &"default"

## The animation shown while a target is picked: Godot_FE's crosshair, four frames.
const TARGET_ANIMATION: StringName = &"combat_targetting"

## The sprite's tint while picking a tile. Defaults to the [code]accent[/code] token.
@export var color: Color = UiTokens.color(UiTokens.ACCENT):
	set(value):
		color = value
		_apply_look()

## The sprite's tint while picking a target. Defaults to the [code]danger[/code] token.
@export var target_color: Color = UiTokens.color(UiTokens.DANGER):
	set(value):
		target_color = value
		_apply_look()

## The size of one tile, which the sprite is scaled to fill, given to the frame too. Set by
## [BattleView] from the map's tile set.[br]
## [b]Units:[/b] pixels.
var tile_size: Vector2 = Vector2(32.0, 32.0):
	set(value):
		tile_size = value
		if is_node_ready():
			_selected.tile_size = value
		_apply_look()

## The tile the cursor is on; [constant CombatFact.NO_TILE] before [method show_at].
var tile: Vector2i = CombatFact.NO_TILE

## Whether it shows in [member target_color].
var is_targeting: bool = false:
	set(value):
		if is_targeting == value:
			return
		is_targeting = value
		_apply_look()

## Whether it plays the crosshair ([constant TARGET_ANIMATION]) in place of the selector, as every
## target pick and its forecast do: the crosshair is how the current target reads.
var is_reticle: bool = false:
	set(value):
		if is_reticle == value:
			return
		is_reticle = value
		_apply_look()

# The selected unit's tile centre in the parent's space, where the frame stays as the cursor
# moves; only meaningful while the frame shows.
var _selected_position: Vector2 = Vector2.ZERO

@onready var _sprite: AnimatedSprite2D = %Sprite
@onready var _selected: SelectedFrame = %Selected


func _ready() -> void:
	_selected.tile_size = tile_size
	var motion: Node = _motion()
	if motion != null:
		motion.connect(&"reduced_changed", _on_motion_reduced_changed)
	_apply_look()


## Puts the cursor on [param at_tile], whose centre is [param at_position] in the parent's space.
func show_at(at_tile: Vector2i, at_position: Vector2) -> void:
	tile = at_tile
	position = at_position
	visible = true
	_place_selected()
	_apply_look()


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


## The animated sprite, for tests.
func get_sprite() -> AnimatedSprite2D:
	return _sprite


## The selected unit's frame, for tests.
func get_selected_frame() -> SelectedFrame:
	return _selected


# The sprite's animation, tint and scale for the state now; held on its first frame under
# reduced motion or instant, else playing.
func _apply_look() -> void:
	if not is_node_ready():
		return
	var animation: StringName = TARGET_ANIMATION if is_reticle else PICK_ANIMATION
	# ASSUMPTION: (P24 624) the crosshair in the danger token, as the targeting cursor was.
	_sprite.modulate = target_color if is_reticle or is_targeting else color
	var art: Texture2D = _sprite.sprite_frames.get_frame_texture(animation, 0)
	if art != null and art.get_width() > 0 and art.get_height() > 0:
		_sprite.scale = tile_size / Vector2(art.get_size())
	var motion: Node = _motion()
	# ASSUMPTION: (P24 625) reduced motion and instant hold the first frame; Godot_FE always plays.
	var is_held: bool = motion != null and (
			motion.get(&"reduced") == true or motion.get(&"instant") == true
	)
	if is_held:
		_sprite.animation = animation
		_sprite.stop()
		_sprite.frame = 0
	elif _sprite.animation != animation or not _sprite.is_playing():
		_sprite.play(animation)


func _motion() -> Node:
	return get_node_or_null(^"/root/Motion") if is_inside_tree() else null


# The frame is a child, so it is placed relative to the cursor to stay on its own tile.
func _place_selected() -> void:
	if is_node_ready():
		_selected.position = _selected_position - position


func _on_motion_reduced_changed(_is_reduced: bool) -> void:
	_apply_look()
