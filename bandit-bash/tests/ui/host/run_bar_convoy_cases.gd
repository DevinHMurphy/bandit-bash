# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_bar_convoy_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends RefCounted
## The run bar's three run values, for tests/ui/host, on a [RunBar] alone over real runs: "Army
## N / M" and "Convoy N / M" against the seat's max army size, at the faction's 4 slots and at 8
## once the seat's max army size grows by 4; "Co-op · N players" in a 2-seat run and nothing solo.
## Writes save files, so it runs only with a test user folder.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/host"
# Starts runs in save file SAVE_NUMBER.
const NEEDS_TEST_USER_FOLDER: bool = true

const BAR_SCENE: String = "res://ui/host/run_bar.tscn"

const SAVE_NUMBER: int = 2
const RUN_SEED: int = 0x51A7E
const STEAM_IDS: Array[int] = [0x7111, 0x7222]

# How much the 8-slot case grows the max army size by, from the faction's 4.
const EXTRA_SLOTS: float = 4.0

var _check: Callable
var _root: Window = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	_test_solo()
	_test_coop()
	SaveService.close_save_file()
	SaveFile.delete_folder("user://saves/")


func _test_solo() -> void:
	SaveFile.delete_folder("user://saves/")
	SaveService.open_save_file(SAVE_NUMBER)
	var err: Error = SaveService.start_new_solo_run(RUN_SEED)
	var session: CampaignSession = CampaignService.session
	if err != OK or session == null or session.run == null:
		_check.call("run bar: a solo run starts", false, error_string(err))
		return
	var seat_run: SeatRun = session.run.seat_run(0)
	var bar: RunBar = _add()
	bar.title = "Campaign map"
	bar.show_run(session.run, 0)
	var four: PackedStringArray = bar.get_texts()
	seat_run.add_value_change(CampaignValue.Key.MAX_ARMY_SIZE, EXTRA_SLOTS, "test", "Test")
	bar.show_run(session.run, 0)
	var eight: PackedStringArray = bar.get_texts()
	_check.call("run bar: Army and Convoy against the 4-slot max, solo with no co-op chip", (
			four[0] == "Campaign map"
			and four[3] == "Army %d / 4" % [seat_run.army.size()]
			and four[4] == "Convoy %d / 4" % [seat_run.convoy.size()]
			and four[5].is_empty()
	), str(four))
	_check.call("run bar: Army and Convoy follow an 8-slot max", (
			eight[3] == "Army %d / 8" % [seat_run.army.size()]
			and eight[4] == "Convoy %d / 8" % [seat_run.convoy.size()]
	), str(eight))
	_remove(bar)


func _test_coop() -> void:
	SaveService.close_save_file()
	SaveFile.delete_folder("user://saves/")
	SaveService.open_save_file(SAVE_NUMBER)
	var ids: PackedInt64Array = []
	for steam_id: int in STEAM_IDS:
		ids.append(steam_id)
	var err: Error = SaveService.start_new_multiplayer_run(ids)
	var session: CampaignSession = CampaignService.session
	if err != OK or session == null or session.run == null:
		_check.call("run bar: a 2-seat run starts", false, error_string(err))
		return
	var bar: RunBar = _add()
	bar.show_run(session.run, 1)
	var texts: PackedStringArray = bar.get_texts()
	_check.call("run bar: a 2-seat run reads \"Co-op · 2 players\"", (
			texts[5] == "Co-op · 2 players"
	), str(texts))
	_remove(bar)


func _add() -> RunBar:
	var bar: RunBar = (load(BAR_SCENE) as PackedScene).instantiate() as RunBar
	_root.add_child(bar)
	return bar


func _remove(bar: RunBar) -> void:
	_root.remove_child(bar)
	bar.free()
