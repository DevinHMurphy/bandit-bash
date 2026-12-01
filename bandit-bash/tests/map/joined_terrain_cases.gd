# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     joined_terrain_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## [JoinedTerrain] cases for tests/map/run_all.gd (RF-066): the tile set has a wall piece for each
## of the 16 side combinations; a straight wall, a corner, a T, an end and a lone wall pick their
## pieces; terrain that doesn't join draws nothing; a joiner (a closed door) joins its walls, and
## opening it redraws them as ends and touches nothing else; a layout's closed doors and stone
## debris join and wooden debris doesn't; [method JoinedTerrain.joins_as] by object state; every
## shipped map draws its layer with no problem, exactly on its wall tiles, its door and stone debris
## spots joining; the editor's draw from each map scene matches the battle's from its layout; and a
## layer under a map's terrain layer changes nothing [MapLoader] reads.[br]
## Maps are rows of terrain ids, one word per tile, as the other map cases write them.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "map"

const MAPS_DIR: String = "res://maps/"
const MAP_FOLDERS: PackedStringArray = ["standard", "key", "boss"]

# The pieces of joined_walls.png by the sides they join (art-sources.md, Joined walls).
const LONE: Vector2i = Vector2i(0, 0)
const END_EAST: Vector2i = Vector2i(1, 0)
const STRAIGHT_EAST_WEST: Vector2i = Vector2i(2, 0)
const END_WEST: Vector2i = Vector2i(3, 0)
const END_SOUTH: Vector2i = Vector2i(0, 1)
const CORNER_SOUTH_WEST: Vector2i = Vector2i(2, 1)
const CROSS: Vector2i = Vector2i(3, 1)
const STRAIGHT_NORTH_SOUTH: Vector2i = Vector2i(0, 2)
const CORNER_NORTH_WEST: Vector2i = Vector2i(2, 2)
const END_NORTH: Vector2i = Vector2i(0, 3)
const T_NORTH_EAST_SOUTH: Vector2i = Vector2i(3, 3)

# The door and stone debris spots of the shipped maps that sit in a wall line (map scenes).
const MAP_JOINERS: Dictionary[String, Array] = {
	"old_mill": [Vector2i(3, 4), Vector2i(8, 3)],
	"gatehouse": [Vector2i(10, 2)],
	"hall": [Vector2i(2, 3)],
}

var _check: Callable


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_test_tile_set()
	_test_shapes()
	_test_not_joined()
	_test_joiner()
	_test_layout_joiners()
	_test_joins_as()
	_test_shipped_maps()
	_test_scene_matches_layout()
	_test_loader_unchanged()


func _test_tile_set() -> void:
	var layer: JoinedTerrain = JoinedTerrain.new()
	_check.call("joined: the tile set has a wall piece for each of the 16 side combinations", (
			layer.problems().is_empty() and layer.joined_ids() == PackedStringArray(["wall"])
	), "%s; joins %s" % ["; ".join(layer.problems()), layer.joined_ids()])
	layer.free()


func _test_shapes() -> void:
	var layer: JoinedTerrain = _drawn([
		"wall  wall  wall  plain plain",
		"plain plain wall  plain wall",
		"plain plain wall  wall  wall",
		"plain plain wall  plain wall",
		"wall  plain plain plain plain",
	])
	_same_piece("joined: a straight wall's middle joins east and west", layer, Vector2i(1, 0), (
			STRAIGHT_EAST_WEST
	))
	_same_piece("joined: a straight wall's middle joins north and south", layer, Vector2i(2, 1), (
			STRAIGHT_NORTH_SOUTH
	))
	_same_piece("joined: a corner joins south and west", layer, Vector2i(2, 0), CORNER_SOUTH_WEST)
	_same_piece("joined: a T joins north, east and south", layer, Vector2i(2, 2), (
			T_NORTH_EAST_SOUTH
	))
	var cross: JoinedTerrain = _drawn([
		"plain wall  plain",
		"wall  wall  wall",
		"plain wall  plain",
	])
	_same_piece("joined: a cross joins every side", cross, Vector2i(1, 1), CROSS)
	cross.free()
	_same_piece("joined: an end joins east only", layer, Vector2i(0, 0), END_EAST)
	_same_piece("joined: an end joins north only", layer, Vector2i(2, 3), END_NORTH)
	_same_piece("joined: an end joins south only", layer, Vector2i(4, 1), END_SOUTH)
	_same_piece("joined: a lone wall joins nothing", layer, Vector2i(0, 4), LONE)
	_same_piece("joined: a wall at the map's edge doesn't join off the map", layer, (
			Vector2i(4, 3)
	), END_NORTH)
	_check.call("joined: no problem drawing", layer.problems().is_empty(), (
			"; ".join(layer.problems())
	))
	layer.free()


