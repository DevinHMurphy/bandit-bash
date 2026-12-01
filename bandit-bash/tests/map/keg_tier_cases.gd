# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     keg_tier_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## Powder keg tier cases for tests/map/run_all.gd (RF-065): each tier's splash and a mixed-tier
## chain; a [MapMarker] keg's tier through [MapLoader], a plain marker tile at tier 1, a tier out of
## range a problem, and [MapCheck]'s keg limit over every tier; a thrown keg at tier 2; a snapshot
## carrying a keg's tier, an old one without it loading at tier 1 and each tier surviving a round
## trip; the
## forecast's numbers and blast tiles for a tier 3 keg; and a Sapper's kill that only tier 3 gives.
##
## Boards are small and plain. Units caught by a blast have [constant TOUGH_HP], so each splash's
## fact shows its whole amount; the cases read those facts, never golden logs.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "map"

# Preloaded scripts used as types (gdscript.md, Naming): the worlds have no class name.
const ObjectCases = preload("res://tests/map/object_cases.gd")
const AiWorld = preload("res://tests/enemies/ai_world.gd")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK
const KEG: MapLayout.ObjectKind = MapLayout.ObjectKind.POWDER_KEG
const OBJECT_SPOT: MapLayout.MarkerKind = MapLayout.MarkerKind.OBJECT_SPOT

const PLAIN_ROWS: Array[String] = [
	"plain plain plain plain plain plain",
	"plain plain plain plain plain plain",
	"plain plain plain plain plain plain",
	"plain plain plain plain plain plain",
]

const TILE_SET: TileSet = preload("res://maps/greybox_tile_set.tres")

# HP for a unit that takes a tier 3 splash whole: a damage fact's amount stops at the HP left.
const TOUGH_HP: int = 40

# The fields a captured map object has carried since thrown kegs; a keg adds "keg_tier".
const OBJECT_FIELDS: Array[String] = [
	"container_index", "fuse", "group_id", "id", "index", "is_destroyed", "is_lit", "is_open",
	"is_thrown", "is_used", "kind", "pair_id", "tile",
]

var _check: Callable


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_test_tier_splash()
	_test_mixed_chain()
	_test_marker_tiers()
	_test_keg_limit()
	_test_thrown_tier()
	_test_snapshot_tiers()
	_test_forecast_tier_3()
	_test_sapper_kill_by_tier()


# Each tier's keg, set off alone, splashes the unit beside it for 10, 20 and 30.
func _test_tier_splash() -> void:
	var dealt: PackedStringArray = []
	for tier: int in [1, 2, 3]:
		var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
			[Vector2i(2, 1), KEG, -1, -1, tier],
		])
		_add_tough(world, "p1", PLAYER, Vector2i(2, 2))
		world.open()
		var keg: MapState.ObjectState = world.state().map.object("object:0")
		var start: int = world.log_size()
		_erode(world, "object:0")
		dealt.append("%d:%d=%s" % [
			tier, MapObjects.keg_tier(world.state(), keg), _splashes(world, start),
		])
	_same("tiers: each keg splashes 10, 20 or 30 by its tier", ", ".join(dealt), (
		"1:1=p1<object:0 10, 2:2=p1<object:0 20, 3:3=p1<object:0 30"
	))
	_ok("tiers: the table is 10 / 20 / 30, out-of-range tiers clamp", (
			MapObjects.KEG_SPLASH_BY_TIER == [10, 20, 30]
			and MapObjects.keg_splash(0) == 10
			and MapObjects.keg_splash(4) == 30
	))


