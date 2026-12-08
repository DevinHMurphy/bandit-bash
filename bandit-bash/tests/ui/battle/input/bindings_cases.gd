# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     bindings_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The battle's P24 bindings (UR4), for the ui/input suite, on hint_bar_cases.gd's M1 rig: the
## [InputMap] as the Bindings table has it (ui_cancel without Start, Menu alone on open_menu, T
## alone on end_turn); a Menu tap opening and closing the pause menu, B still pausing; Menu and T
## held for Motion's Reveal length, an early release cancelling (a tap: the pause menu, End Turn's
## question), the hold acting once, its hint filling; Menu held in the swap window starting the
## battle; X opening the runes in IDLE and MOVE, LT skipping only during playback and doing nothing
## in a solo IDLE, Y (Find, and the forecast's Details by stage) inert in every stage of M1 it
## reaches, a Rout map; R3 the danger
## zone, View the log, RS ← the heirloom bar and RS → nothing; the rows and labels per stage;
## Motion.speed following the fast-forward during playback only. X as the next weapon in the
## forecast is the hint walk's (hint_bar_cases.gd); the co-op ally maps on LT are
## coop_screen_cases.gd's.[br]
## Holds are stepped by [method BattleController.advance_hold] and Motion.speed read after a
## process notification, standing for frames: the cases run inside one.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"

const HintBarCases = preload("res://tests/ui/battle/hud/hint_bar_cases.gd")
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const TurnInputCases = preload("res://tests/ui/battle/input/turn_input_cases.gd")
const CombatWorld = preload("res://tests/combat/combat_world.gd")
const MotionScript = preload("res://scripts/autoload/motion.gd")

const HINT_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/control_hint_bar.tscn")

const MOTION_PATH: NodePath = ^"/root/Motion"

# Each battle action's bindings by the Bindings table: its keys by name, its pad inputs by
# ControlGlyphTable id.
const BINDINGS: Dictionary[StringName, Array] = {
	&"ui_cancel": [["Escape"], ["button:1"]],
	&"open_menu": [[], ["button:6"]],
	&"end_turn": [["T"], []],
	&"open_runes": [["V"], ["button:2"]],
	&"cycle_weapon": [["C"], ["button:2"]],
	&"toggle_danger_zone": [["R"], ["button:8"]],
	&"event_log_focus": [["L"], ["button:4"]],
	&"heirloom_bar_focus": [["H"], ["axis:2-"]],
	&"skip_playback": [["X"], ["axis:4+"]],
	&"ally_maps": [["M"], ["axis:4+"]],
	&"fast_forward": [["F"], ["axis:5+"]],
	&"find_objective": [["G"], ["button:3"]],
	&"intent_info": [["I"], ["axis:5+"]],
	&"forecast_details": [["Tab"], ["button:3"]],
}

# The battle actions on Y, shared by stage: Find in IDLE and MOVE, the forecast's details on it.
const ON_Y: Array[StringName] = [&"find_objective", &"forecast_details"]

# The hint contexts of the forecast panel, the only ones where X is cycle_weapon and Y is
# forecast_details.
const FORECAST_CONTEXTS: Array[StringName] = [&"FORECAST", &"FORECAST_DETAILS"]

var _check: Callable
var _root: Window = null
var _walk: HintBarCases = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the rig is added and input is pushed.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root as Window
	_walk = HintBarCases.new(check, root)


## Runs every case.
func run() -> void:
	_test_input_map()
	_test_rows()
	_test_menu_tap()
	_test_menu_hold()
	_test_end_turn_key()
	_test_swap_hold()
	_test_shared_buttons()
	_test_stick_and_view()
	_test_motion_speed()


