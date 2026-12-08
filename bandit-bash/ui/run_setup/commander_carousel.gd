# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_carousel.gd
# Author:
# Created:  November 30, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name CommanderCarousel
extends HBoxContainer
## The commander select's pedestal row: the selected commander's [CommanderCard] centred and
## larger, up to [member side_count] neighbours each side, and an arrow button at each end.
## Selection wraps both ways.
##
## [b]Focus[/b] stays here: the carousel takes keyboard and pad focus, the cards and arrows never
## do, and up, down and Tab are held so focus can't leave it; the [FocusRing] outlines the selected
## card, not the row ([method get_focus_outline_control]). Enter / A and Esc / B are reported
## ([signal accepted], [signal cancelled]) for the [CommanderPicker] to act on. A click on an
## arrow or a side card steps the selection. It reports each change ([signal selection_changed])
## and holds no rules. In a lobby its cards carry who chose each commander ([method show_choosers]).
##
## @tutorial(Commanders plan): docs/plans/2026-11-30-commanders.md

# ============================================================
# INPUT MAP SETUP (read in _gui_input while the carousel has focus):
#   "ui_left" / "ui_right"           -> arrows; d-pad, left stick (previous / next commander)
#   "carousel_prev" / "carousel_next" -> A / D                    (previous / next commander)
#   "target_prev" / "target_next"   -> Q / E; LB / RB             (previous / next commander)
#   "ui_accept"                     -> Enter, Space; pad A        (accepted: confirm the pick)
#   "ui_cancel"                     -> Esc; pad B                 (cancelled: back)
#   "ui_up" / "ui_down", "ui_focus_next" / "ui_focus_prev" -> held, so focus stays here
#   Mouse: the arrow buttons, or a click on a side card.
# ============================================================

## The selection moved to [param index], a place in the commanders shown.
signal selection_changed(index: int)

## Enter, Space or pad A while the carousel has focus: confirm the selected commander.
signal accepted()

## Esc or pad B while the carousel has focus: leave without picking.
signal cancelled()

const _CARD_SCENE: PackedScene = preload("res://ui/run_setup/commander_card.tscn")

# The actions that step back and forward, each pair read the same way.
# A / D are new actions (carousel_prev / carousel_next); LB / RB reuse the battle's
# target_prev / target_next, which also bring Q / E.
const _PREVIOUS_ACTIONS: Array[StringName] = [&"ui_left", &"carousel_prev", &"target_prev"]
const _NEXT_ACTIONS: Array[StringName] = [&"ui_right", &"carousel_next", &"target_next"]

# The actions held while the carousel has focus, so it never moves to a control around it.
const _HELD_ACTIONS: Array[StringName] = [
	&"ui_up", &"ui_down", &"ui_focus_next", &"ui_focus_prev",
]

## How many commanders show each side of the selected one, fewer when the faction has fewer.[br]
## [b]0:[/b] only the selected commander shows; the arrows still step.
@export_range(0, 4) var side_count: int = 1

var _type_ids: PackedStringArray = []
var _names: PackedStringArray = []
var _selected: int = -1
var _choosers: CommanderChoosers = null
# The cards in the row, left to right, and each one's offset from the selected commander.
var _cards: Array[CommanderCard] = []
var _offsets: PackedInt32Array = []

@onready var _previous_button: Button = %PreviousButton
@onready var _next_button: Button = %NextButton
@onready var _card_row: HBoxContainer = %Cards


func _ready() -> void:
	_previous_button.pressed.connect(step.bind(-1))
	_next_button.pressed.connect(step.bind(1))
	focus_entered.connect(_show_focus_look)
	focus_exited.connect(_show_focus_look)


func _gui_input(event: InputEvent) -> void:
	if _is_any_action(event, _PREVIOUS_ACTIONS):
		_previous_button.pressed.emit()
	elif _is_any_action(event, _NEXT_ACTIONS):
		_next_button.pressed.emit()
	elif event.is_action_pressed(&"ui_accept"):
		accepted.emit()
	elif event.is_action_pressed(&"ui_cancel"):
		cancelled.emit()
	elif not _is_any_action(event, _HELD_ACTIONS):
		return
	accept_event()


