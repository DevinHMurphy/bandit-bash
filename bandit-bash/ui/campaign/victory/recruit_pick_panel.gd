# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     recruit_pick_panel.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name RecruitPickPanel
extends VBoxContainer
## A Key combat's recruit pick: what taking one does, one [RecruitOfferCard] per recruit (as the
## Guildhall shows them: type, prefix, level, trait, stats and the default it brings), fewer when
## the pick holds fewer, and Skip.
##
## The cards and Skip sit in one row, linked left and right and stopping at its ends; up and down
## are the picker's to link ([method link_below]). It only asks: [KeyRecruitPicker] goes on from
## [signal recruit_chosen] or [signal skip_chosen]. Reads no input action itself.

## The player chose recruit [param index] of the pick to take.
signal recruit_chosen(index: int)

## The player chose to skip the pick.
signal skip_chosen()

const CARD_SCENE: PackedScene = preload("res://ui/campaign/recruit_offer_card.tscn")

# ASSUMPTION: the line above the cards (P23 row 49); the plan words none.
## The line above the cards while the army has room.
const ROOM_TEXT: String = "One joins your army, free."

## The line above the cards while the army is full: [code]%d[/code] its size, then its max.
const FULL_FORMAT: String = "One joins your army, free, in a unit's place: it is full (%d of %d)."

@onready var _question_label: Label = %Question
@onready var _cards: HBoxContainer = %Cards
@onready var _skip_button: Button = %SkipButton


func _ready() -> void:
	_skip_button.pressed.connect(_on_skip_button_pressed)


## Shows [param pick]'s recruits for [param seat_run]'s army, read from [param catalog]; the line
## above them says whether one takes a unit's place.
func show_pick(pick: KeyRecruit, seat_run: SeatRun, catalog: EffectCatalog.Index) -> void:
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	var limit: int = RunOperations.max_army_size(seat_run, catalog)
	_question_label.text = (
			ROOM_TEXT if seat_run.army.size() < limit
			else FULL_FORMAT % [seat_run.army.size(), limit]
	)
	for index: int in pick.recruits.size():
		var card: RecruitOfferCard = CARD_SCENE.instantiate()
		_cards.add_child(card)
		card.show_recruit(pick.recruits[index], catalog)
		card.pressed.connect(_on_card_pressed.bind(index))
	_link_row()


## Gives focus to the card of recruit [param index], else the first; returns whether one took it.
func focus_card(index: int = 0) -> bool:
	var cards: Array[RecruitOfferCard] = get_cards()
	if cards.is_empty():
		return false
	cards[clampi(index, 0, cards.size() - 1)].grab_focus()
	return true


## Points every card's and Skip's down neighbour at [param below], and its up neighbour at itself.
func link_below(below: Control) -> void:
	for control: Control in _row():
		control.focus_neighbor_bottom = control.get_path_to(below)
		control.focus_neighbor_top = control.get_path_to(control)


## The recruit cards shown, in the pick's order, for the picker and tests.
func get_cards() -> Array[RecruitOfferCard]:
	var cards: Array[RecruitOfferCard] = []
	for child: Node in _cards.get_children():
		if child is RecruitOfferCard and not child.is_queued_for_deletion():
			cards.append(child as RecruitOfferCard)
	return cards


## The Skip button, for the picker and tests.
func get_skip_button() -> Button:
	return _skip_button


## The line above the cards, for tests.
func get_question() -> String:
	return _question_label.text


# The cards then Skip, in order.
func _row() -> Array[Control]:
	var row: Array[Control] = []
	for card: RecruitOfferCard in get_cards():
		row.append(card)
	row.append(_skip_button)
	return row


# The row's left and right step along it and stop at its ends.
func _link_row() -> void:
	var row: Array[Control] = _row()
	for i: int in row.size():
		var control: Control = row[i]
		control.focus_neighbor_left = control.get_path_to(row[maxi(i - 1, 0)])
		control.focus_neighbor_right = control.get_path_to(row[mini(i + 1, row.size() - 1)])
		control.focus_previous = control.focus_neighbor_left
		control.focus_next = control.focus_neighbor_right


func _on_card_pressed(index: int) -> void:
	recruit_chosen.emit(index)


func _on_skip_button_pressed() -> void:
	skip_chosen.emit()
