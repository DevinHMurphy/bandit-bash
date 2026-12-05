# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     map_legend_row.gd
# Author:
# Created:  November 19, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name MapLegendRow
extends HBoxContainer
## One entry of the campaign map's key ([MapLegend]): a node type's badge as the map draws its
## stops (its letter in a circle of its colour, [method MapStopCard.paint_badge]), then its name.
## Filled by the legend ([method show_type]); takes no input.

## The badge's side; the badge is a circle.[br]
## [b]Units:[/b] base units.
@export_range(8.0, 40.0, 1.0) var swatch_size: float = 26.0:
	set(value):
		swatch_size = value
		if not is_node_ready():
			return
		_badge.custom_minimum_size = Vector2(swatch_size, swatch_size)
		MapStopCard.paint_badge(_badge, _color, swatch_size)

var _color: Color = Color.GRAY
var _letter: String = ""

@onready var _badge: Label = %Badge
@onready var _label: Label = %Label


func _ready() -> void:
	_badge.custom_minimum_size = Vector2(swatch_size, swatch_size)


## Shows a node type in [param color], as [param letter] and [param type_name].
func show_type(color: Color, letter: String, type_name: String) -> void:
	_color = color
	_letter = letter
	_badge.text = letter
	_label.text = type_name
	MapStopCard.paint_badge(_badge, color, swatch_size)


## The entry's text, its letter and name ("S  Combat").
func get_text() -> String:
	return "%s  %s" % [_letter, _label.text]
