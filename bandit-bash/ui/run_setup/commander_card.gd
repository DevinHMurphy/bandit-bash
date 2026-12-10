# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_card.gd
# Author:
# Created:  November 30, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name CommanderCard
extends Button
## One commander on the [CommanderCarousel]'s row: its map sprite beside its name. In a lobby
## ([method show_choosers]) a mark under the name says who chose it ("You", the chooser's name in
## their seat colour, or "N players"), with their [SeatPips] over its top-right corner.
##
## [b]States[/b] ([code]CarouselCardButton[/code]): at rest a bordered panel; [b]selected[/b] the
## pressed look, [code]panel_raised[/code] with no border; [b]focused[/b] (selected while the
## carousel has focus) it adds the theme's Button focus fill, since the card never takes focus:
## keys and pads stay on the carousel, which has the focus ring outline this card. A click reports
## through [signal BaseButton.pressed], which the carousel turns into a selection. Reads no input
## action.

# The edge of the map sprites, 32 × 32, so a card with no sprite keeps its size.
const _SPRITE_SIDE: float = 32.0

## The unit sprites by unit type, as the board's tokens draw them.[br]
## [b]Unset:[/b] the card shows its name only.
@export var sprites: UnitSpriteTable = null

## How many times its 32 × 32 sprite is drawn larger at rest, with nearest filtering.[br]
## [b]1.625:[/b] the boards' 52 units. A fraction draws some pixel rows a unit wider than others.
@export_range(1.0, 8.0, 0.125) var sprite_scale: float = 2.0: # ASSUMPTION: (P24 603)
	set(value):
		sprite_scale = value
		if is_node_ready():
			_apply_look()

## How many times its sprite is drawn larger while selected, so the selection reads larger.[br]
## [b]Equal to [member sprite_scale]:[/b] no size change.
@export_range(1.0, 8.0, 0.125) var selected_sprite_scale: float = 2.0:
	set(value):
		selected_sprite_scale = value
		if is_node_ready():
			_apply_look()

## The space between the card's edge and its sprite: before it, above it and below it, so the card
## is the sprite's height and twice this tall.[br]
## [b]Units:[/b] base units.
@export_range(0.0, 32.0, 1.0) var padding: float = 8.0: # ASSUMPTION: (P24 606) 6 set
	set(value):
		padding = value
		if is_node_ready():
			_apply_look()

## The space after the name, before the card's right edge.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] the name ends at the edge.
@export_range(0.0, 32.0, 1.0) var end_padding: float = 14.0:
	set(value):
		end_padding = value
		if is_node_ready():
			_apply_look()

var _type_id: String = ""
var _choosers: CommanderChoosers = null
var _is_selected: bool = false
var _has_focus_look: bool = false

@onready var _row: HBoxContainer = %Row
@onready var _sprite: TextureRect = %Sprite
@onready var _name: Label = %NameLabel
@onready var _mark: Label = %MarkLabel
@onready var _pips: SeatPips = %SeatPips


func _ready() -> void:
	_apply_look()


func _draw() -> void:
	if _has_focus_look:
		draw_style_box(get_theme_stylebox(&"focus"), Rect2(Vector2.ZERO, size))


## Shows the commander [param type_id], named [param display_name].
func show_commander(type_id: String, display_name: String) -> void:
	_type_id = type_id
	_name.text = display_name
	_sprite.texture = sprites.sprite_for(type_id) if sprites != null else null
	_show_mark()
	_apply_look()


## Marks who of [param choosers] chose this card's commander; null clears the mark.
func show_choosers(choosers: CommanderChoosers) -> void:
	_choosers = choosers
	_show_mark()
	_apply_look()


## Gives it the selected look, or the rest look.
func set_selected(is_selected: bool) -> void:
	_is_selected = is_selected
	set_pressed_no_signal(is_selected)
	_apply_look()


## Shows or hides the focus outline: on for the selected card while the carousel has focus.
func set_focus_look(is_on: bool) -> void:
	_has_focus_look = is_on
	queue_redraw()


func get_type_id() -> String:
	return _type_id


func is_selected() -> bool:
	return _is_selected


func has_focus_look() -> bool:
	return _has_focus_look


## The chooser mark under the name; "" with none.
func get_mark_text() -> String:
	return _mark.text if _mark.visible else ""


## The seats of the pips over the corner, in order.
func get_pip_seats() -> PackedInt32Array:
	return _pips.get_seats() if _pips.visible else PackedInt32Array()


## The sprite drawn on it; null when the table has none for it.
func get_sprite() -> Texture2D:
	return _sprite.texture


## The edge its sprite is drawn at now. [b]Units:[/b] base units.
func get_sprite_side() -> float:
	return _sprite.custom_minimum_size.x


# The mark and pips for the commander shown: a sole chooser's in their seat's text colour, two or
# more in the plain text colour.
func _show_mark() -> void:
	var choosers: PackedInt32Array = PackedInt32Array()
	var text: String = ""
	if _choosers != null:
		choosers = _choosers.seats_for(_type_id)
		text = _choosers.mark_for(_type_id)
	_mark.text = text
	_mark.visible = not text.is_empty()
	var colour: Color = UiTokens.color(UiTokens.TEXT)
	if choosers.size() == 1:
		colour = UiTokens.seat_text_color(choosers[0])
	_mark.add_theme_color_override(&"font_color", colour)
	_pips.show_seats(choosers)


# Sizes the sprite for the state and the card around its sprite and name, which a Button doesn't
# lay out itself.
func _apply_look() -> void:
	var scale_now: float = selected_sprite_scale if _is_selected else sprite_scale
	var side: float = _SPRITE_SIDE * scale_now
	_sprite.custom_minimum_size = Vector2(side, side)
	_row.offset_left = padding
	_row.offset_top = padding
	_row.offset_right = -end_padding
	_row.offset_bottom = -padding
	custom_minimum_size = (
			_row.get_combined_minimum_size()
			+ Vector2(padding + end_padding, padding * 2.0)
	)
