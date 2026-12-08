# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     sequence_parts_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The out-of-battle sequences' parts (motion.md, Screen by screen) for tests/motion/run_all.gd:
## a press is a key, pad or mouse button going down, never an echo, a release or a stick; pulse,
## shake, pop and unfurl play in full and end in place, become fades under reduced motion and end
## in one frame under instant; a tracked sequence ends at once, the tweens its callbacks start
## included; the map stop's press, the vote pip's drop, the route dash, the route draw's steps (the
## same for the same draw, ending on the drawn stop), the swap offer (never taking focus), a Camp
## card's fill, the reward cards' deal and lift, and the event pick (its focus as without motion;
## under instant a tracked sequence ends as it starts).
## Every tween is stepped by hand.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "motion"

const ScreenFixture = preload("res://tests/ui/events/event_screen_fixture.gd")

const NODE_SCENE: String = "res://ui/campaign/map_node_button.tscn"
const BADGE_SCENE: String = "res://ui/campaign/map_vote_badge.tscn"
const DASH_SCENE: String = "res://ui/campaign/route_dash.tscn"
const SWAP_SCENE: String = "res://ui/campaign/swap_status.tscn"
const CARD_SCENE: String = "res://ui/campaign/camp_unit_card.tscn"

# One frame at 60 fps. Units: seconds.
const FRAME: float = 1.0 / 60.0

# Long enough to end any sequence here. Units: seconds.
const LONG: float = 5.0

# A unit type the sprite table holds, for the Camp card.
const UNIT_TYPE: String = "archer"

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
	var was_reduced: bool = Motion.reduced
	var was_instant: bool = Motion.instant
	_set_mode(false, false)
	_test_is_press()
	_test_helpers()
	_test_sequences()
	_test_stop_press()
	_test_vote_pip()
	_test_route_dash()
	_test_draw_steps()
	_test_swap_offer()
	_test_camp_fill()
	_test_reward_cards()
	_test_event_pick()
	_set_mode(was_reduced, was_instant)
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


func _test_is_press() -> void:
	var down: InputEventKey = InputEventKey.new()
	down.keycode = KEY_ENTER
	down.pressed = true
	var echo: InputEventKey = down.duplicate()
	echo.echo = true
	var up: InputEventKey = InputEventKey.new()
	up.keycode = KEY_ENTER
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 1.0
	var mouse_move: InputEventMouseMotion = InputEventMouseMotion.new()
	_check.call("press: a key, pad button or click going down; no echo, release or motion", (
			Motion.is_press(down) and Motion.is_press(pad) and Motion.is_press(click)
			and not Motion.is_press(echo) and not Motion.is_press(up)
			and not Motion.is_press(stick) and not Motion.is_press(mouse_move)
	))


# Pulse swells and comes back; shake reaches its distance and ends in place; pop and unfurl grow
# to their size. Under reduced motion none of them moves or scales: each fades in. Under instant
# one frame ends each.
func _test_helpers() -> void:
	var item: Control = _add_control()
	var t: Tween = Motion.pulse(item, 1.08)
	t.custom_step(Motion.seconds(Motion.Duration.STAGE) * 0.5)
	var peak: float = item.offset_transform_scale.x
	t.custom_step(LONG)
	var pulsed: bool = is_equal_approx(peak, 1.08) and item.offset_transform_scale == Vector2.ONE
	t = Motion.shake(item)
	var reach: float = 0.0
	for _step: int in 8:
		t.custom_step(0.02)
		reach = maxf(reach, absf(item.offset_transform_position.x))
	t.custom_step(LONG)
	var shook: bool = (
			is_equal_approx(reach, Motion.SHAKE_DISTANCE)
			and item.offset_transform_position == Vector2.ZERO
	)
	t = Motion.pop(item)
	var popped_from: float = item.offset_transform_scale.x
	t.custom_step(LONG)
	var popped: bool = is_zero_approx(popped_from) and item.offset_transform_scale == Vector2.ONE
	t = Motion.unfurl(item)
	var unfurled_from: Vector2 = item.offset_transform_scale
	t.custom_step(LONG)
	_check.call("helpers: pulse swells and settles; shake reaches 4 and ends in place; pop and "
			+ "unfurl grow to size", (
			pulsed and shook and popped and unfurled_from == Vector2(0.0, 1.0)
			and item.offset_transform_scale == Vector2.ONE
	), "peak %f, reach %f, unfurl from %s" % [peak, reach, unfurled_from])
	_set_mode(true, false)
	var still: bool = true
	var faded: bool = true
	for made: Callable in [
		func() -> Tween: return Motion.pulse(item, 1.08),
		func() -> Tween: return Motion.shake(item),
		func() -> Tween: return Motion.pop(item),
		func() -> Tween: return Motion.unfurl(item),
	]:
		item.modulate.a = 1.0
		var r: Tween = made.call()
		var started: float = item.modulate.a
		r.custom_step(Motion.seconds(Motion.REDUCED_DURATION) * 0.5)
		still = still and item.offset_transform_scale == Vector2.ONE
		still = still and item.offset_transform_position == Vector2.ZERO
		r.custom_step(LONG)
		faded = faded and started < 1.0 and is_equal_approx(item.modulate.a, 1.0)
	_check.call("helpers, reduced: pulse, shake, pop and unfurl only fade in", still and faded)
	_set_mode(false, true)
	var ended: bool = true
	for made: Callable in [
		func() -> Tween: return Motion.pulse(item, 1.08),
		func() -> Tween: return Motion.shake(item),
		func() -> Tween: return Motion.pop(item),
		func() -> Tween: return Motion.unfurl(item),
	]:
		var i: Tween = made.call()
		i.custom_step(FRAME)
		ended = ended and not i.is_running()
		ended = ended and item.offset_transform_scale == Vector2.ONE
	_set_mode(false, false)
	_check.call("helpers, instant: each ends in its first frame, in place", ended)


