# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     reward_skip_card.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name RewardSkipCard
extends Button
## Skip, at the end of a row of [RewardCard]s, as the reward boards draw it: a narrow card as tall
## as the row, its edge dashed ([DashedBorder]), an arrow over "Skip" and the line under it.
## Pressing it (click, or accept while focused) asks to skip; its panel passes that on. Reads no
## input action itself.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## The card's width and least height; a row's container stretches it to the cards' height.[br]
## [b]Units:[/b] base units. [b]0:[/b] sized by its text alone.
@export var card_size: Vector2 = Vector2(120.0, 360.0):
	set(value):
		card_size = value
		if not is_node_ready():
			return
		custom_minimum_size = card_size

# ASSUMPTION: (P24 446) the board's line under Skip; the game's button read "Skip" alone.
## The line under "Skip". [b]Empty:[/b] none.
@export var note: String = "Take nothing":
	set(value):
		note = value
		if not is_node_ready():
			return
		_note_label.text = note
		_note_label.visible = not note.is_empty()

@onready var _note_label: Label = %Note


func _ready() -> void:
	custom_minimum_size = card_size
	_note_label.text = note
	_note_label.visible = not note.is_empty()


## The line under "Skip", for tests; empty while hidden.
func get_note() -> String:
	return _note_label.text if _note_label.visible else ""
