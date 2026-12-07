# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_picker.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name UnitPicker
extends VBoxContainer
## "Pick a unit", shared by every screen that asks for one (events, rewards, the Camp, the
## starting heirloom): one [UnitPickRow] per [UnitPickEntry], in [member columns] columns, then
## Back. A unit that can't be picked is greyed with its reason and is no focus stop. Keyboard and
## pad move by [PickerFocus]'s grid; accept or a click on a row picks it ([signal unit_picked]),
## on Back cancels ([signal cancelled]). It asks no question and reads no input action: the screen
## shows the question above it and maps its own Back key (ui_cancel) to [method cancel].
##
## @tutorial(UI redesign plan, open-questions 13): docs/plans/2026-12-03-ui-redesign.md

## The player picked the unit [param unit_id].
signal unit_picked(unit_id: String)

## The player pressed Back, or the screen called [method cancel].
signal cancelled()

const ROW_SCENE: PackedScene = preload("res://ui/campaign/pickers/unit_pick_row.tscn")

## How many rows sit side by side: 1 lists the units in a column; 2 is the army grid of 4 to 8.
@export_range(1, 4, 1) var columns: int = 1:
	set(value):
		columns = value
		if not is_node_ready():
			return
		_grid.columns = columns

## Whether Back shows under the rows. [b]Off:[/b] the screen offers its own way back.
@export var shows_back: bool = true:
	set(value):
		shows_back = value
		if not is_node_ready():
			return
		_back_button.visible = shows_back

@onready var _grid: GridContainer = %Rows
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_grid.columns = columns
	_back_button.visible = shows_back
	_back_button.pressed.connect(cancel)


## Lists [param entries] in order, linking focus; focuses the first pickable row (else Back) when
## the picker shows.
func show_units(entries: Array[UnitPickEntry]) -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for entry: UnitPickEntry in entries:
		var row: UnitPickRow = ROW_SCENE.instantiate()
		_grid.add_child(row)
		row.show_entry(entry)
		row.pressed.connect(_on_row_pressed.bind(entry.id))
	var rows: Array[Control] = []
	rows.assign(get_rows())
	PickerFocus.link_grid(rows, columns, _back_button if shows_back else null)
	if is_visible_in_tree():
		focus_first()


## The rows shown, in order.
func get_rows() -> Array[UnitPickRow]:
	var rows: Array[UnitPickRow] = []
	for child: Node in _grid.get_children():
		if child is UnitPickRow and not child.is_queued_for_deletion():
			rows.append(child as UnitPickRow)
	return rows


## The row of [param unit_id]; null when it isn't listed.
func row_for(unit_id: String) -> UnitPickRow:
	for row: UnitPickRow in get_rows():
		if row.entry != null and row.entry.id == unit_id:
			return row
	return null


## The Back button.
func get_back_button() -> Button:
	return _back_button


## Focuses the first pickable row, else Back; returns whether one took it.
func focus_first() -> bool:
	for row: UnitPickRow in get_rows():
		if not row.disabled:
			row.grab_focus()
			return true
	if _back_button.is_visible_in_tree():
		_back_button.grab_focus()
		return true
	return false


## Backs out, as Back does.
func cancel() -> void:
	cancelled.emit()


func _on_row_pressed(unit_id: String) -> void:
	unit_picked.emit(unit_id)