# The InputMap as the Bindings table has it, and no battle action on Y.
func _test_input_map() -> void:
	var wrong: PackedStringArray = []
	for action: StringName in BINDINGS:
		var keys: Array[String] = []
		var pads: Array[String] = []
		for event: InputEvent in InputMap.action_get_events(action):
			var key: InputEventKey = event as InputEventKey
			if key != null:
				var code: Key = key.keycode
				if key.physical_keycode != KEY_NONE:
					code = key.physical_keycode
				keys.append(OS.get_keycode_string(code))
			elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
				pads.append(ControlGlyphTable.input_id(event))
		var want: Array = BINDINGS[action]
		if str(keys) != str(want[0]) or str(pads) != str(want[1]):
			wrong.append("%s: keys %s, pads %s" % [action, keys, pads])
	var on_y: PackedStringArray = []
	var actions: Dictionary[StringName, bool] = {&"ally_maps": true}
	for context: StringName in BattleController.LIVE_ACTIONS:
		for action: StringName in BattleController.LIVE_ACTIONS[context]:
			actions[action] = true
	for action: StringName in actions:
		for event: InputEvent in InputMap.action_get_events(action):
			var button: InputEventJoypadButton = event as InputEventJoypadButton
			if (
					button != null and button.button_index == JOY_BUTTON_Y
					and not ON_Y.has(action)
			):
				on_y.append(action)
	_check.call("bindings: ui_cancel is Esc and B, Menu is open_menu's alone, Y is Find's and Details'", (
			wrong.is_empty() and on_y.is_empty()
	), "; ".join(wrong) + (" | on Y %s" % [on_y] if not on_y.is_empty() else ""))


# Each stage reads only its own action of a shared button, and Menu is live in every row.
func _test_rows() -> void:
	var rows: Dictionary[StringName, Array] = BattleController.LIVE_ACTIONS
	var wrong: PackedStringArray = []
	for context: StringName in rows:
		var row: Array = rows[context]
		if not row.has(&"open_menu"):
			wrong.append("%s lacks open_menu" % [context])
		if row.has(&"cycle_weapon") != FORECAST_CONTEXTS.has(context):
			wrong.append("%s cycle_weapon %s" % [context, row.has(&"cycle_weapon")])
		if row.has(&"forecast_details") != FORECAST_CONTEXTS.has(context):
			wrong.append("%s forecast_details %s" % [context, row.has(&"forecast_details")])
		if row.has(&"forecast_details") and row.has(&"find_objective"):
			wrong.append("%s has both of Y's actions" % [context])
		if row.has(&"open_runes") and row.has(&"cycle_weapon"):
			wrong.append("%s has both of X's actions" % [context])
		if row.has(&"skip_playback") != (context == &"PLAYBACK"):
			wrong.append("%s skip_playback %s" % [context, row.has(&"skip_playback")])
		if row.has(&"find_objective") != (context in [&"IDLE", &"MOVE", &"MOVE_AFTER"]):
			wrong.append("%s find_objective %s" % [context, row.has(&"find_objective")])
		if row.has(&"intent_info") != (context in [&"IDLE", &"MOVE", &"MOVE_AFTER"]):
			wrong.append("%s intent_info %s" % [context, row.has(&"intent_info")])
		if row.has(&"intent_info") and row.has(&"fast_forward"):
			wrong.append("%s has both of RT's actions" % [context])
		var ends: bool = context in [&"SWAP", &"SWAP_PICKED", &"IDLE", &"MOVE", &"MOVE_AFTER"]
		if row.has(&"end_turn") != ends:
			wrong.append("%s end_turn %s" % [context, row.has(&"end_turn")])
		if row.has(&"ally_maps"):
			wrong.append("%s lists ally_maps, which only a co-op battle adds" % [context])
	for context: StringName in [&"IDLE", &"MOVE", &"RUNE_SLOTS"]:
		if not (rows[context] as Array).has(&"open_runes"):
			wrong.append("%s lacks open_runes" % [context])
	var bar: ControlHintBar = HINT_BAR_SCENE.instantiate()
	var labels: PackedStringArray = [
		bar.label_for(&"IDLE", &"open_menu"), bar.label_for(&"MOVE", &"open_menu"),
		bar.label_for(&"SWAP", &"open_menu"), bar.label_for(&"PLAYBACK", &"open_menu"),
		bar.label_for(&"PAUSED", &"open_menu"), bar.label_for(&"IDLE", &"ally_maps"),
	]
	# The detail stage's labels are the HudHints board's; the forecast's Details and its way back.
	var stage_labels: PackedStringArray = [
		bar.label_for(&"DETAIL", &"ui_up"), bar.label_for(&"DETAIL", &"ui_down"),
		bar.label_for(&"DETAIL", &"ui_accept"), bar.label_for(&"DETAIL", &"target_prev"),
		bar.label_for(&"DETAIL", &"target_next"), bar.label_for(&"FORECAST", &"forecast_details"),
		bar.label_for(&"FORECAST_DETAILS", &"forecast_details"),
		bar.label_for(&"FORECAST_DETAILS", &"ui_cancel"),
	]
	bar.free()
	_check.call("bindings: the detail stage reads Move · Explain · Prev / next unit; Details", (
			stage_labels == PackedStringArray([
				"Move", "Move", "Explain", "Prev / next unit", "Prev / next unit", "Details",
				"Forecast", "Forecast",
			])
	), " | ".join(stage_labels))
	_check.call("bindings: each stage lists only its own action of X, LT, RT and Menu's hold", (
			wrong.is_empty()
			and str(CoopBattle.MAPS_CONTEXTS) == str([&"SWAP", &"IDLE", &"INACTIVE"])
	), "; ".join(wrong))
	var expected_labels: PackedStringArray = PackedStringArray([
		"Hold: End turn", "Hold: End turn", "Hold: Start", "Pause", "Resume", "Maps",
	])
	_check.call("bindings: Menu's hint reads its hold where it has one", (
			labels == expected_labels
	), " | ".join(labels))


