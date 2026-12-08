# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     forecast_panel.gd
# Author:
# Created:  November 4, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ForecastPanel
extends BattlePanel
## The forecast before an attack, a staff, a shove or a rune is sent (Panel11), docked in the
## right column: the title, the two [ForecastSide] columns, the [ExchangeRows], the units it
## touches besides them ([ForecastUnitRow]), the notes the rows don't show, then Details and Next
## weapon over Confirm and Back. Details (and the forecast_details key the controller reads)
## swaps the forecast for its [ForecastBreakdown] and back; Back from the breakdown is the
## controller's, which closes it first.[br]
## Opened by [BattleController] through [PanelHost] with a [ForecastViewModel]; Confirm emits
## [signal BattlePanel.confirmed] with it, Back [signal BattlePanel.cancelled], Next weapon
## [signal weapon_cycle_requested]. Its buttons form a grid focus never leaves
## ([method BattlePanel.chain_grid]). It holds no rules.
##
## @tutorial(UR18): docs/plans/2026-12-03-ui-redesign.md

## The player asked for the next weapon that can make this attack.
signal weapon_cycle_requested()

## The breakdown opened ([param is_open]) or closed, by Details or [method set_breakdown_open].
signal breakdown_toggled(is_open: bool)

## The unit row placed for each touched unit: a [ForecastUnitRow] scene.[br]
## [b]Unset:[/b] touched units aren't listed and an error is reported.
@export var unit_row_scene: PackedScene = null

## Next weapon's text; [code]%d[/code] and [code]%d[/code] are the weapon shown and how many there
## are, such as "Next weapon 1/2". It names no key: the hint bar shows the device's.
@export var cycle_text: String = "Next weapon %d/%d"

# ASSUMPTION: (P24 470) the Details button's two words.
## The Details button's text while the forecast shows.
@export var details_text: String = "Details"

## The Details button's text while the breakdown shows: it goes back to the forecast.
@export var forecast_text: String = "Forecast"

## Whether the breakdown shows in place of the forecast when the panel opens.
@export var is_breakdown_open: bool = false

var _model: ForecastViewModel = null
var _unit_rows: Array[ForecastUnitRow] = []
# What had focus when the breakdown opened, given it back on closing.
var _focus_before: Control = null

@onready var _title: Label = %Title
@onready var _forecast: VBoxContainer = %Forecast
@onready var _actor_side: ForecastSide = %ActorSide
@onready var _target_side: ForecastSide = %TargetSide
@onready var _exchange_rows: ExchangeRows = %ExchangeRows
@onready var _touched: VBoxContainer = %Touched
@onready var _touched_heading: Label = %TouchedHeading
@onready var _touched_list: VBoxContainer = %TouchedList
@onready var _notes: Label = %Notes
@onready var _breakdown: ForecastBreakdown = %Breakdown
@onready var _details_button: Button = %DetailsButton
@onready var _cycle_button: Button = %CycleButton
@onready var _confirm_button: Button = %ConfirmButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_confirm_button.pressed.connect(_on_confirm_button_pressed)
	_back_button.pressed.connect(_on_back_button_pressed)
	_cycle_button.pressed.connect(_on_cycle_button_pressed)
	_details_button.pressed.connect(_on_details_button_pressed)
	_show_breakdown(is_breakdown_open)


## [param payload]: the [ForecastViewModel] to show.
func open_with(payload: Variant) -> void:
	show_forecast(payload as ForecastViewModel)


func focus_first() -> void:
	_confirm_button.grab_focus()


## Shows [param model], replacing what was shown: after a weapon cycle, the new weapon's forecast.
## The breakdown, if open, shows the new model's.
func show_forecast(model: ForecastViewModel) -> void:
	_model = model
	if model == null:
		return
	_title.text = model.title
	_actor_side.show_side(model.actor_side)
	_target_side.show_side(model.target_side)
	_exchange_rows.show_model(model)
	_show_touched(model)
	var notes: PackedStringArray = model.panel_notes()
	_notes.text = "\n".join(notes)
	_notes.visible = not notes.is_empty()
	_breakdown.show_breakdowns(model)
	_details_button.visible = model.kind == ForecastViewModel.Kind.EXCHANGE
	if not _details_button.visible:
		_show_breakdown(false)
	_cycle_button.visible = model.can_cycle()
	_cycle_button.text = cycle_text % [model.weapon_index + 1, model.weapon_count]
	_confirm_button.disabled = model.forecast == null or not model.forecast.is_legal
	_link_focus()


## Shows the breakdown in place of the forecast, or the forecast again. Only an exchange has a
## breakdown; for anything else it stays closed.
func set_breakdown_open(is_open: bool) -> void:
	_show_breakdown(is_open and can_show_breakdown())


