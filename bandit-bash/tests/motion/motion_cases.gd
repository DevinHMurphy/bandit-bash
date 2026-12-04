# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     motion_cases.gd
# Author:
# Created:  December 3, 2026
# Modified: December 3, 2026
# ==============================================================================

extends RefCounted
## The [code]Motion[/code] autoload's cases for tests/motion/run_all.gd: the durations, eases and
## stagger gaps match tokens.json and motion.md, and an ease is applied as named; speed scales a
## tween and a speed of 0 is refused; skip ends a tween at its final values, its callbacks called,
## and leaves a forever loop alone; instant ends a tween in its first frame; fade, rise, stagger
## and count play in full, a rise cut to the longest move; under reduced motion each becomes a
## 100 ms fade with nothing moving and a count shows its final value at once; a stagger starts
## each item one gap after the one before. Every tween is stepped by hand, a frame at a time.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "motion"

# The values tokens.json (motion) and motion.md (Tokens) give; the suite can't read docs/.
# Units: seconds.
const EXPECTED_SECONDS: Array[float] = [0.1, 0.15, 0.25, 0.4, 0.6]
const EXPECTED_STAGGER: Array[float] = [0.04, 0.06, 0.08, 0.03, 0.02]
const EXPECTED_TRANSITIONS: Array[Tween.TransitionType] = [
	Tween.TRANS_CUBIC, Tween.TRANS_QUAD, Tween.TRANS_SINE, Tween.TRANS_BACK,
]
const EXPECTED_EASES: Array[Tween.EaseType] = [
	Tween.EASE_OUT, Tween.EASE_IN, Tween.EASE_IN_OUT, Tween.EASE_OUT,
]

# One frame at 60 fps. Units: seconds.
const FRAME: float = 1.0 / 60.0

# How close two tweened floats must be.
const TOLERANCE: float = 0.001

var _check: Callable
var _root: Window = null
var _nodes: Array[Node] = []


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the test nodes are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case, then puts Motion back as it was and frees the test nodes.
func run() -> void:
	_test_tokens()
	_test_eases_applied()
	_test_speed()
	_test_skip()
	_test_instant()
	_test_helpers_in_full()
	_test_helpers_reduced()
	_test_stagger_delays()
	_reset()
	for node: Node in _nodes:
		node.free()
	_nodes.clear()


func _test_tokens() -> void:
	var seconds: Array[float] = []
	for duration: int in Motion.Duration.values():
		seconds.append(Motion.seconds(duration))
	_check.call("tokens: the five durations are 100, 150, 250, 400 and 600 ms", (
			seconds == EXPECTED_SECONDS
	), str(seconds))
	var gaps: Array[float] = []
	for step: int in Motion.Stagger.values():
		gaps.append(Motion.stagger_seconds(step))
	_check.call("tokens: the stagger gaps are rows 40, cards 60, feast 80, floors 30, wedges 20", (
			gaps == EXPECTED_STAGGER
	), str(gaps))
	var transitions: Array[Tween.TransitionType] = []
	var eases: Array[Tween.EaseType] = []
	for e: int in Motion.Ease.values():
		transitions.append(Motion.transition_of(e))
		eases.append(Motion.ease_type_of(e))
	_check.call("tokens: Enter cubic out, Exit quad in, Move sine in-out, Settle back out", (
			transitions == EXPECTED_TRANSITIONS and eases == EXPECTED_EASES
	), "%s %s" % [transitions, eases])
	_check.call("tokens: reduced motion is a 100 ms fade; a rise is 16, a move 24 at most", (
			Motion.seconds(Motion.REDUCED_DURATION) == 0.1
			and Motion.RISE_DISTANCE == 16.0
			and Motion.MAX_MOVE == 24.0
	))


# Each ease, put on a property tweener and on a method tweener, moves its value halfway through
# as Tween.interpolate_value does with the ease's transition and ease type.
func _test_eases_applied() -> void:
	var wrong: PackedStringArray = []
	for e: int in Motion.Ease.values():
		var node: Control = _add_control()
		var t: Tween = Motion.tween(node)
		Motion.apply_ease(t.tween_property(node, ^"position:x", 100.0, 1.0), e)
		t.custom_step(0.5)
		var expected: float = Tween.interpolate_value(
				0.0, 100.0, 0.5, 1.0, Motion.transition_of(e), Motion.ease_type_of(e)
		)
		if not is_equal_approx(node.position.x, expected):
			wrong.append("%s property %f, not %f" % [
				Motion.Ease.keys()[e], node.position.x, expected,
			])
		var reached: Array[float] = [0.0]
		var m: Tween = Motion.tween(node)
		var record: Callable = func(v: float) -> void: reached[0] = v
		Motion.apply_ease(m.tween_method(record, 0.0, 100.0, 1.0), e)
		m.custom_step(0.5)
		if not is_equal_approx(reached[0], expected):
			wrong.append("%s method %f" % [Motion.Ease.keys()[e], reached[0]])
		Motion.skip(m)
	_check.call("eases: each is applied to property and method tweeners as named", (
			wrong.is_empty()
	), ", ".join(wrong))


