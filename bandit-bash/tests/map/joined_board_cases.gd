# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     joined_board_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## Joined walls on the battle board, for the ui/board suite (RF-066): on the Old Mill the board's
## [JoinedTerrain] joins the mill door and the stone debris into their wall lines; the outer lever
## opening the door and a unit breaking the debris each redraw their walls as ends once the board
## plays the change, not when the rules resolve it; the inner lever closing the door joins them
## again. Binding the board with its layer leaves the session's state hash, every player unit's
## reach and the enemies' intents as they were.[br]
## [b]The battle:[/b] the Old Mill with the M1 pack ([method BattleViewCases.begin_m1]). After
## Start, units are put on both levers and beside the debris (state only, before binding), and the
## debris is set to 1 HP, so one blow breaks it.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const JoinedTerrainCases = preload("res://tests/map/joined_terrain_cases.gd")

const OLD_MILL: String = "res://maps/standard/old_mill.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")

# Any fixed seed: no case compares golden numbers.
const SEED: int = 0x10140D

# The Old Mill's door between two walls, its two levers, and its stone debris between two walls
# with the tiles an attacker may stand on beside it (old_mill.tscn).
const MILL_DOOR: Vector2i = Vector2i(3, 4)
const DOOR_WEST: Vector2i = Vector2i(2, 4)
const DOOR_EAST: Vector2i = Vector2i(4, 4)
const OUTER_LEVER: Vector2i = Vector2i(5, 1)
const INNER_LEVER: Vector2i = Vector2i(2, 3)
const MILL_DEBRIS: Vector2i = Vector2i(8, 3)
const DEBRIS_WEST: Vector2i = Vector2i(7, 3)
const DEBRIS_EAST: Vector2i = Vector2i(9, 3)
const DEBRIS_SIDES: Array[Vector2i] = [Vector2i(8, 4), Vector2i(8, 2)]

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the board is added, so its nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	var map: CombatMapDefinition = load(OLD_MILL) as CombatMapDefinition
	var run_session: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SEED, PackedInt32Array([0])
	)
	var battle: CombatEncounter = null
	if map != null:
		battle = BattleViewCases.begin_m1(_catalog, map, run_session)
	if battle == null:
		_check.call("joined board: the Old Mill battle begins", false, OLD_MILL)
		run_session.close()
		return
	var session: CombatSession = battle.get_session(0)
	if session.state.map.opening_swap_open:
		battle.submit(StartCommand.new(0), session.session_id)
		battle.resolve_queued()
	var units: PackedStringArray = _place_units(session)
	if units.is_empty():
		run_session.close()
		return
	var before: String = _rules_text(session)
	var view: BattleView = VIEW_SCENE.instantiate()
	_root.add_child(view)
	view.bind(session)
	var after: String = _rules_text(session)
	_check.call("joined board: binding with the layer leaves state hash, reach and intents", (
			before == after
	), "before:\n%s\nafter:\n%s" % [before, after])
	_test_start(view)
	_test_door_opens(battle, session, view, units[0])
	_test_debris_breaks(battle, session, view, units[2])
	_test_door_closes(battle, session, view, units[1])
	view.free()
	run_session.close()


func _test_start(view: BattleView) -> void:
	var layer: JoinedTerrain = _layer_of(view)
	var expected: Dictionary[Vector2i, String] = {MILL_DOOR: "wall", MILL_DEBRIS: "wall"}
	_check.call("joined board: the door and the debris join their walls at the start", (
			layer != null
			and layer.joiners() == expected
			and _piece(layer, DOOR_WEST) == JoinedTerrainCases.STRAIGHT_EAST_WEST
			and _piece(layer, DOOR_EAST) == JoinedTerrainCases.CORNER_NORTH_WEST
			and _piece(layer, DEBRIS_WEST) == JoinedTerrainCases.STRAIGHT_EAST_WEST
			and _piece(layer, DEBRIS_EAST) == JoinedTerrainCases.END_WEST
			and view.mismatches().is_empty()
	), _layer_text(view))