func _test_not_joined() -> void:
	var rows: Array[String] = [
		"plain floor river pillar cliff",
		"wall  ruins pit   mountain spiked_wall",
	]
	var layer: JoinedTerrain = _drawn(rows)
	var used: Array[Vector2i] = layer.get_used_cells()
	_check.call("joined: terrain that doesn't join draws nothing; a wall next to it draws alone", (
			used.size() == 1
			and used[0] == Vector2i(0, 1)
			and layer.get_cell_atlas_coords(Vector2i(0, 1)) == LONE
			and layer.problems().is_empty()
	), "drawn on %s" % [used])
	layer.free()


# A closed door in a wall line joins both walls; opening it redraws them as ends, leaves its own
# tile empty and every other piece as it was; closing it joins them again.
func _test_joiner() -> void:
	var rows: Array[String] = [
		"wall  wall  floor wall  wall",
		"plain plain plain plain wall",
	]
	var door: Vector2i = Vector2i(2, 0)
	var layer: JoinedTerrain = _drawn(rows, {door: "wall"})
	var far: Vector2i = layer.get_cell_atlas_coords(Vector2i(4, 1))
	_check.call("joined: walls run into a closed door, which draws nothing itself", (
			layer.get_cell_atlas_coords(Vector2i(1, 0)) == STRAIGHT_EAST_WEST
			and layer.get_cell_atlas_coords(Vector2i(3, 0)) == STRAIGHT_EAST_WEST
			and layer.get_cell_source_id(door) == -1
	), _pieces_text(layer, [Vector2i(1, 0), door, Vector2i(3, 0)]))
	layer.set_joiner(door, "")
	_check.call("joined: an opened door's walls are redrawn as ends", (
			layer.get_cell_atlas_coords(Vector2i(1, 0)) == END_WEST
			and layer.get_cell_atlas_coords(Vector2i(3, 0)) == END_EAST
			and layer.get_cell_source_id(door) == -1
			and layer.joiners().is_empty()
	), _pieces_text(layer, [Vector2i(1, 0), door, Vector2i(3, 0)]))
	_check.call("joined: a piece away from the door is untouched", (
			layer.get_cell_atlas_coords(Vector2i(4, 1)) == far
			and layer.get_cell_atlas_coords(Vector2i(0, 0)) == END_EAST
	), _pieces_text(layer, [Vector2i(0, 0), Vector2i(4, 1)]))
	layer.set_joiner(door, "wall")
	_check.call("joined: the door closed again joins its walls again", (
			layer.get_cell_atlas_coords(Vector2i(1, 0)) == STRAIGHT_EAST_WEST
			and layer.get_cell_atlas_coords(Vector2i(3, 0)) == STRAIGHT_EAST_WEST
			and layer.problems().is_empty()
	), _pieces_text(layer, [Vector2i(1, 0), Vector2i(3, 0)]))
	layer.free()


func _test_layout_joiners() -> void:
	var layout: MapLayout = _layout([
		"wall  plain wall  plain wall  plain wall",
	])
	layout.add_marker(MapLayout.MarkerKind.OBJECT_SPOT, Vector2i(1, 0), MapLayout.ObjectKind.DOOR)
	layout.add_marker(
			MapLayout.MarkerKind.OBJECT_SPOT, Vector2i(3, 0), MapLayout.ObjectKind.STONE_DEBRIS
	)
	layout.add_marker(
			MapLayout.MarkerKind.OBJECT_SPOT, Vector2i(5, 0), MapLayout.ObjectKind.WOODEN_DEBRIS
	)
	layout.index_markers()
	var layer: JoinedTerrain = JoinedTerrain.new()
	layer.draw_layout(layout)
	var expected: Dictionary[Vector2i, String] = {
		Vector2i(1, 0): "wall",
		Vector2i(3, 0): "wall",
	}
	_check.call("joined: at battle start a door and stone debris join, wooden debris doesn't", (
			layer.joiners() == expected
			and layer.get_cell_atlas_coords(Vector2i(2, 0)) == STRAIGHT_EAST_WEST
			and layer.get_cell_atlas_coords(Vector2i(4, 0)) == END_WEST
			and layer.get_cell_atlas_coords(Vector2i(6, 0)) == LONE
	), "%s; %s" % [
		layer.joiners(), _pieces_text(layer, [Vector2i(2, 0), Vector2i(4, 0), Vector2i(6, 0)]),
	])
	layer.free()


