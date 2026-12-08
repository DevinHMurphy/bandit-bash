# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     option_tile.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name OptionTile
extends PanelContainer
## A focusable tile of Combat options that a press flips: [OptionToggleRow] and [LogKindCard]
## build on it. A panel, not a [Button], so it sizes to its wrapped text.
##
## A left click, or ui_accept (Enter, Space, pad A [Cross]) while it has focus, calls
## [method press]. It shows [code]OptionTile[/code] at rest and [code]OptionTileLit[/code] while
## hovered or showing focus; the battle's [FocusRing] draws the outline.

# ============================================================
# INPUT MAP SETUP:
#   "ui_accept" -> Enter, Space; pad A [Cross]   (in _gui_input while focused: presses the tile)
#   Left click                                  (presses the tile; no focus state shows after)
# ============================================================

## The tile was pressed by a click or ui_accept.
signal pressed()

const _REST_TYPE: StringName = &"OptionTile"
const _LIT_TYPE: StringName = &"OptionTileLit"

var _is_hovered: bool = false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	focus_entered.connect(_restyle)
	focus_exited.connect(_restyle)
	_restyle()


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null:
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			accept_event()
			press()
		return
	if event.is_action_pressed(&"ui_accept"):
		accept_event()
		press()


## Flips the tile as a press does: the subclass changes its state, then [signal pressed].
func press() -> void:
	_flip()
	pressed.emit()


## Whether it shows the lit look (hovered, or focus showing).
func is_lit() -> bool:
	return theme_type_variation == _LIT_TYPE


# The subclass's state change on a press.
func _flip() -> void:
	pass


func _restyle() -> void:
	var is_focus_shown: bool = has_focus(true)
	theme_type_variation = _LIT_TYPE if _is_hovered or is_focus_shown else _REST_TYPE


func _on_mouse_entered() -> void:
	_is_hovered = true
	_restyle()


func _on_mouse_exited() -> void:
	_is_hovered = false
	_restyle()
