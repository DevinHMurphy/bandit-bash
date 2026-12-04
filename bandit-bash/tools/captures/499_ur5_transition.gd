# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_ur5_transition.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The screen host mid-swap: the map exiting as the Main Menu enters, held halfway through the
## 200 ms swap with Motion.instant off (the old screen fading out over the new one fading in and
## rising). Then Motion.instant goes back on and the map opens again, so the next group starts on
## the map as 499_unit_modifiers left it. Runs after 499_unit_modifiers by name, before
## 499_wall_joins.[br]
## Needs: the map, as the modifier row shots leave it (499_unit_modifiers).

# Half the swap: motion.md's Screen token, 200 ms out overlapping 200 ms in. Units: seconds.
const SWAP_HALFWAY: float = 0.1

# Real time left for the focus ring's glide (the Instant token, 100 ms) to land before the shot,
# as it has by the swap's halfway point in play. Units: seconds.
const RING_GLIDE_WAIT: float = 0.15


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the transition shot needs the map (screen %d)" % [router_screen()])
		return true
	await _transition_shot()
	node(^"Motion").set(&"instant", true)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _transition_shot() -> void:
	var router: Node = node(^"SceneRouter")
	var host: ScreenHost = router.call(&"get_host")
	if host == null:
		fail("the map isn't shown in a screen host")
		return
	var leaving: Node = host.get_screen()
	node(^"Motion").set(&"instant", false)
	router.call(&"goto_screen", SCREEN_MAIN_MENU)
	for _frame: int in SETTLE_FRAMES:
		if host.get_screen() != leaving:
			break
		await frames(1)
	var swap: Tween = host.get_slot().get_swap()
	if swap == null:
		fail("the swap from the map to the Main Menu had no motion")
		return
	swap.pause()
	swap.custom_step(maxf(SWAP_HALFWAY - swap.get_total_elapsed_time(), 0.0))
	# The focus ring's glide to the new focus runs on its own clock; the held swap stays put.
	await tree.create_timer(RING_GLIDE_WAIT).timeout
	note("the map to the Main Menu, held %d ms into the swap" % [
		roundi(swap.get_total_elapsed_time() * 1000.0),
	])
	await capture("ur5_map_to_main_menu_halfway")
	host.skip_swap()
	await frames(1)
