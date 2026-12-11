# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     event_option_card.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name EventOptionCard
extends Button
## One option of the event as a pressable row: its title, what it does, the item, rune or heirloom
## it gives by name, its curse named with its tier and effect, as marked text in an [EffectText]
## (keywords coloured and explained on hover, and all of them while the card holds key or pad
## focus). At the right, what choosing it asks next as a tag ("Pick a unit"), or in a team vote
## its share of the votes as a bar and "1 of 2 · 50%", with "Your vote" on the seat's own.
##
## An option that can't be chosen says why ("Can't choose: ..."), its lines muted, and is disabled
## and out of the focus order, as [HeirloomOfferCard] treats a refused heirloom. Pressing it
## (click, or accept while focused) asks to choose or vote for it; [EventPanel] passes that on.
## It reads no input action itself.

## The words under the share bar on the option this seat voted for.
const OWN_VOTE_TEXT: String = "Your vote"  # In the accent (P24 246).

# The look of a refused option's lines, in place of each one's own: muted labels, and muted
# effect text with its keywords still coloured.
const _REFUSED_STYLE: StringName = &"MutedLabel"
const _REFUSED_TEXT_STYLE: StringName = &"EffectTextMuted"

## The card's least size, the boards' right column wide; taller content makes it taller, and a
## wider column wider. The width also lets its words wrap right before the first layout.[br]
## [b]Units:[/b] base units. [b]0:[/b] sized by its text alone.
@export var card_size: Vector2 = Vector2(638.0, 76.0):
	set(value):
		card_size = value
		if not is_node_ready():
			return
		fit_content()

## Its index in the event's options, by [method show_option]; -1 before it.
var option_index: int = -1

## Why it can't be chosen, by [method show_option]. [b]Empty:[/b] it can.
var problem: String = ""

# Each line's look as the scene sets it, put back when an option can be chosen again.
var _styles: Dictionary[Control, StringName] = {}

@onready var _content: MarginContainer = %Content
@onready var _title_label: Label = %Title
@onready var _text_label: EffectText = %OptionText
@onready var _effects_text: EffectText = %Effects
@onready var _problem_label: Label = %Problem
@onready var _tag_chip: PanelContainer = %TagChip
@onready var _tag_label: Label = %Tag
@onready var _share: VBoxContainer = %Share
@onready var _share_bar: ProgressBar = %ShareBar
@onready var _share_label: Label = %ShareText
@onready var _own_vote_label: Label = %OwnVote


func _ready() -> void:
	for line: Control in _lines():
		_styles[line] = line.theme_type_variation
	# The refusal reads in the danger text token, as the boards draw it; no label type carries it.
	# Token overrides here, not a new theme type in game_theme.tres (P24 254).
	_problem_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.DANGER_TEXT))
	_own_vote_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.ACCENT))
	_own_vote_label.text = OWN_VOTE_TEXT
	_content.minimum_size_changed.connect(fit_content)
	fit_content()


## Shows [param shown] with [param lines] under its text, keywords marked
## ([method EventScreenModel.option_lines]), refused for [param refusal] when that isn't empty.
## At the right: [param tag] when not empty, else, with [param share_total] above 0, a bar of
## [param share_count] votes of it, marked as this seat's with [param is_own_vote]. Call once the
## card is in the tree.
func show_option(
		shown: EventView.OptionView,
		lines: PackedStringArray,
		refusal: String,
		tag: String = "",
		share_count: int = 0,
		share_total: int = 0,
		is_own_vote: bool = false
) -> void:
	option_index = shown.index
	problem = refusal
	if not is_node_ready():
		push_error("EventOptionCard: show_option before the card is in the tree - %s" % [
			shown.option.title,
		])
		return
	_title_label.text = shown.option.title
	_text_label.marked_text = shown.option.text
	_text_label.visible = not shown.option.text.is_empty()
	_effects_text.marked_text = "\n".join(lines)
	_effects_text.visible = not lines.is_empty()
	_problem_label.text = "Can't choose: %s." % [refusal]
	_problem_label.visible = not refusal.is_empty()
	_tag_label.text = tag
	_tag_chip.visible = not tag.is_empty()
	_share.visible = tag.is_empty() and share_total > 0
	_share_bar.value = 0.0 if share_total <= 0 else (
			float(share_count) / float(share_total) * _share_bar.max_value
	)
	_share_label.text = VoteShareRow.share_text(share_count, share_total)
	_own_vote_label.visible = is_own_vote
	disabled = not refusal.is_empty()
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	for line: Control in _lines():
		var refused: StringName = _REFUSED_TEXT_STYLE if line is EffectText else _REFUSED_STYLE
		line.theme_type_variation = refused if disabled else _styles[line]
	# The title keeps the heading face in the body colour, as the boards set option titles.
	_title_label.add_theme_color_override(
			&"font_color", UiTokens.color(UiTokens.TEXT_MUTED if disabled else UiTokens.TEXT)
	)


## The card's words as shown, one line each: the title, the option's text, each gain and curse
## (their words, without keyword tags), the tag, the share and "Your vote", and why it can't be
## chosen.
func get_card_text() -> String:
	var lines: PackedStringArray = [_title_label.text]
	if _text_label.visible:
		lines.append(_text_label.get_plain_text())
	if _effects_text.visible:
		lines.append(_effects_text.get_plain_text())
	if _tag_chip.visible:
		lines.append(_tag_label.text)
	if _share.visible:
		lines.append(_share_label.text)
		if _own_vote_label.visible:
			lines.append(_own_vote_label.text)
	if _problem_label.visible:
		lines.append(_problem_label.text)
	return "\n".join(lines)


## The tag shown at the right; empty while none shows. For tests.
func get_tag() -> String:
	return _tag_label.text if _tag_chip.visible else ""


## The share shown at the right, "1 of 2 · 50%"; empty while none shows. For tests.
func get_share_text() -> String:
	return _share_label.text if _share.visible else ""


## The gains and curse as shown, keywords and all, for tests.
func get_effect_text() -> EffectText:
	return _effects_text


## The option's text as shown, keywords and all: the card's first text, so the one holding the
## column key or pad focus opens. For tests.
func get_option_text() -> EffectText:
	return _text_label


## Sizes the card to its content now: [member card_size]'s width, and its height or the content's,
## whichever is taller. The button doesn't lay its content out itself, so a change to the content's
## least size calls this a frame later; a layout read in the same frame (as tests do) calls it.
func fit_content() -> void:
	custom_minimum_size = Vector2(
			card_size.x, maxf(card_size.y, _content.get_combined_minimum_size().y)
	)


func _lines() -> Array[Control]:
	return [_title_label, _text_label, _effects_text]
