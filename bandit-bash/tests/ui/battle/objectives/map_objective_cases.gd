# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     map_objective_cases.gd
# Author:
# Created:  December 5, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The objective on the board and the panels for the ui/display suite (CTileOverlays,
## CObjectives): each tile mark's kind, icon and chip (seize, defend, defend with an enemy on it,
## open point with its wave's turn, closed point), its icon moving into the badge column of a unit
## on it; a point closed each of three ways (its last wave, the darkness's arrival, a Rout win's
## cancel); the Terrain card's name, the mark's hint above the capsules, its split armor and
## occupant; and on the six real objectives' maps, the objective panel's lines with their
## real values, the leader's or boss's marks, and Find's targets. No autoload is named or needed.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const ObjectiveCases = preload("res://tests/map/objective_cases.gd")
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const FindCases = preload("res://tests/ui/battle/input/find_cases.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/battle/hud/battle_hud.tscn")
const TERRAIN_CARD_SCENE: PackedScene = preload("res://ui/battle/board/terrain_card.tscn")

# Any fixed seed: no case compares golden numbers.
const SEED: int = 0x0B1EC7

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const OPEN: ObjectiveTileMark.Kind = ObjectiveTileMark.Kind.POINT_OPEN
const CLOSED: ObjectiveTileMark.Kind = ObjectiveTileMark.Kind.POINT_CLOSED

# Each real map with its floor and the objective panel it shows on turn 1 (CObjectives), the
# details as "Name: its lines", joined by " || "; %d is the enemies on the map, %s the marked
# enemy's name where the pack drawn for the seed picks it.
const REAL_MAPS: Array[Array] = [
	[
		"res://maps/standard/bandit_camp.tres", 1,
		"LeaderObjective: Marked left: 1 of 1 | %s",
	],
	["res://maps/standard/crossroads.tres", 1, "RoutObjective: Enemies left: %d"],
	[
		"res://maps/key/gatehouse.tres", 12,
		"SeizeObjective: Seize tiles: 1, marked on the map"
		+ " || ReinforcementStatus: Reinforcements: end of turn 3",
	],
	[
		"res://maps/key/hilltop.tres", 12,
		"SurviveObjective: Turns left: 6 of 6"
		+ " || ReinforcementStatus: Reinforcements: end of turn 2",
	],
	[
		"res://maps/key/village.tres", 12,
		"DefendObjective: Turns left: 6 of 6"
		+ " || ReinforcementStatus: Reinforcements: end of turn 2",
	],
	[
		"res://maps/boss/powder_keep.tres", 18,
		"LeaderObjective: Marked left: 1 of 1 | Stalwart Powder Baron",
	],
]

# The Stalwart Powder Baron's HP on turn 1, full.
const BOSS_HP: int = 31

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the HUD and board are added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_test_tile_marks()
	_test_closing()
	_test_tile_panel()
	for entry: Array in REAL_MAPS:
		var path: String = entry[0]
		var floor_number: int = entry[1]
		var expected: String = entry[2]
		_test_real_map(path, floor_number, expected)
	_test_mini_boss()