# A tracked tween whose callback starts another tracked tween: one skip ends both, each at its end.
func _test_sequences() -> void:
	var owner_node: Control = _add_control()
	var item: Control = _add_control()
	var first: Tween = Motion.tween(owner_node)
	first.tween_property(owner_node, ^"size:x", 200.0, 1.0)
	first.tween_callback(func() -> void:
		var second: Tween = Motion.tween(item)
		second.tween_property(item, ^"size:x", 300.0, 1.0)
		Motion.track(owner_node, second)
	)
	Motion.track(owner_node, first)
	var was_playing: bool = Motion.is_playing(owner_node)
	var skipped: bool = Motion.skip_sequence(owner_node)
	_check.call("sequence: one skip ends it, and the tweens its callbacks start, at their ends", (
			was_playing and skipped and not Motion.is_playing(owner_node)
			and is_equal_approx(owner_node.size.x, 200.0) and is_equal_approx(item.size.x, 300.0)
	), "%f, %f" % [owner_node.size.x, item.size.x])
	_check.call("sequence: nothing to skip once it ended", not Motion.skip_sequence(owner_node))
	_set_mode(false, true)
	var at_once: Tween = Motion.tween(owner_node)
	at_once.tween_property(owner_node, ^"size:x", 100.0, 1.0)
	Motion.track(owner_node, at_once)
	_set_mode(false, false)
	_check.call("sequence, instant: a tracked tween ends as it is tracked, in the same frame", (
			not Motion.is_playing(owner_node) and is_equal_approx(owner_node.size.x, 100.0)
	), "%f" % [owner_node.size.x])


# The stop presses down to 0.95, up to 1.08 and back to its size; reduced, it flashes in place.
func _test_stop_press() -> void:
	var button: MapNodeButton = _add_scene(NODE_SCENE) as MapNodeButton
	var t: Tween = button.play_press()
	var low: float = 1.0
	var high: float = 1.0
	for _step: int in 30:
		t.custom_step(0.005)
		low = minf(low, button.offset_transform_scale.x)
		high = maxf(high, button.offset_transform_scale.x)
	t.custom_step(LONG)
	# The swell settles (Settle overshoots a little) and holds at 1.08 for the push in.
	_check.call("choose a stop: it presses 0.95, then swells and holds at 1.08", (
			is_equal_approx(low, MapNodeButton.PRESS_LOW)
			and high >= MapNodeButton.PRESS_HIGH
			and button.offset_transform_scale.is_equal_approx(
				Vector2(MapNodeButton.PRESS_HIGH, MapNodeButton.PRESS_HIGH)
			)
	), "%f .. %f" % [low, high])
	_set_mode(true, false)
	button.offset_transform_scale = Vector2.ONE
	t = button.play_press()
	var flash: float = button.modulate.a
	t.custom_step(FRAME)
	var reduced_still: bool = button.offset_transform_scale == Vector2.ONE
	t.custom_step(LONG)
	_set_mode(false, false)
	_check.call("choose a stop, reduced: it flashes where it is", (
			flash < 1.0 and reduced_still and is_equal_approx(button.modulate.a, 1.0)
	), "from %f" % [flash])


