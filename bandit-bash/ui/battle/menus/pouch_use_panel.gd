# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pouch_use_panel.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name PouchUsePanel
extends PouchPanel
## The Pouch's consumable (CPouchUse6, CPouchUse6Spent): the item's text and uses, the user's HP on
## the shared [HpBar] with what using it on itself would change, "Using it ends ‹unit›'s turn.",
## and the Use button, "Then pick who takes it", which emits [signal BattlePanel.confirmed] with
## the view so the battle opens the target pick. With no taker, Use is greyed with the game's
## reason under it; a per-battle item with no use left shows its spent chip. It holds no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

@onready var _user: PouchTakerRow = %User
@onready var _ends_turn: Label = %EndsTurn
@onready var _reason: Label = %Reason
@onready var _use: Button = %UseButton


func _ready() -> void:
	super()
	_use.pressed.connect(_on_use_pressed)
	BattlePanel.chain_grid([[_use, _back]])


func focus_first() -> void:
	if _use.disabled:
		_back.grab_focus()
	else:
		_use.grab_focus()


## The Use button.
func get_use_button() -> Button:
	return _use


## The greyed Use's reason; empty while Use is legal.
func get_reason() -> String:
	return _reason.text if _reason.visible else ""


## The user's row.
func get_user_row() -> PouchTakerRow:
	return _user


func _show_view() -> void:
	_user.show_taker(_view.taker_of(_view.unit_id), _view.unit_name)
	_ends_turn.text = _view.ends_turn_text()
	_use.disabled = _view.use_option == null
	_reason.text = _view.use_reason
	_reason.visible = _use.disabled and not _view.use_reason.is_empty()


func _on_use_pressed() -> void:
	if _view != null and _view.use_option != null:
		confirmed.emit(_view)
