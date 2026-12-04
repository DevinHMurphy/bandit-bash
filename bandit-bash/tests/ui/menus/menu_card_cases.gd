# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     menu_card_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends RefCounted
## The menus' cards, filled by hand, for tests/ui/menus/run_all.gd: a Save Select card in every
## state (empty with New; unreadable and too new with only Delete; readable with no run, a run, a
## run saved before the summary, a hosted campaign and its seats, the play time); the Main
## Menu's run card with a summary and without; the hosted campaign card's seats; the version line.
## Saves nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"

const SAVE_CARD_SCENE: String = "res://ui/screens/save_card.tscn"
const RUN_CARD_SCENE: String = "res://ui/screens/run_card.tscn"
const HOSTED_CARD_SCENE: String = "res://ui/screens/hosted_campaign_card.tscn"
const VERSION_SCENE: String = "res://ui/screens/version_label.tscn"

# Any floor count, for the "Floor N / M" lines.
const FLOOR_COUNT: int = 10
const FLOORS_CLIMBED: int = 2
# 1 hour, 5 minutes and 59 seconds: shown as "1h 05m".
const PLAY_TIME_SECONDS: int = 3959
const PLAYER_NAME: String = "Wren"
const BERSERKER: String = "berserker"
const ARCHER: String = "archer"

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the cards are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_test_unopenable_cards()
	_test_ready_cards()
	_test_run_card()
	_test_hosted_card()
	_test_version_label()


# Empty: "Empty" and New, no Delete. Unreadable and too new: the reason and Delete, nothing opens.
func _test_unopenable_cards() -> void:
	var card: SaveCard = _add(SAVE_CARD_SCENE) as SaveCard
	card.show_summary(_summary(SaveFileSummary.State.EMPTY), FLOOR_COUNT)
	var new_button: Button = card.get_open_button()
	_check.call("save card: an empty save reads Empty, with New and no Delete", (
			new_button != null and new_button.visible and new_button.text == "New"
			and not card.get_delete_button().visible
			and card.get_text() == "Save 1\nEmpty"
	), card.get_text())
	card.show_summary(_summary(SaveFileSummary.State.UNREADABLE), FLOOR_COUNT)
	_check.call("save card: an unreadable save says so, with only Delete", (
			card.get_open_button() == null
			and card.get_delete_button().visible
			and card.get_text() == "Save 1\nCan't be read. Delete it to reuse this slot."
	), card.get_text())
	card.show_summary(_summary(SaveFileSummary.State.TOO_NEW), FLOOR_COUNT)
	_check.call("save card: a save from a newer version says so, with only Delete", (
			card.get_open_button() == null
			and card.get_delete_button().visible
			and card.get_text() == "Save 1\nMade by a newer version of the game."
	), card.get_text())
	_remove(card)


# Readable: the card opens it, with the player, play time, the solo run and the hosted campaign.
func _test_ready_cards() -> void:
	var card: SaveCard = _add(SAVE_CARD_SCENE) as SaveCard
	var no_run: SaveFileSummary = _summary(SaveFileSummary.State.READY)
	card.show_summary(no_run, FLOOR_COUNT)
	var open: Button = card.get_open_button()
	_check.call("save card: a readable save is one card that opens it, with Delete", (
			open != null and open.visible and open.focus_mode == Control.FOCUS_ALL
			and card.get_delete_button().visible
	))
	_check.call("save card: the player, the play time in hours and minutes, no run, no campaign", (
			card.get_text() == "Save 1\n%s\n1h 05m played\nNo solo run\nNo hosted campaign" % [
				PLAYER_NAME,
			]
	), card.get_text())
	var with_run: SaveFileSummary = _with_run(_filled())
	card.show_summary(with_run, FLOOR_COUNT)
	var expected_run: String = "%s · Floor %d / %d · 138 gold" % [
		RunSummaryText.unit_name(BERSERKER), FLOORS_CLIMBED, FLOOR_COUNT,
	]
	var lines: PackedStringArray = card.get_text().split("\n")
	_check.call("save card: a solo run shows its commander, floor, gold and last played date", (
			lines.has(expected_run)
			and lines.has("Last played %s" % [RunSummaryText.local_time(with_run.solo_last_opened)])
	), card.get_text())
	card.show_summary(_with_run(CampaignData.RunSummary.new()), FLOOR_COUNT)
	lines = card.get_text().split("\n")
	_check.call("save card: a run saved before the summary shows its floor alone", (
			lines.has("Floor %d / %d" % [FLOORS_CLIMBED, FLOOR_COUNT])
	), card.get_text())
	var hosted: SaveFileSummary = _summary(SaveFileSummary.State.READY)
	hosted.multi_state = SaveFileSummary.State.READY
	hosted.multi_player_count = 2
	hosted.multi_last_opened = 1_780_000_000
	hosted.multi_steam_ids = PackedStringArray(["76561198000000001", "76561198000000002"])
	hosted.multi_commander_type_ids = PackedStringArray([BERSERKER, ARCHER])
	card.show_summary(hosted, FLOOR_COUNT)
	lines = card.get_text().split("\n")
	var rows: Array[HostedPlayerRow] = card.get_hosted_rows()
	_check.call("save card: a hosted campaign shows its players, when, and a row per seat", (
			lines.has("Hosted campaign: 2 players, last played %s" % [
				RunSummaryText.local_time(hosted.multi_last_opened),
			])
			and rows.size() == 2
			and rows[0].get_player_name() == card.host_name
			and rows[1].get_commander_name() == RunSummaryText.unit_name(ARCHER)
	), card.get_text())
	card.show_summary(no_run, FLOOR_COUNT)
	_check.call("save card: no hosted campaign, no seat rows", card.get_hosted_rows().is_empty())
	_remove(card)


