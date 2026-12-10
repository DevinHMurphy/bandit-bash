# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     menu_alert.gd
# Author:
# Created:  December 7, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name MenuAlert
extends PanelContainer
## An error a menu raises, as MainLoadError draws it: a danger-edged panel (the theme's
## [code]AlertPanel[/code], a 3-unit [code]danger[/code] left edge on [code]danger[/code] at 12%)
## with a [code]danger_text[/code] "!" before the line in body text. Shows while it has text; empty
## hides it. With [member max_line_width] set it is as wide as its line, which wraps past that
## width; else its container sets its width. Shows what it is given; takes no input or focus.

## The line shown, as the screen writes it.[br]
## [b]Empty:[/b] the alert hides.
@export_multiline var text: String = "":
	set(value):
		text = value
		if not is_node_ready():
			return
		_apply_text()

## How wide the line grows before it wraps, so the alert hugs a short line.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] its container sets its width (Main's).
@export_range(0.0, 1280.0, 1.0) var max_line_width: float = 0.0:
	set(value):
		max_line_width = value
		if not is_node_ready():
			return
		_apply_text()

# The line's least width the scene sets, kept for when max_line_width is 0.
var _base_line_width: float = 0.0

@onready var _text_label: Label = %Text


func _ready() -> void:
	_base_line_width = _text_label.custom_minimum_size.x
	_apply_text()


## The line's label, for tests and layout checks.
func get_text_label() -> Label:
	return _text_label


func _apply_text() -> void:
	_text_label.text = text
	visible = not text.is_empty()
	var width: float = _base_line_width
	if max_line_width > 0.0:
		width = minf(_line_width(), max_line_width)
	_text_label.custom_minimum_size.x = width


# The widest line of the text set on one line each, in the label's font.
func _line_width() -> float:
	var font: Font = _text_label.get_theme_font(&"font")
	var font_size: int = _text_label.get_theme_font_size(&"font_size")
	if font == null:
		return max_line_width
	var shown: Vector2 = font.get_multiline_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size
	)
	return ceilf(shown.x)
