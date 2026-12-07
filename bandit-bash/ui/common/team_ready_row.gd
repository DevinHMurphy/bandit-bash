# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     team_ready_row.gd
# Author:
# Created:  November 24, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name TeamReadyRow
extends PanelContainer
## One seat's line in a [TeamReadyStatus], drawn as the Loading board's row: a panel edged on the
## left in the seat's colour, the player's name in that colour with their commander under it and
## the commander's sprite where the status gives one, its machine's load as a bar where the status
## shows bars ([member shows_bar]), and its state on the right: "Ready" in the heal text colour,
## "Done", "Choosing", or "Loading 72%" muted. The colour never stands alone: the name and state
## say the same. Reading only; takes no input.
##
## @tutorial(Co-op ready checks): docs/plans/2026-11-24-coop-ready-checks.md

## The format of a loading seat's state: [code]%s[/code] the state's name, [code]%d[/code] its load
## in whole percent.
const LOADING_FORMAT: String = "%s %d%%"

# Percent in a whole load, for LOADING_FORMAT.
const _PERCENT: float = 100.0

## Whether the load bar shows between the name and the state. [b]Off:[/b] the name and state only.
@export var shows_bar: bool = false:
	set(value):
		shows_bar = value
		if not is_node_ready():
			return
		_bar.visible = shows_bar

## The width of the seat's colour edge on the row's left.[br]
## [b]Units:[/b] base units. Taken from the Loading board (4). [b]0:[/b] no edge; the name's
## colour still tells the seat.
@export_range(0, 8, 1) var edge_width: int = 4:
	set(value):
		edge_width = value
		if is_node_ready():
			_apply_look()

## The space between the row's edge and its contents, left and right; the edge is inside it.[br]
## [b]Units:[/b] base units. Taken from the Loading board (16).
@export_range(0.0, 32.0, 1.0) var side_padding: float = 16.0:
	set(value):
		side_padding = value
		if is_node_ready():
			_apply_look()

## The row's height at the least, with a bar or a commander to show.[br]
## [b]Units:[/b] base units. Taken from the Loading board (56). [b]0:[/b] as tall as its text.
@export_range(0.0, 120.0, 1.0) var full_height: float = 56.0:
	set(value):
		full_height = value
		if is_node_ready():
			_apply_look()

var _state: TeamReadyStatus.State = TeamReadyStatus.State.LOADING
var _seat: int = -1

@onready var _name_label: Label = %Name
@onready var _commander_label: Label = %Commander
@onready var _sprite: TextureRect = %Sprite
@onready var _bar: ProgressBar = %Bar
@onready var _state_label: Label = %State


func _ready() -> void:
	_bar.visible = shows_bar
	_apply_look()


## Shows [param seat_name] in [param state], its bar at [param progress] (0.0 to 1.0), in the
## colour of [param seat] (below 0: none), with [param commander_name] and its [param sprite]
## under and beside the name (empty and null: neither).
func show_seat(
		seat_name: String,
		state: TeamReadyStatus.State,
		progress: float,
		seat: int = -1,
		commander_name: String = "",
		sprite: Texture2D = null,
) -> void:
	_state = state
	_seat = seat
	_name_label.text = seat_name
	_commander_label.text = commander_name
	_commander_label.visible = not commander_name.is_empty()
	_sprite.texture = sprite
	_sprite.visible = sprite != null
	var shown: float = clampf(progress, 0.0, 1.0)
	_bar.value = shown * _bar.max_value
	_state_label.text = TeamReadyStatus.STATE_NAMES[state]
	if state == TeamReadyStatus.State.LOADING:
		_state_label.text = LOADING_FORMAT % [
			TeamReadyStatus.STATE_NAMES[state], roundi(shown * _PERCENT),
		]
	_apply_look()


## The state shown.
func get_state() -> TeamReadyStatus.State:
	return _state


## The name shown, for tests.
func get_name_text() -> String:
	return _name_label.text


## The commander named under the name; empty for none. For tests.
func get_commander_text() -> String:
	return _commander_label.text if _commander_label.visible else ""


## The commander's sprite shown; null for none. For tests.
func get_sprite() -> Texture2D:
	return _sprite.texture if _sprite.visible else null


## The seat whose colour shows; -1 for none. For tests.
func get_swatch_seat() -> int:
	return _seat if _seat >= 0 else -1


## The state as shown ("Ready", "Loading 72%"), for tests.
func get_state_text() -> String:
	return _state_label.text


## The load the bar shows, 0.0 to 1.0, for tests.
func get_progress() -> float:
	return _bar.value / _bar.max_value


## Whether the bar shows, for tests.
func is_bar_shown() -> bool:
	return _bar.visible


## The row as one line, "Player 2 · Ready", for tests.
func get_line() -> String:
	return "%s · %s" % [_name_label.text, _state_label.text]


# The panel with the seat's edge, the name in the seat's text colour, the state's colour, and the
# bar's fill: the heal colour once loaded, the accent while loading.
func _apply_look() -> void:
	var edge: Color = UiTokens.seat_color(_seat) if _seat >= 0 else Color.TRANSPARENT
	var box: StyleBoxFlat = SeatEdge.box(
			get_theme_stylebox(&"panel", &"RowPanel"), UiTokens.color(UiTokens.PANEL), edge,
			edge_width if _seat >= 0 else 0
	)
	box.content_margin_left = side_padding
	box.content_margin_right = side_padding
	add_theme_stylebox_override(&"panel", box)
	var tall: bool = shows_bar or _commander_label.visible
	custom_minimum_size.y = full_height if tall else 0.0
	if _seat >= 0:
		_name_label.add_theme_color_override(&"font_color", UiTokens.seat_text_color(_seat))
	else:
		_name_label.remove_theme_color_override(&"font_color")
	var is_ready: bool = _state == TeamReadyStatus.State.READY
	_state_label.theme_type_variation = &"MutedLabel"
	_state_label.remove_theme_color_override(&"font_color")
	if is_ready:
		_state_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.HEAL_TEXT))
	elif _state == TeamReadyStatus.State.DONE:
		_state_label.theme_type_variation = &"SmallLabel"
	var is_loading: bool = _state == TeamReadyStatus.State.LOADING
	_bar.remove_theme_stylebox_override(&"fill")
	var fill: StyleBoxFlat = SeatEdge.filled(
			_bar.get_theme_stylebox(&"fill"), UiTokens.color(
				UiTokens.ACCENT if is_loading else UiTokens.HEAL
			), Color.TRANSPARENT
	)
	_bar.add_theme_stylebox_override(&"fill", fill)
