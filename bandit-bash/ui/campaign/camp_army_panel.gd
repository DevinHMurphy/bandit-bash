# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     camp_army_panel.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name CampArmyPanel
extends PanelContainer
## The Camp's "Your army" panel (the Camp board): one [CampUnitCard] per living unit of the seat,
## in [member columns] columns, each with its HP on the shared [HpBar]. While the Camp screen
## weighs the Feast ([method show_feast_preview]) every card shows what the Feast would heal
## ([method Camp.heal_amount]) and the heading says so. Shows only; reads no input.

## The heading's note while the Feast's heal shows.
const FEAST_PREVIEW_TEXT: String = "Feast preview"

## The card each unit is shown on.
const CARD_SCENE: PackedScene = preload("res://ui/campaign/camp_unit_card.tscn")

## How many cards sit side by side: 4 lays an army of 8 in two rows, as the board's four do.
@export_range(1, 8, 1) var columns: int = 4:
	set(value):
		columns = value
		if not is_node_ready():
			return
		_grid.columns = columns

@onready var _title_label: Label = %ArmyTitle
@onready var _preview_label: Label = %PreviewNote
@onready var _grid: GridContainer = %Cards


func _ready() -> void:
	_grid.columns = columns
	_title_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.TEXT))
	_preview_label.text = FEAST_PREVIEW_TEXT
	_preview_label.visible = false


## Shows [param seat_run]'s living units from [param catalog], named through [param ids].
func show_army(
		seat_run: SeatRun, catalog: EffectCatalog.Index, ids: InstanceIdAllocator
) -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	if seat_run == null:
		return
	for unit: UnitInstance in seat_run.army:
		var card: CampUnitCard = CARD_SCENE.instantiate()
		_grid.add_child(card)
		var max_hp: int = EventOutcome.max_hp(unit, catalog)
		card.show_unit(
				unit.instance_id, unit.unit_type_id,
				CombatResultsModel.unit_name(ids, seat_run, unit.instance_id, catalog),
				EventOutcome.current_hp(unit, max_hp), max_hp,
				Camp.heal_amount(seat_run, unit, catalog)
		)
	show_feast_preview(_preview_label.visible)


## Shows every card's Feast heal, and the heading's note, while [param is_shown].
func show_feast_preview(is_shown: bool) -> void:
	_preview_label.visible = is_shown
	for card: CampUnitCard in get_cards():
		card.show_gain(is_shown)


## Whether the Feast's heal shows, for tests.
func is_feast_preview_shown() -> bool:
	return _preview_label.visible


## The cards shown, in roster order.
func get_cards() -> Array[CampUnitCard]:
	var cards: Array[CampUnitCard] = []
	for child: Node in _grid.get_children():
		if child is CampUnitCard and not child.is_queued_for_deletion():
			cards.append(child as CampUnitCard)
	return cards