func _test_joins_as() -> void:
	var door: MapState.ObjectState = _object(MapLayout.ObjectKind.DOOR)
	var closed: String = JoinedTerrain.joins_as(door)
	door.is_open = true
	var opened: String = JoinedTerrain.joins_as(door)
	var stone: MapState.ObjectState = _object(MapLayout.ObjectKind.STONE_DEBRIS)
	var standing: String = JoinedTerrain.joins_as(stone)
	stone.is_destroyed = true
	var broken: String = JoinedTerrain.joins_as(stone)
	var keg: String = JoinedTerrain.joins_as(_object(MapLayout.ObjectKind.POWDER_KEG))
	var chest: String = JoinedTerrain.joins_as(_object(MapLayout.ObjectKind.CHEST))
	_check.call("joined: a closed door and standing stone debris are wall; nothing else is", (
			closed == "wall"
			and opened.is_empty()
			and standing == "wall"
			and broken.is_empty()
			and keg.is_empty()
			and chest.is_empty()
	), "door %s / %s, stone %s / %s, keg %s, chest %s" % [
		closed, opened, standing, broken, keg, chest,
	])


# Every map under MAP_FOLDERS: its layer draws with no problem, a piece on each wall tile that
# isn't a joiner and nothing else, and its door and stone debris spots join.
func _test_shipped_maps() -> void:
	var paths: PackedStringArray = _map_paths()
	var wrong: PackedStringArray = []
	for path: String in paths:
		var definition: CombatMapDefinition = load(path) as CombatMapDefinition
		var layout: MapLayout = null if definition == null else MapLoader.load_layout(definition)
		if layout == null:
			wrong.append("%s doesn't load" % [path])
			continue
		var layer: JoinedTerrain = JoinedTerrain.new()
		layer.draw_layout(layout)
		var walls: Array[Vector2i] = []
		for tile: Vector2i in layout.tiles():
			if layout.terrain_at(tile).id == "wall" and not layer.joiners().has(tile):
				walls.append(tile)
		walls.sort_custom(MapLayout.is_before)
		var used: Array[Vector2i] = layer.get_used_cells()
		used.sort_custom(MapLayout.is_before)
		if not layer.problems().is_empty():
			wrong.append("%s: %s" % [definition.id, "; ".join(layer.problems())])
		if used != walls:
			wrong.append("%s draws on %s, walls are %s" % [definition.id, used, walls])
		for joiner: Vector2i in MAP_JOINERS.get(definition.id, []):
			if not layer.joiners().has(joiner):
				wrong.append("%s: %s doesn't join" % [definition.id, joiner])
		layer.free()
	_check.call("joined: every shipped map draws its layer exactly on its walls, no problem", (
			paths.size() >= MAP_JOINERS.size() and wrong.is_empty()
	), "%d maps; %s" % [paths.size(), "; ".join(wrong)])


# The editor plugin's draw, from a map scene's tiles and markers with no terrain definition
# loaded, draws every shipped map exactly as the battle's draw from its layout does.
func _test_scene_matches_layout() -> void:
	var wrong: PackedStringArray = []
	var paths: PackedStringArray = _map_paths()
	for path: String in paths:
		var definition: CombatMapDefinition = load(path) as CombatMapDefinition
		var layout: MapLayout = null if definition == null else MapLoader.load_layout(definition)
		if layout == null:
			wrong.append("%s doesn't load" % [path])
			continue
		var from_layout: JoinedTerrain = JoinedTerrain.new()
		from_layout.draw_layout(layout)
		var root: Node = definition.scene.instantiate()
		var from_scene: JoinedTerrain = JoinedTerrain.new()
		from_scene.draw_scene(root)
		if (
				_drawn_text(from_scene) != _drawn_text(from_layout)
				or from_scene.joiners() != from_layout.joiners()
		):
			wrong.append("%s: scene %s, layout %s" % [
				definition.id, from_scene.joiners(), from_layout.joiners(),
			])
		root.free()
		from_layout.free()
		from_scene.free()
	_check.call("joined: the editor's draw from a scene matches the battle's from its layout", (
			not paths.is_empty() and wrong.is_empty()
	), "; ".join(wrong))


