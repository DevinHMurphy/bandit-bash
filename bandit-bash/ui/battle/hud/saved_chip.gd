# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     saved_chip.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name SavedChip
extends PanelContainer
## The battle's save indicator, at the map's top-right corner: a chip around the shared
## [code]save_indicator.tscn[/code] line, which says when and what to show ("Saved" for a moment, a
## failed save until the next good one). The chip only frames it: hidden while the line is empty, a
## floppy icon and quiet text after a save, a red frame with the line wrapped at
## [member failed_width] after a failure. It reads the line each frame rather than the save, so the
## indicator stays the one place that decides what a save shows.
##
## @tutorial(Battle HUD): docs/design/ui-redesign/decisions.md

# The line's text after a good save, which the indicator sets: the chip's quiet look. Any other
# text is a failure.
const _SAVED_TEXT: String = "Saved"

## How wide the failed line may run before it wraps, so the chip stays in the map's corner.[br]
## [b]Units:[/b] pixels at the base size.
@export_range(80.0, 600.0, 1.0) var failed_width: float = 300.0

# The text last framed; the chip changes only when it does.
var _shown: String = ""

@onready var _icon: Control = %SavedIcon
@onready var _line: Label = %SaveIndicator


func _ready() -> void:
	_frame(_line.text)


func _process(_delta: float) -> void:
	if _line.text != _shown:
		_frame(_line.text)


## The line as shown; empty while the chip is hidden.
func get_text() -> String:
	return _line.text if visible else ""


## Whether the chip shows a failed save.
func is_failed() -> bool:
	return visible and _line.text != _SAVED_TEXT


# Hidden with no text; the saved look for "Saved"; the failed look, wrapped, for anything else.
func _frame(text: String) -> void:
	_shown = text
	visible = not text.is_empty()
	var is_saved: bool = text == _SAVED_TEXT
	theme_type_variation = &"SavedChip" if is_saved else &"SaveFailedChip"
	_line.theme_type_variation = &"SavedText" if is_saved else &"SaveFailedText"
	_icon.visible = is_saved
	_line.autowrap_mode = (
			TextServer.AUTOWRAP_OFF if is_saved else TextServer.AUTOWRAP_WORD_SMART
	)
	# The scene's equal left and right offsets size the chip by its content alone, so it shrinks
	# back when the line does, growing left from the map's corner.
	_line.custom_minimum_size.x = 0.0 if is_saved else failed_width