# On the M1 board, a fixture objective's tiles: each mark's kind and colour, its icon drawn but
# where a unit stands, the open point's "Turn 3" chip and the closed one's "Closed", and a unit on
# a seize tile carrying the flag in its badge column.
func _test_tile_marks() -> void:
	var board: BattleViewCases.Board = _board("tile marks: the M1 battle begins")
	if board == null:
		return
	var unit_id: String = board.session.state.units_of(PLAYER)[0]
	var unit_tile: Vector2i = board.session.state.tile_of(unit_id)
	var free_tiles: Array[Vector2i] = _free_tiles(board.session, 5)
	var view: HudViewModel.ObjectiveView = HudViewModel.ObjectiveView.new()
	view.objective = CombatMapDefinition.Objective.SEIZE
	view.seize_tiles = [free_tiles[0], unit_tile]
	view.defend_tiles = [free_tiles[1], free_tiles[2]]
	view.taken_defend_tiles = [free_tiles[2]]
	view.points = [_point(free_tiles[3], 2, 3), _point(free_tiles[4], 0, -1)]
	board.view.show_objective(view)
	var marks: ObjectiveTileMarks = board.view.get_tile_marks()
	var kinds: Array = []
	for mark: ObjectiveTileMark in marks.shown_marks():
		kinds.append(mark.kind)
	var chips: PackedStringArray = []
	for chip: ObjectiveChip in board.view.get_chip_layer().get_chips():
		chips.append("%s %s" % [chip.text, chip.theme_type_variation])
	var badge: BadgeGlyph = board.view.token_of(unit_id).info.get_objective_badge()
	_check.call("tile marks: each objective tile has its kind, icon and chip", (
			kinds == [
				ObjectiveTileMark.Kind.SEIZE, ObjectiveTileMark.Kind.SEIZE,
				ObjectiveTileMark.Kind.DEFEND, ObjectiveTileMark.Kind.DEFEND_TAKEN,
				ObjectiveTileMark.Kind.POINT_OPEN, ObjectiveTileMark.Kind.POINT_CLOSED,
			]
			and chips == PackedStringArray([
				"Turn 3 %s" % [ObjectiveChip.WAVE_TYPE],
				"Closed %s" % [ObjectiveChip.CLOSED_TYPE],
			])
			and marks.is_icon_shown(free_tiles[0])
			and marks.mark_on(free_tiles[2]).color() == UiTokens.combat_color(
					UiTokens.TILE_DEFEND_DANGER
			)
			and marks.mark_on(free_tiles[4]).is_struck()
	), "kinds %s, chips %s" % [kinds, chips])
	_check.call("tile marks: a unit on an objective tile carries its icon in its badge column", (
			not marks.is_icon_shown(unit_tile)
			and badge.is_shown()
			and badge.glyph == ObjectiveTileMark.GLYPHS[ObjectiveTileMark.Kind.SEIZE]
	), "icon %s, badge %s %s" % [marks.is_icon_shown(unit_tile), badge.is_shown(), badge.glyph])
	board.view.show_objective(null)
	_check.call("tile marks: no objective clears the marks, the chips and the badge", (
			marks.shown_marks().is_empty()
			and board.view.get_chip_layer().get_chips().is_empty()
			and not badge.is_shown()
	), "")
	board.close()


# A point with waves to come is open; it reads closed after its last wave, once the darkness has
# arrived, and after a Rout win cancels the waves: struck, "Closed" on its chip and the panel.
func _test_closing() -> void:
	var results: PackedStringArray = []
	for way: String in ["open", "last wave", "darkness", "rout win"]:
		var world: ObjectiveCases.ObjectiveWorld = ObjectiveCases.ObjectiveWorld.new(
				CombatMapDefinition.Objective.ROUT, 0,
				[[MapLayout.MarkerKind.REINFORCEMENT_POINT, Vector2i(5, 3)]]
		)
		world.set_waves({"0": [{"turn": 2}]})
		world.add_unit("p1", PLAYER, Vector2i(0, 0))
		world.add_unit("e1", ENEMY, Vector2i(5, 0))
		world.session.open_battle()
		var state: CombatState = world.state()
		match way:
			"last wave":
				var point: MapState.PointState = state.map.points[0]
				point.sent = point.waves.size()
			"darkness":
				state.map.has_darkness_arrived = true
			"rout win":
				Reinforcements.cancel(state)
		var mark: ObjectiveTileMark = ObjectiveTileMark.mark_at(
				HudViewModel.objective_view(world.session), Vector2i(5, 3)
		)
		results.append("%s: %s %s %s %s" % [
			way, ObjectiveTileMark.Kind.find_key(mark.kind), mark.chip_text(), mark.hint(),
			mark.is_struck(),
		])
	_check.call("closed points: closed after the last wave, the darkness and a Rout win", (
			results == PackedStringArray([
				"open: POINT_OPEN Turn 2 %s false" % [ObjectiveTileMark.HINTS[OPEN] % [2]],
				"last wave: POINT_CLOSED Closed %s true" % [ObjectiveTileMark.HINTS[CLOSED]],
				"darkness: POINT_CLOSED Closed %s true" % [ObjectiveTileMark.HINTS[CLOSED]],
				"rout win: POINT_CLOSED Closed %s true" % [ObjectiveTileMark.HINTS[CLOSED]],
			])
	), " / ".join(results))


