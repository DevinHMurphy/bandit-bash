# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     panel_frame_cases.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

extends RefCounted
## The battle frame's panel column and opening swap window for the ui/input suite, on a real solo
## run's gameplay screen: the [PanelHost] scrolls a panel taller than its area by the mouse wheel
## over the panel, and not elsewhere (BUG-113), and lays panels out 330 wide whether or not the
## scrollbar shows (BUG-114); the opening swap window shows its title and hint centred over the
## map area; and [method BattleHud.set_docked] eases the map's edge and both columns over Motion's
## Panel token, only fades them under reduced motion, and does it all at once while instant
## (BUG-115), the same both ways.
## Autoloads are reached as nodes. Runs only with a test user folder, as it writes save files.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

# Preloaded scripts used as types (gdscript.md, Naming).
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const MotionScript = preload("res://scripts/autoload/motion.gd")

const GAMEPLAY_SCENE: String = "res://ui/battle/gameplay.tscn"
const CONFIRM_SCENE: PackedScene = preload("res://ui/battle/menus/confirm_dialog.tscn")

const RUN_SEED: int = 0x51A7E

# The panel column's width: the forecast's.
const COLUMN_WIDTH: float = 330.0

# A panel this tall overflows the area at any screen size.
const TALL_PANEL: float = 1600.0

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _screen: BattleScreen = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screen is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")


## Runs every case on one solo run. Call only with a test user folder.
func run() -> void:
	if not _start():
		_check.call("panel frame: a solo run's battle opens", false)
		_finish()
		return
	_test_swap_window()
	_test_wheel_and_width()
	_test_dock()
	_finish()


# The opening swap window: its title and hint, centred over the map area, inside it.
func _test_swap_window() -> void:
	var tag: String = "swap window"
	var swap: SwapWindow = _screen.get_controller().swap_window
	_lay_out(_screen)
	var rect: Rect2 = swap.get_global_rect()
	var area: Rect2 = _screen.get_hud().get_map_area().get_global_rect()
	_check.call("%s: Opening swap and its hint, centred over the map area" % [tag], (
			swap.visible
			and swap.get_title() == "Opening swap"
			and not swap.get_hint().is_empty()
			and absf(rect.get_center().x - area.get_center().x) <= 1.0
			and rect.position.x >= area.position.x
			and rect.end.x <= area.end.x
	), "'%s' / '%s', window %s, map area %s" % [swap.get_title(), swap.get_hint(), rect, area])


