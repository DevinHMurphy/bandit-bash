# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     lobby_commander_chip.gd
# Author:
# Created:  November 30, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name LobbyCommanderChip
extends HBoxContainer
## A lobby member's commander in its [LobbySeatRow]: the commander's map sprite, then "Commander"
## over its name. Only shows: the lobby's Change commander button opens the picker. Shows what the
## lobby gives it and holds no rules. Reads no input action and takes no focus.

## The unit sprites by unit type, as the board's tokens draw them.[br]
## [b]Unset:[/b] the chip shows the name only.
@export var sprites: UnitSpriteTable = null

## The sprite's box, which the sprite fills keeping its shape.[br]
## [b]Units:[/b] base units. Taken from the Lobby board (60).
@export_range(16, 128, 1) var sprite_side: int = 60:
	set(value):
		sprite_side = value
		if is_node_ready():
			_apply()

# What show_commander() was given, kept so a chip built while its lobby is out of the tree (the
# router keeps screens) draws it once it enters.
var _type_id: String = ""
var _commander_name: String = ""

@onready var _sprite: TextureRect = %Sprite
@onready var _name: Label = %NameLabel


func _ready() -> void:
	_name.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.TEXT))
	_apply()


## Shows the commander [param type_id].
func show_commander(type_id: String) -> void:
	_type_id = type_id
	var definition: UnitTypeDefinition = EffectCatalog.index().unit_type(type_id)
	_commander_name = definition.display_name if definition != null else type_id
	if is_node_ready():
		_apply()


## The commander shown, a unit type id.
func get_type_id() -> String:
	return _type_id


## The commander's name, as shown.
func get_commander_name() -> String:
	return _commander_name


## The sprite shown; null when the table has none for the commander.
func get_sprite() -> Texture2D:
	return sprites.sprite_for(_type_id) if sprites != null else null


func _apply() -> void:
	_sprite.custom_minimum_size = Vector2(sprite_side, sprite_side)
	_sprite.texture = get_sprite()
	_name.text = _commander_name
