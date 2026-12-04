# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     380_battle_pause.gd
# Author:
# Created:  November 19, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The battle's pause menu, opened over the board by a Menu tap and shot with the keyboard's
## hints, then an Xbox pad's (B and Menu Resume), then closed by another Menu tap.[br]
## Needs: the battle screen open (250_campaign_map).

const HELPER_PATH: NodePath = ^"/root/InputHelper"


func run() -> bool:
	var pause: Node = scene().get_node(^"PauseMenu")
	_set_family("keyboard")
	_tap_menu()
	await frames(SETTLE_FRAMES)
	if not pause.call(&"is_open"):
		fail("a Menu tap didn't open the battle's pause menu")
		pause.call(&"open")
		await frames(SETTLE_FRAMES)
	await capture("battle_pause")
	_set_family("xbox")
	await frames(SETTLE_FRAMES)
	await capture("battle_pause_pad")
	_tap_menu()
	await frames(SETTLE_FRAMES)
	if pause.call(&"is_open"):
		fail("a Menu tap didn't close the battle's pause menu")
		pause.call(&"close")
	_set_family("keyboard")
	await frames(SETTLE_FRAMES)
	return true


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
