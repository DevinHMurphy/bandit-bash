# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     screen_host_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends RefCounted
## The screen host's cases, on the real router over frames ([method run] starts them; the suite
## waits for [method is_done]): the first screen builds the host as the current scene; with
## Motion.instant a swap is over by the next frame; without it the old and new screens overlap
## (halfway at 100 ms, the old frozen and taking no mouse or focus), the swap lasts 200 ms and the
## old is freed after; is_screen_ready() turns true as the enter starts; a press mid-swap skips it;
## a route's load freezes the shown screen, not the host; the run bar and hint bar hide by default
## and show on request; the focus ring follows focus in the host; the battle is a scene change
## both ways, the ring gone with the host, the overlays kept; the run bar shows a real solo run's
## values. Save Select, Results and the battle open with no run or save.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/host"
# The run bar case starts a run in save file SAVE_NUMBER.
const NEEDS_TEST_USER_FOLDER: bool = true

const GroupClock = preload("res://tests/group_clock.gd")

# A swap's length: motion.md's Screen token, 200 ms out overlapping 200 ms in, both together.
# Units: seconds.
const SWAP_SECONDS: float = 0.2

# A step short of the swap's end, to see it still under way. Units: seconds.
const BEFORE_END: float = 0.002

# The most frames a step may take to land: a scene change or a route's threaded load.
const MAX_WAIT_FRAMES: int = 300

const SAVE_NUMBER: int = 1
# Any fixed run seed.
const RUN_SEED: int = 0x51A7E

const SAVE_SELECT_FILE: String = "save_select_screen.tscn"
const RESULTS_FILE: String = "results_screen.tscn"
const GAMEPLAY_FILE: String = "gameplay.tscn"

# The probe screen: asks for the run bar and declares its hints, through the methods ScreenHost
# names.
const PROBE_SOURCE: String = """extends Control


func get_run_bar_title() -> String:
	return "Probe"


func get_hint_source() -> HintSource:
	return get_node(^"Hints") as HintSource


func get_hint_labels() -> Dictionary[String, String]:
	return {"MENU/ui_accept": "Choose"}
"""
const PROBE_NAME: StringName = &"HostProbe"
const PROBE_TITLE: String = "Probe"
const PROBE_LABEL: String = "Choose"

var _check: Callable
var _root: Window = null
var _tree: SceneTree = null
var _is_done: bool = false
var _was_instant: bool = false
var _was_reduced: bool = false


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Starts the cases, which run over frames; [method is_done] turns true after the last.
func run() -> void:
	_tree = _root.get_tree()
	_was_instant = Motion.instant
	_was_reduced = Motion.reduced
	Motion.reduced = false
	_run_frames()


## Whether every case has run.
func is_done() -> bool:
	return _is_done


func _run_frames() -> void:
	await _tree.process_frame
	if await _test_first_screen():
		await _test_instant_swap()
		await _test_overlap_and_free()
		await _test_press_skips()
		await _test_frozen_while_loading()
		await _test_chrome()
		await _test_focus_ring()
		await _test_battle_round_trip()
		await _test_run_bar_values()
	GroupClock.lap("host: clean-up")
	Motion.instant = _was_instant
	Motion.reduced = _was_reduced
	if _tree.current_scene != null:
		_tree.current_scene.queue_free()
	await _tree.process_frame
	_is_done = true


func _test_first_screen() -> bool:
	GroupClock.lap("host: first screen")
	Motion.instant = true
	SceneRouter.goto_screen(SceneRouter.Screen.SAVE_SELECT)
	var entered: bool = await _wait_until(func() -> bool:
		return _shows(SAVE_SELECT_FILE) and SceneRouter.is_screen_ready()
	)
	var host: ScreenHost = SceneRouter.get_host()
	var passed: bool = (
			entered and host != null and _tree.current_scene == host
			and SceneRouter.get_screen_node() == host.get_screen()
	)
	_check.call("host: the first screen shows in a new screen host, the tree's current scene", (
			passed
	), "scene %s, shown %s" % [_tree.current_scene, SceneRouter.get_screen_node()])
	return passed


func _test_instant_swap() -> void:
	GroupClock.lap("host: instant swap")
	var host: ScreenHost = SceneRouter.get_host()
	Motion.instant = true
	var old: WeakRef = weakref(host.get_screen())
	SceneRouter.goto_screen(SceneRouter.Screen.RESULTS)
	await _tree.process_frame
	var ended: bool = _shows(RESULTS_FILE) and not host.is_swapping() and _is_gone(old)
	_check.call("host: with Motion.instant a swap is over by the next frame, the old one gone", (
			ended
	), "shows %s, swapping %s" % [SceneRouter.get_screen_node(), host.is_swapping()])
	await _tree.process_frame


