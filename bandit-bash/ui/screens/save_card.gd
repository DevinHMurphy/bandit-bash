# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     save_card.gd
# Author:
# Created:  November 19, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name SaveCard
extends VBoxContainer
## One save file on Save Select: the card, then its error line, Delete and its notice. A readable
## file is one focusable card that opens it: the save number and player, the solo run (its
## [ArmyStrip], "Run in progress", commander, floor and gold, the date; the floor alone before a
## summary), the hosted campaign (a [HostedPlayerRow] per seat, "Hosted campaign", its line) and
## the play time. A part the file lacks isn't shown; a file with neither says so. An empty file is
## a borderless panel in a [DashedBorder] reading "Empty" (18, muted) with New; one that can't be
## read says so under a danger "!", one a newer version made under an accent "⇡", each on a solid
## card with only Delete. Cards are drawn at radius 6 (MenuCardButton). Every card of a row is
## [member card_height] tall, so their Deletes line up until an error line pushes one down. Holds
## no save data: the screen fills it ([method show_summary]), shows its errors
## ([method show_error]) and acts on its signals.

## The player opened save [param save_number], or made it with New.
signal open_requested(save_number: int)

## The player pressed Delete on save [param save_number].
signal delete_requested(save_number: int)

## The heading over every state: the save's number.
const TITLE_FORMAT: String = "Save %d"

## The play time line; [code]%s[/code] is the hours and minutes.
const PLAY_TIME_FORMAT: String = "%s played"

## The solo run with a summary: commander, floor, gold.
const SOLO_FORMAT: String = "%s · %s · %d gold"

## When the solo run was last played; [code]%s[/code] is the short date.
const LAST_PLAYED_FORMAT: String = "Last played %s"

## The hosted campaign line; the player count, then the short date.
const HOSTED_FORMAT: String = "Hosted campaign: %d players, last played %s"

## The notice under Delete for a file restored from its backup copy.
const RESTORED_FORMAT: String = "Save %d was restored from its backup copy."

const _ROW_SCENE: PackedScene = preload("res://ui/screens/hosted_player_row.tscn")

# The glyph over an unopenable file's line, and its theme type, by state. "⇡" isn't in the
# game's fonts: the system's fallback font draws it.
const _GLYPHS: Dictionary[SaveFileSummary.State, String] = {
	SaveFileSummary.State.UNREADABLE: "!",
	SaveFileSummary.State.TOO_NEW: "⇡",
}
const _GLYPH_TYPES: Dictionary[SaveFileSummary.State, StringName] = {
	SaveFileSummary.State.UNREADABLE: &"DangerGlyphLabel",
	SaveFileSummary.State.TOO_NEW: &"AccentGlyphLabel",
}

# The unopenable card's panel and line types: the empty card's borderless panel (its edge is the
# DashedBorder) and 18-unit muted "Empty", else the solid card and its body-text line.
const _EMPTY_PANEL_TYPE: StringName = &"EmptyCardPanel"
const _CARD_PANEL_TYPE: StringName = &"MenuCardPanel"
const _EMPTY_LINE_TYPE: StringName = &"EmptyCardLabel"
const _REASON_LINE_TYPE: StringName = &"BodyLabel"

## Each unit type's map sprite, for the solo run's army and the hosted seats' commanders.[br]
## [b]Unset:[/b] no sprite shows.
@export var sprites: UnitSpriteTable = null

## How the hosted campaign's host seat, this machine's player, is named.
@export var host_name: String = "You (host)"

## The side of each hosted seat's commander sprite.[br]
## [b]Units:[/b] base units.
@export_range(16, 64, 8) var seat_sprite_size: int = 24

## The hosted seats' colour bar, width and height.[br]
## [b]Units:[/b] base units.
@export var seat_bar_size: Vector2 = Vector2(4.0, 20.0)

## The card's least height, above its error line and Delete; the screen raises every card of a
## row to the tallest one's [method get_needed_height].[br]
## [b]Units:[/b] base units.
@export_range(120, 720, 2) var card_height: int = 330:
	set(value):
		card_height = value
		if not is_node_ready():
			return
		_apply_card_height()

var _save_number: int = 0
var _state: SaveFileSummary.State = SaveFileSummary.State.EMPTY

@onready var _card_button: Button = %CardButton
@onready var _margin: MarginContainer = %Margin
@onready var _title_label: Label = %Title
@onready var _player_label: Label = %Player
@onready var _army_strip: ArmyStrip = %ArmyStrip
@onready var _solo_eyebrow: Label = %SoloEyebrow
@onready var _solo_label: Label = %SoloLine
@onready var _solo_date_label: Label = %SoloDate
@onready var _hosted_panel: PanelContainer = %HostedPanel
@onready var _hosted_rows: VBoxContainer = %HostedRows
@onready var _hosted_eyebrow: Label = %HostedEyebrow
@onready var _hosted_label: Label = %HostedLine
@onready var _play_time_label: Label = %PlayTime
@onready var _info_panel: PanelContainer = %InfoPanel
@onready var _dashes: DashedBorder = %Dashes
@onready var _info_title_label: Label = %InfoTitle
@onready var _glyph_label: Label = %Glyph
@onready var _info_label: Label = %InfoText
@onready var _new_button: Button = %NewButton
@onready var _error_label: Label = %ErrorLine
@onready var _delete_button: Button = %DeleteButton
@onready var _notice_label: Label = %NoticeLine


