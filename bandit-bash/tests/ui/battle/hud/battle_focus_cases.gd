# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     battle_focus_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends RefCounted
## The battle's focus ring over the pause menu, for the ui/display suite (BUG-103): the menus'
## themes draw no focus border, so in the battle the ring gameplay.tscn places must outline the
## pause menu's buttons and its Options' sliders and fields. gameplay.tscn's overlay is read for
## its layer, above the pause menu's, and its ring's colour; then the pause menu and a ring placed
## as gameplay places it are opened, and focus is moved through the menu and Options. The tree is
## paused while the menu is open, as in a solo battle; the ring runs while paused.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const HintFitCases = preload("res://tests/ui/battle/hud/hint_fit_cases.gd")

const GAMEPLAY_PATH: String = "res://ui/battle/gameplay.tscn"
const PAUSE_SCENE: PackedScene = preload("res://ui/common/pause_menu.tscn")
const RING_SCENE: PackedScene = preload("res://ui/common/focus_ring.tscn")

var _check: Callable
var _root: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the scenes are added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	var gameplay: PackedScene = load(GAMEPLAY_PATH) as PackedScene
	if gameplay == null:
		_check.call("battle focus: gameplay.tscn loads", false, GAMEPLAY_PATH)
		return
	var overlay_layer: Variant = HintFitCases.scene_value(gameplay, &"FocusOverlay", &"layer")
	var token: Variant = HintFitCases.scene_value(gameplay, &"FocusRing", &"combat_color_token")
	var pause_layer: Variant = HintFitCases.scene_value(gameplay, &"PauseMenu", &"layer")
	if pause_layer == null:
		pause_layer = HintFitCases.scene_value(PAUSE_SCENE, &"PauseMenu", &"layer")
	_check.call("battle focus: gameplay's ring is gold, on a layer above the pause menu's", (
			overlay_layer is int
			and pause_layer is int
			and (overlay_layer as int) > (pause_layer as int)
			and token == UiTokens.COMBAT_GOLD
	), "overlay %s, pause menu %s, token %s" % [overlay_layer, pause_layer, token])
	_test_pause_menu(overlay_layer as int if overlay_layer is int else 11)


# The pause menu and its Options under the ring: each focused button, slider and field is the
# ring's target and the ring shows.
func _test_pause_menu(layer: int) -> void:
	var pause: PauseMenu = PAUSE_SCENE.instantiate()
	_root.add_child(pause)
	var overlay: CanvasLayer = CanvasLayer.new()
	overlay.layer = layer
	_root.add_child(overlay)
	var ring: FocusRing = RING_SCENE.instantiate()
	ring.combat_color_token = UiTokens.COMBAT_GOLD
	overlay.add_child(ring)
	pause.open()
	# Its focus is deferred a frame; keep_focus stands for that frame.
	pause.keep_focus()
	var missed: PackedStringArray = []
	var menu_focus: Control = _root.get_viewport().gui_get_focus_owner()
	_expect(ring, menu_focus, "the menu's first button", missed)
	pause.open_options()
	var fields: Array[Control] = []
	for found: Node in pause.get_options_panel().find_children("*", "Control", true, false):
		var control: Control = found as Control
		if (
				(control is Range or control is LineEdit)
				and control.is_visible_in_tree()
				and control.focus_mode == Control.FOCUS_ALL
		):
			fields.append(control)
	for field: Control in fields:
		field.grab_focus()
		_expect(ring, field, field.name, missed)
	var case_name: String = "the ring outlines the pause menu and %d Options fields" % [fields.size()]
	_check.call("battle focus: %s" % [case_name], (
			not fields.is_empty() and missed.is_empty()
	), "; ".join(missed.slice(0, 4)))
	pause.close()
	_root.get_tree().paused = false
	overlay.free()
	pause.free()


# Appends why the ring isn't outlining focused, after a frame of following it.
func _expect(
		ring: FocusRing, focused: Control, what: String, missed: PackedStringArray
) -> void:
	ring.call(&"_process", 0.0)
	if focused == null:
		missed.append("%s: nothing has focus" % [what])
	elif ring.get_target() != focused or not ring.visible:
		missed.append("%s: ring on %s, shown %s" % [what, ring.get_target(), ring.visible])