# The Terrain card: the terrain's name as its heading with the mark's icon after it; on an
# objective tile the mark's hint above the capsules; split armor as two capsules; the occupant;
# nothing of the objective on a plain tile. Then a real seize tile's view through HudViewModel.
func _test_tile_panel() -> void:
	var panel: TerrainCard = TERRAIN_CARD_SCENE.instantiate()
	_root.add_child(panel)
	var tile: HudViewModel.TileView = HudViewModel.TileView.new()
	tile.is_on_map = true
	tile.terrain_name = "Fort"
	tile.avoid = 20
	tile.defense = 2
	tile.resistance = 0
	tile.occupant_id = "e1"
	tile.occupant_name = "Stonelet"
	tile.occupant_side = ENEMY
	tile.objective_mark = ObjectiveTileMark.new()
	tile.objective_mark.kind = ObjectiveTileMark.Kind.DEFEND_TAKEN
	panel.show_tile(tile)
	var texts: PackedStringArray = panel.get_texts()
	var capsules: PackedStringArray = panel.get_capsule_texts()
	var hint: String = panel.get_hint_text()
	var hint_type: StringName = panel.get_hint_type()
	var marked: bool = panel.is_mark_shown()
	var box: Node = panel.find_child("HintBox", true, false)
	var row: Node = panel.find_child("Capsules", true, false)
	var ordered: bool = box != null and row != null and box.get_index() < row.get_index()
	tile.objective_mark = null
	panel.show_tile(tile)
	var plain: String = panel.get_hint_text()
	_check.call("terrain card: name, the mark's hint above the capsules, Armor alone, occupant", (
			texts == PackedStringArray(["Fort", "Stonelet"])
			and capsules == PackedStringArray(["Avoid +20", "Armor +2"])
			and hint == ObjectiveTileMark.HINTS[ObjectiveTileMark.Kind.DEFEND_TAKEN]
			and hint_type == &"TerrainHintDanger"
			and marked
			and ordered
			and plain.is_empty()
			and not panel.is_mark_shown()
	), "%s / %s / '%s' %s / ordered %s / plain '%s'" % [
		texts, capsules, hint, hint_type, ordered, plain,
	])

	var world: ObjectiveCases.ObjectiveWorld = ObjectiveCases.ObjectiveWorld.new(
			CombatMapDefinition.Objective.SEIZE, 0, [[MapLayout.MarkerKind.SEIZE, Vector2i(2, 0)]]
	)
	world.add_unit("p1", PLAYER, Vector2i(0, 0))
	world.add_unit("e1", ENEMY, Vector2i(5, 3))
	world.session.open_battle()
	panel.show_tile(HudViewModel.tile_view(world.session, Vector2i(2, 0)))
	var seize: String = panel.get_hint_text()
	_check.call("terrain card: a seize tile's view carries its mark's hint", (
			seize == "End a unit's turn here to win."
			and panel.get_hint_type() == &"TerrainHintSeize"
	), seize)
	panel.free()


