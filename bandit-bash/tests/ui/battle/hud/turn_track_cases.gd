# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     turn_track_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends RefCounted
## The [TurnTrack] in every state, for the ui/display suite, drawn from [HudViewModel.TrackView]s
## built by hand: before turn 1 (with par and without), within par, the par turn, past par (the
## warning style, its icon and the over-par cells), no par, after the darkness arrives (a wave to
## come and one at the end of this turn), no darkness, a held map's turns (END, no par) and par 14
## (only the current cell numbered). Each checks the heading, both lines, the cells' states and
## marks, and the phase chip, which never shows before turn 1. A teammate's seat edge gives way to
## the warning style. hud_cases.gd plays the track through a real battle.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const TRACK_SCENE: PackedScene = preload("res://ui/battle/hud/turn_track.tscn")


var _check: Callable
var _root: Node = null
var _track: TurnTrack = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the track is added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_track = TRACK_SCENE.instantiate()
	_root.add_child(_track)
	_test_before_first_turn()
	_test_within_par()
	_test_par_turn()
	_test_past_par()
	_test_no_par()
	_test_after_arrival()
	_test_no_darkness()
	_test_hold()
	_test_par_fourteen()
	_test_phase_chip()
	_test_owner_frame()
	_track.free()


# The opening swap window: the heading names par, or none; no par line, no chip; the darkness
# line names the first turn in it, counted from turn 1.
func _test_before_first_turn() -> void:
	_track.show_phase(TurnTrack.Phase.PLAYER)
	_track.show_track(_view(0, 4, 3, false))
	var with_par: String = _track.get_heading()
	var lines: PackedStringArray = _track.get_lines()
	var chip: String = _track.get_phase_text()
	_track.show_track(_view(0, 0, 3, false))
	_check.call("turn track: before turn 1, 'Before turn 1 · par 4', no par line nor chip", (
			with_par == "Before turn 1 · par 4"
			and lines[0].is_empty()
			and lines[1] == "Darkness turn 4"
			and chip.is_empty()
			and _track.get_heading() == "Before turn 1"
	), "'%s' %s chip '%s'; no par '%s'" % [with_par, lines, chip, _track.get_heading()])


# Turn 2 of par 4, the darkness coming at the end of turn 3: "2 to par", "Darkness turn 4"; turn 1
# past, 2 now, 3 to come, 4 in the darkness with PAR (par outranks ☾), 5 the one after.
func _test_within_par() -> void:
	_track.show_track(_view(2, 4, 2, false))
	var cells: Array[TurnTrackCell] = _track.get_cells()
	var problems: PackedStringArray = _cell_problems(cells, [
		"PAST", "NOW", "FUTURE", "DARK PAR", "DARK",
	])
	_check.call("turn track: within par, 'Turn 2', '2 to par', 'Darkness turn 4', PAR on 4", (
			_track.get_heading() == "Turn 2"
			and _track.get_lines() == PackedStringArray(["2 to par", "Darkness turn 4"])
			and not _track.is_warning_shown()
			and problems.is_empty()
	), "%s %s; %s" % [_track.get_heading(), _track.get_lines(), "; ".join(problems)])


# The par turn: "Par turn", still no warning.
func _test_par_turn() -> void:
	_track.show_track(_view(4, 4, 5, false))
	_check.call("turn track: on the par turn, 'Par turn' and no warning", (
			_track.get_lines()[0] == "Par turn" and not _track.is_warning_shown()
	), str(_track.get_lines()))


# Turn 6 of par 4, no darkness: "2 over par" in the warning style with its icon; 5 past par, 6 now
# over, 7 to come.
func _test_past_par() -> void:
	var view: HudViewModel.TrackView = _view(6, 4, 0, false)
	view.darkness.is_coming = false
	_track.show_track(view)
	var cells: Array[TurnTrackCell] = _track.get_cells()
	var problems: PackedStringArray = _cell_problems(cells, [
		"PAST", "PAST", "PAST", "PAST PAR", "PAST_PAR", "NOW_OVER", "FUTURE",
	])
	_check.call("turn track: past par, '2 over par' in the warning style, over-par cells", (
			_track.get_lines()[0] == "2 over par"
			and _track.is_warning_shown()
			and _track.theme_type_variation == &"TurnTrackWarning"
			and problems.is_empty()
	), "%s %s; %s" % [_track.get_lines(), _track.theme_type_variation, "; ".join(problems)])


