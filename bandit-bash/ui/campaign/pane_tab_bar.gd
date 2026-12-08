# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pane_tab_bar.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name PaneTabBar
extends HBoxContainer
## A side pane's tabs, such as the Armory's Item and Team in a co-op run: a row of buttons named
## by [member tab_names], the current one pressed and underlined in the [code]accent[/code] token,
## as the [ArmyTabBar] draws its own. The buttons take clicks but never focus, so keys and pads
## keep focus where it is and change tabs through the screen's LB / RB (Q / E). Pressing one
## reports [signal tab_chosen]; the screen switches. Reads no input action itself.

## The player clicked the tab at [param index] in [member tab_names].
signal tab_chosen(index: int)

## The tabs' names, left to right. [b]Empty:[/b] no tabs.
@export var tab_names: PackedStringArray = ["Item", "Team"]:
	set(value):
		tab_names = value
		if not is_node_ready():
			return
		_build()

## The underline's thickness under the current tab.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no underline; the pressed fill alone marks it.
@export_range(0.0, 6.0, 1.0) var underline_width: float = 2.0:
	set(value):
		underline_width = value
		if not is_node_ready():
			return
		_show_current()

## Each tab button's least size.[br]
## [b]Units:[/b] base units. [b](0, 0):[/b] as large as its name.
@export var tab_size: Vector2 = Vector2(72.0, 36.0)

var _buttons: Array[Button] = []
var _current: int = 0


func _ready() -> void:
	_build()


## Presses the tab at [param index] and underlines it, releasing the others.
func set_current(index: int) -> void:
	_current = index
	_show_current()


## The tab pressed.
func get_current() -> int:
	return _current


## The tab buttons, left to right, for tests.
func get_tab_buttons() -> Array[Button]:
	return _buttons.duplicate()


func _build() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_buttons.clear()
	for i: int in tab_names.size():
		var button: Button = Button.new()
		button.text = tab_names[i]
		button.custom_minimum_size = tab_size
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_tab_pressed.bind(i))
		var line: ColorRect = ColorRect.new()
		line.color = UiTokens.color(UiTokens.ACCENT)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		button.add_child(line)
		add_child(button)
		_buttons.append(button)
	_show_current()


func _show_current() -> void:
	for i: int in _buttons.size():
		var button: Button = _buttons[i]
		button.set_pressed_no_signal(i == _current)
		var line: ColorRect = button.get_child(0) as ColorRect
		line.visible = i == _current and underline_width > 0.0
		line.offset_top = -underline_width


func _on_tab_pressed(index: int) -> void:
	set_current(index)
	tab_chosen.emit(index)
