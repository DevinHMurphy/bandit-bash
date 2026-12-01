# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     joined_terrain.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

@tool
class_name JoinedTerrain
extends TileMapLayer
## The joined layer of a combat map (RF-066): walls drawn as pieces that join up with their
## neighbours, over the terrain layer, which stays as authored.
##
## A tile whose terrain id names a terrain of [constant JOINED_TILE_SET] gets the piece whose side
## peering bits match which neighbours join it: the same terrain, or a joiner counted as it. A
## joiner ([constant JOINING_OBJECTS]: a closed door, standing stone debris) draws itself as a mark
## or token, so its own tile stays empty here; [method set_joiner] draws its tile and neighbours
## again when it opens or breaks. Nothing joins off the map. Every other tile is empty.[br]
## Cosmetic only: rules, pathing, the AI and saves never read it. It is an internal child of the
## terrain layer, so [MapLoader] and scene saves never see it: [BattleView] adds it, and the
## [code]joined_terrain_preview[/code] editor plugin adds one to an open map scene.
##
## @tutorial(Rebalance and features, RF-066): docs/design/rebalance-and-features.md

# ASSUMPTION: only walls join for now, in Godot_FE's grey stone (P04 questions 43 and 46); pits,
# rivers, cliffs and ocean edges would be further terrains in this tile set.
## The joined pieces. Each terrain set is [constant TileSet.TERRAIN_MODE_MATCH_SIDES]; each of its
## terrains is named by a [member TerrainDefinition.id], the terrain it draws, and needs a piece
## for each of the 16 side combinations.
const JOINED_TILE_SET: TileSet = preload(
		"res://assets/sprites/terrain/joined_terrain_tile_set.tres"
)

# ASSUMPTION: a closed door and standing stone debris (the breakable wall, map-objects.md) count
# as wall for their neighbours, so a wall line runs into them and ends when they open or break
# (P04 question 44). Godot_FE drew a wall's end beside a door; wooden debris and kegs join nothing.
## Map objects that join a terrain while they stand closed: object kind to the terrain id they
## count as ([method joins_as]).
const JOINING_OBJECTS: Dictionary[MapLayout.ObjectKind, String] = {
	MapLayout.ObjectKind.DOOR: "wall",
	MapLayout.ObjectKind.STONE_DEBRIS: "wall",
}

# The four sides a piece joins on, in mask bit order: bit i is set when _SIDES[i] joins.
const _SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const _PEERING_SIDES: Array[TileSet.CellNeighbor] = [
	TileSet.CELL_NEIGHBOR_TOP_SIDE,
	TileSet.CELL_NEIGHBOR_RIGHT_SIDE,
	TileSet.CELL_NEIGHBOR_BOTTOM_SIDE,
	TileSet.CELL_NEIGHBOR_LEFT_SIDE,
]

# How many side masks there are: one per combination of the four sides.
const _MASKS: int = 16

# Each tile's terrain id, as drawn from.
var _terrain_ids: Dictionary[Vector2i, String] = {}

# Each joiner's tile and the terrain id it counts as.
var _joiners: Dictionary[Vector2i, String] = {}

# The piece of each joined terrain id and side mask: key Vector3i(terrain set, terrain, mask),
# value Vector3i(source id, atlas x, atlas y). Built from the tile set's peering bits.
var _pieces: Dictionary[Vector3i, Vector3i] = {}

# Each joined terrain id's Vector2i(terrain set, terrain) in the tile set.
var _terrains: Dictionary[String, Vector2i] = {}

# What reading the tile set found wrong, and what the last draws did.
var _tile_set_problems: PackedStringArray = []
var _problems: PackedStringArray = []


func _init() -> void:
	name = &"JoinedTerrain"
	tile_set = JOINED_TILE_SET
	_read_tile_set()


## Draws [param layout] as a battle starts it: every door and stone debris spot joins, closed and
## standing. Clears what was drawn.
func draw_layout(layout: MapLayout) -> void:
	var joiners: Dictionary[Vector2i, String] = {}
	for marker: MapLayout.Marker in layout.markers_of(MapLayout.MarkerKind.OBJECT_SPOT):
		if JOINING_OBJECTS.has(marker.object_kind):
			joiners[marker.tile] = JOINING_OBJECTS[marker.object_kind]
	draw_tiles(terrain_ids_of(layout), joiners)