# A map with no par: "No par", no PAR mark, never the warning style.
func _test_no_par() -> void:
	_track.show_track(_view(7, 0, 2, false))
	var marks: PackedStringArray = []
	for cell: TurnTrackCell in _track.get_cells():
		if cell.get_mark() == "PAR":
			marks.append(str(cell.get_cell().turn))
	_check.call("turn track: with no par, 'No par', no PAR mark and no warning", (
			_track.get_lines()[0] == "No par" and marks.is_empty() and not _track.is_warning_shown()
	), "%s, PAR on %s" % [_track.get_lines(), marks])


# Once the darkness has come: the next wave in turns, or at the end of this turn; every cell to
# come is in the darkness, and ☾ marks the turn after the next wave.
func _test_after_arrival() -> void:
	_track.show_track(_view(5, 8, 2, true))
	var waiting: String = _track.get_lines()[1]
	var all_dark: bool = true
	var moon: int = 0
	for cell: TurnTrackCell in _track.get_cells():
		if cell.get_cell().turn > 5 and cell.get_box_type() != &"TrackCellDark":
			all_dark = false
		if cell.get_mark() == "☾":
			moon = cell.get_cell().turn
	_track.show_track(_view(5, 8, 1, true))
	_check.call("turn track: after arrival, 'Next darkness wave in 2 turns', then 'at the end'", (
			waiting == "Next darkness wave in 2 turns"
			and _track.get_lines()[1] == "Next darkness wave at the end of this turn"
			and all_dark
			and moon == 7
	), "'%s', '%s', dark %s, ☾ on %d" % [waiting, _track.get_lines()[1], all_dark, moon])


# A map the darkness never comes to: "No darkness" beside the struck moon; no ☾, no dark cell.
func _test_no_darkness() -> void:
	var view: HudViewModel.TrackView = _view(2, 4, 0, false)
	view.darkness.is_coming = false
	_track.show_track(view)
	var dark: int = 0
	for cell: TurnTrackCell in _track.get_cells():
		if cell.get_box_type() == &"TrackCellDark" or cell.get_mark() == "☾":
			dark += 1
	var moon_off: TextureRect = _track.get_node(^"%MoonOffIcon") as TextureRect
	_check.call("turn track: no darkness, 'No darkness' by the struck moon, no dark cell", (
			_track.get_lines()[1] == "No darkness" and moon_off.visible and dark == 0
	), "'%s', icon %s, %d dark" % [_track.get_lines()[1], moon_off.visible, dark])


# A Survive or Defend map of 6 turns on turn 3: "4 to hold", END on 6 and the track ends there,
# no PAR though the map has a par, never the warning style past it.
func _test_hold() -> void:
	var view: HudViewModel.TrackView = _view(3, 5, 0, false)
	view.darkness.is_coming = false
	view.hold_turns = 6
	view.turns_to_hold = 4
	_track.show_track(view)
	var cells: Array[TurnTrackCell] = _track.get_cells()
	var marks: PackedStringArray = []
	for cell: TurnTrackCell in cells:
		marks.append(cell.get_mark())
	view.turn = 6
	view.turns_to_hold = 1
	_track.show_track(view)
	_check.call("turn track: a held map, '4 to hold', END on its last turn, no PAR", (
			cells.size() == 6
			and marks == PackedStringArray(["", "", "", "", "", "END"])
			and _track.get_lines()[0] == "1 to hold"
			and not _track.is_warning_shown()
	), "%d cells, marks %s; then '%s'" % [cells.size(), marks, _track.get_lines()[0]])


