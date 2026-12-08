# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzz_menu_gaps.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The menus' last gaps, as the boards draw them: Main's run card with its stat tiles (Floor and
## Army in text, Gold in the accent, the suffixes muted) and its spaced, muted eyebrow; Main's
## failed Continue in the danger-edged alert (MainLoadError); Save Select with the run's card at
## radius 6 and focused, and an empty card in its dashed edge with "Empty" at 18; New Run's stat
## tiles. Staged states are noted. Runs after 499_zzzzzzzz_treasure_camp by name; ends on the map
## again, so 500 starts as before.[br]
## Needs: the map with the throwaway run in save 1, as 499_zzzzzzzz_treasure_camp leaves it.


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the menu gap shots need the map (screen %d)" % [router_screen()])
		return true
	await _main_menu_shots()
	await _save_select_shots()
	await goto(SCREEN_NEW_RUN, "menu_gaps_new_run_tiles")
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _main_menu_shots() -> void:
	await goto(SCREEN_MAIN_MENU, "menu_gaps_main_run_tiles")
	var alert: Control = scene().get_node(^"%Error")
	alert.set(&"text", "Couldn't load the run (unexpected end of file). You can abandon it.")
	note("menu gaps: the failed Continue's alert staged (MainLoadError's line)")
	await frames(SETTLE_FRAMES)
	await capture("menu_gaps_main_alert")


func _save_select_shots() -> void:
	await goto(SCREEN_SAVE_SELECT, "menu_gaps_save_select")
	var cards: Array = scene().call(&"get_cards")
	if cards.size() < 3:
		fail("Save Select shows %d cards, not 3" % [cards.size()])
		return
	var empty: SaveFileSummary = SaveFileSummary.new()
	empty.save_number = 3
	empty.state = SaveFileSummary.State.EMPTY
	(cards[2] as Node).call(&"show_summary", empty, 0)
	var open: Button = (cards[0] as Node).call(&"get_open_button")
	if open != null:
		open.grab_focus()
	note("menu gaps: save 3 staged empty; the run's card focused")
	await frames(SETTLE_FRAMES)
	await capture("menu_gaps_save_select_empty")
