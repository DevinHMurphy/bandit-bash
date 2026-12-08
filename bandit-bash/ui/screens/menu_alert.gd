# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     menu_alert.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name MenuAlert
extends PanelContainer
## An error a menu raises, as MainLoadError draws it: a danger-edged panel (the theme's
## [code]AlertPanel[/code], a 3-unit [code]danger[/code] left edge on [code]danger[/code] at 12%)
## with a [code]danger_text[/code] "!" before the line in body text. Shows while it has text; empty
## hides it. Shows what it is given; takes no input or focus.

## The line shown, as the screen writes it.[br]
## [b]Empty:[/b] the alert hides.
@export_multiline var text: String = "":
	set(value):
		text = value
		if not is_node_ready():
			return
		_apply_text()

@onready var _text_label: Label = %Text


func _ready() -> void:
	_apply_text()


func _apply_text() -> void:
	_text_label.text = text
	visible = not text.is_empty()
