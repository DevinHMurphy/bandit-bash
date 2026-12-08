# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     gear_slot_button.gd
# Author:
# Created:  December 7, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name GearSlotButton
extends Button
## One slot of a [UnitGearRow]: the slot's name over what it holds, with the item's icon (a
## [RewardIcon], whose placeholder mark stands in for missing art), "—" when empty, or the unit's
## default ([DefaultWeaponEntry], greyed and tagged). While an item is carried
## ([method set_target]), the slot it came from is outlined solid and the slots it can go to
## dashed ([DashedBorder]), both in the [code]accent[/code] token, with words saying what a press
## does there.
## Pressing it is reported as [signal Button.pressed]; the row passes it on. Reads no input action.

## What a carried item can do with the slot, as [method set_target] marks it.
enum Target {
	## Nothing is carried, or it can't go here: no outline.
	NONE = 0,
	## The carried item came from here: a solid outline.
	ORIGIN = 1,
	## The carried item can go here: a dashed outline.
	CAN_GO = 2,
}

## The item icon's width and height.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no icon.
@export_range(0.0, 48.0, 2.0) var icon_size: float = 28.0:
	set(value):
		icon_size = value
		if not is_node_ready():
			return
		_icon.custom_minimum_size = Vector2(icon_size, icon_size)

## The outline's thickness while a carried item marks the slot.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no outline.
@export_range(0.0, 4.0, 0.5) var outline_width: float = 2.0

## The dashes' length in the dashed outline, and the gap between them.[br]
## [b]Units:[/b] base units. Below 1 draws it solid.
@export_range(0.0, 16.0, 1.0) var dash_length: float = 6.0

# The words the slot shows while nothing marks it, given back when the mark clears.
var _held_text: String = ""
var _target: Target = Target.NONE
var _is_default: bool = false
var _has_item: bool = false

@onready var _content: MarginContainer = %Content
@onready var _dashes: DashedBorder = %DashedBorder
@onready var _icon: RewardIcon = %Icon
@onready var _slot_label: Label = %SlotName
@onready var _item_label: Label = %ItemName
@onready var _default_entry: DefaultWeaponEntry = %DefaultEntry


func _ready() -> void:
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_content.minimum_size_changed.connect(fit_content)
	fit_content()


# The solid outline: the slot an item came from, or a dashed one drawn solid (dash_length under 1).
# The dashed outline is the DashedBorder child's (_show_outline).
func _draw() -> void:
	if outline_width <= 0.0 or not _is_solid_outline():
		return
	var inset: float = outline_width * 0.5
	var rect: Rect2 = Rect2(Vector2(inset, inset), size - Vector2(outline_width, outline_width))
	draw_rect(rect, UiTokens.color(UiTokens.ACCENT), false, outline_width)


## Shows the slot [param slot_name] holding [param item_name] with [param item_icon] (null: the
## placeholder mark); an empty [param item_name] shows the slot empty, with no icon.
func show_item(slot_name: String, item_name: String, item_icon: Texture2D) -> void:
	_slot_label.text = slot_name
	_is_default = false
	_has_item = not item_name.is_empty()
	_held_text = item_name if _has_item else "—"
	_item_label.text = _held_text
	_item_label.visible = true
	_icon.texture = item_icon
	_icon.visible = icon_size > 0.0 and _has_item
	_default_entry.visible = false
	_target = Target.NONE
	_show_outline()
	fit_content()


## Shows the slot [param slot_name] holding the unit's default [param weapon], greyed and tagged.
func show_default(slot_name: String, weapon: WeaponDefinition) -> void:
	_slot_label.text = slot_name
	_is_default = true
	_has_item = false
	_held_text = ""
	_item_label.visible = false
	_icon.visible = false
	_default_entry.visible = true
	_default_entry.show_weapon(weapon)
	_target = Target.NONE
	_show_outline()
	fit_content()


## Marks the slot for a carried item: [param target] its outline, [param words] what a press does
## ("Put it back", "Swap with Ash Spear"), shown in place of what it holds. [constant Target.NONE]
## clears the mark and shows what it holds again.
func set_target(target: Target, words: String = "") -> void:
	_target = target
	var shows_words: bool = target != Target.NONE and not words.is_empty()
	_item_label.text = words if shows_words else _held_text
	_item_label.visible = shows_words or not _is_default
	_default_entry.visible = _is_default and not shows_words
	_icon.visible = icon_size > 0.0 and _has_item and not shows_words
	_show_outline()
	fit_content()


## The mark a carried item puts on it.
func get_target() -> Target:
	return _target


## Every word it shows, slot name first, for the row and tests.
func get_slot_text() -> String:
	var words: String = (
			_default_entry.get_text() if _default_entry.visible else _item_label.text
	)
	return "%s: %s" % [_slot_label.text, words]


## Whether the slot holds its unit's default (shown unless a carried item's words cover it).
func is_showing_default() -> bool:
	return _is_default


## The default entry (hidden unless the slot shows a default), for tests.
func get_default_entry() -> DefaultWeaponEntry:
	return _default_entry


## The item's icon, for tests: its texture null while it draws the placeholder mark.
func get_icon() -> RewardIcon:
	return _icon


## The dashed outline, shown while a carried item can go here, for tests.
func get_dashed_border() -> DashedBorder:
	return _dashes


## Sets the button's least height to its content's now, as [method UnitPickRow.fit_content] does.
func fit_content() -> void:
	custom_minimum_size.y = _content.get_combined_minimum_size().y


# Whether the mark is drawn as one solid line: the origin, or dashes too short to draw.
func _is_solid_outline() -> bool:
	if _target == Target.ORIGIN:
		return true
	return _target == Target.CAN_GO and dash_length < 1.0


# The dashed outline on the DashedBorder (dashes and gaps of dash_length, as before), the solid one
# drawn here.
func _show_outline() -> void:
	_dashes.line_width = outline_width
	_dashes.dash = dash_length
	_dashes.gap = dash_length
	_dashes.visible = _target == Target.CAN_GO and not _is_solid_outline() and outline_width > 0.0
	queue_redraw()
