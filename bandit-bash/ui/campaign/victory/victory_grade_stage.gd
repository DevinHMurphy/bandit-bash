# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     victory_grade_stage.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name VictoryGradeStage
extends PanelContainer
## The victory screen's Grades panel (the Victory board): the combat's two grades (under par, no
## losses), each earned or not with the gold it added; the combat's own gold; flat extra gold when
## there is any; then the total as already collected, with the gold held now (ui-lift.md,
## decision 4: gold is no reward row). Read from [CombatResultsModel]; nothing to choose, so it
## takes no focus. The overlay lands its rows and counts the total up ([method get_landing]).
##
## @tutorial(UL5 plan): docs/plans/2026-11-19-ul5-victory-sequence.md

const ROW_SCENE: PackedScene = preload("res://ui/campaign/victory/grade_row.tscn")

## The total beside "Collected": the gold collected.
const TOTAL_FORMAT: String = "%d gold"

var _gold: int = 0

@onready var _rows: VBoxContainer = %Rows
@onready var _total_label: Label = %Total
@onready var _held_label: Label = %Held


## Shows [param model]'s grades and gold.
func show_grades(model: CombatResultsModel) -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var grades: CombatGrades = model.grades
	_add_row("Under par", grades.is_under_par, grades.bonus_per_grade)
	_add_row("No losses", grades.is_without_losses, grades.bonus_per_grade)
	_add_gold_row("Combat gold", "%d gold" % [grades.base_gold])
	if grades.extra_gold > 0:
		_add_gold_row("Extra gold", "+%d gold" % [grades.extra_gold])
	_gold = grades.gold
	show_total(float(_gold))
	_held_label.text = "You now hold %d gold." % [model.gold_held]


## Shows the total line at [param gold], rounded: the overlay counts it up as the rows land.
func show_total(gold: float) -> void:
	_total_label.text = TOTAL_FORMAT % [roundi(gold)]


## The gold collected, as [method show_grades] last showed it.
func get_gold() -> int:
	return _gold


## The rows shown, in order, then the total line: what lands as the stage opens.
func get_landing() -> Array[Control]:
	var landing: Array[Control] = []
	for child: Node in _rows.get_children():
		if child is GradeRow and not child.is_queued_for_deletion():
			landing.append(child as Control)
	landing.append(_total_label)
	return landing


## Each row's text, in order, then the total, for tests.
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	for child: Node in _rows.get_children():
		if child is GradeRow and not child.is_queued_for_deletion():
			lines.append((child as GradeRow).get_text())
	lines.append(_total_label.text)
	return lines


func _add_row(grade: String, is_earned: bool, bonus: int) -> void:
	var row: GradeRow = ROW_SCENE.instantiate()
	_rows.add_child(row)
	row.show_row(grade, "Earned: +%d gold" % [bonus] if is_earned else "Not earned", is_earned)


func _add_gold_row(label: String, value: String) -> void:
	var row: GradeRow = ROW_SCENE.instantiate()
	_rows.add_child(row)
	row.show_row(label, value)