func _test_speed() -> void:
	var node: Control = _add_control()
	var normal: Tween = Motion.tween(node)
	normal.tween_property(node, ^"position:x", 100.0, 1.0)
	normal.custom_step(0.25)
	var at_one: float = node.position.x
	Motion.skip(normal)
	node.position.x = 0.0
	Motion.speed = 2.0
	var fast: Tween = Motion.tween(node)
	fast.tween_property(node, ^"position:x", 100.0, 1.0)
	fast.custom_step(0.25)
	var at_two: float = node.position.x
	Motion.speed = 0.0
	var kept: float = Motion.speed
	Motion.speed = 1.0
	_check.call("speed: 1 out of battle; at 2 a quarter second plays half of a 1 s tween", (
			is_equal_approx(at_one, 25.0) and is_equal_approx(at_two, 50.0)
	), "at 1: %f, at 2: %f" % [at_one, at_two])
	_check.call("speed: 0 is refused and the speed kept", kept == 2.0, str(kept))


func _test_skip() -> void:
	var node: Control = _add_control()
	var called: Array[bool] = [false]
	var t: Tween = Motion.tween(node)
	t.tween_property(node, ^"position:x", 100.0, Motion.seconds(Motion.Duration.SCREEN))
	t.tween_property(node, ^"modulate:a", 0.25, Motion.seconds(Motion.Duration.REVEAL))
	t.tween_callback(func() -> void: called[0] = true)
	t.custom_step(FRAME)
	Motion.skip(t)
	_check.call("skip: a tween ends at once at its final values, its callback called", (
			is_equal_approx(node.position.x, 100.0)
			and is_equal_approx(node.modulate.a, 0.25)
			and called[0]
			and not t.is_running()
	), "x %f, alpha %f, called %s" % [node.position.x, node.modulate.a, called[0]])
	Motion.skip(null)
	Motion.skip(t)
	var looping: Tween = Motion.tween(node).set_loops()
	looping.tween_property(node, ^"position:y", 10.0, 0.5)
	looping.custom_step(FRAME)
	Motion.skip(looping)
	var left_alone: bool = looping.is_running() and looping.get_loops_left() < 0
	looping.kill()
	_check.call("skip: null, finished and forever-looping tweens are left alone", left_alone)


func _test_instant() -> void:
	var node: Control = _add_control()
	var called: Array[bool] = [false]
	Motion.instant = true
	var t: Tween = Motion.tween(node)
	t.tween_property(node, ^"size:x", 300.0, Motion.seconds(Motion.Duration.REVEAL)).set_delay(0.2)
	t.tween_callback(func() -> void: called[0] = true)
	t.custom_step(FRAME)
	Motion.instant = false
	_check.call("instant: a 600 ms tween with a delay ends in its first frame", (
			is_equal_approx(node.size.x, 300.0) and called[0] and not t.is_running()
	), "width %f, called %s" % [node.size.x, called[0]])


# Without reduced motion: a fade runs its full duration; a rise starts 16 below, transparent, and
# ends in place, opaque, after a panel's 150 ms; a 40-unit rise starts 24 below; a count passes
# through the values between.
func _test_helpers_in_full() -> void:
	var item: Control = _add_control()
	var fade: Tween = Motion.fade(item, 0.0, Motion.Duration.STAGE, Motion.Ease.EXIT)
	fade.custom_step(0.1)
	var fading: bool = item.modulate.a > 0.0 and item.modulate.a < 1.0
	fade.custom_step(0.15 + FRAME)
	_check.call("helpers in full: a fade takes its duration (250 ms)", (
			fading and is_zero_approx(item.modulate.a)
	), "alpha %f" % [item.modulate.a])

	var row: Control = _add_control()
	var rise: Tween = Motion.rise(row)
	var started: bool = (
			row.offset_transform_enabled
			and row.offset_transform_position == Vector2(0.0, Motion.RISE_DISTANCE)
			and is_zero_approx(row.modulate.a)
	)
	rise.custom_step(0.1)
	var moving: bool = row.offset_transform_position.y > 0.0 and row.modulate.a < 1.0
	rise.custom_step(0.05 + FRAME)
	_check.call("helpers in full: a rise moves 16 and fades in over 150 ms, in place at the end", (
			started
			and moving
			and row.offset_transform_position == Vector2.ZERO
			and is_equal_approx(row.modulate.a, 1.0)
	), "offset %s, alpha %f" % [row.offset_transform_position, row.modulate.a])

	var far: Control = _add_control()
	var long_rise: Tween = Motion.rise(far, 40.0)
	var cut: bool = far.offset_transform_position == Vector2(0.0, Motion.MAX_MOVE)
	Motion.skip(long_rise)
	_check.call("helpers in full: a 40-unit rise is cut to 24", (
			cut
	), str(far.offset_transform_position))

	var counted: Array[float] = []
	var count: Tween = Motion.count(item, func(v: float) -> void: counted.append(v), 0.0, 30.0)
	count.custom_step(0.3)
	var midway: float = counted[counted.size() - 1] if not counted.is_empty() else 0.0
	count.custom_step(0.3 + FRAME)
	var last: float = counted[counted.size() - 1]
	_check.call("helpers in full: a count passes through the values between over 600 ms", (
			midway > 0.0 and midway < 30.0 and is_equal_approx(last, 30.0)
	), str(counted))


