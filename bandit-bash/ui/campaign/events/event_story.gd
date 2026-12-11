# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     event_story.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name EventStory
extends VBoxContainer
## The event's scene as the player reads it, the left column of the event screen: its art, its
## name, then its text, or once an option is being picked for "You chose ‹option›: ‹what it does›"
## in its place, both [EffectText] (keywords coloured, explained on hover, the tooltips under the
## text). In a team choice a note says how the team's vote works. An event with no art
## ([member EventDefinition.art] unset) shows [member placeholder_art], or with none the slot's
## muted placeholder word, until the art pass. Shows a problem instead when the event can't be
## shown. Reads no input.
##
## @tutorial(Events): docs/design/events.md

## The line that replaces the event's text while an option is picked for.
## The "You chose" line: the option's title, escaped, then its marked text.
# As the Event board words it (P24 242).
const CHOSE_FORMAT: String = "You chose %s: %s"

## The team choice note's heading and text.
const TEAM_NOTE_HEADING: String = "Team choice"
# The board's note, corrected to the game's rule: the draw waits for every vote, with no Ready
# (P24 248).
const TEAM_NOTE_TEXT: String = (
		"Everyone votes. Once every vote is in, one option is drawn: more votes make it more"
		+ " likely. Its result applies to the whole team."
)

## The art slot's size.[br]
## [b]Units:[/b] base units. [b]0:[/b] the slot takes no room (the art is still drawn at its own
## size inside its frame).
@export var art_size: Vector2 = Vector2(424.0, 288.0):
	set(value):
		art_size = value
		if not is_node_ready():
			return
		_frame.custom_minimum_size = art_size

## The picture shown for an event without art of its own. [b]Unset:[/b] the slot's placeholder
## word shows on its frame instead.
@export var placeholder_art: Texture2D = null

## The width the column's text wraps at, the art's width on the boards.[br]
## [b]Units:[/b] base units. [b]0:[/b] as wide as the text, unwrapped.
@export var text_width: float = 424.0:
	set(value):
		text_width = value
		if not is_node_ready():
			return
		_apply_width()

@onready var _frame: PanelContainer = %ArtFrame
@onready var _art: TextureRect = %Art
@onready var _placeholder_label: Label = %ArtPlaceholder
@onready var _title_label: Label = %Title
@onready var _text_label: EffectText = %Text
@onready var _chose_label: EffectText = %Chose
@onready var _note: PanelContainer = %TeamNote
@onready var _note_heading: Label = %NoteHeading
@onready var _note_text: Label = %NoteText


func _ready() -> void:
	_frame.custom_minimum_size = art_size
	_apply_width()
	# The event's name in the body colour on the heading face, as the boards set it.
	_title_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.TEXT))
	_note_heading.text = TEAM_NOTE_HEADING
	_note_text.text = TEAM_NOTE_TEXT
	_note.visible = false
	_chose_label.visible = false


## Shows [param event]: its art (or the placeholder), name and marked text; no option chosen.
func show_event(event: EventDefinition) -> void:
	var picture: Texture2D = event.art if event.art != null else placeholder_art
	_art.texture = picture
	_placeholder_label.visible = picture == null
	_title_label.text = event.title if not event.title.is_empty() else event.id
	_text_label.marked_text = event.text
	show_choice("", "")


## Shows "You chose [param title]: [param text]" in the text's place, [param text] as marked
## text; an empty [param title] shows the event's text again.
func show_choice(title: String, text: String) -> void:
	_chose_label.marked_text = (
			CHOSE_FORMAT % [EffectTerms.escape(title), text] if not title.is_empty() else ""
	)
	_chose_label.visible = not title.is_empty()
	_text_label.visible = title.is_empty()


## Shows or hides the team choice note.
func show_team_note(is_shown: bool) -> void:
	_note.visible = is_shown


## Shows that no event can be shown here, and [param problem] as the reason.
func show_problem(problem: String) -> void:
	_art.texture = null
	_placeholder_label.visible = true
	_title_label.text = "This event can't be shown"
	_text_label.marked_text = EffectTerms.escape("The %s. Leave returns to the map." % [problem])
	show_choice("", "")
	_note.visible = false


## The heading shown, for tests.
func get_title_text() -> String:
	return _title_label.text


## The text shown, keywords as their words: the event's, or the "You chose" line in its place.
## For tests.
func get_text() -> String:
	return _chose_label.get_plain_text() if _chose_label.visible else _text_label.get_plain_text()


## The event's text as shown, keywords and all, for tests.
func get_effect_text() -> EffectText:
	return _text_label


## The "You chose" line as shown, keywords and all, for tests.
func get_chose_text() -> EffectText:
	return _chose_label


## Whether the team choice note shows, for tests.
func is_team_note_shown() -> bool:
	return _note.visible


## Whether the placeholder shows in the art slot, for tests.
func is_placeholder_shown() -> bool:
	return _placeholder_label.visible


func _apply_width() -> void:
	for line: Control in [_title_label, _text_label, _chose_label]:
		line.custom_minimum_size.x = text_width
	_note.custom_minimum_size.x = text_width
