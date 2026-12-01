# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_card.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name CommanderCard
extends Button
## One commander on the [CommanderCarousel]'s pedestal row: its map sprite over its name.
##
## [b]States:[/b] at rest the theme's Button look; [b]selected[/b] it is the pressed look and its
## sprite larger ([member selected_sprite_scale]); [b]focused[/b] (selected while the carousel has
## focus) it adds the theme's Button focus outline, since the card itself never takes focus: keys
## and pads stay on the carousel. A click reports through [signal BaseButton.pressed], which the
## carousel turns into a selection. Holds no rules. Reads no input action.

# The edge of the map sprites, 32 × 32, so a card with no sprite keeps its size.
const _SPRITE_SIDE: float = 32.0

## The unit sprites by unit type, as the board's tokens draw them.[br]
## [b]Unset:[/b] the card shows its name only.
@export var sprites: UnitSpriteTable = null

## How many times its 32 × 32 sprite is drawn larger at rest, with nearest filtering.[br]
## [b]Units:[/b] a whole multiple, so pixels stay square.
@export_range(1, 8) var sprite_scale: int = 2:
	set(value):
		sprite_scale = value
		if is_node_ready():
			_apply_look()

## How many times its sprite is drawn larger while selected, so the selection reads larger.[br]
## [b]Units:[/b] a whole multiple. [b]Equal to [member sprite_scale]:[/b] no size change.
@export_range(1, 8) var selected_sprite_scale: int = 3:
	set(value):
		selected_sprite_scale = value
		if is_node_ready():
			_apply_look()

## The space between the card's edge and its sprite and name.[br]
## [b]Units:[/b] base units.
@export_range(0.0, 32.0, 1.0) var padding: float = 8.0:
	set(value):
		padding = value
		if is_node_ready():
			_apply_look()

var _type_id: String = ""
var _is_selected: bool = false
var _has_focus_look: bool = false

@onready var _column: VBoxContainer = %Column
@onready var _sprite: TextureRect = %Sprite
@onready var _name: Label = %NameLabel


func _ready() -> void:
	_apply_look()


func _draw() -> void:
	if _has_focus_look:
		draw_style_box(get_theme_stylebox(&"focus"), Rect2(Vector2.ZERO, size))


## Shows the commander [param type_id], named [param display_name].
func show_commander(type_id: String, display_name: String) -> void:
	_type_id = type_id
	_name.text = display_name
	_sprite.texture = sprites.sprite_for(type_id) if sprites != null else null
	_apply_look()


## Gives it the selected look, or the rest look.
func set_selected(is_selected: bool) -> void:
	_is_selected = is_selected
	set_pressed_no_signal(is_selected)
	_apply_look()


## Shows or hides the focus outline: on for the selected card while the carousel has focus.
func set_focus_look(is_on: bool) -> void:
	_has_focus_look = is_on
	queue_redraw()


func get_type_id() -> String:
	return _type_id


func is_selected() -> bool:
	return _is_selected


func has_focus_look() -> bool:
	return _has_focus_look


## The sprite drawn on it; null when the table has none for it.
func get_sprite() -> Texture2D:
	return _sprite.texture


## The edge its sprite is drawn at now. [b]Units:[/b] base units.
func get_sprite_side() -> float:
	return _sprite.custom_minimum_size.x


# Sizes the sprite for the state and the card around its sprite and name, which a Button doesn't
# lay out itself.
func _apply_look() -> void:
	var scale_now: int = selected_sprite_scale if _is_selected else sprite_scale
	var side: float = _SPRITE_SIDE * float(scale_now)
	_sprite.custom_minimum_size = Vector2(side, side)
	_column.offset_left = padding
	_column.offset_top = padding
	_column.offset_right = -padding
	_column.offset_bottom = -padding
	custom_minimum_size = _column.get_combined_minimum_size() + Vector2(padding, padding) * 2.0