## Shows the commanders [param type_ids], named [param names], with [param selected] selected
## (wrapped into range). Emits no [signal selection_changed].
func show_commanders(type_ids: PackedStringArray, names: PackedStringArray, selected: int) -> void:
	_type_ids = type_ids.duplicate()
	_names = names.duplicate()
	_build_cards()
	_selected = posmod(selected, _type_ids.size()) if not _type_ids.is_empty() else -1
	_update_cards()


## Marks every card with who of [param choosers] chose its commander; null clears the marks.
func show_choosers(choosers: CommanderChoosers) -> void:
	_choosers = choosers
	_update_cards()


## Selects [param index], wrapped into range, and reports it when it changed.
func select(index: int) -> void:
	if _type_ids.is_empty():
		return
	var wrapped: int = posmod(index, _type_ids.size())
	if wrapped == _selected:
		return
	_selected = wrapped
	_update_cards()
	selection_changed.emit(_selected)


## Moves the selection [param delta] places, wrapping: -1 is the previous commander.
func step(delta: int) -> void:
	select(_selected + delta)


## The selected commander's place in the commanders shown; -1 with none.
func get_selected_index() -> int:
	return _selected


## The selected commander's type id; empty with none.
func get_selected_type_id() -> String:
	return _type_ids[_selected] if _selected >= 0 else ""


## The cards in the row, left to right.
func get_cards() -> Array[CommanderCard]:
	return _cards.duplicate()


## The control the [FocusRing] outlines while the carousel has focus: the selected card, as the
## boards draw it; null with no commanders, and the ring outlines the carousel itself.
func get_focus_outline_control() -> Control:
	# ASSUMPTION: P24 491 - the ring on the selected card, not a gold edge the card draws itself.
	for i: int in _cards.size():
		if _offsets[i] == 0:
			return _cards[i]
	return null


func get_previous_button() -> Button:
	return _previous_button


func get_next_button() -> Button:
	return _next_button


# One card per place shown: the selected one, then up to side_count each side, the right side
# taking the extra one when the rest split unevenly.
func _build_cards() -> void:
	for card: CommanderCard in _cards:
		_card_row.remove_child(card)
		card.queue_free()
	_cards.clear()
	_offsets = PackedInt32Array()
	var others: int = maxi(_type_ids.size() - 1, 0)
	var left: int = mini(side_count, floori(float(others) / 2.0))
	var right: int = mini(side_count, others - left)
	for offset: int in range(-left, right + 1):
		var card: CommanderCard = _CARD_SCENE.instantiate() as CommanderCard
		_card_row.add_child(card)
		card.pressed.connect(_on_card_pressed.bind(offset))
		_cards.append(card)
		_offsets.append(offset)


func _update_cards() -> void:
	for i: int in _cards.size():
		var index: int = posmod(_selected + _offsets[i], _type_ids.size())
		_cards[i].show_choosers(_choosers)
		_cards[i].show_commander(_type_ids[index], _names[index])
		_cards[i].set_selected(_offsets[i] == 0)
	_previous_button.disabled = _type_ids.size() < 2
	_next_button.disabled = _type_ids.size() < 2
	_show_focus_look()


func _show_focus_look() -> void:
	for i: int in _cards.size():
		_cards[i].set_focus_look(has_focus() and _offsets[i] == 0)


# A click on a card: a side card steps to it; the selected one, already selected, keeps its look.
func _on_card_pressed(offset: int) -> void:
	if offset == 0:
		_update_cards()
		return
	step(offset)


static func _is_any_action(event: InputEvent, actions: Array[StringName]) -> bool:
	for action: StringName in actions:
		if InputMap.has_action(action) and event.is_action_pressed(action, true):
			return true
	return false
