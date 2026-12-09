# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     map_status_row.gd
# Author:
# Created:  November 23, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name MapStatusRow
extends VBoxContainer
## One map of a co-op battle as a seat sees it ([CoopViewModel.MapStatus]), as a card: its owner's
## seat bar, its name in the seat's colour, a state pill (Fighting, Frozen, Won, Lost) before its
## turn and what is left on it, then its own captions (viewed, picked, the seat's units there,
## units on their way, why it can't be picked) and an orange "Calls for aid". Every caption sits
## inside its own card, so none reads as the next map's heading. The [MapsPanel] views a map when
## its card is pressed; the [SendPanel] picks it as the target. Only asks: the panels act. Reads no
## input action itself; the panels link focus between cards.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The card was pressed: [param session_id] is the map shown.
signal pressed(session_id: int)

# ASSUMPTION: P24 523, the card's words: the game's "Your map" and its captions, a state pill.
const _AID: String = "Calls for aid"
const _CAN_ACT: String = "Your units can act"
const _HAS_UNITS: String = "Your units are here"
const _VIEWING: String = "Viewing"
const _PICKED: String = "Picked"
const _FIGHTING: String = "Fighting"
const _FROZEN: String = "Frozen"
const _WON: String = "Won"
const _LOST: String = "Lost"

## The pill's look for each state.
const _PILL_TYPES: Dictionary[String, StringName] = {
	_FIGHTING: &"CoopStatePill", _FROZEN: &"CoopStatePillFrozen", _WON: &"CoopStatePillWon",
	_LOST: &"CoopStatePillFrozen",
}

## The card's least size; it grows taller to fit its lines at its width.[br]
## [b]Units:[/b] base units. [b](0, 0):[/b] as small as its content.
@export var button_size: Vector2 = Vector2(160.0, 52.0):
	set(value):
		button_size = value
		if not is_node_ready():
			return
		_button.custom_minimum_size = button_size

## Whether the card stays down once pressed, as the send panel's picked target does.[br]
## [b]Off:[/b] a plain card, as the maps panel's.
@export var is_pickable: bool = false:
	set(value):
		is_pickable = value
		if not is_node_ready():
			return
		_button.toggle_mode = is_pickable

## How faint a card that can't be picked draws its content.[br]
## [b]0.0:[/b] invisible. [b]1.0:[/b] as an open card.
@export_range(0.0, 1.0, 0.05) var disabled_alpha: float = 0.55

## The map shown; -1 before [method show_status].
var session_id: int = -1

# The seat whose colour the card shows; -1 for none.
var _seat: int = -1

@onready var _button: Button = %MapButton
@onready var _content: HBoxContainer = %Content
@onready var _bar: SeatSwatch = %SeatBar
@onready var _title: Label = %Title
@onready var _pill: Label = %Pill
@onready var _summary: Label = %Summary
@onready var _note: Label = %Note
@onready var _aid: Label = %Aid


func _ready() -> void:
	_button.toggle_mode = is_pickable
	_button.pressed.connect(_on_map_button_pressed)
	_button.custom_minimum_size = button_size


## Shows [param shown]. [param is_viewed]: the screen shows this map now. [param refusal]: why it
## can't be picked, with the card disabled (empty leaves it enabled); in its captions unless
## [param shows_refusal] is false, as when a banner already states it. [param is_picked]: the
## picked target, for a pickable card. A viewed or picked card takes the gold edge.
func show_status(
		shown: CoopViewModel.MapStatus,
		is_viewed: bool,
		refusal: String = "",
		is_picked: bool = false,
		shows_refusal: bool = true
) -> void:
	session_id = shown.session_id
	_seat = shown.owner_seat
	_bar.seat = shown.owner_seat
	_title.text = shown.title
	_title.theme_type_variation = StringName("CoopSeatName%d" % [maxi(shown.owner_seat, 0)])
	var state: String = state_text(shown)
	_pill.text = state
	_pill.theme_type_variation = _PILL_TYPES[state]
	_summary.text = line(shown)
	_button.disabled = not refusal.is_empty()
	_button.set_pressed_no_signal(is_picked and is_pickable)
	var is_current: bool = is_viewed if not is_pickable else is_picked
	_button.theme_type_variation = &"CoopMapCardCurrent" if is_current else &"CoopMapCard"
	_content.modulate.a = disabled_alpha if _button.disabled else 1.0
	var tags: PackedStringArray = []
	if is_viewed:
		tags.append(_VIEWING)
	if is_picked and is_pickable:
		tags.append(_PICKED)
	if shown.can_act and not shown.is_own:
		tags.append(_CAN_ACT)
	elif shown.has_units and not shown.is_own:
		tags.append(_HAS_UNITS)
	if shown.arriving > 0:
		tags.append("%d on the way" % [shown.arriving])
	if not refusal.is_empty() and shows_refusal:
		tags.append("Can't send: %s" % [refusal])
	_note.text = " · ".join(tags)
	_note.visible = not tags.is_empty()
	_aid.text = _AID
	_aid.visible = shown.is_aid_called and not shown.is_finished
	_button.tooltip_text = "%s · %s" % [shown.title, _summary.text]


## Whether the card is picked.
func is_picked() -> bool:
	return is_pickable and _button.button_pressed


## The card, which takes focus, for the panel's links and for tests.
func get_button() -> Button:
	return _button


## The map's name: "Your map", "Player 2's map".
func get_title() -> String:
	return _title.text


## The seat whose colour the card shows; -1 for none.
func get_seat() -> int:
	return _seat


## The state pill's word: Fighting, Frozen, Won or Lost.
func get_state_text() -> String:
	return _pill.text


## The turn and what is left, or how the map ended: "Turn 2 · 4 units · 3 enemies".
func get_summary() -> String:
	return _summary.text


## The captions shown, the orange call first: "Calls for aid · Viewing · 2 on the way".
func get_note() -> String:
	var parts: PackedStringArray = []
	if _aid.visible:
		parts.append(_aid.text)
	if _note.visible:
		parts.append(_note.text)
	return " · ".join(parts)


## The caption labels shown, for the tests that check they sit inside the card.
func get_caption_labels() -> Array[Label]:
	var found: Array[Label] = []
	for label: Label in [_note, _aid]:
		if label.visible:
			found.append(label)
	return found


## A map's state word: Won or Lost once ended, Frozen while frozen, else Fighting.
static func state_text(shown: CoopViewModel.MapStatus) -> String:
	if shown.is_finished:
		return _WON if shown.is_won else _LOST
	return _FROZEN if shown.is_frozen else _FIGHTING


## A map's line: its turn and what is left on it, or the turn it ended on.
static func line(shown: CoopViewModel.MapStatus) -> String:
	if shown.is_finished:
		return "%s on turn %d" % [_WON if shown.is_won else _LOST, shown.turn]
	return "Turn %d · %d %s · %d %s" % [
		shown.turn,
		shown.units_left,
		"unit" if shown.units_left == 1 else "units",
		shown.enemies_left,
		"enemy" if shown.enemies_left == 1 else "enemies",
	]


## A map's whole line, its name first, for logs and tests.
static func summary(shown: CoopViewModel.MapStatus) -> String:
	return "%s · %s" % [shown.title, line(shown)]


func _on_map_button_pressed() -> void:
	pressed.emit(session_id)
