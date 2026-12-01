# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     joined_terrain_preview.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

@tool
extends EditorPlugin
## Shows an open combat map's joined walls in the editor (RF-066), as a battle starts them: a
## [JoinedTerrain] over its terrain layer as an internal child, so it is never saved into the scene
## and no map scene holds a node for it. A scene is a combat map when its [code]Terrain[/code]
## layer's tile set has the terrain custom data ([MapLoader]). Drawn again whenever one of the
## scene's tile layers changes (terrain painted, door or debris tiles placed); a moved [MapMarker]
## door shows at the next such change, or when the scene is opened again.
##
## @tutorial(Rebalance and features, RF-066): docs/design/rebalance-and-features.md

# ASSUMPTION: this plugin, enabled in project.godot, is how map authors see joined walls; the maps
# share no base a @tool script could sit on (P04 question 45).

# The open map scene, its tile layers watched for changes and the preview over its terrain layer;
# empty while the open scene isn't a combat map.
var _root: Node = null
var _layers: Array[TileMapLayer] = []
var _preview: JoinedTerrain = null

var _is_redraw_queued: bool = false


func _enter_tree() -> void:
	scene_changed.connect(_on_scene_changed)
	_on_scene_changed(EditorInterface.get_edited_scene_root())


func _exit_tree() -> void:
	scene_changed.disconnect(_on_scene_changed)
	_detach()


func _on_scene_changed(scene_root: Node) -> void:
	_detach()
	if scene_root == null:
		return
	var terrain: TileMapLayer = (
			scene_root.get_node_or_null(NodePath(MapLoader.TERRAIN_LAYER)) as TileMapLayer
	)
	if (
			terrain == null
			or terrain.tile_set == null
			or terrain.tile_set.get_custom_data_layer_by_name(MapLoader.TERRAIN_DATA) < 0
	):
		return
	_root = scene_root
	_preview = JoinedTerrain.new()
	terrain.add_child(_preview, false, Node.INTERNAL_MODE_BACK)
	for child: Node in scene_root.get_children():
		var layer: TileMapLayer = child as TileMapLayer
		if layer != null:
			layer.changed.connect(_on_layer_changed)
			_layers.append(layer)
	_redraw()


# Several cells change at once while painting: one redraw per frame.
func _on_layer_changed() -> void:
	if _is_redraw_queued:
		return
	_is_redraw_queued = true
	_redraw.call_deferred()


func _redraw() -> void:
	_is_redraw_queued = false
	if not is_instance_valid(_root) or not is_instance_valid(_preview):
		return
	# Not through MapLoader: in the editor terrain definitions load as placeholders.
	_preview.draw_scene(_root)


func _detach() -> void:
	for layer: TileMapLayer in _layers:
		if is_instance_valid(layer) and layer.changed.is_connected(_on_layer_changed):
			layer.changed.disconnect(_on_layer_changed)
	_layers.clear()
	if is_instance_valid(_preview):
		_preview.queue_free()
	_preview = null
	_root = null
