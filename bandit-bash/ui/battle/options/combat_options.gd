# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     combat_options.gd
# Author:
# Created:  December 8, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name CombatOptions
extends VBoxContainer
## Combat options, opened from the battle's pause menu: the battle's saved settings on tabs
## ([OptionsTabStrip]), General ([CombatGeneralPage]) and Key mapping ([KeyMappingPage]), with
## Back and Apply, and Reset to defaults on Key mapping.
##
## Edits a copy of [code]SaveService.settings[/code] ([method reload]); nothing changes until
## Apply saves it ([code]SaveService.save_settings[/code]), when the log, the tile card, the
## battle and the input map follow the new settings object. Back drops the copy. The [PauseMenu]
## places it beside its buttons, closes it on [signal back_pressed] and shows the hints
## [method get_hint_context] names.
##
## @tutorial(Save system, Settings): docs/design/save-system.md

# ============================================================
# INPUT MAP SETUP:
#   "open_menu"   -> no key; Menu [Options]  (_input while shown: a tap, on release, presses
#                                             Apply; the press is taken so the menu beneath
#                                             doesn't close. Taken and ignored while the Reset
#                                             question is open)
#   "ui_cancel"   -> Escape; pad B [Circle]  (Back's shortcut: back_pressed. In co-op the pause
#                                             menu reads it first, in its _input, to the same end)
#   "target_prev" -> Q; pad LB [L1]          (_input while shown: the tab on the left; not while
#                                             the Reset question is open)
#   "target_next" -> E; pad RB [R1]          (_input while shown: the tab on the right; likewise)
#   "ui_up" / "ui_down" / "ui_left" /        (not read here: the GUI moves focus between rows,
#   "ui_right" / "ui_accept"                  cards and segments, and presses the focused one)
# The mouse clicks rows, cards, segments, tabs and the buttons. While a Key mapping row listens,
# the page takes every key, button and axis event in its own _input, before this one.
# ============================================================

## Back was pressed, or ui_cancel reached Back's shortcut: the copy is dropped.
signal back_pressed()

## Apply saved the edited settings.
signal applied()

## The Key mapping tab's index on the strip; every other index is General.
const TAB_KEYS: int = 1

# The hint contexts, named as PauseMenu's HINT_COMBAT_OPTIONS* and HINT_CONFIRM keys are: a
# rename on either side leaves the bar on the menu's own hints.
const HINT_GENERAL: StringName = &"COMBAT_OPTIONS"
const HINT_KEYS: StringName = &"COMBAT_OPTIONS_KEYS"
const HINT_KEYS_LISTEN: StringName = &"COMBAT_OPTIONS_LISTEN"
const HINT_CONFIRM: StringName = &"COOP_CONFIRM"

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

# ASSUMPTION: (P24 554) a Key mapping message, while unapplied, ends with this reminder.
## Added to a Key mapping message while a change is unapplied.
@export var apply_reminder_text: String = "Press Apply to keep it."

var _edited: SettingsData = SettingsData.new()
var _is_changed: bool = false
var _is_menu_down: bool = false

@onready var _tabs: OptionsTabStrip = %TabStrip
@onready var _general: CombatGeneralPage = %GeneralPage
@onready var _scroll: ScrollContainer = %Scroll
@onready var _key_scroll: ScrollContainer = %KeyScroll
@onready var _keys: KeyMappingPage = %KeyPage
@onready var _reset_button: Button = %ResetButton
@onready var _status: Label = %Status
@onready var _back_button: Button = %BackButton
@onready var _apply_button: Button = %ApplyButton


func _ready() -> void:
	_general.changed.connect(_on_general_changed)
	_keys.changed.connect(_on_keys_changed)
	_keys.told.connect(_on_keys_told)
	_keys.below = _reset_button
	_reset_button.pressed.connect(_keys.ask_reset)
	_back_button.pressed.connect(_on_back_button_pressed)
	_apply_button.pressed.connect(apply)
	_tabs.tab_changed.connect(_on_tabs_tab_changed)
	reload()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		_is_menu_down = false
		return
	if _keys.is_listening():
		return
	if event.is_action(&"open_menu") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if _keys.is_asking():
			_is_menu_down = false
		elif event.is_pressed():
			_is_menu_down = true
		elif _is_menu_down:
			_is_menu_down = false
			if not _apply_button.disabled:
				apply()
		return
	if _keys.is_asking():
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
	_keys.show_settings(_edited)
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


## Focuses the tab's first row, or the Reset question's Cancel while it is open. On Key mapping
## the scroll returns to the top: following focus into a scroll shown this frame, not yet laid
## out, would scroll the Keyboard / Controller switch above the first row out of view.
func focus_first() -> void:
	if _keys.is_asking():
		_keys.get_reset_dialog().get_cancel_button().grab_focus()
	elif _tabs.get_tab() == TAB_KEYS:
		_keys.focus_first()
		_key_scroll.scroll_vertical = 0
	else:
		_general.focus_first()


## The [ControlHintBar] context for what has focus, as [PauseMenu] names them.
func get_hint_context() -> StringName:
	if _keys.is_asking():
		return HINT_CONFIRM
	if _keys.is_listening():
		return HINT_KEYS_LISTEN
	if _tabs.get_tab() == TAB_KEYS:
		return HINT_KEYS
	return HINT_GENERAL


## Whether a row changed since the last [method reload] or Apply.
func is_changed() -> bool:
	return _is_changed


## The settings being edited.
func get_edited() -> SettingsData:
	return _edited


## The General tab.
func get_general_page() -> CombatGeneralPage:
	return _general


## The Key mapping tab.
func get_key_page() -> KeyMappingPage:
	return _keys


## Reset to defaults, shown on the Key mapping tab.
func get_reset_button() -> Button:
	return _reset_button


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


func _on_keys_changed() -> void:
	_is_changed = true
	_status.text = unapplied_text


func _on_keys_told(text: String) -> void:
	_status.text = "%s %s" % [text, apply_reminder_text] if _is_changed else text


func _on_back_button_pressed() -> void:
	back_pressed.emit()


# Each tab shows its own scroll, so each keeps its place; Reset belongs to Key mapping alone.
func _on_tabs_tab_changed(index: int) -> void:
	_keys.cancel_listening()
	_scroll.visible = index != TAB_KEYS
	_key_scroll.visible = index == TAB_KEYS
	# ASSUMPTION: (P24 555) Reset sits at the footer's left, shown on Key mapping alone.
	_reset_button.visible = index == TAB_KEYS
	focus_first()
