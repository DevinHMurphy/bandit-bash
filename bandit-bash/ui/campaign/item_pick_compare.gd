# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     item_pick_compare.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ItemPickCompare
extends Control
## The item pick's Compare, over its cards: one offer against what a unit holds now, the units it
## can go on as [CompareUnitChip]s (each living unit the rules let equip it), a weapon on the
## shared [WeaponCompare] and anything else on [ItemComparison], as the Armory compares; then Take
## and Back. compare_item moves Compare to the next unit, a click on a chip to that one. It only
## asks: the picker goes on from [signal take_chosen] or [signal closed].
##
## @tutorial(UI redesign): docs/plans/2026-12-03-ui-redesign.md

# ============================================================
# INPUT MAP SETUP (named actions in project.godot; built-in ui_* actions through the GUI):
#   "compare_item"         -> C; pad X [Square]   (read in _input while shown: the next unit)
#   "ui_left" / "ui_right" -> Left / Right arrows; d-pad, left stick   (along the chips, then
#                             between Take and Back; the ends stop)
#   "ui_up" / "ui_down"    -> Up / Down arrows; d-pad, left stick      (between the chips and the
#                             buttons)
#   "ui_accept"            -> Enter, Space; pad A [Cross]   (press the focused chip or button)
#   "ui_cancel"            -> Esc; pad B [Circle]   (read in _input while shown: closes it, taken
#                             first so the picker's Back doesn't also run)
#   Mouse: clicks on the chips and buttons; the backdrop takes clicks outside the panel.
# ============================================================

## The player chose to take the offer compared.
signal take_chosen()

## The player closed Compare without taking.
signal closed()

## The action that moves Compare to the next unit (P24 389).
const COMPARE_ACTION: StringName = &"compare_item"

const _CHIP_SCENE: PackedScene = preload("res://ui/campaign/compare_unit_chip.tscn")

## The heading: [code]%s[/code] the offer's name.
@export var title_format: String = "Compare %s"

## Said in place of the table when no living unit can take the offer.
@export var no_user_text: String = "No unit can wield it."

## How dark the backdrop over the cards is.[br]
## [b]0.0:[/b] no dimming; [b]1.0:[/b] the cards hidden. 0.6 matches the [PlacementPanel]'s.
@export_range(0.0, 1.0, 0.05) var backdrop_alpha: float = 0.6

var _seat_run: SeatRun = null
var _definition: ItemDefinition = null
var _definition_id: String = ""
var _catalog: EffectCatalog.Index = null
var _ids: InstanceIdAllocator = null
var _unit_id: String = ""

@onready var _backdrop: ColorRect = %Backdrop
@onready var _title_label: Label = %Title
@onready var _chips: HBoxContainer = %Chips
@onready var _note_label: Label = %Note
@onready var _weapon_compare: WeaponCompare = %WeaponCompare
@onready var _comparison: ItemComparison = %ItemComparison
@onready var _take_button: Button = %TakeButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_backdrop.color = UiTokens.with_alpha(UiTokens.BG, backdrop_alpha)
	visible = false
	_take_button.pressed.connect(_on_take_button_pressed)
	_back_button.pressed.connect(close)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed(COMPARE_ACTION):
		get_viewport().set_input_as_handled()
		cycle_unit()


## Opens on the offer of [param definition] (content id [param definition_id]) for
## [param seat_run]'s army, read from [param catalog] and named through [param ids], compared on
## the unit compared last while it can take it, else the first that can; Take takes focus.
func open(
		seat_run: SeatRun,
		definition: ItemDefinition,
		definition_id: String,
		catalog: EffectCatalog.Index,
		ids: InstanceIdAllocator,
) -> void:
	_seat_run = seat_run
	_definition = definition
	_definition_id = definition_id
	_catalog = catalog
	_ids = ids
	_title_label.text = title_format % [CombatResultsModel.item_name(definition, definition_id)]
	visible = true
	_show_chips()
	_show_comparison()
	_link_focus()
	_take_button.grab_focus()


## Hides it and says so ([signal closed]); nothing while hidden.
func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


## Compares on [param unit_id], when the offer can go on it.
func choose_unit(unit_id: String) -> void:
	if not _usable_units().has(unit_id):
		return
	_unit_id = unit_id
	_mark_chips()
	_show_comparison()


## Moves Compare to the next unit that can take the offer, wrapping; nothing with one or none.
func cycle_unit() -> void:
	var usable: PackedStringArray = _usable_units()
	if usable.size() < 2:
		return
	choose_unit(usable[(usable.find(_unit_id) + 1) % usable.size()])


## The unit compared on; empty when none can take the offer.
func get_compared_unit() -> String:
	return _unit_id