# One real map on turn 1: its objective panel's lines with their real values and no curly
# apostrophe; a leader or boss map's marked enemy outlined in its style with its crown; Find's
# targets the map's marked tiles.
func _test_real_map(path: String, floor_number: int, expected: String) -> void:
	var map: CombatMapDefinition = load(path) as CombatMapDefinition
	var label: String = "real map %s" % [path.get_file().get_basename()]
	if map == null:
		_check.call(label + ": the definition loads", false, path)
		return
	var rig: Rig = _rig(map, floor_number, label)
	if rig == null:
		return
	var shown: String = _shown(rig.hud)
	var view: HudViewModel.ObjectiveView = rig.hud.get_objective().get_view()
	var want: String = expected
	if expected.contains("%d"):
		want = expected % [rig.session.state.units_of(ENEMY).size()]
	elif expected.contains("%s"):
		var names: PackedStringArray = view.marked_left_names
		want = expected % [names[0] if names.size() == 1 and not names[0].is_empty() else "?"]
	var has_curly: bool = shown.contains("’")
	_check.call("%s: the objective panel's lines" % [label], (
			shown == want and not has_curly
	), "%s; want %s" % [shown, want])
	if view.objective in [
		CombatMapDefinition.Objective.DEFEAT_LEADER, CombatMapDefinition.Objective.DEFEAT_BOSS,
	]:
		_check_marked(rig, view, label)
	var targets: Array[Vector2i] = ObjectiveFinder.targets(rig.session)
	var finds: bool = (
			not targets.is_empty() if view.objective in [
				CombatMapDefinition.Objective.DEFEAT_LEADER,
				CombatMapDefinition.Objective.DEFEAT_BOSS, CombatMapDefinition.Objective.SEIZE,
				CombatMapDefinition.Objective.DEFEND,
			] else targets.is_empty()
	)
	_check.call("%s: Find has somewhere to go only where the objective marks a tile" % [label], (
			finds
	), str(targets))
	rig.close()


# Hall, a key map's Defeat the Boss: one marked mini-boss with the reinforcement line under it,
# on the leader slot in the leader's style.
func _test_mini_boss() -> void:
	var map: CombatMapDefinition = load("res://maps/key/hall.tres") as CombatMapDefinition
	var rig: Rig = _rig(map, 12, "real map hall")
	if rig == null:
		return
	var shown: String = _shown(rig.hud)
	_check.call("real map hall: one marked enemy and the reinforcement line", (
			shown.begins_with("LeaderObjective: Marked left: 1 of 1 | ")
			and shown.contains(" || ReinforcementStatus: Reinforcements: end of turn ")
	), shown)
	_check_marked(rig, rig.hud.get_objective().get_view(), "real map hall")
	rig.close()


# The one marked enemy: outlined in the boss's style on a boss map, the leader's elsewhere, with
# its crown on the matching fill; an elite one shows its mark beside the crown.
func _check_marked(rig: Rig, view: HudViewModel.ObjectiveView, label: String) -> void:
	var is_boss_map: bool = view.combat_type == CombatMapDefinition.CombatType.BOSS
	var style: LeaderMark.Style = LeaderMark.Style.BOSS if is_boss_map else LeaderMark.Style.LEADER
	var fill: StringName = UiTokens.TILE_BOSS_BADGE if is_boss_map else UiTokens.TILE_LEADER_BADGE
	var problems: PackedStringArray = []
	if view.marked_left_ids.size() != 1:
		problems.append("%d marked" % [view.marked_left_ids.size()])
	for unit_id: String in view.marked_left_ids:
		var token: UnitToken = rig.view.token_of(unit_id)
		var mark: LeaderMark = null
		for child: Node in token.get_children():
			if child is LeaderMark:
				mark = child
		var crown: BadgeGlyph = token.info.get_leader_badge()
		if mark == null or mark.style != style:
			problems.append("%s outline %s" % [unit_id, mark])
		if not crown.is_shown() or crown.drawn_fill() != UiTokens.combat_color(fill):
			problems.append("%s crown %s %s" % [unit_id, crown.is_shown(), crown.drawn_fill()])
		if token.is_elite and not token.info.get_elite_mark().is_shown():
			problems.append("%s elite mark hidden" % [unit_id])
		if is_boss_map and (token.hp != BOSS_HP or token.max_hp != BOSS_HP):
			problems.append("%s HP %d/%d" % [unit_id, token.hp, token.max_hp])
	_check.call("%s: one marked enemy, outlined and crowned in the %s style" % [
		label, "boss" if is_boss_map else "leader",
	], problems.is_empty(), "; ".join(problems))


