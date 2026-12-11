# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     event_outcome_summary.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name EventOutcomeSummary
extends VBoxContainer
## What the seat's chosen option did, once it is taken: a kicker ("You chose", or the team's
## draw), the option's title, its outcome line ([member EventOption.outcome_text]) when it has
## one, its text, then a Changes panel of what it gave by name and its curse with tier and effect,
## a surprise combat, and in co-op who the team still waits on. Built from saved state
## ([EventScreenModel]), so a quit and Continue shows the same summary. The outcome line, the text
## and the changes are [EffectText]: keywords coloured, each explained on hover, and all of them
## ([method get_keyword_ids]) in one column while [EventPanel] holds key or pad focus on Leave,
## Fight or Team. Reads no input.
##
## @tutorial(Events): docs/design/events.md

## The Changes panel's heading.
# One panel of the saved option's lines under "Changes" (P24 244); the board's sprite and place
# rows need the seat's picks, which the save doesn't keep.
const CHANGES_HEADING: String = "Changes"

## The width the summary's lines wrap at: the right column's on the boards.[br]
## [b]Units:[/b] base units. [b]0:[/b] as wide as the text, unwrapped.
@export var line_width: float = 638.0:
	set(value):
		line_width = value
		if not is_node_ready():
			return
		_apply_width()

@onready var _kicker_label: Label = %Kicker
@onready var _title_label: Label = %Title
@onready var _outcome_text: EffectText = %OutcomeText
@onready var _text: EffectText = %Text
@onready var _changes: PanelContainer = %Changes
@onready var _changes_heading: Label = %ChangesHeading
@onready var _lines_text: EffectText = %Lines
@onready var _notice_label: Label = %Notice
@onready var _waiting_label: Label = %Waiting


func _ready() -> void:
	_changes_heading.text = CHANGES_HEADING
	# The fight's notice reads in the accent token, as the boards draw it.
	_notice_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.ACCENT))
	_apply_width()


## Shows [param view]'s chosen option for [param seat_run], read with [param catalog].
func show_outcome(view: EventView, seat_run: SeatRun, catalog: EffectCatalog.Index) -> void:
	if not view.is_open() or view.chosen == EventRunState.NO_OPTION:
		push_error("EventOutcomeSummary: show_outcome with no option chosen - %s" % [view.problem])
		return
	var shown: EventView.OptionView = view.options[view.chosen]
	_set_line(_kicker_label, EventScreenModel.outcome_kicker(view))
	_title_label.text = shown.option.title
	# The option's outcome line over its text (P24 249).
	_set_marked(_outcome_text, shown.option.outcome_text)
	_set_marked(_text, shown.option.text)
	var lines: PackedStringArray = EventScreenModel.option_lines(shown, seat_run, catalog, true)
	_lines_text.marked_text = "\n".join(lines)
	_changes.visible = not lines.is_empty()
	_set_line(_notice_label, EventScreenModel.outcome_notice(view))
	_set_line(_waiting_label, "" if view.is_combat_pending else EventScreenModel.waiting_line(view))


## The option's title shown, for tests.
func get_heading() -> String:
	return _title_label.text


## The kicker over the title, for tests.
func get_kicker() -> String:
	return _kicker_label.text


## The outcome line shown, keywords as their words; empty while none shows. For tests.
func get_outcome_text() -> String:
	return _outcome_text.get_plain_text() if _outcome_text.visible else ""


## Every line shown under the title, one per row, keywords as their words, for tests: the
## kicker, the outcome line, the text, the changes, the notice and who the team waits on.
func get_lines() -> String:
	var lines: PackedStringArray = []
	if _kicker_label.visible:
		lines.append(_kicker_label.text)
	for marked: EffectText in [_outcome_text, _text]:
		if marked.visible:
			lines.append(marked.get_plain_text())
	if _changes.visible:
		lines.append(_lines_text.get_plain_text())
	for label: Label in [_notice_label, _waiting_label]:
		if label.visible:
			lines.append(label.text)
	return "\n".join(lines)


## The changes as shown, keywords and all: where the keyword column opens.
func get_effect_text() -> EffectText:
	return _lines_text


## Every marked text, shown or hidden: the outcome line, the text and the changes, in reading
## order.
func get_effect_texts() -> Array[EffectText]:
	var texts: Array[EffectText] = [_outcome_text, _text, _lines_text]
	return texts


## The ids of every keyword the summary shows, each once, in reading order.
func get_keyword_ids() -> PackedStringArray:
	var ids: PackedStringArray = []
	for marked: EffectText in get_effect_texts():
		if not marked.is_visible_in_tree():
			continue
		for id: String in marked.get_keyword_ids():
			if not ids.has(id):
				ids.append(id)
	return ids


func _set_line(label: Label, text: String) -> void:
	label.text = text
	label.visible = not text.is_empty()


func _set_marked(marked: EffectText, text: String) -> void:
	marked.marked_text = text
	marked.visible = not text.is_empty()


func _apply_width() -> void:
	for line: Control in [_title_label, _outcome_text, _text, _notice_label, _waiting_label]:
		line.custom_minimum_size.x = line_width
