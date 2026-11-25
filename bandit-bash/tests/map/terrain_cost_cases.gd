# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     terrain_cost_cases.gd
# Author:
# Created:  November 25, 2026
# Modified: November 25, 2026
# ==============================================================================

extends RefCounted
## Terrain costs 1 to enter (rebalance-and-features.md, RF-055) for tests/map/run_all.gd: every
## terrain file costs each movement type 1 or blocks it, nothing between; a unit of each movement
## type, at its definition's MOV, crosses forest and thicket a tile per point; Heavy and Mounted
## are stopped at Mountain and River; only Mobile and fliers go onto Peak; on the M1 battle, every
## player unit's move tiles and every enemy's intent path and danger zone agree with a step count
## that treats every tile as 1. Reports each case through the check callable it is given.
##
## @tutorial(Unit roster, Movement and tags): docs/design/unit-roster.md

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "map"

const MapWorld = preload("res://tests/map/map_world.gd")
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const DEFAULT: CombatGrid.MovementType = CombatGrid.MovementType.DEFAULT
const HEAVY: CombatGrid.MovementType = CombatGrid.MovementType.HEAVY
const MOBILE: CombatGrid.MovementType = CombatGrid.MovementType.MOBILE
const MOUNTED: CombatGrid.MovementType = CombatGrid.MovementType.MOUNTED
const FLIER: CombatGrid.MovementType = CombatGrid.MovementType.FLIER

# Forest and thicket, longer than any MOV, so the strip never runs out under a unit.
const ROUGH_STRIP: Array[String] = ["plain forest thicket forest thicket forest thicket"]

# The terrain that cost some movement type more than 1 before RF-055; the M1 battle case needs a
# unit to reach one, or it proves nothing about them.
const ONCE_ROUGH: PackedStringArray = [
	"house", "forest", "thicket", "knoll", "wooded_knoll", "pillar", "camp", "fort",
	"castle_gate", "throne", "mountain", "peak", "river",
]

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"

# Any seed: the M1 battle's cases read the opening board, which no roll changes.
const SEED: int = 0x0C0FFFA

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_one_or_blocked()
	_test_rough_at_full_movement()
	_test_mountain_and_river()
	_test_peak()
	_test_m1_agrees()


# Every terrain file's every cost is 1 or TerrainDefinition.IMPASSABLE.
func _test_one_or_blocked() -> void:
	var wrong: PackedStringArray = []
	var checked: int = 0
	for file: String in DirAccess.get_files_at(MapLoader.TERRAIN_DIR):
		if not file.ends_with(".tres"):
			continue
		var definition: TerrainDefinition = MapLoader.load_terrain(file.get_basename())
		if definition == null:
			wrong.append("%s doesn't load" % [file])
			continue
		checked += 1
		for movement_type: int in CombatGrid.MovementType.values():
			var cost: int = definition.cost(movement_type as CombatGrid.MovementType)
			if cost != 1 and cost != TerrainDefinition.IMPASSABLE:
				wrong.append("%s %s %d" % [
					definition.id, CombatGrid.MovementType.find_key(movement_type), cost,
				])
	_check.call("terrain cost: every terrain costs each movement type 1 or blocks it", (
			checked > 0 and wrong.is_empty()
	), "%d files; %s" % [checked, ", ".join(wrong)])


# A unit of each movement type, at its roster definition's MOV, walks a tile of forest or thicket
# per point, no further.
func _test_rough_at_full_movement() -> void:
	for movement_type: int in CombatGrid.MovementType.values():
		var unit_type: CombatGrid.MovementType = movement_type as CombatGrid.MovementType
		var type_name: String = CombatGrid.MovementType.find_key(movement_type)
		var definition: UnitTypeDefinition = _unit_type_of(unit_type)
		if definition == null:
			_check.call("terrain cost: a %s unit type exists" % [type_name], false)
			continue
		var movement: int = definition.base_stats.get(CombatValue.Stat.MOV, 0)
		var world: MapWorld = MapWorld.new(ROUGH_STRIP)
		world.add_unit("u", PLAYER, Vector2i(0, 0), unit_type, movement)
		var expected: Dictionary[Vector2i, int] = {}
		for x: int in movement + 1:
			expected[Vector2i(x, 0)] = x
		var reach: Dictionary[Vector2i, int] = Pathing.reach(world.engine, world.state, "u")
		_check.call(
				"terrain cost: the %s (%s, MOV %d) crosses forest and thicket at its full MOV" % [
					definition.id, type_name, movement,
				],
				movement > 0 and MapWorld.describe(reach) == MapWorld.describe(expected),
				MapWorld.describe(reach)
		)