func _ready() -> void:
	_card_button.pressed.connect(_on_open_pressed)
	_new_button.pressed.connect(_on_open_pressed)
	_delete_button.pressed.connect(_on_delete_button_pressed)
	_apply_card_height()


## Shows [param summary]'s save file; [param floor_count] is the run's floor count (0: none).
## Clears the error line.
func show_summary(summary: SaveFileSummary, floor_count: int) -> void:
	_save_number = summary.save_number
	_state = summary.state
	var is_ready: bool = _state == SaveFileSummary.State.READY
	var title: String = TITLE_FORMAT % [_save_number]
	_card_button.visible = is_ready
	_info_panel.visible = not is_ready
	_new_button.visible = _state == SaveFileSummary.State.EMPTY
	_delete_button.visible = _state != SaveFileSummary.State.EMPTY
	show_error("")
	_show_line(_notice_label, RESTORED_FORMAT % [_save_number] if summary.was_recovered else "")
	if not is_ready:
		_info_title_label.text = title
		_show_unopenable(_state)
		return
	_title_label.text = title
	_player_label.text = summary.player_name
	if summary.player_name.is_empty():
		_player_label.text = "Unknown player"
	_play_time_label.text = PLAY_TIME_FORMAT % [_format_play_time(summary.play_time_seconds)]
	# A part the file lacks isn't shown, as the boards draw the cards; a file with neither keeps
	# the game's "No solo run" and "No hosted campaign" lines.
	var has_neither: bool = (
			summary.solo_state == SaveFileSummary.State.EMPTY
			and summary.multi_state == SaveFileSummary.State.EMPTY
	)
	_show_solo(summary, floor_count, has_neither)
	_show_hosted(summary, has_neither)


## Shows [param text] on the error line under the card; empty hides it.
func show_error(text: String) -> void:
	_show_line(_error_label, text)


## What the player presses to open the file: the card when readable, New when empty; null when
## it can't be opened.
func get_open_button() -> Button:
	match _state:
		SaveFileSummary.State.READY:
			return _card_button
		SaveFileSummary.State.EMPTY:
			return _new_button
	return null


## The Delete button, for tests.
func get_delete_button() -> Button:
	return _delete_button


## The army strip, for tests; hidden without a solo run's summary.
func get_army_strip() -> ArmyStrip:
	return _army_strip


## The hosted campaign's seat rows, host first; empty without one.
func get_hosted_rows() -> Array[HostedPlayerRow]:
	var shown: Array[HostedPlayerRow] = []
	for child: Node in _hosted_rows.get_children():
		var row: HostedPlayerRow = child as HostedPlayerRow
		if row != null and not row.is_queued_for_deletion():
			shown.append(row)
	return shown


## The save's state as shown.
func get_state() -> SaveFileSummary.State:
	return _state


## The error line's text; empty while hidden.
func get_error_text() -> String:
	return _error_label.text if _error_label.visible else ""


## The notice under Delete (a file restored from its backup); empty while hidden.
func get_notice_text() -> String:
	return _notice_label.text if _notice_label.visible else ""


## The height the readable card's contents need, at least [member card_height]; the screen
## matches a row's cards to the tallest. In base units.
func get_needed_height() -> int:
	if not _card_button.visible:
		return card_height
	return maxi(card_height, ceili(_margin.get_combined_minimum_size().y))


## Every line of text the card shows, joined by new lines, for tests: the card's own, not the
## lines under it.
func get_text() -> String:
	var labels: Array[Label] = [
		_title_label, _player_label, _solo_eyebrow, _solo_label, _solo_date_label,
		_hosted_eyebrow, _hosted_label, _play_time_label, _info_title_label, _info_label,
	]
	var lines: PackedStringArray = []
	for label: Label in labels:
		if label.is_visible_in_tree() and not label.text.is_empty():
			lines.append(label.text)
	return "\n".join(lines)


## Raises the card to [param height] base units, never below [member card_height]; the screen
## calls it to line a row up.
func match_height(height: int) -> void:
	var shown: float = float(maxi(height, card_height))
	_card_button.custom_minimum_size = Vector2(0.0, shown)
	_info_panel.custom_minimum_size = Vector2(0.0, shown)


func _apply_card_height() -> void:
	match_height(card_height)


func _show_line(label: Label, text: String) -> void:
	label.text = text
	label.visible = not text.is_empty()