func _test_door_opens(
		battle: CombatEncounter, session: CombatSession, view: BattleView, unit_id: String
) -> void:
	var rejected: String = _send(battle, session, UnitTurnCommand.new(
			0, unit_id, UnitTurnCommand.Action.USE_OBJECT, _object_id(session, OUTER_LEVER)
	))
	var layer: JoinedTerrain = _layer_of(view)
	_check.call("joined board: the door opens in the rules; its walls still join until it plays", (
			rejected.is_empty()
			and _door_is_open(session)
			and layer.joiners().has(MILL_DOOR)
			and _piece(layer, DOOR_WEST) == JoinedTerrainCases.STRAIGHT_EAST_WEST
			and _piece(layer, DOOR_EAST) == JoinedTerrainCases.CORNER_NORTH_WEST
	), "%s; %s" % [rejected, _layer_text(view)])
	var settled: bool = BattleViewCases.settle(view)
	_check.call("joined board: once the door's opening plays, its walls are redrawn as ends", (
			settled
			and not layer.joiners().has(MILL_DOOR)
			and _piece(layer, DOOR_WEST) == JoinedTerrainCases.END_WEST
			and _piece(layer, DOOR_EAST) == JoinedTerrainCases.END_NORTH
			and layer.get_cell_source_id(MILL_DOOR) == -1
			and _piece(layer, DEBRIS_WEST) == JoinedTerrainCases.STRAIGHT_EAST_WEST
			and view.mismatches().is_empty()
	), _layer_text(view))


func _test_debris_breaks(
		battle: CombatEncounter, session: CombatSession, view: BattleView, unit_id: String
) -> void:
	var debris_id: String = _object_id(session, MILL_DEBRIS)
	var rejected: String = _send(battle, session, UnitTurnCommand.new(
			0, unit_id, UnitTurnCommand.Action.ATTACK, debris_id
	))
	var layer: JoinedTerrain = _layer_of(view)
	var broken: MapState.ObjectState = session.state.map.object(debris_id)
	_check.call("joined board: the debris breaks in the rules; its walls join until it plays", (
			rejected.is_empty()
			and broken != null
			and broken.is_destroyed
			and layer.joiners().has(MILL_DEBRIS)
			and _piece(layer, DEBRIS_WEST) == JoinedTerrainCases.STRAIGHT_EAST_WEST
			and _piece(layer, DEBRIS_EAST) == JoinedTerrainCases.END_WEST
	), "%s; %s" % [rejected, _layer_text(view)])
	var settled: bool = BattleViewCases.settle(view)
	_check.call("joined board: once the break plays, the walls beside it are redrawn as ends", (
			settled
			and not layer.joiners().has(MILL_DEBRIS)
			and _piece(layer, DEBRIS_WEST) == JoinedTerrainCases.END_WEST
			and _piece(layer, DEBRIS_EAST) == JoinedTerrainCases.LONE
			and layer.get_cell_source_id(MILL_DEBRIS) == -1
			and view.mismatches().is_empty()
	), _layer_text(view))


func _test_door_closes(
		battle: CombatEncounter, session: CombatSession, view: BattleView, unit_id: String
) -> void:
	var rejected: String = _send(battle, session, UnitTurnCommand.new(
			0, unit_id, UnitTurnCommand.Action.USE_OBJECT, _object_id(session, INNER_LEVER)
	))
	var layer: JoinedTerrain = _layer_of(view)
	var settled: bool = BattleViewCases.settle(view)
	_check.call("joined board: the door closed again joins its walls again once it plays", (
			rejected.is_empty()
			and settled
			and not _door_is_open(session)
			and layer.joiners().has(MILL_DOOR)
			and _piece(layer, DOOR_WEST) == JoinedTerrainCases.STRAIGHT_EAST_WEST
			and _piece(layer, DOOR_EAST) == JoinedTerrainCases.CORNER_NORTH_WEST
			and view.mismatches().is_empty()
	), "%s; %s" % [rejected, _layer_text(view)])