## Swaps between the forecast and its breakdown, as Details and forecast_details do.
func toggle_breakdown() -> void:
	set_breakdown_open(not is_breakdown_showing())


## Whether the model shown has a breakdown: an exchange's.
func can_show_breakdown() -> bool:
	return _model != null and _model.kind == ForecastViewModel.Kind.EXCHANGE


## The model shown; null before [method show_forecast].
func get_model() -> ForecastViewModel:
	return _model


## Whether the breakdown is showing.
func is_breakdown_showing() -> bool:
	return _breakdown.visible


## The exchange or effect rows shown, in order, for tests.
func get_rows() -> Array[ExchangeRow]:
	return _exchange_rows.get_rows()


## The row stack, for tests.
func get_exchange_rows() -> ExchangeRows:
	return _exchange_rows


## The two columns, actor then target, for tests.
func get_sides() -> Array[ForecastSide]:
	var sides: Array[ForecastSide] = [_actor_side, _target_side]
	return sides


## The touched units' rows shown, in order, for tests.
func get_unit_rows() -> Array[ForecastUnitRow]:
	var shown: Array[ForecastUnitRow] = []
	for row: ForecastUnitRow in _unit_rows:
		if row.visible:
			shown.append(row)
	return shown


## The heading over the touched units; empty while none show.
func get_touched_heading() -> String:
	return _touched_heading.text if _touched.visible else ""


## The notes shown, for tests.
func get_notes() -> String:
	return _notes.text if _notes.visible else ""


## The breakdown widget, for tests.
func get_breakdown() -> ForecastBreakdown:
	return _breakdown


## The Confirm button, for tests that press it.
func get_confirm_button() -> Button:
	return _confirm_button


## The Next weapon button, for tests that press it.
func get_cycle_button() -> Button:
	return _cycle_button


## The Details button, for tests that press it.
func get_details_button() -> Button:
	return _details_button


# Shows the breakdown (is_open) or the forecast, so that a second toggle undoes the first, focus
# included. Opening focuses the first step (the host's scroll starts at the top and a pad walks
# the steps), or keeps focus on Details if it is there, shown; closing gives focus back to what
# had it only if it was in the breakdown (else Details).
func _show_breakdown(is_open: bool) -> void:
	var is_changed: bool = _breakdown.visible != is_open
	var steps: Array[BreakdownStep] = _breakdown.get_steps()
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	_breakdown.visible = is_open
	_forecast.visible = not is_open
	_details_button.text = forecast_text if is_open else details_text
	if not is_changed:
		return
	if is_inside_tree() and is_open:
		_focus_before = focused
		if focused == _details_button:
			_reveal.call_deferred(_details_button)
		elif not steps.is_empty():
			steps[0].grab_focus()
	elif is_inside_tree():
		var is_lost: bool = focused == null or not focused.is_visible_in_tree()
		if is_lost and is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
			_focus_before.grab_focus()
		elif is_lost and _details_button.visible:
			_details_button.grab_focus()
		_focus_before = null
	breakdown_toggled.emit(is_open)


# Scrolls the scroll area holding the panel (the panel host's) so that control shows.
func _reveal(control: Control) -> void:
	if not is_instance_valid(control):
		return
	var parent: Node = get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	if parent != null:
		(parent as ScrollContainer).ensure_control_visible(control)


# One reused ForecastUnitRow per touched unit; extras are hidden.
func _show_touched(model: ForecastViewModel) -> void:
	_touched.visible = not model.touched.is_empty()
	_touched_heading.text = model.touched_heading
	if unit_row_scene == null:
		push_error("ForecastPanel: no unit row scene set")
		return
	while _unit_rows.size() < model.touched.size():
		var added: ForecastUnitRow = unit_row_scene.instantiate() as ForecastUnitRow
		_touched_list.add_child(added)
		_unit_rows.append(added)
	for i: int in _unit_rows.size():
		var is_used: bool = i < model.touched.size()
		_unit_rows[i].visible = is_used
		if is_used:
			_unit_rows[i].show_unit(model.touched[i])


# Links the visible buttons as a grid: Details and Next weapon over Confirm and Back.
func _link_focus() -> void:
	var toggles: Array[Button] = []
	for button: Button in [_details_button, _cycle_button]:
		if button.visible:
			toggles.append(button)
	var answers: Array[Button] = [_confirm_button, _back_button]
	var rows: Array = [answers] if toggles.is_empty() else [toggles, answers]
	BattlePanel.chain_grid(rows)


func _on_confirm_button_pressed() -> void:
	confirmed.emit(_model)


func _on_back_button_pressed() -> void:
	cancelled.emit()


func _on_cycle_button_pressed() -> void:
	weapon_cycle_requested.emit()


func _on_details_button_pressed() -> void:
	toggle_breakdown()
