# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     compare_unit_chip.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name CompareUnitChip
extends Button
## One unit an Armory item can be compared on ("Compare with"): its sprite and name, the chosen
## one in the gold [code]PrimaryButton[/code] look. It takes clicks but never focus: keys and pads
## change the unit with the compare action, which the screen reads, so focus stays on the card or
## deal. Pressing it is reported as [signal Button.pressed]; the [PurchasePanel] passes it on.
## Reads no input action.

## The unit sprites by unit type.
@export var sprites: UnitSpriteTable = null

## The sprite's width and height.[br]
## [b]Units:[/b] base units. [b]0:[/b] no sprite.
@export_range(0.0, 48.0, 2.0) var sprite_size: float = 30.0:
	set(value):
		sprite_size = value
		if not is_node_ready():
			return
		_sprite.custom_minimum_size = Vector2(sprite_size, sprite_size)
		_sprite.visible = sprite_size > 0.0

## The unit shown, by [method show_unit]; empty before it.
var unit_id: String = ""

@onready var _content: MarginContainer = %Content
@onready var _sprite: TextureRect = %Sprite
@onready var _name_label: Label = %UnitName


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	toggle_mode = true
	_sprite.custom_minimum_size = Vector2(sprite_size, sprite_size)
	_sprite.visible = sprite_size > 0.0
	_content.minimum_size_changed.connect(fit_content)
	fit_content()


## Shows the unit [param shown_unit_id] of type [param unit_type_id] (its sprite) named
## [param title].
func show_unit(shown_unit_id: String, unit_type_id: String, title: String) -> void:
	unit_id = shown_unit_id
	_name_label.text = title
	_sprite.texture = (
			null if sprites == null or unit_type_id.is_empty()
			else sprites.sprite_for(unit_type_id)
	)
	fit_content()


## Marks it the unit compared on, or not.
func set_chosen(is_chosen: bool) -> void:
	set_pressed_no_signal(is_chosen)
	# ASSUMPTION: (P24 394) the chosen chip in the existing gold PrimaryButton look; no new type.
	theme_type_variation = &"PrimaryButton" if is_chosen else &""


## Whether it is the unit compared on.
func is_chosen() -> bool:
	return button_pressed


## The name shown.
func get_unit_name() -> String:
	return _name_label.text


## Sizes the chip to its content now; the button doesn't lay its content out itself.
func fit_content() -> void:
	custom_minimum_size = _content.get_combined_minimum_size()