# Tier 1 at (1, 1) sets off tier 3 at (2, 1), which sets off tier 2 at (3, 1): each keg's blast
# deals its own tier's splash, down the chain.
func _test_mixed_chain() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[Vector2i(1, 1), KEG, -1, -1, 1],
		[Vector2i(2, 1), KEG, -1, -1, 3],
		[Vector2i(3, 1), KEG, -1, -1, 2],
	])
	_add_tough(world, "a", PLAYER, Vector2i(1, 0))
	_add_tough(world, "c", ENEMY, Vector2i(2, 2))
	_add_tough(world, "b", ENEMY, Vector2i(3, 0))
	world.open()
	var start: int = world.log_size()
	_erode(world, "object:0")
	_same("mixed chain: each blast deals its own tier's splash", _splashes(world, start), (
		"a<object:0 10, c<object:1 30, b<object:2 20"
	))
	var state: CombatState = world.state()
	_ok("mixed chain: every keg broke; each unit lost its own keg's tier", (
			not state.has_unit("object:0")
			and not state.has_unit("object:1")
			and not state.has_unit("object:2")
			and state.get_hp("a") == TOUGH_HP - 10
			and state.get_hp("c") == TOUGH_HP - 30
			and state.get_hp("b") == TOUGH_HP - 20
	), "a %d, c %d, b %d" % [state.get_hp("a"), state.get_hp("c"), state.get_hp("b")])


# Two MapMarker kegs at tiers 2 and 3 and a plain powder_keg marker tile load as tiers 2, 3 and 1,
# and the battle's kegs read them back by spot index; a tier past 3 is a problem the check fails.
func _test_marker_tiers() -> void:
	var root: Node2D = _map_root()
	var terrain: TileMapLayer = root.get_node(NodePath(MapLoader.TERRAIN_LAYER))
	root.add_child(_keg_node(terrain, Vector2i(1, 1), 2))
	root.add_child(_keg_node(terrain, Vector2i(3, 1), 3))
	var markers: TileMapLayer = TileMapLayer.new()
	markers.name = "Markers"
	markers.tile_set = TILE_SET
	markers.set_cell(Vector2i(5, 1), 0, _atlas_of(MapLoader.MARKER_DATA, "powder_keg"))
	root.add_child(markers)
	var layout: MapLayout = MapLoader.from_scene(root, "keg_tiers")
	root.free()
	var parts: PackedStringArray = []
	for marker: MapLayout.Marker in layout.markers_of(OBJECT_SPOT):
		parts.append("%s %s %d t%d" % [
			marker.tile, MapLayout.ObjectKind.find_key(marker.object_kind), marker.index,
			marker.keg_tier,
		])
	_same("marker tiers: nodes keep their tier; a plain marker tile is tier 1", "; ".join(parts), (
		"(1, 1) POWDER_KEG 0 t2; (3, 1) POWDER_KEG 1 t3; (5, 1) POWDER_KEG 2 t1"
	))
	_ok("marker tiers: no problems", layout.problems.is_empty(), "; ".join(layout.problems))
	var session: CombatSession = CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), ForcedRolls.new(),
			InstanceIdAllocator.new()
	)
	MapObjects.place(session)
	var tiers: PackedStringArray = []
	for keg: MapState.ObjectState in session.state.map.objects_of(KEG):
		tiers.append("%s:%d" % [keg.id, MapObjects.keg_tier(session.state, keg)])
	_same("marker tiers: the battle's kegs read them by spot index", ", ".join(tiers), (
		"object:0:2, object:1:3, object:2:1"
	))
	var bad_root: Node2D = _map_root()
	var bad_terrain: TileMapLayer = bad_root.get_node(NodePath(MapLoader.TERRAIN_LAYER))
	bad_root.add_child(_keg_node(bad_terrain, Vector2i(2, 2), 4))
	var bad: MapLayout = MapLoader.from_scene(bad_root, "bad_tier")
	bad_root.free()
	var failures: Array[MapCheck.Failure] = MapCheck.check(CombatMapDefinition.new(), bad)
	var is_failed: bool = false
	for failure: MapCheck.Failure in failures:
		is_failed = is_failed or failure.describe().contains("keg tier 4")
	_ok("marker tiers: a tier past 3 is a problem the check fails", (
			bad.problems.size() == 1 and is_failed
	), "; ".join(bad.problems))


