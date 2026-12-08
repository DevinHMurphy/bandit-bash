# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     team_list.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name TeamList
extends VBoxContainer
## A co-op run's teammates, one [TeammateRow] per seat but the viewer's, in seat order, each with
## their gold, army, units and heirlooms as the run saved them and the screen's note. Shared by
## the [TeamPanel] overlay and the [ArmyView]'s Team tab, which put it over their own way out.
## Reading only. Reports a row's heirlooms taking and giving back focus
## ([signal heirlooms_opened], [signal heirlooms_closed]) for the hints. Reads no input action
## itself; the rows read theirs.

## Focus moved onto a row's heirlooms.
signal heirlooms_opened()

## Focus left a row's heirlooms, back to its button.
signal heirlooms_closed()

const ROW_SCENE: PackedScene = preload("res://ui/campaign/teammate_row.tscn")

var _session: CampaignSession = null
var _seat: int = CampaignData.HOST_SEAT
var _notes: Dictionary[int, String] = {}


## Lists every teammate of seat [param seat] in [param session]'s run, [param notes] (by seat)
## under their heirlooms.
func show_team(
		session: CampaignSession, seat: int, notes: Dictionary[int, String] = {}
) -> void:
	_session = session
	_seat = seat
	_notes = notes.duplicate()
	refresh()


## Shows the run as saved again, [param notes] (by seat) replacing the rows' notes when given,
## keeping focus on the same row. Does nothing before [method show_team].
func refresh(notes: Dictionary[int, String] = {}) -> void:
	if _session == null or _session.run == null:
		return
	if not notes.is_empty():
		_notes = notes.duplicate()
	var focused: int = focused_row()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	for seat: int in _session.seats:
		if seat == _seat:
			continue
		var row: TeammateRow = ROW_SCENE.instantiate()
		add_child(row)
		var note: String = _notes.get(seat, "")
		row.show_seat(_session.run, seat, catalog, note)
		row.heirlooms_opened.connect(_on_row_heirlooms_opened)
		row.heirlooms_closed.connect(_on_row_heirlooms_closed)
	var rows: Array[TeammateRow] = get_rows()
	if focused >= 0 and focused < rows.size():
		rows[focused].get_name_button().grab_focus()


## Each teammate's row, in seat order.
func get_rows() -> Array[TeammateRow]:
	var found: Array[TeammateRow] = []
	for child: Node in get_children():
		if child is TeammateRow and not child.is_queued_for_deletion():
			found.append(child as TeammateRow)
	return found


## The index of the row whose button has focus; -1 for none.
func focused_row() -> int:
	var rows: Array[TeammateRow] = get_rows()
	for i: int in rows.size():
		if rows[i].get_name_button().has_focus():
			return i
	return -1


## Links the rows' buttons and [param last] as one column: up and down, the ends stop; left and
## right stay. Returns the column, rows first.
func link_column(last: Control) -> Array[Control]:
	var column: Array[Control] = []
	for row: TeammateRow in get_rows():
		column.append(row.get_name_button())
	if last != null:
		column.append(last)
	for i: int in column.size():
		var control: Control = column[i]
		var self_path: NodePath = control.get_path_to(control)
		control.focus_neighbor_top = control.get_path_to(column[maxi(i - 1, 0)])
		control.focus_neighbor_bottom = control.get_path_to(
				column[mini(i + 1, column.size() - 1)]
		)
		control.focus_neighbor_left = self_path
		control.focus_neighbor_right = self_path
	return column


func _on_row_heirlooms_opened() -> void:
	heirlooms_opened.emit()


func _on_row_heirlooms_closed() -> void:
	heirlooms_closed.emit()
