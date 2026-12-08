# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     guildhall_stock_view.gd
# Author:
# Created:  November 20, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name GuildhallStockView
extends VBoxContainer
## The Guildhall's stock for one seat: a row of [GuildhallRecruitCard]s, each previewing the
## recruit as it would join that seat's army ([method Guildhall.recruit_for]), over a row of rune
## [StockCard]s, each card priced; a sold or refused entry says why on its card.
##
## Pressing a card asks to buy its entry ([signal entry_pressed]); the screen opens the purchase.
## The rows wrap when the stock is wide (Guild Charter, co-op). Focus moves between the enabled
## cards by the GUI's own neighbours (key, d-pad, stick), so a refused card is skipped. A Steam
## name that arrives late redraws, in place, each card whose refusal names its player ("bought
## by"). It reads no input action itself.

## The player pressed the card of stock entry [param index].
signal entry_pressed(index: int)

const _RECRUIT_SCENE: PackedScene = preload("res://ui/campaign/guildhall_recruit_card.tscn")
const _RUNE_SCENE: PackedScene = preload("res://ui/campaign/stock_card.tscn")

## The gap between two cards, and between a row's label and its cards.[br]
## [b]Units:[/b] base units. [b]0:[/b] touching.
@export_range(0.0, 64.0, 1.0) var gap: float = 8.0

## Each rune's icon on its card, by its [RuneDefinition] id ([code]mend[/code]).[br]
## [b]Empty, or a rune missing:[/b] its card shows no icon.
@export var rune_icons: Dictionary[String, Texture2D] = {}

var _cards: Array[Button] = []
var _indexes: Dictionary[Button, int] = {}

# What show_stock last showed, each card's refusal read again from it when Steam reports a name
# late; null before it.
var _run: CampaignRunState = null
var _seat: int = CampaignData.HOST_SEAT
var _catalog: EffectCatalog.Index = null


# Follows late Steam names while in the tree, so a view taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## Shows the stock of [param run]'s Guildhall for seat [param seat], from [param catalog]: each
## entry's card, refused for [method GuildhallModel.entry_refusal] (a teammate's purchase reads
## "bought by" them). Nothing for no stock.
func show_stock(run: CampaignRunState, seat: int, catalog: EffectCatalog.Index) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_cards.clear()
	_indexes.clear()
	_run = run
	_seat = seat
	_catalog = catalog
	var stock: GuildhallStock = GuildhallStock.pending(run)
	if stock == null:
		return
	var recruits: HFlowContainer = _row("Recruits")
	for index: int in stock.indexes_of(GuildhallStock.CATEGORY_RECRUIT):
		var offer: RecruitOffer = Guildhall.recruit_for(run, seat, index, catalog)
		if offer == null:
			continue
		var card: GuildhallRecruitCard = _RECRUIT_SCENE.instantiate()
		recruits.add_child(card)
		card.show_recruit(offer, catalog)
		_show_price(card, index, run, seat, catalog)
		_add(card, index)
	var runes: HFlowContainer = _row("Runes")
	for index: int in stock.indexes_of(GuildhallStock.CATEGORY_RUNE):
		var card: StockCard = _RUNE_SCENE.instantiate()
		runes.add_child(card)
		_show_rune(card, index, stock.entries[index], run, seat, catalog)
		_add(card, index)


## The cards shown, recruits then runes, in stock order.
func get_cards() -> Array[Button]:
	return _cards.duplicate()


## The card of stock entry [param index]; null when none shows it.
func card_for(index: int) -> Button:
	for card: Button in _cards:
		if _indexes[card] == index:
			return card
	return null


## The first card that can be pressed; null when every entry is refused.
func first_enabled() -> Button:
	for card: Button in _cards:
		if not card.disabled:
			return card
	return null


# A labelled row of wrapping cards, added to this view; returns the cards' container.
func _row(title: String) -> HFlowContainer:
	var label: Label = Label.new()
	label.theme_type_variation = &"HeaderLabel"
	label.text = title
	add_child(label)
	var cards: HFlowContainer = HFlowContainer.new()
	cards.add_theme_constant_override(&"h_separation", roundi(gap))
	cards.add_theme_constant_override(&"v_separation", roundi(gap))
	add_child(cards)
	return cards


func _add(card: Button, index: int) -> void:
	card.pressed.connect(_on_card_pressed.bind(index))
	_cards.append(card)
	_indexes[card] = index


# Draws stock entry index of run's price and refusal for seat on the recruit's card.
func _show_price(
		card: GuildhallRecruitCard,
		index: int,
		run: CampaignRunState,
		seat: int,
		catalog: EffectCatalog.Index
) -> void:
	card.show_price(
			GuildhallModel.entry_price_text(run, seat, index, catalog),
			GuildhallModel.entry_refusal(run, seat, index, catalog)
	)


# Draws entry, the rune of stock entry index of run, on card for seat: its words, icon
# (rune_icons), price and refusal.
func _show_rune(
		card: StockCard,
		index: int,
		entry: GuildhallStock.Entry,
		run: CampaignRunState,
		seat: int,
		catalog: EffectCatalog.Index
) -> void:
	var icon: Texture2D = rune_icons.get(entry.definition_id, null)
	card.show_entry(
			index,
			GuildhallModel.rune_name(entry.definition_id, catalog),
			GuildhallModel.rune_details(entry.definition_id, catalog),
			GuildhallModel.entry_price_text(run, seat, index, catalog),
			icon,
			GuildhallModel.entry_refusal(run, seat, index, catalog)
	)


func _on_card_pressed(index: int) -> void:
	entry_pressed.emit(index)


# Steam reported a name late: each card whose refusal now reads otherwise ("bought by" a player
# whose name arrived) again, in place. Such a card is refused, so never focused.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	var stock: GuildhallStock = GuildhallStock.pending(_run) if _run != null else null
	if stock == null:
		return
	for card: Button in _cards:
		if not is_instance_valid(card):
			continue
		var index: int = _indexes[card]
		if index < 0 or index >= stock.entries.size():
			continue
		var refusal: String = GuildhallModel.entry_refusal(_run, _seat, index, _catalog)
		var recruit: GuildhallRecruitCard = card as GuildhallRecruitCard
		var rune: StockCard = card as StockCard
		if recruit != null and refusal != recruit.problem:
			_show_price(recruit, index, _run, _seat, _catalog)
		elif rune != null and refusal != rune.problem:
			_show_rune(rune, index, stock.entries[index], _run, _seat, _catalog)
