# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_gear_row.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name UnitGearRow
extends HBoxContainer
## One unit in the [ArmyView]'s Gear tab: its sprite, its name over "HP 41 / 41" and the shared
## [HpBar] (HP alone: Block exists only in battle), or that it fell; then its Weapon, Equipment
## and Pouch as [GearSlotButton]s. An empty Weapon slot shows the unit's default
## ([DefaultWeaponEntry]: greyed, tagged, its tooltip on focus or hover).
##
## Pressing a slot (click, or accept while focused) reports [signal slot_pressed]; the view decides
## what it means. A row shown only to view ([method show_unit] with is_interactive false) has its
## slots disabled; a slot holding an item stays in the focus order, so the view's Compare can reach
## it, and a default stays pressable for its tooltip. It reads no input action itself.

## A slot of the row's unit was pressed.
signal slot_pressed(unit_id: String, slot: Loadout.Slot)

## The slot names, as the row shows them.
const SLOT_NAMES: Dictionary[Loadout.Slot, String] = {
	Loadout.Slot.WEAPON: "Weapon",
	Loadout.Slot.EQUIPMENT: "Equipment",
	Loadout.Slot.POUCH: "Pouch",
}

## The unit sprites by unit type.[br]
## [b]Unset:[/b] no sprite; the name column starts at the row's left.
@export var sprites: UnitSpriteTable = null

## The sprite's width and height.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no sprite.
@export_range(0.0, 64.0, 4.0) var sprite_size: float = 40.0:
	set(value):
		sprite_size = value
		if not is_node_ready():
			return
		_sprite.custom_minimum_size = Vector2(sprite_size, sprite_size)

## The name column's least width, so the slots line up across rows; a long name is cut short.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] as wide as its text.
@export var name_width: float = 168.0:
	set(value):
		name_width = value
		if not is_node_ready():
			return
		_name_column.custom_minimum_size.x = name_width

## Instance id of the unit shown; empty before [method show_unit].
var unit_id: String = ""

# The swap note under the HP, empty for none; kept so get_name_text() reads it with the name.
var _swap_note: String = ""

@onready var _sprite: TextureRect = %Sprite
@onready var _name_column: VBoxContainer = %NameColumn
@onready var _name_label: Label = %NameLabel
@onready var _hp_label: Label = %HpLabel
@onready var _hp_bar: HpBar = %HpBar
@onready var _note_label: Label = %SwapNote
@onready var _buttons: Dictionary[Loadout.Slot, GearSlotButton] = {
	Loadout.Slot.WEAPON: %WeaponSlot,
	Loadout.Slot.EQUIPMENT: %EquipmentSlot,
	Loadout.Slot.POUCH: %PouchSlot,
}


func _ready() -> void:
	_sprite.custom_minimum_size = Vector2(sprite_size, sprite_size)
	_name_column.custom_minimum_size.x = name_width
	for slot: Loadout.Slot in _buttons:
		_buttons[slot].pressed.connect(_on_slot_pressed.bind(slot))


## Shows [param unit] of [param seat_run] ([param catalog] their content), fallen when
## [param is_fallen]; its slots press only when [param is_interactive], and one holding an item
## takes focus either way. An empty Weapon slot shows the unit's default, focusable and pressable
## either way, so its tooltip can be reached.
func show_unit(
		unit: UnitInstance,
		seat_run: SeatRun,
		catalog: EffectCatalog.Index,
		is_fallen: bool,
		is_interactive: bool
) -> void:
	unit_id = unit.instance_id
	_swap_note = ""
	_note_label.visible = false
	var texture: Texture2D = (
			sprites.sprite_for(unit.unit_type_id) if sprites != null else null
	)
	_sprite.texture = texture
	_sprite.visible = sprite_size > 0.0
	var title: String = RecruitOfferCard.title_of(unit, catalog)
	_name_label.text = "%s (fallen)" % [title] if is_fallen else title
	_hp_label.visible = not is_fallen
	_hp_bar.visible = not is_fallen
	if not is_fallen:
		var max_hp: int = unit.stats(catalog).get_int(CombatValue.Key.HP)
		var hp: int = max_hp if unit.hp == UnitInstance.FULL_HP else unit.hp
		_hp_label.text = "HP %d / %d" % [hp, max_hp]
		_hp_bar.show_hp(hp, max_hp)
	var default_weapon: WeaponDefinition = (
			unit.default_weapon(catalog) if unit.weapon_id.is_empty() else null
	)
	for slot: Loadout.Slot in _buttons:
		var button: GearSlotButton = _buttons[slot]
		var is_default: bool = slot == Loadout.Slot.WEAPON and default_weapon != null
		if is_default:
			button.show_default(SLOT_NAMES[slot], default_weapon)
		else:
			_show_held(button, slot, unit, seat_run, catalog)
		var can_press: bool = is_interactive or is_default
		var holds: bool = is_default or not ItemPlacement.item_in(unit, slot).is_empty()
		button.disabled = not can_press
		button.focus_mode = Control.FOCUS_ALL if can_press or holds else Control.FOCUS_NONE


## Adds [param note] (such as a co-op swap's, [method SwapText.unit_note]) as a line under the
## HP, after [method show_unit]; empty adds nothing.
func set_swap_note(note: String) -> void:
	if note.is_empty():
		return
	_swap_note = note
	_note_label.text = note
	_note_label.visible = true


## The name column's words: the name, then the HP and any swap note, one line each.
func get_name_text() -> String:
	var lines: PackedStringArray = [_name_label.text]
	if _hp_label.visible:
		lines.append(_hp_label.text)
	if not _swap_note.is_empty():
		lines.append(_swap_note)
	return "\n".join(lines)


## The button of [param slot], for the view and tests.
func get_slot_button(slot: Loadout.Slot) -> GearSlotButton:
	return _buttons[slot]


## Whether the Weapon slot shows the unit's default, for the view and tests.
func is_showing_default() -> bool:
	return _buttons[Loadout.Slot.WEAPON].is_showing_default()


## The Weapon slot's default entry (hidden while a weapon is held), for tests.
func get_default_entry() -> DefaultWeaponEntry:
	return _buttons[Loadout.Slot.WEAPON].get_default_entry()


## The unit's [HpBar], hidden for a fallen unit, for tests.
func get_hp_bar() -> HpBar:
	return _hp_bar


# The item unit holds in slot, named, with its icon: none for a trinket or Pouch item, so the
# placeholder mark stands in until the art pass gives them their own.
func _show_held(
		button: GearSlotButton,
		slot: Loadout.Slot,
		unit: UnitInstance,
		seat_run: SeatRun,
		catalog: EffectCatalog.Index
) -> void:
	var item_id: String = ItemPlacement.item_in(unit, slot)
	var item: ItemInstance = seat_run.items.get(item_id, null)
	if item == null:
		button.show_item(SLOT_NAMES[slot], "", null)
		return
	var definition: ItemDefinition = catalog.item(item.definition_id)
	var icon: Texture2D = null if definition == null else definition.icon
	# ASSUMPTION: (P24 333) trinkets and Pouch items draw the placeholder mark until art.
	if definition is TrinketDefinition or definition is ConsumableDefinition:
		icon = null
	button.show_item(SLOT_NAMES[slot], CombatResultsModel.item_name(definition, item_id), icon)


func _on_slot_pressed(slot: Loadout.Slot) -> void:
	slot_pressed.emit(unit_id, slot)