# In IDLE a Menu tap opens the pause menu and another closes it; B still opens and closes it.
func _test_menu_tap() -> void:
	var rig: HintBarCases.Rig = _started_rig()
	if rig == null:
		return
	var menu: PauseMenu = rig.pause as PauseMenu
	_tap(JOY_BUTTON_START)
	var opened: bool = menu.is_open() and _paused()
	_tap(JOY_BUTTON_START)
	var closed: bool = not menu.is_open() and not _paused()
	_tap(JOY_BUTTON_B)
	var by_b: bool = menu.is_open() and _paused()
	_tap(JOY_BUTTON_B)
	_check.call("bindings: a Menu tap opens the pause menu and closes it; B still does both", (
			opened and closed and by_b and not menu.is_open() and not _paused()
	), "opened %s, closed %s, by B %s" % [opened, closed, by_b])
	rig.close()


# Menu held in IDLE: an early release is a tap (the pause menu, no turn ended); held to Motion's
# Reveal length it ends the turn with no question, once, and its release opens nothing.
func _test_menu_hold() -> void:
	var rig: HintBarCases.Rig = _started_rig()
	if rig == null:
		return
	var h: TurnInputCases.Harness = rig.h
	var c: BattleController = h.controller
	var length: float = _hold_length()
	var sent: int = h.batches.size()
	_button(JOY_BUTTON_START, true)
	var is_held: bool = c.get_hold_action() == &"open_menu"
	var early: bool = c.advance_hold(length * 0.5)
	var half: float = c.get_hold_progress()
	_button(JOY_BUTTON_START, false)
	var as_tap: bool = (rig.pause as PauseMenu).is_open() and h.batches.size() == sent
	_tap(JOY_BUTTON_START)
	_check.call("bindings: Menu let go early is a tap: the pause menu, no turn ended", (
			length > 0.0 and is_held and not early and is_equal_approx(half, 0.5) and as_tap
			and not _paused()
	), "length %s, held %s, early %s, progress %s, tap %s" % [length, is_held, early, half, as_tap])

	_button(JOY_BUTTON_START, true)
	var short: bool = c.advance_hold(length - 0.01)
	var acted: bool = c.advance_hold(0.02)
	var after_act: int = h.batches.size()
	var again: bool = c.advance_hold(length)
	_button(JOY_BUTTON_START, false)
	_check.call("bindings: Menu held its length ends the turn with no question, once", (
			not short and acted and not again
			and after_act == sent + 1
			and h.batches.size() == after_act
			and c.get_hint_context() != &"END_CONFIRM"
			and not (rig.pause as PauseMenu).is_open()
			and c.get_hold_action().is_empty()
	), "short %s, acted %s, again %s, sent %d -> %d, context %s" % [
		short, acted, again, sent, h.batches.size(), c.get_hint_context(),
	])
	rig.close()


