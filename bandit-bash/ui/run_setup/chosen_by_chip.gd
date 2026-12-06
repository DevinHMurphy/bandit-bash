# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     chosen_by_chip.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name ChosenByChip
extends PanelContainer
## The chip under the lobby picker's portrait: the other choosers' [SeatPips] and "Also chosen by
## Player 1". Hidden while nobody else has chosen the commander shown. Only a mark: choosing it is
## never blocked. Shows what it is given and holds no rules; takes no input or focus.

# The chip's padding around its pips and line, from the lobby commander boards.
const _PAD_START: float = 4.0
const _PAD_END: float = 12.0
const _PAD_VERTICAL: float = 3.0

## The chip's corner radius, a pill at its height.[br]
## [b]Units:[/b] base units. Taken from the lobby commander boards (14).
@export_range(0, 32, 1) var corner_radius: int = 14:
	set(value):
		corner_radius = value
		if is_node_ready():
			_apply_look()

@onready var _pips: SeatPips = %SeatPips
@onready var _label: Label = %Label


func _ready() -> void:
	_apply_look()
	visible = false


## Shows the others of [param choosers] who chose [param type_id]; hides with none.
func show_choosers(choosers: CommanderChoosers, type_id: String) -> void:
	var text: String = choosers.also_text(type_id) if choosers != null else ""
	_label.text = text
	_pips.show_seats(choosers.others_for(type_id) if choosers != null else PackedInt32Array())
	visible = not text.is_empty()


## The line shown; "" while hidden.
func get_text() -> String:
	return _label.text if visible else ""


## The pips' seats, in order.
func get_seats() -> PackedInt32Array:
	return _pips.get_seats()


func _apply_look() -> void:
	var box: StyleBoxFlat = SeatEdge.filled(
			get_theme_stylebox(&"panel", &"RowPanel"),
			UiTokens.color(UiTokens.PANEL),
			UiTokens.color(UiTokens.BORDER)
	)
	box.set_corner_radius_all(corner_radius)
	box.content_margin_left = _PAD_START
	box.content_margin_right = _PAD_END
	box.content_margin_top = _PAD_VERTICAL
	box.content_margin_bottom = _PAD_VERTICAL
	add_theme_stylebox_override(&"panel", box)