func _test_overlap_and_free() -> void:
	GroupClock.lap("host: overlap")
	var host: ScreenHost = SceneRouter.get_host()
	var slot: ScreenSlot = host.get_slot()
	Motion.instant = false
	var leaving: Control = host.get_screen() as Control
	SceneRouter.goto_screen(SceneRouter.Screen.SAVE_SELECT)
	var ready_before: bool = SceneRouter.is_screen_ready()
	var leaving_ref: WeakRef = weakref(leaving)
	await _wait_for_next(host, leaving_ref)
	var swap: Tween = slot.get_swap()
	var entering: Control = host.get_screen() as Control
	if swap == null or entering == null or leaving == null:
		_check.call("host: a swap without Motion.instant has motion", false, "no swap")
		return
	swap.pause()
	var ready_at_start: bool = SceneRouter.is_screen_ready() and host.is_swapping()
	_check.call("host: is_screen_ready() turns true as the enter starts, not at its end", (
			not ready_before and ready_at_start
	), "before %s, at the start %s" % [ready_before, ready_at_start])
	var elapsed: float = swap.get_total_elapsed_time()
	swap.custom_step(maxf(SWAP_SECONDS / 2.0 - elapsed, 0.0))
	var overlap: bool = (
			entering.get_parent() == slot and leaving.get_parent() == slot
			and slot.get_leaving_screen() == leaving
			and _is_between(entering.modulate.a) and _is_between(leaving.modulate.a)
			and entering.offset_transform_position.y > 0.0
	)
	_check.call("host: halfway the old screen fades out over the new one fading in and rising", (
			overlap
	), "new alpha %.2f rise %.1f, old alpha %.2f" % [
		entering.modulate.a, entering.offset_transform_position.y, leaving.modulate.a,
	])
	_check.call("host: the old screen exits frozen, taking no mouse or focus", (
			leaving.process_mode == Node.PROCESS_MODE_DISABLED
			and leaving.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and leaving.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED
			and leaving.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED
	))
	elapsed = swap.get_total_elapsed_time()
	swap.custom_step(SWAP_SECONDS - BEFORE_END - elapsed)
	var still: bool = host.is_swapping() and not leaving.is_queued_for_deletion()
	swap.custom_step(BEFORE_END * 2.0)
	var ended: bool = (
			not host.is_swapping() and leaving.is_queued_for_deletion()
			and is_equal_approx(entering.modulate.a, 1.0)
			and entering.offset_transform_position == Vector2.ZERO
	)
	_check.call("host: the swap lasts 200 ms, both sides together, then the old is freed", (
			still and ended
	), "under way just before %s, ended after %s" % [still, ended])
	var gone: WeakRef = weakref(leaving)
	leaving = null
	await _tree.process_frame
	_check.call("host: the old screen is gone the frame after its exit", gone.get_ref() == null)


func _test_press_skips() -> void:
	GroupClock.lap("host: press skips")
	var host: ScreenHost = SceneRouter.get_host()
	Motion.instant = false
	var old: WeakRef = weakref(host.get_screen())
	SceneRouter.goto_screen(SceneRouter.Screen.RESULTS)
	await _wait_for_next(host, old)
	var swapping: bool = host.is_swapping()
	_press_key(KEY_SHIFT)
	var entering: Control = host.get_screen() as Control
	_check.call("host: a press mid-swap skips it to its end", (
			swapping and not host.is_swapping() and _is_gone(old)
			and entering != null and is_equal_approx(entering.modulate.a, 1.0)
	), "swapping before %s, after %s" % [swapping, host.is_swapping()])
	await _tree.process_frame


func _test_frozen_while_loading() -> void:
	GroupClock.lap("host: route load")
	var host: ScreenHost = SceneRouter.get_host()
	Motion.instant = true
	var shown: Node = host.get_screen()
	var shown_ref: WeakRef = weakref(shown)
	SceneRouter.call(&"_load_route", SceneRouter.Screen.SAVE_SELECT)
	_check.call("host: the old screen is frozen while the next loads; the host's chrome isn't", (
			SceneRouter.is_route_loading() and not SceneRouter.is_screen_ready()
			and shown.process_mode == Node.PROCESS_MODE_DISABLED
			and host.can_process() and host.get_run_bar().can_process()
	))
	shown = null
	var landed: bool = await _wait_until(func() -> bool:
		return (
				_shows(SAVE_SELECT_FILE) and not SceneRouter.is_route_loading()
				and SceneRouter.is_screen_ready()
		)
	)
	_check.call("host: the loaded route swaps in through the same host", (
			landed and _tree.current_scene == host and _is_gone(shown_ref)
	))
	await _tree.process_frame


