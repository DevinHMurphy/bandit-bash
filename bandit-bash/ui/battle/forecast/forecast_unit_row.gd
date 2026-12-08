# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     forecast_unit_row.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ForecastUnitRow
extends PanelContainer
## One unit a forecast changes besides its two columns (O11Shove, O11Rune): its name in its side's
## colour, its HP now and after over a small [HpBar], and the change coloured by what it does
## (harm, heal, ward, neutral). A shove lists every unit it touches with these, a rune every unit
## it changes, an exchange the units its splash and blasts reach. It holds no rules:
## [method show_unit] takes a [ForecastViewModel.Touched].
##
## @tutorial(UR18): docs/plans/2026-12-03-ui-redesign.md

## Each change's value type ([code]battle_theme.tres[/code]), by
## [enum ForecastViewModel.EffectKind] value.
const VALUE_TYPES: Array[StringName] = [
	&"ForecastStatLoss",
	&"ForecastStatHeal",
	&"ForecastStatBlock",
	&"ForecastStat",
]

## What joins HP now and after ("19 → 9").
@export var arrow_text: String = " → "

## What a unit whose HP the forecast leaves alone shows in place of a change, such as a shove's
## target that only moves.
@export var moved_text: String = "moves"

var _shown: ForecastViewModel.Touched = null

@onready var _name: Label = %Name
@onready var _hp: Label = %Hp
@onready var _hp_bar: HpBar = %HpBar
@onready var _value: Label = %Value


## Shows [param unit].
func show_unit(unit: ForecastViewModel.Touched) -> void:
	_shown = unit
	if unit == null:
		return
	_name.text = unit.name
	_name.theme_type_variation = ForecastSide.NAME_TYPES.get(
			unit.side, ForecastSide.NAME_TYPES[CombatFact.CombatSide.NONE]
	)
	_hp.text = "%d" % [unit.hp_before]
	if unit.hp_after != unit.hp_before:
		_hp.text += arrow_text + "%d" % [unit.hp_after]
	_value.text = unit.value if not unit.value.is_empty() else moved_text
	_value.theme_type_variation = VALUE_TYPES[unit.kind]
	_hp_bar.is_object = unit.is_object
	_hp_bar.fill_token = (
			UiTokens.COMBAT_ENEMY if unit.side == CombatFact.CombatSide.ENEMY
			else UiTokens.COMBAT_ALLY
	)
	_hp_bar.show_hp(unit.hp_before, unit.max_hp)
	_hp_bar.show_block(unit.block_before)
	var block_after: int = -1 if unit.block_after == unit.block_before else unit.block_after
	_hp_bar.show_preview(unit.hp_after, block_after)
	accessibility_name = ", ".join(PackedStringArray([_name.text, _hp.text, _value.text]))


## The unit shown; null before [method show_unit].
func get_unit() -> ForecastViewModel.Touched:
	return _shown


## The words shown, for tests: name, HP, change.
func get_texts() -> PackedStringArray:
	return PackedStringArray([_name.text, _hp.text, _value.text])
