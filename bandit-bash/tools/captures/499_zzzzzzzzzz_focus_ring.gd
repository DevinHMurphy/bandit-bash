# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzzz_focus_ring.gd
# Author:
# Created:  December 8, 2026
# Modified: December 9, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The focus ring on each control's own corners, and New Run as its board draws it: New Run with
## the carousel focused (the ring on the selected card, no frame round the carousel; the title in
## text; Start run gold-filled), the same after a step to the next commander, and with its error
## line staged (NewRunError), short and wrapped at its 520 limit; then Save Select with the run's card focused, its ring at the card's
## radius 6. Staged states are noted. Runs after 499_zzzzzzzzzz_armory_guildhall by name; ends on
## the map again.[br]
## Needs: the map with the throwaway run, as 499_zzzzzzzzzz_armory_guildhall leaves it.

# NewRunError's line, with the reason the engine gives for a file it can't write.
const START_FAILED: String = "Couldn't start the run (Can't write file)."
# A line past the alert's 520-unit limit, to show it wrap.
const START_FAILED_LONG: String = (
		"Couldn't start the run (the save file could not be written, because the folder it"
		+ " lives in refused the write and the disk reported no free space left on it)."
)


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the focus ring shots need the map (screen %d)" % [router_screen()])
		return true
	await _new_run_shots()
	await _save_card_shot()
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _new_run_shots() -> void:
	await goto(SCREEN_NEW_RUN, "focus_ring_new_run")
	var picker: CommanderPicker = scene().call(&"get_picker")
	var carousel: CommanderCarousel = picker.get_carousel()
	if not carousel.has_focus():
		fail("New Run's carousel has no focus")
	carousel.step(1)
	note("focus ring: New Run stepped to the next commander, as the next key would")
	await frames(SETTLE_FRAMES)
	await capture("focus_ring_new_run_next")
	carousel.step(-1)
	picker.show_status(START_FAILED)
	note("focus ring: New Run's error line staged (NewRunError's state)")
	await frames(SETTLE_FRAMES)
	await capture("focus_ring_new_run_error")
	picker.show_status(START_FAILED_LONG)
	note("focus ring: New Run's error line staged past its 520 limit")
	await frames(SETTLE_FRAMES)
	await capture("focus_ring_new_run_error_long")
	picker.show_status("")


func _save_card_shot() -> void:
	await goto(SCREEN_SAVE_SELECT, "focus_ring_save_select")
	var cards: Array = scene().call(&"get_cards")
	if cards.is_empty():
		fail("Save Select shows no cards")
		return
	var open: Button = (cards[0] as Node).call(&"get_open_button")
	if open == null:
		fail("save 1's card has no button to focus")
		return
	open.grab_focus()
	note("focus ring: the run's save card focused")
	await frames(SETTLE_FRAMES)
	await capture("focus_ring_save_card")
