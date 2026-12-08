# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     heirloom_offer_card.gd
# Author:
# Created:  November 19, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name HeirloomOfferCard
extends Button
## One heirloom on offer: a pressable card with its icon in an [Emblem], an optional kicker over
## its name ([method show_kicker]), its name, every line of its text
## ([method HeirloomDefinition.describe_marked]; a starting heirloom's run-start bonus included,
## keywords coloured and explained by an [EffectText]) and an optional tag chip at its foot
## ([method show_tag]). A row by default; [member is_upright] stacks it centred, as the starting
## offer's cards.[br]
## A refused heirloom ([method StartingOffer.option_problem]) says why on the card, its lines
## muted, and is disabled and out of the focus order. Pressing it asks to take it; the view
## holding it ([StartingOfferView], [KeyHeirloomPicker]) passes that on, and [ChestView] shows it
## unpressable. Reads no input action itself.

# The look of a refused heirloom's lines, in place of each one's own: muted labels, and muted
# effect text with its keywords still coloured.
const _REFUSED_STYLE: StringName = &"MutedLabel"
const _REFUSED_TEXT_STYLE: StringName = &"EffectTextMuted"

# The emblem's side upright, in base units, as the starting offer's board draws it; the scene sets
# the row's.
const _UPRIGHT_EMBLEM: float = 96.0

## The card's width and least height, so three sit in a row at 1280×720 with room to spare.
## Taller content makes it taller.[br]
## [b]Units:[/b] base units. [b]0:[/b] sized by its text alone.
@export var card_size: Vector2 = Vector2(300.0, 200.0):
	set(value):
		card_size = value
		if not is_node_ready():
			return
		fit_content()

## Whether the card stands upright: emblem over name over text, centred, the tag chip at its foot.
## [b]Off:[/b] a row, the emblem left of the words. Applied at ready.
@export var is_upright: bool = false

## The heirloom's name, by [method show_heirloom]; empty before it.
var heirloom_name: String = ""

## Why it can't be taken, by [method show_heirloom]. [b]Empty:[/b] it can.
var problem: String = ""

# Each line's look as the scene sets it, put back when an heirloom can be taken again.
var _styles: Dictionary[Control, StringName] = {}

@onready var _content: MarginContainer = %Content
@onready var _layout: BoxContainer = %Layout
@onready var _text: VBoxContainer = %Text
@onready var _heirloom_icon: Emblem = %HeirloomIcon
@onready var _kicker_label: Label = %Kicker
@onready var _name_label: Label = %HeirloomName
@onready var _effects_text: EffectText = %Effects
@onready var _problem_label: Label = %Problem
@onready var _tag: PanelContainer = %Tag
@onready var _tag_label: Label = %TagText


func _ready() -> void:
	# ASSUMPTION: (P24 283) the name reads in the text token, as the boards draw it, on the title
	# type's face; no label type carries a light Alegreya name.
	_name_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.TEXT))
	if is_upright:
		_stand_upright()
	for line: Control in _lines():
		_styles[line] = line.theme_type_variation
	_content.minimum_size_changed.connect(fit_content)
	fit_content()


## Shows the heirloom [param definition] (content id [param heirloom_id], its name when the
## catalog lacks it), refused for [param refusal] when that isn't empty.
func show_heirloom(
		definition: HeirloomDefinition, heirloom_id: String, refusal: String
) -> void:
	heirloom_name = heirloom_id if definition == null else definition.display_name
	problem = refusal
	if not is_node_ready():
		push_error("HeirloomOfferCard: show_heirloom before the card is in the tree - %s" % [
			heirloom_id,
		])
		return
	_name_label.text = heirloom_name
	var lines: PackedStringArray = (
			PackedStringArray() if definition == null else definition.describe_marked()
	)
	_effects_text.marked_text = "\n".join(lines)
	_effects_text.visible = not lines.is_empty()
	_problem_label.text = "Can't take it: %s." % [refusal]
	_problem_label.visible = not refusal.is_empty()
	_heirloom_icon.texture = null if definition == null else definition.icon
	disabled = not refusal.is_empty()
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	_heirloom_icon.is_muted = disabled
	_tag.modulate = UiTokens.with_alpha(UiTokens.TEXT, 0.5) if disabled else Color.WHITE
	# The name keeps its size refused, only muted, so a refused card reads as the others do.
	_name_label.add_theme_color_override(&"font_color", UiTokens.color(
			UiTokens.TEXT_MUTED if disabled else UiTokens.TEXT
	))
	for line: Control in _lines():
		if line == _name_label:
			continue
		var refused: StringName = _REFUSED_TEXT_STYLE if line is EffectText else _REFUSED_STYLE
		line.theme_type_variation = refused if disabled else _styles[line]


## Shows [param text] over the name, such as "New heirloom". [b]Empty:[/b] no kicker.
func show_kicker(text: String) -> void:
	_kicker_label.text = text
	_kicker_label.visible = not text.is_empty()


## Shows [param text] in the chip at the card's foot, such as "Then pick a unit".
## [b]Empty:[/b] no chip.
func show_tag(text: String) -> void:
	_tag_label.text = text
	_tag.visible = not text.is_empty()


## The card's words as shown, one line each: the kicker, the name, each effect line (its words,
## without keyword tags), why it can't be taken, and the tag.
func get_card_text() -> String:
	var lines: PackedStringArray = []
	if _kicker_label.visible:
		lines.append(_kicker_label.text)
	lines.append(_name_label.text)
	if _effects_text.visible:
		lines.append(_effects_text.get_plain_text())
	if _problem_label.visible:
		lines.append(_problem_label.text)
	if _tag.visible:
		lines.append(_tag_label.text)
	return "\n".join(lines)


## The tag chip's text; empty when it shows none.
func get_tag_text() -> String:
	return _tag_label.text if _tag.visible else ""


## The icon shown; null for an heirloom with none.
func get_heirloom_icon() -> Texture2D:
	return _heirloom_icon.texture


## Sizes the card to its content now: [member card_size]'s width, and its height or the content's,
## whichever is taller. The button doesn't lay its content out itself, so a change to the content's
## least size calls this a frame later; a layout read in the same frame (as tests do) calls it.
func fit_content() -> void:
	custom_minimum_size = Vector2(
			card_size.x, maxf(card_size.y, _content.get_combined_minimum_size().y)
	)


func _lines() -> Array[Control]:
	return [_name_label, _effects_text, _problem_label]


# The upright layout: emblem over the words, all centred, the name on the title face, the tag
# chip pushed to the card's foot.
func _stand_upright() -> void:
	_layout.vertical = true
	_layout.alignment = BoxContainer.ALIGNMENT_BEGIN
	_heirloom_icon.custom_minimum_size = Vector2(_UPRIGHT_EMBLEM, _UPRIGHT_EMBLEM)
	_heirloom_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_name_label.theme_type_variation = &"TitleLabel"
	for label: Label in [_kicker_label, _name_label, _problem_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_effects_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tag.size_flags_vertical = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