## Draws the map scene [param root] as a battle starts it, as [method draw_layout] would draw its
## layout, but read from the scene's tiles and [MapMarker]s without loading a terrain definition
## (in the editor they are placeholders). Clears what was drawn; draws nothing without a terrain
## layer.
func draw_scene(root: Node) -> void:
	var terrain: TileMapLayer = (
			root.get_node_or_null(NodePath(MapLoader.TERRAIN_LAYER)) as TileMapLayer
	)
	var ids: Dictionary[Vector2i, String] = {}
	var joiners: Dictionary[Vector2i, String] = {}
	if terrain != null:
		ids = _custom_strings(terrain, MapLoader.TERRAIN_DATA)
		joiners = _scene_joiners(root, terrain)
	draw_tiles(ids, joiners)


## Draws [param layout] with [param map]'s objects as they stand now ([method joiners_of]). Clears
## what was drawn.
func draw_map(layout: MapLayout, map: MapState) -> void:
	draw_tiles(terrain_ids_of(layout), joiners_of(map))


## Draws every tile of [param terrain_ids] (tile to terrain id) with [param joiners] (tile to the
## terrain id it counts as). Clears what was drawn.
func draw_tiles(
		terrain_ids: Dictionary[Vector2i, String], joiners: Dictionary[Vector2i, String]
) -> void:
	clear()
	_problems.clear()
	_terrain_ids = terrain_ids.duplicate()
	_joiners = joiners.duplicate()
	for tile: Vector2i in _terrain_ids:
		_draw_tile(tile)


## Makes [param tile] a joiner counted as [param terrain_id], or no joiner when it is empty, and
## draws it and its four neighbours again.
func set_joiner(tile: Vector2i, terrain_id: String) -> void:
	if terrain_id.is_empty():
		_joiners.erase(tile)
	else:
		_joiners[tile] = terrain_id
	_draw_tile(tile)
	for side: Vector2i in _SIDES:
		_draw_tile(tile + side)


## Each joiner's tile and the terrain id it counts as: a copy.
func joiners() -> Dictionary[Vector2i, String]:
	return _joiners.duplicate()


## What went wrong reading the tile set or drawing since the last full draw: a terrain set in
## another mode, or a side combination with no piece. Empty when all is well.
func problems() -> PackedStringArray:
	var found: PackedStringArray = _tile_set_problems.duplicate()
	found.append_array(_problems)
	return found


## Every terrain id this layer joins, sorted.
func joined_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray(_terrains.keys())
	ids.sort()
	return ids


# Draws tile from its terrain and its neighbours': empty unless its terrain joins and it is no
# joiner; a problem when the tile set has no piece for its sides.
func _draw_tile(tile: Vector2i) -> void:
	var terrain_id: String = _terrain_ids.get(tile, "")
	if _joiners.has(tile) or not _terrains.has(terrain_id):
		erase_cell(tile)
		return
	var mask: int = 0
	for i: int in _SIDES.size():
		if _join_id(tile + _SIDES[i]) == terrain_id:
			mask |= 1 << i
	var terrain: Vector2i = _terrains[terrain_id]
	var key: Vector3i = Vector3i(terrain.x, terrain.y, mask)
	if not _pieces.has(key):
		erase_cell(tile)
		_problems.append("no %s piece joining sides %d at %s" % [terrain_id, mask, tile])
		return
	var piece: Vector3i = _pieces[key]
	set_cell(tile, piece.x, Vector2i(piece.y, piece.z))


# The terrain id tile joins as: its joiner's, else its terrain's; empty off the map.
func _join_id(tile: Vector2i) -> String:
	if _joiners.has(tile):
		return _joiners[tile]
	# ASSUMPTION: nothing joins off the map, so a wall at the edge ends there (P04 question 47).
	return _terrain_ids.get(tile, "")


# Indexes the tile set's pieces by terrain and side mask, from their peering bits. The first piece
# in source and atlas order wins a mask that two share.
func _read_tile_set() -> void:
	for terrain_set: int in tile_set.get_terrain_sets_count():
		if tile_set.get_terrain_set_mode(terrain_set) != TileSet.TERRAIN_MODE_MATCH_SIDES:
			_tile_set_problems.append("terrain set %d doesn't match sides" % [terrain_set])
			continue
		for terrain: int in tile_set.get_terrains_count(terrain_set):
			_terrains[tile_set.get_terrain_name(terrain_set, terrain)] = Vector2i(
					terrain_set, terrain
			)
	for i: int in tile_set.get_source_count():
		var source_id: int = tile_set.get_source_id(i)
		var atlas: TileSetAtlasSource = tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas == null:
			continue
		for t: int in atlas.get_tiles_count():
			var coords: Vector2i = atlas.get_tile_id(t)
			_index_piece(source_id, coords, atlas.get_tile_data(coords, 0))
	for terrain_id: String in _terrains:
		var terrain: Vector2i = _terrains[terrain_id]
		for mask: int in _MASKS:
			if not _pieces.has(Vector3i(terrain.x, terrain.y, mask)):
				_tile_set_problems.append("no %s piece joining sides %d" % [terrain_id, mask])


