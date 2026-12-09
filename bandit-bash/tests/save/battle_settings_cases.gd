# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     battle_settings_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 9, 2026
# ==============================================================================

extends "res://tests/save/save_case_base.gd"
## The battle settings' [SettingsData] cases (Combat options' saved rows): their defaults, each
## written under its key and surviving a file and a copy; a schema 4 file migrates to the current
## schema with every default and its other values kept, hand-written values kept for the load; bad values repaired
## to the default with the rest of the file still loading; the log filters keeping known kinds
## once each in the log's order; and a schema 4 reader refusing this build's file.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "save"

# The schema before the battle settings.
const OLDER_SCHEMA: int = 4


func run() -> void:
	_test_defaults()
	_test_round_trip()
	_test_migration()
	_test_repairs()
	_test_log_filters()
	_test_older_reader_refuses()


func _test_defaults() -> void:
	var settings: SettingsData = SettingsData.new()
	_check(
			"battle settings: schema 5 or later, every log kind, log closed, normal, hints on, short",
			SettingsData.SCHEMA_VERSION >= 5
			and settings.log_filters == SettingsData.LOG_KINDS
			and not settings.is_log_open_at_start
			and settings.playback_mode == SettingsData.PlaybackMode.NORMAL
			and settings.are_tile_hints_shown
			and settings.detail_level == SettingsData.DetailLevel.SHORT,
			str(settings.log_filters)
	)


func _test_round_trip() -> void:
	_clear_test_dir()
	var settings: SettingsData = SettingsData.new()
	settings.set_log_kind_shown("movement", false)
	settings.is_log_open_at_start = true
	settings.playback_mode = SettingsData.PlaybackMode.SKIP
	settings.are_tile_hints_shown = false
	settings.detail_level = SettingsData.DetailLevel.EXTENDED
	var envelope: Dictionary = settings.to_envelope()
	var core: Dictionary = envelope[SaveFile.KEY_CORE]
	_check(
			"battle settings: written under their keys, modes by name",
			_is_written(core, SettingsData.LOG_FILTERS_KEY, ["combat", "events", "effects"])
			and is_same(core.get(SettingsData.LOG_OPEN_AT_START_KEY), true)
			and _is_written(core, SettingsData.PLAYBACK_MODE_KEY, "skip")
			and is_same(core.get(SettingsData.TILE_HINTS_KEY), false)
			and _is_written(core, SettingsData.DETAIL_LEVEL_KEY, "extended"),
			str(core)
	)
	SaveFile.write(TEST_PATH, envelope)
	var loaded: SettingsData = SettingsData.new()
	var err: Error = loaded.load_envelope(SaveFile.read(TEST_PATH).envelope)
	var copied: SettingsData = loaded.copy()
	copied.set_log_kind_shown("movement", true)
	copied.playback_mode = SettingsData.PlaybackMode.FAST
	_check(
			"battle settings: survive the file and a copy, the copy independent",
			err == OK
			and not loaded.is_log_kind_shown("movement")
			and loaded.is_log_kind_shown("combat")
			and loaded.is_log_open_at_start
			and loaded.playback_mode == SettingsData.PlaybackMode.SKIP
			and not loaded.are_tile_hints_shown
			and loaded.detail_level == SettingsData.DetailLevel.EXTENDED
			and copied.is_log_kind_shown("movement"),
			"%s, %s" % [error_string(err), loaded.log_filters]
	)


# A schema 4 file gets every battle default and keeps its own values; a hand-written battle value
# in a schema 4 file is kept for the load.
func _test_migration() -> void:
	var old: Dictionary = SaveFile.make_envelope(OLDER_SCHEMA, {
		SettingsData.REDUCED_MOTION_KEY: true,
		SettingsData.OPENING_SWAP_KEY: false,
		"music_volume": 2,
	})
	var migrated: SettingsData = SettingsData.new()
	migrated.playback_mode = SettingsData.PlaybackMode.FAST
	migrated.are_tile_hints_shown = false
	var err: Error = migrated.load_envelope(old)
	var core: Dictionary = old[SaveFile.KEY_CORE]
	var version: int = old[SaveFile.KEY_SCHEMA_VERSION]
	_check(
			"battle settings: a schema 4 file migrates to the current one with the defaults, kept",
			err == OK
			and version == SettingsData.SCHEMA_VERSION
			and _is_written(core, SettingsData.LOG_FILTERS_KEY, Array(SettingsData.LOG_KINDS))
			and is_same(core.get(SettingsData.LOG_OPEN_AT_START_KEY), false)
			and _is_written(core, SettingsData.PLAYBACK_MODE_KEY, "normal")
			and is_same(core.get(SettingsData.TILE_HINTS_KEY), true)
			and _is_written(core, SettingsData.DETAIL_LEVEL_KEY, "short")
			and migrated.playback_mode == SettingsData.PlaybackMode.NORMAL
			and migrated.are_tile_hints_shown
			and migrated.is_reduced_motion_on
			and not migrated.is_opening_swap_on
			and migrated.music_volume == 2,
			"%s, %s" % [error_string(err), core]
	)
	var hand_written: Dictionary = SaveFile.make_envelope(OLDER_SCHEMA, {
		SettingsData.PLAYBACK_MODE_KEY: "fast",
		SettingsData.LOG_FILTERS_KEY: ["effects"],
	})
	var kept: SettingsData = SettingsData.new()
	var kept_err: Error = kept.load_envelope(hand_written)
	_check(
			"battle settings: hand-written values in a schema 4 file are kept",
			kept_err == OK
			and kept.playback_mode == SettingsData.PlaybackMode.FAST
			and kept.log_filters == PackedStringArray(["effects"]),
			error_string(kept_err)
	)
	var broken: Dictionary = {
		SaveFile.KEY_SCHEMA_VERSION: OLDER_SCHEMA,
		SaveFile.KEY_CORE: "not a dictionary",
	}
	var broken_err: Error = SettingsData._add_battle_settings(broken)
	_check(
			"battle settings: the step refuses a file with no core dictionary",
			broken_err == ERR_INVALID_DATA, error_string(broken_err)
	)


