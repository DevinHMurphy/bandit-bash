# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     forecast_breakdown.gd
# Author:
# Created:  November 4, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ForecastBreakdown
extends VBoxContainer
## The forecast's Details view (the Breakdown board), opened on the forecast_details action: one
## [BreakdownStep] per strike of the exchange in turn order ("Turn N · strike N"), each with its
## damage stages, then the exchange's total on the target over the target's own [HpBar]
## ("Target HP a → b"). Every step shows at once; there is no stepping through strikes.[br]
## Steps are [member step_scene] instances, reused as the forecast changes. It holds no rules:
## [method show_breakdowns] reads a [ForecastViewModel]'s strikes and target column.
##
## @tutorial(UR18): docs/plans/2026-12-03-ui-redesign.md

# ASSUMPTION: (P24 476) the footer's words; the board's "Target HP".
## The footer: the target's name, then its HP + Block before and after the whole exchange.
const TOTAL_FORMAT: String = "%s HP %d → %d"

## What shows in place of steps when the forecast has none, such as a staff's.
@export var no_strikes_text: String = "No strikes to break down."

## The step placed for each strike: a [BreakdownStep] scene.[br]
## [b]Unset:[/b] no steps show and an error is reported.
@export var step_scene: PackedScene = null

var _steps: Array[BreakdownStep] = []

@onready var _step_box: VBoxContainer = %Steps
@onready var _empty: Label = %Empty
@onready var _total: Label = %Total
@onready var _hp_bar: HpBar = %HpBar


## Shows [param model]'s strikes and the exchange's total on its target. A model with no
## strikes (a staff's, a shove's, a rune's) shows [member no_strikes_text].
func show_breakdowns(model: ForecastViewModel) -> void:
	var strikes: Array[ForecastViewModel.Strike] = []
	if model != null:
		strikes = model.strikes
	_show_steps(strikes)
	_empty.visible = strikes.is_empty()
	var target: ForecastViewModel.SideView = null if model == null else model.target_side
	_total.visible = target != null and not strikes.is_empty()
	_hp_bar.visible = _total.visible
	if not _total.visible:
		return
	_total.text = TOTAL_FORMAT % [target.name, target.total_before(), target.total_after()]
	_hp_bar.is_object = target.is_object
	_hp_bar.fill_token = (
			UiTokens.COMBAT_ENEMY if target.side == CombatFact.CombatSide.ENEMY
			else UiTokens.COMBAT_ALLY
	)
	_hp_bar.show_hp(target.hp_before, target.max_hp)
	_hp_bar.show_block(target.block_before)
	var block_after: int = -1 if target.block_after == target.block_before else target.block_after
	_hp_bar.show_preview(target.hp_after, block_after, target.defeat_odds)


## The steps shown, in order, for tests.
func get_steps() -> Array[BreakdownStep]:
	var shown: Array[BreakdownStep] = []
	for step: BreakdownStep in _steps:
		if step.visible:
			shown.append(step)
	return shown


## Each step's words joined by newlines, then the total, for tests.
func get_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for step: BreakdownStep in get_steps():
		texts.append("\n".join(step.get_texts()))
	texts.append(_total.text if _total.visible else _empty.text)
	return texts


## The target's HP bar under the total, for tests.
func get_hp_bar() -> HpBar:
	return _hp_bar


func _show_steps(strikes: Array[ForecastViewModel.Strike]) -> void:
	if step_scene == null:
		push_error("ForecastBreakdown: no step scene set")
		return
	while _steps.size() < strikes.size():
		var added: BreakdownStep = step_scene.instantiate() as BreakdownStep
		_step_box.add_child(added)
		_steps.append(added)
	for i: int in _steps.size():
		var is_used: bool = i < strikes.size()
		_steps[i].visible = is_used
		if is_used:
			_steps[i].show_strike(strikes[i])