# A teammate's pip drops in from above and lands; reduced, it only fades; a seat not shown has
# none to drop.
func _test_vote_pip() -> void:
	var badge: MapVoteBadge = _add_scene(BADGE_SCENE) as MapVoteBadge
	badge.show_seats(PackedInt32Array([0, 1]), 0)
	var t: Tween = badge.drop_in(1)
	var start: float = badge.get_drop(1)
	t.custom_step(Motion.seconds(Motion.Duration.PANEL) * 0.5)
	var mid: float = badge.get_drop(1)
	t.custom_step(LONG)
	_check.call("teammate votes: their pip drops in and lands; the others stay at rest", (
			is_zero_approx(start) and mid > 0.0 and is_equal_approx(badge.get_drop(1), 1.0)
			and is_equal_approx(badge.get_drop(0), 1.0) and badge.drop_in(3) == null
			and badge.focus_mode == Control.FOCUS_NONE
	), "%f, %f" % [start, mid])
	_set_mode(false, true)
	t = badge.drop_in(1)
	t.custom_step(FRAME)
	_set_mode(false, false)
	_check.call("teammate votes, instant: the pip lands in its first frame", (
			not t.is_running() and is_equal_approx(badge.get_drop(1), 1.0)
	))


# The dash draws from one stop to the next over Stage; reduced, it is all there and fades in.
func _test_route_dash() -> void:
	var dash: RouteDash = _add_scene(DASH_SCENE) as RouteDash
	var t: Tween = dash.draw_to(Vector2(0.0, 100.0), Vector2(50.0, 0.0))
	t.custom_step(Motion.seconds(Motion.Duration.STAGE) * 0.5)
	var mid: float = dash.progress
	t.custom_step(LONG)
	var drawn: bool = mid > 0.0 and mid < 1.0 and is_equal_approx(dash.progress, 1.0)
	_set_mode(true, false)
	t = dash.draw_to(Vector2(0.0, 100.0), Vector2(50.0, 0.0))
	var reduced_whole: bool = is_equal_approx(dash.progress, 1.0) and dash.modulate.a < 1.0
	t.custom_step(LONG)
	_set_mode(false, false)
	_check.call("choose a stop: the route dash draws over Stage; reduced, it fades in whole", (
			drawn and reduced_whole and is_equal_approx(dash.modulate.a, 1.0)
	), "mid %f" % [mid])


# The draw's steps depend only on what every seat holds: the same draw gives the same steps, which
# start on the first voted stop, stay on voted stops and end on the drawn one.
func _test_draw_steps() -> void:
	var voted: PackedInt32Array = PackedInt32Array([4, 7, 9])
	var problems: PackedStringArray = []
	for draw_seed: int in [0, 1, 12345, -987654321]:
		var a: PackedInt32Array = CampaignMapView.draw_steps(voted, 7, draw_seed)
		var b: PackedInt32Array = CampaignMapView.draw_steps(voted.duplicate(), 7, draw_seed)
		if a != b or a.is_empty() or a[0] != 4 or a[a.size() - 1] != 7:
			problems.append("%d: %s / %s" % [draw_seed, a, b])
		for stop: int in a:
			if not voted.has(stop):
				problems.append("%d steps on %d" % [draw_seed, stop])
		if a.size() < voted.size() + 2:
			problems.append("%d: under a lap, %s" % [draw_seed, a])
	var alone: PackedInt32Array = CampaignMapView.draw_steps(PackedInt32Array([7]), 7, 3)
	var unvoted: PackedInt32Array = CampaignMapView.draw_steps(voted, 5, 3)
	_check.call("route draw: the same draw steps the same on every seat and ends on the winner", (
			problems.is_empty() and alone == PackedInt32Array([7])
			and unvoted == PackedInt32Array([5])
	), "; ".join(problems))