func _index_piece(source_id: int, coords: Vector2i, data: TileData) -> void:
	if data == null or data.terrain_set < 0 or data.terrain < 0:
		return
	if tile_set.get_terrain_set_mode(data.terrain_set) != TileSet.TERRAIN_MODE_MATCH_SIDES:
		return
	var mask: int = 0
	for i: int in _PEERING_SIDES.size():
		if data.get_terrain_peering_bit(_PEERING_SIDES[i]) == data.terrain:
			mask |= 1 << i
	var key: Vector3i = Vector3i(data.terrain_set, data.terrain, mask)
	if not _pieces.has(key):
		_pieces[key] = Vector3i(source_id, coords.x, coords.y)


## Each tile of [param layout] and its terrain id.
static func terrain_ids_of(layout: MapLayout) -> Dictionary[Vector2i, String]:
	var ids: Dictionary[Vector2i, String] = {}
	for tile: Vector2i in layout.tiles():
		ids[tile] = layout.terrain_at(tile).id
	return ids


## Each joiner of [param map] as it stands now, tile to the terrain id it counts as
## ([method joins_as]).
static func joiners_of(map: MapState) -> Dictionary[Vector2i, String]:
	var found: Dictionary[Vector2i, String] = {}
	for placed: MapState.ObjectState in map.objects.values():
		var terrain_id: String = joins_as(placed)
		if not terrain_id.is_empty():
			found[placed.tile] = terrain_id
	return found


# The joiners of a map scene at battle start: its marker layers' door and stone debris tiles, and
# each tile a door MapMarker covers, on the terrain layer's map.
static func _scene_joiners(root: Node, terrain: TileMapLayer) -> Dictionary[Vector2i, String]:
	var found: Dictionary[Vector2i, String] = {}
	for child: Node in root.get_children():
		var layer: TileMapLayer = child as TileMapLayer
		if layer == null or layer == terrain:
			continue
		var markers: Dictionary[Vector2i, String] = _custom_strings(layer, MapLoader.MARKER_DATA)
		for tile: Vector2i in markers:
			var kind: MapLayout.ObjectKind = MapLoader.OBJECTS.get(
					markers[tile], MapLayout.ObjectKind.NONE
			)
			if JOINING_OBJECTS.has(kind) and terrain.get_cell_source_id(tile) >= 0:
				found[tile] = JOINING_OBJECTS[kind]
	for node: Node in root.find_children("*", "Node2D", true, false):
		var marker: MapMarker = node as MapMarker
		if marker == null or not MapMarker.OBJECT_KINDS.has(marker.kind):
			continue
		var kind: MapLayout.ObjectKind = MapMarker.OBJECT_KINDS[marker.kind]
		if not JOINING_OBJECTS.has(kind):
			continue
		var size: Vector2i = Vector2i.ONE
		if marker.kind == MapMarker.Kind.DOOR:
			size = marker.door_tiles_size()
		var corner: Vector2i = marker.tile_on(terrain)
		for y: int in size.y:
			for x: int in size.x:
				var tile: Vector2i = corner + Vector2i(x, y)
				if terrain.get_cell_source_id(tile) >= 0:
					found[tile] = JOINING_OBJECTS[kind]
	return found


# Each used cell of layer with a string in custom data layer data_name, and that string.
static func _custom_strings(layer: TileMapLayer, data_name: String) -> Dictionary[Vector2i, String]:
	var found: Dictionary[Vector2i, String] = {}
	if layer.tile_set == null or layer.tile_set.get_custom_data_layer_by_name(data_name) < 0:
		return found
	for tile: Vector2i in layer.get_used_cells():
		var value: Variant = layer.get_cell_tile_data(tile).get_custom_data(data_name)
		if value is String and not (value as String).is_empty():
			found[tile] = value
	return found


## The terrain id [param placed] counts as for its neighbours: its [constant JOINING_OBJECTS]
## entry while it is closed and standing; empty once a door is open or a breakable broken.
static func joins_as(placed: MapState.ObjectState) -> String:
	if placed.is_destroyed or (placed.kind == MapLayout.ObjectKind.DOOR and placed.is_open):
		return ""
	return JOINING_OBJECTS.get(placed.kind, "")
