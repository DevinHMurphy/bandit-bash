# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     focus_ring_shape_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The focus ring's target and corners, for tests/motion/run_all.gd. A control freed while focused
## leaves no ring over no control (BUG-109), out of battle under the game theme and in battle under
## the battle theme with the battle's gold ring, also mid-glide. The ring takes each corner of the
## focused control's flat style box: a theme Button's 4, a save card's 6 (MenuCardButton), the
## battle Button's own, unequal corners each as drawn; a control with no flat box to read (a plain
## focusable Control, a theme of empty and line boxes) takes the ring's corner_radius, which can
## change. The ring's frame is run by hand.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "motion"

const RING_SCENE: PackedScene = preload("res://ui/common/focus_ring.tscn")
const GAME_THEME: String = "res://ui/theme/game_theme.tres"
const BATTLE_THEME: String = "res://ui/theme/battle_theme.tres"

const BUTTON_RECT: Rect2 = Rect2(100.0, 100.0, 160.0, 40.0)
const OTHER_RECT: Rect2 = Rect2(100.0, 200.0, 240.0, 48.0)

# The theme Button's and the save card's corners (game_theme.tres). Units: base units.
const BUTTON_RADIUS: int = 4
const CARD_RADIUS: int = 6
# A corner_radius no theme box uses, so the fallback is told from a box read. Units: base units.
const FALLBACK_RADIUS: int = 9
# Unequal corners, top left, top right, bottom right, bottom left. Units: base units.
const UNEQUAL: PackedInt32Array = [1, 3, 5, 7]

var _check: Callable
var _root: Window = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the ring and its controls are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case, then frees what it added and puts Motion back.
func run() -> void:
	_test_freed_out_of_battle()
	_test_freed_in_battle()
	_test_freed_mid_glide()
	_test_theme_corners()
	_test_unequal_corners()
	_test_fallback()
	Motion.instant = false
	_root.gui_release_focus()


# BUG-109: a focused control freed leaves the ring hidden, with no target.
func _test_freed_out_of_battle() -> void:
	var holder: Control = _holder(GAME_THEME)
	var ring: FocusRing = _ring_on(holder, &"")
	var button: Button = _add_button(holder, BUTTON_RECT, &"")
	button.grab_focus()
	var shown: bool = ring.visible and ring.get_target() == button
	button.free()
	_ring_frame(ring)
	_check.call("focus ring: a focused control freed hides it, with no target (out of battle)", (
			shown and not ring.visible and ring.get_target() == null
	), _where(ring))
	_free(holder)


# The battle's gold ring over a battle-themed button, freed while focused.
func _test_freed_in_battle() -> void:
	var holder: Control = _holder(BATTLE_THEME)
	var ring: FocusRing = _ring_on(holder, UiTokens.COMBAT_GOLD)
	var button: Button = _add_button(holder, BUTTON_RECT, &"")
	button.grab_focus()
	var box: StyleBoxFlat = ring.get(&"_box") as StyleBoxFlat
	var gold: bool = box != null and box.border_color == UiTokens.combat_color(UiTokens.COMBAT_GOLD)
	var shown: bool = ring.visible and ring.get_target() == button
	button.free()
	_ring_frame(ring)
	_check.call("focus ring: a focused control freed hides it, with no target (in battle)", (
			gold and shown and not ring.visible and ring.get_target() == null
	), _where(ring))
	_free(holder)


# Freed while the ring glides to it: the glide stops with the ring hidden.
func _test_freed_mid_glide() -> void:
	Motion.instant = false
	var holder: Control = _holder(GAME_THEME)
	var ring: FocusRing = _ring_on(holder, &"")
	var first: Button = _add_button(holder, BUTTON_RECT, &"")
	var second: Button = _add_button(holder, OTHER_RECT, &"")
	first.grab_focus()
	second.grab_focus()
	var gliding: bool = ring.is_gliding()
	second.free()
	_ring_frame(ring)
	_check.call("focus ring: a control freed while the ring glides to it hides the ring", (
			gliding and not ring.visible and not ring.is_gliding() and ring.get_target() == null
	), _where(ring))
	_free(holder)


# Each control's corners as its theme draws them: the game theme's Button and save card, and the
# battle theme's Button.
func _test_theme_corners() -> void:
	Motion.instant = true
	var holder: Control = _holder(GAME_THEME)
	var ring: FocusRing = _ring_on(holder, &"")
	var button: Button = _add_button(holder, BUTTON_RECT, &"")
	var card: Button = _add_button(holder, OTHER_RECT, &"MenuCardButton")
	button.grab_focus()
	var on_button: PackedInt32Array = _corners(ring)
	card.grab_focus()
	var on_card: PackedInt32Array = _corners(ring)
	button.grab_focus()
	var back: PackedInt32Array = _corners(ring)
	_check.call("focus ring: radius 4 on a theme Button, 6 on a save card, 4 again after", (
			on_button == _all(BUTTON_RADIUS) and on_card == _all(CARD_RADIUS)
			and back == _all(BUTTON_RADIUS)
	), "button %s, card %s, back %s" % [on_button, on_card, back])
	_free(holder)
	var battle: Control = _holder(BATTLE_THEME)
	var battle_ring: FocusRing = _ring_on(battle, UiTokens.COMBAT_GOLD)
	var battle_button: Button = _add_button(battle, BUTTON_RECT, &"")
	battle_button.grab_focus()
	var drawn: StyleBoxFlat = battle_button.get_theme_stylebox(&"focus") as StyleBoxFlat
	var expected: PackedInt32Array = _corners_of(drawn) if drawn != null else PackedInt32Array()
	_check.call("focus ring: in battle it takes the battle theme's Button corners", (
			drawn != null and _corners(battle_ring) == expected
	), "%s, drawn %s" % [_corners(battle_ring), expected])
	_free(battle)


