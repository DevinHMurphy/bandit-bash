# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_stat_line.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name CommanderStatLine
extends GridContainer
## A unit type's stats in one row, each name over its value: HP / MGT / SPD / DEF / RES / MOV /
## CON on the commander select ([CommanderSelectModel.STAT_ORDER]). Shows what it is given and
## holds no rules. Reads no input action.


## Shows each of [param names] over its value in [param values], in order; a name with no value
## shows 0.
func show_stats(names: PackedStringArray, values: PackedInt32Array) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	columns = maxi(names.size(), 1)
	for stat_name: String in names:
		var name_label: Label = Label.new()
		name_label.theme_type_variation = &"MutedLabel"
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.text = stat_name
		add_child(name_label)
	for i: int in names.size():
		var value_label: Label = Label.new()
		value_label.theme_type_variation = &"BodyLabel"
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value_label.text = str(values[i] if i < values.size() else 0)
		add_child(value_label)


## The value shown under [param stat_name], as text; empty when it isn't shown.
func get_value_text(stat_name: String) -> String:
	var count: int = columns
	var labels: Array[Node] = get_children()
	for i: int in mini(count, labels.size()):
		if (labels[i] as Label).text == stat_name and i + count < labels.size():
			return (labels[i + count] as Label).text
	return ""
