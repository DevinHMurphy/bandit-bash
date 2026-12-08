# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hand_over_row.gd
# Author:
# Created:  November 20, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name HandOverRow
extends PanelContainer
## One item in a recruit's hand-over (unit-roster.md, Recruiting and item transfer), as a row
## card: its art slot ([ItemArtSlot]), its name over its kind, then a button per place it can go
## ([enum Guildhall.HandOver]: onto the recruit, the convoy or scrapped). The chosen place is the
## gold [code]PrimaryButton[/code]; a place it can't go is greyed, dashed ([DashedBorder]), out of
## the focus order, and says why on a line under the kind. Shared by the Guildhall and the event
## hand-over, so both read alike.
##
## Pressing a place emits [signal place_chosen]; the panel keeps the choices and shows the row
## again. It reads no input action itself: the GUI moves focus between the buttons.

## The player chose [param place] ([enum Guildhall.HandOver]) for the item [param item_id].
signal place_chosen(item_id: String, place: int)

const _BORDER_SCENE: PackedScene = preload("res://ui/common/dashed_border.tscn")

## The words' column's least width, so the rows' buttons line up.[br]
## [b]Units:[/b] base units. [b]0:[/b] as wide as its text.
@export_range(0.0, 600.0, 1.0) var name_width: float = 300.0:
	set(value):
		name_width = value
		if not is_node_ready():
			return
		_words.custom_minimum_size.x = name_width

## Each place button's least width.[br]
## [b]Units:[/b] base units. [b]0:[/b] as wide as its text.
@export_range(0.0, 200.0, 1.0) var button_width: float = 96.0

## The text on a place's button, by [enum Guildhall.HandOver], as the next [method show_item]
## shows it, such as "Revived" for the unit an event brings back. [b]Missing:[/b] the Guildhall's
## ([constant GuildhallModel.PLACE_NAMES]).
@export var place_names: Dictionary[int, String] = {}

## The item this row places, by [method show_item]; empty before it.
var item_id: String = ""

## The place chosen, by [method show_item]: a [enum Guildhall.HandOver].
var place: int = Guildhall.HandOver.CONVOY

var _buttons: Dictionary[int, Button] = {}

@onready var _art: ItemArtSlot = %ArtSlot
@onready var _words: VBoxContainer = %Words
@onready var _name_label: Label = %ItemName
@onready var _kind_label: Label = %Kind
@onready var _problem_label: Label = %Problem
@onready var _places: HBoxContainer = %Places


func _ready() -> void:
	_words.custom_minimum_size.x = name_width


## Shows the item [param shown_item_id] named [param title] at [param chosen], each place in
## [param refusals] (a [enum Guildhall.HandOver] to its reason) greyed out with its reason.
## [param definition] gives its kind line and art (null: neither, the art slot's placeholder).
func show_item(
		shown_item_id: String,
		title: String,
		chosen: int,
		refusals: Dictionary[int, String],
		definition: ItemDefinition = null,
) -> void:
	item_id = shown_item_id
	place = chosen
	var reasons: PackedStringArray = []
	for child: Node in _places.get_children():
		_places.remove_child(child)
		child.queue_free()
	_buttons.clear()
	for each: int in Guildhall.HandOver.values():
		var button: Button = Button.new()
		button.text = place_names.get(each, GuildhallModel.PLACE_NAMES.get(each, str(each)))
		button.custom_minimum_size.x = button_width
		button.toggle_mode = true
		button.button_pressed = each == chosen
		button.theme_type_variation = &"PrimaryButton" if each == chosen else &""
		var refusal: String = refusals.get(each, "")
		button.disabled = not refusal.is_empty()
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		if button.disabled:
			button.add_child(_BORDER_SCENE.instantiate())
			reasons.append("%s: %s" % [button.text, refusal])
		button.pressed.connect(_on_place_pressed.bind(each))
		_places.add_child(button)
		_buttons[each] = button
	_name_label.text = title
	_kind_label.text = kind_text(definition)
	_kind_label.visible = not _kind_label.text.is_empty()
	_problem_label.text = "; ".join(reasons)
	_problem_label.visible = not reasons.is_empty()
	_art.show_art(null if definition == null else definition.icon)


## The button of [param shown_place] ([enum Guildhall.HandOver]); null before [method show_item].
func button_for(shown_place: int) -> Button:
	return _buttons.get(shown_place, null)


## Every word the row shows but its buttons, line by line: the name, the kind, then each greyed
## place's reason; for tests.
func get_text() -> String:
	var lines: PackedStringArray = [_name_label.text]
	for label: Label in [_kind_label, _problem_label]:
		if label.visible:
			lines.append(label.text)
	return "\n".join(lines)


## The art slot, for tests.
func get_art_slot() -> ItemArtSlot:
	return _art


## [param definition]'s kind line, as the hand-over board writes it: "Weapon · Lance",
## "Equipment"; empty for null.
static func kind_text(definition: ItemDefinition) -> String:
	if definition == null:
		return ""
	var kind: String = definition.kind.capitalize()
	var weapon: WeaponDefinition = definition as WeaponDefinition
	# ASSUMPTION: (P24 392) the board's "Weapon · Lance", not the stock card's "weapon · lance".
	return kind if weapon == null else "%s · %s" % [kind, weapon.weapon_type.capitalize()]


func _on_place_pressed(chosen: int) -> void:
	place = chosen
	for each: int in _buttons:
		_buttons[each].set_pressed_no_signal(each == chosen)
		_buttons[each].theme_type_variation = &"PrimaryButton" if each == chosen else &""
	place_chosen.emit(item_id, chosen)
