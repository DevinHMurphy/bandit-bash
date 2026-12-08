# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     convoy_item_row.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name ConvoyItemRow
extends HBoxContainer
## One item in the [ConvoyPanel]: its icon (a [RewardIcon], the placeholder mark while it has no
## art) and name on a button that picks it up while re-gearing, then a Scrap button showing the
## gold it gives. Reports presses as [signal item_pressed] and [signal scrap_pressed]; the panel
## passes them on. Reads no input action.

## The item's button was pressed (it is live only while re-gearing).
signal item_pressed(item_id: String)

## The Scrap button was pressed.
signal scrap_pressed(item_id: String)

## The item icon's width and height.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no icon.
@export_range(0.0, 48.0, 2.0) var icon_size: float = 28.0:
	set(value):
		icon_size = value
		if not is_node_ready():
			return
		_icon.custom_minimum_size = Vector2(icon_size, icon_size)

## Instance id of the item shown; empty before [method show_item].
var item_id: String = ""

@onready var _item_button: Button = %ItemButton
@onready var _content: MarginContainer = %Content
@onready var _icon: RewardIcon = %Icon
@onready var _name_label: Label = %ItemName
@onready var _scrap_button: Button = %ScrapButton


func _ready() -> void:
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_item_button.pressed.connect(_on_item_button_pressed)
	_scrap_button.pressed.connect(_on_scrap_button_pressed)
	_content.minimum_size_changed.connect(_fit_content)
	_fit_content()


## Shows item [param shown_id] named [param item_name] with [param icon] (null: the placeholder
## mark), scrapping for [param scrap_gold]; the item button presses only when [param can_move].
func show_item(
		shown_id: String, item_name: String, icon: Texture2D, scrap_gold: int, can_move: bool
) -> void:
	item_id = shown_id
	_name_label.text = item_name
	_icon.texture = icon
	_icon.visible = icon_size > 0.0
	_scrap_button.text = "Scrap +%d gold" % [scrap_gold]
	_item_button.disabled = not can_move
	_item_button.focus_mode = Control.FOCUS_ALL if can_move else Control.FOCUS_NONE
	_fit_content()


## The item's button.
func get_item_button() -> Button:
	return _item_button


## The Scrap button.
func get_scrap_button() -> Button:
	return _scrap_button


## The item's name as shown, for tests.
func get_item_name() -> String:
	return _name_label.text


## The item's icon, for tests: its texture null while it draws the placeholder mark.
func get_icon() -> RewardIcon:
	return _icon


# The item button's least height is its content's: a Button doesn't lay out its children.
func _fit_content() -> void:
	_item_button.custom_minimum_size.y = _content.get_combined_minimum_size().y


func _on_item_button_pressed() -> void:
	item_pressed.emit(item_id)


func _on_scrap_button_pressed() -> void:
	scrap_pressed.emit(item_id)
