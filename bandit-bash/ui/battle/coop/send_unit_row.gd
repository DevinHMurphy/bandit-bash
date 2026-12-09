# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     send_unit_row.gd
# Author:
# Created:  November 23, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name SendUnitRow
extends Button
## One unit the [SendPanel] offers ([CoopViewModel.SendableUnit]), as the CCoopSend board draws
## it: a [PickCheck], the unit's sprite, its name in its owner's seat colour, the map it would
## leave when it stands on another won map than the seat's own, and its HP. A toggle: pressed, it
## is picked for the send, the box ticked. Only asks: the panel keeps the picks. Reads no input
## action itself; the GUI presses it on accept and moves focus between rows.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The row was picked ([param is_picked] true) or dropped.
signal picked(unit_id: String, is_picked: bool)

# ASSUMPTION: P24 525, the row's words: "HP 40 / 40", "From Player 2's map", "Picked".
## Added to the row's tooltip while the unit is picked; the box shows it on the row.
@export var picked_text: String = " · Picked"

## The sprite of each unit type, drawn in the portrait.[br]
## [b]Unset:[/b] the portrait shows no sprite.
@export var sprites: UnitSpriteTable = null

## The unit shown; empty before [method show_unit].
var unit_id: String = ""

## The won map the unit would go from.
var source_session_id: int = -1

# The seat the unit belongs to; -1 for none.
var _seat: int = -1
# The tooltip without the picked mark.
var _base_text: String = ""

@onready var _check: PickCheck = %Check
@onready var _sprite: TextureRect = %Sprite
@onready var _name: Label = %UnitName
@onready var _from: Label = %From
@onready var _hp: Label = %Hp


func _ready() -> void:
	toggle_mode = true
	toggled.connect(_on_toggled)


## Shows [param unit]; [param source_title] names the map it would leave, empty for the seat's
## own (not shown); [param owner_seat] is the seat it belongs to, whose colour its name takes
## (below 0: seat 0's). Picked state is dropped.
func show_unit(
		unit: CoopViewModel.SendableUnit, source_title: String = "", owner_seat: int = -1
) -> void:
	unit_id = unit.unit_id
	source_session_id = unit.source_session_id
	_seat = owner_seat
	_name.text = unit.name
	_name.theme_type_variation = StringName("CoopSeatName%d" % [maxi(owner_seat, 0)])
	_hp.text = "HP %d / %d" % [unit.hp, unit.max_hp]
	_from.text = "From %s" % [source_title]
	_from.visible = not source_title.is_empty()
	_sprite.texture = sprites.sprite_for(unit.unit_type) if sprites != null else null
	_base_text = "%s · %s" % [unit.name, _hp.text]
	if _from.visible:
		_base_text += " · %s" % [_from.text]
	set_picked(false)


## Sets whether the row is picked, sending no [signal picked].
func set_picked(is_picked: bool) -> void:
	set_pressed_no_signal(is_picked)
	_show_picked(is_picked)


## The seat whose colour the name takes; -1 for none.
func get_seat() -> int:
	return _seat


## The unit's name as shown.
func get_unit_name() -> String:
	return _name.text


## The row's words: name, the map it leaves when shown, HP, and "Picked" while picked.
func get_row_text() -> String:
	return tooltip_text


## Whether the check box shows the tick.
func is_checked() -> bool:
	return _check.is_checked


func _show_picked(is_picked: bool) -> void:
	_check.is_checked = is_picked
	tooltip_text = _base_text + (picked_text if is_picked else "")


func _on_toggled(is_on: bool) -> void:
	_show_picked(is_on)
	picked.emit(unit_id, is_on)
