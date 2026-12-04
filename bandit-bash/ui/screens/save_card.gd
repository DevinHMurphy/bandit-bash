# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     save_card.gd
# Author:
# Created:  November 19, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name SaveCard
extends VBoxContainer
## One save file on Save Select, with Delete under it. A readable file is one focusable card that
## opens it: the player, play time, the solo run (commander, floor and gold as of its last save,
## the floor alone before one) and the hosted campaign with a [HostedPlayerRow] per seat. An empty
## file is a panel reading "Empty" with New; one that can't be read, or that a newer version made,
## a panel saying so, with only Delete. Each card's part fills the column's height, so the Deletes
## of a row line up; a restored file is the screen's notice, under them. Holds no save data: the
## screen fills it ([method show_summary]) and acts on its signals.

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

## When the solo run was last played.
const LAST_PLAYED_FORMAT: String = "Last played %s"

## The hosted campaign line.
const HOSTED_FORMAT: String = "Hosted campaign: %d players, last played %s"

const _ROW_SCENE: PackedScene = preload("res://ui/screens/hosted_player_row.tscn")

## Each unit type's map sprite, for the solo run's commander and the hosted seats'.[br]
## [b]Unset:[/b] no sprite shows.
@export var sprites: UnitSpriteTable = null

## How the hosted campaign's host seat, this machine's player, is named.
@export var host_name: String = "You (host)"

## The side of each hosted seat's commander sprite.[br]
## [b]Units:[/b] base units.
@export_range(16, 64, 8) var seat_sprite_size: int = 24

var _save_number: int = 0
var _state: SaveFileSummary.State = SaveFileSummary.State.EMPTY

@onready var _card_button: Button = %CardButton
@onready var _title_label: Label = %Title
@onready var _player_label: Label = %Player
@onready var _play_time_label: Label = %PlayTime
@onready var _commander_sprite: TextureRect = %CommanderSprite
@onready var _solo_label: Label = %SoloLine
@onready var _solo_date_label: Label = %SoloDate
@onready var _hosted_label: Label = %HostedLine
@onready var _hosted_rows: VBoxContainer = %HostedRows
@onready var _info_panel: PanelContainer = %InfoPanel
@onready var _info_title_label: Label = %InfoTitle
@onready var _info_label: Label = %InfoText
@onready var _new_button: Button = %NewButton
@onready var _delete_button: Button = %DeleteButton


func _ready() -> void:
	_card_button.pressed.connect(_on_open_pressed)
	_new_button.pressed.connect(_on_open_pressed)
	_delete_button.pressed.connect(_on_delete_button_pressed)


## Shows [param summary]'s save file; [param floor_count] is the run's floor count (0: none).
func show_summary(summary: SaveFileSummary, floor_count: int) -> void:
	_save_number = summary.save_number
	_state = summary.state
	var is_ready: bool = _state == SaveFileSummary.State.READY
	var title: String = TITLE_FORMAT % [_save_number]
	_card_button.visible = is_ready
	_info_panel.visible = not is_ready
	_new_button.visible = _state == SaveFileSummary.State.EMPTY
	_delete_button.visible = _state != SaveFileSummary.State.EMPTY
	if not is_ready:
		_info_title_label.text = title
		_info_label.text = _describe_unopenable(_state)
		return
	_title_label.text = title
	_player_label.text = summary.player_name
	if summary.player_name.is_empty():
		_player_label.text = "Unknown player"
	_play_time_label.text = PLAY_TIME_FORMAT % [_format_play_time(summary.play_time_seconds)]
	_show_solo(summary, floor_count)
	_hosted_label.text = _describe_multi(summary)
	_show_seats(summary)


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


## Every line of text the card shows, joined by new lines, for tests.
func get_text() -> String:
	var labels: Array[Label] = [
		_title_label, _player_label, _play_time_label, _solo_label,
		_solo_date_label, _hosted_label, _info_title_label, _info_label,
	]
	var lines: PackedStringArray = []
	for label: Label in labels:
		if label.is_visible_in_tree() and not label.text.is_empty():
			lines.append(label.text)
	return "\n".join(lines)


func _show_solo(summary: SaveFileSummary, floor_count: int) -> void:
	var run: CampaignData.RunSummary = summary.solo_summary
	var has_run: bool = summary.solo_state == SaveFileSummary.State.READY
	var has_detail: bool = has_run and not run.is_empty()
	_commander_sprite.visible = has_detail and sprites != null
	_solo_date_label.visible = has_run
	if not has_run:
		_solo_label.text = _describe_unready_solo(summary.solo_state)
		return
	var floor_line: String = RunSummaryText.floor_text(summary.solo_floors_climbed, floor_count)
	_solo_date_label.text = LAST_PLAYED_FORMAT % [
		RunSummaryText.local_time(summary.solo_last_opened),
	]
	if not has_detail:
		_solo_label.text = floor_line
		return
	_solo_label.text = SOLO_FORMAT % [
		RunSummaryText.unit_name(run.commander_type_id), floor_line, run.gold,
	]
	if sprites != null:
		_commander_sprite.texture = sprites.sprite_for(run.commander_type_id)


# A row per hosted seat: its name and commander, as the Main Menu's hosted card names them.
func _show_seats(summary: SaveFileSummary) -> void:
	for child: Node in _hosted_rows.get_children():
		_hosted_rows.remove_child(child)
		child.queue_free()
	var is_hosted: bool = summary.multi_state == SaveFileSummary.State.READY
	_hosted_rows.visible = is_hosted
	if not is_hosted:
		return
	for seat: int in summary.multi_steam_ids.size():
		var type_id: String = ""
		if seat < summary.multi_commander_type_ids.size():
			type_id = summary.multi_commander_type_ids[seat]
		var row: HostedPlayerRow = _ROW_SCENE.instantiate()
		row.sprite_size = seat_sprite_size
		_hosted_rows.add_child(row)
		var sprite: Texture2D = sprites.sprite_for(type_id) if sprites != null else null
		var name_shown: String = HostedCampaignCard.seat_name(
				seat, summary.multi_steam_ids[seat], host_name
		)
		row.show_player(seat, name_shown, RunSummaryText.unit_name(type_id), sprite)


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
				summary.multi_player_count, RunSummaryText.local_time(summary.multi_last_opened),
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
