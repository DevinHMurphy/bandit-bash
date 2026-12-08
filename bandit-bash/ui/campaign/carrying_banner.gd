# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     carrying_banner.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name CarryingBanner
extends PanelContainer
## The item being moved while the [ArmyView] re-gears: its icon (a [RewardIcon], the placeholder
## mark while it has no art), "Carrying" over its name, and at the right what the outlines on the
## slots mean ([constant OUTLINE_NOTE]). The view shows it while an item is picked up and hides it
## once put down or dropped. Reading only; reads no input.

# ASSUMPTION: (P24 324) the Army board's line, kept until the wording pass.
## What the outlines on the [GearSlotButton]s mean.
const OUTLINE_NOTE: String = "Gold outlines show where it can go"

## The icon's width and height.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no icon.
@export_range(0.0, 48.0, 2.0) var icon_size: float = 32.0:
	set(value):
		icon_size = value
		if not is_node_ready():
			return
		_icon.custom_minimum_size = Vector2(icon_size, icon_size)

@onready var _icon: RewardIcon = %Icon
@onready var _item_label: Label = %ItemName
@onready var _note_label: Label = %OutlineNote


func _ready() -> void:
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_note_label.text = OUTLINE_NOTE


## Shows [param item_name] carried, with [param icon] (null: the placeholder mark).
func show_item(item_name: String, icon: Texture2D) -> void:
	_item_label.text = item_name
	_icon.texture = icon
	_icon.visible = icon_size > 0.0


## The carried item's name as shown, for tests.
func get_item_name() -> String:
	return _item_label.text
