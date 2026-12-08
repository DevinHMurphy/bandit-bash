# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     detail_stat_row.gd
# Author:
# Created:  November 19, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name DetailStatRow
extends HBoxContainer
## One base stat in the [UnitDetailPanel]'s table (CUnitDetail6, CUnitDetail6Bonus): its short
## name, its bonus as a chip ("+1", gold from the prefix, blue from gear and traits), its value in
## the same colour (white when it is all base) and, for a player unit, its growth. The mouse's
## tooltip lists every line of its breakdown ("3 base +1 Mighty"), which
## [method StatSheet.explain] sums to the value shown. Draws a [UnitDetailViewModel.ValueRow];
## holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The growth cell: [code]%d[/code] the growth in percent.
@export var growth_format: String = "%d%%"

## The bonus chip: [code]%d[/code] the bonus, signed.
@export var bonus_format: String = "%+d"

## The tooltip's text when nothing changes the value. [b]Empty:[/b] no tooltip.
@export var no_sources_text: String = ""

var _row: UnitDetailViewModel.ValueRow = null

@onready var _label: Label = %Label
@onready var _bonus: Label = %Bonus
@onready var _value: Label = %Value
@onready var _sources: Label = %Sources
@onready var _growth: Label = %Growth


## Draws [param row].
func show_row(row: UnitDetailViewModel.ValueRow) -> void:
	_row = row
	if row == null:
		return
	_label.text = row.label
	_value.text = "%d" % [row.value]
	var bonus: int = row.prefix_bonus + row.gear_bonus
	var is_prefix: bool = row.prefix_bonus != 0
	_bonus.text = bonus_format % [bonus] if bonus != 0 else ""
	_bonus.theme_type_variation = &"DetailBonusGold" if is_prefix else &"DetailBonusAlly"
	_value.theme_type_variation = (
			&"DetailStatValue" if bonus == 0
			else &"DetailStatValueGold" if is_prefix else &"DetailStatValueAlly"
	)
	_sources.text = " ".join(row.sources) if not row.sources.is_empty() else no_sources_text
	tooltip_text = _sources.text
	_growth.text = growth_format % [row.growth] if row.growth >= 0 else ""


## The row shown; null before [method show_row].
func get_row() -> UnitDetailViewModel.ValueRow:
	return _row


## Its cells as shown, for tests: name, value, sources (its tooltip), growth, bonus.
func get_texts() -> PackedStringArray:
	return PackedStringArray([_label.text, _value.text, _sources.text, _growth.text, _bonus.text])
