# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     intent_tooltip_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 9, 2026
# ==============================================================================

extends RefCounted
## The intent description and chips for the ui/board suite (RF-081, the P24 plan's feature 19),
## on the M1 battle with the [IntentDisplay]: the description shows only for a pointed chip, never
## for the cursor alone; [code]intent_info[/code] (I, RT) opens and closes it for the enemy under
## the cursor, closes as the cursor leaves, is live and read only in IDLE and MOVE (not DETAIL or
## PLAYBACK, where RT is fast forward), hinted as "Intent"; the description's rows are the name
## first and the rule last, with no turn number, Block or pin line, the number on the line and none
## on the chip; each chip, its song dot included, clear of every badge, mark and slot a token on
## its tile or any neighbouring tile can draw, at each capture size, and of shown slots at zoom
## 1.5; and every token's shown slots inside the map area. Clouded Sight is intent_cases.gd's, the
## chips at the map area's edges map_area_tooltip_cases.gd's.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const TurnInputCases = preload("res://tests/ui/battle/input/turn_input_cases.gd")
const IntentCases = preload("res://tests/ui/battle/intents/intent_cases.gd")
const MapAreaCases = preload("res://tests/ui/battle/intents/map_area_tooltip_cases.gd")

const HINT_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/control_hint_bar.tscn")
const DETAIL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_detail_panel.tscn")
const ICON_SCENE: PackedScene = preload("res://ui/battle/intents/intent_icon.tscn")

# The Powder Keep's zoom, board tile and any chip spot, for the chip on its own; and UnitInfo's
# item slot column around its unit's centre, as unit_info.tscn places it.
const LOW_ZOOM: float = 1.5
const BOARD_TILE: float = 32.0
const CHIP_AT: Vector2 = Vector2(400.0, 300.0)
const SLOTS_FROM_CENTRE: Vector2 = Vector2(-46.0, -28.0)
const SLOTS_SIZE: Vector2 = Vector2(12.0, 38.0)

# The capture runner's sizes (tools/run_captures.sh).
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 800)]

# What a token can draw around its centre ([UnitInfo]'s children), each checked against the chips;
# the keg's own marks only on a neighbour, as a keg plans no intent.
const TOKEN_PARTS: Array[String] = [
	"BlockBadge", "BlockBanMark", "ProfileMark", "RangeTrackedIcon", "ItemSlots", "HpBar",
]
const KEG_PARTS: Array[String] = ["FuseBadge", "KegTierMark"]

# How far two rects may overlap from float rounding: half a pixel.
const TOLERANCE: float = 0.5

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

var _check: Callable
var _root: Node = null
var _intents: IntentCases = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the harness is added and input is pushed.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_intents = IntentCases.new(check, root)


## Runs every case.
func run() -> void:
	var h: TurnInputCases.Harness = _intents.harness(true)
	if h == null:
		return
	var enemy_id: String = _described_enemy(h)
	if enemy_id.is_empty():
		_check.call("intent info: M1 has an enemy with a chip", false)
		h.close()
		return
	_test_hover_only(h, enemy_id)
	_test_toggle(h, enemy_id)
	_test_keys(h, enemy_id)
	_test_stages(h, enemy_id)
	_test_rows(h)
	h.close()
	_test_hint()
	_test_badges_clear()
	_test_low_zoom_chip()
	_test_slots_in_map_area()


## The description [IntentRuleTooltip] shows for [param entry], one row per line: the name, the
## action, the song, signature and defeat rows it has, then the rule.
static func expected_text(entry: IntentViewModel.Entry) -> String:
	var lines: PackedStringArray = [entry.enemy_name, entry.action_line]
	for line: String in [entry.song_line, entry.signature_line, entry.defeat_line, entry.rule_text]:
		if not line.is_empty():
			lines.append(line)
	return "\n".join(lines)


