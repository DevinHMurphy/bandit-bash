# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     sent_unit_row.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name SentUnitRow
extends PanelContainer
## One unit the seat already sent ([CoopViewModel.SentUnit]), under the [SendPanel]'s "Already
## sent", as the CCoopSendSent board draws it: a dashed edge and greyed name and sprite, a
## [SentMark], and "On Player 2's map" (or "On its way to …") in the colour of the seat whose map
## it is. It can't be picked: it takes focus only so keys and pads read it, and ignores accept.
## Reads no input action itself.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# ASSUMPTION: P24 526, the row's words: "On Player 2's map", "On its way to Player 2's map".
## Where the unit stands: [code]%s[/code] the map's name for the seat ("Player 2's map").
@export var on_text: String = "On %s"

## Where the unit is going while still on its way: [code]%s[/code] the map's name.
@export var travelling_text: String = "On its way to %s"

## The sprite of each unit type, drawn greyed in the portrait.[br]
## [b]Unset:[/b] the portrait shows no sprite.
@export var sprites: UnitSpriteTable = null

## How faint the sprite draws, greyed as the board's sent units are.[br]
## [b]0.0:[/b] invisible. [b]1.0:[/b] as a unit that can be sent.
@export_range(0.0, 1.0, 0.05) var sprite_alpha: float = 0.55

## The unit shown; empty before [method show_unit].
var unit_id: String = ""

# The seat whose map the unit is on or going to; -1 for none.
var _where_seat: int = -1

@onready var _mark: SentMark = %Mark
@onready var _sprite: TextureRect = %Sprite
@onready var _name: Label = %UnitName
@onready var _where: Label = %Where
@onready var _hp: Label = %Hp


func _ready() -> void:
	_sprite.modulate.a = sprite_alpha


## Shows [param unit], on or going to the map [param map_title] of [param map_seat] (below 0: no
## seat colour).
func show_unit(unit: CoopViewModel.SentUnit, map_title: String, map_seat: int) -> void:
	unit_id = unit.unit_id
	_where_seat = map_seat
	_name.text = unit.name
	_hp.text = "HP %d / %d" % [unit.hp, unit.max_hp]
	_where.text = (travelling_text if unit.is_travelling else on_text) % [map_title]
	_where.theme_type_variation = StringName("CoopSeatNote%d" % [maxi(map_seat, 0)])
	_mark.seat = map_seat
	_sprite.texture = sprites.sprite_for(unit.unit_type) if sprites != null else null
	tooltip_text = "%s · %s · %s" % [unit.name, _where.text, _hp.text]


## Where the unit is: "On Player 2's map".
func get_where_text() -> String:
	return _where.text


## The seat whose colour the line takes; -1 for none.
func get_where_seat() -> int:
	return _where_seat


## The unit's name as shown.
func get_unit_name() -> String:
	return _name.text