# MapCheck's three-keg limit counts every tier: a fourth keg fails it whatever the tiers.
func _test_keg_limit() -> void:
	var root: Node2D = _map_root()
	var terrain: TileMapLayer = root.get_node(NodePath(MapLoader.TERRAIN_LAYER))
	var tiles: Array[Vector2i] = [Vector2i(0, 0), Vector2i(2, 0), Vector2i(4, 0), Vector2i(0, 2)]
	for i: int in tiles.size():
		root.add_child(_keg_node(terrain, tiles[i], i % 3 + 1))
	var layout: MapLayout = MapLoader.from_scene(root, "keg_limit")
	root.free()
	var over: PackedStringArray = []
	for failure: MapCheck.Failure in MapCheck.check(CombatMapDefinition.new(), layout):
		if failure.rule == MapCheck.Rule.POWDER_KEGS:
			over.append(failure.describe())
	_ok("keg limit: four kegs of mixed tiers fail it once, at the fourth", (
			over.size() == 1 and over[0].contains("powder keg 4")
	), "; ".join(over))


# A thrown keg is tier 2, whatever the map's kegs are, and splashes 20.
func _test_thrown_tier() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[Vector2i(0, 0), KEG, -1, -1, 3],
	])
	world.add_unit("e1", ENEMY, Vector2i(5, 3))
	_add_tough(world, "p1", PLAYER, Vector2i(3, 2))
	world.open()
	var keg_id: String = MapObjects.throw_keg(world.session, Vector2i(3, 1), "e1")
	var thrown: MapState.ObjectState = world.state().map.object(keg_id)
	_ok("thrown: the Baron's keg is tier 2", (
			thrown != null
			and MapObjects.keg_tier(world.state(), thrown) == MapObjects.THROWN_KEG_TIER
			and MapObjects.THROWN_KEG_TIER == 2
			and MapObjects.keg_tier_of(world.state(), keg_id) == 2
	), keg_id)
	var start: int = world.log_size()
	_erode(world, keg_id)
	_same("thrown: it splashes 20", _splashes(world, start), "p1<%s 20" % [keg_id])


# A snapshot's keg holds its tier beside the fields it had before. One without it (as every save
# before tiers were held) loads at tier 1 on a map of plain kegs; tiers 1, 2 and 3 and a thrown
# keg come back from a JSON round trip into a fresh session on the same map.
func _test_snapshot_tiers() -> void:
	var plain: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[Vector2i(1, 1), KEG],
	])
	plain.add_unit("p1", PLAYER, Vector2i(5, 3))
	plain.open()
	var old_save: Dictionary = _through_json(plain.session.snapshot())
	var fields: Array[String] = []
	var expected: Array[String] = OBJECT_FIELDS.duplicate()
	expected.append("keg_tier")
	expected.sort()
	for entry: Variant in old_save["map"]["entities"]["objects"]:
		fields.assign((entry as Dictionary).keys())
		fields.sort()
		(entry as Dictionary).erase("keg_tier")
	_ok("snapshot: a keg carries its tier", fields == expected, str(fields))
	var loaded_old: CombatSession = _fresh_session(plain.session.layout)
	var old_err: Error = loaded_old.load_snapshot(old_save)
	_ok("snapshot: an old save's keg, with no tier, loads at tier 1", (
			old_err == OK and MapObjects.keg_tier_of(loaded_old.state, "object:0") == 1
	), error_string(old_err))

	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[Vector2i(0, 0), KEG, -1, -1, 1],
		[Vector2i(2, 0), KEG, -1, -1, 2],
		[Vector2i(4, 0), KEG, -1, -1, 3],
	])
	world.add_unit("e1", ENEMY, Vector2i(5, 3))
	_add_tough(world, "p1", PLAYER, Vector2i(4, 1))
	world.open()
	var thrown_id: String = MapObjects.throw_keg(world.session, Vector2i(2, 2), "e1")
	var save: Dictionary = _through_json(world.session.snapshot())
	var loaded: CombatSession = _fresh_session(world.session.layout)
	var err: Error = loaded.load_snapshot(save)
	var tiers: PackedStringArray = []
	for object_id: String in ["object:0", "object:1", "object:2", thrown_id]:
		tiers.append("%s:%d" % [object_id, MapObjects.keg_tier_of(loaded.state, object_id)])
	_same("snapshot: each tier and a thrown keg's survive a round trip", (
		"%s; %s" % [error_string(err), ", ".join(tiers)]
	), "%s; object:0:1, object:1:2, object:2:3, %s:2" % [error_string(OK), thrown_id])
	var start: int = loaded.engine.fact_log.size()
	loaded.engine.begin_step()
	MapObjects.erode(loaded.engine, loaded.state, "object:2")
	loaded.engine.drain()
	_same("snapshot: a loaded tier 3 keg still splashes 30", _splashes_of(loaded.engine, start), (
		"p1<object:2 30"
	))