# Heavy and Mounted can't enter Mountain or River, so a plain beyond both is out of reach; Default
# climbs the mountain; Mobile and fliers enter both.
func _test_mountain_and_river() -> void:
	var rows: Array[String] = ["plain mountain", "river plain"]
	var expected: Dictionary[CombatGrid.MovementType, String] = {
		DEFAULT: "(0, 0)=0 (1, 0)=1 (1, 1)=2",
		HEAVY: "(0, 0)=0",
		MOBILE: "(0, 0)=0 (1, 0)=1 (0, 1)=1 (1, 1)=2",
		MOUNTED: "(0, 0)=0",
		FLIER: "(0, 0)=0 (1, 0)=1 (0, 1)=1 (1, 1)=2",
	}
	for movement_type: CombatGrid.MovementType in expected:
		var definition: UnitTypeDefinition = _unit_type_of(movement_type)
		var movement: int = 0 if definition == null else definition.base_stats.get(
				CombatValue.Stat.MOV, 0
		)
		var world: MapWorld = MapWorld.new(rows)
		world.add_unit("u", PLAYER, Vector2i(0, 0), movement_type, movement)
		var reach: String = MapWorld.describe(Pathing.reach(world.engine, world.state, "u"))
		_check.call("terrain cost: mountain and river for %s at MOV %d" % [
			CombatGrid.MovementType.find_key(movement_type), movement,
		], movement > 0 and reach == expected[movement_type], reach)


# Only Mobile units and fliers go onto Peak, at 1.
func _test_peak() -> void:
	var expected: Dictionary[CombatGrid.MovementType, String] = {
		DEFAULT: "(0, 0)=0",
		HEAVY: "(0, 0)=0",
		MOBILE: "(0, 0)=0 (1, 0)=1 (2, 0)=2",
		MOUNTED: "(0, 0)=0",
		FLIER: "(0, 0)=0 (1, 0)=1 (2, 0)=2",
	}
	var wrong: PackedStringArray = []
	for movement_type: CombatGrid.MovementType in expected:
		var world: MapWorld = MapWorld.new(["plain peak plain"])
		world.add_unit("u", PLAYER, Vector2i(0, 0), movement_type, 4)
		var reach: String = MapWorld.describe(Pathing.reach(world.engine, world.state, "u"))
		if reach != expected[movement_type]:
			wrong.append("%s: %s" % [CombatGrid.MovementType.find_key(movement_type), reach])
	_check.call("terrain cost: only Mobile and fliers go onto Peak, at 1", (
			wrong.is_empty()
	), "; ".join(wrong))