# T: a tap asks while units can act; let go early it asks too; held its length it ends the turn
# with no question; while held its hint fills from the left.
func _test_end_turn_key() -> void:
	var rig: HintBarCases.Rig = _started_rig()
	if rig == null:
		return
	var h: TurnInputCases.Harness = rig.h
	var c: BattleController = h.controller
	var length: float = _hold_length()
	var sent: int = h.batches.size()
	_action(&"end_turn", true)
	_action(&"end_turn", false)
	var tap_asks: bool = c.get_hint_context() == &"END_CONFIRM"
	c.step_back()
	_action(&"end_turn", true)
	c.advance_hold(length * 0.5)
	rig.bar.refresh()
	var filled: String = rig.bar.get_markup()
	_action(&"end_turn", false)
	var early_asks: bool = c.get_hint_context() == &"END_CONFIRM"
	c.step_back()
	rig.bar.refresh()
	var unfilled: String = rig.bar.get_markup()
	_check.call("bindings: a T tap asks while units can act, as does T let go early", (
			tap_asks and early_asks and h.batches.size() == sent
	), "tap %s, early %s" % [tap_asks, early_asks])
	_check.call("bindings: T's hint fills while held, and empties once let go", (
			filled.contains("End [/color]turn") and not unfilled.contains("End [/color]turn")
	), "held '%s', let go '%s'" % [filled, unfilled])
	_action(&"end_turn", true)
	var acted: bool = c.advance_hold(length)
	_action(&"end_turn", false)
	_check.call("bindings: T held its length ends the turn with no question", (
			acted and h.batches.size() == sent + 1 and c.get_hint_context() != &"END_CONFIRM"
	), "acted %s, sent %d, context %s" % [acted, h.batches.size() - sent, c.get_hint_context()])
	rig.close()


# In the swap window Menu held its length starts the battle, and its release opens nothing.
func _test_swap_hold() -> void:
	var rig: HintBarCases.Rig = _walk.rig()
	if rig == null:
		return
	var c: BattleController = rig.h.controller
	var context: StringName = c.get_hint_context()
	_button(JOY_BUTTON_START, true)
	var acted: bool = c.advance_hold(_hold_length())
	_button(JOY_BUTTON_START, false)
	var paused: bool = _paused()
	BattleViewCases.settle(rig.h.view)
	_check.call("bindings: Menu held in the swap window starts the battle", (
			context == &"SWAP" and acted and not paused and c.get_hint_context() == &"IDLE"
	), "from %s, acted %s, paused %s, now %s" % [context, acted, paused, c.get_hint_context()])
	rig.close()


