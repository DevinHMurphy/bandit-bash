# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     detail_extended_rows.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name DetailExtendedRows
extends GridContainer
## The label and value rows a card in the [UnitDetailPanel] adds under its text while Item and
## trait details is Extended (CUnitDetail6Extended, P24 209): "Reach  1 tile", "Uses  2, refilled
## at the start of every battle". It reuses its labels between draws and hides itself with no
## rows. Draws [UnitDetailViewModel.DetailRow]s; holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The theme type of each row's label.
@export var label_type: StringName = &"DetailCardNote"

## The theme type of each row's value.
@export var value_type: StringName = &"DetailCardText"

var _rows: Array[UnitDetailViewModel.DetailRow] = []


## Shows [param rows], two labels each; none hides it.
func show_rows(rows: Array[UnitDetailViewModel.DetailRow]) -> void:
	_rows = rows
	while get_child_count() < rows.size() * 2:
		var label: Label = Label.new()
		var is_value: bool = get_child_count() % 2 == 1
		label.theme_type_variation = value_type if is_value else label_type
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if is_value:
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
	for i: int in get_child_count():
		var label: Label = get_child(i) as Label
		label.visible = i < rows.size() * 2
		if label.visible:
			var row: UnitDetailViewModel.DetailRow = rows[floori(i / 2.0)]
			label.text = row.value if i % 2 == 1 else row.label
	visible = not rows.is_empty()


## The rows as shown, "label: value" each, for tests.
func get_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for row: UnitDetailViewModel.DetailRow in _rows:
		texts.append("%s: %s" % [row.label, row.value])
	return texts
