# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     map_frame_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The December 10 playtest's battle frame for the ui/input suite, on a real solo run's gameplay
## screen: the map area keeps one size and the camera its frame, docked or not, at 1280×720 and
## 1920×1080, the right column and the panels 330 wide; in the opening swap End Turn's button
## reads Start and starts turn 1, and the swap window tucks up out of the map while the tile
## cursor or the pointer is near it; an Attack with one target opens its forecast with no pick,
## and cancel goes back to the menu; a click on the board skips the enemy phase's playback.
## Autoloads are reached as nodes. Runs only with a test user folder, as it writes save files.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const GAMEPLAY_SCENE: String = "res://ui/battle/gameplay.tscn"

const RUN_SEED: int = 0x51A7E

# The right column's and the panels' width at all times (user, December 10, 2026).
const COLUMN_WIDTH: float = 330.0

# The screen sizes the map's size is checked at.
const SCREEN_SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]

# Player phases the one-target case may end to find an Attack with one target.
const MAX_PHASES: int = 6

const IDLE: BattleController.Stage = BattleController.Stage.IDLE
const ACTION: BattleController.Stage = BattleController.Stage.ACTION
const CONFIRM: BattleController.Stage = BattleController.Stage.CONFIRM
const ATTACK: TurnInputModel.ActionKind = TurnInputModel.ActionKind.ATTACK

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _motion: Node = null
var _screen: BattleScreen = null
var _was_instant: bool = false


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screen is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")
	_motion = root.get_node_or_null(^"Motion")


## Runs every case on one solo run, Motion instant so docks and tucks end at once. Call only with
## a test user folder.
func run() -> void:
	if _motion == null:
		_check.call("map frame: the Motion autoload is there", false)
		return
	_was_instant = _motion.get(&"instant") == true
	_motion.set(&"instant", true)
	if not _start():
		_check.call("map frame: a solo run's battle opens", false)
		_finish()
		return
	var old_size: Vector2i = _root.size
	for screen_size: Vector2i in SCREEN_SIZES:
		_root.size = screen_size
		_test_map_size(screen_size)
	_root.size = SCREEN_SIZES[0]
	_test_swap_tuck()
	_test_start()
	_test_one_target()
	_root.size = old_size
	_finish()


# Docked and undocked the map area and the camera's frame are the same; the right column and the
# panel area are 330 wide at the screen's right; docking only swaps which shows.
func _test_map_size(screen_size: Vector2i) -> void:
	var tag: String = "map size (%d×%d)" % [screen_size.x, screen_size.y]
	var hud: BattleHud = _screen.get_hud()
	var host: PanelHost = _screen.get_controller().panel_host
	var rig: CameraRig = _screen.get_view().get_camera_rig()
	_lay_out(_screen)
	var undocked: Rect2 = hud.get_map_area().get_global_rect()
	var frame: Transform2D = rig.board_to_screen()
	var right: Rect2 = hud.get_right_column().get_global_rect()
	hud.set_docked(true)
	_lay_out(_screen)
	var docked: Rect2 = hud.get_map_area().get_global_rect()
	var docked_frame: Transform2D = rig.board_to_screen()
	var area: Rect2 = host.get_area_rect()
	var swapped: bool = not hud.get_right_column().visible
	hud.set_docked(false)
	var back: Rect2 = hud.get_map_area().get_global_rect()
	var scale: float = hud.get_global_transform().get_scale().x
	_check.call("%s: the map area and the camera's frame don't change as targeting docks" % [tag], (
			undocked.has_area()
			and docked.is_equal_approx(undocked)
			and back.is_equal_approx(undocked)
			and docked_frame.is_equal_approx(frame)
			and rig.board_to_screen().is_equal_approx(frame)
	), "undocked %s, docked %s, back %s; zoom %s then %s" % [
		undocked, docked, back, frame.get_scale(), docked_frame.get_scale(),
	])
	_check.call("%s: the right column and the panel area are 330 wide, in turn" % [tag], (
			swapped
			and hud.get_right_column().visible
			and is_equal_approx(right.size.x, COLUMN_WIDTH * scale)
			and is_equal_approx(area.size.x, COLUMN_WIDTH * scale)
			and is_equal_approx(area.end.x, right.end.x)
			and right.position.x > undocked.end.x
	), "right %s, panels %s, map %s" % [right, area, undocked])


