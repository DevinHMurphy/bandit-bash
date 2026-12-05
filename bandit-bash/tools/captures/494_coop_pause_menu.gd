# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     494_coop_pause_menu.gd
# Author:
# Created:  November 23, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The co-op pause menu over the map, opened as each role ([method PauseMenu.open_as]), as no Steam
## session runs here: the host's menu, its Save & Quit question and its Options; the client's menu
## and its Forfeit question. Nothing pauses, so the map's hint bar shows the menu's co-op set, the
## host's menu shot again with an Xbox pad's hints (B and Menu Close), then closed by a Menu tap.
## Then the run's other variants: solo (Paused, the tree paused beneath), the host's failed save,
## the client's forfeit on its way ("Forfeiting...", Forfeit greyed) and refused. The two status
## lines are staged on the menu's %Status (a real failed save or refusal would close the save file
## or drop a seat, which later groups need). Each question is shot, then declined, and the menu
## closes after, so 500 starts on the map as before.
## [br]
## Needs: the map, as the rune bar shots leave it (493_battle_rune_bar_keywords).


const HELPER_PATH: NodePath = ^"/root/InputHelper"

# The host's failed-save and the client's refused-forfeit lines, as PauseMenu words them.
const SAVE_FAILED_TEXT: String = "Couldn't save (%s). The match goes on."
const FORFEIT_REFUSED_TEXT: String = "Couldn't forfeit: paused."


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the co-op pause menu shots need the map (screen %d)" % [router_screen()])
		return true
	var menu: PauseMenu = scene().get_node_or_null(^"PauseMenu") as PauseMenu
	if menu == null:
		fail("the map has no pause menu")
		return true
	note("co-op pause menu shots: opened as the host, then as a client, on the map")
	menu.open_as(PauseMenu.Role.HOST)
	await frames(SETTLE_FRAMES)
	await capture("coop_pause_host")
	(menu.get_node(^"%SaveQuitButton") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("coop_pause_host_save_quit")
	menu.get_save_quit_confirm().cancel()
	menu.open_options()
	await frames(SETTLE_FRAMES)
	await capture("coop_pause_options")
	menu.close_options()
	_set_family("xbox")
	await frames(SETTLE_FRAMES)
	await capture("coop_pause_host_pad")
	_tap_menu()
	await frames(SETTLE_FRAMES)
	if menu.is_open():
		fail("a Menu tap didn't close the co-op pause menu")
		menu.close()
	_set_family("keyboard")
	menu.open_as(PauseMenu.Role.CLIENT)
	await frames(SETTLE_FRAMES)
	await capture("coop_pause_client")
	(menu.get_node(^"%ForfeitButton") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("coop_pause_client_forfeit")
	menu.get_forfeit_confirm().cancel()
	menu.close()
	await _run_variants(menu)
	return true


# Solo, the host's failed save, and the client's forfeit on its way and refused.
func _run_variants(menu: PauseMenu) -> void:
	note("pause variant shots: the failed save and the refusal staged on the menu's status line")
	menu.open_as(PauseMenu.Role.SOLO)
	await frames(SETTLE_FRAMES)
	await capture("pause_solo")
	menu.close()
	menu.open_as(PauseMenu.Role.HOST)
	_stage_status(menu, SAVE_FAILED_TEXT % [error_string(ERR_FILE_CANT_WRITE)])
	await frames(SETTLE_FRAMES)
	await capture("coop_pause_host_save_failed")
	menu.close()
	menu.set(&"_is_forfeiting", true)
	menu.open_as(PauseMenu.Role.CLIENT)
	await frames(SETTLE_FRAMES)
	await capture("coop_pause_client_forfeiting")
	menu.close()
	menu.set(&"_is_forfeiting", false)
	menu.open_as(PauseMenu.Role.CLIENT)
	_stage_status(menu, FORFEIT_REFUSED_TEXT)
	await frames(SETTLE_FRAMES)
	await capture("coop_pause_client_forfeit_refused")
	menu.close()
	await frames(SETTLE_FRAMES)


# Shows text on the open menu's status line, as its own failure would.
func _stage_status(menu: PauseMenu, text: String) -> void:
	(menu.get_node(^"%Status") as Label).text = text


# Menu pressed and let go, as a pad's tap.
func _tap_menu() -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_START
		event.pressed = is_down
		tree.root.push_input(event, true)


# Tells the device adapters the family in use, as the addon does when a device is pressed.
func _set_family(device: String) -> void:
	var helper: Node = node(HELPER_PATH) if tree.root.has_node(HELPER_PATH) else null
	if helper != null:
		helper.emit_signal(&"device_changed", device, -1 if device == "keyboard" else 0)