# The cursor on an enemy narrows the lines but shows no description; its chip pointed at shows it,
# and pointing away hides it.
func _test_hover_only(h: TurnInputCases.Harness, enemy_id: String) -> void:
	var display: IntentDisplay = h.controller.intent_display
	h.controller.move_cursor(h.session.state.tile_of(enemy_id))
	var cursor_only: String = display.get_rule_text()
	var narrowed: bool = true
	for line: IntentLine in display.shown_lines():
		narrowed = narrowed and line.enemy_id == enemy_id
	display.point_at(enemy_id)
	var pointed: String = display.get_rule_text()
	display.point_at("")
	var after: String = display.get_rule_text()
	var expected: String = expected_text(display.get_model().entry_of(enemy_id))
	_check.call("intent info: the cursor narrows the lines, only a pointed chip describes", (
			cursor_only.is_empty() and narrowed and pointed == expected and after.is_empty()
	), "cursor '%s', pointed '%s', after '%s'" % [cursor_only, pointed, after])


# intent_info opens the description of the enemy under the cursor and closes it; the cursor moving
# off closes it; off an enemy it is not live and does nothing.
func _test_toggle(h: TurnInputCases.Harness, enemy_id: String) -> void:
	var c: BattleController = h.controller
	var display: IntentDisplay = c.intent_display
	var expected: String = expected_text(display.get_model().entry_of(enemy_id))
	c.move_cursor(h.session.state.tile_of(enemy_id))
	var live_on: bool = c.get_live_actions().has(&"intent_info")
	var opened: bool = c.toggle_intent_info() and display.get_rule_text() == expected
	var closed: bool = c.toggle_intent_info() and display.get_rule_text().is_empty()
	c.toggle_intent_info()
	var empty: Vector2i = _empty_tile(h.session)
	c.move_cursor(empty)
	var left: bool = display.get_rule_text().is_empty() and display.get_info_enemy().is_empty()
	var live_off: bool = not c.get_live_actions().has(&"intent_info")
	var refused: bool = not c.toggle_intent_info() and display.get_rule_text().is_empty()
	_check.call("intent info: toggles the enemy's description; leaving it closes it", (
			live_on and opened and closed and left
	), "live %s, opened %s, closed %s, left %s" % [live_on, opened, closed, left])
	_check.call("intent info: off an enemy it is hidden and does nothing", live_off and refused)


# I and RT press intent_info in IDLE: each press opens or closes; RT there holds no fast forward.
func _test_keys(h: TurnInputCases.Harness, enemy_id: String) -> void:
	var c: BattleController = h.controller
	var display: IntentDisplay = c.intent_display
	c.move_cursor(h.session.state.tile_of(enemy_id))
	_press_key(KEY_I)
	var by_key: bool = not display.get_rule_text().is_empty()
	_press_key(KEY_I)
	var key_closed: bool = display.get_rule_text().is_empty()
	_trigger(1.0)
	var by_trigger: bool = not display.get_rule_text().is_empty()
	var not_fast: bool = not h.view.is_fast_forward()
	_trigger(1.0)
	var held_once: bool = not display.get_rule_text().is_empty()
	_trigger(0.0)
	_trigger(1.0)
	_trigger(0.0)
	var trigger_closed: bool = display.get_rule_text().is_empty()
	_check.call("intent info: I and RT open and close it in IDLE, RT once per push, not fast", (
			c.get_hint_context() == &"IDLE"
			and by_key and key_closed and by_trigger and held_once and trigger_closed and not_fast
	), "I %s %s, RT %s %s %s, fast %s" % [
		by_key, key_closed, by_trigger, held_once, trigger_closed, not not_fast,
	])


