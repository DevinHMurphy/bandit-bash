# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     local_seat_you_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## This machine's seat reads "You" in the [TeamReadyStatus] of the screens that name seats
## themselves, for the ui/campaign suite: Loading, before any gate state, shows this machine's bar
## alone as "You · Done", in solo and in a 2-seat run on either seat; the starting heirloom screen,
## with no session, lists both seats choosing, this machine's as "You", on either seat. The screens
## give the status the seats' own names; the status alone names this machine's seat. Autoloads are
## reached as nodes. Runs only with a test user folder, as it writes save files.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const LOADING_SCENE: String = "res://ui/screens/loading_gate.tscn"
const START_SCENE: String = "res://ui/campaign/starting_heirloom_screen.tscn"

# A save slot no other case of the suite uses.
const SAVE_NUMBER: int = 2

# Any Steam ids: the first is the host's.
const STEAM_IDS: PackedInt64Array = [0x3333, 0x4444]

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screens are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")


## Runs every case. Call only with a test user folder.
func run() -> void:
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	_test_loading_solo()
	var err: Error = _saves.call(&"start_new_multiplayer_run", STEAM_IDS)
	var session: CampaignSession = _service.get(&"session")
	_check.call("local seat you: a 2-seat run starts", (
			err == OK and session != null and session.seats == PackedInt32Array([0, 1])
	), error_string(err))
	if session != null:
		for seat: int in session.seats:
			_test_loading_coop(seat)
			_test_starting_heirloom(seat)
		_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
		_saves.call(&"abandon_run", CampaignData.Mode.MULTIPLAYER)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# No run: Loading's one bar is this machine's, read as You.
func _test_loading_solo() -> void:
	var before: CampaignSession = _service.get(&"session")
	_service.set(&"session", null)
	var lines: PackedStringArray = _loading_lines()
	_service.set(&"session", before)
	_check.call("local seat you: solo Loading shows this machine's bar as You", (
			lines == PackedStringArray(["You · Done"])
	), str(lines))


# Loading in the 2-seat run, played from seat: this machine's bar alone, read as You.
func _test_loading_coop(seat: int) -> void:
	_service.call(&"set_local_seat", seat)
	var lines: PackedStringArray = _loading_lines()
	_check.call("local seat you: co-op Loading as seat %d shows its bar as You" % [seat], (
			lines == PackedStringArray(["You · Done"])
	), str(lines))


# The starting heirloom screen in the 2-seat run, played from seat, both offers open: both seats
# choosing, seat's row You and the other by its name.
func _test_starting_heirloom(seat: int) -> void:
	_service.call(&"set_local_seat", seat)
	var screen: Control = _add(START_SCENE)
	var status: TeamReadyStatus = screen.call(&"get_ready_status")
	var is_shown: bool = status != null and status.visible
	var lines: PackedStringArray = status.get_lines() if status != null else PackedStringArray()
	_remove(screen)
	var expected: PackedStringArray = []
	for shown: int in 2:
		var name: String = "You" if shown == seat else CampaignLink.seat_name(shown)
		expected.append("%s · Choosing" % [name])
	_check.call("local seat you: the starting heirloom screen as seat %d names it You" % [seat], (
			is_shown and lines == expected
	), "shown %s, %s, wanted %s" % [is_shown, lines, expected])


func _loading_lines() -> PackedStringArray:
	var screen: Control = _add(LOADING_SCENE)
	var status: TeamReadyStatus = screen.call(&"get_status")
	var lines: PackedStringArray = status.get_lines()
	_remove(screen)
	return lines


# scene instanced into the root at SCREEN_SIZE, anchored top-left.
func _add(path: String) -> Control:
	var screen: Control = (load(path) as PackedScene).instantiate() as Control
	_root.add_child(screen)
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen.size = SCREEN_SIZE
	return screen


func _remove(screen: Control) -> void:
	_root.remove_child(screen)
	screen.free()
