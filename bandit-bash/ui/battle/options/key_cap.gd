# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_cap.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name KeyCap
extends PanelContainer
## One binding on Key mapping's rows, given as a [KeyBindings] id rather than read from an action,
## so a row shows the binding being edited before Apply sets it: a key as the keyboard's layout
## labels it, shortened as the hint bar shortens it ("Esc", "PgUp"); a pad input by its label in
## [member glyphs] for the pad family shown, a stick push's arrow after it ("RS ←").

# The arrow after a stick push's label, by JoyAxis and sign: ControlHintBar and ActionKeyChip draw
# the same (their _STICK_ARROWS); keep the three equal. Triggers (axes 4, 5) have none.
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

## The pad labels, by family and input ([ControlGlyphTable]).[br]
## [b]Unset:[/b] a pad input shows its id ("button:8").
@export var glyphs: ControlGlyphTable = null

var _id: String = ""
var _shown_text: String = ""
var _family: InputDeviceAdapter.Family = InputDeviceAdapter.Family.KEYBOARD_MOUSE

@onready var _text: Label = %Text


func _ready() -> void:
	_apply()


## Shows [param id] as [param family] names it, or [param text] in its place when given; hides for
## an empty id.
func show_id(id: String, family: InputDeviceAdapter.Family, text: String = "") -> void:
	_id = id
	_family = family
	_shown_text = text
	if is_node_ready():
		_apply()


## The id shown; empty while hidden.
func get_id() -> String:
	return _id


## The text shown; empty while hidden.
func get_text() -> String:
	return _text.text if visible else ""


## [param id]'s text in [param family] with [param table]'s pad labels: a key's name, shortened by
## [constant ControlHintBar.SHORT_KEY_NAMES]; a pad input's label, a stick push's arrow after it.
## Empty for an id that names nothing.
static func text_of(
		id: String, family: InputDeviceAdapter.Family, table: ControlGlyphTable
) -> String:
	var event: InputEvent = KeyBindings.event_of(id)
	var key: InputEventKey = event as InputEventKey
	if key != null:
		var name: String = OS.get_keycode_string(_layout_label(key.physical_keycode))
		var short: String = ControlHintBar.SHORT_KEY_NAMES.get(name, name)
		return short
	if event == null:
		return ""
	var label: String = id if table == null else table.label_for(family, id)
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion == null:
		return label
	var arrow: String = _STICK_ARROWS.get(
			"%d%s" % [motion.axis, "-" if motion.axis_value < 0.0 else "+"], ""
	)
	return label if arrow.is_empty() else "%s %s" % [label, arrow]


func _apply() -> void:
	_text.text = _shown_text if not _shown_text.is_empty() and not _id.is_empty() else (
			text_of(_id, _family, glyphs)
	)
	visible = not _text.text.is_empty()


# The key the keyboard's layout prints on physical, as the hint bar names keys; the physical key
# itself headless, where DisplayServer has no layout.
static func _layout_label(physical: Key) -> Key:
	if DisplayServer.get_name() == "headless":
		return physical
	var label: Key = DisplayServer.keyboard_get_label_from_physical(physical)
	return physical if label == KEY_NONE else label