# Puts seat 0's first two units on the outer and inner levers and a unit that strikes at range 1
# beside the debris, and sets the debris to 1 HP: [outer, inner, attacker]. Empty, failing a
# check, when it can't.
func _place_units(session: CombatSession) -> PackedStringArray:
	var state: CombatState = session.state
	var players: PackedStringArray = state.units_of(CombatFact.CombatSide.PLAYER)
	var side: Vector2i = CombatFact.NO_TILE
	for tile: Vector2i in DEBRIS_SIDES:
		if side == CombatFact.NO_TILE and state.occupant_at(tile).is_empty():
			side = tile
	var attacker: String = ""
	var pullers: PackedStringArray = []
	for unit_id: String in players:
		var held: CombatState.WeaponStats = state.equipped_weapon(unit_id)
		var reach_min: int = session.stats(unit_id).get_int(CombatValue.Key.RANGE_MIN)
		if attacker.is_empty() and held != null and not held.is_staff() and reach_min <= 1:
			attacker = unit_id
		else:
			pullers.append(unit_id)
	var debris_id: String = _object_id(session, MILL_DEBRIS)
	if pullers.size() < 2 or attacker.is_empty() or side == CombatFact.NO_TILE or debris_id == "":
		_check.call("joined board: units stand on both levers and beside the debris", false, (
				"players %s, attacker '%s', side %s, debris '%s'" % [
					players, attacker, side, debris_id,
				]
		))
		return PackedStringArray()
	state.move_unit(pullers[0], OUTER_LEVER)
	state.move_unit(pullers[1], INNER_LEVER)
	state.move_unit(attacker, side)
	state.set_hp(debris_id, 1)
	return PackedStringArray([pullers[0], pullers[1], attacker])


# Submits command for seat 0 and resolves it; the rejection reasons, empty when none.
func _send(battle: CombatEncounter, session: CombatSession, command: Command) -> String:
	battle.submit(command, session.session_id)
	var rejected: PackedStringArray = []
	for batch: CombatSession.FactBatch in battle.resolve_queued():
		if batch.is_rejected():
			rejected.append(batch.rejected_reason)
	return ", ".join(rejected)


# What the rules know that a drawn layer must never change: the state hash, each player unit's
# reach and each enemy's intent.
func _rules_text(session: CombatSession) -> String:
	var lines: PackedStringArray = ["hash %d" % [session.state_hash()]]
	for unit_id: String in session.state.units_of(CombatFact.CombatSide.PLAYER):
		var ends: Array[Vector2i] = []
		ends.assign(Pathing.reach(session.engine, session.state, unit_id).keys())
		ends.sort_custom(MapLayout.is_before)
		lines.append("%s reaches %s" % [unit_id, ends])
	for intent: EnemyIntent in Intents.compute(session, _catalog).enemies:
		lines.append(intent.describe())
	return "\n".join(lines)


func _door_is_open(session: CombatSession) -> bool:
	var door: MapState.ObjectState = session.state.map.object(_object_id(session, MILL_DOOR))
	return door != null and door.is_open


# The board's joined layer: an internal child of the map scene's terrain layer, under MapHolder.
static func _layer_of(view: BattleView) -> JoinedTerrain:
	var holder: Node = view.get_node_or_null(^"%MapHolder")
	if holder == null or holder.get_child_count() == 0:
		return null
	var terrain: Node = holder.get_child(0).get_node_or_null(NodePath(MapLoader.TERRAIN_LAYER))
	if terrain == null:
		return null
	for child: Node in terrain.get_children(true):
		var layer: JoinedTerrain = child as JoinedTerrain
		if layer != null:
			return layer
	return null


static func _piece(layer: JoinedTerrain, tile: Vector2i) -> Vector2i:
	return Vector2i(-1, -1) if layer == null else layer.get_cell_atlas_coords(tile)


static func _layer_text(view: BattleView) -> String:
	var layer: JoinedTerrain = _layer_of(view)
	if layer == null:
		return "no joined layer"
	return "joiners %s; %s %s, %s %s, %s %s, %s %s; %s" % [
		layer.joiners(),
		DOOR_WEST, _piece(layer, DOOR_WEST), DOOR_EAST, _piece(layer, DOOR_EAST),
		DEBRIS_WEST, _piece(layer, DEBRIS_WEST), DEBRIS_EAST, _piece(layer, DEBRIS_EAST),
		"; ".join(view.mismatches()),
	]


# The id of the object on tile, destroyed or not; empty for none.
static func _object_id(session: CombatSession, tile: Vector2i) -> String:
	for placed: MapState.ObjectState in session.state.map.objects.values():
		if placed.tile == tile:
			return placed.id
	return ""
