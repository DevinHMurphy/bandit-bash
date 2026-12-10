# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     victory_recap_stage.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name VictoryRecapStage
extends PanelContainer
## The victory screen's Battle report panel (the Victory board): a [UnitRecapRow] card per unit in
## two columns (the standing ones in roster order, then the fallen), their XP bars filling one
## after another; as a bar reaches a level its card shows it ([signal level_reached]).[br]
## The [VictoryOverlay] drives it: [method begin_fill], then [method step] with playback time each
## frame, [method finish_fill] to skip; [method show_reached] shows every level-up still. The list
## is as tall as its cards up to [member max_height], then scrolls, following a pad's focus;
## [method link_focus] joins its cards to the rewards beside it. Reads no input itself.
##
## @tutorial(UL5 plan): docs/plans/2026-11-19-ul5-victory-sequence.md

## A unit's bar reached [param level]: [param row]'s chip shows it (the overlay pops it and plays
## the level-up's fact).
signal level_reached(row: UnitRecapRow, level: int)

const ROW_SCENE: PackedScene = preload("res://ui/campaign/victory/unit_recap_row.tscn")

## The least height the list keeps when its parent gives it less room; past it the panel runs over
## its parent.[br]
## [b]Units:[/b] base units. [b]0:[/b] the list may shrink to nothing.
@export_range(0.0, 400.0, 1.0) var min_list_height: float = 120.0

## The most height the panel may take, set by the screen that lays it out from room the list can't
## change; the list scrolls past it. INF: its parent's height, which a taller sibling, or the list
## itself, can stretch.[br]
## [b]Units:[/b] base units.
var max_height: float = INF:
	set(value):
		if is_equal_approx(value, max_height):
			return
		max_height = value
		if is_node_ready():
			_queue_fit()

var _model: CombatResultsModel = null

# The row whose bar fills now; -1 when no fill plays.
var _filling: int = -1

@onready var _scroll: ScrollContainer = %Scroll
@onready var _rows: GridContainer = %Rows


func _ready() -> void:
	_rows.minimum_size_changed.connect(_queue_fit)
	var parent: Control = get_parent_control()
	if parent != null:
		parent.resized.connect(_queue_fit)
	_queue_fit()


## Shows a card per unit of [param model], each bar still at the XP it has now, and pulses each
## heal line's heirloom icon once: the report opening is when those heals show.
func show_recap(model: CombatResultsModel) -> void:
	_model = model
	_filling = -1
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for line: CombatResultsModel.XpLine in model.xp_lines + model.fallen_lines:
		var row: UnitRecapRow = ROW_SCENE.instantiate()
		_rows.add_child(row)
		row.show_line(line, model.xp_per_level, _level_ups_of(line.unit_id))
		row.level_reached.connect(_on_row_level_reached.bind(row))
		# The pulse is the heal line's own icon: the battle's heirloom bar sits under the overlay.
		row.pulse_heals()


## Sets every bar back to its XP before the combat and starts the first fill.
func begin_fill() -> void:
	for row: UnitRecapRow in get_rows():
		row.prepare_fill(_model.xp_per_level)
	_filling = _next_bar(-1)


## Plays [param delta] seconds of playback time on the bar filling now, then the next; returns
## whether any fill still plays.
func step(delta: float) -> bool:
	if _filling < 0:
		return false
	var rows: Array[UnitRecapRow] = get_rows()
	if not rows[_filling].get_xp_bar().step(delta):
		_filling = _next_bar(_filling)
	return _filling >= 0


## Ends every fill at once, each bar at the XP its unit has now; the levels still to reach are
## reached, in card order.
func finish_fill() -> void:
	for row: UnitRecapRow in get_rows():
		if row.get_line() != null and row.get_line().award != null:
			row.get_xp_bar().finish()
	_filling = -1


## Whether a fill plays.
func is_filling() -> bool:
	return _filling >= 0


## Shows every card's level-ups still, as after the fills: a sequence that opens on its rewards.
func show_reached() -> void:
	for row: UnitRecapRow in get_rows():
		row.show_reached()


## The cards shown, in order: left to right, then down.
func get_rows() -> Array[UnitRecapRow]:
	var rows: Array[UnitRecapRow] = []
	for child: Node in _rows.get_children():
		if child is UnitRecapRow and not child.is_queued_for_deletion():
			rows.append(child as UnitRecapRow)
	return rows


## The list's scroll, for tests.
func get_scroll() -> ScrollContainer:
	return _scroll


## Links the cards as their grid: up and down by a row, left and right within it; right from a
## card with none right of it goes to [param beside] (the rewards), and [param beside]'s left to
## the first card. Ends stop. [param beside] null: right stops too.
func link_focus(beside: Control) -> void:
	var rows: Array[UnitRecapRow] = get_rows()
	var columns: int = maxi(_rows.columns, 1)
	for i: int in rows.size():
		var row: UnitRecapRow = rows[i]
		var self_path: NodePath = row.get_path_to(row)
		var is_last_in_line: bool = i % columns == columns - 1 or i == rows.size() - 1
		row.focus_neighbor_top = row.get_path_to(rows[i - columns]) if i >= columns else self_path
		row.focus_neighbor_bottom = (
				row.get_path_to(rows[i + columns]) if i + columns < rows.size() else self_path
		)
		row.focus_neighbor_left = row.get_path_to(rows[i - 1]) if i % columns > 0 else self_path
		row.focus_neighbor_right = self_path
		if not is_last_in_line:
			row.focus_neighbor_right = row.get_path_to(rows[i + 1])
		elif beside != null:
			row.focus_neighbor_right = row.get_path_to(beside)
		row.focus_previous = row.get_path_to(rows[maxi(i - 1, 0)])
		row.focus_next = row.get_path_to(rows[mini(i + 1, rows.size() - 1)])
	if beside != null and not rows.is_empty():
		beside.focus_neighbor_left = beside.get_path_to(rows[0])


# This unit's level-ups of the model, in the order reached.
func _level_ups_of(unit_id: String) -> Array[CombatResultsModel.LevelUpLine]:
	var found: Array[CombatResultsModel.LevelUpLine] = []
	for leveled: CombatResultsModel.LevelUpLine in _model.level_up_lines:
		if leveled.unit_id == unit_id:
			found.append(leveled)
	return found


# The first card after index whose bar fills; -1 when none.
func _next_bar(index: int) -> int:
	var rows: Array[UnitRecapRow] = get_rows()
	for i: int in range(index + 1, rows.size()):
		if rows[i].get_line() != null and rows[i].get_line().award != null:
			return i
	return -1


func _queue_fit() -> void:
	_fit_list.call_deferred()


# The list as tall as its cards, up to the room max_height (else the parent) leaves it after the
# heading and the panel's own margins, and never under min_list_height.
func _fit_list() -> void:
	if not is_inside_tree():
		return
	var cards: float = _rows.get_combined_minimum_size().y
	var limit: float = max_height
	var parent: Control = get_parent_control()
	if is_inf(limit) and parent != null and parent.size.y > 0.0:
		limit = parent.size.y
	var room: float = INF
	if not is_inf(limit):
		var chrome: float = get_combined_minimum_size().y - _scroll.custom_minimum_size.y
		room = maxf(limit - chrome, min_list_height)
	_scroll.custom_minimum_size.y = minf(cards, room)


func _on_row_level_reached(level: int, row: UnitRecapRow) -> void:
	level_reached.emit(row, level)