# The M1 battle's opening board: every player unit's move tiles (the forecast's), every enemy's
# intent path and danger zone (the enemy move preview's) match a step count at 1 per tile.
func _test_m1_agrees() -> void:
	var map: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	if map == null:
		_check.call("terrain cost: the M1 map definition loads", false, M1_DEFINITION)
		return
	var run: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SEED, PackedInt32Array([0])
	)
	var battle: CombatEncounter = BattleViewCases.begin_m1(_catalog, map, run)
	if battle == null or battle.get_sessions().is_empty():
		_check.call("terrain cost: the M1 battle begins", false)
		return
	var session: CombatSession = battle.get_sessions()[0]
	var state: CombatState = session.state
	var engine: EffectEngine = session.engine
	var layout: MapLayout = (state.grid as MapGrid).layout

	var move_wrong: PackedStringArray = []
	var rough_reached: int = 0
	for unit_id: String in state.units_of(PLAYER):
		var ends: Dictionary[Vector2i, int] = _steps(
				state, unit_id, Pathing.budget_of(engine, state, unit_id)
		)
		var tiles: Array[Vector2i] = []
		tiles.assign(ends.keys())
		tiles.sort_custom(MapLayout.is_before)
		if TurnInputModel.move_tiles(session, unit_id) != tiles:
			move_wrong.append(session.describe(unit_id))
		for tile: Vector2i in tiles:
			if ONCE_ROUGH.has(layout.terrain_at(tile).id):
				rough_reached += 1
	_check.call("terrain cost: M1's move tiles are every tile within MOV steps", (
			not state.units_of(PLAYER).is_empty() and move_wrong.is_empty() and rough_reached > 0
	), "%d once-rough tiles reached; wrong: %s" % [rough_reached, ", ".join(move_wrong)])

	var intents: Intents = Intents.compute(session, _catalog)
	var has_kegs: bool = not state.map.objects_of(MapLayout.ObjectKind.POWDER_KEG).is_empty()
	var path_wrong: PackedStringArray = []
	var zone_wrong: PackedStringArray = []
	for intent: EnemyIntent in intents.enemies:
		var mover: CombatUnitState = state.unit(intent.unit_id)
		var movement: int = engine.stats(intent.unit_id).get_int(CombatValue.Key.MOVEMENT)
		if not intent.path.is_empty():
			var cost: int = state.grid.path_cost(intent.path, mover.movement_type)
			if cost != intent.path.size() - 1 or cost > movement:
				path_wrong.append("%s cost %d over %d tiles" % [
					session.describe(intent.unit_id), cost, intent.path.size() - 1,
				])
		var expected: Array[Vector2i] = _danger_tiles(engine, intent.unit_id, movement)
		var zone: Array[Vector2i] = intents.danger.tiles_of(intent.unit_id)
		var is_zone_right: bool = zone == expected
		if has_kegs:
			is_zone_right = expected.all(func(tile: Vector2i) -> bool: return zone.has(tile))
		if not is_zone_right:
			zone_wrong.append(session.describe(intent.unit_id))
	_check.call("terrain cost: M1's enemy intents walk 1 per tile, within MOV", (
			not intents.enemies.is_empty() and path_wrong.is_empty()
	), ", ".join(path_wrong))
	_check.call("terrain cost: M1's danger zone is every tile within MOV steps and range", (
			zone_wrong.is_empty()
	), ", ".join(zone_wrong))


# The first player unit type in the catalog with [param movement_type]; null when none has it.
func _unit_type_of(movement_type: CombatGrid.MovementType) -> UnitTypeDefinition:
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.UNIT_TYPE):
		var definition: UnitTypeDefinition = resource as UnitTypeDefinition
		if definition != null and definition.movement_type == movement_type:
			return definition
	return null


# The independent count: every tile [param unit_id] can end on within [param budget] steps, each
# step one tile, by breadth-first search through the tiles Pathing.can_enter lets it pass.
func _steps(state: CombatState, unit_id: String, budget: int) -> Dictionary[Vector2i, int]:
	var mover: CombatUnitState = state.unit(unit_id)
	var reached: Dictionary[Vector2i, int] = {mover.tile: 0}
	var queue: Array[Vector2i] = [mover.tile]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_front()
		if reached[tile] >= budget:
			continue
		for direction: Vector2i in CombatGrid.DIRECTIONS:
			var next: Vector2i = state.grid.step(tile, direction)
			if next == CombatFact.NO_TILE or reached.has(next):
				continue
			if not Pathing.can_enter(state, next, mover.movement_type, mover.side):
				continue
			reached[next] = reached[tile] + 1
			queue.append(next)
	var ends: Dictionary[Vector2i, int] = {}
	for tile: Vector2i in reached:
		var occupant: String = state.occupant_at(tile)
		if occupant.is_empty() or occupant == unit_id:
			ends[tile] = reached[tile]
	return ends


# The danger tiles [param unit_id] should have from the step count: each attacking weapon's range
# around every end within [param movement] steps, on the map, row-major.
func _danger_tiles(engine: EffectEngine, unit_id: String, movement: int) -> Array[Vector2i]:
	var state: CombatState = engine.state
	var spans: Array[Vector2i] = DangerZone.attack_ranges(engine, unit_id)
	var covered: Dictionary[Vector2i, bool] = {}
	if not spans.is_empty():
		for end: Vector2i in _steps(state, unit_id, movement):
			for span: Vector2i in spans:
				for tile: Vector2i in DangerZone.tiles_within(end, span):
					if state.grid.step(tile, Vector2i.ZERO) != CombatFact.NO_TILE:
						covered[tile] = true
	var tiles: Array[Vector2i] = []
	tiles.assign(covered.keys())
	tiles.sort_custom(EnemyPlan.tile_precedes)
	return tiles
