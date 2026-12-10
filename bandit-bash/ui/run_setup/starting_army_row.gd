# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     starting_army_row.gd
# Author:
# Created:  November 30, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name StartingArmyRow
extends HBoxContainer
## A commander's starting army in one row of wells ([code]UnitWellPanel[/code], [code]bg[/code]
## inside a [code]panel[/code] edge), as the New Run board draws them: each unit type's map sprite
## over its name, set on the well's floor, in the army's order. Shows what it is given and holds
## no rules. Reads no input action.

# The edge of the map sprites, 32 × 32.
const _SPRITE_SIDE: float = 32.0

# The space between a sprite and its name in a well, as the board draws it.
const _WELL_GAP: int = 4

## The unit sprites by unit type, as the board's tokens draw them.[br]
## [b]Unset:[/b] each unit shows its name only.
@export var sprites: UnitSpriteTable = null

## How many times each 32 × 32 sprite is drawn larger, with nearest filtering.[br]
## [b]Units:[/b] a whole multiple, so pixels stay square.
@export_range(1, 4) var sprite_scale: int = 2 # ASSUMPTION: (P24 603) ×2 kept, the board's art 60

## Each well's least width, so short names give wells alike.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] each well as wide as its name or sprite.
@export_range(0.0, 400.0, 1.0) var tile_width: float = 120.0

## Each well's least height; a sprite and name taller than it grow it.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] each well as tall as its sprite and name.
@export_range(0.0, 400.0, 1.0) var tile_height: float = 96.0


## Shows a unit of each of [param type_ids], named by [param names] in the same order.
func show_army(type_ids: PackedStringArray, names: PackedStringArray) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var side: float = _SPRITE_SIDE * float(sprite_scale)
	for i: int in type_ids.size():
		var tile: PanelContainer = PanelContainer.new()
		tile.theme_type_variation = &"UnitWellPanel"
		tile.custom_minimum_size = Vector2(tile_width, tile_height)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var token: VBoxContainer = VBoxContainer.new()
		token.alignment = BoxContainer.ALIGNMENT_END
		token.add_theme_constant_override(&"separation", _WELL_GAP)
		token.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(token)
		var sprite: TextureRect = TextureRect.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.custom_minimum_size = Vector2(side, side)
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sprite.texture = sprites.sprite_for(type_ids[i]) if sprites != null else null
		token.add_child(sprite)
		var name_label: Label = Label.new()
		name_label.theme_type_variation = &"SmallLabel"
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.text = names[i] if i < names.size() else type_ids[i]
		token.add_child(name_label)
		add_child(tile)


## The unit names shown, left to right.
func get_names() -> PackedStringArray:
	var shown: PackedStringArray = []
	for tile: Node in get_children():
		shown.append((tile.get_child(0).get_child(1) as Label).text)
	return shown


## The sprites shown, left to right; null for a unit the table has none for.
func get_sprites() -> Array[Texture2D]:
	var shown: Array[Texture2D] = []
	for tile: Node in get_children():
		shown.append((tile.get_child(0).get_child(0) as TextureRect).texture)
	return shown
