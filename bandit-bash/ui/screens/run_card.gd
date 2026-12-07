# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_card.gd
# Author:
# Created:  December 4, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name RunCard
extends PanelContainer
## The solo run on the Main Menu, as of its last save: where it was saved, the commander's sprite
## in its well, name and level, the floor, gold and army size in [StatTile]s set as wells, and
## each army sprite in a well of its own. No heirlooms: the run header's heirloom bar shows them
## once the run opens. A run saved before the summary existed
## ([method CampaignData.RunSummary.is_empty]) shows the floor alone until its next save. Shows
## what it is given ([method show_run]); takes no input or focus.

# The theme type of each army sprite's well; its margins make a 40-unit sprite a 44-unit well.
const _ARMY_WELL_TYPE: StringName = &"SpriteWellPanel"

## Each unit type's map sprite, for the commander and the army.[br]
## [b]Unset:[/b] no sprites show.
@export var sprites: UnitSpriteTable = null

## The side of each army sprite, in base units; its well adds the [code]SpriteWellPanel[/code]
## margins (44 for 40). The commander's sprite is sized in the scene.
@export_range(16, 96, 4) var sprite_size: int = 40

@onready var _stop_label: Label = %Stop
@onready var _commander_row: Control = %CommanderRow
@onready var _commander_sprite: TextureRect = %CommanderSprite
@onready var _commander_name: Label = %CommanderName
@onready var _commander_line: Label = %CommanderLine
@onready var _floor_tile: StatTile = %FloorTile
@onready var _gold_tile: StatTile = %GoldTile
@onready var _army_tile: StatTile = %ArmyTile
@onready var _army_sprites: HBoxContainer = %ArmySprites


## Shows [param summary] on floor [param floor_number] of [param floor_count] (0: no count).
func show_run(summary: CampaignData.RunSummary, floor_number: int, floor_count: int) -> void:
	var count_suffix: String = "/ %d" % [floor_count] if floor_count > 0 else ""
	_floor_tile.show_stat("Floor", str(floor_number), count_suffix)
	var has_detail: bool = not summary.is_empty()
	_stop_label.visible = has_detail
	_commander_row.visible = has_detail
	_gold_tile.visible = has_detail
	_army_tile.visible = has_detail
	_army_sprites.visible = has_detail
	if not has_detail:
		return
	_stop_label.text = RunSummaryText.saved_at(summary.stop)
	_commander_sprite.texture = _sprite_of(summary.commander_type_id)
	_commander_name.text = RunSummaryText.unit_name(summary.commander_type_id)
	_commander_line.text = RunSummaryText.commander_line(summary.commander_type_id, summary.level)
	_gold_tile.show_stat("Gold", str(summary.gold))
	_army_tile.show_stat("Army", str(summary.army_type_ids.size()), "/ %d" % [summary.army_size])
	for child: Node in _army_sprites.get_children():
		_army_sprites.remove_child(child)
		child.queue_free()
	for type_id: String in summary.army_type_ids:
		var well: PanelContainer = PanelContainer.new()
		well.theme_type_variation = _ARMY_WELL_TYPE
		well.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sprite: TextureRect = TextureRect.new()
		sprite.texture = _sprite_of(type_id)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.custom_minimum_size = Vector2(sprite_size, sprite_size)
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sprite.tooltip_text = RunSummaryText.unit_name(type_id)
		well.add_child(sprite)
		_army_sprites.add_child(well)


## The commander's name shown; empty before [method show_run] or for a run with no summary.
func get_commander_name() -> String:
	return _commander_name.text if _commander_row.visible else ""


## The text of the tile named [param stat_name] ("Floor", "Gold", "Army"); empty when hidden.
func get_tile_text(stat_name: String) -> String:
	var tiles: Array[StatTile] = [_floor_tile, _gold_tile, _army_tile]
	for tile: StatTile in tiles:
		if tile.label_text != stat_name or not tile.visible:
			continue
		if tile.suffix_text.is_empty():
			return tile.value_text
		return "%s %s" % [tile.value_text, tile.suffix_text]
	return ""


## Where the run was saved, as shown; empty while hidden.
func get_stop_text() -> String:
	return _stop_label.text if _stop_label.visible else ""


## How many army sprites show, one per well.
func get_army_sprite_count() -> int:
	return _army_sprites.get_child_count() if _army_sprites.visible else 0


func _sprite_of(type_id: String) -> Texture2D:
	return sprites.sprite_for(type_id) if sprites != null else null
