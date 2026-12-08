# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     item_art_slot.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ItemArtSlot
extends Control
## An item's art slot, as the shop boards draw it: a dark well with a 1-unit frame, the item's art
## centred in it ([RewardIcon], whose placeholder mark stands in where the item has no art), or,
## for a slot with nothing in it, the well's edge dashed ([DashedBorder]) and no frame. The frame
## takes [member frame_token], so a pane can draw it in the item's rarity colour. Draws its well
## and frame itself from [UiTokens]; ignores the mouse and focus.
##
## @tutorial(UI redesign): docs/plans/2026-12-03-ui-redesign.md

## What the slot shows.
enum State {
	## The item's art, or the placeholder mark where it has none.
	ITEM = 0,
	## Nothing: the edge dashed, no art.
	EMPTY = 1,
}

## The slot's width and height: 44 on the shop cards, 76 in the Armory's pane, as drawn.[br]
## [b]Units:[/b] base units. [b]0:[/b] sized by its parent alone.
@export_range(0.0, 128.0, 1.0) var slot_size: float = 44.0:
	set(value):
		slot_size = value
		if not is_node_ready():
			return
		_apply_sizes()

## The art's width and height inside the slot, centred.[br]
## [b]Units:[/b] base units. [b]0:[/b] no art, the well alone.
@export_range(0.0, 128.0, 1.0) var art_size: float = 32.0:
	set(value):
		art_size = value
		if not is_node_ready():
			return
		_apply_sizes()

## The [UiTokens] colour of the well's 1-unit frame: [code]border[/code] on the cards; a rarity
## token in the Armory's pane. Not drawn while the slot is empty.
@export var frame_token: StringName = UiTokens.BORDER:
	set(value):
		frame_token = value
		queue_redraw()

## The well's corner radius, matching the cards' (4) or the pane's (6).[br]
## [b]Units:[/b] base units. [b]0:[/b] square corners.
@export_range(0, 16, 1) var corner_radius: int = 4:
	set(value):
		corner_radius = value
		if not is_node_ready():
			return
		_border.corner_radius = corner_radius
		queue_redraw()

var _state: State = State.EMPTY
var _well: StyleBoxFlat = StyleBoxFlat.new()

@onready var _border: DashedBorder = %DashedBorder
@onready var _art: RewardIcon = %Art


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_border.corner_radius = corner_radius
	resized.connect(_centre_art)
	_apply_sizes()
	_apply_state()


func _draw() -> void:
	_well.bg_color = UiTokens.color(UiTokens.BG)
	_well.set_corner_radius_all(corner_radius)
	var has_frame: bool = _state == State.ITEM
	_well.set_border_width_all(1 if has_frame else 0)
	_well.border_color = UiTokens.color(frame_token)
	draw_style_box(_well, Rect2(Vector2.ZERO, size))


## Shows an item with [param texture] as its art; null draws the placeholder mark.
func show_art(texture: Texture2D) -> void:
	_state = State.ITEM
	_art.texture = texture
	if is_node_ready():
		_apply_state()


## Shows the slot empty: its edge dashed, no art.
func show_empty() -> void:
	_state = State.EMPTY
	if is_node_ready():
		_apply_state()


## What the slot shows.
func get_state() -> State:
	return _state


## Whether it draws the placeholder mark: an item with no art.
func is_placeholder() -> bool:
	return _state == State.ITEM and _art.texture == null


## The art shown; null while empty or showing the placeholder.
func get_art() -> Texture2D:
	return _art.texture if _state == State.ITEM else null


## The dashed edge, shown while empty, for tests.
func get_dashed_border() -> DashedBorder:
	return _border


func _apply_sizes() -> void:
	custom_minimum_size = Vector2(slot_size, slot_size)
	_art.custom_minimum_size = Vector2(art_size, art_size)
	_art.size = Vector2(art_size, art_size)
	_centre_art()


# The art stays centred however large the parent makes the slot.
func _centre_art() -> void:
	_art.position = ((size - _art.size) * 0.5).floor()


func _apply_state() -> void:
	_border.visible = _state == State.EMPTY
	_art.visible = _state == State.ITEM and art_size > 0.0
	queue_redraw()


## The frame token for an item of [param rarity] ([enum ItemDefinition.Rarity]): its rarity
## colour from Common to Legendary, [code]border[/code] for Basic, Unique and anything else.
static func rarity_token(rarity: int) -> StringName:
	# ASSUMPTION: (P24 393) Basic, Unique and heirlooms take the plain border; four rarities colour.
	match rarity:
		ItemDefinition.Rarity.COMMON:
			return UiTokens.RARITY_COMMON
		ItemDefinition.Rarity.UNCOMMON:
			return UiTokens.RARITY_UNCOMMON
		ItemDefinition.Rarity.RARE:
			return UiTokens.RARITY_RARE
		ItemDefinition.Rarity.LEGENDARY:
			return UiTokens.RARITY_LEGENDARY
	return UiTokens.BORDER
