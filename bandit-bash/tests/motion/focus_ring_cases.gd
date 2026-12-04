# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     focus_ring_cases.gd
# Author:
# Created:  December 3, 2026
# Modified: December 4, 2026
# ==============================================================================

extends RefCounted
## The focus ring's cases for tests/motion/run_all.gd, its scene on a moved overlay layer: it
## ignores the mouse and takes no focus, and draws a 2-unit accent outline; the first focus jumps
## to the control's rect; the next glides there over 100 ms with the Move ease, half way at 50 ms;
## under reduced motion and while instant it jumps; it follows a focused control that moves, and
## outlines only the part inside the window of one partly outside it; it hides when focus is released, when the focused control hides, for a focus signal naming a
## hidden control, and when a mouse click hides the focus state, and shows again when a key shows
## it. Arrow keys move focus as a player would. The ring's frame is run by hand.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "motion"

const RING_SCENE: PackedScene = preload("res://ui/common/focus_ring.tscn")

# The overlay layer's offset: the ring must still land on the controls beneath, which sit on the
# root canvas. Units: pixels.
const LAYER_OFFSET: Vector2 = Vector2(30.0, 50.0)

const FIRST_RECT: Rect2 = Rect2(100.0, 100.0, 160.0, 40.0)
const SECOND_RECT: Rect2 = Rect2(100.0, 200.0, 240.0, 48.0)

var _check: Callable
var _root: Window = null
var _holder: Control = null
var _layer: CanvasLayer = null
var _ring: FocusRing = null
var _first: Button = null
var _second: Button = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the ring and its buttons are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case, then frees what it added and puts Motion back.
func run() -> void:
	_build()
	_test_look()
	_test_jump_then_glide()
	_test_jumps_reduced_and_instant()
	_test_follows_a_move()
	_test_clips_to_window()
	_test_hides()
	Motion.reduced = false
	Motion.instant = false
	_root.gui_release_focus()
	_layer.free()
	_holder.free()


func _build() -> void:
	_holder = Control.new()
	_root.add_child(_holder)
	_first = _add_button("First", FIRST_RECT)
	_second = _add_button("Second", SECOND_RECT)
	_first.focus_neighbor_bottom = _first.get_path_to(_second)
	_second.focus_neighbor_top = _second.get_path_to(_first)
	_layer = CanvasLayer.new()
	_layer.layer = 100
	_layer.offset = LAYER_OFFSET
	_root.add_child(_layer)
	_ring = RING_SCENE.instantiate() as FocusRing
	_layer.add_child(_ring)


func _test_look() -> void:
	var box: StyleBoxFlat = _ring.get(&"_box") as StyleBoxFlat
	var accent: bool = box != null and box.border_color == UiTokens.color(UiTokens.ACCENT)
	_check.call("focus ring: ignores the mouse, takes no focus, runs paused, hidden at first", (
			_ring.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and _ring.focus_mode == Control.FOCUS_NONE
			and _ring.process_mode == Node.PROCESS_MODE_ALWAYS
			and not _ring.visible
	))
	_check.call("focus ring: a 2-unit outline in the accent token, no fill", (
			accent
			and box.border_width_top == 2
			and box.border_width_left == 2
			and not box.draw_center
			and _ring.outline_width == 2.0
	))


func _test_jump_then_glide() -> void:
	_first.grab_focus()
	var jumped: bool = _ring.visible and _on(FIRST_RECT) and not _ring.is_gliding()
	_check.call("focus ring: the first focus jumps to its control's rect", (
			jumped and _ring.get_target() == _first
	), _where())
	_press_key(KEY_DOWN)
	var glide: Tween = _ring.get(&"_glide") as Tween
	var started: bool = _second.has_focus() and _ring.is_gliding() and _on(FIRST_RECT)
	if glide == null:
		_check.call("focus ring: the next focus glides", false, "no glide")
		return
	glide.custom_step(0.05)
	var halfway: Rect2 = Rect2(
			(FIRST_RECT.position + SECOND_RECT.position) / 2.0,
			(FIRST_RECT.size + SECOND_RECT.size) / 2.0
	)
	var at_half: bool = _on(halfway)
	glide.custom_step(0.05 + 0.001)
	_check.call("focus ring: the next focus glides over 100 ms, Move ease (half way at 50 ms)", (
			started and at_half and _on(SECOND_RECT) and not _ring.is_gliding()
	), _where())


