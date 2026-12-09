# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     all_controls.gd
# Author:
# Created:  December 8, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name AllControls
extends CanvasLayer
## The all-controls overlay: every action live in the battle's stages, grouped, each with its
## keyboard and pad binding read from the [InputMap] at open, so a rebinding shows. Opened by
## all_controls (F1) or the pause menu's Controls ([PauseMenu]).
##
## Each group gathers the actions of its [BattleController] hint contexts
## ([constant BattleController.LIVE_ACTIONS]), labelled as the hint bar labels them
## ([method ControlHintBar.label_for]); an action with two meanings there lists both. The pad
## column names the pad in use, else an Xbox pad's. Solo pauses the tree while F1 has it open; in
## co-op nothing pauses and the screen beneath reads no press meanwhile, as the pause menu does.

# ============================================================
# INPUT MAP SETUP:
#   "all_controls" -> F1; no pad button      (_input: opens the overlay, unless a Key mapping row
#                                             listens for a new key; while open closes it)
#   "ui_cancel"    -> Escape; pad B [Circle] (_input while open: closes it)
#   "open_menu"    -> no key; Menu [Options] (_input while open: a tap closes it)
#   "ui_up" / "ui_down"                      (_input while open: scroll the list)
# While open, every other press and mouse move is taken in _unhandled_input, so the battle beneath
# acts on none; releases pass, so a key held before opening lets go. The mouse wheel and the
# scroll bar scroll the list; Close closes it.
# ============================================================

## The overlay closed.
signal closed()

## The action that opens and closes the overlay.
const ACTION: StringName = &"all_controls"

# How far one up or down press scrolls the list, in base units.
const _SCROLL_STEP: int = 40

const _GROUP_SCENE: PackedScene = preload("res://ui/battle/controls/controls_group.tscn")

## The groups, in order: each title and the [BattleController] hint contexts whose live actions
## it lists.[br]
## [b]Empty:[/b] the overlay lists nothing but [member anywhere_actions].
@export var groups: Dictionary[String, PackedStringArray] = {
	"Map": ["IDLE", "MOVE"],
	"Opening swap": ["SWAP", "SWAP_PICKED"],
	"Unit actions": ["ACTION", "RUNE", "TARGET", "PAIR_TARGET", "CONFIRM"],
	"Forecast": ["FORECAST"],
	"Panels": ["RUNE_SLOTS", "EVENT_LOG", "HEIRLOOM_BAR", "DETAIL", "DISCARD_CONFIRM"],
	"Playback": ["PLAYBACK", "WALK"],
	"Menus": ["PAUSED", "BOARD_KEY", "END_CONFIRM"],
}

## The first group's actions, live in every stage, and their labels.
@export var anywhere_actions: Dictionary[StringName, String] = {&"all_controls": "All controls"}

## The first group's title.
@export var anywhere_title: String = "Anywhere"

## Actions never listed: debug bindings a player has no use for.
@export var hidden_actions: Array[StringName] = [&"toggle_save_debug"]

## The hint bar whose labels name what each action does.[br]
## [b]Unset:[/b] each row shows its action's name.
@export var hints: ControlHintBar = null

var _paused_tree: bool = false
var _focus_before: Control = null
var _groups: Array[ControlsGroup] = []

@onready var _root: Control = %Root
@onready var _dim: ColorRect = %Dim
@onready var _scroll: ScrollContainer = %Scroll
@onready var _list: VBoxContainer = %Groups
@onready var _close_button: Button = %CloseButton
@onready var _device: InputDeviceAdapter = %InputDeviceAdapter


func _ready() -> void:
	_root.visible = false
	_dim.color = UiTokens.with_alpha(UiTokens.BG, UiTokens.DIM_PAUSE_ALPHA)
	_close_button.pressed.connect(close)


func _exit_tree() -> void:
	if _paused_tree and is_inside_tree():
		get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not _root.visible:
		if event.is_action_pressed(ACTION) and not _is_key_listening():
			get_viewport().set_input_as_handled()
			open()
		return
	if event.is_action_pressed(ACTION) or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action(&"open_menu") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if event.is_released():
			close()
	elif event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_down", true):
		get_viewport().set_input_as_handled()
		var step: int = -_SCROLL_STEP if event.is_action(&"ui_up") else _SCROLL_STEP
		_scroll.scroll_vertical += step


