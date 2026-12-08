# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_ur6_menus.gd
# Author:
# Created:  December 4, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The menus as the boards draw them, in the screen host with its hint bar: the Main Menu with the
## run in progress, its abandon question, a four-seat hosted campaign beside the run, a failed
## Continue's line; Save Select with a save open, every card state, the delete and quit questions
## (the quit question its title alone, as drawn); New Run
## and its error line; Options, its panel checked clear of the hint bar. Runs after
## 499_ur5_transition by name; ends on the map again for 499_wall_joins.[br]
## Needs: the map with the throwaway run in save 1, as 499_ur5_transition leaves it.

const HOST_ID: String = "76561198000000001"
# No Steam account's id (below CampaignLink.STEAM_ACCOUNT_ID_MIN), so the seat reads "Player 2"
# and the shot never shows a real account's name; the same for the other two seats.
const GUEST_ID: String = "2"
const THIRD_ID: String = "3"
const FOURTH_ID: String = "4"
# A date shown on the staged cards: any fixed time.
const STAGED_TIME: int = 1_780_000_000
const STAGED_PLAY_TIME: int = 3959


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the menu shots need the map (screen %d)" % [router_screen()])
		return true
	await _main_menu_shots()
	await _save_select_shots()
	await _new_run_shots()
	await _options_shots()
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _main_menu_shots() -> void:
	await goto(SCREEN_MAIN_MENU, "ur6_main_menu_run")
	var main: Node = scene()
	var dialog: Node = main.call(&"get_dialog")
	(main.get_node(^"%AbandonButton") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("ur6_main_menu_abandon")
	(dialog.call(&"get_cancel_button") as Button).pressed.emit()
	var hosted_path: String = _hosted_path()
	# A full table beside the run: the tallest the right column gets.
	var hosted: CampaignData = CampaignData.create_multiplayer(
			RUN_SEED, PackedStringArray([HOST_ID, GUEST_ID, THIRD_ID, FOURTH_ID]),
			PackedStringArray(["serjeant", "berserker", "iron_viper", "serjeant"])
	)
	if SaveFile.write(hosted_path, hosted.to_save_envelope()) != OK:
		fail("the staged hosted campaign wasn't written")
		return
	note("ur6: a four-seat hosted campaign staged beside the run in save %d" % [SAVE_NUMBER])
	await goto(SCREEN_MAIN_MENU, "ur6_main_menu_run_and_hosted")
	SaveFile.delete(hosted_path)
	await goto(SCREEN_MAIN_MENU, "ur6_main_menu_again")
	main = scene()
	var error: Label = main.get_node(^"%Error")
	error.text = "Couldn't load the run (File corrupt). You can abandon it."
	error.visible = true
	note("ur6: the failed Continue's line staged (its text as the screen writes it)")
	await capture("ur6_main_menu_continue_failed")


func _save_select_shots() -> void:
	await goto(SCREEN_SAVE_SELECT, "ur6_save_select")
	var screen: Node = scene()
	var cards: Array = screen.call(&"get_cards")
	if cards.size() < 3:
		fail("Save Select shows %d cards, not 3" % [cards.size()])
		return
	(cards[1] as Node).call(&"show_summary", _staged_hosted(), 0)
	(cards[2] as Node).call(&"show_summary", _staged(SaveFileSummary.State.UNREADABLE, 3), 0)
	note("ur6: saves 2 and 3 staged (a hosted campaign; unreadable)")
	await frames(SETTLE_FRAMES)
	await capture("ur6_save_select_states")
	(cards[2] as Node).call(&"show_summary", _staged(SaveFileSummary.State.TOO_NEW, 3), 0)
	await frames(SETTLE_FRAMES)
	await capture("ur6_save_select_too_new")
	var dialog: Node = screen.call(&"get_dialog")
	((cards[0] as Node).call(&"get_delete_button") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("ur6_save_select_delete")
	(dialog.call(&"get_cancel_button") as Button).pressed.emit()
	dialog.call(&"ask", "Quit the game?", "", "Cancel", "Quit", MenuDialog.NARROW_WIDTH)
	note("ur6: the quit question staged (B asks it with no save open)")
	await frames(SETTLE_FRAMES)
	await capture("ur6_save_select_quit")
	(dialog.call(&"get_cancel_button") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)


func _new_run_shots() -> void:
	await goto(SCREEN_NEW_RUN, "ur6_new_run")
	# Staged: a real start here would log SaveService's error, as save 1 already has a run.
	var picker: Node = scene().call(&"get_picker")
	var reason: String = error_string(ERR_FILE_CANT_WRITE)
	picker.call(&"show_status", "Couldn't start the run (%s)." % [reason])
	note("ur6: New Run's error line staged (its text as the screen writes it)")
	await frames(SETTLE_FRAMES)
	await capture("ur6_new_run_start_failed")


func _options_shots() -> void:
	await goto(SCREEN_OPTIONS, "ur6_options")
	var panel: Control = scene().call(&"get_panel")
	var host: Node = node(^"SceneRouter").call(&"get_host")
	var hints: Control = (host.call(&"get_hint_bar") as Node).call(&"get_bar")
	var panel_bottom: float = panel.get_global_rect().end.y
	var hints_top: float = hints.get_global_rect().position.y
	note("ur6: the Options panel ends at y %d, the hint bar starts at y %d" % [
		roundi(panel_bottom), roundi(hints_top),
	])
	if panel_bottom > hints_top:
		fail("the Options panel runs under the hint bar")


func _hosted_path() -> String:
	var saves: Node = node(^"SaveService")
	return (saves.call(&"get_save_file_dir", SAVE_NUMBER) as String) + CampaignData.get_file_name(
			CampaignData.Mode.MULTIPLAYER
	)


func _staged(state: SaveFileSummary.State, save_number: int) -> SaveFileSummary:
	var summary: SaveFileSummary = SaveFileSummary.new()
	summary.save_number = save_number
	summary.state = state
	return summary


# A readable save with no solo run and a two-player hosted campaign.
func _staged_hosted() -> SaveFileSummary:
	var summary: SaveFileSummary = _staged(SaveFileSummary.State.READY, 2)
	summary.player_name = "Wren"
	summary.play_time_seconds = STAGED_PLAY_TIME
	summary.multi_state = SaveFileSummary.State.READY
	summary.multi_player_count = 2
	summary.multi_last_opened = STAGED_TIME
	summary.multi_steam_ids = PackedStringArray([HOST_ID, GUEST_ID])
	summary.multi_commander_type_ids = PackedStringArray(["serjeant", "berserker"])
	return summary