# A sword user beside a tier 3 keg attacks it with an enemy on the keg's far side: the forecast
# breaks the keg and takes 30 from each (40 HP to 10), and names the keg's whole blast as its
# tiles.
func _test_forecast_tier_3() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[Vector2i(3, 1), KEG, -1, -1, 3],
	])
	_add_tough(world, "p1", PLAYER, Vector2i(2, 1), "sword")
	_add_tough(world, "e1", ENEMY, Vector2i(4, 1))
	world.open()
	var command: UnitTurnCommand = UnitTurnCommand.new(0, "p1", ATTACK, "object:0")
	var model: ForecastViewModel = ForecastViewModel.build(world.session, command)
	var found: CombatForecast.Forecast = model.forecast
	var outcomes: PackedStringArray = []
	if found != null:
		for outcome: CombatForecast.UnitOutcome in found.units:
			outcomes.append("%s %d>%d%s" % [
				outcome.unit_id, outcome.hp_before, outcome.hp_after,
				" defeated" if outcome.is_defeated else "",
			])
	var joined: String = ", ".join(outcomes)
	_ok("forecast tier 3: the keg breaks; its blast takes 30 from both sides", (
			found != null
			and found.is_legal
			and joined.contains("defeated")
			and joined.begins_with("object:0 10>")
			and joined.contains("e1 40>10")
			and joined.contains("p1 40>10")
	), joined)
	var blast: Array[Vector2i] = []
	for tile: Vector2i in MapObjects.KEG_BLAST.tiles(Vector2i(3, 1)):
		blast.append(tile)
	var shown: Array[Vector2i] = model.tiles.duplicate()
	shown.sort_custom(MapLayout.is_before)
	blast.sort_custom(MapLayout.is_before)
	_ok("forecast tier 3: its tiles are the keg's 1-tile blast", shown == blast, str(shown))


# A Sapper beside a keg whose blast catches a foe at 15 HP: from a tier 1 keg (10) it sets it off
# for damage alone; from a tier 3 keg (30) it is a certain kill, which the AI decides first.
func _test_sapper_kill_by_tier() -> void:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var decided: PackedStringArray = []
	for tier: int in [1, 3]:
		var world: AiWorld = AiWorld.new(catalog, _rows(8, 4), ForecastRolls.new())
		var marker: MapLayout.Marker = world.session.layout.add_marker(
				OBJECT_SPOT, Vector2i(5, 1), KEG
		)
		marker.keg_tier = tier
		world.session.layout.index_markers()
		MapObjects.place(world.session)
		world.add_enemy("e1", "sapper", Vector2i(1, 1))
		world.add_player("p_near", Vector2i(0, 3))
		world.add_player("p_weak", Vector2i(6, 1))
		world.wound("p_weak", 15)
		var plan: EnemyPlan = world.decide("e1")
		decided.append("t%d %s %s kill %s by %s" % [
			tier,
			EnemyPlan.Kind.find_key(plan.kind),
			plan.target_id,
			plan.is_kill,
			EnemyPlan.Step.find_key(plan.decided_by),
		])
	_same("sapper: a tier 3 keg gives the kill a tier 1 can't", " | ".join(decided), (
		"t1 USE_OBJECT object:0 kill false by ACTION | t3 USE_OBJECT object:0 kill true by KILL"
	))


