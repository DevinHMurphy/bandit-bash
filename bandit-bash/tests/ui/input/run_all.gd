# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_all.gd
# Author:
# Created:  November 7, 2026
# Modified: December 10, 2026
# ==============================================================================

extends "res://tests/ui/ui_suite.gd"
## Combat UI input suite (combat UI plan, P07): turn input, targeting, rune casting (each rune by
## keys, mouse and pad, from the rune bar; discards), the control hints and pads (joypad bindings,
## the device adapter, glyphs, focus navigation, the cursor's repeat, hints that hide when they can
## do nothing), unit detail (opened and closed by keys, mouse and pad), in the case files declaring
## this suite (run through the base; each one's class doc lists its checks); then the gameplay
## screen's intent description fitting its rows, then its pause menu, opened by Esc and closed by
## Esc or Resume, pausing the tree and the board's playback and unpausing both, with the hint bar
## following, all over real frames. The shared helpers are [code]tests/ui/ui_suite.gd[/code]'s.
##
## Run from the repo root:
## [code]godot --headless --path bandit-bash --script res://tests/ui/input/run_all.gd[/code].
## Prints one PASS, FAIL or SKIP line per check and
## [code]--- N passed, M failed, K skipped ---[/code]; exits with code 1 on any failure.[br]
## The cases run from the first frame, when autoloads exist; the pause case over real frames while
## the board plays. It needs a test user folder (see the base).

# The test report's line on this suite; tools/run_tests.sh reads it from this one line.
const SUITE_DESCRIPTION: String = "Input, targeting, runes, hints, pads, unit detail, pause menu"

# Preloaded script used as a type (gdscript.md, Naming): the pause case settles the board with it.
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

# Frames the intent tooltip round leaves for the description's rows to wrap and its panel to refit.
const TOOLTIP_FRAMES: int = 4

# How long the pause case holds the menu open, checking the board doesn't move meanwhile.
const PAUSE_HOLD_MSEC: int = 300

# How long the pause case waits for the board to settle once the menu closes.
const PAUSE_SETTLE_TIMEOUT_MSEC: int = 10000

var _frame: int = 0
var _is_pause_started: bool = false
var _is_pause_done: bool = false


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_start("Combat UI tests: input")
		_run_case_files()
		return false
	if not _is_pause_started:
		_is_pause_started = true
		if not _has_test_user_dir():
			_skip("pause", "the gameplay screen needs a test user folder (see the base)")
			_finish()
			return false
		# A coroutine over frames of its own; it sets _is_pause_done as it ends.
		GroupClock.lap("pause case")
		_run_pause_case()
		return false
	if not _is_pause_done:
		return false
	_finish()
	_is_pause_done = false
	return false


# A new solo run's gameplay screen past the swap window's Start; twice, a unit's walk starts to
# play, Esc opens the pause menu, which pauses the tree and holds the walk; closed by Esc the first
# time and by a click on Resume the second, the tree is unpaused and the walk plays to its end.
# A coroutine over real frames, since the board plays only in its own _process; it sets
# _is_pause_done as it ends.
func _run_pause_case() -> void:
	var saves: Node = root.get_node(^"SaveService")
	var service: Node = root.get_node(^"CampaignService")
	SaveFile.delete_folder("user://saves/")
	saves.call(&"open_save_file", SAVE_NUMBER)
	var err: Error = saves.call(&"start_new_solo_run", RUN_SEED)
	var run: CampaignSession = service.get(&"session")
	var screen: Node = null
	if err == OK and run != null:
		_enter_first_node()
		screen = (load(GAMEPLAY_SCENE) as PackedScene).instantiate()
		root.add_child(screen)
	var view: BattleView = null if screen == null else screen.call(&"get_view")
	var session: CombatSession = null if view == null else view.get_session()
	if session == null:
		_check("pause: a new solo run's battle opens", false, error_string(err))
	else:
		var controller: BattleController = screen.call(&"get_controller")
		if controller.swap_window.visible:
			controller.turn_bar.get_end_turn_button().pressed.emit()
			BattleViewCases.settle(view)
		await _intent_tooltip_round(controller, view)
		var units: PackedStringArray = TurnInputModel.acting_units(session, 0)
		var pause: Node = screen.get_node(^"PauseMenu")
		var hints: ControlHintBar = screen.get_node(^"%ControlHintBar")
		for round: int in mini(units.size(), 2):
			await _pause_round(
					run.encounter, session, view, pause, hints, units[round], round == 1
			)
	if screen != null:
		screen.free()
	saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	# A failed round may leave the menu open, and the tree paused, for the routing case.
	paused = false
	_is_pause_done = true


