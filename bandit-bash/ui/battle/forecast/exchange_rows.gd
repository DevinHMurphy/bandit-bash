# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     exchange_rows.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ExchangeRows
extends VBoxContainer
## The forecast's stack of [ExchangeRow]s (the ExchangeRows board) under its heading: an
## exchange's strikes in the game's turn order (Strike, Counter, Bonus turn), or a staff's or a
## shove's effect rows. A 1 px divider ([member divider_scene]) sits wherever the rows change
## direction, named for screen readers ("Counter", "Bonus turn") in place of a heading.[br]
## A target that can't counter gets the dashed grey row after the actor's first turn; a map
## object gets no counter row at all. Rows and dividers are pooled and reused. It holds no rules:
## [method show_model] reads a [ForecastViewModel]; [method specs_of] builds the rows' specs.
##
## @tutorial(UR18): docs/plans/2026-12-03-ui-redesign.md

# ASSUMPTION: (P24 472) the headings and the words on a bonus turn's row; drafts.
## The heading over an exchange's rows.
const EXCHANGE_HEADING: String = "Exchange"

## The heading over a staff's or a shove's rows.
const EFFECT_HEADING: String = "Effect"

## The words on a bonus turn's row, and what screen readers say for its divider.
const BONUS_TURN_TEXT: String = "Bonus turn"

## What screen readers say for a divider before a counter, and first for a counter's row.
const COUNTER_ROLE: String = "Counter"

## What screen readers say first for the actor's strike's row.
const STRIKE_ROLE: String = "Strike"

## The value of a strike that misses in the line it comes from.
const MISS_VALUE: String = "miss"

## Each [enum ForecastViewModel.EffectKind]'s row look, by value.
const EFFECT_LOOKS: Array[ExchangeRow.Look] = [
	ExchangeRow.Look.HARM,
	ExchangeRow.Look.HEAL,
	ExchangeRow.Look.WARD,
	ExchangeRow.Look.NEUTRAL,
]

# The looks of an exchange's rows, between which dividers go.
const _EXCHANGE_LOOKS: Array[ExchangeRow.Look] = [
	ExchangeRow.Look.STRIKE,
	ExchangeRow.Look.COUNTER,
	ExchangeRow.Look.NO_COUNTER,
]

## The row placed for each spec: an [ExchangeRow] scene.[br]
## [b]Unset:[/b] no rows show and an error is reported.
@export var row_scene: PackedScene = null

## The divider placed where the rows change direction: an [HSeparator] scene.[br]
## [b]Unset:[/b] no dividers show; the rows still stack.
@export var divider_scene: PackedScene = null

var _rows: Array[ExchangeRow] = []
var _dividers: Array[Control] = []

@onready var _heading: Label = %Heading
@onready var _stack: VBoxContainer = %Stack


## Shows [param model]'s rows; a null model, or a rune's, shows nothing.
func show_model(model: ForecastViewModel) -> void:
	var specs: Array[ExchangeRow.Spec] = specs_of(model)
	visible = not specs.is_empty()
	if model != null:
		_heading.text = (
				EXCHANGE_HEADING if model.kind == ForecastViewModel.Kind.EXCHANGE
				else EFFECT_HEADING
		)
	_show_specs(specs)


## The rows shown, in order, for tests.
func get_rows() -> Array[ExchangeRow]:
	var shown: Array[ExchangeRow] = []
	for row: ExchangeRow in _rows:
		if row.visible:
			shown.append(row)
	return shown


## The dividers shown, in order, for tests.
func get_dividers() -> Array[Control]:
	var shown: Array[Control] = []
	for divider: Control in _dividers:
		if divider.visible:
			shown.append(divider)
	return shown


## The heading's text.
func get_heading() -> String:
	return _heading.text


## The specs [param model] shows: each strike in turn order, the "can't counter" row after the
## actor's first turn, or each staff or shove effect. Empty for null, a rune's model, and an
## illegal one.
static func specs_of(model: ForecastViewModel) -> Array[ExchangeRow.Spec]:
	var specs: Array[ExchangeRow.Spec] = []
	if model == null:
		return specs
	if model.kind != ForecastViewModel.Kind.EXCHANGE:
		for effect: ForecastViewModel.Effect in model.effects:
			specs.append(_effect_spec(effect))
		return specs
	var is_no_counter_placed: bool = model.no_counter_reason.is_empty()
	for strike: ForecastViewModel.Strike in model.strikes:
		if not is_no_counter_placed and strike.turn > 1:
			specs.append(_no_counter_spec(model))
			is_no_counter_placed = true
		specs.append(_strike_spec(strike))
	if not is_no_counter_placed and not model.strikes.is_empty():
		specs.append(_no_counter_spec(model))
	return specs


