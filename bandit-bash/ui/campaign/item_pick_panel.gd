# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     item_pick_panel.gd
# Author:
# Created:  November 14, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name ItemPickPanel
extends VBoxContainer
## An item pick: its title ("Item pick", or a search pick's source), what it offers, one
## [RewardCard] per offer and a [RewardSkipCard]; once the pick is taken or skipped, what became of
## it instead.
##
## The cards and Skip sit in one row, linked left and right and stopping at its ends; up and down
## are the picker's to link. It only asks: the picker sends the command on [signal offer_chosen]
## or [signal skip_chosen]. Reads no input action itself.

## The player chose offer [param index] of the pick to take.
signal offer_chosen(index: int)

## The player chose to skip the pick.
signal skip_chosen()

const CARD_SCENE: PackedScene = preload("res://ui/campaign/reward_card.tscn")

## The combat's own pick's title, as its reward row names it: one per combat, whatever its slot.
const TITLE: String = "Item pick"

@onready var _title_label: Label = %Title
@onready var _detail_label: Label = %Detail
@onready var _cards: HBoxContainer = %Cards
@onready var _skip_card: RewardSkipCard = %SkipCard
@onready var _outcome_label: Label = %Outcome


func _ready() -> void:
	_title_label.text = TITLE
	_skip_card.pressed.connect(_on_skip_card_pressed)


## Shows [param model]'s item pick under [constant TITLE] ([method show_offers]), its outcome
## [param note] when not empty, else [method CombatResultsModel.pick_outcome].
func show_pick(
		model: CombatResultsModel,
		note: String = "",
		seat_run: SeatRun = null,
		catalog: EffectCatalog.Index = null,
		ids: InstanceIdAllocator = null,
) -> void:
	var detail: String = ""
	if model.pick != null:
		detail = ItemPickReward.SLOT_DETAILS.get(model.pick.slot, "Choose an item, or skip")
	var outcome: String = model.pick_outcome() if note.is_empty() else note
	show_offers(model.pick, model.offers, TITLE, detail, outcome, seat_run, catalog, ids)


## Shows [param pick] under [param title]: [param detail] and the offers, whose definitions are
## [param definitions], while it is open; else [param outcome]. Hidden with no pick. Each weapon's
## card names who of [param seat_run]'s living units can wield it, read from [param catalog] and
## named through [param ids]; [param seat_run] null names no one.
func show_offers(
		pick: ItemPick,
		definitions: Array[ItemDefinition],
		title: String,
		detail: String,
		outcome: String,
		seat_run: SeatRun = null,
		catalog: EffectCatalog.Index = null,
		ids: InstanceIdAllocator = null,
) -> void:
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	visible = pick != null
	if pick == null:
		return
	_title_label.text = title
	_detail_label.text = detail
	var is_open: bool = not pick.is_resolved
	_cards.visible = is_open
	_skip_card.visible = is_open
	_detail_label.visible = is_open
	_outcome_label.visible = not is_open
	_outcome_label.text = outcome
	if not is_open:
		return
	for index: int in pick.offers.size():
		var card: RewardCard = CARD_SCENE.instantiate()
		_cards.add_child(card)
		var definition: ItemDefinition = (
				definitions[index] if index < definitions.size() else null
		)
		card.show_item(definition, pick.offers[index].definition_id, seat_run, catalog, ids)
		card.pressed.connect(_on_card_pressed.bind(index))
	_link_focus()


## Gives focus to offer [param index]'s card, else the first; returns whether one took it.
func focus_first(index: int = 0) -> bool:
	var cards: Array[RewardCard] = get_offer_cards()
	if cards.is_empty() or not _cards.visible:
		return false
	cards[clampi(index, 0, cards.size() - 1)].grab_focus()
	return true


## The offer cards shown, in offer order, for the picker and tests.
func get_offer_cards() -> Array[RewardCard]:
	var cards: Array[RewardCard] = []
	for child: Node in _cards.get_children():
		if child is RewardCard and not child.is_queued_for_deletion():
			cards.append(child as RewardCard)
	return cards


## The index of the offer whose card has focus; -1 when none has.
func get_focused_index() -> int:
	var cards: Array[RewardCard] = get_offer_cards()
	for index: int in cards.size():
		if cards[index].has_focus():
			return index
	return -1


## The cards then Skip, in order: the row the picker links down from.
func get_row() -> Array[Control]:
	var row: Array[Control] = []
	for card: RewardCard in get_offer_cards():
		row.append(card)
	row.append(_skip_card)
	return row


## The Skip card, for the picker and tests.
func get_skip_button() -> RewardSkipCard:
	return _skip_card


## The title as shown, for tests.
func get_title() -> String:
	return _title_label.text


## The line under the title as shown, for tests; empty once the pick is settled.
func get_detail() -> String:
	return _detail_label.text if _detail_label.visible else ""


## The outcome line as shown, for tests; empty while the pick is open.
func get_outcome_text() -> String:
	return _outcome_label.text if _outcome_label.visible else ""


# The cards then Skip as one row: left and right step along it and stop at its ends.
func _link_focus() -> void:
	var row: Array[Control] = get_row()
	for i: int in row.size():
		var control: Control = row[i]
		var self_path: NodePath = control.get_path_to(control)
		control.focus_neighbor_left = control.get_path_to(row[maxi(i - 1, 0)])
		control.focus_neighbor_right = control.get_path_to(row[mini(i + 1, row.size() - 1)])
		control.focus_neighbor_top = self_path
		control.focus_neighbor_bottom = self_path
		control.focus_previous = control.focus_neighbor_left
		control.focus_next = control.focus_neighbor_right


func _on_card_pressed(index: int) -> void:
	offer_chosen.emit(index)


func _on_skip_card_pressed() -> void:
	skip_chosen.emit()
