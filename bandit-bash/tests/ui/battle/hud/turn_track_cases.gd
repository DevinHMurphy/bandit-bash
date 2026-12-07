# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     turn_track_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The text-only [TurnTrack] in every state, for the ui/display suite, drawn from
## [HudViewModel.TrackView]s built by hand: before turn 1 ("Preparing", "Par 4"), within par, past
## par (the same "Par 4", no warning), no par, a held map ("Par N" above "N to hold"), the allies'
## reinforcements (in N turns, next turn, this turn), the darkness before and after it arrives
## (the purple panel) and never, and the phase chip. A teammate's seat edge gives way to the
## purple panel. hud_cases.gd plays the panel through a real battle.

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
	_test_past_par()
	_test_no_par()
	_test_hold()
	_test_support()
	_test_after_arrival()
	_test_no_darkness()
	_test_phase_chip()
	_test_owner_frame()
	_track.free()


# The opening swap window: "Before turn 1" with the Preparing chip whatever the phase, "Par 4",
# and the darkness line naming the first turn in it, counted from turn 1.
func _test_before_first_turn() -> void:
	_track.show_phase(TurnTrack.Phase.PLAYER)
	_track.show_track(_view(0, 4, 3, false))
	var chip: String = _track.get_phase_text()
	var chip_type: StringName = (_track.get_node(^"%PhaseChip") as Control).theme_type_variation
	_check.call("turn track: before turn 1, 'Before turn 1', the Preparing chip, 'Par 4'", (
			_track.get_heading() == "Before turn 1"
			and chip == "Preparing"
			and chip_type == &"TrackPhasePreparing"
			and _track.get_lines() == PackedStringArray(["Par 4", "Darkness turn 4"])
	), "'%s' chip '%s' %s %s" % [_track.get_heading(), chip, chip_type, _track.get_lines()])


# Turn 2 of par 4, the darkness coming at the end of turn 3: "Par 4", "Darkness turn 4".
func _test_within_par() -> void:
	_track.show_track(_view(2, 4, 2, false))
	_check.call("turn track: within par, 'Turn 2', 'Par 4', 'Darkness turn 4'", (
			_track.get_heading() == "Turn 2"
			and _track.get_lines() == PackedStringArray(["Par 4", "Darkness turn 4"])
			and not _track.is_dark_shown()
	), "%s %s" % [_track.get_heading(), _track.get_lines()])


# Turn 6 of par 4: the par line reads as before, in its normal type, and the frame is its own.
func _test_past_par() -> void:
	var view: HudViewModel.TrackView = _view(6, 4, 0, false)
	view.darkness.is_coming = false
	_track.show_track(view)
	var par_line: Label = _track.get_node(^"%ParLine") as Label
	_check.call("turn track: past par, 'Par 4' in the normal colour, no warning frame", (
			_track.get_heading() == "Turn 6"
			and _track.get_lines()[0] == "Par 4"
			and par_line.theme_type_variation == &"TrackLine"
			and _track.theme_type_variation == &"HudFramePanel"
	), "%s %s %s" % [_track.get_lines(), par_line.theme_type_variation,
			_track.theme_type_variation])


# A map with no par: "No par" in the quiet type.
func _test_no_par() -> void:
	_track.show_track(_view(7, 0, 2, false))
	var par_line: Label = _track.get_node(^"%ParLine") as Label
	_check.call("turn track: with no par, 'No par' in the quiet type", (
			_track.get_lines()[0] == "No par"
			and par_line.theme_type_variation == &"TrackLineQuiet"
	), "%s %s" % [_track.get_lines(), par_line.theme_type_variation])


# A Survive or Defend map of 6 turns with par 5, on turn 3: "Par 5" above "4 to hold".
func _test_hold() -> void:
	var view: HudViewModel.TrackView = _view(3, 5, 0, false)
	view.darkness.is_coming = false
	view.hold_turns = 6
	view.turns_to_hold = 4
	_track.show_track(view)
	var lines: PackedStringArray = _track.get_lines()
	view.turn = 6
	view.turns_to_hold = 1
	_track.show_track(view)
	_check.call("turn track: a held map, 'Par 5' above '4 to hold', then '1 to hold'", (
			lines == PackedStringArray(["Par 5", "4 to hold", "No darkness"])
			and _track.get_lines()[1] == "1 to hold"
	), "%s; then %s" % [lines, _track.get_lines()])