# Under reduced motion each helper is a 100 ms fade: half way at 50 ms, final at 100 ms, nothing
# ever offset; a count's setter has its final value before any frame.
func _test_helpers_reduced() -> void:
	Motion.reduced = true
	var item: Control = _add_control()
	var fade: Tween = Motion.fade(item, 0.0, Motion.Duration.SCREEN)
	fade.custom_step(0.05)
	var half: bool = item.modulate.a > 0.0 and item.modulate.a < 1.0
	fade.custom_step(0.05 + FRAME)
	_check.call("reduced: a 400 ms fade takes 100 ms", (
			half and is_zero_approx(item.modulate.a) and not fade.is_running()
	), "alpha %f" % [item.modulate.a])

	var row: Control = _add_control()
	var rise: Tween = Motion.rise(row, Motion.RISE_DISTANCE, Motion.Duration.REVEAL)
	var still: bool = row.offset_transform_position == Vector2.ZERO
	rise.custom_step(0.05)
	still = still and row.offset_transform_position == Vector2.ZERO and row.modulate.a < 1.0
	rise.custom_step(0.05 + FRAME)
	_check.call("reduced: a rise only fades in, over 100 ms, already in place", (
			still
			and row.offset_transform_position == Vector2.ZERO
			and is_equal_approx(row.modulate.a, 1.0)
			and not rise.is_running()
	), "offset %s, alpha %f" % [row.offset_transform_position, row.modulate.a])

	var rows: Array[Control] = _add_rows(3)
	var stagger: Tween = Motion.stagger(rows, Motion.Stagger.REWARD_CARDS)
	var unmoved: bool = true
	for control: Control in rows:
		unmoved = unmoved and control.offset_transform_position == Vector2.ZERO
	stagger.custom_step(0.1 + FRAME)
	var all_in: bool = true
	for control: Control in rows:
		all_in = all_in and is_equal_approx(control.modulate.a, 1.0)
	_check.call("reduced: a stagger fades every item in together over 100 ms, none moving", (
			unmoved and all_in and not stagger.is_running()
	))

	var counted: Array[float] = []
	var count: Tween = Motion.count(item, func(v: float) -> void: counted.append(v), 0.0, 30.0)
	var at_once: bool = counted == [30.0]
	count.custom_step(FRAME)
	_check.call("reduced: a count shows its final value at once and no value between", (
			at_once and not counted.has(0.0) and not count.is_running()
	), str(counted))
	Motion.reduced = false


# Rows 40 ms apart: at 30 ms only the first has begun; at 50 ms the second has and the third
# hasn't; by 80 + 150 ms all three are in place.
func _test_stagger_delays() -> void:
	var rows: Array[Control] = _add_rows(3)
	var t: Tween = Motion.stagger(rows, Motion.Stagger.ROWS)
	t.custom_step(0.03)
	var first_only: bool = (
			rows[0].modulate.a > 0.0 and is_zero_approx(rows[1].modulate.a)
			and rows[1].offset_transform_position.y == Motion.RISE_DISTANCE
	)
	t.custom_step(0.02)
	var second_begun: bool = rows[1].modulate.a > 0.0 and is_zero_approx(rows[2].modulate.a)
	t.custom_step(0.18 + FRAME)
	var all_in: bool = true
	for control: Control in rows:
		all_in = (
				all_in
				and is_equal_approx(control.modulate.a, 1.0)
				and control.offset_transform_position == Vector2.ZERO
		)
	_check.call("stagger: each row starts 40 ms after the one before, all in place at the end", (
			first_only and second_begun and all_in and not t.is_running()
	), "first only %s, second begun %s, all in %s" % [first_only, second_begun, all_in])
	var none: Array[Control] = []
	_check.call("stagger: an empty list gives no tween", (
			Motion.stagger(none, Motion.Stagger.ROWS) == null
	))


func _add_control() -> Control:
	var control: Control = Control.new()
	_root.add_child(control)
	_nodes.append(control)
	return control


# count controls in one VBoxContainer, so the rises run inside a Container.
func _add_rows(count: int) -> Array[Control]:
	var box: VBoxContainer = VBoxContainer.new()
	_root.add_child(box)
	_nodes.append(box)
	var rows: Array[Control] = []
	for _index: int in count:
		var row: Control = Control.new()
		row.custom_minimum_size = Vector2(100.0, 20.0)
		box.add_child(row)
		rows.append(row)
	return rows


func _reset() -> void:
	Motion.speed = 1.0
	Motion.reduced = false
	Motion.instant = false
