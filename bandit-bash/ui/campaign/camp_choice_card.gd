# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     camp_choice_card.gd
# Author:
# Created:  November 19, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name CampChoiceCard
extends Button
## One of a Camp's two choices, Feast or Train, as the Camp board draws it: a pressable card with
## its [Emblem] and name over what it does.
##
## A choice the seat can't make ([method Camp.train_option_problem], or a choice made already)
## says why in a chip on the card, greyed, and is disabled and out of the focus order, as
## [PlacementPanel] treats a choice it can't take. Pressing it (click, or accept while focused)
## asks for it; the Camp screen passes that on. It reads no input action itself.

# ASSUMPTION: (P24 292) the chip carries the words alone, no lock glyph.
## The refusal chip's words: the reason.
const REFUSAL_FORMAT: String = "Can't choose it: %s."

## The card's width and least height, so the two sit in a row at 1280×720 with room to spare.
## Taller content makes it taller.[br]
## [b]Units:[/b] base units. [b]0:[/b] sized by its content alone.
@export var card_size: Vector2 = Vector2(420.0, 176.0):
	set(value):
		card_size = value
		if not is_node_ready():
			return
		fit_content()

## The emblem's glyph: an MDI codepoint in hex ([member Emblem.glyph]). A placeholder until the
## art pass. [b]Empty:[/b] the ring alone.
@export var glyph: String = "":
	set(value):
		glyph = value
		if not is_node_ready():
			return
		_emblem.glyph = glyph

## The emblem's colour token ([member Emblem.tint_token]): [code]heal[/code] for the Feast.
@export var tint_token: StringName = UiTokens.ACCENT:
	set(value):
		tint_token = value
		if not is_node_ready():
			return
		_emblem.tint_token = tint_token

## The choice's name, by [method show_choice]; empty before it.
var choice_name: String = ""

## Why it can't be chosen, by [method show_choice]. [b]Empty:[/b] it can.
var problem: String = ""

@onready var _content: MarginContainer = %Content
@onready var _emblem: Emblem = %Emblem
@onready var _title_label: Label = %ChoiceTitle
@onready var _body_label: Label = %Body
@onready var _refusal: PanelContainer = %Refusal
@onready var _refusal_label: Label = %RefusalText


func _ready() -> void:
	_emblem.glyph = glyph
	_emblem.tint_token = tint_token
	_content.minimum_size_changed.connect(fit_content)
	fit_content()


## Shows the choice [param title] with its [param lines], refused for [param refusal] when that
## isn't empty.
func show_choice(title: String, lines: PackedStringArray, refusal: String) -> void:
	choice_name = title
	problem = refusal
	_title_label.text = title
	# ASSUMPTION: (P24 291) the game's lines as one paragraph, as the board sets its body.
	_body_label.text = " ".join(lines)
	_refusal_label.text = REFUSAL_FORMAT % [refusal]
	_refusal.visible = not refusal.is_empty()
	disabled = not refusal.is_empty()
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	_emblem.is_muted = disabled
	var tone: StringName = UiTokens.TEXT_MUTED if disabled else UiTokens.TEXT
	_title_label.add_theme_color_override(&"font_color", UiTokens.color(tone))
	_body_label.theme_type_variation = &"MutedLabel" if disabled else &"BodyLabel"


## The card's words as shown, one line each: its name, what it does and why it can't be chosen.
func get_card_text() -> String:
	var lines: PackedStringArray = [_title_label.text, _body_label.text]
	if _refusal.visible:
		lines.append(_refusal_label.text)
	return "\n".join(lines)


## Sizes the card to its content now: [member card_size]'s width, and its height or the content's,
## whichever is taller. The button doesn't lay its content out itself, so a change to the
## content's least size calls this a frame later; a layout read in the same frame calls it.
func fit_content() -> void:
	custom_minimum_size = Vector2(
			card_size.x, maxf(card_size.y, _content.get_combined_minimum_size().y)
	)