# The run card: where it was saved, the commander, floor / gold / army tiles, the army's sprites
# and heirlooms; a run with no summary shows the Floor tile alone.
func _test_run_card() -> void:
	var card: RunCard = _add(RUN_CARD_SCENE) as RunCard
	var summary: CampaignData.RunSummary = _filled()
	card.show_run(summary, FLOORS_CLIMBED, FLOOR_COUNT)
	_check.call("run card: the commander, floor, gold, army and where it was saved", (
			card.get_commander_name() == RunSummaryText.unit_name(BERSERKER)
			and card.get_tile_text("Floor") == "%d / %d" % [FLOORS_CLIMBED, FLOOR_COUNT]
			and card.get_tile_text("Gold") == "138"
			and card.get_tile_text("Army") == "3 / 6"
			and card.get_army_sprite_count() == 3
			and card.get_stop_text() == RunSummaryText.saved_at(summary.stop)
			and not card.get_stop_text().is_empty()
	), "%s; %s; %s; %s" % [
		card.get_commander_name(), card.get_tile_text("Floor"), card.get_tile_text("Army"),
		card.get_stop_text(),
	])
	card.show_run(CampaignData.RunSummary.new(), FLOORS_CLIMBED, FLOOR_COUNT)
	_check.call("run card: a run with no summary shows the floor alone", (
			card.get_tile_text("Floor") == "%d / %d" % [FLOORS_CLIMBED, FLOOR_COUNT]
			and card.get_commander_name().is_empty()
			and card.get_tile_text("Gold").is_empty()
			and card.get_army_sprite_count() == 0
			and card.get_stop_text().is_empty()
	))
	_remove(card)


# The hosted card: a row per seat, the host's named as such, each with its commander.
func _test_hosted_card() -> void:
	var card: HostedCampaignCard = _add(HOSTED_CARD_SCENE) as HostedCampaignCard
	var last_opened: int = 1_780_000_000
	card.show_campaign(
			PackedStringArray(["76561198000000001", "76561198000000002"]),
			PackedStringArray([BERSERKER, ARCHER]),
			FLOORS_CLIMBED,
			FLOOR_COUNT,
			last_opened
	)
	var rows: Array[HostedPlayerRow] = card.get_rows()
	_check.call("hosted card: the players and when it was played, a row per seat", (
			card.get_players_text() == HostedCampaignCard.PLAYERS_FORMAT % [
				2, RunSummaryText.local_time(last_opened),
			]
			and rows.size() == 2
			and rows[0].get_player_name() == card.host_name
			and rows[0].get_commander_name() == RunSummaryText.unit_name(BERSERKER)
			and rows[1].get_commander_name() == RunSummaryText.unit_name(ARCHER)
			and not rows[1].get_player_name().is_empty()
	), "%s; %d rows" % [card.get_players_text(), rows.size()])
	_remove(card)


func _test_version_label() -> void:
	var label: Label = _add(VERSION_SCENE) as Label
	var version: String = str(ProjectSettings.get_setting(SaveFile.VERSION_SETTING, ""))
	_check.call("version label: the game's version", (
			not version.is_empty() and label.text == "Version %s" % [version]
	), label.text)
	_remove(label)


func _summary(state: SaveFileSummary.State) -> SaveFileSummary:
	var summary: SaveFileSummary = SaveFileSummary.new()
	summary.save_number = 1
	summary.state = state
	if state == SaveFileSummary.State.READY:
		summary.player_name = PLAYER_NAME
		summary.play_time_seconds = PLAY_TIME_SECONDS
	return summary


# A readable save with a solo run holding run_summary.
func _with_run(run_summary: CampaignData.RunSummary) -> SaveFileSummary:
	var summary: SaveFileSummary = _summary(SaveFileSummary.State.READY)
	summary.solo_state = SaveFileSummary.State.READY
	summary.solo_floors_climbed = FLOORS_CLIMBED
	summary.solo_last_opened = 1_780_000_000
	summary.solo_summary = run_summary
	return summary


func _filled() -> CampaignData.RunSummary:
	var summary: CampaignData.RunSummary = CampaignData.RunSummary.new()
	summary.commander_type_id = BERSERKER
	summary.level = 3
	summary.gold = 138
	summary.army_type_ids = PackedStringArray([BERSERKER, ARCHER, ARCHER])
	summary.army_size = 6
	summary.heirloom_ids = PackedStringArray()
	summary.stop = "armory"
	return summary


func _add(path: String) -> Control:
	var scene: PackedScene = load(path) as PackedScene
	var node: Control = scene.instantiate() as Control
	_root.add_child(node)
	return node


func _remove(node: Node) -> void:
	_root.remove_child(node)
	node.free()
