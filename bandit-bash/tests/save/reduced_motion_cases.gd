# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     reduced_motion_cases.gd
# Author:
# Created:  December 3, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tests/save/save_case_base.gd"
## The reduced motion setting's [SettingsData] cases for tests/save/run_all.gd: off by default,
## written under its key, on surviving a file and a copy; a schema 3 file migrates to the current
## schema with it off and its other values kept, and a hand-written value is kept for the load; a
## value that isn't a JSON bool is repaired to off; this build's file is refused by a schema 3
## reader (an older build), as any newer file is, and leaves its settings unchanged. Whether the
## host ever hears it is checked in tests/motion, where the NetRelay autoload exists.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "save"

# The schema before reduced motion, and the migration steps a build reading it had.
const OLDER_SCHEMA: int = 3


func run() -> void:
	_test_round_trip()
	_test_migration()
	_test_repairs()
	_test_older_reader_refuses()


func _test_round_trip() -> void:
	_clear_test_dir()
	_check(
			"settings reduced motion: off by default, at schema 4 or later",
			not SettingsData.new().is_reduced_motion_on and SettingsData.SCHEMA_VERSION >= 4
	)
	var settings: SettingsData = SettingsData.new()
	settings.is_reduced_motion_on = true
	var envelope: Dictionary = settings.to_envelope()
	var written: Dictionary = envelope[SaveFile.KEY_CORE]
	_check(
			"settings reduced motion: written under its key",
			is_same(written.get(SettingsData.REDUCED_MOTION_KEY), true), str(written)
	)
	SaveFile.write(TEST_PATH, envelope)
	var loaded: SettingsData = SettingsData.new()
	var err: Error = loaded.load_envelope(SaveFile.read(TEST_PATH).envelope)
	var copied: SettingsData = loaded.copy()
	copied.is_reduced_motion_on = false
	_check(
			"settings reduced motion: on survives the file and a copy, the copy independent",
			err == OK and loaded.is_reduced_motion_on and loaded.copy().is_reduced_motion_on,
			error_string(err)
	)


# A schema 3 file (from before the setting) migrates to the current schema with it off and its
# other values kept; one already carrying a hand-written true keeps it.
func _test_migration() -> void:
	var old: Dictionary = SaveFile.make_envelope(OLDER_SCHEMA, {
		SettingsData.OPENING_SWAP_KEY: false,
		SettingsData.UNIT_INVENTORY_KEY: true,
		"music_volume": 3,
	})
	var migrated: SettingsData = SettingsData.new()
	migrated.is_reduced_motion_on = true
	var err: Error = migrated.load_envelope(old)
	var old_core: Dictionary = old[SaveFile.KEY_CORE]
	var old_version: int = old[SaveFile.KEY_SCHEMA_VERSION]
	_check(
			"settings reduced motion: a schema 3 file migrates to the current schema with it off",
			err == OK
			and not migrated.is_reduced_motion_on
			and not migrated.is_opening_swap_on
			and migrated.is_unit_inventory_shown
			and migrated.music_volume == 3
			and old_version == SettingsData.SCHEMA_VERSION
			and is_same(old_core.get(SettingsData.REDUCED_MOTION_KEY), false),
			"%s, %s" % [error_string(err), old_core]
	)
	var hand_written: Dictionary = SaveFile.make_envelope(OLDER_SCHEMA, {
		SettingsData.REDUCED_MOTION_KEY: true,
	})
	var kept: SettingsData = SettingsData.new()
	var kept_err: Error = kept.load_envelope(hand_written)
	_check(
			"settings reduced motion: a hand-written value in a schema 3 file is kept",
			kept_err == OK and kept.is_reduced_motion_on, error_string(kept_err)
	)


func _test_repairs() -> void:
	var bad_values: Array = [0, 1, "true", null, [], {}, 1.0]
	var wrong: PackedStringArray = []
	for bad: Variant in bad_values:
		var settings: SettingsData = SettingsData.new()
		settings.is_reduced_motion_on = true
		var core: Dictionary = {SettingsData.REDUCED_MOTION_KEY: bad, "sfx_volume": 8}
		var bad_err: Error = settings.load_envelope(
				SaveFile.make_envelope(SettingsData.SCHEMA_VERSION, core)
		)
		if bad_err != OK or settings.is_reduced_motion_on or settings.sfx_volume != 8:
			wrong.append("%s: %s, on %s" % [
				var_to_str(bad), error_string(bad_err), settings.is_reduced_motion_on,
			])
	_check(
			"settings reduced motion: a bad value is repaired to off, the file still loads",
			wrong.is_empty(), ", ".join(wrong)
	)


# A build at schema 3 runs SaveMigrations with its two steps; this build's file is newer, so it is
# refused, and the settings it was loading into stay as they were.
func _test_older_reader_refuses() -> void:
	var settings: SettingsData = SettingsData.new()
	settings.is_reduced_motion_on = true
	var envelope: Dictionary = settings.to_envelope()
	var older_steps: Array[Callable] = []
	for step: Callable in SettingsData._migration_steps().slice(0, OLDER_SCHEMA - 1):
		older_steps.append(step)
	var err: Error = SaveMigrations.run(envelope, OLDER_SCHEMA, older_steps)
	var version: int = envelope[SaveFile.KEY_SCHEMA_VERSION]
	_check(
			"settings reduced motion: a schema 3 reader refuses this build's newer file",
			err == ERR_FILE_UNRECOGNIZED and version == SettingsData.SCHEMA_VERSION,
			error_string(err)
	)
	var current: SettingsData = SettingsData.new()
	current.is_opening_swap_on = false
	var newer_err: Error = current.load_envelope(
			SaveFile.make_envelope(SettingsData.SCHEMA_VERSION + 1, {})
	)
	_check(
			"settings reduced motion: this build refuses a newer file, its settings unchanged",
			newer_err == ERR_FILE_UNRECOGNIZED and not current.is_opening_swap_on
	)