# MOVE reads I; DETAIL doesn't list or read it; in PLAYBACK RT is fast forward again.
func _test_stages(h: TurnInputCases.Harness, enemy_id: String) -> void:
	var c: BattleController = h.controller
	var display: IntentDisplay = c.intent_display
	var state: CombatState = h.session.state
	var unit_id: String = TurnInputModel.acting_units(h.session, 0)[0]
	c.confirm_tile(state.tile_of(unit_id))
	c.move_cursor(state.tile_of(enemy_id))
	var in_move: bool = c.get_hint_context() == &"MOVE"
	var move_live: bool = c.get_live_actions().has(&"intent_info")
	_press_key(KEY_I)
	var move_opened: bool = not display.get_rule_text().is_empty()
	_press_key(KEY_I)
	c.step_back()
	c.move_cursor(state.tile_of(enemy_id))
	c.unit_detail_scene = DETAIL_SCENE
	c.request_unit_detail()
	var in_detail: bool = c.get_hint_context() == &"DETAIL"
	var detail_live: bool = c.get_live_actions().has(&"intent_info")
	_press_key(KEY_I)
	var detail_inert: bool = (
			display.get_rule_text().is_empty() and c.get_hint_context() == &"DETAIL"
	)
	c.step_back()
	_check.call("intent info: live and read in MOVE, not in DETAIL", (
			in_move and move_live and move_opened and in_detail and not detail_live and detail_inert
	), "move %s %s %s, detail %s %s %s" % [
		in_move, move_live, move_opened, in_detail, detail_live, detail_inert,
	])

	for acting: String in TurnInputModel.acting_units(h.session, 0):
		h.battle.submit(UnitTurnCommand.new(0, acting, UnitTurnCommand.Action.WAIT), (
				h.session.session_id
		))
	h.battle.submit(EndTurnCommand.new(0), h.session.session_id)
	h.battle.resolve_queued()
	var playing: bool = c.get_hint_context() == &"PLAYBACK"
	var playback_live: bool = c.get_live_actions().has(&"intent_info")
	_trigger(1.0)
	var fast: bool = h.view.is_fast_forward()
	_trigger(0.0)
	var let_go: bool = not h.view.is_fast_forward()
	BattleViewCases.settle(h.view)
	_check.call("intent info: in PLAYBACK it is not listed and RT holds fast forward", (
			playing and not playback_live and fast and let_go
	), "playing %s, listed %s, fast %s, let go %s" % [playing, playback_live, fast, let_go])


# Feature 19: the name heads each description and the rule ends it; no row is a turn number, a
# Block line or a pin; the number is on the line, and the chip draws no text.
func _test_rows(h: TurnInputCases.Harness) -> void:
	var display: IntentDisplay = h.controller.intent_display
	var problems: PackedStringArray = []
	var model: IntentViewModel = display.get_model()
	if model == null or model.entries.is_empty():
		_check.call("intent rows: the next turn shows intents", false)
		return
	for entry: IntentViewModel.Entry in model.entries:
		display.point_at(entry.enemy_id)
		var lines: PackedStringArray = display.get_rule_text().split("\n")
		var name: String = BattleText.name_of(h.session, entry.enemy_id)
		if lines[0] != name:
			problems.append("%s heads '%s', not '%s'" % [entry.enemy_id, lines[0], name])
		if not entry.rule_text.is_empty() and lines[lines.size() - 1] != entry.rule_text:
			problems.append("%s ends '%s', not its rule" % [entry.enemy_id, lines[-1]])
		for line: String in lines:
			if line.is_valid_int() or line.begins_with("Acts") or line.contains("Block") or (
					line.to_lower().contains("pin")
			):
				problems.append("%s has the row '%s'" % [entry.enemy_id, line])
		var icon: IntentIcon = display.icon_of(entry.enemy_id)
		if icon == null or not icon.find_children("*", "Label", true, false).is_empty():
			problems.append("%s's chip draws text" % [entry.enemy_id])
	display.point_at("")
	for line: IntentLine in display.shown_lines():
		var entry: IntentViewModel.Entry = model.entry_of(line.enemy_id)
		if line.number != entry.order + 1:
			problems.append("%s's line numbers %d" % [line.enemy_id, line.number])
	_check.call("intent rows: name first, rule last, no number, Block or pin; number on the line", (
			problems.is_empty()
	), "; ".join(problems))


# The hint bar names intent_info "Intent" and may drop it, before unit_detail, to fit.
func _test_hint() -> void:
	var bar: ControlHintBar = HINT_BAR_SCENE.instantiate()
	var label: String = bar.label_for(&"IDLE", &"intent_info")
	var order: Array[StringName] = bar.drop_order
	bar.free()
	_check.call("intent info: its hint reads \"Intent\" and can be dropped to fit", (
			label == "Intent"
			and order.has(&"intent_info")
			and order.find(&"intent_info") < order.find(&"unit_detail")
	), "'%s', drop order %s" % [label, order])