# A panel taller than the area: the wheel over it scrolls an eighth of the area per notch, through
# the host's own input too; off the panel it doesn't. The column stays 330 wide either way.
func _test_wheel_and_width() -> void:
	var tag: String = "panel host"
	var host: PanelHost = _screen.get_controller().panel_host
	var scroll: ScrollContainer = host.get_node(^"%Scroll")
	var panel: BattlePanel = host.open(CONFIRM_SCENE, "A question")
	_lay_out(_screen)
	var short_width: float = host.get_column_width()
	var short_scrolls: bool = host.scroll_by_wheel(panel.get_global_rect().get_center(), 1.0)
	var was_over: bool = host.is_overflowing()
	panel.custom_minimum_size.y = TALL_PANEL
	_lay_out(_screen)
	# The scrollbar takes its range and shows in a frame's update, which no case gets: set here as
	# that update would, after the last sort. The panel's width comes from the RESERVE mode.
	var vbar: VScrollBar = scroll.get_v_scroll_bar()
	vbar.max_value = TALL_PANEL
	vbar.page = scroll.size.y
	vbar.visible = true
	var tall_width: float = host.get_column_width()
	var area: Rect2 = host.get_area_rect()
	var shown: Rect2 = panel.get_global_rect().intersection(area)
	var step: int = roundi(host.wheel_share * scroll.size.y)
	var off_panel: bool = host.scroll_by_wheel(area.position - Vector2(20.0, 20.0), 1.0)
	var by_call: bool = host.scroll_by_wheel(shown.get_center(), 1.0)
	var after_call: int = scroll.scroll_vertical
	_wheel(shown.get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	var after_wheel: int = scroll.scroll_vertical
	_wheel(shown.get_center(), MOUSE_BUTTON_WHEEL_UP)
	var after_up: int = scroll.scroll_vertical
	_check.call("%s: the wheel over a tall panel scrolls it a notch at a time, elsewhere not" % [
		tag,
	], (
			not was_over
			and not short_scrolls
			and host.is_overflowing()
			and not off_panel
			and by_call
			and after_call == step
			and after_wheel == step * 2
			and after_up == step
	), "step %d: call %d, wheel %d, up %d; off panel %s" % [
		step, after_call, after_wheel, after_up, off_panel,
	])
	var scale: float = host.get_global_transform().get_scale().x
	_check.call("%s: panels lay out 330 wide with the scrollbar shown or not" % [tag], (
			scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_RESERVE
			and is_equal_approx(short_width, COLUMN_WIDTH)
			and is_equal_approx(tall_width, COLUMN_WIDTH)
			and vbar.visible
			and is_equal_approx(area.size.x, COLUMN_WIDTH * scale)
	), "short %.1f, tall %.1f, area %s, bar %s" % [short_width, tall_width, area, vbar.visible])
	host.flush()


# Docking and undocking in each motion mode.
func _test_dock() -> void:
	var motion: Node = _root.get_node_or_null(^"Motion")
	if motion == null:
		_check.call("dock: the Motion autoload is there", false)
		return
	var was_instant: bool = motion.get(&"instant")
	var was_reduced: bool = motion.get(&"reduced")
	var undocked_edge: float = _screen.get_hud().get_map_area().offset_right
	for mode: String in ["full", "reduced", "instant"]:
		motion.set(&"instant", mode == "instant")
		motion.set(&"reduced", mode == "reduced")
		var length: float = motion.call(&"seconds", (
				MotionScript.REDUCED_DURATION if mode == "reduced" else MotionScript.Duration.PANEL
		))
		for is_docked: bool in [true, false]:
			_check_dock(mode, is_docked, length, undocked_edge)
	motion.set(&"instant", was_instant)
	motion.set(&"reduced", was_reduced)


# One dock (is_docked) or undock under mode: full motion eases the edge and crossfades the columns
# over length; reduced moves the edge at once and only fades; instant ends at once with no tween.
# undocked_edge: the map's edge before any dock.
func _check_dock(mode: String, is_docked: bool, length: float, undocked_edge: float) -> void:
	var tag: String = "dock (%s motion, %s)" % [mode, "dock" if is_docked else "undock"]
	var hud: BattleHud = _screen.get_hud()
	var map_area: Control = hud.get_map_area()
	var right: Control = hud.get_right_column()
	var host: Control = _screen.get_controller().panel_host
	var from: float = map_area.offset_right
	var to: float = hud.docked_map_right if is_docked else undocked_edge
	hud.set_docked(is_docked)
	var tween: Tween = hud.get_dock_tween()
	var middle: String = ""
	var is_between: bool = true
	if mode == "instant":
		is_between = tween == null and is_equal_approx(map_area.offset_right, to)
	elif tween == null:
		is_between = false
	else:
		tween.custom_step(length * 0.5)
		var edge: float = map_area.offset_right
		var fading: float = right.modulate.a
		middle = "edge %.1f, right %.2f, host %.2f" % [edge, fading, host.modulate.a]
		var edge_ok: bool = (
				is_equal_approx(edge, to) if mode == "reduced"
				else edge > minf(from, to) and edge < maxf(from, to)
		)
		is_between = (
				edge_ok
				and right.visible
				and fading > 0.0 and fading < 1.0
				and host.modulate.a > 0.0 and host.modulate.a < 1.0
		)
		tween.custom_step(length)
	_check.call("%s: eases as its mode says, then ends in place" % [tag], (
			is_between
			and hud.get_dock_tween() == null
			and hud.is_docked() == is_docked
			and is_equal_approx(map_area.offset_right, to)
			and right.visible != is_docked
			and is_equal_approx(right.modulate.a, 1.0)
			and is_equal_approx(host.modulate.a, 1.0)
	), "from %.1f to %.1f: %s; end edge %.1f, right %s, tween %s" % [
		from, to, middle, map_area.offset_right, right.visible, hud.get_dock_tween(),
	])


# A new solo run past its starting offer, inside its first node's battle, on the gameplay screen.
func _start() -> bool:
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", 1)
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var run: CampaignSession = _service.get(&"session")
	if err != OK or run == null or run.run == null:
		return false
	run.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	_service.call(&"submit_command", ChooseNodeCommand.new(0, run.run.graph.nodes_on_floor(1)[0]))
	_screen = (load(GAMEPLAY_SCENE) as PackedScene).instantiate() as BattleScreen
	_root.add_child(_screen)
	BattleViewCases.settle(_screen.get_view())
	return _screen.get_view().get_session() != null


func _finish() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	_screen = null
	_saves.call(&"abandon_run", CampaignData.Mode.SOLO)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# One wheel notch at point, through the viewport's input.
func _wheel(point: Vector2, button: MouseButton) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.factor = 1.0
	event.pressed = true
	_root.push_input(event, true)


# Sorts the containers under node three times, parents first, as a frame's deferred sort would;
# each pass first measures every label, as drawing would, so wrapped text fits its new width.
func _lay_out(node: Node) -> void:
	for _pass: int in 3:
		for label: Node in node.find_children("*", "Label", true, false):
			(label as Label).get_minimum_size()
		for found: Node in node.find_children("*", "Container", true, false):
			found.notification(Container.NOTIFICATION_SORT_CHILDREN)
