# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     army_tab_bar.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name ArmyTabBar
extends HBoxContainer
## The [ArmyView]'s tabs: Gear, Team and Swaps as a row of buttons, the current one pressed and
## underlined in the [code]accent[/code] token. Only the tabs the view offers show. The buttons
## take clicks but never focus, so keys and pads keep focus on the page and change tabs through
## the view's LB / RB (Q / E). Pressing one reports [signal tab_chosen]; the view switches. Reads
## no input action itself.

## The player clicked the tab [param tab] (an [enum ArmyView.Tab]).
signal tab_chosen(tab: int)

## Each tab's name, as the boards write it.
const TAB_NAMES: Dictionary[int, String] = {
	ArmyView.Tab.GEAR: "Gear",
	ArmyView.Tab.TEAM: "Team",
	ArmyView.Tab.SWAPS: "Swaps",
}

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

# The tab pressed; -1 before set_current().
var _current: int = -1

@onready var _buttons: Dictionary[int, Button] = {
	ArmyView.Tab.GEAR: %GearTab,
	ArmyView.Tab.TEAM: %TeamTab,
	ArmyView.Tab.SWAPS: %SwapsTab,
}


func _ready() -> void:
	for tab: int in _buttons:
		var button: Button = _buttons[tab]
		button.text = TAB_NAMES[tab]
		button.custom_minimum_size = tab_size
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_tab_pressed.bind(tab))
		var line: ColorRect = _underline_of(button)
		line.color = UiTokens.color(UiTokens.ACCENT)
	_show_current()


## Shows only [param tabs] (each an [enum ArmyView.Tab]), in the bar's order.
func show_tabs(tabs: PackedInt32Array) -> void:
	for tab: int in _buttons:
		_buttons[tab].visible = tabs.has(tab)


## Presses [param tab] and underlines it, releasing the others.
func set_current(tab: int) -> void:
	_current = tab
	_show_current()


## The button of [param tab], for the view and tests.
func get_tab_button(tab: int) -> Button:
	return _buttons[tab]


# The current tab pressed and underlined, the others released.
func _show_current() -> void:
	for tab: int in _buttons:
		var button: Button = _buttons[tab]
		button.set_pressed_no_signal(tab == _current)
		var line: ColorRect = _underline_of(button)
		line.visible = tab == _current and underline_width > 0.0
		line.offset_top = -underline_width


# The underline drawn under button: its only child.
func _underline_of(button: Button) -> ColorRect:
	return button.get_child(0) as ColorRect


# A click toggles the button: the current tab stays pressed, and the view switches.
func _on_tab_pressed(tab: int) -> void:
	_show_current()
	tab_chosen.emit(tab)
