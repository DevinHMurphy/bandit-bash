# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     map_area_tooltip_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The intent chips and description kept inside the board's map area for the ui/board suite
## (BUG-063, BUG-106): the M1 battle on the board with its [IntentDisplay], framed in the HUD's map
## area as the gameplay scene frames it, at each capture size (1280x720, 1920x1080, 1280x800). An
## enemy staged on a tile at each of the map's four edges and four corners, singing, with a long
## description, its chip pointed at: its chip sits in its tile's top-right corner, chip and song
## dot inside [member BattleView.map_area], and its description inside it too, so the HUD's
## columns never cover them: above the enemy where there is room, below it on the top row. No
## autoload is named or needed.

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

# The staged enemy's song and rule.
const SONG: String = "War Song"
const RULE: String = "Heals the most wounded ally"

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
	var text: String = _long_text(session, enemy)
	var area: Rect2 = rig.hud.get_map_area().get_global_rect()
	var chips_out: PackedStringArray = []
	var outside: PackedStringArray = []
	var wrong_side: PackedStringArray = []
	var tiles: Dictionary[String, Vector2i] = _edge_tiles(session.layout.get_rect())
	for place: String in tiles:
		var tile: Vector2i = tiles[place]
		rig.display.show_intents(_model(session, enemy, tile), rig.view.tile_to_position)
		rig.display.point_at(enemy)
		settle(rig.tooltip)
		var anchor: Vector2 = rig.view.get_global_transform_with_canvas() * (
				rig.view.tile_to_position(tile)
		)
		var icon: IntentIcon = rig.display.icon_of(enemy)
		var reach: Rect2 = Rect2() if icon == null else icon.get_reach_rect()
		var chip: Rect2 = Rect2() if icon == null else icon.get_canvas_rect()
		var half: Vector2 = rig.view.get_global_transform_with_canvas().get_scale() * 16.0
		var tile_rect: Rect2 = Rect2(anchor - half, half * 2.0)
		if icon == null or not icon.has_song_mark() or not area.grow(TOLERANCE).encloses(reach):
			chips_out.append("%s tile %s: chip and dot %s, map area %s" % [
				place, tile, reach, area,
			])
		elif not tile_rect.grow(TOLERANCE).encloses(chip) or chip.end.x < anchor.x:
			chips_out.append("%s tile %s: chip %s, tile %s" % [place, tile, chip, tile_rect])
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
	_check.call("map area chips: %s, chip and song dot in the tile's corner, in the map area" % [
		tag,
	], chips_out.is_empty(), "; ".join(chips_out))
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


# One acting enemy, enemy, staged on tile with no line: singing, with an advance, a defeat row
# naming the player's units and a rule, taller and wider than most real descriptions.
static func _model(session: CombatSession, enemy: String, tile: Vector2i) -> IntentViewModel:
	var players: PackedStringArray = session.state.units_of(PLAYER)
	var entry: IntentViewModel.Entry = IntentViewModel.Entry.new()
	entry.enemy_id = enemy
	entry.enemy_name = BattleText.name_of(session, enemy)
	entry.kind = EnemyIntent.Kind.ADVANCE
	entry.action_line = IntentViewModel.ADVANCE_LINE % [BattleText.name_of(session, players[0])]
	entry.buff_name = SONG
	entry.song_line = IntentViewModel.SONG_LINE % [SONG]
	entry.defeat_line = IntentViewModel.DEFEAT_LINE % [", ".join(_names(session, players))]
	entry.rule_text = RULE
	entry.enemy_tile = tile
	var model: IntentViewModel = IntentViewModel.new()
	model.entries.append(entry)
	return model


# The description _model's entry shows, one row per line.
static func _long_text(session: CombatSession, enemy: String) -> String:
	var entry: IntentViewModel.Entry = _model(session, enemy, Vector2i.ZERO).entries[0]
	return "\n".join(PackedStringArray([
		entry.enemy_name, entry.action_line, entry.song_line, entry.defeat_line, entry.rule_text,
	]))


static func _names(session: CombatSession, ids: PackedStringArray) -> PackedStringArray:
	var names: PackedStringArray = []
	for id: String in ids:
		names.append(BattleText.name_of(session, id))
	return names


## [param tooltip]'s wrapped rows refit, done now as frames would: each refits its height to its
## width, the panel sorts and shrinks to them, and its resize places the tooltip again.
static func settle(tooltip: IntentRuleTooltip) -> void:
	var tip: Control = tooltip.get_tip()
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
	var tip: Control = tooltip.get_tip()
	var placed: Transform2D = tip.get_global_transform_with_canvas()
	return Rect2(placed.origin, tip.size * placed.get_scale())


## The M1 battle on a board with the intent display, framed in the HUD's map area at the root's
## size, settled; null, reported, when it can't begin. The caller closes it.
func rig() -> Rig:
	if _map == null:
		_map = load(M1_DEFINITION) as CombatMapDefinition
	if _map == null:
		_check.call("map area tooltip: the M1 map loads", false, M1_DEFINITION)
		return null
	return _rig()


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
	## The display's description.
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