# A layer drawn under a map's terrain layer, as BattleView and the editor plugin put it, changes
# nothing MapLoader reads: the same terrain on each tile, the same markers and the same problems.
func _test_loader_unchanged() -> void:
	var wrong: PackedStringArray = []
	var paths: PackedStringArray = _map_paths()
	for path: String in paths:
		var definition: CombatMapDefinition = load(path) as CombatMapDefinition
		if definition == null or definition.scene == null:
			wrong.append("%s doesn't load" % [path])
			continue
		var root: Node = definition.scene.instantiate()
		var before: String = _layout_text(MapLoader.from_scene(root, definition.id))
		var terrain: Node = root.get_node(NodePath(MapLoader.TERRAIN_LAYER))
		var layer: JoinedTerrain = JoinedTerrain.new()
		terrain.add_child(layer, false, Node.INTERNAL_MODE_BACK)
		layer.draw_layout(MapLoader.from_scene(root, definition.id))
		var after: String = _layout_text(MapLoader.from_scene(root, definition.id))
		if before != after or terrain.get_children().has(layer):
			wrong.append(definition.id)
		root.free()
	_check.call("joined: a layer under a map's terrain layer changes nothing the loader reads", (
			not paths.is_empty() and wrong.is_empty()
	), ", ".join(wrong))


# A layer drawn from rows, with joiners (tile to terrain id).
func _drawn(
		rows: Array[String], joiners: Dictionary[Vector2i, String] = {}
) -> JoinedTerrain:
	var ids: Dictionary[Vector2i, String] = {}
	for y: int in rows.size():
		var words: PackedStringArray = rows[y].split(" ", false)
		for x: int in words.size():
			ids[Vector2i(x, y)] = words[x]
	var layer: JoinedTerrain = JoinedTerrain.new()
	layer.draw_tiles(ids, joiners)
	return layer


# A layout of rows, each word a terrain definition id.
func _layout(rows: Array[String]) -> MapLayout:
	var layout: MapLayout = MapLayout.new()
	for y: int in rows.size():
		var words: PackedStringArray = rows[y].split(" ", false)
		for x: int in words.size():
			var definition: TerrainDefinition = MapLoader.load_terrain(words[x])
			layout.set_terrain(Vector2i(x, y), MapLayout.Terrain.from_definition(definition))
	return layout


func _object(kind: MapLayout.ObjectKind) -> MapState.ObjectState:
	var placed: MapState.ObjectState = MapState.ObjectState.new()
	placed.kind = kind
	placed.tile = Vector2i.ZERO
	return placed


func _same_piece(case_name: String, layer: JoinedTerrain, tile: Vector2i, piece: Vector2i) -> void:
	var drawn: Vector2i = layer.get_cell_atlas_coords(tile)
	_check.call(case_name, drawn == piece and layer.get_cell_source_id(tile) == 0, (
			"%s draws %s, not %s" % [tile, drawn, piece]
	))


# Every drawn cell of layer and its piece, in row order.
static func _drawn_text(layer: JoinedTerrain) -> String:
	var used: Array[Vector2i] = layer.get_used_cells()
	used.sort_custom(MapLayout.is_before)
	return _pieces_text(layer, used)


static func _pieces_text(layer: JoinedTerrain, tiles: Array[Vector2i]) -> String:
	var parts: PackedStringArray = []
	for tile: Vector2i in tiles:
		parts.append("%s %s" % [tile, layer.get_cell_atlas_coords(tile)])
	return ", ".join(parts)


# Every map definition under MAP_FOLDERS, sorted.
static func _map_paths() -> PackedStringArray:
	var paths: PackedStringArray = []
	for folder: String in MAP_FOLDERS:
		var dir_path: String = MAPS_DIR.path_join(folder)
		for file: String in ResourceLoader.list_directory(dir_path):
			if file.ends_with(".tres"):
				paths.append(dir_path.path_join(file))
	paths.sort()
	return paths


# Everything MapLoader read from a scene, as text: each tile's terrain, each marker, the problems.
static func _layout_text(layout: MapLayout) -> String:
	if layout == null:
		return "no layout"
	var lines: PackedStringArray = []
	for tile: Vector2i in layout.tiles():
		lines.append("%s %s" % [tile, layout.terrain_at(tile).id])
	for marker: MapLayout.Marker in layout.markers:
		lines.append("marker %d %s %d %d %d %d" % [
			marker.kind, marker.tile, marker.object_kind, marker.index, marker.group_id,
			marker.keg_tier,
		])
	lines.append_array(layout.problems)
	return "\n".join(lines)
