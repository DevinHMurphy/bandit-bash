# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_gear_row.gd
# Author:
# Created:  November 19, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name UnitGearRow
extends HBoxContainer
## One unit in the [ArmyView]: its name and HP (or that it fell), then its Weapon, Equipment and
## Pouch as three buttons naming what each holds. An empty Weapon slot shows the unit's default
## ([DefaultWeaponEntry]: greyed, tagged, its tooltip on focus or hover).
##
## Pressing a slot (click, or accept while focused) reports [signal slot_pressed]; the view decides
## what it means. A row shown only to view ([method show_unit] with is_interactive false) has its
## slots disabled and out of the focus order, but for a default, which stays focusable for its
## tooltip. It reads no input action itself.

## A slot of the row's unit was pressed.
signal slot_pressed(unit_id: String, slot: Loadout.Slot)

## The slot names, as the row shows them.
const SLOT_NAMES: Dictionary[Loadout.Slot, String] = {
	Loadout.Slot.WEAPON: "Weapon",
	Loadout.Slot.EQUIPMENT: "Equipment",
	Loadout.Slot.POUCH: "Pouch",
}

## The Equipment and Pouch buttons' least width, so an item's name fits at 1280×720.[br]
## [b]Units:[/b] base units. [b]0:[/b] as wide as its text.
@export var slot_width: float = 190.0

## The Weapon button's least width, so a default's icon, name and tag fit (Simple Gauntlets, the
## longest, needs 216) and the row still fits the [ArmyView]'s 850-unit list at 1280×720.[br]
## [b]Units:[/b] base units. [b]0:[/b] as wide as what it shows.
@export var weapon_slot_width: float = 220.0

## The name column's least width, so rows line up.[br]
## [b]Units:[/b] base units. [b]0:[/b] as wide as its text.
@export var name_width: float = 210.0

## Instance id of the unit shown; empty before [method show_unit].
var unit_id: String = ""

@onready var _name_label: Label = %NameLabel
@onready var _buttons: Dictionary[Loadout.Slot, Button] = {
	Loadout.Slot.WEAPON: %WeaponSlot,
	Loadout.Slot.EQUIPMENT: %EquipmentSlot,
	Loadout.Slot.POUCH: %PouchSlot,
}
@onready var _default_entry: DefaultWeaponEntry = %DefaultEntry


func _ready() -> void:
	_name_label.custom_minimum_size.x = name_width
	for slot: Loadout.Slot in _buttons:
		_buttons[slot].custom_minimum_size.x = (
				weapon_slot_width if slot == Loadout.Slot.WEAPON else slot_width
		)
		_buttons[slot].pressed.connect(_on_slot_pressed.bind(slot))


## Shows [param unit] of [param seat_run] ([param catalog] their content), fallen when
## [param is_fallen]; its slots press only when [param is_interactive]. An empty Weapon slot shows
## the unit's default, focusable and pressable either way, so its tooltip can be reached.
func show_unit(
		unit: UnitInstance,
		seat_run: SeatRun,
		catalog: EffectCatalog.Index,
		is_fallen: bool,
		is_interactive: bool
) -> void:
	unit_id = unit.instance_id
	var title: String = RecruitOfferCard.title_of(unit, catalog)
	if is_fallen:
		_name_label.text = "%s (fallen)" % [title]
	else:
		var max_hp: int = unit.stats(catalog).get_int(CombatValue.Key.HP)
		var hp: int = max_hp if unit.hp == UnitInstance.FULL_HP else unit.hp
		_name_label.text = "%s · HP %d/%d" % [title, hp, max_hp]
	var default_weapon: WeaponDefinition = (
			unit.default_weapon(catalog) if unit.weapon_id.is_empty() else null
	)
	_default_entry.visible = default_weapon != null
	if default_weapon != null:
		_default_entry.show_weapon(default_weapon)
	for slot: Loadout.Slot in _buttons:
		var item_id: String = ItemPlacement.item_in(unit, slot)
		var item: ItemInstance = seat_run.items.get(item_id, null)
		var held: String = "—"
		if item != null:
			held = CombatResultsModel.item_name(catalog.item(item.definition_id), item_id)
		var button: Button = _buttons[slot]
		var is_default: bool = slot == Loadout.Slot.WEAPON and default_weapon != null
		button.text = "" if is_default else "%s: %s" % [SLOT_NAMES[slot], held]
		var can_press: bool = is_interactive or is_default
		button.disabled = not can_press
		button.focus_mode = Control.FOCUS_ALL if can_press else Control.FOCUS_NONE


## Adds [param note] (such as a co-op swap's, [method SwapText.unit_note]) as a second line under
## the name, after [method show_unit]; empty adds nothing.
func set_swap_note(note: String) -> void:
	if note.is_empty():
		return
	_name_label.text += "\n" + note


## The name column's text, a swap's note included, for tests.
func get_name_text() -> String:
	return _name_label.text


## The button of [param slot], for the view and tests.
func get_slot_button(slot: Loadout.Slot) -> Button:
	return _buttons[slot]


## Whether the Weapon slot shows the unit's default, for the view and tests.
func is_showing_default() -> bool:
	return _default_entry.visible


## The Weapon slot's default entry (hidden while a weapon is held), for tests.
func get_default_entry() -> DefaultWeaponEntry:
	return _default_entry


func _on_slot_pressed(slot: Loadout.Slot) -> void:
	slot_pressed.emit(unit_id, slot)
