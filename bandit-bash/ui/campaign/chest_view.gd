# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     chest_view.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name ChestView
extends VBoxContainer
## One seat's Treasure chest as the [TreasureScreen] shows it (the Treasure boards): its tier as a
## kicker over its size, then a panel with the chest's [Emblem] (haloed once taken), its heirloom
## as an [HeirloomOfferCard] row or its Legendary item as an [ItemOfferCard], the gold it adds and
## whether it was given up. While shut (RF-097) it shows none of that, only that it is shut; the
## screen reveals it on the player's open, before the take. A click on the chest emits
## [signal chest_pressed]. Each [enum Look] draws its own art when set ([member shut_art]), else
## the emblem's glyph. The cards take no focus or clicks (the screen's button takes the chest), so
## the screen calls [method show_names_tip] while it has focus. Children the screen's scene adds
## under it (its status and buttons) move into the panel's foot at ready. Reads no input.
##
## @tutorial(RF-034): docs/design/rebalance-and-features.md

## The chest's look, each with its own art (the [code]*_art[/code] exports).
enum Look {
	## Shut: nothing inside shows.
	SHUT = 0,
	## Opening: drawn while the open plays.
	OPENING = 1,
	## Open: what's inside shows, taken or not.
	OPEN = 2,
}

## The player clicked the chest: the screen opens it, or takes it once open.
signal chest_pressed

## The heirloom row's kicker before the chest is taken (P24 281).
const HEIRLOOM_KICKER: String = "Heirloom"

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

## The chest's picture while shut. [b]Unset:[/b] the emblem's glyph, as for every look until the
## chest art arrives.
@export var shut_art: Texture2D = null:
	set(value):
		shut_art = value
		if is_node_ready():
			show_look(_look)

## The chest's picture while the open plays. [b]Unset:[/b] [member open_art], else the glyph.
@export var opening_art: Texture2D = null:
	set(value):
		opening_art = value
		if is_node_ready():
			show_look(_look)

## The chest's picture once open. [b]Unset:[/b] the emblem's glyph.
@export var open_art: Texture2D = null:
	set(value):
		open_art = value
		if is_node_ready():
			show_look(_look)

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

var _look: Look = Look.OPEN

@onready var _kicker_label: Label = %Kicker
@onready var _size_label: Label = %SizeLabel
@onready var _panel: PanelContainer = %Panel
@onready var _chest_button: Button = %ChestButton
@onready var _emblem: Emblem = %ChestEmblem
@onready var _shut_note: VBoxContainer = %ShutNote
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
	_chest_button.pressed.connect(_on_chest_button_pressed)
	show_look(_look)
	# The size reads in the text token, as the board's title does (P24 280).
	_size_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.TEXT))
	_kicker_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.TEXT_MUTED))
	# The screen's own nodes are the ones this scene doesn't own.
	for child: Node in get_children():
		if child.owner != self:
			child.reparent(_foot, false)


## Shows [param chest] from [param catalog]; nothing for null. Its item's card shows who of
## [param seat_run]'s living units can use it, named through [param ids]; [param seat_run] null
## shows no one. A chest neither taken nor [param is_revealed] shows shut, its contents hidden;
## the chest can be clicked until it is settled.
func show_chest(
		chest: TreasureChest,
		catalog: EffectCatalog.Index,
		seat_run: SeatRun = null,
		ids: InstanceIdAllocator = null,
		is_revealed: bool = true,
) -> void:
	if chest == null:
		_kicker_label.text = ""
		_size_label.text = "No chest"
		_heirloom_card.visible = false
		_item_card.visible = false
		_gold_row.visible = false
		_shut_note.visible = false
		_emblem.is_glowing = false
		_chest_button.disabled = true
		_state_label.text = ""
		return
	_kicker_label.text = chest.tier.capitalize()
	_size_label.text = "%s chest" % [chest.size_name()]
	var is_taken: bool = chest.is_resolved and chest.is_taken
	var is_shut: bool = not is_taken and not is_revealed
	show_look(Look.SHUT if is_shut else Look.OPEN)
	_emblem.is_glowing = is_taken
	_emblem.is_muted = chest.is_resolved and not chest.is_taken
	_chest_button.disabled = chest.is_resolved
	_shut_note.visible = is_shut and not chest.is_resolved
	_heirloom_card.visible = not is_shut and not chest.heirloom_id.is_empty()
	if _heirloom_card.visible:
		_heirloom_card.show_heirloom(catalog.heirloom(chest.heirloom_id), chest.heirloom_id, "")
		_heirloom_card.show_kicker(TAKEN_HEIRLOOM_KICKER if is_taken else HEIRLOOM_KICKER)
	_item_card.visible = not is_shut and chest.item != null
	if _item_card.visible:
		_item_card.show_item(
				catalog.item(chest.item.definition_id), chest.item.definition_id, seat_run, catalog,
				ids
		)
	_gold_row.visible = not is_shut and chest.gold > 0
	_gold_label.text = "+%d" % [chest.gold]
	# A taken chest has no state line: the screen's "Took ..." says it (P24 282).
	_state_label.text = "Left closed." if chest.is_resolved and not chest.is_taken else ""
	if not is_shut and chest.heirloom_id.is_empty() and chest.item == null and chest.gold <= 0:
		_state_label.text = "It's empty."
	_state_label.visible = not _state_label.text.is_empty()


## Draws [param look]: its art when set, else the emblem's glyph.
func show_look(look: Look) -> void:
	_look = look
	if not is_node_ready():
		return
	var art: Texture2D = shut_art
	match look:
		Look.OPENING:
			art = opening_art if opening_art != null else open_art
		Look.OPEN:
			art = open_art
	_emblem.texture = art


## The look drawn now.
func get_look() -> Look:
	return _look


## Whether the chest shows shut, its contents hidden, for tests.
func is_shut() -> bool:
	return _look == Look.SHUT


## What's inside as shown, top to bottom (the heirloom or item card, the gold row, the state
## line): what rises in as the chest opens. Empty while shut.
func get_contents() -> Array[Control]:
	var shown: Array[Control] = []
	for part: Control in [_heirloom_card, _item_card, _gold_row, _state_label]:
		if part.visible:
			shown.append(part)
	return shown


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
## is unsettled with something in it, or once taken.
func get_state_text() -> String:
	return _state_label.text


## The chest's emblem, for tests: haloed once taken.
func get_emblem() -> Emblem:
	return _emblem


## The chest itself as a button, clicked to open or take it; disabled once the chest is settled.
func get_chest_button() -> Button:
	return _chest_button


## The heirloom card, for tests; hidden when the chest holds an item instead.
func get_heirloom_card() -> HeirloomOfferCard:
	return _heirloom_card


## The Legendary item's card, for tests; hidden when the chest holds none.
func get_item_card() -> ItemOfferCard:
	return _item_card


func _on_chest_button_pressed() -> void:
	chest_pressed.emit()