func _unhandled_input(event: InputEvent) -> void:
	if _root.visible and (event.is_pressed() or event is InputEventMouseMotion):
		get_viewport().set_input_as_handled()


## Builds the list from the input map as it is now and shows it, focus on Close. In solo (no
## co-op session) it pauses the tree until [method close], unless already paused.
func open() -> void:
	if _root.visible:
		return
	var focused: Control = _root.get_viewport().gui_get_focus_owner()
	_focus_before = null if focused != null and _root.is_ancestor_of(focused) else focused
	_build()
	_root.visible = true
	_scroll.scroll_vertical = 0
	if not get_tree().paused and not _is_coop():
		get_tree().paused = true
		_paused_tree = true
	_close_button.grab_focus()


## Hides the overlay, unpausing the tree if [method open] paused it, focus back where it was.
func close() -> void:
	if not _root.visible:
		return
	_root.visible = false
	if _paused_tree:
		get_tree().paused = false
		_paused_tree = false
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	_focus_before = null
	closed.emit()


## Whether the overlay shows.
func is_open() -> bool:
	return _root.visible


## The groups shown, top to bottom.
func get_control_groups() -> Array[ControlsGroup]:
	return _groups


## Every row as [code][group title, label, keyboard text, pad text][/code], for tests.
func get_listing() -> Array[PackedStringArray]:
	var listing: Array[PackedStringArray] = []
	for group: ControlsGroup in _groups:
		for row: ControlsRow in group.get_rows():
			listing.append(PackedStringArray([
				group.title_text, row.label_text, row.get_key_text(), row.get_pad_text(),
			]))
	return listing


func _build() -> void:
	for group: ControlsGroup in _groups:
		group.queue_free()
	_groups.clear()
	var pad: ActionKeyChip.Shown = ActionKeyChip.Shown.XBOX
	if _device.is_pad():
		pad = _device.get_family() as int as ActionKeyChip.Shown
	var anywhere: ControlsGroup = _add_group(anywhere_title)
	for action: StringName in anywhere_actions:
		if InputMap.has_action(action):
			anywhere.add_row(anywhere_actions[action], action, pad)
	for title: String in groups:
		var labels: Dictionary[StringName, PackedStringArray] = _labels_of(groups[title])
		if labels.is_empty():
			continue
		var group: ControlsGroup = _add_group(title)
		for action: StringName in labels:
			group.add_row(" / ".join(labels[action]), action, pad)


func _add_group(title: String) -> ControlsGroup:
	var group: ControlsGroup = _GROUP_SCENE.instantiate()
	group.title_text = title
	_list.add_child(group)
	_groups.append(group)
	return group


# Each action live in contexts, in their order, with its distinct labels there.
func _labels_of(contexts: PackedStringArray) -> Dictionary[StringName, PackedStringArray]:
	var labels: Dictionary[StringName, PackedStringArray] = {}
	for context: String in contexts:
		var actions: Array = BattleController.LIVE_ACTIONS.get(StringName(context), [])
		for action: StringName in actions:
			if hidden_actions.has(action) or not InputMap.has_action(action):
				continue
			var label: String = String(action)
			if is_instance_valid(hints):
				label = hints.label_for(StringName(context), action)
			var found: PackedStringArray = labels.get(action, PackedStringArray())
			if not found.has(label):
				found.append(label)
			labels[action] = found
	return labels


# Whether a co-op session runs or a client is reconnecting to one, where nothing pauses (as
# PauseMenu.role_now() reads it); reached by path, as this compiles before autoloads exist.
func _is_coop() -> bool:
	var network: Node = get_node_or_null(^"/root/SteamNetwork")
	if network == null:
		return false
	return network.call(&"is_reconnecting") == true or network.call(&"has_active_session") == true


# Whether a Key mapping row listens: the press is its new key, not a call for the overlay.
func _is_key_listening() -> bool:
	return is_inside_tree() and get_tree().has_group(KeyMappingPage.LISTENING_GROUP)