func _show_solo(summary: SaveFileSummary, floor_count: int, has_neither: bool) -> void:
	var run: CampaignData.RunSummary = summary.solo_summary
	var has_run: bool = summary.solo_state == SaveFileSummary.State.READY
	var has_detail: bool = has_run and not run.is_empty()
	_army_strip.visible = has_detail
	_solo_eyebrow.visible = has_run
	_solo_date_label.visible = has_run
	_solo_label.visible = has_run or has_neither or not _is_empty(summary.solo_state)
	if not has_run:
		_solo_label.text = _describe_unready_solo(summary.solo_state)
		return
	var floor_line: String = RunSummaryText.floor_text(summary.solo_floors_climbed, floor_count)
	_solo_date_label.text = LAST_PLAYED_FORMAT % [
		RunSummaryText.short_date(summary.solo_last_opened),
	]
	if not has_detail:
		_solo_label.text = floor_line
		return
	_solo_label.text = SOLO_FORMAT % [
		RunSummaryText.unit_name(run.commander_type_id), floor_line, run.gold,
	]
	_army_strip.show_army(run.army_type_ids)


# The hosted part: a row per seat, its name and commander as the Main Menu's hosted card names
# them, then the eyebrow and the campaign's line.
func _show_hosted(summary: SaveFileSummary, has_neither: bool) -> void:
	for child: Node in _hosted_rows.get_children():
		_hosted_rows.remove_child(child)
		child.queue_free()
	var is_hosted: bool = summary.multi_state == SaveFileSummary.State.READY
	_hosted_panel.visible = is_hosted
	_hosted_eyebrow.visible = is_hosted
	_hosted_label.visible = is_hosted or has_neither or not _is_empty(summary.multi_state)
	_hosted_label.text = _describe_multi(summary)
	if not is_hosted:
		return
	for seat: int in summary.multi_steam_ids.size():
		var type_id: String = ""
		if seat < summary.multi_commander_type_ids.size():
			type_id = summary.multi_commander_type_ids[seat]
		var row: HostedPlayerRow = _ROW_SCENE.instantiate()
		row.sprite_size = seat_sprite_size
		row.bar_size = seat_bar_size
		_hosted_rows.add_child(row)
		var sprite: Texture2D = sprites.sprite_for(type_id) if sprites != null else null
		var name_shown: String = HostedCampaignCard.seat_name(
				seat, summary.multi_steam_ids[seat], host_name
		)
		row.show_player(seat, name_shown, RunSummaryText.unit_name(type_id), sprite)


func _is_empty(state: SaveFileSummary.State) -> bool:
	return state == SaveFileSummary.State.EMPTY


# An empty file's muted "Empty" in a dashed edge; an unreadable or too-new file's line in body text
# under its glyph, on the solid card.
func _show_unopenable(state: SaveFileSummary.State) -> void:
	var is_empty: bool = _is_empty(state)
	_info_panel.theme_type_variation = _EMPTY_PANEL_TYPE if is_empty else _CARD_PANEL_TYPE
	_dashes.visible = is_empty
	_info_label.text = _describe_unopenable(state)
	_info_label.theme_type_variation = _EMPTY_LINE_TYPE if is_empty else _REASON_LINE_TYPE
	_glyph_label.visible = _GLYPHS.has(state)
	if not _glyph_label.visible:
		return
	_glyph_label.text = _GLYPHS[state]
	_glyph_label.theme_type_variation = _GLYPH_TYPES[state]


func _describe_unopenable(state: SaveFileSummary.State) -> String:
	match state:
		SaveFileSummary.State.UNREADABLE:
			return "Can't be read. Delete it to reuse this slot."
		SaveFileSummary.State.TOO_NEW:
			return "Made by a newer version of the game."
	return "Empty"


func _describe_unready_solo(state: SaveFileSummary.State) -> String:
	match state:
		SaveFileSummary.State.UNREADABLE:
			return "Solo run can't be read."
		SaveFileSummary.State.TOO_NEW:
			return "Solo run made by a newer version of the game."
	return "No solo run"


func _describe_multi(summary: SaveFileSummary) -> String:
	match summary.multi_state:
		SaveFileSummary.State.READY:
			return HOSTED_FORMAT % [
				summary.multi_player_count, RunSummaryText.short_date(summary.multi_last_opened),
			]
		SaveFileSummary.State.UNREADABLE:
			return "Hosted campaign can't be read."
		SaveFileSummary.State.TOO_NEW:
			return "Hosted campaign made by a newer version of the game."
	return "No hosted campaign"


# Whole hours and minutes; leftover seconds are dropped on purpose.
func _format_play_time(seconds: int) -> String:
	# Truncation is the point (above). On each statement: 4.7 ignores it on the func for the body.
	@warning_ignore("integer_division")
	var minutes: int = seconds / 60
	@warning_ignore("integer_division")
	return "%dh %02dm" % [minutes / 60, minutes % 60]


func _on_open_pressed() -> void:
	open_requested.emit(_save_number)


func _on_delete_button_pressed() -> void:
	delete_requested.emit(_save_number)
