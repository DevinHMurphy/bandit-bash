# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_summary_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tests/save/save_case_base.gd"
## The campaign's run summary ([CampaignData.RunSummary]) cases for tests/save/run_all.gd: it
## survives a file at schema 3, empty written as an empty dictionary; a schema 2 file migrates to 3
## with an empty summary and its players kept, and a summary already there is kept for the load;
## a malformed summary reads as empty and the file still loads; a core that isn't a dictionary
## refuses the step; a schema 3 file is refused by a schema 2 reader (an older build). Writing it
## at each save through the real SaveService is checked in tests/sessions.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "save"

const SUMMARY_KEY: String = "summary"
const OLDER_SCHEMA: int = 2


func run() -> void:
	_test_round_trip()
	_test_migration()
	_test_repairs()
	_test_older_reader_refuses()


func _test_round_trip() -> void:
	_clear_test_dir()
	var campaign: CampaignData = CampaignData.create_solo(7, "berserker")
	var empty_core: Dictionary = campaign.to_envelope()[SaveFile.KEY_CORE]
	var empty_written: Variant = empty_core.get(SUMMARY_KEY)
	_check(
			"run summary: at schema 3, empty and written as {} before the run exists",
			CampaignData.SCHEMA_VERSION == 3
			and campaign.summary.is_empty()
			and _is_empty_dictionary(empty_written),
			str(empty_written)
	)
	campaign.summary = _filled()
	SaveFile.write(TEST_PATH, campaign.to_save_envelope())
	var loaded: CampaignData = CampaignData.new()
	var err: Error = loaded.load_envelope(SaveFile.read(TEST_PATH).envelope)
	var read: CampaignData.RunSummary = loaded.summary
	_check(
			"run summary: every field survives the file",
			err == OK
			and read.commander_type_id == "berserker"
			and read.level == 3
			and read.gold == 138
			and read.army_type_ids == PackedStringArray(["berserker", "archer", "archer"])
			and read.army_size == 6
			and read.heirloom_ids == PackedStringArray(["blood_mead"])
			and read.stop == "camp",
			"%s: %s" % [error_string(err), read.to_dict()]
	)


# A schema 2 file (from before the summary) loads at 3 with it empty, its players kept, and is
# written back at 3 with {}; one already holding a summary (a hand edit) keeps it.
func _test_migration() -> void:
	var envelope: Dictionary = CampaignData.create_solo(7, "iron_viper").to_save_envelope()
	envelope[SaveFile.KEY_SCHEMA_VERSION] = OLDER_SCHEMA
	(envelope[SaveFile.KEY_CORE] as Dictionary).erase(SUMMARY_KEY)
	var migrated: CampaignData = CampaignData.new()
	var err: Error = migrated.load_envelope(envelope)
	var written: Dictionary = migrated.to_envelope()
	var written_version: int = written[SaveFile.KEY_SCHEMA_VERSION]
	var written_summary: Variant = (written[SaveFile.KEY_CORE] as Dictionary).get(SUMMARY_KEY)
	_check(
			"run summary: a schema 2 campaign migrates to 3 with an empty summary, players kept",
			err == OK
			and migrated.summary.is_empty()
			and migrated.players.size() == 1
			and migrated.players[0].commander_type_id == "iron_viper"
			and written_version == CampaignData.SCHEMA_VERSION
			and _is_empty_dictionary(written_summary),
			error_string(err)
	)
	var kept: Dictionary = CampaignData.create_solo(7).to_save_envelope()
	kept[SaveFile.KEY_SCHEMA_VERSION] = OLDER_SCHEMA
	(kept[SaveFile.KEY_CORE] as Dictionary)[SUMMARY_KEY] = _filled().to_dict()
	var keeper: CampaignData = CampaignData.new()
	var kept_err: Error = keeper.load_envelope(kept)
	_check(
			"run summary: a summary already in a schema 2 file is kept by the step",
			kept_err == OK and keeper.summary.commander_type_id == "berserker",
			error_string(kept_err)
	)


# A malformed summary reads as empty and the campaign still loads; a core that isn't a dictionary
# refuses the 2 -> 3 step.
func _test_repairs() -> void:
	var bad_values: Array = [
		"not a dictionary",
		{"commander_type_id": 5},
		_with(_filled().to_dict(), "gold", -4),
		_with(_filled().to_dict(), "level", 2.5),
		_with(_filled().to_dict(), "army_type_ids", ["archer", 3]),
		_with(_filled().to_dict(), "heirloom_ids", "blood_mead"),
		_with(_filled().to_dict(), "stop", 1),
	]
	var failures: PackedStringArray = []
	for bad: Variant in bad_values:
		var envelope: Dictionary = CampaignData.create_solo(7).to_save_envelope()
		(envelope[SaveFile.KEY_CORE] as Dictionary)[SUMMARY_KEY] = bad
		var loaded: CampaignData = CampaignData.new()
		var err: Error = loaded.load_envelope(envelope)
		if err != OK or not loaded.summary.is_empty():
			failures.append("%s -> %s" % [bad, error_string(err)])
	_check(
			"run summary: a malformed summary reads as empty and the file loads",
			failures.is_empty(), "; ".join(failures)
	)
	var broken: Dictionary = CampaignData.create_solo(7).to_save_envelope()
	broken[SaveFile.KEY_SCHEMA_VERSION] = OLDER_SCHEMA
	broken[SaveFile.KEY_CORE] = "not a core"
	var refused: Error = CampaignData.new().load_envelope(broken)
	_check(
			"run summary: a schema 2 core that isn't a dictionary is refused",
			refused != OK, error_string(refused)
	)


# An older build (schema 2) refuses a schema 3 file, as any newer file is refused.
func _test_older_reader_refuses() -> void:
	var envelope: Dictionary = CampaignData.create_solo(7).to_save_envelope()
	var err: Error = SaveMigrations.run(envelope, OLDER_SCHEMA, [])
	_check(
			"run summary: a schema 3 campaign is refused by a schema 2 reader",
			err != OK, error_string(err)
	)


func _filled() -> CampaignData.RunSummary:
	var summary: CampaignData.RunSummary = CampaignData.RunSummary.new()
	summary.commander_type_id = "berserker"
	summary.level = 3
	summary.gold = 138
	summary.army_type_ids = PackedStringArray(["berserker", "archer", "archer"])
	summary.army_size = 6
	summary.heirloom_ids = PackedStringArray(["blood_mead"])
	summary.stop = "camp"
	return summary


func _is_empty_dictionary(value: Variant) -> bool:
	return value is Dictionary and (value as Dictionary).is_empty()


func _with(data: Dictionary, key: String, value: Variant) -> Dictionary:
	var changed: Dictionary = data.duplicate()
	changed[key] = value
	return changed
