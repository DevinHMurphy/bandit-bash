# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     seat_swatch.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name SeatSwatch
extends Control
## A co-op seat's colour as a small square ([method UiTokens.seat_color]), set beside the seat's
## name: colour is never the only signal, so a swatch always has the name next to it. Hidden for no
## seat. Buttons carry the same square as their icon ([method icon_for]). Reading only; takes no
## input and lets the mouse through.
##
## @tutorial(UI style guide, Seat colours): docs/design/ui-style.md

# ASSUMPTION: 12 units, about a line of 14- and 16-unit text; no design doc sizes it.
## The square's side in [method icon_for], in base units.
const ICON_SIZE: int = 12

# The icons made so far, by seat colour token.
static var _icons: Dictionary[StringName, Texture2D] = {}

## The seat whose colour shows, by join order (0 is the host).[br]
## [b]Below 0:[/b] no seat; the swatch hides.
@export_range(-1, 3, 1) var seat: int = -1:
	set(value):
		seat = value
		if not is_node_ready():
			return
		_apply_seat()

## The square's size; the control's least size.[br]
## [b]Units:[/b] base units.
@export var swatch_size: Vector2 = Vector2(ICON_SIZE, ICON_SIZE):
	set(value):
		swatch_size = value
		if not is_node_ready():
			return
		custom_minimum_size = swatch_size
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = swatch_size
	_apply_seat()


func _draw() -> void:
	if seat < 0:
		return
	var origin: Vector2 = (size - swatch_size) / 2.0
	draw_rect(Rect2(origin, swatch_size), UiTokens.seat_color(seat))


# Shows or hides the square for the seat, and redraws it.
func _apply_seat() -> void:
	visible = seat >= 0
	queue_redraw()


## A square of [param shown_seat]'s colour, [constant ICON_SIZE] units a side, for a button's
## icon; one texture per colour, made once. Null for no seat (below 0).
static func icon_for(shown_seat: int) -> Texture2D:
	if shown_seat < 0:
		return null
	var token: StringName = UiTokens.seat_token(shown_seat)
	if _icons.has(token):
		return _icons[token]
	var image: Image = Image.create_empty(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(UiTokens.color(token))
	var icon: ImageTexture = ImageTexture.create_from_image(image)
	_icons[token] = icon
	return icon


## The seat colour [param icon] was made for by [method icon_for], for tests; -1 for none.
static func seat_of_icon(icon: Texture2D) -> int:
	if icon == null:
		return -1
	for token: StringName in _icons:
		if _icons[token] == icon:
			return UiTokens.SEATS.find(token)
	return -1