# --- Fixtures --------------------------------------------------------------------------------


# The M1 battle on a bound board, settled; null, with the case failed, when it can't begin.
func _board(case_name: String) -> BattleViewCases.Board:
	var map: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	var run_session: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SEED, PackedInt32Array([0])
	)
	var battle: CombatEncounter = BattleViewCases.begin_m1(_catalog, map, run_session)
	if battle == null:
		_check.call(case_name, false, "begin_battle gave no battle")
		run_session.close()
		return null
	var board: BattleViewCases.Board = BattleViewCases.Board.new()
	board.run = run_session
	board.battle = battle
	board.session = battle.get_session(0)
	board.view = VIEW_SCENE.instantiate()
	_root.add_child(board.view)
	board.view.bind(board.session)
	BattleViewCases.settle(board.view)
	return board


# A real map's battle with a board and a HUD bound to both; null, with the case failed, when it
# can't begin.
func _rig(map: CombatMapDefinition, floor_number: int, label: String) -> Rig:
	var rig: Rig = Rig.new()
	rig.run = CampaignSession.new(CampaignData.Mode.SOLO, SEED, PackedInt32Array([0]))
	var battle: CombatEncounter = FindCases.begin_on(_catalog, map, rig.run, floor_number)
	if battle == null:
		_check.call(label + ": the battle begins", false, "begin_battle gave no battle")
		rig.run.close()
		return null
	rig.session = battle.get_session(0)
	rig.view = VIEW_SCENE.instantiate()
	_root.add_child(rig.view)
	rig.view.bind(rig.session)
	rig.layer = CanvasLayer.new()
	_root.add_child(rig.layer)
	rig.hud = HUD_SCENE.instantiate()
	rig.layer.add_child(rig.hud)
	rig.hud.bind(rig.session, null, rig.view)
	rig.hud.refresh()
	BattleViewCases.settle(rig.view)
	return rig


# count tiles on session's map with no unit on them, from the top-left, row by row.
static func _free_tiles(session: CombatSession, count: int) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var rect: Rect2i = session.layout.get_rect()
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var tile: Vector2i = Vector2i(x, y)
			if session.state.occupant_at(tile).is_empty() and tiles.size() < count:
				tiles.append(tile)
	return tiles


static func _point(tile: Vector2i, waves_left: int, next_turn: int) -> HudViewModel.PointView:
	var point: HudViewModel.PointView = HudViewModel.PointView.new()
	point.tile = tile
	point.waves_left = waves_left
	point.next_turn = next_turn
	return point


# The objective details shown, each "Name: its lines", joined by " || ".
static func _shown(hud: BattleHud) -> String:
	var parts: PackedStringArray = []
	for detail: ObjectiveDetail in hud.get_objective().get_shown_details():
		parts.append("%s: %s" % [detail.name, detail.get_text()])
	return " || ".join(parts)


## A real map's battle drawn on a board with its HUD.
class Rig:
	extends RefCounted

	## The run that holds the battle.
	var run: CampaignSession = null
	## Seat 0's map.
	var session: CombatSession = null
	## The board.
	var view: BattleView = null
	## The HUD's layer.
	var layer: CanvasLayer = null
	## The HUD.
	var hud: BattleHud = null

	## Frees the nodes and closes the run.
	func close() -> void:
		hud.unbind()
		layer.free()
		view.unbind()
		view.free()
		run.close()
