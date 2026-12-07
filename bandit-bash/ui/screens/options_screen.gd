# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     options_screen.gd
# Author:
# Created:  October 14, 2026
# Modified: December 5, 2026
# ==============================================================================

extends Control
## Options: the open save file's settings, reached from the Main Menu. The settings themselves are
## an [OptionsPanel] (the pause menu shows the same one); this screen titles it, keeps it within
## the screen's height so Apply stays in view, gives its first slider focus, and goes back to the
## screen that opened it on Back. Its hints show in the [ScreenHost]'s bar; no run bar.

# ============================================================
# INPUT MAP SETUP (none read here; the OptionsPanel's block has them all):
#   "ui_up" / "ui_down"    -> arrows; d-pad, left stick   (move between the rows and buttons)
#   "ui_left" / "ui_right" -> arrows; d-pad, left stick   (step the focused volume slider)
#   "ui_accept"            -> Enter, Space; pad A [Cross] (press Apply or Back, flip the toggle)
#   "open_menu"            -> no key; Menu                (a tap presses Apply)
#   "ui_cancel"            -> Esc; pad B [Circle] (Back's shortcut: presses it)
#   Mouse: drag or click a slider, click the toggle and buttons.
# Hint context: MENU.
# ============================================================

## The hint bar's labels, by [code]CONTEXT/action[/code].
const HINT_LABELS: Dictionary[String, String] = {
	"MENU/ui_up": "Move",
	"MENU/ui_down": "Move",
	"MENU/ui_left": "Volume",
	"MENU/ui_right": "Volume",
	"MENU/ui_accept": "Select",
	"MENU/open_menu": "Apply",
	"MENU/ui_cancel": "Back",
}

@onready var _panel: OptionsPanel = %OptionsPanel
@onready var _hints: ScreenHints = %ScreenHints
@onready var _margin: MarginContainer = %Margin
@onready var _column: VBoxContainer = %Column
@onready var _title: Label = %Title


func _ready() -> void:
	_panel.back_pressed.connect(_on_options_panel_back_pressed)
	_margin.resized.connect(_fit_panel)
	_fit_panel()
	_panel.focus_first.call_deferred()


## The hint source the [ScreenHost] draws.
func get_hint_source() -> HintSource:
	return _hints


## The hint labels the [ScreenHost] draws.
func get_hint_labels() -> Dictionary[String, String]:
	return HINT_LABELS


## The settings panel, for tests.
func get_panel() -> OptionsPanel:
	return _panel


## The volume row of [param channel], for tests; null for a channel with none.
func get_volume_row(channel: SettingsData.Channel) -> VolumeRow:
	return _panel.get_volume_row(channel)


# The panel takes the height under the title, inside the margins, so its Apply row stays on
# screen and its rows scroll above it on a short screen.
func _fit_panel() -> void:
	var inside: float = (
			_margin.size.y
			- _margin.get_theme_constant(&"margin_top")
			- _margin.get_theme_constant(&"margin_bottom")
	)
	var above: float = (
			_title.get_combined_minimum_size().y + _column.get_theme_constant(&"separation")
	)
	_panel.limit_height(inside - above)


func _on_options_panel_back_pressed() -> void:
	SceneRouter.go_back()