# One pooled row per spec, a divider before each spec whose direction differs from the last.
func _show_specs(specs: Array[ExchangeRow.Spec]) -> void:
	if row_scene == null:
		push_error("ExchangeRows: no row scene set")
		return
	var row_index: int = 0
	var divider_index: int = 0
	var placed: int = 0
	var last: ExchangeRow.Spec = null
	for spec: ExchangeRow.Spec in specs:
		if last != null and _is_turn_change(last, spec) and divider_scene != null:
			var divider: Control = _divider_at(divider_index)
			divider.accessibility_name = _divider_name(spec)
			_stack.move_child(divider, placed)
			divider_index += 1
			placed += 1
		var row: ExchangeRow = _row_at(row_index)
		row.show_row(spec)
		_stack.move_child(row, placed)
		row_index += 1
		placed += 1
		last = spec
	for i: int in _rows.size():
		_rows[i].visible = i < row_index
	for i: int in _dividers.size():
		_dividers[i].visible = i < divider_index


func _row_at(index: int) -> ExchangeRow:
	while _rows.size() <= index:
		var added: ExchangeRow = row_scene.instantiate() as ExchangeRow
		_stack.add_child(added)
		_rows.append(added)
	_rows[index].visible = true
	return _rows[index]


func _divider_at(index: int) -> Control:
	while _dividers.size() <= index:
		var added: Control = divider_scene.instantiate() as Control
		_stack.add_child(added)
		_dividers.append(added)
	_dividers[index].visible = true
	return _dividers[index]


# A divider goes between an exchange's rows pointing different ways, and before a bonus turn;
# a staff's or a shove's rows run on without one.
static func _is_turn_change(last: ExchangeRow.Spec, next: ExchangeRow.Spec) -> bool:
	if not _EXCHANGE_LOOKS.has(last.look) or not _EXCHANGE_LOOKS.has(next.look):
		return false
	if last.look != next.look:
		return true
	return next.text == BONUS_TURN_TEXT and last.text != BONUS_TURN_TEXT


static func _divider_name(next: ExchangeRow.Spec) -> String:
	if next.text == BONUS_TURN_TEXT:
		return BONUS_TURN_TEXT
	if next.look == ExchangeRow.Look.COUNTER or next.look == ExchangeRow.Look.NO_COUNTER:
		return COUNTER_ROLE
	return STRIKE_ROLE


static func _strike_spec(strike: ForecastViewModel.Strike) -> ExchangeRow.Spec:
	var spec: ExchangeRow.Spec = ExchangeRow.Spec.new()
	spec.look = ExchangeRow.Look.COUNTER if strike.is_counter else ExchangeRow.Look.STRIKE
	spec.lead = "%d%%" % [strike.hit]
	spec.pills = strike.tags
	spec.text = BONUS_TURN_TEXT if strike.is_bonus_turn else ""
	spec.value = "%d" % [strike.damage] if strike.is_hit else MISS_VALUE
	spec.is_dashed = strike.is_conditional
	spec.role = COUNTER_ROLE if strike.is_counter else STRIKE_ROLE
	return spec


static func _no_counter_spec(model: ForecastViewModel) -> ExchangeRow.Spec:
	var spec: ExchangeRow.Spec = ExchangeRow.Spec.new()
	spec.look = ExchangeRow.Look.NO_COUNTER
	spec.text = ForecastViewModel.NO_COUNTER_TITLE % [model.target_label]
	spec.detail = model.no_counter_reason
	spec.role = COUNTER_ROLE
	return spec


static func _effect_spec(effect: ForecastViewModel.Effect) -> ExchangeRow.Spec:
	var spec: ExchangeRow.Spec = ExchangeRow.Spec.new()
	spec.look = EFFECT_LOOKS[effect.kind]
	spec.lead = effect.lead
	spec.text = effect.text
	spec.detail = effect.detail
	spec.value = effect.value
	return spec