func _test_jumps_reduced_and_instant() -> void:
	Motion.reduced = true
	_press_key(KEY_UP)
	var reduced_jump: bool = _first.has_focus() and _on(FIRST_RECT) and not _ring.is_gliding()
	Motion.reduced = false
	Motion.instant = true
	_press_key(KEY_DOWN)
	var instant_jump: bool = _second.has_focus() and _on(SECOND_RECT) and not _ring.is_gliding()
	Motion.instant = false
	_check.call("focus ring: under reduced motion it jumps", reduced_jump, _where())
	_check.call("focus ring: while instant it jumps", instant_jump, _where())


# The focused control moves (a scroll, a layout): the ring's next frame puts it on the new rect.
func _test_follows_a_move() -> void:
	var moved: Rect2 = Rect2(SECOND_RECT.position + Vector2(12.0, -20.0), SECOND_RECT.size)
	_second.position = moved.position
	_ring_frame()
	var followed: bool = _on(moved)
	_second.position = SECOND_RECT.position
	_ring_frame()
	_check.call("focus ring: it follows its control when the control moves", (
			followed and _on(SECOND_RECT)
	), _where())


# A focused control partly above the window, as in a list scrolled: the ring outlines the part
# that shows and reaches no further.
func _test_clips_to_window() -> void:
	Motion.instant = true
	var half: float = FIRST_RECT.size.y / 2.0
	var outside: Rect2 = Rect2(Vector2(FIRST_RECT.position.x, -half), FIRST_RECT.size)
	_first.position = outside.position
	_first.grab_focus()
	_ring_frame()
	var clipped: bool = _on(Rect2(outside.position.x, 0.0, outside.size.x, half))
	_first.position = FIRST_RECT.position
	_ring_frame()
	Motion.instant = false
	_check.call("focus ring: a control partly outside the window is outlined where it shows", (
			clipped and _on(FIRST_RECT)
	), _where())


func _test_hides() -> void:
	_root.gui_release_focus()
	_ring_frame()
	var released: bool = not _ring.visible and _ring.get_target() == null
	_first.grab_focus()
	var back: bool = _ring.visible and _on(FIRST_RECT)
	_first.hide()
	_ring_frame()
	var hidden_control: bool = not _ring.visible and _ring.get_target() == null
	_ring.call(&"_on_viewport_gui_focus_changed", _first)
	var hidden_signal: bool = not _ring.visible
	_first.show()
	_check.call("focus ring: it hides when focus is released", released and back, _where())
	_check.call("focus ring: it hides when its control hides or focus names a hidden one", (
			hidden_control and hidden_signal
	))
	_second.grab_focus(true)
	_ring_frame()
	var clicked: bool = _second.has_focus() and not _ring.visible
	_second.grab_focus()
	_ring_frame()
	_check.call("focus ring: a click's hidden focus hides it; a key's focus shows it again", (
			clicked and _ring.visible and _on(SECOND_RECT)
	), _where())


func _add_button(text: String, rect: Rect2) -> Button:
	var button: Button = Button.new()
	button.text = text
	_holder.add_child(button)
	button.position = rect.position
	button.size = rect.size
	return button


# The ring's rect in screen space equals rect.
func _on(rect: Rect2) -> bool:
	var on_screen: Rect2 = _ring.get_global_transform_with_canvas() * Rect2(
			Vector2.ZERO, _ring.size
	)
	return on_screen.position.is_equal_approx(rect.position) and on_screen.size.is_equal_approx(
			rect.size
	)


func _where() -> String:
	var on_screen: Rect2 = _ring.get_global_transform_with_canvas() * Rect2(
			Vector2.ZERO, _ring.size
	)
	return "ring at %s, shown %s" % [on_screen, _ring.visible]


func _ring_frame() -> void:
	_ring.notification(Node.NOTIFICATION_PROCESS)


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)
