# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pouch_panel.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name PouchPanel
extends BattlePanel
## What the three Pouch panels share ([PouchUsePanel], [PouchPassivePanel], [PouchSwapPanel]):
## opened by [BattleController] through [PanelHost] from the radial menu's Item with a
## [PouchViewModel], they show its item ([PouchItemHeader]) and text, and a Back button that emits
## [signal BattlePanel.cancelled]. Each scene names [code]%Header[/code], [code]%Text[/code] and
## [code]%BackButton[/code]; a panel with an action emits [signal BattlePanel.confirmed] with the
## view. It holds no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

var _view: PouchViewModel = null

@onready var _header: PouchItemHeader = %Header
@onready var _text: EffectText = %Text
@onready var _back: Button = %BackButton


func _ready() -> void:
	_back.pressed.connect(_on_back_pressed)


## [param payload]: a [PouchViewModel].
func open_with(payload: Variant) -> void:
	_view = payload as PouchViewModel
	if _view == null:
		push_error("PouchPanel: the payload is not a PouchViewModel")
		return
	_header.show_item(_view)
	_text.marked_text = _view.text
	_text.visible = not _view.text.is_empty()
	_show_view()


func focus_first() -> void:
	_back.grab_focus()


## The view shown.
func get_view() -> PouchViewModel:
	return _view


## The item's header.
func get_header() -> PouchItemHeader:
	return _header


## The Back button.
func get_back_button() -> Button:
	return _back


# Shows the rest of the view; each panel's own.
func _show_view() -> void:
	pass


func _on_back_pressed() -> void:
	cancelled.emit()