# The swap window tucks up, its foot at the map's top, and hides there (still open) while the
# cursor is on a tile under it or the pointer is over it, and comes home when neither is.
func _test_swap_tuck() -> void:
	var tag: String = "swap tuck"
	var controller: BattleController = _screen.get_controller()
	var hud: BattleHud = _screen.get_hud()
	var swap: SwapWindow = controller.swap_window
	if not swap.visible or not swap.is_open():
		_check.call("%s: the opening swap window shows" % [tag], false)
		return
	var home: Rect2 = swap.get_home_rect()
	var under: Vector2i = _tile_under(home)
	var far: Vector2i = _far_tile(home)
	var map_top: float = hud.get_map_area().get_global_rect().position.y
	_point_at(home.end + Vector2(0.0, home.size.y * 4.0))
	controller.move_cursor(under)
	hud.call(&"_process", 0.0)
	var by_cursor: bool = swap.is_tucked() and not swap.visible and swap.is_open()
	var foot: float = swap.get_global_rect().end.y
	controller.move_cursor(far)
	hud.call(&"_process", 0.0)
	var cursor_home: bool = (
			not swap.is_tucked() and swap.visible
			and swap.get_global_rect().is_equal_approx(home)
	)
	_point_at(home.get_center())
	controller.move_cursor(far)
	hud.call(&"_process", 0.0)
	var by_pointer: bool = swap.is_tucked()
	_point_at(home.end + Vector2(0.0, home.size.y * 4.0))
	controller.move_cursor(far)
	hud.call(&"_process", 0.0)
	var pointer_home: bool = not swap.is_tucked()
	_check.call("%s: the cursor near it tucks it up off the map and hides it; away, home" % [
		tag,
	], (
			under != CombatFact.NO_TILE and by_cursor and is_equal_approx(foot, map_top)
			and cursor_home
	), "under %s, tucked %s, foot %.1f (map top %.1f), home %s" % [
		under, by_cursor, foot, map_top, cursor_home,
	])
	_check.call("%s: the pointer over it tucks it, and away brings it home" % [tag], (
			by_pointer and pointer_home
	), "tucked %s, home %s" % [by_pointer, pointer_home])


# In the swap End Turn's button reads Start and is live; it starts turn 1, then reads End Turn.
func _test_start() -> void:
	var tag: String = "start"
	var controller: BattleController = _screen.get_controller()
	var bar: TurnBar = controller.turn_bar
	var session: CombatSession = _screen.get_view().get_session()
	var swap_title: String = bar.get_title()
	var swap_live: bool = not bar.get_end_turn_button().disabled
	bar.get_end_turn_button().pressed.emit()
	BattleViewCases.settle(_screen.get_view())
	_check.call("%s: End Turn's button is Start in the swap, and starts turn 1" % [tag], (
			swap_title == "Start" and swap_live
			and session.state.turn == 1
			and controller.get_stage() == IDLE
			and bar.get_title() == "End Turn"
			and not controller.swap_window.visible
	), "'%s' live %s, then turn %d, stage %d, '%s'" % [
		swap_title, swap_live, session.state.turn, controller.get_stage(), bar.get_title(),
	])


# An Attack with exactly one target goes from the menu straight to its forecast, the cursor on
# the target and no picker; cancel goes back to the menu. Phases are ended to find one; the first
# enemy phase played is skipped by a click on the board.
func _test_one_target() -> void:
	var controller: BattleController = _screen.get_controller()
	var view: BattleView = _screen.get_view()
	var session: CombatSession = view.get_session()
	var pick: Array = []
	var skipped: String = ""
	for _phase: int in MAX_PHASES:
		pick = _find_single(session)
		if not pick.is_empty() or session.is_finished:
			break
		var clicked: String = _end_turn_and_click(controller, view)
		if skipped.is_empty():
			skipped = clicked
	_check.call("skip: a click on the board skips the enemy phase's playback", (
			skipped == "skipping"
	), skipped)
	if pick.is_empty():
		_check.call("one target: an Attack with one target", false, "within %d phases" % [
			MAX_PHASES,
		])
		return
	var unit_id: String = pick[0]
	var end: Vector2i = pick[1]
	var target: TurnInputModel.TargetOption = pick[2]
	controller.confirm_tile(session.state.tile_of(unit_id))
	controller.confirm_tile(end)
	BattleViewCases.arrive(view)
	var menu: ActionMenu = controller.panel_host.top() as ActionMenu
	var pressed: bool = false
	if menu != null:
		var options: Array[TurnInputModel.ActionOption] = menu.get_options()
		for i: int in options.size():
			if options[i].kind == ATTACK:
				menu.get_rows()[i].pressed.emit()
				pressed = true
				break
	var host: PanelHost = controller.panel_host
	var list: TargetList = controller.get_target_list()
	var snapped: bool = (
			pressed
			and controller.get_stage() == CONFIRM
			and host.top() is ForecastPanel
			and host.depth() == 2
			and list != null and list.size() == 1
			and list.current().target_id == target.target_id
			and controller.get_cursor_tile() == target.tile
			and view.get_cursor().is_reticle
	)
	_check.call("one target: Attack opens its forecast with no pick, the cursor on the target", (
			snapped
	), "stage %d, top %s, depth %d, cursor %s on %s" % [
		controller.get_stage(), host.top(), host.depth(), controller.get_cursor_tile(),
		target.tile,
	])
	controller.step_back()
	_check.call("one target: cancel goes back to the menu, the cursor on the unit", (
			controller.get_stage() == ACTION
			and host.top() is ActionMenu
			and host.depth() == 1
			and controller.get_target_list() == null
			and controller.get_cursor_tile() == end
			and not view.get_cursor().is_reticle
	), "stage %d, top %s, cursor %s" % [
		controller.get_stage(), host.top(), controller.get_cursor_tile(),
	])
	for _i: int in BattleController.Stage.size():
		if controller.get_stage() == IDLE or not controller.step_back():
			break