## The chips, in roster order.
func get_chips() -> Array[CompareUnitChip]:
	var chips: Array[CompareUnitChip] = []
	for child: Node in _chips.get_children():
		if child is CompareUnitChip and not child.is_queued_for_deletion():
			chips.append(child as CompareUnitChip)
	return chips


## The weapon table, shown for a weapon.
func get_weapon_compare() -> WeaponCompare:
	return _weapon_compare


## The kind-and-effects table, shown for anything but a weapon.
func get_comparison() -> ItemComparison:
	return _comparison


## Take, for the picker and tests.
func get_take_button() -> Button:
	return _take_button


## Back, for tests.
func get_back_button() -> Button:
	return _back_button


## The heading, for tests.
func get_title() -> String:
	return _title_label.text


## The note shown with no unit to compare on; empty while hidden.
func get_note() -> String:
	return _note_label.text if _note_label.visible else ""


# Each living unit the rules let take the offer, in roster order.
func _usable_units() -> PackedStringArray:
	var usable: PackedStringArray = []
	if _seat_run == null or _definition == null:
		return usable
	# ASSUMPTION: (P24 441) the Armory's chips (P24 384): each unit the offer can go on.
	for unit: UnitInstance in _seat_run.army:
		if ItemPlacement.equip_problem(
				_seat_run, unit.instance_id, _definition, _catalog
		).is_empty():
			usable.append(unit.instance_id)
	return usable


func _show_chips() -> void:
	for child: Node in _chips.get_children():
		_chips.remove_child(child)
		child.queue_free()
	var usable: PackedStringArray = _usable_units()
	for unit_id: String in usable:
		var unit: UnitInstance = _seat_run.unit(unit_id)
		var chip: CompareUnitChip = _CHIP_SCENE.instantiate()
		_chips.add_child(chip)
		chip.show_unit(unit_id, unit.unit_type_id, CombatResultsModel.unit_name(
				_ids, _seat_run, unit_id, _catalog
		))
		chip.pressed.connect(choose_unit.bind(unit_id))
	if not usable.has(_unit_id):
		_unit_id = "" if usable.is_empty() else usable[0]
	_chips.visible = not usable.is_empty()
	_mark_chips()


func _mark_chips() -> void:
	for chip: CompareUnitChip in get_chips():
		chip.set_chosen(chip.unit_id == _unit_id)


# The offer against what the compared unit holds, or the default it would cover.
func _show_comparison() -> void:
	_weapon_compare.visible = false
	_comparison.visible = false
	_note_label.text = no_user_text
	_note_label.visible = _unit_id.is_empty()
	if _unit_id.is_empty():
		return
	var held: ItemInstance = Armory.replaced_item(_seat_run, _unit_id, _definition)
	var covered: WeaponDefinition = ArmoryModel.covered_default(
			_seat_run, _unit_id, _definition, _catalog
	)
	var before: String = ArmoryModel.before_name(held, covered, _catalog)
	var after: String = CombatResultsModel.item_name(_definition, _definition_id)
	# ASSUMPTION: (P24 381) WeaponCompare takes weapons; ItemComparison everything else.
	if _definition is WeaponDefinition:
		var held_weapon: WeaponDefinition = covered
		if held != null:
			held_weapon = _catalog.item(held.definition_id) as WeaponDefinition
		_weapon_compare.visible = true
		_weapon_compare.show_rows(
				WeaponCompareModel.NONE if before == ArmoryModel.NONE else before,
				after,
				WeaponCompareModel.rows(held_weapon, held, _definition as WeaponDefinition)
		)
		return
	_comparison.visible = true
	_comparison.show_comparison(
			before, after, ArmoryModel.comparison_rows(held, _definition, _catalog, covered)
	)


# The chips are one row over Take and Back; each row's ends stop.
func _link_focus() -> void:
	var chips: Array[Control] = []
	for chip: CompareUnitChip in get_chips():
		chips.append(chip)
	var buttons: Array[Control] = [_take_button, _back_button]
	_link_row(chips, _take_button)
	_link_row(buttons, null)
	for button: Control in buttons:
		var above: Control = button if chips.is_empty() else chips[0]
		button.focus_neighbor_top = button.get_path_to(above)


func _link_row(row: Array[Control], below: Control) -> void:
	for i: int in row.size():
		var control: Control = row[i]
		control.focus_neighbor_left = control.get_path_to(row[maxi(i - 1, 0)])
		control.focus_neighbor_right = control.get_path_to(row[mini(i + 1, row.size() - 1)])
		control.focus_neighbor_top = control.get_path_to(control)
		control.focus_neighbor_bottom = control.get_path_to(control if below == null else below)
		control.focus_previous = control.focus_neighbor_left
		control.focus_next = control.focus_neighbor_right


func _on_take_button_pressed() -> void:
	visible = false
	take_chosen.emit()
