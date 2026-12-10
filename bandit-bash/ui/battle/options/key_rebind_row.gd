# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_rebind_row.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name KeyRebindRow
extends PanelContainer
## One line of Key mapping: what an action does, then its binding's [KeyCap]s, or the
## [KeyListenPrompt] while it listens for a new one.
##
## A rebindable row is focusable; a click, or ui_accept while it has focus, emits
## [signal pressed] and the [KeyMappingPage] listens. A fixed row (Accept, Back, the arrows,
## Pause) shows its actions' keys muted and takes no focus or click. [code]OptionKeyRow[/code] at
## rest, [code]OptionKeyRowLit[/code] while hovered, focused, listening or flashing; the battle's
## [FocusRing] draws the outline.

# ============================================================
# INPUT MAP SETUP:
#   "ui_accept" -> Enter, Space; pad A [Cross]   (in _gui_input while focused: pressed)
#   Left click                                  (pressed; a fixed row lets the mouse through)
# ============================================================

## The row was pressed by a click or ui_accept: listen for its new binding.
signal pressed()

const _REST_TYPE: StringName = &"OptionKeyRow"
const _LIT_TYPE: StringName = &"OptionKeyRowLit"
const _NAME_TYPE: StringName = &"OptionKeyName"
const _FIXED_NAME_TYPE: StringName = &"OptionKeyFixed"
const _CAP_SCENE: PackedScene = preload("res://ui/battle/options/key_cap.tscn")
# Motion's script, for its enums and constants (preloaded script used as a type): the autoload is
# reached by path, as this compiles before autoloads exist.
const MotionScript = preload("res://scripts/autoload/motion.gd")

## What the action does ("Attack", "End turn").
@export var label_text: String = "":
	set(value):
		label_text = value
		if is_node_ready():
			_name.text = label_text

## The actions whose bindings the row shows: one for a rebindable row; a fixed row may list
## several (the four arrows).
@export var actions: Array[StringName] = []

## Whether the row can't be rebound: muted, never focused or pressed.
@export var is_fixed: bool = false:
	set(value):
		is_fixed = value
		if is_node_ready():
			_apply_fixed()

var _is_hovered: bool = false
var _is_listening: bool = false
var _is_flashing: bool = false
var _flash_tween: Tween = null

@onready var _name: Label = %Name
@onready var _caps: HBoxContainer = %Caps
@onready var _listen: KeyListenPrompt = %Listen


func _ready() -> void:
	_name.text = label_text
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	focus_entered.connect(_restyle)
	focus_exited.connect(_restyle)
	_listen.visible = false
	_apply_fixed()


func _gui_input(event: InputEvent) -> void:
	if is_fixed:
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null:
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			accept_event()
			pressed.emit()
		return
	if event.is_action_pressed(&"ui_accept"):
		accept_event()
		pressed.emit()


## The action a rebind changes: the first of [member actions]; empty with none.
func get_action() -> StringName:
	return actions[0] if not actions.is_empty() else &""


## Shows [param ids], one [KeyCap] each, as [param family] names them; an empty list shows none.
## With [param joined_text], one cap reads it for them all.
func show_ids(
		ids: PackedStringArray, family: InputDeviceAdapter.Family, joined_text: String = ""
) -> void:
	if not joined_text.is_empty() and not ids.is_empty():
		ids = PackedStringArray([ids[0]])
	var caps: Array[Node] = _caps.get_children()
	for index: int in maxi(caps.size(), ids.size()):
		var cap: KeyCap = null
		if index < caps.size():
			cap = caps[index] as KeyCap
		else:
			cap = _CAP_SCENE.instantiate()
			_caps.add_child(cap)
		cap.show_id(ids[index] if index < ids.size() else "", family, joined_text)


## The keys shown, left to right, as their caps read them.
func get_key_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for child: Node in _caps.get_children():
		var cap: KeyCap = child as KeyCap
		if cap != null and cap.visible:
			texts.append(cap.get_text())
	return texts


## Shows the listening prompt for [param family] in place of the keys ([param is_on]), its cancel
## chip naming [param shown]'s binding, or the keys again.
func set_listening(is_on: bool, family: KeyBindings.Family, shown: ActionKeyChip.Shown) -> void:
	_is_listening = is_on
	_listen.show_for(family, shown)
	_listen.visible = is_on
	_caps.visible = not is_on
	_restyle()


## Whether the row shows its listening prompt.
func is_listening() -> bool:
	return _is_listening


## The listening prompt.
func get_listen_prompt() -> KeyListenPrompt:
	return _listen


# ASSUMPTION: (P24 547) a swapped row "flashes": lit, it fades up from Motion's flash alpha over
# its Stage length, as a reduced-motion pulse does; instant ends it at once.
## Lights the row and fades it up from faint, as a clash swap does to both rows it changed.
func flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	var motion: Node = get_node_or_null(^"/root/Motion")
	if motion == null:
		return
	_is_flashing = true
	_restyle()
	_flash_tween = motion.call(&"tween", self) as Tween
	var length: float = motion.call(&"seconds", MotionScript.Duration.STAGE)
	_flash_tween.tween_property(self, ^"modulate:a", 1.0, length).from(
			MotionScript.REDUCED_FLASH_ALPHA
	)
	_flash_tween.finished.connect(_on_flash_tween_finished)


## Whether a flash is fading now.
func is_flashing() -> bool:
	return _is_flashing


## Whether it shows the lit look.
func is_lit() -> bool:
	return theme_type_variation == _LIT_TYPE


func _apply_fixed() -> void:
	focus_mode = Control.FOCUS_NONE if is_fixed else Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_IGNORE if is_fixed else Control.MOUSE_FILTER_STOP
	_name.theme_type_variation = _FIXED_NAME_TYPE if is_fixed else _NAME_TYPE
	_restyle()


func _restyle() -> void:
	var is_lit_now: bool = (
			_is_hovered or _is_listening or _is_flashing or (has_focus(true) and not is_fixed)
	)
	theme_type_variation = _LIT_TYPE if is_lit_now else _REST_TYPE


func _on_flash_tween_finished() -> void:
	_is_flashing = false
	modulate.a = 1.0
	_restyle()


func _on_mouse_entered() -> void:
	_is_hovered = not is_fixed
	_restyle()


func _on_mouse_exited() -> void:
	_is_hovered = false
	_restyle()
