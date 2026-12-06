# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     turn_track.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name TurnTrack
extends PanelContainer
## The turn and the darkness on one track (decisions.md, Battle HUD): the heading and phase chip,
## a row of [TurnTrackCell]s marking par (or a held map's END) and the darkness's ☾, the line
## against par or the turns to hold, and the darkness's line. Past par the whole panel takes the
## warning style, with a warning icon on its line, so it never relies on colour alone.[br]
## Draws a [HudViewModel.TrackView] ([method show_track]) and the phase [BattleHud] plays
## ([method show_phase]); holds no rules. On a teammate's map [method show_owner] gives its frame
## the owner's seat edge, which the warning style outranks.
##
## @tutorial(Battle HUD): docs/design/ui-redesign/decisions.md

## The phase the chip names.
enum Phase {
	## No chip: before turn 1 and once the battle has ended.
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

# The chip's panel and text types by phase, in battle_theme.tres.
const _PHASE_TYPES: Dictionary[Phase, Array] = {
	Phase.PLAYER: [&"TrackPhasePlayer", &"TrackPhasePlayerText"],
	Phase.ENEMY: [&"TrackPhaseEnemy", &"TrackPhaseEnemyText"],
	Phase.DARKNESS: [&"TrackPhaseDarkness", &"TrackPhaseDarknessText"],
}

## One turn's cell.
@export var cell_scene: PackedScene = null

@export_group("Heading")

## The heading from turn 1: [code]%d[/code] the turn.
@export var turn_format: String = "Turn %d"

## The heading before turn 1 (the opening swap window): [code]%d[/code] the par.
@export var before_first_turn_format: String = "Before turn 1 · par %d"

## The heading before turn 1 on a map with no par, or one held for its turns.
@export var before_first_turn_text: String = "Before turn 1"

## The chip in the player's phase.
@export var player_phase_text: String = "Player phase"

## The chip in the enemy's phase.
@export var enemy_phase_text: String = "Enemy phase"

## The chip in the darkness's phase.
@export var darkness_phase_text: String = "Darkness phase"

@export_group("Lines")

## Within par: [code]%d[/code] the turns to par, 1 or more.
@export var to_par_format: String = "%d to par"

## On the par turn.
@export var par_turn_text: String = "Par turn"

## Past par: [code]%d[/code] the turns over par, 1 or more.
@export var over_par_format: String = "%d over par"

## On a map with no par set.
@export var no_par_text: String = "No par"

## On a Survive or Defend map: [code]%d[/code] the turns left to hold, this one included.
@export var to_hold_format: String = "%d to hold"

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
# The frame's type as the scene sets it, given back within par on the player's own map.
var _own_type: StringName = &""

@onready var _heading: Label = %Heading
@onready var _phase_chip: PanelContainer = %PhaseChip
@onready var _phase_text: Label = %PhaseText
@onready var _cells: HBoxContainer = %Cells
@onready var _line_one: Control = %LineOne
@onready var _warn_icon: TextureRect = %WarnIcon
@onready var _line_one_text: Label = %LineOneText
@onready var _moon_icon: TextureRect = %MoonIcon
@onready var _moon_off_icon: TextureRect = %MoonOffIcon
@onready var _line_two_text: Label = %LineTwoText


func _ready() -> void:
	_own_type = theme_type_variation
	_show_phase_chip()


## Shows [param view].
func show_track(view: HudViewModel.TrackView) -> void:
	_view = view
	if view == null:
		return
	_heading.text = _heading_text(view)
	_show_cells(view.cells())
	_cells.theme_type_variation = (
			&"TrackCellsCompact" if _cells.get_child_count() > HudViewModel.TRACK_NUMBERED_CELLS
			else &"TrackCells"
	)
	_show_line_one(view)
	_show_line_two(view)
	_show_phase_chip()
	_apply_frame()


## Names [param phase] on the chip; [constant Phase.NONE] hides it. Before turn 1 no chip shows.
func show_phase(phase: Phase) -> void:
	_phase = phase
	_show_phase_chip()


## Gives the frame seat [param seat]'s edge, the owner of the teammate's map viewed; -1 gives it
## back. The warning style past par outranks it.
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


## The two lines shown, in order: par or hold (empty while hidden), then the darkness.
func get_lines() -> PackedStringArray:
	var first: String = _line_one_text.text if _line_one.visible else ""
	return PackedStringArray([first, _line_two_text.text])


## Whether the warning style shows: the frame, the line's type and its icon.
func is_warning_shown() -> bool:
	return theme_type_variation == &"TurnTrackWarning" and _warn_icon.visible


## The cells shown, turn 1 first.
func get_cells() -> Array[TurnTrackCell]:
	var shown: Array[TurnTrackCell] = []
	for child: Node in _cells.get_children():
		var cell: TurnTrackCell = child as TurnTrackCell
		if cell != null and not cell.is_queued_for_deletion():
			shown.append(cell)
	return shown


## The heading label, which [BattleHud] gives a teammate's seat colour.
func get_heading_label() -> Label:
	return _heading


func _heading_text(view: HudViewModel.TrackView) -> String:
	if view.turn >= 1:
		return turn_format % [view.turn]
	if view.has_par():
		return before_first_turn_format % [view.par]
	return before_first_turn_text


# One cell scene per turn, reused across draws; the spare ones freed.
func _show_cells(cells: Array[HudViewModel.TrackCell]) -> void:
	var shown: Array[TurnTrackCell] = get_cells()
	if cell_scene == null:
		push_error("TurnTrack: no cell scene - %s" % [name])
		return
	while shown.size() < cells.size():
		var made: TurnTrackCell = cell_scene.instantiate() as TurnTrackCell
		if made == null:
			push_error("TurnTrack: the cell scene isn't a TurnTrackCell - %s" % [cell_scene])
			return
		_cells.add_child(made)
		shown.append(made)
	for i: int in range(cells.size(), shown.size()):
		_cells.remove_child(shown[i])
		shown[i].queue_free()
	for i: int in cells.size():
		shown[i].show_cell(cells[i])


func _show_line_one(view: HudViewModel.TrackView) -> void:
	var text: String = ""
	var type: StringName = &"TrackLine"
	if view.is_hold():
		text = to_hold_format % [view.turns_to_hold]
		type = &"TrackLineHold"
	elif view.turn < 1:
		text = ""
	elif not view.has_par():
		text = no_par_text
		type = &"TrackLineQuiet"
	elif view.is_past_par():
		text = over_par_format % [view.turn - view.par]
		type = &"TrackLineWarning"
	elif view.turn == view.par:
		text = par_turn_text
	else:
		text = to_par_format % [view.par - view.turn]
	_line_one_text.text = text
	_line_one_text.theme_type_variation = type
	_line_one.visible = not text.is_empty()
	_warn_icon.visible = view.is_past_par()


func _show_line_two(view: HudViewModel.TrackView) -> void:
	var darkness: HudViewModel.DarknessView = view.darkness
	var is_coming: bool = darkness.is_coming
	if not is_coming:
		_line_two_text.text = no_darkness_text
	elif darkness.has_arrived:
		_line_two_text.text = (
				wave_now_text if darkness.turns <= 1 else wave_format % [darkness.turns]
		)
	else:
		_line_two_text.text = darkness_turn_format % [view.darkness_turn()]
	_line_two_text.theme_type_variation = &"TrackDarkLine" if is_coming else &"TrackLineQuiet"
	_moon_icon.visible = is_coming
	_moon_off_icon.visible = not is_coming


# The chip: hidden before turn 1, and for Phase.NONE.
func _show_phase_chip() -> void:
	var shown: bool = _phase != Phase.NONE and _view != null and _view.turn >= 1
	_phase_chip.visible = shown
	if not shown:
		return
	var types: Array = _PHASE_TYPES[_phase]
	_phase_chip.theme_type_variation = types[0]
	_phase_text.theme_type_variation = types[1]
	match _phase:
		Phase.ENEMY:
			_phase_text.text = enemy_phase_text
		Phase.DARKNESS:
			_phase_text.text = darkness_phase_text
		_:
			_phase_text.text = player_phase_text


# The warning style past par, else the owner's seat edge on a teammate's map, else the scene's.
func _apply_frame() -> void:
	if _view != null and _view.is_past_par():
		theme_type_variation = &"TurnTrackWarning"
	elif _owner_seat >= 0:
		theme_type_variation = StringName(
				SEAT_PANEL_TYPE + str(_owner_seat % UiTokens.SEATS.size())
		)
	else:
		theme_type_variation = _own_type
