# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_weapon_row.gd
# Author:
# Created:  December 9, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name CommanderWeaponRow
extends PanelContainer
## A commander's default weapon on the commander select, as the New Run board draws it: the
## weapon's icon in a 44-unit well ([code]IconWellPanel[/code]), its name over its line, and the
## "Default" chip at the right, the row set back ([code]SunkenRowPanel[/code], the
## [code]panel_sunken[/code] token) and drawn at [member row_alpha], so the weapon reads as given,
## not chosen. Shows what it is given and holds no rules; never takes focus or the mouse. Reads no
## input action.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## How opaque the whole row is drawn: its well, words and chip.[br]
## [b]0.0:[/b] invisible. [b]1.0:[/b] fully opaque. The NewRun board draws 0.75.
@export_range(0.0, 1.0, 0.01) var row_alpha: float = 0.75:
	set(value):
		row_alpha = value
		if not is_node_ready():
			return
		_apply_alpha()

# The weapon shown; null before show_weapon().
var _weapon: WeaponDefinition = null

@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %WeaponName
@onready var _line: Label = %WeaponLine
# ASSUMPTION: (P24 604) the board's chip (ChipLabel), not the gear rows' DefaultTag.
# ASSUMPTION: (P24 607) its word in text, 6.87:1 at 75%; the board's muted reads 4.28:1.
@onready var _tag: Label = %Tag


func _ready() -> void:
	_apply_alpha()


## Shows [param weapon] over [param line] (its damage, hit and profile, as the picker's model
## writes it); null shows no icon and no name.
func show_weapon(weapon: WeaponDefinition, line: String) -> void:
	_weapon = weapon
	_icon.texture = null if weapon == null else weapon.icon
	_name.text = "" if weapon == null else weapon.display_name
	_line.text = line


## The weapon shown; null before [method show_weapon].
func get_weapon() -> WeaponDefinition:
	return _weapon


## The weapon's name as shown.
func get_weapon_name() -> String:
	return _name.text


## The line under the name.
func get_line() -> String:
	return _line.text


## The icon drawn in the well; null with no weapon or no icon.
func get_icon() -> Texture2D:
	return _icon.texture


## The chip at the right.
func get_tag() -> Label:
	return _tag


func _apply_alpha() -> void:
	modulate.a = row_alpha
