# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     map_area_tooltip_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends RefCounted
## The enemy hover tooltip kept inside the board's map area for the ui/board suite (BUG-063): the
## M1 battle on the board with its [IntentDisplay], framed in the HUD's map area as the gameplay
## scene frames it, at each capture size (1280x720, 1920x1080, 1280x800). An enemy hovered on a
## tile at each of the map's four edges and four corners, with a long two-line text, shows its
## tooltip inside [member BattleView.map_area], so the HUD's columns never cover it: above the
## enemy where there is room, below it on the top row. The display's own model is staged at each
## tile. No autoload is named or needed.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/battle/hud/battle_hud.tscn")
const DISPLAY_SCENE: PackedScene = preload("res://ui/battle/intents/intent_display.tscn")

# The capture runner's sizes (tools/run_captures.sh).
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 800)]

# turn_input_cases.gd's seed: no case compares golden numbers.
const SEED: int = 0x0C0FFEE

# Layout passes until the tip's height settles to its wrapped text.
const LAYOUT_PASSES: int = 4

# How far past the map area a clamped edge may land from float rounding: half a pixel.
const TOLERANCE: float = 0.5

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null
var _map: CombatMapDefinition = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, which is resized and where the board and HUD are added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root as Window
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_map = load(M1_DEFINITION) as CombatMapDefinition
	_check.call("map area tooltip: the M1 map loads and the root is a window", (
			_map != null and _root != null
	), M1_DEFINITION)
	if _map == null or _root == null:
		return
	var old_size: Vector2i = _root.size
	for screen: Vector2i in SIZES:
		_root.size = screen
		_test_edges(screen)
	_root.size = old_size


# The board framed at screen: an enemy staged on each edge and corner tile in turn, hovered; each
# tooltip must lie inside the map area, on the right side of its enemy.
func _test_edges(screen: Vector2i) -> void:
	var tag: String = "%dx%d" % [screen.x, screen.y]
	var rig: Rig = _rig()
	if rig == null:
		return
	var session: CombatSession = rig.view.get_session()
	var enemy: String = session.state.units_of(ENEMY)[0]
	var text: String = _long_text(session)
	var area: Rect2 = rig.hud.get_map_area().get_global_rect()
	var outside: PackedStringArray = []
	var wrong_side: PackedStringArray = []
	var tiles: Dictionary[String, Vector2i] = _edge_tiles(session.layout.get_rect())
	for place: String in tiles:
		var tile: Vector2i = tiles[place]
		rig.display.show_intents(_model(enemy, tile, text), rig.view.tile_to_position)
		rig.display.set_hovered(enemy)
		_settle(rig.tooltip)
		var anchor: Vector2 = rig.view.get_global_transform_with_canvas() * (
				rig.view.tile_to_position(tile)
		)
		var shown: Rect2 = _shown_rect(rig.tooltip)
		var label: String = "%s tile %s at %s: tip %s, map area %s" % [
			place, tile, anchor, shown, area,
		]
		if rig.display.get_rule_text() != text or not shown.has_area():
			outside.append("%s: not shown" % [label])
		elif not area.grow(TOLERANCE).encloses(shown):
			outside.append(label)
		var is_top: bool = place.begins_with("top")
		var is_above: bool = shown.end.y <= anchor.y + TOLERANCE
		var is_below: bool = shown.position.y >= anchor.y - TOLERANCE
		if (is_top and not is_below) or (not is_top and not is_above):
			wrong_side.append(label)
	_check.call("map area tooltip: %s, inside the map area at every edge and corner" % [tag], (
			outside.is_empty() and area.has_area()
	), "; ".join(outside))
	_check.call("map area tooltip: %s, above the enemy with room, below it on the top row" % [
		tag,
	], wrong_side.is_empty(), "; ".join(wrong_side))
	rig.close()


# The middle tile of each of rect's four edges and its four corners, by name.
static func _edge_tiles(rect: Rect2i) -> Dictionary[String, Vector2i]:
	var last: Vector2i = rect.end - Vector2i.ONE
	var middle: Vector2i = rect.position + Vector2i(rect.size.x >> 1, rect.size.y >> 1)
	var tiles: Dictionary[String, Vector2i] = {
		"top": Vector2i(middle.x, rect.position.y),
		"bottom": Vector2i(middle.x, last.y),
		"left": Vector2i(rect.position.x, middle.y),
		"right": Vector2i(last.x, middle.y),
		"top left": rect.position,
		"top right": Vector2i(last.x, rect.position.y),
		"bottom left": Vector2i(rect.position.x, last.y),
		"bottom right": last,
	}
	return tiles


