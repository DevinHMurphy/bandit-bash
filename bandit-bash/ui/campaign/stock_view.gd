# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     stock_view.gd
# Author:
# Created:  November 20, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name StockView
extends VBoxContainer
## The Armory's stock as rows of categories ([member row_layout]), each a label over its
## [StockCard]s, priced for one seat; a sold or refused entry says why on its card, and an item's
## card shows who of the seat's living units can use it ([ItemUsableBy]). A category that would
## make its row wider than [member max_row_width] starts a row of its own (a co-op stock's extra
## cards).
##
## Pressing a card asks to buy its entry ([signal entry_pressed]); the screen opens the purchase.
## Focus moves between the enabled cards by the GUI's own neighbours (key, d-pad, stick), so a
## refused card is skipped. A Steam name that arrives late redraws, in place, each card whose
## refusal names its player ("bought by"). It reads no input action itself.

## The player pressed the card of stock entry [param index].
signal entry_pressed(index: int)

const _CARD_SCENE: PackedScene = preload("res://ui/campaign/stock_card.tscn")

## Which categories share each row, top to bottom, by [ArmoryStock]'s category ids. A category in
## no row isn't shown. [b]Empty:[/b] nothing is shown.
@export var row_layout: Array[PackedStringArray] = [
	PackedStringArray([ArmoryStock.CATEGORY_WEAPON]),
	PackedStringArray([ArmoryStock.CATEGORY_EQUIPMENT, ArmoryStock.CATEGORY_TRINKET]),
	PackedStringArray([ArmoryStock.CATEGORY_CONSUMABLE, ArmoryStock.CATEGORY_HEIRLOOM]),
]

## The gap between two categories on one row, and between cards.[br]
## [b]Units:[/b] base units. [b]0:[/b] touching.
@export_range(0.0, 64.0, 1.0) var gap: float = 16.0

# ASSUMPTION: the base viewport's 1280 less the Armory screen's 8-unit margins each side, with 24
# left for its scroll bar; no source sets the room the bar takes.
## The widest a row may grow: a category that would pass it starts the next row instead.[br]
## [b]Units:[/b] base units. [b]0:[/b] every category after a row's first wraps.
@export_range(0.0, 2560.0, 1.0) var max_row_width: float = 1240.0

var _cards: Array[StockCard] = []

# What show_stock last showed, each card's refusal read again from it when Steam reports a name
# late; null before it.
var _run: CampaignRunState = null
var _seat: int = CampaignData.HOST_SEAT
var _catalog: EffectCatalog.Index = null
var _ids: InstanceIdAllocator = null


# Follows late Steam names while in the tree, so a view taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## Shows the stock of [param run]'s Armory for seat [param seat], from [param catalog]: each
## entry's card, refused for [method ArmoryModel.entry_refusal] (a teammate's purchase reads
## "bought by" them), an item's naming its users through
## [param ids] (null: by unit type). Nothing for no stock. Call it once the view is in the tree.
func show_stock(
		run: CampaignRunState,
		seat: int,
		catalog: EffectCatalog.Index,
		ids: InstanceIdAllocator = null,
) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_cards.clear()
	_run = run
	_seat = seat
	_catalog = catalog
	_ids = ids
	var stock: ArmoryStock = ArmoryStock.pending(run)
	if stock == null:
		return
	var seat_run: SeatRun = run.seat_run(seat)
	for categories: PackedStringArray in row_layout:
		var row: HBoxContainer = _add_row()
		for category: String in categories:
			var indexes: PackedInt32Array = stock.indexes_of(category)
			if indexes.is_empty():
				continue
			var section: VBoxContainer = _add_section(
					row, category, indexes, stock, run, seat, seat_run, catalog, ids
			)
			if row.get_child_count() > 1 and row.get_combined_minimum_size().x > max_row_width:
				row.remove_child(section)
				row = _add_row()
				row.add_child(section)
		if row.get_child_count() == 0:
			remove_child(row)
			row.free()


## The cards shown, in stock order of the rows.
func get_cards() -> Array[StockCard]:
	return _cards.duplicate()


## The card of stock entry [param index]; null when none shows it.
func card_for(index: int) -> StockCard:
	for card: StockCard in _cards:
		if card.entry_index == index:
			return card
	return null


## The first card that can be pressed; null when every entry is refused.
func first_enabled() -> StockCard:
	for card: StockCard in _cards:
		if not card.disabled:
			return card
	return null


# A new empty row of sections, added under the last. In the tree before its cards are, as a card
# shows its entry only once it is ready.
func _add_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", roundi(gap))
	add_child(row)
	return row


# Adds to row the section of category, its label over the cards of its entries at indexes, and
# returns it.
func _add_section(
		row: HBoxContainer,
		category: String,
		indexes: PackedInt32Array,
		stock: ArmoryStock,
		run: CampaignRunState,
		seat: int,
		seat_run: SeatRun,
		catalog: EffectCatalog.Index,
		ids: InstanceIdAllocator
) -> VBoxContainer:
	var section: VBoxContainer = VBoxContainer.new()
	row.add_child(section)
	var label: Label = Label.new()
	label.theme_type_variation = &"HeaderLabel"
	label.text = ArmoryModel.CATEGORY_NAMES.get(category, category.capitalize())
	section.add_child(label)
	var cards: HBoxContainer = HBoxContainer.new()
	cards.add_theme_constant_override(&"separation", roundi(gap))
	section.add_child(cards)
	for index: int in indexes:
		var card: StockCard = _CARD_SCENE.instantiate()
		cards.add_child(card)
		_show_card(card, index, stock.entries[index], run, seat, seat_run, catalog, ids)
		card.pressed.connect(_on_card_pressed.bind(index))
		_cards.append(card)
	return section


# Draws entry, stock entry index of run, on card for seat (seat_run its part): its words, price
# and refusal, and an item's users named through ids.
func _show_card(
		card: StockCard,
		index: int,
		entry: ArmoryStock.Entry,
		run: CampaignRunState,
		seat: int,
		seat_run: SeatRun,
		catalog: EffectCatalog.Index,
		ids: InstanceIdAllocator
) -> void:
	card.show_entry(
			index,
			ArmoryModel.entry_name(entry, catalog),
			ArmoryModel.entry_details(entry, catalog),
			ArmoryModel.price_text(seat_run, entry, catalog),
			ArmoryModel.entry_icon(entry, catalog),
			ArmoryModel.entry_refusal(run, seat, index, catalog)
	)
	if not entry.is_heirloom():
		card.show_users(catalog.item(entry.definition_id), seat_run, catalog, ids)


func _on_card_pressed(index: int) -> void:
	entry_pressed.emit(index)


# Steam reported a name late: each card whose refusal now reads otherwise ("bought by" a player
# whose name arrived) again, in place. Such a card is refused, so never focused.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	var stock: ArmoryStock = ArmoryStock.pending(_run) if _run != null else null
	if stock == null:
		return
	var seat_run: SeatRun = _run.seat_run(_seat)
	for card: StockCard in _cards:
		if not is_instance_valid(card):
			continue
		var index: int = card.entry_index
		if index < 0 or index >= stock.entries.size():
			continue
		if ArmoryModel.entry_refusal(_run, _seat, index, _catalog) != card.problem:
			_show_card(card, index, stock.entries[index], _run, _seat, seat_run, _catalog, _ids)