# The offer slides in from 24 to the right with one border pulse, never taking focus; reduced, it
# fades in where it sits.
func _test_swap_offer() -> void:
	var holder: Button = Button.new()
	_root.add_child(holder)
	_nodes.append(holder)
	holder.grab_focus()
	var status: SwapStatus = _add_scene(SWAP_SCENE) as SwapStatus
	var t: Tween = status.play_offer()
	var start_x: float = status.offset_transform_position.x
	t.custom_step(Motion.seconds(Motion.Duration.PANEL) * 0.5)
	var pulse: float = status.get_pulse_alpha()
	t.custom_step(LONG)
	_check.call("swap offer: slides in from 24 to the right, its border pulsing once", (
			is_equal_approx(start_x, 24.0) and pulse > 0.5
			and status.offset_transform_position == Vector2.ZERO
			and is_zero_approx(status.get_pulse_alpha()) and is_equal_approx(status.modulate.a, 1.0)
	), "from %f, pulse %f" % [start_x, pulse])
	_check.call("swap offer: it never takes focus", (
			_root.gui_get_focus_owner() == holder and status.focus_mode == Control.FOCUS_NONE
	), str(_root.gui_get_focus_owner()))
	_set_mode(true, false)
	t = status.play_offer()
	var reduced_x: float = status.offset_transform_position.x
	t.custom_step(LONG)
	_set_mode(false, false)
	_check.call("swap offer, reduced: it fades in where it sits", (
			is_zero_approx(reduced_x) and is_equal_approx(status.modulate.a, 1.0)
			and _root.gui_get_focus_owner() == holder
	))


# A Camp card fills from the HP before the Feast to the HP now, its words counting with it;
# reduced, it shows the HP now at once.
func _test_camp_fill() -> void:
	var card: CampUnitCard = _add_scene(CARD_SCENE) as CampUnitCard
	card.show_unit("u1", UNIT_TYPE, "Archer", 20, 30, 0)
	var t: Tween = card.play_fill(10, 0.08)
	var start: int = card.get_hp_bar().hp
	t.custom_step(0.08 + Motion.seconds(Motion.Duration.REVEAL) * 0.5)
	var mid: int = card.get_hp_bar().hp
	t.custom_step(LONG)
	_check.call("camp feast: a bar fills from its HP before to its HP now, after its delay", (
			start == 10 and mid > 10 and mid < 20 and card.get_hp_bar().hp == 20
			and card.get_card_text().ends_with(CampUnitCard.HP_FORMAT % [20, 30])
	), "%d, %d" % [start, mid])
	_set_mode(true, false)
	t = card.play_fill(10)
	var at_once: int = card.get_hp_bar().hp
	t.custom_step(LONG)
	_set_mode(false, false)
	_check.call("camp feast, reduced: the bar shows its HP now at once", at_once == 20)


# The cards deal in from 24 below, 60 ms apart; the chosen one lifts 8 and the others fade, and
# set back they all rest in place.
func _test_reward_cards() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	_root.add_child(row)
	_nodes.append(row)
	var cards: Array[Control] = []
	for _i: int in 3:
		var card: Control = Control.new()
		card.custom_minimum_size = Vector2(40.0, 40.0)
		row.add_child(card)
		cards.append(card)
	var t: Tween = RunMotion.deal_cards(cards)
	var start_y: float = cards[0].offset_transform_position.y
	t.custom_step(Motion.stagger_seconds(Motion.Stagger.REWARD_CARDS) * 0.5)
	var first_moving: bool = cards[0].offset_transform_position.y < start_y
	var second_waiting: bool = is_equal_approx(cards[1].offset_transform_position.y, start_y)
	t.custom_step(LONG)
	var dealt: bool = true
	for card: Control in cards:
		dealt = dealt and card.offset_transform_position == Vector2.ZERO
		dealt = dealt and is_equal_approx(card.modulate.a, 1.0)
	_check.call("reward pick: the cards deal in from 24 below, 60 ms apart", (
			is_equal_approx(start_y, RunMotion.DEAL_DISTANCE) and first_moving and second_waiting
			and dealt
	), "from %f" % [start_y])
	t = RunMotion.lift_card(cards[1], cards, true)
	t.custom_step(LONG)
	var lifted: bool = (
			is_equal_approx(cards[1].offset_transform_position.y, -RunMotion.LIFT_DISTANCE)
			and is_equal_approx(cards[0].modulate.a, RunMotion.OTHERS_ALPHA)
			and is_equal_approx(cards[2].modulate.a, RunMotion.OTHERS_ALPHA)
			and is_equal_approx(cards[1].modulate.a, 1.0)
	)
	t = RunMotion.lift_card(cards[1], cards, false)
	t.custom_step(LONG)
	_check.call("reward pick: the chosen card lifts 8, the others fade; set back, all rest", (
			lifted and cards[1].offset_transform_position == Vector2.ZERO
			and is_equal_approx(cards[0].modulate.a, 1.0)
	))
	_set_mode(true, false)
	t = RunMotion.deal_cards(cards)
	var still: bool = cards[2].offset_transform_position == Vector2.ZERO
	t.custom_step(Motion.seconds(Motion.REDUCED_DURATION) + FRAME)
	var together: bool = is_equal_approx(cards[2].modulate.a, 1.0)
	t = RunMotion.lift_card(cards[0], cards, true)
	t.custom_step(LONG)
	_set_mode(false, false)
	_check.call("reward pick, reduced: the cards fade in together; the chosen one doesn't lift", (
			still and together and cards[0].offset_transform_position == Vector2.ZERO
	))


