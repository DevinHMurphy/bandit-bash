# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     swap_unit_chip.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name SwapUnitChip
extends PanelContainer
## One unit of a swap on a [SwapRow]'s card: its sprite and its owner and type ("Your Fighter",
## "Player 3's Fighter"), with where it goes once agreed ("→ their map", "→ yours"), on an inset
## edged at the left in its owner's seat colour ([SeatEdge]). Reading only; never takes focus or
## the mouse. Reads no input.

## The unit sprites by unit type.[br]
## [b]Unset:[/b] no sprite; the words fill the chip.
@export var sprites: UnitSpriteTable = null

## The sprite's width and height.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no sprite.
@export_range(0.0, 48.0, 4.0) var sprite_size: float = 32.0:
	set(value):
		sprite_size = value
		if not is_node_ready():
			return
		_sprite.custom_minimum_size = Vector2(sprite_size, sprite_size)

## The seat edge's width at the chip's left.[br]
## [b]Units:[/b] base units. [b]0:[/b] no edge.
@export_range(0, 8, 1) var edge_width: int = 3

## Space between the edge and the sprite, and after the words.[br]
## [b]Units:[/b] base units.
@export_range(0.0, 16.0, 1.0) var side_padding: float = 8.0

@onready var _sprite: TextureRect = %Sprite
@onready var _words: Label = %Words


func _ready() -> void:
	_sprite.custom_minimum_size = Vector2(sprite_size, sprite_size)


## Shows unit type [param unit_type_id]'s sprite (empty: none) and [param words], edged in seat
## [param owner]'s colour.
func show_unit(unit_type_id: String, words: String, owner: int) -> void:
	var texture: Texture2D = null
	if sprites != null and not unit_type_id.is_empty():
		texture = sprites.sprite_for(unit_type_id)
	_sprite.texture = texture
	_sprite.visible = sprite_size > 0.0 and texture != null
	_words.text = words
	var box: StyleBoxFlat = SeatEdge.box(
			get_theme_stylebox(&"panel", &"InsetPanel"), UiTokens.color(UiTokens.BG),
			UiTokens.seat_color(owner), edge_width
	)
	box.content_margin_left = side_padding
	box.content_margin_right = side_padding
	add_theme_stylebox_override(&"panel", box)


## The words shown, for tests.
func get_words() -> String:
	return _words.text
