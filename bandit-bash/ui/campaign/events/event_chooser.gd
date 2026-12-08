# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     event_chooser.gd
# Author:
# Created:  November 19, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name EventChooser
extends VBoxContainer
## What an event option acts on, or which rune makes room: the step's question, then its choices
## ([EventScreenModel.Entry]) in the shared pickers by [enum Kind]: living, fallen or leaving units
## in a [UnitPicker], weapons in a [WeaponPicker] (a showing default greyed and tagged, still
## pickable), rune slots as a row of buttons. Each picker ends with Back. A choice that can't be
## made is greyed with its reason and is no focus stop.
##
## It only asks: [signal entry_chosen] and [signal cancelled] go to [EventPanel], which builds
## the command and reads Back's key. It reads no input action.

## The player chose the entry [param entry_id].
signal entry_chosen(entry_id: String)

## The player pressed Back.
signal cancelled()

## What the entries are, so the matching picker draws them.
enum Kind {
	## Living, fallen or leaving units: the [UnitPicker].
	UNIT = 0,
	## Weapons on units or in the convoy: the [WeaponPicker].
	WEAPON = 1,
	## Rune slots: a row of buttons.
	RUNE = 2,
}

## A rune slot button's least size, so three sit in a row as the rune discard board draws them.[br]
## [b]Units:[/b] base units. [b]0:[/b] as large as its words.
@export var rune_size: Vector2 = Vector2(148.0, 96.0)

var _kind: Kind = Kind.UNIT

@onready var _question_label: Label = %Question
@onready var _unit_picker: UnitPicker = %UnitPicker
@onready var _weapon_picker: WeaponPicker = %WeaponPicker
@onready var _rune_box: VBoxContainer = %RuneBox
@onready var _runes: HBoxContainer = %Runes
@onready var _rune_back: Button = %RuneBack


func _ready() -> void:
	_unit_picker.unit_picked.connect(_on_entry_picked)
	_unit_picker.cancelled.connect(_on_back_pressed)
	_weapon_picker.weapon_picked.connect(_on_entry_picked)
	_weapon_picker.cancelled.connect(_on_back_pressed)
	_rune_back.pressed.connect(_on_back_pressed)


## Asks [param question] over [param entries], in order, drawn as [param kind], units in
## [param columns] columns. Focuses the first that can be chosen, else Back.
func show_entries(
		question: String,
		entries: Array[EventScreenModel.Entry],
		kind: Kind = Kind.UNIT,
		columns: int = 1
) -> void:
	_kind = kind
	_question_label.text = question
	_unit_picker.visible = kind == Kind.UNIT
	_weapon_picker.visible = kind == Kind.WEAPON
	_rune_box.visible = kind == Kind.RUNE
	match kind:
		Kind.UNIT:
			_unit_picker.columns = columns
			_unit_picker.show_units(_unit_entries(entries))
		Kind.WEAPON:
			_weapon_picker.show_weapons(_weapon_entries(entries))
		Kind.RUNE:
			_show_runes(entries)
	if is_visible_in_tree():
		focus_first()


## Every choice shown, entries in order then Back, for the panel and tests. A unit or weapon is
## its picker row ([UnitPickRow], [WeaponPickRow]), whose words [method text_of] reads.
func get_choice_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	match _kind:
		Kind.UNIT:
			buttons.assign(_unit_picker.get_rows())
			buttons.append(_unit_picker.get_back_button())
		Kind.WEAPON:
			buttons.assign(_weapon_picker.get_rows())
			buttons.append(_weapon_picker.get_back_button())
		Kind.RUNE:
			for child: Node in _runes.get_children():
				if child is Button and not child.is_queued_for_deletion():
					buttons.append(child as Button)
			buttons.append(_rune_back)
	return buttons


## The question shown, for tests.
func get_question() -> String:
	return _question_label.text


## The kind of choices shown.
func get_kind() -> Kind:
	return _kind


## The unit picker, for tests and captures.
func get_unit_picker() -> UnitPicker:
	return _unit_picker


## The weapon picker, for tests and captures.
func get_weapon_picker() -> WeaponPicker:
	return _weapon_picker


## Focuses the first choice that can be pressed, Back at worst; returns whether one took it.
func focus_first() -> bool:
	match _kind:
		Kind.UNIT:
			return _unit_picker.focus_first()
		Kind.WEAPON:
			return _weapon_picker.focus_first()
	for button: Button in get_choice_buttons():
		if not button.disabled:
			button.grab_focus()
			return true
	return false


# The picker's entries for units: name, level and HP with its bar, the pick's preview, the reason.
func _unit_entries(entries: Array[EventScreenModel.Entry]) -> Array[UnitPickEntry]:
	var shown: Array[UnitPickEntry] = []
	for entry: EventScreenModel.Entry in entries:
		var title: String = entry.title if not entry.title.is_empty() else entry.text
		var picked: UnitPickEntry = UnitPickEntry.new(
				entry.id, entry.unit_type_id, title, entry.detail, entry.reason
		)
		picked.preview = entry.preview
		picked.hp = entry.hp
		picked.max_hp = entry.max_hp
		shown.append(picked)
	return shown


# The picker's entries for weapons: a showing default tagged, with what a default is as its tip.
func _weapon_entries(entries: Array[EventScreenModel.Entry]) -> Array[WeaponPickEntry]:
	var shown: Array[WeaponPickEntry] = []
	for entry: EventScreenModel.Entry in entries:
		var title: String = entry.title if not entry.title.is_empty() else entry.text
		var picked: WeaponPickEntry = WeaponPickEntry.new(
				entry.id, title, entry.detail, entry.reason
		)
		picked.icon = entry.icon
		picked.is_default = entry.is_default
		picked.holder_type_id = entry.holder_type_id
		picked.holder_text = entry.holder_name
		if entry.is_default and entry.default_weapon != null:
			picked.tip_text = "%s\n%s" % [
				DefaultWeaponEntry.TIP_TEXT, EventScreenModel.weapon_profile(entry.default_weapon),
			]
			picked.tip_footer = DefaultWeaponEntry.TIP_FOOTER
		shown.append(picked)
	return shown


# One button per rune slot in a row, then Back under them; left and right step along the row.
func _show_runes(entries: Array[EventScreenModel.Entry]) -> void:
	for child: Node in _runes.get_children():
		_runes.remove_child(child)
		child.queue_free()
	var row: Array[Control] = []
	for entry: EventScreenModel.Entry in entries:
		var button: Button = Button.new()
		button.text = entry.text
		button.custom_minimum_size = rune_size
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.disabled = not entry.is_available()
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		button.pressed.connect(_on_entry_picked.bind(entry.id))
		_runes.add_child(button)
		row.append(button)
	PickerFocus.link_grid(row, maxi(row.size(), 1), _rune_back)


func _on_entry_picked(entry_id: String) -> void:
	entry_chosen.emit(entry_id)


func _on_back_pressed() -> void:
	cancelled.emit()


## The words a choice button shows: a picker row's lines, else its text. For the panel and tests.
static func text_of(button: Button) -> String:
	if button is UnitPickRow:
		return (button as UnitPickRow).get_row_text()
	if button is WeaponPickRow:
		return (button as WeaponPickRow).get_row_text()
	return button.text


## Whether choice [param button] is a unit's showing default, drawn greyed with its tag. For the
## panel and tests.
static func is_default_choice(button: Button) -> bool:
	var row: WeaponPickRow = button as WeaponPickRow
	return row != null and row.entry != null and row.entry.is_default
