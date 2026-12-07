# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     army_strip.gd
# Author:
# Created:  December 5, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name ArmyStrip
extends PanelContainer
## A saved army's sprites in a row on an inset panel, standing on its floor: the commander, the
## first type id, at [member commander_size], the rest at [member unit_size]. An army too wide for
## the strip shrinks as a whole, so 8 units fit a Save Select card. Draws what it is given
## ([method show_army]), the saved [member CampaignData.RunSummary.army_type_ids]; takes no input
## or focus. A type the [member sprites] table lacks keeps its place, blank.

## Each unit type's map sprite.[br]
## [b]Unset:[/b] every place is blank.
@export var sprites: UnitSpriteTable = null

## The commander's sprite side, the first type id's. [b]Units:[/b] base units; a multiple of the
## 32-unit sprite draws it crisply.
@export_range(16, 128, 4) var commander_size: int = 96:
	set(value):
		commander_size = value
		if not is_node_ready():
			return
		_fit()

## Every other unit's sprite side. [b]Units:[/b] base units.
@export_range(16, 96, 4) var unit_size: int = 48:
	set(value):
		unit_size = value
		if not is_node_ready():
			return
		_fit()

var _type_ids: PackedStringArray = []

# Holds the row without taking its width, so a wide army never widens the strip.
@onready var _holder: Control = %Holder
@onready var _row: HBoxContainer = %Row


func _ready() -> void:
	_holder.resized.connect(_fit)
	_fit()


## Shows the army of [param type_ids], the commander first; an empty list shows an empty strip.
func show_army(type_ids: PackedStringArray) -> void:
	_type_ids = type_ids
	for child: Node in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	for type_id: String in type_ids:
		var sprite: TextureRect = TextureRect.new()
		sprite.texture = sprites.sprite_for(type_id) if sprites != null else null
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.size_flags_vertical = Control.SIZE_SHRINK_END
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sprite.tooltip_text = RunSummaryText.unit_name(type_id)
		_row.add_child(sprite)
	_fit()


## The type ids shown, the commander first.
func get_type_ids() -> PackedStringArray:
	return _type_ids


## How many sprites show.
func get_sprite_count() -> int:
	return _row.get_child_count()


## The side each sprite is drawn at, in order, after any shrink to fit; for tests.
func get_sprite_sizes() -> PackedInt32Array:
	var sides: PackedInt32Array = []
	for child: Node in _row.get_children():
		var sprite: Control = child as Control
		if sprite != null:
			sides.append(int(sprite.custom_minimum_size.x))
	return sides


# Sizes the sprites: the commander and the rest at their sides, all scaled down together when the
# row would be wider than the strip's inside. The strip stands as tall as the commander.
func _fit() -> void:
	_holder.custom_minimum_size = Vector2(0.0, commander_size)
	var count: int = _row.get_child_count()
	if count == 0:
		return
	var gaps: int = _row.get_theme_constant(&"separation") * (count - 1)
	var wanted: int = commander_size + unit_size * (count - 1) + gaps
	var inside: float = _holder.size.x
	var factor: float = 1.0
	if inside > 0.0 and wanted > inside:
		factor = maxf((inside - gaps) / float(wanted - gaps), 0.0)
	for i: int in count:
		var sprite: Control = _row.get_child(i) as Control
		var side: int = commander_size if i == 0 else unit_size
		var shown: int = int(floorf(side * factor))
		sprite.custom_minimum_size = Vector2(shown, shown)