# The first enemy's intent description, pointed at over real frames with no settling by hand: its
# rows, laid out while it was hidden, wrap at the panel's width, and the panel shrinks to them and
# sits inside the map area.
func _intent_tooltip_round(controller: BattleController, view: BattleView) -> void:
	var display: IntentDisplay = controller.intent_display
	var model: IntentViewModel = display.get_model()
	if model == null or model.entries.is_empty():
		_check("intent tooltip: the battle shows an enemy's intent", false)
		return
	display.point_at(model.entries[0].enemy_id)
	for _frame_index: int in TOOLTIP_FRAMES:
		await process_frame
	var tip: Control = display.get_tooltip().get_tip()
	var placed: Transform2D = tip.get_global_transform_with_canvas()
	var shown: Rect2 = Rect2(placed.origin, tip.size * placed.get_scale())
	var area: Rect2 = view.map_area.get_global_rect()
	var fits: bool = (
			is_equal_approx(tip.size.y, tip.get_combined_minimum_size().y)
			and area.grow(1.0).encloses(shown)
	)
	_check("intent tooltip: the panel fits its rows inside the map area", fits,
			"panel %s, rows need %s, map area %s" % [shown, tip.get_combined_minimum_size(), area])
	display.point_at("")


# One round of the pause case for unit_id: its walk to its farthest move tile starts, Esc opens the
# menu, the walk holds while the tree is paused, then Esc (or a click on Resume, when by_resume)
# closes it and the walk plays to its end. The hint bar, redrawn only by its own frames, shows
# PLAYBACK, then PAUSED, then PLAYBACK again.
func _pause_round(
		encounter: CombatEncounter,
		session: CombatSession,
		view: BattleView,
		pause: Node,
		hints: ControlHintBar,
		unit_id: String,
		by_resume: bool
) -> void:
	var how: String = "Resume" if by_resume else "Esc"
	var origin: Vector2i = session.state.tile_of(unit_id)
	var goal: Vector2i = origin
	for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
		if session.state.grid.distance(tile, origin) > session.state.grid.distance(goal, origin):
			goal = tile
	var walk: Array[Vector2i] = TurnInputModel.path_to(session, unit_id, goal)
	encounter.submit(
			UnitTurnCommand.new(0, unit_id, UnitTurnCommand.Action.WAIT, "", walk),
			session.session_id
	)
	encounter.resolve_queued()
	await process_frame
	var token: UnitToken = view.token_of(unit_id)
	var playing: bool = not view.is_settled() and token != null
	# process_frame comes before the nodes' own _process, so the bar draws a frame later.
	await process_frame
	var hinted: Array[StringName] = [hints.get_context()]
	_press_key(KEY_ESCAPE)
	await process_frame
	var menu: Control = pause.get_node(^"%Root")
	var opened: bool = paused and menu.visible
	hinted.append(hints.get_context())
	var paused_actions: Array[StringName] = hints.get_shown_actions()
	# The live actions the keyboard can press: Menu has no key, so the bar leaves it out.
	var paused_live: Array[StringName] = hints.controller.get_live_actions().filter(
			func(action: StringName) -> bool: return hints.is_bound(action)
	)
	var held_at: Vector2 = token.position if token != null else Vector2.ZERO
	var hold_start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - hold_start < PAUSE_HOLD_MSEC:
		await process_frame
	var held: bool = (
			token != null and token.position == held_at and not view.is_settled() and paused
	)
	_check("pause (%s round): Esc opens the menu, pausing the tree, and the walk holds" % [how], (
			playing and opened and held
	), "playing %s, paused %s, menu %s, held %s" % [playing, paused, menu.visible, held])

	if by_resume:
		var resume: Button = pause.get_node(^"%ResumeButton")
		_click(resume.get_global_rect().get_center())
	else:
		_press_key(KEY_ESCAPE)
	await process_frame
	var closed: bool = not paused and not menu.visible
	hinted.append(hints.get_context())
	_check("pause (%s round): over real frames the hint bar shows playback, paused, playback" % [
		how,
	], (
			hinted == [&"PLAYBACK", &"PAUSED", &"PLAYBACK"]
			and hints.visible
			and not paused_actions.is_empty()
			and paused_actions == paused_live
	), "contexts %s; paused shows %s, live %s" % [hinted, paused_actions, paused_live])
	var settle_start: int = Time.get_ticks_msec()
	while not view.is_settled():
		if Time.get_ticks_msec() - settle_start > PAUSE_SETTLE_TIMEOUT_MSEC:
			break
		await process_frame
	var arrived: bool = (
			token != null
			and view.is_settled()
			and token.position.is_equal_approx(view.tile_to_position(goal))
	)
	_check("pause (%s round): %s closes it, unpausing the tree, and the walk plays on" % [
		how, how,
	], closed and arrived, "paused %s, menu %s, settled %s, token %s, goal %s" % [
		paused, menu.visible, view.is_settled(),
		token.position if token != null else Vector2.ZERO, view.tile_to_position(goal),
	])