# Y does nothing in any stage reached; X opens the runes in IDLE and MOVE; LT skips playback and
# does nothing in a solo IDLE.
func _test_shared_buttons() -> void:
	var rig: HintBarCases.Rig = _walk.rig()
	if rig == null:
		return
	var h: TurnInputCases.Harness = rig.h
	var c: BattleController = h.controller
	CombatWorld.give_rune(h.session.engine, 0, h.session.ids.next_rune_id("Aegis"), "aegis")
	var inert: PackedStringArray = []
	_expect_inert(rig, JOY_BUTTON_Y, inert)
	c.request_start()
	BattleViewCases.settle(h.view)
	_expect_inert(rig, JOY_BUTTON_Y, inert)
	_expect_trigger_inert(rig, inert)
	_tap(JOY_BUTTON_X)
	var idle_runes: bool = c.get_hint_context() == &"RUNE_SLOTS"
	_tap(JOY_BUTTON_X)
	var unit_id: String = TurnInputModel.acting_units(h.session, 0)[0]
	c.confirm_tile(h.session.state.tile_of(unit_id))
	var in_move: bool = c.get_hint_context() == &"MOVE"
	_expect_inert(rig, JOY_BUTTON_Y, inert)
	_tap(JOY_BUTTON_X)
	var move_runes: bool = c.get_hint_context() == &"RUNE_SLOTS"
	c.step_back()
	c.step_back()
	_send_end_turn(h)
	var playing: bool = c.get_hint_context() == &"PLAYBACK"
	_expect_inert(rig, JOY_BUTTON_Y, inert)
	_trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	var skipped: bool = h.view.is_skipping()
	_trigger(JOY_AXIS_TRIGGER_LEFT, 0.0)
	BattleViewCases.settle(h.view)
	_check.call((
			"bindings: Y does nothing in SWAP, IDLE, MOVE and PLAYBACK; LT nothing in a solo IDLE"
	), inert.is_empty(), " | ".join(inert))
	_check.call("bindings: X opens the runes in IDLE and MOVE; LT skips during playback", (
			idle_runes and in_move and move_runes and playing and skipped
	), "idle %s, move %s %s, playing %s, skipped %s" % [
		idle_runes, in_move, move_runes, playing, skipped,
	])
	rig.close()


# R3 shows and hides the danger zone; View focuses the log and closes it; RS ← focuses the
# heirloom bar and closes it; RS → does nothing.
func _test_stick_and_view() -> void:
	var rig: HintBarCases.Rig = _started_rig()
	if rig == null:
		return
	var c: BattleController = rig.h.controller
	var danger: bool = c.is_danger_zone_shown()
	_tap(JOY_BUTTON_RIGHT_STICK)
	var toggled: bool = c.is_danger_zone_shown() != danger
	_tap(JOY_BUTTON_RIGHT_STICK)
	var back: bool = c.is_danger_zone_shown() == danger
	_tap(JOY_BUTTON_BACK)
	var log_in: bool = c.get_hint_context() == &"EVENT_LOG"
	_tap(JOY_BUTTON_BACK)
	var log_out: bool = c.get_hint_context() == &"IDLE"
	_trigger(JOY_AXIS_RIGHT_X, -1.0)
	_trigger(JOY_AXIS_RIGHT_X, 0.0)
	var bar_in: bool = c.get_hint_context() == &"HEIRLOOM_BAR"
	_trigger(JOY_AXIS_RIGHT_X, -1.0)
	_trigger(JOY_AXIS_RIGHT_X, 0.0)
	var bar_out: bool = c.get_hint_context() == &"IDLE"
	var before: String = _snapshot(rig)
	_trigger(JOY_AXIS_RIGHT_X, 1.0)
	_trigger(JOY_AXIS_RIGHT_X, 0.0)
	var right_inert: bool = _snapshot(rig) == before
	_check.call("bindings: R3 danger zone, View the log, RS ← the heirloom bar, RS → nothing", (
			toggled and back and log_in and log_out and bar_in and bar_out and right_inert
	), "R3 %s %s, View %s %s, RS ← %s %s, RS → inert %s" % [
		toggled, back, log_in, log_out, bar_in, bar_out, right_inert,
	])
	rig.close()


