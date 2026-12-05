# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_summary_save_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tests/sessions/sessions_case_base.gd"
## The run summary through the real [code]SaveService[/code] and [code]CampaignService[/code], for
## tests/sessions/run_all.gd: a new solo run's save writes the summary from the run (commander,
## level, gold, army, its max size, heirlooms, where it was saved) and [code]get_summary()[/code]
## reads it back for Save Select; a file migrated from schema 2 shows no summary (the floor
## alone) until the next save writes it. Skipped without a test user folder.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "sessions"

const BERSERKER: String = "berserker"
const SUMMARY_KEY: String = "summary"
const OLDER_SCHEMA: int = 2


func run() -> void:
	_run(_test_written_and_read)
	_run(_test_migrated_fills_at_next_save)


# The run's save holds its summary, as the run stands, and get_summary() hands it to Save Select.
func _test_written_and_read() -> bool:
	if _skipped("run summary written at a save"):
		return true
	var saves: Node = root.get_node(^"SaveService")
	var service: Node = root.get_node(^"CampaignService")
	_open_fresh(saves)
	saves.call(&"start_new_solo_run", RUN_SEED, BERSERKER)
	var session: CampaignSession = service.get(&"session")
	var seat_run: SeatRun = null if session == null or session.run == null else (
			session.run.seat_run(0)
	)
	if seat_run == null:
		_check("run summary: a new run is built", false)
		_finish(saves)
		return true
	var saved: CampaignData.RunSummary = _read_summary(saves)
	var commander: UnitInstance = seat_run.unit(seat_run.commander_id)
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	_check("run summary: the run's save writes it from the run", (
			saved.commander_type_id == BERSERKER
			and saved.level == commander.level
			and saved.gold == seat_run.gold
			and saved.army_type_ids == _army_types(seat_run)
			and saved.army_size == RunOperations.max_army_size(seat_run, catalog)
			and saved.heirloom_ids == seat_run.heirloom_ids()
			and _is_stop(saved.stop)
	), str(saved.to_dict()))
	var shown: SaveFileSummary = saves.call(&"get_summary", 1)
	_check("run summary: get_summary() reads it back for Save Select", (
			shown.solo_state == SaveFileSummary.State.READY
			and shown.solo_summary.to_dict() == saved.to_dict()
	), str(shown.solo_summary.to_dict()))
	_finish(saves)
	return true


# A file put back to schema 2 (no summary) shows the floor alone; Continue and a save write it.
func _test_migrated_fills_at_next_save() -> bool:
	if _skipped("run summary after migration"):
		return true
	var saves: Node = root.get_node(^"SaveService")
	_open_fresh(saves)
	saves.call(&"start_new_solo_run", RUN_SEED, BERSERKER)
	saves.call(&"close_save_file")
	var path: String = (saves.call(&"get_save_file_dir", 1) as String) + CampaignData.get_file_name(
			CampaignData.Mode.SOLO
	)
	var envelope: Dictionary = SaveFile.read(path).envelope
	envelope[SaveFile.KEY_SCHEMA_VERSION] = OLDER_SCHEMA
	(envelope[SaveFile.KEY_CORE] as Dictionary).erase(SUMMARY_KEY)
	var rewritten: Error = SaveFile.write(path, envelope)
	var before: SaveFileSummary = saves.call(&"get_summary", 1)
	_check("run summary: a schema 2 save shows no summary, only the floor", (
			rewritten == OK
			and before.solo_state == SaveFileSummary.State.READY
			and before.solo_summary.is_empty()
	), "%s; %s" % [error_string(rewritten), before.solo_summary.to_dict()])
	saves.call(&"open_save_file", 1)
	var continued: Error = saves.call(&"continue_solo_run")
	var saved: Error = saves.call(&"save_checkpoint")
	var after: CampaignData.RunSummary = _read_summary(saves)
	_check("run summary: the next save after Continue writes it", (
			continued == OK and saved == OK and after.commander_type_id == BERSERKER
	), "%s, %s: %s" % [error_string(continued), error_string(saved), after.to_dict()])
	_finish(saves)
	return true


# Save file 1, opened with no saves in it.
func _open_fresh(saves: Node) -> void:
	SaveFile.delete_folder("user://saves/")
	saves.call(&"open_save_file", 1)


# Closes the save file and deletes the test saves; a run still active is abandoned first.
func _finish(saves: Node) -> void:
	if saves.call(&"has_campaign", CampaignData.Mode.SOLO):
		saves.call(&"abandon_run", CampaignData.Mode.SOLO)
	saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# The open save file 1's solo summary as written on disk.
func _read_summary(saves: Node) -> CampaignData.RunSummary:
	var path: String = (saves.call(&"get_save_file_dir", 1) as String) + CampaignData.get_file_name(
			CampaignData.Mode.SOLO
	)
	var loaded: CampaignData = CampaignData.new()
	var result: SaveFile.ReadResult = SaveFile.read(path)
	if result.error == OK:
		loaded.load_envelope(result.envelope)
	return loaded.summary


# Empty (on the map) or a node type's key in lower case.
func _is_stop(stop: String) -> bool:
	return stop.is_empty() or CampaignGraph.NodeType.has(stop.to_upper())


func _army_types(seat_run: SeatRun) -> PackedStringArray:
	var types: PackedStringArray = []
	for unit: UnitInstance in seat_run.army:
		types.append(unit.unit_type_id)
	return types


# Counts a skip and says so when this run has no test user folder.
func _skipped(case_name: String) -> bool:
	if _has_test_user_dir():
		return false
	_skips += 1
	print("SKIP  %s: needs a test user folder (see run_all.gd's class doc)" % [case_name])
	return true