# At each capture size, every enemy's chip with its song dot, against every part a token can draw
# on its own tile (its badges and marks, every one shown) and on each of the eight around it.
func _test_badges_clear() -> void:
	var window: Window = _root as Window
	if window == null:
		_check.call("intent badges: the root is a window", false)
		return
	var old_size: Vector2i = window.size
	var areas: MapAreaCases = MapAreaCases.new(_check, _root)
	for screen: Vector2i in SIZES:
		window.size = screen
		var rig: MapAreaCases.Rig = areas.rig()
		if rig == null:
			break
		var hits: PackedStringArray = _badge_hits(rig)
		_check.call("intent badges: %dx%d, every chip clear of its and its neighbours' badges" % [
			screen.x, screen.y,
		], hits.size() == 1 and hits[0].begins_with("checked"), "; ".join(hits))
		rig.close()
	window.size = old_size


# At the Powder Keep's zoom (1.5), a chip with the tokens' item slots shown passes its tile's
# centre to clear a right-hand neighbour's slot column, sung or not, and stays in its own tile;
# with them hidden it keeps its floor at its tile's centre.
func _test_low_zoom_chip() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	_root.add_child(layer)
	var icon: IntentIcon = ICON_SCENE.instantiate()
	layer.add_child(icon)
	var entry: IntentViewModel.Entry = IntentViewModel.Entry.new()
	entry.enemy_id = "e1"
	var canvas: Transform2D = Transform2D.IDENTITY.scaled(Vector2(LOW_ZOOM, LOW_ZOOM))
	var half: float = BOARD_TILE * LOW_ZOOM * 0.5
	var problems: PackedStringArray = []
	for song: String in ["", "War Song"]:
		entry.buff_name = song
		icon.show_entry(entry, CHIP_AT, false, BOARD_TILE)
		var anchor: Vector2 = icon.get_global_transform_with_canvas().origin
		var slots: Rect2 = Rect2(anchor + SLOTS_FROM_CENTRE + Vector2(half * 2.0, 0.0), SLOTS_SIZE)
		icon.place(canvas, Rect2(), true)
		var shown: Rect2 = icon.get_reach_rect().grow(-TOLERANCE)
		if shown.intersects(slots) or shown.position.x < anchor.x - half:
			problems.append("'%s' slots shown: chip %s, slots %s" % [song, shown, slots])
		icon.place(canvas, Rect2(), false)
		var hidden_left: float = icon.get_reach_rect().position.x
		if not is_equal_approx(hidden_left, anchor.x):
			problems.append("'%s' slots hidden: chip left %.1f, centre %.1f" % [
				song, hidden_left, anchor.x,
			])
	layer.free()
	_check.call("intent chips: at zoom 1.5 clear of a neighbour's shown slots, in their tile", (
			problems.is_empty()
	), "; ".join(problems))


# At each capture size, with the tokens' item slots shown, every token's slot column lies inside
# the map area, the top-left token's at the map's left edge included.
func _test_slots_in_map_area() -> void:
	var window: Window = _root as Window
	if window == null:
		_check.call("item slots: the root is a window", false)
		return
	var old_size: Vector2i = window.size
	var areas: MapAreaCases = MapAreaCases.new(_check, _root)
	for screen: Vector2i in SIZES:
		window.size = screen
		var rig: MapAreaCases.Rig = areas.rig()
		if rig == null:
			break
		var layer: UnitInfoLayer = rig.view.get_info_layer()
		layer.set_items_shown(true)
		BattleViewCases.settle(rig.view)
		var area: Rect2 = rig.hud.get_map_area().get_global_rect().grow(TOLERANCE)
		var outside: PackedStringArray = []
		var checked: int = 0
		for unit_id: String in rig.view.get_session().state.unit_ids():
			var info: UnitInfo = layer.info_of(unit_id)
			if info == null or not info.visible:
				continue
			checked += 1
			var slots: Rect2 = info.get_item_slots().get_global_rect()
			if not area.encloses(slots):
				outside.append("%s %s" % [unit_id, slots])
		_check.call("item slots: %dx%d, every token's slots inside the map area" % [
			screen.x, screen.y,
		], checked > 0 and outside.is_empty(), "%d checked; area %s; %s" % [
			checked, area, "; ".join(outside),
		])
		rig.close()
	window.size = old_size


