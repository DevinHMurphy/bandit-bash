# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     intent_icon.gd
# Author:
# Created:  November 5, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name IntentIcon
extends Node2D
## One enemy's intent chip (CIntentIcons): the icon of its [enum EnemyIntent.Kind] on a small dark
## chip in its tile's top-right corner, its theme type [code]IntentChip[/code], or
## [code]IntentChipPreview[/code] and [code]IntentChipChanged[/code] in a move preview. The order
## number stays on the [IntentLine]. [member song_texture] on a dot at the chip's corner marks a
## song on the enemy's next hit.[br]
## Its origin is the enemy's tile centre on the board; [method place] draws the chip at the HUD's
## size whatever the camera's zoom, kept clear of what the token of a unit to its right draws
## (its item slots and badge column), and inside the given bounds (the map area). [IntentDisplay]
## places and reuses these.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

@export_group("Icons")

## The Attack intent's icon (a red ✕).[br][b]Unset:[/b] the chip shows empty.
@export var attack_texture: Texture2D = null

## The Heal intent's icon (a green +).[br][b]Unset:[/b] the chip shows empty.
@export var heal_texture: Texture2D = null

## The Guard intent's icon (a battlement): a regroup, a wait or a non-heal staff.[br]
## [b]Unset:[/b] the chip shows empty.
@export var guard_texture: Texture2D = null

## The Advance intent's icon (a double chevron).[br][b]Unset:[/b] the chip shows empty.
@export var advance_texture: Texture2D = null

## The Use object intent's icon (a hand).[br][b]Unset:[/b] the chip shows empty.
@export var use_object_texture: Texture2D = null

## The Signature intent's icon (a gold four-point star).[br][b]Unset:[/b] the chip shows empty.
@export var signature_texture: Texture2D = null

## The note on the song dot at the chip's top-right corner, drawn dark on the song colour.[br]
## [b]Unset:[/b] the dot shows plain.
@export var song_texture: Texture2D = null

@export_group("Placement")

# ASSUMPTION: (P24 261) the chip sits 2 in from the tile's top-right corner, as MapUnits7's.
## How far the chip stands in from its tile's top and right edges.[br]
## [b]Units:[/b] pixels at the HUD's size. [b]0.0:[/b] flush with the corner.
@export_range(0.0, 16.0, 0.5) var corner_inset: float = 2.0

# ASSUMPTION: (P24 261) the chip keeps clear of what a right-hand neighbour's token draws.
## How far left of its centre the token of the unit to the right draws, at every zoom:
## [UnitInfo]'s item slots at 46, past its badge column at 32. Keep it in step. The chip's right
## edge stays [member corner_inset] left of that, down to the floor [method place] sets.[br]
## [b]Units:[/b] pixels at the HUD's size. [b]0.0:[/b] the chip ignores its neighbours.
@export_range(0.0, 128.0, 1.0) var neighbour_reach: float = 46.0

## The enemy shown; empty while unused.
var enemy_id: String = ""

## The kind shown.
var kind: EnemyIntent.Kind = EnemyIntent.Kind.GUARD

## Whether it shows a preview's intent.
var is_preview: bool = false

## Whether, in a preview, the move changes this enemy's intent.
var is_changed: bool = false

# The board's tile, in the board's units, from IntentDisplay; the chip's rect on the canvas as last
# placed, for the mouse.
var _tile_size: float = 32.0
var _canvas_rect: Rect2 = Rect2()

@onready var _chip: Panel = %Chip
@onready var _icon: TextureRect = %Icon
@onready var _song_marker: Panel = %SongMarker
@onready var _song_icon: TextureRect = %SongIcon


## Shows [param entry]'s chip at [param board_position], the enemy's tile centre in the board's
## space, on a tile [param tile_size] board units wide; [param is_previewed]: a move preview's.
## Call [method place] to draw it at its size.
func show_entry(
		entry: IntentViewModel.Entry, board_position: Vector2, is_previewed: bool,
		tile_size: float = 32.0
) -> void:
	enemy_id = entry.enemy_id
	kind = entry.kind
	is_preview = is_previewed
	is_changed = is_previewed and entry.is_changed
	position = board_position
	_tile_size = tile_size
	_icon.texture = texture_of(kind)
	_chip.theme_type_variation = get_chip_variation()
	# The changed chip is light, so its icon is drawn in the dark ink, as the board's.
	_icon.self_modulate = (
			UiTokens.combat_color(UiTokens.COMBAT_SCREEN) if is_changed else Color.WHITE
	)
	_song_icon.texture = song_texture
	_song_icon.self_modulate = UiTokens.combat_color(UiTokens.COMBAT_SCREEN)
	_song_marker.visible = not entry.buff_name.is_empty()
	visible = true