# Places a unit with TOUGH_HP, so a splash's fact shows its whole amount.
func _add_tough(
		world: ObjectCases.ObjectWorld,
		unit_id: String,
		side: CombatFact.CombatSide,
		tile: Vector2i,
		weapon: String = ""
) -> void:
	var no_tags: Array[String] = []
	world.add_unit(
			unit_id, side, tile, weapon, no_tags, CombatGrid.MovementType.DEFAULT, "", TOUGH_HP
	)


# The darkness erodes object_id in one step, as a chain case starts one.
func _erode(world: ObjectCases.ObjectWorld, object_id: String) -> void:
	var engine: EffectEngine = world.engine()
	engine.begin_step()
	MapObjects.erode(engine, world.state(), object_id)
	engine.drain()


# Every damage taken in world from start on, as "<taker><<source> <amount>", in log order.
func _splashes(world: ObjectCases.ObjectWorld, start: int) -> String:
	return _splashes_of(world.engine(), start)


func _splashes_of(engine: EffectEngine, start: int) -> String:
	var dealt: PackedStringArray = []
	var facts: Array[CombatFact] = engine.fact_log
	for index: int in range(start, facts.size()):
		var fact: CombatFact = facts[index]
		if fact.kind == CombatFact.Kind.DAMAGE_TAKEN:
			dealt.append("%s<%s %d" % [fact.actor_id, fact.target_id, fact.amount])
	return ", ".join(dealt)


# A map scene's root with a 6 by 4 plain terrain layer, for MapLoader.
func _map_root() -> Node2D:
	var root: Node2D = Node2D.new()
	var terrain: TileMapLayer = TileMapLayer.new()
	terrain.name = MapLoader.TERRAIN_LAYER
	terrain.tile_set = TILE_SET
	root.add_child(terrain)
	var plain: Vector2i = _atlas_of(MapLoader.TERRAIN_DATA, "plain")
	for y: int in 4:
		for x: int in 6:
			terrain.set_cell(Vector2i(x, y), 0, plain)
	return root


func _keg_node(terrain: TileMapLayer, tile: Vector2i, tier: int) -> MapMarker:
	var node: MapMarker = MapMarker.new()
	node.kind = MapMarker.Kind.POWDER_KEG
	node.keg_tier = tier
	node.position = terrain.map_to_local(tile)
	return node


func _atlas_of(data_name: String, value: String) -> Vector2i:
	var source: TileSetAtlasSource = TILE_SET.get_source(0) as TileSetAtlasSource
	for i: int in source.get_tiles_count():
		var coords: Vector2i = source.get_tile_id(i)
		if source.get_tile_data(coords, 0).get_custom_data(data_name) == value:
			return coords
	return Vector2i(-1, -1)


# A session on layout with nothing placed, as a mirror or a resumed battle loads a snapshot into.
func _fresh_session(layout: MapLayout) -> CombatSession:
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), ForcedRolls.new(),
			InstanceIdAllocator.new()
	)


# data after a trip through JSON text, as a save file or a network message carries it.
func _through_json(data: Dictionary) -> Dictionary:
	var parsed: Variant = JSON.parse_string(JSON.stringify(data))
	var back: Dictionary = {}
	if parsed is Dictionary:
		back = parsed
	return back


func _rows(width: int, height: int) -> Array[String]:
	var rows: Array[String] = []
	for y: int in height:
		var row: PackedStringArray = []
		for x: int in width:
			row.append("plain")
		rows.append(" ".join(row))
	return rows


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
