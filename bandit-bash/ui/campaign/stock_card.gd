# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     stock_card.gd
# Author:
# Created:  November 20, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name StockCard
extends Button
## One shop entry: a pressable card with its art in a 44-unit slot ([ItemArtSlot], its placeholder
## mark where there is none), its name and kind beside it, its details under them (an heirloom's or
## rune's effect text), for an item one line per effect, and its price for the seat at the bottom
## right ([ArmoryModel], [GuildhallModel]). An item's bottom left shows who can use it
## ([ItemUsableBy]), as on an [ItemOfferCard]; an heirloom or rune shows no such row.[br]
## An entry the seat can't buy ([method Armory.entry_problem]) says why, its lines muted, and is
## disabled and out of the focus order, as [HeirloomOfferCard] treats a refused heirloom.
## Pressing it (click, or accept while focused) asks to buy it; its view passes that on. Keyboard
## or pad focus lists the units that can wield it ([method ItemUsableBy.show_names_tip]). It
## reads no input action itself.
##
## @tutorial(RF-034): docs/design/rebalance-and-features.md

# The look of a refused entry's lines, in place of each label's own, and of its effect text's
# (the same muted 14-unit look, keywords still coloured).
const _REFUSED_STYLE: StringName = &"MutedLabel"
const _REFUSED_TEXT_STYLE: StringName = &"EffectTextMuted"

## The card's width and least height: three in a row beside the Armory's item pane at 1280×720.
## Taller content makes it taller. Its wrapped lines are set 24 units narrower in the scene.[br]
## [b]Units:[/b] base units. [b]0:[/b] sized by its content alone.
@export var card_size: Vector2 = Vector2(240.0, 84.0):
	set(value):
		card_size = value
		if not is_node_ready():
			return
		fit_content()

## The entry's index in its stock's entries, by [method show_entry]; -1 before it.
var entry_index: int = -1

## The entry's name, by [method show_entry]; empty before it.
var entry_name: String = ""

## Why the seat can't buy it, by [method show_entry]. [b]Empty:[/b] it can.
var problem: String = ""

# Each line's look as the scene sets it, put back when an entry can be bought again.
var _styles: Dictionary[Control, StringName] = {}

@onready var _content: MarginContainer = %Content
@onready var _art_slot: ItemArtSlot = %ArtSlot
@onready var _name_label: Label = %EntryName
@onready var _kind_label: Label = %Kind
@onready var _details_text: EffectText = %Details
@onready var _effects_text: EffectText = %Effects
@onready var _price_label: Label = %Price
@onready var _problem_label: Label = %Problem
@onready var _usable_by: ItemUsableBy = %UsableBy


func _ready() -> void:
	for line: Control in _lines():
		_styles[line] = line.theme_type_variation
	_content.minimum_size_changed.connect(fit_content)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	fit_content()


## Shows entry [param index] of the stock: [param title] and [param kind] (empty: no kind line)
## beside [param entry_icon] (null: the placeholder mark), [param details] and [param price],
## refused for [param refusal] when that isn't empty. Call it once the card is in the tree.
func show_entry(
		index: int,
		title: String,
		details: String,
		price: String,
		entry_icon: Texture2D,
		refusal: String,
		kind: String = "",
) -> void:
	if not is_node_ready():
		push_error("StockCard: show_entry before the card is in the tree - %s" % [title])
		return
	entry_index = index
	entry_name = title
	problem = refusal
	_name_label.text = title
	_kind_label.text = kind
	_kind_label.visible = not kind.is_empty()
	_details_text.marked_text = details
	_details_text.visible = not details.is_empty()
	_effects_text.marked_text = ""
	_effects_text.visible = false
	_price_label.text = price
	_problem_label.text = "Can't buy: %s." % [refusal]
	_problem_label.visible = not refusal.is_empty()
	_art_slot.show_art(entry_icon)
	disabled = not refusal.is_empty()
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	for line: Control in _lines():
		var refused: StringName = _REFUSED_TEXT_STYLE if line is EffectText else _REFUSED_STYLE
		line.theme_type_variation = refused if disabled else _styles[line]


## Shows the item [param definition]'s effect lines under its details, and who of
## [param seat_run]'s living units can use it, read from [param catalog] and named through
## [param ids] (null: by unit type), as an [ItemOfferCard] does. Not called, or called with a
## null [param definition]: no lines and no row, as for an heirloom (whose text is its details)
## or a rune. Call it after [method show_entry], which clears both.
func show_users(
		definition: ItemDefinition,
		seat_run: SeatRun,
		catalog: EffectCatalog.Index,
		ids: InstanceIdAllocator = null,
) -> void:
	if not is_node_ready():
		push_error("StockCard: show_users before the card is in the tree - %s" % [entry_name])
		return
	var effects: PackedStringArray = (
			PackedStringArray() if definition == null else definition.describe_marked()
	)
	_effects_text.marked_text = "\n".join(effects)
	_effects_text.visible = not effects.is_empty()
	_usable_by.show_users(definition, seat_run, catalog, ids)
	if has_focus():
		_usable_by.show_names_tip()


## Its lines as shown, for tests: name, kind, then each line of its details and its effects, its
## price and why it can't be bought.
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	for line: Control in _lines():
		if not line.visible:
			continue
		var text: EffectText = line as EffectText
		var shown: String = text.get_plain_text() if text != null else (line as Label).text
		lines.append_array(shown.split("\n"))
	return lines


## The art shown; null for an entry with none, which shows the placeholder mark.
func get_entry_icon() -> Texture2D:
	return _art_slot.get_art()


## The 44-unit art slot.
func get_art_slot() -> ItemArtSlot:
	return _art_slot


## Who can use the item, at the card's bottom right; hidden for an heirloom or rune.
func get_usable_by() -> ItemUsableBy:
	return _usable_by


## Sizes the card to its content now: [member card_size]'s width, and its height or the content's,
## whichever is taller. The button doesn't lay its content out itself, so a change to the content's
## least size calls this a frame later; a layout read in the same frame (as tests do) calls it.
func fit_content() -> void:
	custom_minimum_size = Vector2(
			card_size.x, maxf(card_size.y, _content.get_combined_minimum_size().y)
	)


func _lines() -> Array[Control]:
	return [_name_label, _kind_label, _details_text, _effects_text, _price_label, _problem_label]


func _on_focus_entered() -> void:
	_usable_by.show_names_tip()


func _on_focus_exited() -> void:
	_usable_by.hide_tip()