# Picking an option: the others fade to 40% and collapse, the pick slides to the top, the outcome
# fades in; a press ends it at once; focus is on Leave, as without motion. Under instant one frame
# ends it; under reduced the pick doesn't slide.
func _test_event_pick() -> void:
	var problems: PackedStringArray = []
	for mode: String in ["full", "instant", "reduced"]:
		_set_mode(mode == "reduced", mode == "instant")
		var fx: ScreenFixture = ScreenFixture.new(_root)
		fx.ends_motion = false
		var made: CampaignSession = fx.session_with(ScreenFixture.runes())
		var panel: EventPanel = fx.open_panel(made)
		var cards: Array[EventOptionCard] = panel.get_cards()
		var pick: EventOptionCard = cards[ScreenFixture.WALK_AWAY]
		if not fx.press("key", pick):
			problems.append("%s: Walk Away unreachable" % [mode])
			fx.close_panel(panel)
			continue
		var playing: bool = Motion.is_playing(panel)
		var slid_from: float = pick.offset_transform_position.y
		# Focus left the cards on show; placed now, it lands where it would without motion.
		var left_cards: bool = not cards.has(_root.gui_get_focus_owner())
		panel.focus_first()
		var focus_during: Control = _root.gui_get_focus_owner()
		match mode:
			"full":
				for tween: Tween in _root.get_tree().get_processed_tweens():
					tween.custom_step(Motion.seconds(Motion.Duration.PANEL) * 0.5)
				var other_alpha: float = cards[0].modulate.a
				if other_alpha >= 1.0 or other_alpha < 0.4:
					problems.append("full: the others at %f mid-fade" % [other_alpha])
				fx.press_key(KEY_SHIFT)
			"instant":
				if playing:
					problems.append("instant: still playing as the press ends")
			"reduced":
				if not is_zero_approx(slid_from):
					problems.append("reduced: the pick slides from %f" % [slid_from])
				_step_all(LONG)
		var summary: Control = panel.get_summary()
		if Motion.is_playing(panel):
			problems.append("%s: still playing" % [mode])
		if not playing and mode != "instant":
			problems.append("%s: never played" % [mode])
		if not summary.visible or not is_equal_approx(summary.modulate.a, 1.0):
			problems.append("%s: the outcome at %f" % [mode, summary.modulate.a])
		if not left_cards or focus_during != panel.get_leave_button():
			problems.append("%s: focus on %s while playing" % [mode, focus_during])
		if _root.gui_get_focus_owner() != panel.get_leave_button():
			problems.append("%s: focus on %s" % [mode, _root.gui_get_focus_owner()])
		fx.close_panel(panel)
	_set_mode(false, false)
	_check.call("event pick: it plays, ends on a press (instant: at once), the outcome shown, "
			+ "focus on Leave as without motion; reduced, the pick doesn't slide", (
			problems.is_empty()
	), "; ".join(problems))


func _set_mode(is_reduced: bool, is_instant: bool) -> void:
	Motion.reduced = is_reduced
	Motion.instant = is_instant


# Steps every tween the tree processes by seconds, a few rounds, so tweens their callbacks start
# end too.
func _step_all(seconds: float) -> void:
	for _round: int in 4:
		for tween: Tween in _root.get_tree().get_processed_tweens():
			if tween.is_valid():
				tween.custom_step(seconds)


func _add_control() -> Control:
	var control: Control = Control.new()
	control.size = Vector2(40.0, 40.0)
	_root.add_child(control)
	_nodes.append(control)
	return control


func _add_scene(path: String) -> Control:
	var control: Control = (load(path) as PackedScene).instantiate()
	_root.add_child(control)
	_nodes.append(control)
	return control