func _test_chrome() -> void:
	GroupClock.lap("host: chrome")
	var host: ScreenHost = SceneRouter.get_host()
	var bar: RunBar = host.get_run_bar()
	var hints: HintBarSlot = host.get_hint_bar()
	SceneRouter.goto_screen(SceneRouter.Screen.RESULTS)
	await _wait_until(func() -> bool: return _shows(RESULTS_FILE) and SceneRouter.is_screen_ready())
	_check.call("host: the run bar and hint bar stay hidden for a screen asking for neither", (
			not bar.visible and hints.get_source() == null and not hints.get_bar().visible
	))
	host.show_screen(_probe_scene())
	await _wait_until(func() -> bool:
		return host.get_screen() != null and host.get_screen().name == PROBE_NAME
	)
	var probe: Node = host.get_screen()
	_check.call("host: a screen asking for the run bar shows it, with the screen's title", (
			bar.visible and bar.get_texts()[0] == PROBE_TITLE
	), ", ".join(bar.get_texts()))
	hints.get_bar().refresh()
	var source: HintSource = hints.get_source()
	_check.call("host: a screen declaring hints fills the hint bar, with its labels", (
			source != null and source == probe.get_node(^"Hints")
			and hints.get_bar().visible and hints.get_bar().get_text().contains(PROBE_LABEL)
	), hints.get_bar().get_text())
	SceneRouter.goto_screen(SceneRouter.Screen.RESULTS)
	await _wait_until(func() -> bool: return _shows(RESULTS_FILE) and SceneRouter.is_screen_ready())
	_check.call("host: the next screen asking for neither hides both again", (
			not bar.visible and hints.get_source() == null
	))
	SceneRouter.goto_screen(SceneRouter.Screen.SAVE_SELECT)
	await _wait_until(func() -> bool:
		return _shows(SAVE_SELECT_FILE) and SceneRouter.is_screen_ready()
	)
	var menu: Node = SceneRouter.get_screen_node()
	var menu_hints: HintSource = null
	if menu != null and menu.has_method(&"get_hint_source"):
		menu_hints = menu.call(&"get_hint_source") as HintSource
	hints.get_bar().refresh()
	_check.call("host: Save Select's hints fill the host's bar, with no run bar", (
			not bar.visible and menu_hints != null and hints.get_source() == menu_hints
			and hints.get_bar().visible
	), hints.get_bar().get_text())
	await _tree.process_frame


func _test_focus_ring() -> void:
	GroupClock.lap("host: focus ring")
	var host: ScreenHost = SceneRouter.get_host()
	var ring: FocusRing = host.get_focus_ring()
	await _tree.process_frame
	var first: Control = _root.gui_get_focus_owner()
	var on_first: bool = first != null and host.get_screen().is_ancestor_of(first) and (
			ring.visible and ring.get_target() == first
	)
	_press_key(KEY_DOWN)
	await _tree.process_frame
	var second: Control = _root.gui_get_focus_owner()
	_check.call("host: the focus ring follows focus on the host's screen", (
			on_first and second != null and second != first
			and ring.visible and ring.get_target() == second
	), "first %s, second %s, ring on %s" % [first, second, ring.get_target()])


func _test_battle_round_trip() -> void:
	GroupClock.lap("host: battle round trip")
	var host: ScreenHost = SceneRouter.get_host()
	Motion.instant = true
	var loading: Node = _child_of_type(CampaignService, "LoadingOverlay")
	NetRelay.call(&"_show_overlay")
	var seat_wait: Node = _child_of_type(NetRelay, "SeatWaitOverlay")
	var host_ref: WeakRef = weakref(host)
	var ring_ref: WeakRef = weakref(host.get_focus_ring())
	SceneRouter.goto_screen(SceneRouter.Screen.GAMEPLAY)
	var in_battle: bool = await _wait_until(func() -> bool:
		return _shows(GAMEPLAY_FILE) and SceneRouter.is_screen_ready()
	)
	await _tree.process_frame
	_check.call("host: entering the battle changes the scene from the host to gameplay.tscn", (
			in_battle and _tree.current_scene == SceneRouter.get_screen_node()
			and SceneRouter.get_host() == null and host_ref.get_ref() == null
	))
	_check.call("host: the focus ring doesn't follow focus into the battle", (
			ring_ref.get_ref() == null
	))
	SceneRouter.goto_screen(SceneRouter.Screen.SAVE_SELECT)
	var back: bool = await _wait_until(func() -> bool:
		return _shows(SAVE_SELECT_FILE) and SceneRouter.is_screen_ready()
	)
	var next_host: ScreenHost = SceneRouter.get_host()
	_check.call("host: leaving the battle changes back to a new host showing the next screen", (
			back and next_host != null and _tree.current_scene == next_host
			and next_host.get_screen() == SceneRouter.get_screen_node()
	))
	_check.call("host: the loading and seat wait overlays survive the battle round trip", (
			is_instance_valid(loading) and loading.is_inside_tree()
			and is_instance_valid(seat_wait) and seat_wait.is_inside_tree()
	), "loading %s, seat wait %s" % [loading, seat_wait])