# One line per seat sending, soonest first by seat: 3 turns away, next turn, this turn; each row's
# swatch takes its seat. No line in solo.
func _test_support() -> void:
	var view: HudViewModel.TrackView = _view(4, 6, 0, false)
	view.darkness.is_coming = false
	view.support_seats = PackedInt32Array([1, 2, 3])
	view.support_turns = PackedInt32Array([7, 5, 4])
	_track.show_track(view)
	var lines: PackedStringArray = _track.get_lines()
	var swatch: SeatSwatch = _track.get_node(^"%SupportRows/Support1/Swatch") as SeatSwatch
	var expected: PackedStringArray = [
		"Par 6",
		"%s's reinforcements arrive in 3 turns" % [CampaignLink.seat_name(1)],
		"%s's reinforcements arrive next turn" % [CampaignLink.seat_name(2)],
		"%s's reinforcements arrive this turn" % [CampaignLink.seat_name(3)],
		"No darkness",
	]
	_track.show_track(_view(4, 6, 0, false))
	_check.call("turn track: one reinforcements line per seat, in N turns, next turn, this turn", (
			lines == expected
			and swatch.seat == 2
			and _track.get_lines().size() == 2
	), "%s, swatch seat %d; solo %s" % [lines, swatch.seat, _track.get_lines()])


# Once the darkness has come: the next wave in turns, or at the end of this turn, on the purple
# panel.
func _test_after_arrival() -> void:
	_track.show_track(_view(5, 8, 2, true))
	var waiting: String = _track.get_lines()[1]
	var is_dark: bool = _track.is_dark_shown()
	_track.show_track(_view(5, 8, 1, true))
	_check.call("turn track: after arrival, the purple panel, 'Next darkness wave in 2 turns'", (
			waiting == "Next darkness wave in 2 turns"
			and _track.get_lines()[1] == "Next darkness wave at the end of this turn"
			and is_dark
			and _track.theme_type_variation == &"TurnTrackDark"
	), "'%s', '%s', dark %s" % [waiting, _track.get_lines()[1], is_dark])


# A map the darkness never comes to: "No darkness" beside the grey moon.
func _test_no_darkness() -> void:
	var view: HudViewModel.TrackView = _view(2, 4, 0, false)
	view.darkness.is_coming = false
	_track.show_track(view)
	var moon_off: TextureRect = _track.get_node(^"%MoonOffIcon") as TextureRect
	_check.call("turn track: no darkness, 'No darkness' by the grey moon", (
			_track.get_lines()[1] == "No darkness" and moon_off.visible
			and not _track.is_dark_shown()
	), "'%s', icon %s" % [_track.get_lines()[1], moon_off.visible])


# The chip names each phase from turn 1 in its own type, and none for Phase.NONE.
func _test_phase_chip() -> void:
	_track.show_track(_view(2, 4, 2, false))
	var shown: PackedStringArray = []
	var types: PackedStringArray = []
	var chip: Control = _track.get_node(^"%PhaseChip") as Control
	for phase: TurnTrack.Phase in [
		TurnTrack.Phase.PLAYER, TurnTrack.Phase.ENEMY, TurnTrack.Phase.DARKNESS,
		TurnTrack.Phase.NONE,
	]:
		_track.show_phase(phase)
		shown.append(_track.get_phase_text())
		types.append(str(chip.theme_type_variation))
	_check.call("turn track: the chip reads each phase in its type, none once the battle ends", (
			shown == PackedStringArray(["Player phase", "Enemy phase", "Darkness phase", ""])
			and types.slice(0, 3) == PackedStringArray([
				"TrackPhasePlayer", "TrackPhaseEnemy", "TrackPhaseDarkness",
			])
	), "%s %s" % [shown, types])


# On a teammate's map the frame takes the owner's seat edge; once the darkness arrives its purple
# wins; on the player's own map the frame is its own again.
func _test_owner_frame() -> void:
	_track.show_track(_view(2, 4, 2, false))
	_track.show_owner(1)
	var seat_type: StringName = _track.theme_type_variation
	_track.show_track(_view(6, 4, 2, true))
	var dark_type: StringName = _track.theme_type_variation
	_track.show_owner(-1)
	_track.show_track(_view(2, 4, 2, false))
	_check.call("turn track: a teammate's seat edge, outranked by the darkness's purple", (
			seat_type == &"HudPanelSeat1"
			and dark_type == &"TurnTrackDark"
			and _track.theme_type_variation == &"HudFramePanel"
	), "%s, %s, %s" % [seat_type, dark_type, _track.theme_type_variation])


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
