# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     combat_options.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name CombatOptions
extends VBoxContainer
## Combat options, opened from the battle's pause menu: the battle's saved settings on tabs
## ([OptionsTabStrip]), General the one built ([CombatGeneralPage]), with Back and Apply.
##
## Edits a copy of [code]SaveService.settings[/code] ([method reload]); nothing changes until
## Apply saves it ([code]SaveService.save_settings[/code]), when the log, the tile card and the
## battle follow the new settings object. Back drops the copy. The [PauseMenu] places it beside
## its buttons and closes it on [signal back_pressed].
##
## @tutorial(Save system, Settings): docs/design/save-system.md

# ============================================================
# INPUT MAP SETUP:
#   "open_menu"   -> no key; Menu [Options]  (_input while shown: a tap, on release, presses
#                                             Apply; the press is taken so the menu beneath
#                                             doesn't close)
#   "ui_cancel"   -> Escape; pad B [Circle]  (Back's shortcut: back_pressed. In co-op the pause
#                                             menu reads it first, in its _input, to the same end)
#   "target_prev" -> Q; pad LB [L1]          (_input while shown: the tab on the left)
#   "target_next" -> E; pad RB [R1]          (_input while shown: the tab on the right)
#   "ui_up" / "ui_down" / "ui_left" /        (not read here: the GUI moves focus between rows,
#   "ui_right" / "ui_accept"                  cards and segments, and presses the focused one)
# The mouse clicks rows, cards, segments, tabs and the buttons.
# ============================================================

## Back was pressed, or ui_cancel reached Back's shortcut: the copy is dropped.
signal back_pressed()

## Apply saved the edited settings.
signal applied()

## The status line while nothing is edited.
@export var idle_text: String = "Changes take effect when you press Apply."

## The status line once a row changed and Apply hasn't saved it.
@export var unapplied_text: String = "Unapplied changes. Press Apply to keep them."

## The status line after Apply saved.
@export var applied_text: String = "Applied."

## The status line, and Apply disabled, while no save file is open to write the settings to.
@export var no_save_text: String = "Open a save file to change settings."

## The status line when the save fails: [code]%s[/code] the error.
@export var failed_format: String = "Couldn't save settings (%s)."

var _edited: SettingsData = SettingsData.new()
var _is_changed: bool = false
var _is_menu_down: bool = false

@onready var _tabs: OptionsTabStrip = %TabStrip
@onready var _general: CombatGeneralPage = %GeneralPage
@onready var _status: Label = %Status
@onready var _back_button: Button = %BackButton
@onready var _apply_button: Button = %ApplyButton


func _ready() -> void:
	_general.changed.connect(_on_general_changed)
	_back_button.pressed.connect(_on_back_button_pressed)
	_apply_button.pressed.connect(apply)
	_tabs.tab_changed.connect(_on_tabs_tab_changed)
	reload()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		_is_menu_down = false
		return
	if event.is_action(&"open_menu") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if event.is_pressed():
			_is_menu_down = true
		elif _is_menu_down:
			_is_menu_down = false
			if not _apply_button.disabled:
				apply()
		return
	for step: int in [-1, 1]:
		if event.is_action_pressed(_tabs.prev_action if step < 0 else _tabs.next_action):
			get_viewport().set_input_as_handled()
			_tabs.step(step)
			return


## Starts editing a copy of the settings in effect, every row showing it; Apply is off with no
## save file open.
func reload() -> void:
	var service: Node = get_node_or_null(^"/root/SaveService")
	var current: SettingsData = null
	if service != null:
		current = service.get(&"settings") as SettingsData
	_edited = current.copy() if current != null else SettingsData.new()
	_general.show_settings(_edited)
	_is_changed = false
	var has_file: bool = false
	if service != null:
		has_file = service.call(&"has_open_save_file") == true
	_apply_button.disabled = not has_file
	_status.text = idle_text if has_file else no_save_text


## Saves the edited settings as the ones in effect; the status line says how it went. Returns
## [constant OK] or the save's error.
func apply() -> Error:
	var service: Node = get_node_or_null(^"/root/SaveService")
	if service == null:
		_status.text = failed_format % [error_string(ERR_UNCONFIGURED)]
		return ERR_UNCONFIGURED
	var err: Error = service.call(&"save_settings", _edited) as Error
	if err != OK:
		_status.text = failed_format % [error_string(err)]
		return err
	_is_changed = false
	_status.text = applied_text
	applied.emit()
	return OK


## Focuses the tab's first row.
func focus_first() -> void:
	_general.focus_first()


## Whether a row changed since the last [method reload] or Apply.
func is_changed() -> bool:
	return _is_changed


## The settings being edited.
func get_edited() -> SettingsData:
	return _edited


## The General tab.
func get_general_page() -> CombatGeneralPage:
	return _general


## The tab strip.
func get_tab_strip() -> OptionsTabStrip:
	return _tabs


## The status line's text.
func get_status_text() -> String:
	return _status.text


## Back, which ui_cancel reaches through its shortcut.
func get_back_button() -> Button:
	return _back_button


## Apply, which a Menu tap presses.
func get_apply_button() -> Button:
	return _apply_button


func _on_general_changed() -> void:
	_is_changed = true
	_status.text = unapplied_text


func _on_back_button_pressed() -> void:
	back_pressed.emit()


# One page is built; a second tab shows its page here (P24 210 leaves Key mapping for later).
func _on_tabs_tab_changed(_index: int) -> void:
	focus_first()
