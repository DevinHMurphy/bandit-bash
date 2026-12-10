# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     detail_key_button.gd
# Author:
# Created:  December 8, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name DetailKeyButton
extends Button
## A button in the [UnitDetailHeader] that names its key: [member action]'s key chip, drawn as the
## hint bar draws a key for the device in use (LB or Q, B or Esc), then [member label_text]. The
## mouse clicks it; keys and pads press the action itself, which [BattleController] and the panel
## read. Without a hint bar ([member hints]) the chip shows [member fallback_key]. Its width
## follows its content. Holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The action whose key the chip shows.
@export var action: StringName = &"ui_cancel"

## The words after the chip. [b]Empty:[/b] the chip alone.
@export var label_text: String = "":
	set(value):
		label_text = value
		if not is_node_ready():
			return
		_refresh()

## The chip's text with no hint bar to draw the key (a bare rig, a test).[br]
## [b]Empty:[/b] no chip shows then.
@export var fallback_key: String = ""

## How tall the chip draws a glyph, to sit in the 32-unit button.[br]
## [b]Units:[/b] pixels at the base size.
@export_range(8, 32, 1) var glyph_height: int = 16

## The room left on each side of the chip and words, inside the button's edge.[br]
## [b]Units:[/b] base units.
@export_range(0.0, 24.0, 1.0) var side_padding: float = 8.0

## Draws the chip as the hint bar draws a key, for the device family in use. [b]Unset:[/b] the
## chip shows [member fallback_key].
var hints: ControlHintBar = null:
	set(value):
		hints = value
		_chip_family = -2

# The family the chip was last drawn for; -2 before the first draw (-1 is no hint bar).
var _chip_family: int = -2
# KeyBindings.revision() when the chip was last drawn; -1 before the first draw.
var _chip_bindings: int = -1

@onready var _content: HBoxContainer = %Content
@onready var _chip: PanelContainer = %KeyChip
@onready var _key: RichTextLabel = %Key
@onready var _label: Label = %Words


func _ready() -> void:
	_refresh()


# The chip follows the device in use and the bindings; drawn again only when either changes.
func _process(_delta: float) -> void:
	var family: int = hints.get_family() if is_instance_valid(hints) else -1
	if family != _chip_family or KeyBindings.revision() != _chip_bindings:
		_chip_family = family
		_chip_bindings = KeyBindings.revision()
		_refresh()


## The chip's key without markup or glyphs and the words, for tests: "LB", "Close".
func get_texts() -> PackedStringArray:
	return PackedStringArray([_key.get_parsed_text() if _chip.visible else "", _label.text])


func _refresh() -> void:
	var markup: String = fallback_key
	if is_instance_valid(hints) and hints.is_bound(action):
		markup = hints.key_markup(action, glyph_height)
	_key.text = markup
	_chip.visible = not markup.is_empty()
	_label.text = label_text
	_label.visible = not label_text.is_empty()
	custom_minimum_size.x = _content.get_combined_minimum_size().x + side_padding * 2.0
