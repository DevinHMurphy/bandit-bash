# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     turn_track.gd
# Author:
# Created:  December 4, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name TurnTrack
extends PanelContainer
## The turn panel, text only (HudScreen2TrackText): "Turn N" and the phase chip ("Preparing"
## before turn 1), the par line, a held map's turns to hold, one line per seat whose
## reinforcements are on their way, and the darkness's line. Past par reads as any other turn:
## the heading's number shows it. Once the darkness has arrived the panel turns purple.[br]
## Draws a [HudViewModel.TrackView] ([method show_track]) and the phase [BattleHud] plays
## ([method show_phase]); holds no rules. On a teammate's map [method show_owner] gives its frame
## the owner's seat edge, which the purple panel outranks.
##
## @tutorial(Battle HUD): docs/design/ui-redesign/decisions.md

## The phase the chip names.
enum Phase {
	## No chip once the battle has ended; before turn 1 the chip reads "Preparing" whatever the
	## phase.
	NONE = 0,
	## The player's phase.
	PLAYER = 1,
	## The enemy's phase.
	ENEMY = 2,
	## The darkness's phase, played after the enemy's.
	DARKNESS = 3,
}

## The frame's theme type on a teammate's map, then the owner's seat (0 to 3), as [BattleHud]'s
## other panels take it.
const SEAT_PANEL_TYPE: String = "HudPanelSeat"

## The frame's theme type once the darkness has arrived.
const DARK_PANEL_TYPE: StringName = &"TurnTrackDark"

# The chip's panel and text types by phase, in battle_theme.tres; Phase.NONE's are Preparing's.
const _PHASE_TYPES: Dictionary[Phase, Array] = {
	Phase.NONE: [&"TrackPhasePreparing", &"TrackPhasePreparingText"],
	Phase.PLAYER: [&"TrackPhasePlayer", &"TrackPhasePlayerText"],
	Phase.ENEMY: [&"TrackPhaseEnemy", &"TrackPhaseEnemyText"],
	Phase.DARKNESS: [&"TrackPhaseDarkness", &"TrackPhaseDarknessText"],
}

@export_group("Heading")

## The heading from turn 1: [code]%d[/code] the turn.
@export var turn_format: String = "Turn %d"

## The heading before turn 1 (the opening swap window).
@export var before_first_turn_text: String = "Before turn 1"

## The chip before turn 1.
@export var preparing_text: String = "Preparing"

## The chip in the player's phase.
@export var player_phase_text: String = "Player phase"

## The chip in the enemy's phase.
@export var enemy_phase_text: String = "Enemy phase"

## The chip in the darkness's phase.
@export var darkness_phase_text: String = "Darkness phase"

@export_group("Lines")

## The par line: [code]%d[/code] the map's par, the same before, on and past it.
@export var par_format: String = "Par %d"

## The par line on a map with no par set.
@export var no_par_text: String = "No par"

## On a Survive or Defend map, under the par line: [code]%d[/code] the turns left to hold, this
## one included.
@export var to_hold_format: String = "%d to hold"

## A seat's reinforcements, 2 or more turns away: [code]%s[/code] the seat's name, then
## [code]%d[/code] the turns.
@export var support_format: String = "%s's reinforcements arrive in %d turns"

## A seat's reinforcements landing at next turn's player phase: [code]%s[/code] the seat's name.
@export var support_next_text: String = "%s's reinforcements arrive next turn"

## A seat's reinforcements landing at this turn's player phase, still waiting for a free tile:
## [code]%s[/code] the seat's name.
@export var support_now_text: String = "%s's reinforcements arrive this turn"

## Before the darkness arrives: [code]%d[/code] the first turn played in it.
@export var darkness_turn_format: String = "Darkness turn %d"

## After it arrives: [code]%d[/code] the turns until its next wave, 2 or more.
@export var wave_format: String = "Next darkness wave in %d turns"

## After it arrives, when the next wave comes at the end of this turn.
@export var wave_now_text: String = "Next darkness wave at the end of this turn"

## On a map the darkness never comes to.
@export var no_darkness_text: String = "No darkness"

@export_group("")

var _view: HudViewModel.TrackView = null
var _phase: Phase = Phase.NONE
var _owner_seat: int = -1
# The frame's type as the scene sets it, given back on the player's own map before the darkness.
var _own_type: StringName = &""

@onready var _heading: Label = %Heading
@onready var _phase_chip: PanelContainer = %PhaseChip
@onready var _phase_text: Label = %PhaseText
@onready var _par_line: Label = %ParLine
@onready var _hold_line: Label = %HoldLine
@onready var _support_rows: VBoxContainer = %SupportRows
@onready var _moon_icon: TextureRect = %MoonIcon
@onready var _moon_off_icon: TextureRect = %MoonOffIcon
@onready var _darkness_line: Label = %DarknessLine


func _ready() -> void:
	_own_type = theme_type_variation
	_show_phase_chip()


