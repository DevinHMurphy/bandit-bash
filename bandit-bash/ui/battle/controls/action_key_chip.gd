# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     action_key_chip.gd
# Author:
# Created:  December 8, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name ActionKeyChip
extends PanelContainer
## A key chip naming one input action's binding, read from the [InputMap] and never hard-coded:
## on keyboard and mouse its key ([method ControlHintBar.key_name]), on a pad its button's or
## stick's label in [member glyphs], a stick push's arrow after it ("RS ←").
##
## Follows its own [InputDeviceAdapter] unless [member shown_family] fixes a family, as the
## all-controls overlay's columns do, and the bindings: a rebinding ([method KeyBindings.revision],
## polled each frame) redraws it. Hides while the family shown has no binding. Text only, so it
## reads the same in and out of battle: the heirloom bar, the options' tab keys, the overlay, the
## action menu's wedges.

## Which family the chip names a binding for.
enum Shown {
	## The family in use now, following the device.
	LIVE = -1,
	## Keyboard and mouse.
	KEYBOARD_MOUSE = 0,
	## An Xbox pad's labels.
	XBOX = 1,
	## A PlayStation pad's labels.
	PLAYSTATION = 2,
	## Another pad's labels.
	OTHER_PAD = 3,
}

# The arrow after a stick push's label, by JoyAxis and sign: ControlHintBar draws the same (its
# _STICK_ARROWS); keep the two equal. Triggers (axes 4, 5) have none.
const _STICK_ARROWS: Dictionary[String, String] = {
	"0-": "←",
	"0+": "→",
	"1-": "↑",
	"1+": "↓",
	"2-": "←",
	"2+": "→",
	"3-": "↑",
	"3+": "↓",
}

## The action whose binding the chip names, as [code]project.godot[/code]'s [input] lists it.[br]
## [b]Empty or unknown:[/b] the chip hides.
@export var action: StringName = &"":
	set(value):
		action = value
		if is_node_ready():
			refresh()

## The family the chip names a binding for; [constant Shown.LIVE] follows the device in use.
@export var shown_family: Shown = Shown.LIVE:
	set(value):
		shown_family = value
		if is_node_ready():
			refresh()

## Whether the chip may show at all: off hides it whatever the binding, as the options' tab keys
## hide with one tab.
@export var is_wanted: bool = true:
	set(value):
		is_wanted = value
		if is_node_ready():
			refresh()

## The pad labels, by family and binding ([ControlGlyphTable]).[br]
## [b]Unset:[/b] a pad binding shows its table id ("button:8").
@export var glyphs: ControlGlyphTable = null

# KeyBindings.revision() when last drawn; -1 before the first draw.
var _bindings_seen: int = -1

@onready var _text: Label = %Text
@onready var _device: InputDeviceAdapter = %InputDeviceAdapter


func _ready() -> void:
	_device.family_changed.connect(_on_device_family_changed)
	refresh()


func _process(_delta: float) -> void:
	if KeyBindings.revision() != _bindings_seen:
		refresh()


## Reads the binding again and shows it, or hides with none or while not [member is_wanted]; the
## device changing and the exports call it, and a screen whose bindings change at runtime can.
func refresh() -> void:
	_bindings_seen = KeyBindings.revision()
	var text: String = get_key_text()
	_text.text = text
	visible = is_wanted and not text.is_empty()


## The text shown: the binding in [method get_family]; empty with none.
func get_key_text() -> String:
	if not InputMap.has_action(action):
		return ""
	var family: InputDeviceAdapter.Family = get_family()
	if family == InputDeviceAdapter.Family.KEYBOARD_MOUSE:
		var key: String = ControlHintBar.key_name(action)
		return "" if key == ControlHintBar.UNBOUND_KEY else key
	var event: InputEvent = ControlHintBar.pad_event(action)
	if event == null:
		return ""
	var id: String = ControlGlyphTable.input_id(event)
	var label: String = id if glyphs == null else glyphs.label_for(family, id)
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion == null:
		return label
	var arrow: String = _STICK_ARROWS.get(
			"%d%s" % [motion.axis, "-" if motion.axis_value < 0.0 else "+"], ""
	)
	return label if arrow.is_empty() else "%s %s" % [label, arrow]


## The family the chip names a binding for now: [member shown_family], or the device's.
func get_family() -> InputDeviceAdapter.Family:
	if shown_family == Shown.LIVE:
		return _device.get_family() if is_node_ready() else InputDeviceAdapter.Family.KEYBOARD_MOUSE
	return shown_family as int as InputDeviceAdapter.Family


func _on_device_family_changed(_family: InputDeviceAdapter.Family) -> void:
	if shown_family == Shown.LIVE:
		refresh()
