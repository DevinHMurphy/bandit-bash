# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pouch_swap_panel.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name PouchSwapPanel
extends PouchPanel
## The Pouch's stowed weapon (CPouchSwap6, CPouchSwap6Refused): the shared [WeaponCompare] in its
## compact form, from the weapon held to the stowed one, the game's Attack Speed now and once
## swapped, "Swapping ends ‹unit›'s turn.", and Swap, which emits [signal BattlePanel.confirmed]
## with the view. Refused, Swap is greyed with the game's reason under it. A unit with Sidearm
## gets a note that its free swap is in the attack forecast. It holds no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

@onready var _compare: WeaponCompare = %Compare
@onready var _attack_speed: Label = %AttackSpeed
@onready var _ends_turn: Label = %EndsTurn
@onready var _reason: Label = %Reason
@onready var _sidearm: Label = %Sidearm
@onready var _swap: Button = %SwapButton


func _ready() -> void:
	super()
	_swap.pressed.connect(_on_swap_pressed)
	BattlePanel.chain_grid([[_swap, _back]])


func focus_first() -> void:
	if _swap.disabled:
		_back.grab_focus()
	else:
		_swap.grab_focus()


## The Swap button.
func get_swap_button() -> Button:
	return _swap


## The compare table.
func get_compare() -> WeaponCompare:
	return _compare


## The greyed Swap's reason; empty while Swap is legal.
func get_reason() -> String:
	return _reason.text if _reason.visible else ""


## The Attack Speed line; empty while hidden.
func get_attack_speed() -> String:
	return _attack_speed.text if _attack_speed.visible else ""


func _show_view() -> void:
	_compare.show_rows(_view.held_name, _view.stowed_name, _view.compare_rows)
	_attack_speed.text = _view.attack_speed_text()
	_attack_speed.visible = not _attack_speed.text.is_empty()
	_ends_turn.text = _view.ends_turn_text()
	_swap.disabled = _view.swap_option == null
	_reason.text = _view.swap_reason
	_reason.visible = _swap.disabled and not _view.swap_reason.is_empty()
	_sidearm.text = _view.sidearm_note
	_sidearm.visible = not _view.sidearm_note.is_empty()


func _on_swap_pressed() -> void:
	if _view != null and _view.swap_option != null:
		confirmed.emit(_view)