# Par 14: past ten cells the track draws them close together and numbers the current one only.
func _test_par_fourteen() -> void:
	_track.show_track(_view(3, 14, 0, false))
	var cells: Array[TurnTrackCell] = _track.get_cells()
	var numbered: PackedStringArray = []
	for cell: TurnTrackCell in cells:
		if not cell.get_number().is_empty():
			numbered.append(cell.get_number())
	var cells_box: Control = _track.get_node(^"%Cells") as Control
	_check.call("turn track: par 14 numbers the current cell only, its cells drawn close", (
			cells.size() == 15
			and numbered == PackedStringArray(["3"])
			and cells_box.theme_type_variation == &"TrackCellsCompact"
			and cells[13].get_mark() == "PAR"
	), "%d cells, numbered %s, %s" % [cells.size(), numbered, cells_box.theme_type_variation])


# The chip names each phase from turn 1, and none for Phase.NONE.
func _test_phase_chip() -> void:
	_track.show_track(_view(2, 4, 2, false))
	var shown: PackedStringArray = []
	for phase: TurnTrack.Phase in [
		TurnTrack.Phase.PLAYER, TurnTrack.Phase.ENEMY, TurnTrack.Phase.DARKNESS,
		TurnTrack.Phase.NONE,
	]:
		_track.show_phase(phase)
		shown.append(_track.get_phase_text())
	_check.call("turn track: the chip reads each phase, and none once the battle is over", (
			shown == PackedStringArray(["Player phase", "Enemy phase", "Darkness phase", ""])
	), str(shown))


# On a teammate's map the frame takes the owner's seat edge; past par the warning style wins; on
# the player's own map the frame is its own again.
func _test_owner_frame() -> void:
	_track.show_track(_view(2, 4, 2, false))
	_track.show_owner(1)
	var seat_type: StringName = _track.theme_type_variation
	_track.show_track(_view(6, 4, 2, false))
	var warning_type: StringName = _track.theme_type_variation
	_track.show_owner(-1)
	_track.show_track(_view(2, 4, 2, false))
	_check.call("turn track: a teammate's seat edge, outranked by the warning style past par", (
			seat_type == &"HudPanelSeat1"
			and warning_type == &"TurnTrackWarning"
			and _track.theme_type_variation == &"HudFramePanel"
	), "%s, %s, %s" % [seat_type, warning_type, _track.theme_type_variation])


# A track view: turn, par, the darkness's counter and whether it has arrived.
static func _view(
		turn: int, par: int, darkness_turns: int, has_arrived: bool
) -> HudViewModel.TrackView:
	var view: HudViewModel.TrackView = HudViewModel.TrackView.new()
	view.turn = turn
	view.par = par
	view.darkness.is_coming = true
	view.darkness.turns = darkness_turns
	view.darkness.has_arrived = has_arrived
	return view


# Why cells don't read as expected, each "STATE" or "STATE MARK" in turn order (the
# TrackCell.State name, then the mark shown); empty when they do.
static func _cell_problems(
		cells: Array[TurnTrackCell], expected: PackedStringArray
) -> PackedStringArray:
	var problems: PackedStringArray = []
	if cells.size() != expected.size():
		problems.append("%d cells, expected %d" % [cells.size(), expected.size()])
		return problems
	for i: int in cells.size():
		var cell: TurnTrackCell = cells[i]
		var state: HudViewModel.TrackCell.State = cell.get_cell().state
		var shown: String = HudViewModel.TrackCell.State.find_key(state) as String
		if not cell.get_mark().is_empty():
			shown += " " + cell.get_mark()
		if shown != expected[i]:
			problems.append("cell %d: '%s', expected '%s'" % [i + 1, shown, expected[i]])
		if cell.get_box_type() != TurnTrackCell.STATE_TYPES[state][0]:
			problems.append("cell %d: box %s" % [i + 1, cell.get_box_type()])
	return problems
