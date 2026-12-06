# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     turn_track_cell.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name TurnTrackCell
extends VBoxContainer
## One turn of the [TurnTrack]: its mark (PAR, END or ☾) over a box that reads past, now, past
## par or the darkness by its fill as well as its colour, a PAR or END cell with an edge on its
## right. Draws a [HudViewModel.TrackCell]; holds no rules. The mark never widens the cell: it
## may run past it, as PAR does over a narrow cell.

## Each state's box type and number type, in [code]battle_theme.tres[/code].
const STATE_TYPES: Dictionary[HudViewModel.TrackCell.State, Array] = {
	HudViewModel.TrackCell.State.FUTURE: [&"TrackCellFuture", &"TrackNumberFuture"],
	HudViewModel.TrackCell.State.PAST: [&"TrackCellPast", &"TrackNumberPast"],
	HudViewModel.TrackCell.State.PAST_PAR: [&"TrackCellPastPar", &"TrackNumberPastPar"],
	HudViewModel.TrackCell.State.DARK: [&"TrackCellDark", &"TrackNumberDark"],
	HudViewModel.TrackCell.State.NOW: [&"TrackCellNow", &"TrackNumberNow"],
	HudViewModel.TrackCell.State.NOW_OVER: [&"TrackCellNowOver", &"TrackNumberNow"],
}

## The mark's text over a par cell.
@export var par_text: String = "PAR"

## The mark's text over a held map's last turn.
@export var end_text: String = "END"

var _cell: HudViewModel.TrackCell = null

@onready var _mark_text: Label = %MarkText
@onready var _moon: TextureRect = %Moon
@onready var _box: PanelContainer = %Box
@onready var _number: Label = %Number
@onready var _par_edge: Panel = %ParEdge
@onready var _end_edge: Panel = %EndEdge


## Shows [param cell].
func show_cell(cell: HudViewModel.TrackCell) -> void:
	_cell = cell
	if cell == null:
		return
	var types: Array = STATE_TYPES[cell.state]
	_box.theme_type_variation = types[0]
	_number.theme_type_variation = types[1]
	_number.text = str(cell.turn) if cell.is_numbered else ""
	var mark: HudViewModel.TrackCell.Mark = cell.mark
	_mark_text.visible = (
			mark == HudViewModel.TrackCell.Mark.PAR or mark == HudViewModel.TrackCell.Mark.END
	)
	_mark_text.text = end_text if mark == HudViewModel.TrackCell.Mark.END else par_text
	_mark_text.theme_type_variation = (
			&"TrackMarkEnd" if mark == HudViewModel.TrackCell.Mark.END else &"TrackMarkPar"
	)
	_moon.visible = mark == HudViewModel.TrackCell.Mark.MOON
	_par_edge.visible = mark == HudViewModel.TrackCell.Mark.PAR
	_end_edge.visible = mark == HudViewModel.TrackCell.Mark.END


## The cell shown; null before [method show_cell].
func get_cell() -> HudViewModel.TrackCell:
	return _cell


## The number shown; empty on an unnumbered cell.
func get_number() -> String:
	return _number.text


## The mark shown: [member par_text], [member end_text], "☾" or empty.
func get_mark() -> String:
	if _moon.visible:
		return "☾"
	return _mark_text.text if _mark_text.visible else ""


## The box's theme type now, which names its state.
func get_box_type() -> StringName:
	return _box.theme_type_variation