# Every bad value of each new key repairs to its default; the file's other values still load.
func _test_repairs() -> void:
	var bad_values: Array = [0, 1, 2.0, "", "FAST", "true", null, [], {}]
	var wrong: PackedStringArray = []
	for bad: Variant in bad_values:
		var settings: SettingsData = SettingsData.new()
		settings.is_log_open_at_start = true
		settings.playback_mode = SettingsData.PlaybackMode.SKIP
		settings.are_tile_hints_shown = false
		settings.detail_level = SettingsData.DetailLevel.EXTENDED
		var core: Dictionary = {
			SettingsData.LOG_OPEN_AT_START_KEY: bad,
			SettingsData.PLAYBACK_MODE_KEY: bad,
			SettingsData.TILE_HINTS_KEY: bad,
			SettingsData.DETAIL_LEVEL_KEY: bad,
			"sfx_volume": 7,
		}
		var err: Error = settings.load_envelope(
				SaveFile.make_envelope(SettingsData.SCHEMA_VERSION, core)
		)
		if (
				err != OK
				or settings.is_log_open_at_start
				or settings.playback_mode != SettingsData.PlaybackMode.NORMAL
				or not settings.are_tile_hints_shown
				or settings.detail_level != SettingsData.DetailLevel.SHORT
				or settings.sfx_volume != 7
		):
			wrong.append("%s: %s" % [var_to_str(bad), error_string(err)])
	_check(
			"battle settings: bad values repair to their defaults, the file still loads",
			wrong.is_empty(), ", ".join(wrong)
	)


# Not an array: every kind. An array: its known kinds once each, in the log's order; an unknown or
# non-String entry dropped; an empty array kept (every kind hidden is a choice).
func _test_log_filters() -> void:
	var cases: Array[Array] = [
		[null, SettingsData.LOG_KINDS],
		["combat", SettingsData.LOG_KINDS],
		[{"combat": true}, SettingsData.LOG_KINDS],
		[[], PackedStringArray()],
		[["effects", "combat", "effects"], PackedStringArray(["combat", "effects"])],
		[["weather", 3, null, "events"], PackedStringArray(["events"])],
	]
	var wrong: PackedStringArray = []
	for row: Array in cases:
		var settings: SettingsData = SettingsData.new()
		var core: Dictionary = {SettingsData.LOG_FILTERS_KEY: row[0]}
		var err: Error = settings.load_envelope(
				SaveFile.make_envelope(SettingsData.SCHEMA_VERSION, core)
		)
		var expected: PackedStringArray = row[1]
		if err != OK or settings.log_filters != expected:
			wrong.append("%s -> %s" % [var_to_str(row[0]), settings.log_filters])
	var toggled: SettingsData = SettingsData.new()
	toggled.set_log_kind_shown("combat", false)
	toggled.set_log_kind_shown("combat", true)
	toggled.set_log_kind_shown("events", false)
	if toggled.log_filters != PackedStringArray(["combat", "movement", "effects"]):
		wrong.append("toggled -> %s" % [toggled.log_filters])
	_check("battle settings: the log filters keep known kinds once, in order", wrong.is_empty(),
			", ".join(wrong))


# A build at schema 4 refuses this build's file, which stays as it was.
func _test_older_reader_refuses() -> void:
	var envelope: Dictionary = SettingsData.new().to_envelope()
	var older_steps: Array[Callable] = []
	for step: Callable in SettingsData._migration_steps().slice(0, OLDER_SCHEMA - 1):
		older_steps.append(step)
	var err: Error = SaveMigrations.run(envelope, OLDER_SCHEMA, older_steps)
	var version: int = envelope[SaveFile.KEY_SCHEMA_VERSION]
	_check(
			"battle settings: a schema 4 reader refuses this build's file",
			err == ERR_FILE_UNRECOGNIZED and version == SettingsData.SCHEMA_VERSION,
			error_string(err)
	)


# True when core holds value under key, compared as written text (an Array, a String or a bool).
func _is_written(core: Dictionary, key: String, value: Variant) -> bool:
	return var_to_str(core.get(key)) == var_to_str(value)