# A unit, the tile it ends its move on and the one target of its Attack there; empty for none.
func _find_single(session: CombatSession) -> Array:
	for unit_id: String in TurnInputModel.acting_units(session, 0):
		for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
			var path: Array[Vector2i] = TurnInputModel.path_to(session, unit_id, tile)
			for option: TurnInputModel.ActionOption in TurnInputModel.actions_at(
					session, unit_id, path
			):
				if option.kind == ATTACK and option.targets.size() == 1:
					return [unit_id, tile, option.targets[0]]
	return []


# Ends the turn on End Turn's question, clicks the board's middle while the enemy phase plays,
# and lets it settle; "skipping" when the click started the skip, else what was seen.
func _end_turn_and_click(controller: BattleController, view: BattleView) -> String:
	controller.request_end_turn()
	var dialog: ConfirmDialog = controller.panel_host.top() as ConfirmDialog
	if dialog != null:
		dialog.get_confirm_button().pressed.emit()
	var seen: String = "settled before the click"
	if not view.is_settled():
		var point: Vector2 = _screen.get_hud().get_map_area().get_global_rect().get_center()
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		_root.push_input(click)
		seen = "skipping" if view.is_skipping() else "not skipping"
		var release: InputEventMouseButton = click.duplicate() as InputEventMouseButton
		release.pressed = false
		_root.push_input(release)
	BattleViewCases.settle(view)
	return seen


# The map's first tile whose square on screen overlaps rect; NO_TILE for none.
func _tile_under(rect: Rect2) -> Vector2i:
	var view: BattleView = _screen.get_view()
	var session: CombatSession = view.get_session()
	var tiles: Rect2i = session.layout.get_rect()
	for y: int in range(tiles.position.y, tiles.end.y):
		for x: int in range(tiles.position.x, tiles.end.x):
			if _tile_rect(Vector2i(x, y)).intersects(rect):
				return Vector2i(x, y)
	return CombatFact.NO_TILE


# The map's bottom-left tile, well clear of rect at the top.
func _far_tile(_rect: Rect2) -> Vector2i:
	var tiles: Rect2i = _screen.get_view().get_session().layout.get_rect()
	return Vector2i(tiles.position.x, tiles.end.y - 1)


# tile's square on screen.
func _tile_rect(tile: Vector2i) -> Rect2:
	var view: BattleView = _screen.get_view()
	var to_screen: Transform2D = view.get_camera_rig().board_to_screen()
	var centre: Vector2 = to_screen * view.to_global(view.tile_to_position(tile))
	var corner: Vector2 = to_screen * view.to_global(view.tile_to_position(tile + Vector2i.ONE))
	var size: Vector2 = (corner - centre).abs()
	return Rect2(centre - size * 0.5, size)


# Moves the pointer to point, as a mouse would: Input's position, which the root reads headless.
func _point_at(point: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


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
	_motion.set(&"instant", _was_instant)


# Sorts the containers under node three times, parents first, as a frame's deferred sort would.
func _lay_out(node: Node) -> void:
	for _pass: int in 3:
		for found: Node in node.find_children("*", "Container", true, false):
			found.notification(Container.NOTIFICATION_SORT_CHILDREN)