# A box with four different corners: the ring keeps each.
func _test_unequal_corners() -> void:
	var holder: Control = _holder(GAME_THEME)
	var theme: Theme = Theme.new()
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.corner_radius_top_left = UNEQUAL[0]
	box.corner_radius_top_right = UNEQUAL[1]
	box.corner_radius_bottom_right = UNEQUAL[2]
	box.corner_radius_bottom_left = UNEQUAL[3]
	theme.set_stylebox(&"focus", &"Button", box)
	holder.theme = theme
	var ring: FocusRing = _ring_on(holder, &"")
	var button: Button = _add_button(holder, BUTTON_RECT, &"")
	button.grab_focus()
	_check.call("focus ring: a box with unequal corners keeps each", (
			_corners(ring) == UNEQUAL
	), str(_corners(ring)))
	_free(holder)


# No flat box to read: a plain focusable Control, and a Button whose theme draws an empty focus box
# and a line for its look. Both take corner_radius, and follow it when it changes.
func _test_fallback() -> void:
	var holder: Control = _holder(GAME_THEME)
	var ring: FocusRing = _ring_on(holder, &"")
	ring.corner_radius = FALLBACK_RADIUS
	var plain: Control = Control.new()
	plain.focus_mode = Control.FOCUS_ALL
	holder.add_child(plain)
	plain.position = BUTTON_RECT.position
	plain.size = BUTTON_RECT.size
	plain.grab_focus()
	var on_plain: PackedInt32Array = _corners(ring)
	var lined: Theme = Theme.new()
	lined.set_stylebox(&"focus", &"Button", StyleBoxEmpty.new())
	lined.set_stylebox(&"normal", &"Button", StyleBoxLine.new())
	var lined_holder: Control = Control.new()
	lined_holder.theme = lined
	holder.add_child(lined_holder)
	var lined_button: Button = _add_button(lined_holder, OTHER_RECT, &"")
	lined_button.grab_focus()
	var on_lined: PackedInt32Array = _corners(ring)
	ring.corner_radius = BUTTON_RADIUS
	var changed: PackedInt32Array = _corners(ring)
	_check.call("focus ring: no flat box to read takes corner_radius, and follows it", (
			on_plain == _all(FALLBACK_RADIUS) and on_lined == _all(FALLBACK_RADIUS)
			and changed == _all(BUTTON_RADIUS)
	), "plain %s, lined %s, changed %s" % [on_plain, on_lined, changed])
	_free(holder)


# A control under theme_path, with the ring on a canvas layer above it, as the host places it.
func _holder(theme_path: String) -> Control:
	var holder: Control = Control.new()
	holder.theme = load(theme_path) as Theme
	_root.add_child(holder)
	return holder


func _ring_on(holder: Control, combat_token: StringName) -> FocusRing:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 100
	holder.add_child(layer)
	var ring: FocusRing = RING_SCENE.instantiate() as FocusRing
	ring.combat_color_token = combat_token
	layer.add_child(ring)
	return ring


func _add_button(parent: Control, rect: Rect2, variation: StringName) -> Button:
	var button: Button = Button.new()
	button.text = "Button"
	button.theme_type_variation = variation
	parent.add_child(button)
	button.position = rect.position
	button.size = rect.size
	return button


func _corners(ring: FocusRing) -> PackedInt32Array:
	var box: StyleBoxFlat = ring.get(&"_box") as StyleBoxFlat
	return _corners_of(box) if box != null else PackedInt32Array()


func _corners_of(box: StyleBoxFlat) -> PackedInt32Array:
	return PackedInt32Array([
		box.corner_radius_top_left, box.corner_radius_top_right,
		box.corner_radius_bottom_right, box.corner_radius_bottom_left,
	])


func _all(radius: int) -> PackedInt32Array:
	return PackedInt32Array([radius, radius, radius, radius])


func _where(ring: FocusRing) -> String:
	return "ring shown %s, target %s" % [ring.visible, ring.get_target()]


func _ring_frame(ring: FocusRing) -> void:
	ring.notification(Node.NOTIFICATION_PROCESS)


func _free(holder: Control) -> void:
	_root.gui_release_focus()
	holder.free()