## Shows [param view].
func show_track(view: HudViewModel.TrackView) -> void:
	_view = view
	if view == null:
		return
	_heading.text = turn_format % [view.turn] if view.turn >= 1 else before_first_turn_text
	_par_line.text = par_format % [view.par] if view.has_par() else no_par_text
	_par_line.theme_type_variation = &"TrackLine" if view.has_par() else &"TrackLineQuiet"
	_hold_line.text = to_hold_format % [view.turns_to_hold] if view.is_hold() else ""
	_hold_line.visible = view.is_hold()
	_show_support(view)
	_show_darkness(view)
	_show_phase_chip()
	_apply_frame()


## Names [param phase] on the chip; [constant Phase.NONE] hides it from turn 1.
func show_phase(phase: Phase) -> void:
	_phase = phase
	_show_phase_chip()


## Gives the frame seat [param seat]'s edge, the owner of the teammate's map viewed; -1 gives it
## back. The purple panel after the darkness arrives outranks it.
func show_owner(seat: int) -> void:
	_owner_seat = seat
	_apply_frame()


## The view shown; null before [method show_track].
func get_view() -> HudViewModel.TrackView:
	return _view


## The heading shown.
func get_heading() -> String:
	return _heading.text


## The phase last named ([method show_phase]), shown or not.
func get_phase() -> Phase:
	return _phase


## The phase chip's text; empty while it is hidden.
func get_phase_text() -> String:
	return _phase_text.text if _phase_chip.visible else ""


## The lines shown, in order: par, the turns to hold, each seat's reinforcements, then the
## darkness; a hidden line is left out.
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = [_par_line.text]
	if _hold_line.visible:
		lines.append(_hold_line.text)
	for row: Node in _support_rows.get_children():
		var shown: Control = row as Control
		if shown != null and shown.visible:
			lines.append((shown.get_child(1) as Label).text)
	lines.append(_darkness_line.text)
	return lines


## Whether the panel shows the darkness's purple: it has arrived.
func is_dark_shown() -> bool:
	return theme_type_variation == DARK_PANEL_TYPE


## The heading label, which [BattleHud] gives a teammate's seat colour.
func get_heading_label() -> Label:
	return _heading


# One row per seat sending, each its swatch in the seat's colour and its line; the scene holds
# one row per teammate a four-seat run can have, and the rest hide.
func _show_support(view: HudViewModel.TrackView) -> void:
	# ASSUMPTION: the lines (TrackSupportLine) are combat_text_soft, not the board's #D4F5DE, which
	# no token holds; the swatch carries the seat's colour (P24 224).
	var rows: Array[Node] = _support_rows.get_children()
	for i: int in rows.size():
		var row: Control = rows[i] as Control
		var has_row: bool = i < view.support_seats.size()
		row.visible = has_row
		if not has_row:
			continue
		var seat: int = view.support_seats[i]
		(row.get_child(0) as SeatSwatch).seat = seat
		(row.get_child(1) as Label).text = _support_text(
				CampaignLink.seat_name(seat), view.support_turns[i] - maxi(view.turn, 0)
		)
	_support_rows.visible = not view.support_seats.is_empty()


func _support_text(seat_name: String, turns: int) -> String:
	if turns <= 0:
		return support_now_text % [seat_name]
	if turns == 1:
		return support_next_text % [seat_name]
	return support_format % [seat_name, turns]


func _show_darkness(view: HudViewModel.TrackView) -> void:
	var darkness: HudViewModel.DarknessView = view.darkness
	var is_coming: bool = darkness.is_coming
	if not is_coming:
		_darkness_line.text = no_darkness_text
	elif darkness.has_arrived:
		_darkness_line.text = (
				wave_now_text if darkness.turns <= 1 else wave_format % [darkness.turns]
		)
	else:
		_darkness_line.text = darkness_turn_format % [view.darkness_turn()]
	_darkness_line.theme_type_variation = &"TrackDarkLine" if is_coming else &"TrackLineQuiet"
	_moon_icon.visible = is_coming
	_moon_off_icon.visible = not is_coming


# Before turn 1 the chip reads "Preparing"; from turn 1 it names the phase, hidden for NONE.
func _show_phase_chip() -> void:
	var is_preparing: bool = _view != null and _view.turn < 1
	var shown: Phase = Phase.NONE if is_preparing else _phase
	_phase_chip.visible = _view != null and (is_preparing or _phase != Phase.NONE)
	if not _phase_chip.visible:
		return
	var types: Array = _PHASE_TYPES[shown]
	_phase_chip.theme_type_variation = types[0]
	_phase_text.theme_type_variation = types[1]
	match shown:
		Phase.PLAYER:
			_phase_text.text = player_phase_text
		Phase.ENEMY:
			_phase_text.text = enemy_phase_text
		Phase.DARKNESS:
			_phase_text.text = darkness_phase_text
		_:
			_phase_text.text = preparing_text


# The purple panel once the darkness has arrived, else the owner's seat edge on a teammate's map,
# else the scene's.
func _apply_frame() -> void:
	# ASSUMPTION: the purple panel outranks a teammate's seat edge, as the past-par warning did;
	# no board draws a teammate's map after the darkness (P24 227).
	if _view != null and _view.darkness.has_arrived:
		theme_type_variation = DARK_PANEL_TYPE
	elif _owner_seat >= 0:
		theme_type_variation = StringName(
				SEAT_PANEL_TYPE + str(_owner_seat % UiTokens.SEATS.size())
		)
	else:
		theme_type_variation = _own_type
