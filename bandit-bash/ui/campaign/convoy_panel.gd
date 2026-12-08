# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     convoy_panel.gd
# Author:
# Created:  November 19, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name ConvoyPanel
extends PanelContainer
## The convoy in the [ArmyView]'s Gear tab: "Convoy" and how full it is (N / the seat's max army
## size), then a [ConvoyItemRow] per item with a Scrap button showing the gold it gives at the
## seat's rate ([method ItemPlacement.held_scrap_value]; items.md, Scrapping: one step, showing
## the gold). While re-gearing, each item can be picked up too, and "Put it in the convoy" takes
## the item being moved.
##
## Presses are reported ([signal item_pressed], [signal scrap_pressed],
## [signal to_convoy_pressed]); the view decides what they mean. Every Scrap button is always
## live, as scrapping is allowed anywhere. It reads no input action itself.

## A convoy item was pressed (re-gearing only).
signal item_pressed(item_id: String)

## A convoy item's Scrap button was pressed.
signal scrap_pressed(item_id: String)

## "Put it in the convoy" was pressed (re-gearing, while an item is being moved).
signal to_convoy_pressed()

const ROW_SCENE: PackedScene = preload("res://ui/campaign/convoy_item_row.tscn")

@onready var _count_label: Label = %ConvoyCount
@onready var _to_convoy_button: Button = %ToConvoyButton
@onready var _rows: VBoxContainer = %Rows
@onready var _empty_label: Label = %EmptyLabel


func _ready() -> void:
	_to_convoy_button.pressed.connect(_on_to_convoy_button_pressed)


## Shows [param seat_run]'s convoy ([param catalog] its content); its items pick up when
## [param can_move], and "Put it in the convoy" shows while [param is_carrying].
func show_convoy(
		seat_run: SeatRun, catalog: EffectCatalog.Index, can_move: bool, is_carrying: bool
) -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_count_label.text = "%d / %d" % [
		seat_run.convoy.size(), ItemPlacement.convoy_capacity(seat_run, catalog),
	]
	_to_convoy_button.visible = can_move and is_carrying
	_empty_label.visible = seat_run.convoy.is_empty()
	for item_id: String in seat_run.convoy:
		var item: ItemInstance = seat_run.items[item_id]
		var definition: ItemDefinition = catalog.item(item.definition_id)
		var icon: Texture2D = null if definition == null else definition.icon
		# Trinkets and Pouch items draw the placeholder mark until the art pass gives them theirs.
		if definition is TrinketDefinition or definition is ConsumableDefinition:
			icon = null
		var row: ConvoyItemRow = ROW_SCENE.instantiate()
		_rows.add_child(row)
		row.show_item(
				item_id, CombatResultsModel.item_name(definition, item_id), icon,
				ItemPlacement.held_scrap_value(item, catalog, seat_run), can_move
		)
		row.item_pressed.connect(_on_item_pressed)
		row.scrap_pressed.connect(_on_scrap_pressed)


## The convoy line in words, such as [code]Convoy 2 / 4[/code], for tests.
func get_title_text() -> String:
	return "Convoy %s" % [_count_label.text]


## Each item's row, in convoy order.
func get_rows() -> Array[ConvoyItemRow]:
	var found: Array[ConvoyItemRow] = []
	for child: Node in _rows.get_children():
		if child is ConvoyItemRow and not child.is_queued_for_deletion():
			found.append(child as ConvoyItemRow)
	return found


## Each item's button, in convoy order, for the view and tests.
func get_item_buttons() -> Array[Button]:
	var found: Array[Button] = []
	for row: ConvoyItemRow in get_rows():
		found.append(row.get_item_button())
	return found


## Each item's Scrap button, in convoy order, for the view and tests.
func get_scrap_buttons() -> Array[Button]:
	var found: Array[Button] = []
	for row: ConvoyItemRow in get_rows():
		found.append(row.get_scrap_button())
	return found


## "Put it in the convoy", for the view and tests.
func get_to_convoy_button() -> Button:
	return _to_convoy_button


func _on_item_pressed(item_id: String) -> void:
	item_pressed.emit(item_id)


func _on_scrap_pressed(item_id: String) -> void:
	scrap_pressed.emit(item_id)


func _on_to_convoy_button_pressed() -> void:
	to_convoy_pressed.emit()
