# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     breakdown_group.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name BreakdownGroup
extends VBoxContainer
## One damage stage in a breakdown step (Attack, Mitigation, Critical, Multipliers, Absorption):
## its name and total on one line, then each source and its value, indented, as the game's
## [ValueBreakdown] lines list them. Source lines are labels made here, typed from the theme,
## reused as the group changes. It holds no rules: [method show_group] takes a
## [ForecastViewModel.StageGroup].
##
## @tutorial(UR18): docs/plans/2026-12-03-ui-redesign.md

## The source names' and values' label types ([code]battle_theme.tres[/code]).
const SOURCE_TYPE: StringName = &"ForecastStageSource"

## As [constant SOURCE_TYPE], for a source's value.
const SOURCE_VALUE_TYPE: StringName = &"ForecastStageSourceValue"

var _shown: ForecastViewModel.StageGroup = null

@onready var _label: Label = %Label
@onready var _total: Label = %Total
@onready var _indent: MarginContainer = %Indent
@onready var _sources: GridContainer = %Sources


## Shows [param group].
func show_group(group: ForecastViewModel.StageGroup) -> void:
	_shown = group
	if group == null:
		return
	_label.text = group.label
	_total.text = group.total
	while _sources.get_child_count() < group.sources.size() * 2:
		var source: Label = Label.new()
		source.theme_type_variation = SOURCE_TYPE
		source.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		source.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_sources.add_child(source)
		var value: Label = Label.new()
		value.theme_type_variation = SOURCE_VALUE_TYPE
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_sources.add_child(value)
	for i: int in _sources.get_child_count():
		var cell: Label = _sources.get_child(i) as Label
		var line: int = floori(i * 0.5)
		cell.visible = line < group.sources.size()
		if cell.visible:
			cell.text = group.sources[line] if i % 2 == 0 else group.values[line]
	_indent.visible = not group.sources.is_empty()


## The words shown as lines, for tests: "Label total", then each "source value".
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["%s %s" % [_label.text, _total.text]])
	if _shown == null:
		return lines
	for i: int in _shown.sources.size():
		lines.append("%s %s" % [_shown.sources[i], _shown.values[i]])
	return lines
