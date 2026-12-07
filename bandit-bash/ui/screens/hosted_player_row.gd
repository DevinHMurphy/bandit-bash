# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hosted_player_row.gd
# Author:
# Created:  December 4, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name HostedPlayerRow
extends HBoxContainer
## One seat of a hosted campaign, on the Main Menu's card and Save Select's: the seat's colour as
## an upright bar beside its name, the commander's sprite and the commander's name. Shows what it
## is given ([method show_player]); takes no input or focus.

## The commander sprite's side.[br]
## [b]Units:[/b] base units, a multiple of 8 so the 32 × 32 sprite scales cleanly enough.
@export_range(16, 64, 8) var sprite_size: int = 40:
	set(value):
		sprite_size = value
		if not is_node_ready():
			return
		_apply_sprite_size()

## The seat colour bar's width and height ([member SeatSwatch.swatch_size]).[br]
## [b]Units:[/b] base units; Save Select's smaller rows draw a 4 × 20 bar.
@export var bar_size: Vector2 = Vector2(6.0, 28.0):
	set(value):
		bar_size = value
		if not is_node_ready():
			return
		_swatch.swatch_size = bar_size

@onready var _swatch: SeatSwatch = %Swatch
@onready var _sprite: TextureRect = %Sprite
@onready var _player_label: Label = %PlayerName
@onready var _commander_label: Label = %CommanderName


func _ready() -> void:
	_apply_sprite_size()
	_swatch.swatch_size = bar_size


## Shows seat [param seat] (0 is the host) as [param player_name], its commander as
## [param commander_name] with [param sprite] (null: none).
func show_player(seat: int, player_name: String, commander_name: String, sprite: Texture2D) -> void:
	_swatch.seat = seat
	_player_label.text = player_name
	_commander_label.text = commander_name
	_sprite.texture = sprite


## The player's name shown.
func get_player_name() -> String:
	return _player_label.text


## The commander's name shown.
func get_commander_name() -> String:
	return _commander_label.text


func _apply_sprite_size() -> void:
	_sprite.custom_minimum_size = Vector2(sprite_size, sprite_size)
