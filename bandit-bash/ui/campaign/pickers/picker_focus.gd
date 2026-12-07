# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     picker_focus.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name PickerFocus
extends RefCounted
## The pickers' focus order for keyboard and pad ([UnitPicker], [WeaponPicker]): their rows as a
## grid of [code]columns[/code], read row by row, with one control below it (Back). Left and right
## step along a line and stop at its ends; up and down step to the nearest pickable row in the
## line above or below, skipping lines with none; down from the last line reaches the control
## below, and up from it the last line's first pickable row. Greyed rows are never stops. Tab and
## Shift+Tab follow the same order. Static only; holds no state.


## Links [param rows] (in reading order, a grid of [param columns]) and [param below] (null:
## none) as the class doc says. Rows that can't take focus ([constant Control.FOCUS_NONE]) are
## skipped.
static func link_grid(rows: Array[Control], columns: int, below: Control) -> void:
	var width: int = maxi(columns, 1)
	var lines: Array[Array] = []
	for index: int in rows.size():
		if index % width == 0:
			lines.append([])
		var cell: Control = rows[index] if _is_stop(rows[index]) else null
		lines[lines.size() - 1].append(cell)
	var order: Array[Control] = []
	for line_index: int in lines.size():
		var line: Array = lines[line_index]
		for column: int in line.size():
			var cell: Control = line[column]
			if cell == null:
				continue
			order.append(cell)
			var self_path: NodePath = cell.get_path_to(cell)
			var left: Control = _along(line, column, -1)
			var right: Control = _along(line, column, 1)
			var up: Control = _across(lines, line_index, column, -1)
			var down: Control = _across(lines, line_index, column, 1)
			if down == null and _is_stop(below):
				down = below
			cell.focus_neighbor_left = cell.get_path_to(left) if left != null else self_path
			cell.focus_neighbor_right = cell.get_path_to(right) if right != null else self_path
			cell.focus_neighbor_top = cell.get_path_to(up) if up != null else self_path
			cell.focus_neighbor_bottom = cell.get_path_to(down) if down != null else self_path
	if _is_stop(below):
		var self_path: NodePath = below.get_path_to(below)
		var last: Control = null
		for line_index: int in range(lines.size() - 1, -1, -1):
			last = _along(lines[line_index], -1, 1)
			if last != null:
				break
		below.focus_neighbor_top = below.get_path_to(last) if last != null else self_path
		below.focus_neighbor_bottom = self_path
		below.focus_neighbor_left = self_path
		below.focus_neighbor_right = self_path
		order.append(below)
	for index: int in order.size():
		var control: Control = order[index]
		control.focus_previous = control.get_path_to(order[maxi(index - 1, 0)])
		control.focus_next = control.get_path_to(order[mini(index + 1, order.size() - 1)])


# Whether control can be a focus stop.
static func _is_stop(control: Control) -> bool:
	return control != null and control.focus_mode != Control.FOCUS_NONE


# The nearest stop in line from column, stepping by step; null past the line's end.
static func _along(line: Array, column: int, step: int) -> Control:
	var at: int = column + step
	while at >= 0 and at < line.size():
		if line[at] != null:
			return line[at]
		at += step
	return null


# The stop nearest column in the first line from line_index, stepping by step, that holds one;
# null when none does.
static func _across(lines: Array[Array], line_index: int, column: int, step: int) -> Control:
	var at: int = line_index + step
	while at >= 0 and at < lines.size():
		var line: Array = lines[at]
		var best: Control = null
		var best_gap: int = 0
		for other: int in line.size():
			if line[other] == null:
				continue
			var gap: int = absi(other - column)
			if best == null or gap < best_gap:
				best = line[other]
				best_gap = gap
		if best != null:
			return best
		at += step
	return null