# Motion.speed is the board's fast multiplier while fast forward is held during playback, and 1.0
# when it is let go, outside playback, and once playback ends.
func _test_motion_speed() -> void:
	var rig: HintBarCases.Rig = _started_rig()
	if rig == null:
		return
	var motion: Node = _root.get_node_or_null(MOTION_PATH)
	if motion == null:
		_check.call("bindings: the Motion autoload is loaded", false)
		rig.close()
		return
	var h: TurnInputCases.Harness = rig.h
	var speeds: Array[float] = []
	_action(&"fast_forward", true)
	speeds.append(_speed_now(rig, motion))
	_action(&"fast_forward", false)
	_send_end_turn(h)
	var playing: bool = not h.view.is_settled()
	_action(&"fast_forward", true)
	speeds.append(_speed_now(rig, motion))
	_action(&"fast_forward", false)
	speeds.append(_speed_now(rig, motion))
	_action(&"fast_forward", true)
	BattleViewCases.settle(h.view)
	speeds.append(_speed_now(rig, motion))
	_action(&"fast_forward", false)
	var fast: float = h.view.fast_forward_speed
	var expected: Array[float] = [1.0, fast, 1.0, 1.0]
	_check.call("bindings: Motion.speed follows fast forward, during playback only", (
			playing and speeds == expected
	), "playing %s, speeds %s (fast %s)" % [playing, speeds, fast])
	rig.close()
	motion.set(&"speed", 1.0)


# The rig with its battle started and settled in IDLE; null (reported) when it didn't begin.
func _started_rig() -> HintBarCases.Rig:
	var rig: HintBarCases.Rig = _walk.rig()
	if rig == null:
		return null
	rig.h.controller.request_start()
	BattleViewCases.settle(rig.h.view)
	if rig.h.controller.get_hint_context() != &"IDLE":
		_check.call("bindings: the battle starts in IDLE", false, (
				str(rig.h.controller.get_hint_context())
		))
		rig.close()
		return null
	return rig


# Adds why button changed something in the rig's stage to problems.
func _expect_inert(rig: HintBarCases.Rig, button: JoyButton, problems: PackedStringArray) -> void:
	var before: String = _snapshot(rig)
	_tap(button)
	var after: String = _snapshot(rig)
	if after != before:
		problems.append("button %d: %s -> %s" % [button, before, after])


# Adds why LT changed something to problems: in a solo battle outside playback it does nothing.
func _expect_trigger_inert(rig: HintBarCases.Rig, problems: PackedStringArray) -> void:
	var before: String = _snapshot(rig)
	_trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_trigger(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var after: String = _snapshot(rig)
	if after != before:
		problems.append("LT: %s -> %s" % [before, after])


# What a press can change here, as one line.
func _snapshot(rig: HintBarCases.Rig) -> String:
	var c: BattleController = rig.h.controller
	var parts: PackedStringArray = [
		"context %s" % [c.get_hint_context()],
		"stage %d" % [c.get_stage()],
		"unit %s" % [c.get_selected_unit()],
		"cursor %s" % [c.get_cursor_tile()],
		"danger %s" % [c.is_danger_zone_shown()],
		"panels %d" % [rig.h.host.depth()],
		"sent %d" % [rig.h.batches.size()],
		"paused %s" % [_paused()],
		"skip %s" % [rig.h.view.is_skipping()],
		"fast %s" % [rig.h.view.is_fast_forward()],
	]
	return ", ".join(parts)


# The seat's End Turn sent straight to the encounter, its playback left running.
func _send_end_turn(h: TurnInputCases.Harness) -> void:
	h.battle.submit(EndTurnCommand.new(0), h.session.session_id)
	h.battle.resolve_queued()


# Motion.speed after one process notification of the controller, as a frame would leave it.
func _speed_now(rig: HintBarCases.Rig, motion: Node) -> float:
	rig.h.controller.notification(Node.NOTIFICATION_PROCESS)
	var speed: float = motion.get(&"speed")
	return speed


# Motion's Reveal length, the hold's; 0.0 with no Motion.
func _hold_length() -> float:
	var motion: Node = _root.get_node_or_null(MOTION_PATH)
	if motion == null:
		return 0.0
	var length: float = motion.call(&"seconds", MotionScript.Duration.REVEAL)
	return length


func _paused() -> bool:
	return _root.get_tree().paused


func _tap(button: JoyButton) -> void:
	_button(button, true)
	_button(button, false)


func _button(button: JoyButton, is_down: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = is_down
	_root.push_input(event, true)


func _trigger(axis: JoyAxis, value: float) -> void:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	_root.push_input(event, true)


func _action(action: StringName, is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = is_down
	_root.push_input(event, true)