func _test_run_bar_values() -> void:
	GroupClock.lap("host: run bar values")
	var host: ScreenHost = SceneRouter.get_host()
	SaveFile.delete_folder("user://saves/")
	SaveService.open_save_file(SAVE_NUMBER)
	var err: Error = SaveService.start_new_solo_run(RUN_SEED)
	host.show_screen(_probe_scene())
	await _wait_until(func() -> bool:
		return host.get_screen() != null and host.get_screen().name == PROBE_NAME
	)
	var session: CampaignSession = CampaignService.session
	if err != OK or session == null or session.run == null:
		_check.call("run bar: a solo run starts for its values", false, error_string(err))
		_close_run()
		return
	var run: CampaignRunState = session.run
	var seat: int = CampaignService.local_seat()
	var seat_run: SeatRun = run.seat_run(seat)
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var expected: PackedStringArray = PackedStringArray([
		PROBE_TITLE,
		"Floor %d / %d" % [run.floor_number, run.graph.get_floor_count()],
		"Gold %d" % [seat_run.gold],
		"Army %d / %d" % [seat_run.army.size(), RunOperations.max_army_size(seat_run, catalog)],
		"Convoy %d / %d" % [
			seat_run.convoy.size(), ItemPlacement.convoy_capacity(seat_run, catalog),
		],
		"",
	])
	var bar: RunBar = host.get_run_bar()
	_check.call("run bar: floor, gold, Army N / M and Convoy N / M of a solo run; no co-op line", (
			bar.get_texts() == expected
	), "%s, expected %s" % [", ".join(bar.get_texts()), ", ".join(expected)])
	var views: int = HeirloomViewModel.for_run(seat_run, catalog).size()
	_check.call("run bar: the seat's heirlooms and curses in its heirloom bar", (
			bar.get_heirloom_bar().get_views().size() == views
	))
	_close_run()


func _close_run() -> void:
	SaveService.close_save_file()
	SaveFile.delete_folder("user://saves/")


# Runs condition each frame until it holds, MAX_WAIT_FRAMES at most; whether it held.
func _wait_until(condition: Callable) -> bool:
	for _frame: int in MAX_WAIT_FRAMES:
		if condition.call():
			return true
		await _tree.process_frame
	return condition.call()


# Waits until the host shows a screen other than the one old refers to (freed or not).
func _wait_for_next(host: ScreenHost, old: WeakRef) -> bool:
	var old_id: int = 0
	if old.get_ref() != null:
		old_id = (old.get_ref() as Object).get_instance_id()
	return await _wait_until(func() -> bool:
		var shown: Node = host.get_screen()
		return shown != null and shown.get_instance_id() != old_id
	)


# Whether the router's shown screen is the scene saved as file_name.
func _shows(file_name: String) -> bool:
	var shown: Node = SceneRouter.get_screen_node()
	return shown != null and shown.scene_file_path.ends_with(file_name)


# The node ref refers to is freed, or to be freed at the frame's end.
func _is_gone(ref: WeakRef) -> bool:
	var node: Node = ref.get_ref() as Node
	return node == null or node.is_queued_for_deletion()


func _is_between(alpha: float) -> bool:
	return alpha > 0.0 and alpha < 1.0


func _child_of_type(parent: Node, script_class: String) -> Node:
	for child: Node in parent.get_children():
		var script: Script = child.get_script() as Script
		if script != null and script.get_global_name() == script_class:
			return child
	return null


# A screen that asks for the run bar and declares a hint source, built from PROBE_SOURCE.
func _probe_scene() -> PackedScene:
	var script: GDScript = GDScript.new()
	script.source_code = PROBE_SOURCE
	script.reload()
	var probe: Control = Control.new()
	probe.name = PROBE_NAME
	probe.set_script(script)
	var hints: ScreenHints = ScreenHints.new()
	hints.name = &"Hints"
	var menu_actions: Dictionary[StringName, PackedStringArray] = {
		&"MENU": PackedStringArray(["ui_accept"]),
	}
	hints.actions = menu_actions
	hints.context = &"MENU"
	probe.add_child(hints)
	hints.owner = probe
	var scene: PackedScene = PackedScene.new()
	scene.pack(probe)
	probe.free()
	return scene


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)