## Draws the chip at the HUD's size under [param canvas], the viewport's canvas transform (its
## zoom undone), in its tile's top-right corner, and moves it, song dot included, inside
## [param bounds] (canvas space; an empty rect: no bounds). [param are_slots_shown]: the tokens
## show their item slots, so at a small zoom the chip may pass its tile's centre to clear them.
func place(canvas: Transform2D, bounds: Rect2, are_slots_shown: bool = false) -> void:
	var zoom: Vector2 = canvas.get_scale()
	zoom = Vector2(maxf(zoom.x, 0.01), maxf(zoom.y, 0.01))
	var anchor: Vector2 = (
			get_global_transform_with_canvas().origin if is_inside_tree() else canvas * position
	)
	var half: Vector2 = Vector2(_tile_size, _tile_size) * zoom * 0.5
	var chip_size: Vector2 = _chip.size
	var right: float = anchor.x + half.x - corner_inset
	if neighbour_reach > 0.0:
		# The song dot overhangs the chip's right edge; it keeps clear too.
		var overhang: float = maxf(_reach_rect(Vector2.ZERO).end.x - chip_size.x, 0.0)
		right = minf(right, anchor.x + half.x * 2.0 - neighbour_reach - corner_inset - overhang)
		# ASSUMPTION: (P24 582) with the slots shown the chip may go left of its tile's centre,
		# never past its tile's left edge less corner_inset; else the centre stays its floor.
		var lowest: float = anchor.x + chip_size.x
		if are_slots_shown:
			lowest = anchor.x - half.x + corner_inset + chip_size.x
		right = maxf(right, lowest)
	var top_left: Vector2 = Vector2(right - chip_size.x, anchor.y - half.y + corner_inset)
	if bounds.has_area():
		var reach: Rect2 = _reach_rect(top_left)
		var shift: Vector2 = Vector2.ZERO
		shift.x = maxf(bounds.position.x - reach.position.x, 0.0)
		shift.x += minf(bounds.end.x - (reach.end.x + shift.x), 0.0)
		shift.y = maxf(bounds.position.y - reach.position.y, 0.0)
		shift.y += minf(bounds.end.y - (reach.end.y + shift.y), 0.0)
		top_left += shift
	_canvas_rect = Rect2(top_left, chip_size)
	_chip.scale = Vector2(1.0 / zoom.x, 1.0 / zoom.y)
	_chip.position = (top_left - anchor) / zoom


## Hides the chip and forgets its enemy.
func release() -> void:
	visible = false
	enemy_id = ""
	_canvas_rect = Rect2()
	_song_marker.visible = false


## The chip's rect on the canvas (screen pixels) as last placed; empty while hidden.
func get_canvas_rect() -> Rect2:
	return _canvas_rect if visible else Rect2()


## The chip's rect with its song dot, on the canvas, as last placed; empty while hidden.
func get_reach_rect() -> Rect2:
	return _reach_rect(_canvas_rect.position) if visible else Rect2()


## The icon of [param of_kind].
func texture_of(of_kind: EnemyIntent.Kind) -> Texture2D:
	match of_kind:
		EnemyIntent.Kind.ATTACK:
			return attack_texture
		EnemyIntent.Kind.HEAL:
			return heal_texture
		EnemyIntent.Kind.ADVANCE:
			return advance_texture
		EnemyIntent.Kind.USE_OBJECT:
			return use_object_texture
		EnemyIntent.Kind.SIGNATURE:
			return signature_texture
	return guard_texture


## The icon shown, for tests.
func get_icon() -> Texture2D:
	return _icon.texture


## The chip's theme type for what it shows: a changed intent's, a previewed one's, or plain.
func get_chip_variation() -> StringName:
	if is_changed:
		return &"IntentChipChanged"
	return &"IntentChipPreview" if is_preview else &"IntentChip"


## Whether the song dot shows, for tests.
func has_song_mark() -> bool:
	return visible and _song_marker.visible


# The chip at top_left with its song dot when it shows, on the canvas.
func _reach_rect(top_left: Vector2) -> Rect2:
	var rect: Rect2 = Rect2(top_left, _chip.size)
	if _song_marker.visible:
		rect = rect.merge(Rect2(top_left + _song_marker.position, _song_marker.size))
	return rect