# One acting enemy, enemy, staged on tile with text and no line.
static func _model(enemy: String, tile: Vector2i, text: String) -> IntentViewModel:
	var entry: IntentViewModel.Entry = IntentViewModel.Entry.new()
	entry.enemy_id = enemy
	entry.kind = EnemyIntent.Kind.ADVANCE
	entry.action_text = text
	entry.enemy_tile = tile
	var model: IntentViewModel = IntentViewModel.new()
	model.entries.append(entry)
	return model


# An advance and a defeat line naming the player's units, wider than most real hover texts.
static func _long_text(session: CombatSession) -> String:
	var players: PackedStringArray = session.state.units_of(PLAYER)
	var lines: PackedStringArray = [
		IntentViewModel.ADVANCE_LINE % [BattleText.name_of(session, players[0])],
		IntentViewModel.DEFEAT_LINE % [", ".join(_names(session, players))],
	]
	return "\n".join(lines)


static func _names(session: CombatSession, ids: PackedStringArray) -> PackedStringArray:
	var names: PackedStringArray = []
	for id: String in ids:
		names.append(BattleText.name_of(session, id))
	return names


# The wrapped text's refit, done now as frames would: each line refits its height to its width,
# the panel sorts and shrinks to them, and its resize places the tooltip again.
static func _settle(tooltip: IntentRuleTooltip) -> void:
	var tip: GameTooltip = tooltip.get_tip()
	for _pass: int in LAYOUT_PASSES:
		for type: String in ["Label", "RichTextLabel"]:
			for node: Node in tip.find_children("*", type, true, false):
				(node as Control).update_minimum_size()
		for node: Node in tip.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)
		tip.notification(Container.NOTIFICATION_SORT_CHILDREN)
		tip.reset_size()


# The tooltip's panel in the root's canvas space, where the map area's rect is measured.
static func _shown_rect(tooltip: IntentRuleTooltip) -> Rect2:
	var tip: GameTooltip = tooltip.get_tip()
	var placed: Transform2D = tip.get_global_transform_with_canvas()
	return Rect2(placed.origin, tip.size * placed.get_scale())


# The M1 battle on a board with the intent display, framed in the HUD's map area, settled, its
# camera's scroll applied.
func _rig() -> Rig:
	var rig: Rig = Rig.new()
	rig.run = CampaignSession.new(CampaignData.Mode.SOLO, SEED, PackedInt32Array([0]))
	var battle: CombatEncounter = BattleViewCases.begin_m1(_catalog, _map, rig.run)
	if battle == null:
		_check.call("map area tooltip: the M1 battle begins", false, "begin_battle gave no battle")
		rig.run.close()
		return null
	rig.view = VIEW_SCENE.instantiate()
	_root.add_child(rig.view)
	rig.display = DISPLAY_SCENE.instantiate()
	rig.view.add_child(rig.display)
	rig.tooltip = rig.display.get_node(^"%RuleTooltip") as IntentRuleTooltip
	rig.layer = CanvasLayer.new()
	_root.add_child(rig.layer)
	rig.hud = HUD_SCENE.instantiate()
	rig.layer.add_child(rig.hud)
	rig.view.map_area = rig.hud.get_map_area()
	rig.view.bind(battle.get_session(0))
	BattleViewCases.settle(rig.view)
	var camera: Camera2D = _root.get_camera_2d()
	if camera != null:
		camera.force_update_scroll()
	return rig


## The board, its intent display and the HUD.
class Rig:
	extends RefCounted

	## The run that holds the battle.
	var run: CampaignSession = null
	## The board.
	var view: BattleView = null
	## The intent display on the board.
	var display: IntentDisplay = null
	## The display's hover tooltip.
	var tooltip: IntentRuleTooltip = null
	## The layer the HUD is on.
	var layer: CanvasLayer = null
	## The HUD, whose map area frames the board.
	var hud: BattleHud = null

	## Frees the nodes and closes the run.
	func close() -> void:
		layer.free()
		view.free()
		run.close()
