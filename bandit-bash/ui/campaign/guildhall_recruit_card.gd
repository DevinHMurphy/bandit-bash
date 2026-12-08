# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     guildhall_recruit_card.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name GuildhallRecruitCard
extends Button
## One recruit on sale at the Guildhall, as the board draws it: the unit's sprite in an art slot
## ([ItemArtSlot]), its type and prefix, its price, its trait with its level, the trait's effect in
## the game's own words ([method EffectDefinition.describe_marked], the "+" trait once upgraded),
## its stats in a well ([method UnitInstance.stats], so what it joins with) and the weapon it
## brings ([method GuildhallModel.brought_weapon]). A recruit the seat can't buy says why and is disabled
## and out of the focus order. Pressing it (click, or accept while focused) asks to recruit it;
## [GuildhallStockView] passes that on. It reads no input action itself.

## The unit sprites, by unit type, for the art slot.
@export var sprites: UnitSpriteTable = null

## The card's width and least height: three in a row at 1280×720. Taller content makes it
## taller. Its wrapped lines are set 28 units narrower in the scene, its margins.[br]
## [b]Units:[/b] base units. [b]0:[/b] sized by its content alone.
@export var card_size: Vector2 = Vector2(264.0, 0.0):
	set(value):
		card_size = value
		if not is_node_ready():
			return
		fit_content()

## The unit's name as the roster shows it ([method RecruitOfferCard.title_of]), by
## [method show_recruit]; empty before it.
var unit_title: String = ""

## Why the seat can't buy it, by [method show_price]. [b]Empty:[/b] it can.
var problem: String = ""

@onready var _content: MarginContainer = %Content
@onready var _art_slot: ItemArtSlot = %ArtSlot
@onready var _name_label: Label = %UnitName
@onready var _prefix_label: Label = %Prefix
@onready var _price_label: Label = %Price
@onready var _trait_label: Label = %TraitLine
@onready var _trait_text: EffectText = %TraitText
@onready var _stats: GridContainer = %Stats
@onready var _brings_label: Label = %Brings
@onready var _problem_label: Label = %Problem


func _ready() -> void:
	_content.minimum_size_changed.connect(fit_content)
	fit_content()


## Shows [param offer]'s unit and gear, read from [param catalog]: a type with no trait reads
## [constant RecruitOfferCard.NO_TRAIT_TEXT] and no effect line. Call it once the card is in the
## tree.
func show_recruit(offer: RecruitOffer, catalog: EffectCatalog.Index) -> void:
	if not is_node_ready():
		push_error("GuildhallRecruitCard: show_recruit before the card is in the tree")
		return
	var unit: UnitInstance = offer.unit
	unit_title = RecruitOfferCard.title_of(unit, catalog)
	var unit_type: UnitTypeDefinition = unit.definition(catalog)
	var type_name: String = unit.unit_type_id if unit_type == null else unit_type.display_name
	if unit.is_upgraded and unit_type != null and not unit_type.is_commander:
		type_name += "+"
	_name_label.text = type_name
	var prefix: UnitPrefixDefinition = (
			null if unit.prefix_id.is_empty() else catalog.unit_prefix(unit.prefix_id)
	)
	_prefix_label.text = "" if prefix == null else "%s (%+d)" % [prefix.display_name, prefix.tier]
	_prefix_label.visible = prefix != null
	_art_slot.show_art(
			null if sprites == null else sprites.sprite_for(unit.unit_type_id)
	)
	# ASSUMPTION: (P24 387) the game's trait name and level over the effect line; no board label.
	_trait_label.text = "%s · level %d" % [_trait_name(unit, unit_type), unit.level]
	var lines: PackedStringArray = []
	if unit_type != null and not unit_type.trait_name.is_empty():
		for effect: EffectDefinition in unit.trait_effects(unit_type):
			if effect != null:
				lines.append(effect.describe_marked())
	_trait_text.marked_text = "\n".join(lines)
	_trait_text.visible = not lines.is_empty()
	_show_stats(unit.stats(catalog))
	_brings_label.text = "Brings %s" % [GuildhallModel.brought_weapon(offer, catalog)]
	fit_content()


## Shows [param price], refused for [param refusal] when that isn't empty: the card then says why
## and can't be pressed or focused.
func show_price(price: String, refusal: String) -> void:
	problem = refusal
	_price_label.text = price
	_problem_label.text = "Can't buy: %s." % [refusal]
	_problem_label.visible = not refusal.is_empty()
	disabled = not refusal.is_empty()
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL


## The trait's effect as shown, plain, for tests; empty for a unit with no trait.
func get_trait_text() -> String:
	return _trait_text.get_plain_text() if _trait_text.visible else ""


## Its lines as shown, for tests: name, prefix, price, trait line, the trait's effect, each stat
## as "HP 36", what it brings and why it can't be bought.
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = [_name_label.text]
	if _prefix_label.visible:
		lines.append(_prefix_label.text)
	lines.append(_price_label.text)
	lines.append(_trait_label.text)
	if _trait_text.visible:
		lines.append_array(_trait_text.get_plain_text().split("\n"))
	var cells: Array[Node] = _stats.get_children()
	var columns: int = maxi(_stats.columns, 1)
	for i: int in mini(columns, cells.size()):
		if i + columns < cells.size():
			lines.append("%s %s" % [(cells[i] as Label).text, (cells[i + columns] as Label).text])
	lines.append(_brings_label.text)
	if _problem_label.visible:
		lines.append(_problem_label.text)
	return lines


## The art slot showing the unit's sprite.
func get_art_slot() -> ItemArtSlot:
	return _art_slot


## Sizes the card to its content now: [member card_size]'s width, and its height or the content's,
## whichever is taller. The button doesn't lay its content out itself.
func fit_content() -> void:
	custom_minimum_size = Vector2(
			card_size.x, maxf(card_size.y, _content.get_combined_minimum_size().y)
	)


# The stat well: each shown stat's short name over its value.
func _show_stats(sheet: StatSheet) -> void:
	for child: Node in _stats.get_children():
		_stats.remove_child(child)
		child.queue_free()
	var keys: Array[int] = []
	for key: int in RecruitOfferCard.SHOWN_STATS:
		keys.append(key)
	_stats.columns = keys.size()
	for key: int in keys:
		_add_stat_cell(RecruitOfferCard.SHOWN_STATS[key], &"MutedLabel")
	for key: int in keys:
		_add_stat_cell(str(sheet.get_int(key)), &"BodyLabel")


func _add_stat_cell(text: String, look: StringName) -> void:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = look
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.add_child(label)


# "Trait: Charge" (with "+" once upgraded), or the no-trait line.
static func _trait_name(unit: UnitInstance, unit_type: UnitTypeDefinition) -> String:
	if unit_type == null:
		return "Trait: —"
	if unit_type.trait_name.is_empty():
		return RecruitOfferCard.NO_TRAIT_TEXT
	return "Trait: %s" % [unit_type.trait_label(unit.is_upgraded)]
