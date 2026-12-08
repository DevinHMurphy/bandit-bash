# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     chest_view.gd
# Author:
# Created:  November 19, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name ChestView
extends VBoxContainer
## One seat's Treasure chest as the [TreasureScreen] shows it (the Treasure boards): its tier as a
## kicker over its size, then a panel with the chest's [Emblem] (haloed once taken), its heirloom
## as an [HeirloomOfferCard] row or its Legendary item as an [ItemOfferCard], the gold it adds and
## whether it was given up. What's inside shows before it is opened: the chest is rolled
## on entry (heirlooms.md). The cards only show here: they take no focus and no clicks, as the
## screen's Open takes the chest, so the screen calls [method show_names_tip] while Open has
## focus. Children the screen's scene adds under it (its status and buttons) move into the panel's
## foot at ready. Reads no input.
##
## @tutorial(RF-034): docs/design/rebalance-and-features.md

## The heirloom row's kicker while the chest is shut.
const HEIRLOOM_KICKER: String = "Heirloom"  # ASSUMPTION: (P24 281)

## The heirloom row's kicker once the chest was taken, as the TreasureOpen board has it.
const TAKEN_HEIRLOOM_KICKER: String = "New heirloom"

## The least width of the chest's panel, so a card and its lines fit at 1280×720.[br]
## [b]Units:[/b] base units. [b]0:[/b] as wide as its content.
@export var panel_width: float = 500.0:
	set(value):
		panel_width = value
		if not is_node_ready():
			return
		_panel.custom_minimum_size.x = panel_width

# Beside the card (P15 question 26); RF-034 says only that the tooltip shows. Below, it would cover
# the gold line while Open has focus, which it has on entry.
## Which side of the item card's who-can-use row the wielders' names open on
## ([member ItemUsableBy.tooltip_side]). [b]Bottom:[/b] over the gold and state lines.
@export var names_side: Side = SIDE_RIGHT:
	set(value):
		names_side = value
		if not is_node_ready():
			return
		_item_card.get_usable_by().tooltip_side = names_side

@onready var _kicker_label: Label = %Kicker
@onready var _size_label: Label = %SizeLabel
@onready var _panel: PanelContainer = %Panel
@onready var _emblem: Emblem = %ChestEmblem
@onready var _heirloom_card: HeirloomOfferCard = %HeirloomCard
@onready var _item_card: ItemOfferCard = %ItemCard
@onready var _gold_row: PanelContainer = %GoldRow
@onready var _gold_label: Label = %GoldAmount
@onready var _state_label: Label = %StateLabel
@onready var _foot: VBoxContainer = %Foot


func _ready() -> void:
	_panel.custom_minimum_size.x = panel_width
	_item_card.get_usable_by().tooltip_side = names_side
	for card: Button in [_heirloom_card, _item_card]:
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# ASSUMPTION: (P24 280) the size reads in the text token, as the board's title does.
	_size_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.TEXT))
	_kicker_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.TEXT_MUTED))
	# The screen's own nodes are the ones this scene doesn't own.
	for child: Node in get_children():
		if child.owner != self:
			child.reparent(_foot, false)


## Shows [param chest] from [param catalog]; nothing for null. Its item's card shows who of
## [param seat_run]'s living units can use it, named through [param ids]; [param seat_run] null
## shows no one.
func show_chest(
		chest: TreasureChest,
		catalog: EffectCatalog.Index,
		seat_run: SeatRun = null,
		ids: InstanceIdAllocator = null,
) -> void:
	if chest == null:
		_kicker_label.text = ""
		_size_label.text = "No chest"
		_heirloom_card.visible = false
		_item_card.visible = false
		_gold_row.visible = false
		_emblem.is_glowing = false
		_state_label.text = ""
		return
	_kicker_label.text = chest.tier.capitalize()
	_size_label.text = "%s chest" % [chest.size_name()]
	var is_taken: bool = chest.is_resolved and chest.is_taken
	_emblem.is_glowing = is_taken
	_emblem.is_muted = chest.is_resolved and not chest.is_taken
	_heirloom_card.visible = not chest.heirloom_id.is_empty()
	if _heirloom_card.visible:
		_heirloom_card.show_heirloom(catalog.heirloom(chest.heirloom_id), chest.heirloom_id, "")
		_heirloom_card.show_kicker(TAKEN_HEIRLOOM_KICKER if is_taken else HEIRLOOM_KICKER)
	_item_card.visible = chest.item != null
	if chest.item != null:
		_item_card.show_item(
				catalog.item(chest.item.definition_id), chest.item.definition_id, seat_run, catalog,
				ids
		)
	_gold_row.visible = chest.gold > 0
	_gold_label.text = "+%d" % [chest.gold]
	# ASSUMPTION: (P24 282) a taken chest has no state line: the screen's "Took ..." says it.
	_state_label.text = "Left closed." if chest.is_resolved and not chest.is_taken else ""
	if chest.heirloom_id.is_empty() and chest.item == null and chest.gold <= 0:
		_state_label.text = "It's empty."
	_state_label.visible = not _state_label.text.is_empty()


## Names every unit that can wield the chest's Legendary weapon in a tooltip by its card, for the
## screen's Open button's focus. Does nothing when the chest holds no item, or one any unit can
## use, whose card says so in words ([method ItemUsableBy.show_names_tip]).
func show_names_tip() -> void:
	if _item_card.is_visible_in_tree():
		_item_card.get_usable_by().show_names_tip()


## Hides the wielders' tooltip.
func hide_names_tip() -> void:
	_item_card.get_usable_by().hide_tip()


## The size line as shown, such as [code]Large chest[/code], for tests.
func get_size_text() -> String:
	return _size_label.text


## The tier over it, such as [code]Rare[/code] (drawn in capitals), for tests.
func get_kicker_text() -> String:
	return _kicker_label.text


## The gold the chest adds as shown, such as [code]+41[/code]; empty when it adds none.
func get_gold_text() -> String:
	return _gold_label.text if _gold_row.visible else ""


## The state line, [code]Left closed.[/code] or [code]It's empty.[/code]; empty while the chest
## is shut or once taken.
func get_state_text() -> String:
	return _state_label.text


## The chest's emblem, for tests: haloed once taken.
func get_emblem() -> Emblem:
	return _emblem


## The heirloom card, for tests; hidden when the chest holds an item instead.
func get_heirloom_card() -> HeirloomOfferCard:
	return _heirloom_card


## The Legendary item's card, for tests; hidden when the chest holds none.
func get_item_card() -> ItemOfferCard:
	return _item_card