# Shows the session's intents, every enemy singing, every token's badges and marks, then each
# overlap of a chip with a part of a token on its tile or around it; ends with "checked N".
func _badge_hits(rig: MapAreaCases.Rig) -> PackedStringArray:
	var session: CombatSession = rig.view.get_session()
	var hits: PackedStringArray = []
	# The swap window shows none; the turn's would be these.
	var intents: Intents = session.intents
	if intents == null:
		intents = Intents.compute(session, EffectCatalog.index())
	var model: IntentViewModel = IntentViewModel.build(session, intents, false)
	for entry: IntentViewModel.Entry in model.entries:
		entry.buff_name = "War Song"
	rig.display.show_intents(model, rig.view.tile_to_position)
	var layer: UnitInfoLayer = rig.view.get_info_layer()
	var to_screen: Transform2D = rig.view.get_global_transform_with_canvas()
	var step: Vector2 = to_screen.basis_xform(
			rig.view.tile_to_position(Vector2i(1, 1)) - rig.view.tile_to_position(Vector2i.ZERO)
	)
	var checked: int = 0
	for entry: IntentViewModel.Entry in model.entries:
		var icon: IntentIcon = rig.display.icon_of(entry.enemy_id)
		var info: UnitInfo = layer.info_of(entry.enemy_id)
		if icon == null or info == null:
			hits.append("%s has no chip or token" % [entry.enemy_id])
			continue
		var chip: Rect2 = icon.get_reach_rect().grow(-TOLERANCE)
		var centre: Vector2 = to_screen * rig.view.tile_to_position(entry.enemy_tile)
		var parts: Dictionary[String, Rect2] = _token_parts(info, centre)
		for dy: int in [-1, 0, 1]:
			for dx: int in [-1, 0, 1]:
				var offset: Vector2 = Vector2(step.x * dx, step.y * dy)
				for part: String in parts:
					if dx == 0 and dy == 0 and part in KEG_PARTS:
						continue
					checked += 1
					var rect: Rect2 = parts[part]
					rect.position += offset
					if rect.has_area() and chip.intersects(rect):
						hits.append("%s's chip %s meets the %s at (%d, %d), %s" % [
							entry.enemy_id, chip, part, dx, dy, rect,
						])
	hits.append("checked %d" % [checked])
	return hits


# Each part info draws, every badge and mark shown, as a rect on the screen relative to centre,
# the token's centre there: the badge column's badges one by one, and TOKEN_PARTS and KEG_PARTS.
func _token_parts(info: UnitInfo, centre: Vector2) -> Dictionary[String, Rect2]:
	var parts: Dictionary[String, Rect2] = {}
	var column: VBoxContainer = info.get_badge_column()
	for badge: Node in column.get_children():
		(badge as Control).visible = true
	column.notification(Container.NOTIFICATION_SORT_CHILDREN)
	column.reset_size()
	column.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for badge: Node in column.get_children():
		parts["badge column's " + String(badge.name)] = _relative(badge as Control, info, centre)
	for part: String in TOKEN_PARTS + KEG_PARTS:
		var control: Control = info.get_node_or_null(NodePath(part)) as Control
		if control != null:
			control.visible = true
			parts[part] = _relative(control, info, centre)
	return parts


# control's rect on the screen, moved from info's own place to centre, so a neighbour's is the
# same rect stepped by a tile.
static func _relative(control: Control, info: UnitInfo, centre: Vector2) -> Rect2:
	var rect: Rect2 = control.get_global_rect()
	var origin: Vector2 = info.get_global_transform_with_canvas().origin
	rect.position += centre - origin
	return rect


# The first enemy, in plan order, with a chip showing.
func _described_enemy(h: TurnInputCases.Harness) -> String:
	var display: IntentDisplay = h.controller.intent_display
	if h.session.intents == null:
		return ""
	for intent: EnemyIntent in h.session.intents.enemies:
		if display.icon_of(intent.unit_id) != null:
			return intent.unit_id
	return ""


# A tile on the map with no unit on it.
func _empty_tile(session: CombatSession) -> Vector2i:
	var rect: Rect2i = session.layout.get_rect()
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var tile: Vector2i = Vector2i(x, y)
			if session.state.occupant_at(tile).is_empty():
				return tile
	return CombatFact.NO_TILE


# A press and release of key, by its physical position, as the input map binds it.
func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.pressed = is_down
		_root.get_viewport().push_input(event, true)


# RT pushed to value, as a pad's trigger reports it.
func _trigger(value: float) -> void:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_TRIGGER_RIGHT
	event.axis_value = value
	_root.get_viewport().push_input(event, true)
