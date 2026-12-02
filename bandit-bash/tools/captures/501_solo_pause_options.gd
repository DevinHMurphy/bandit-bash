# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     501_solo_pause_options.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The solo pause menu over the map, its Options in the buttons' place, the tree paused beneath;
## then Back and the menu closed. No Steam session runs here, so [code]open()[/code] opens it solo.
## The run has ended by now, so its buttons offer Quit to Menu and no seed shows; the map stays up
## until 700_run_end routes away.[br]
## Needs: the map, as 500_campaign_after_battle leaves it.


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		note("not on the map (screen %d), so no solo Options shot" % [router_screen()])
		return true
	var pause: Node = scene().get_node(^"PauseMenu")
	# No map node is focused, so closing gives focus back to none: a node given focus is inspected,
	# which reads the run this map no longer has.
	scene().get_viewport().gui_release_focus()
	pause.call(&"open")
	await frames(SETTLE_FRAMES)
	pause.call(&"open_options")
	await frames(SETTLE_FRAMES)
	if not pause.call(&"is_options_open"):
		fail("the solo pause menu's Options did not open")
		pause.call(&"close")
		return true
	await capture("solo_pause_options")
	pause.call(&"close_options")
	pause.call(&"close")
	await frames(SETTLE_FRAMES)
	return true
