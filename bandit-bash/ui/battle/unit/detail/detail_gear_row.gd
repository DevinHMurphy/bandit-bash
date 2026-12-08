# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     detail_gear_row.gd
# Author:
# Created:  November 19, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name DetailGearRow
extends HBoxContainer
## One gear slot's card in the [UnitDetailPanel] (CUnitDetail6): the slot's name, the item's icon
## in its [RarityArtFrame], its name (a weapon's led by its profile's [ProfileMark] icon in its
## unit's side's text colour, none for None; a default weapon's with its [DefaultTag]), its rarity
## line, then the weapon's profile or the item's effect text, a consumable's uses, and in Extended
## details its rows. The card takes the item's rarity look ([RarityStyle], [RarityCardFrame]); an
## empty slot shows the art slot's dashed edge and [member empty_text]. Holds no rules.[br]
## While it shows text it is a focus stop the panel steps keys and pads through (the mouse never
## focuses it), so key or pad focus shows its keywords beside it ([EffectText]); it draws the
## theme's focus look ([code]Button[/code]'s [code]focus[/code] style) on its edge while focused.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The name shown when the slot holds nothing.
@export var empty_text: String = "Empty"

## How far the card sits inside the row's edge, where the focus outline draws, on every side, so
## the outline never touches the card; the style guide's row gap.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] the card reaches the edge, under the outline.
@export_range(0.0, 16.0, 1.0) var focus_inset: float = 4.0

var _card: UnitDetailViewModel.GearCard = null

@onready var _inset: MarginContainer = %Inset
@onready var _panel: PanelContainer = %Card
@onready var _frame: RarityCardFrame = %Frame
@onready var _heading: Label = %Heading
@onready var _art: RarityArtFrame = %Art
@onready var _item: Label = %Item
@onready var _default_tag: DefaultTag = %DefaultTag
@onready var _rarity: Label = %Rarity
@onready var _detail: EffectText = %Detail
# ASSUMPTION: (P24 469) the icon leads the name at 16 in the side's text colour, the size and
# colour CUnitDetail6 draws it in its rule box.
@onready var _mark: ProfileMark = %ProfileMark
@onready var _uses: Label = %Uses
@onready var _extended: DetailExtendedRows = %Extended


func _ready() -> void:
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_inset.add_theme_constant_override(side, roundi(focus_inset))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	if has_focus(true):
		draw_style_box(get_theme_stylebox(&"focus", &"Button"), Rect2(Vector2.ZERO, size))


## Shows [param heading] with [param item_icon], [param item_name] and [param detail] under it,
## its keywords coloured ([EffectTerms] markup); an empty name shows the empty slot, a null icon
## the placeholder mark, and an empty detail hides its line and makes the row no focus stop. A
## weapon's [param profile] icon leads its name in [param side]'s text colour; None, or neither
## side, shows none. [param is_default]: the unit's default weapon, so the [DefaultTag] shows.
## The card takes no rarity look; [method show_card] gives it one.
func show_gear(
		heading: String,
		item_name: String,
		detail: String,
		item_icon: Texture2D = null,
		side: CombatFact.CombatSide = CombatFact.CombatSide.NONE,
		profile: WeaponProfile.Profile = WeaponProfile.Profile.NONE,
		is_default: bool = false,
) -> void:
	var card: UnitDetailViewModel.GearCard = UnitDetailViewModel.GearCard.new()
	card.slot = heading
	card.name = item_name
	card.icon = item_icon
	_show(card, detail, side, profile, is_default, false, false)


## Shows [param card] with [param detail] under its name (its profile or effects, keywords marked),
## in its rarity's look; a weapon card's profile icon takes [param side]'s colour, and
## [param is_extended] adds the card's Extended rows.
func show_card(
		card: UnitDetailViewModel.GearCard,
		detail: String,
		side: CombatFact.CombatSide,
		is_extended: bool,
) -> void:
	var line: UnitDetailViewModel.WeaponLine = card.weapon
	var profile: WeaponProfile.Profile = WeaponProfile.Profile.NONE
	if line != null:
		profile = line.triangle_profile
	_show(card, detail, side, profile, line != null and line.is_default, is_extended, true)


## The card shown; null before a show.
func get_card() -> UnitDetailViewModel.GearCard:
	return _card


## The rarity look the card shows ([enum RarityStyle.Look]).
func get_look() -> RarityStyle.Look:
	return _frame.look


## The card's band and glow, for tests.
func get_card_frame() -> RarityCardFrame:
	return _frame


## The icon's frame, for tests of its corners and gem.
func get_art_frame() -> RarityArtFrame:
	return _art


## Whether the empty slot's dashed edge shows, for tests.
func is_empty_shown() -> bool:
	return _art.get_state() == ItemArtSlot.State.EMPTY


## The profile icon beside the item's name, for tests; shown only on a weapon's card.
func get_profile_mark() -> ProfileMark:
	return _mark


## Whether the [DefaultTag] shows by the item's name, for tests.
func is_default_tag_shown() -> bool:
	return _default_tag.visible


## The icon shown, for tests; null while hidden or the placeholder.
func get_icon() -> Texture2D:
	return _art.get_art()


## The detail text, for tests of its keywords and tooltips.
func get_effect_text() -> EffectText:
	return _detail


## The Extended rows, for tests.
func get_extended_rows() -> DetailExtendedRows:
	return _extended


## Its lines as shown, for tests: heading, item, detail (its words, without keyword tags), rarity
## line, uses line.
func get_texts() -> PackedStringArray:
	return PackedStringArray([
		_heading.text, _item.text, _detail.get_plain_text(), _rarity.text, _uses.text,
	])


# Draws card; has_look gives it its rarity's look and line, else the plain card.
func _show(
		card: UnitDetailViewModel.GearCard,
		detail: String,
		side: CombatFact.CombatSide,
		profile: WeaponProfile.Profile,
		is_default: bool,
		is_extended: bool,
		has_look: bool,
) -> void:
	_card = card
	var is_empty: bool = card.is_empty()
	var look: RarityStyle.Look = RarityStyle.Look.NONE
	if has_look and not is_empty:
		look = RarityStyle.look_of(card.rarity)
	_panel.theme_type_variation = &"DetailCardEmpty" if is_empty else &"DetailCard"
	_frame.look = look
	# ASSUMPTION: (P24 409) the item's icon stands in for its type's glyph.
	_frame.glyph = null if is_empty or not has_look else card.icon
	_heading.text = card.slot
	_item.text = empty_text if is_empty else card.name
	_item.theme_type_variation = &"DetailCardNote" if is_empty else &"DetailCardName"
	_art.look = look
	_art.is_rounded = card.weapon == null
	if is_empty:
		_art.show_empty()
	else:
		_art.show_art(card.icon)
	_default_tag.visible = is_default and not is_empty
	var is_written: bool = has_look and not is_empty
	_rarity.text = RarityStyle.line_text(card.rarity, card.kind) if is_written else ""
	_rarity.theme_type_variation = RarityStyle.line_type(look)
	_rarity.visible = not _rarity.text.is_empty()
	_detail.marked_text = detail
	_detail.visible = not detail.is_empty()
	_mark.show_mark(side, profile)
	_mark.visible = not is_empty and _mark.is_shown()
	_uses.text = card.uses_text()
	_uses.visible = not _uses.text.is_empty()
	var rows: Array[UnitDetailViewModel.DetailRow] = []
	if is_extended:
		rows = card.extended
	_extended.show_rows(rows)
	focus_mode = Control.FOCUS_ALL if _detail.visible else Control.FOCUS_NONE
