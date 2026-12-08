# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pouch_item_header.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name PouchItemHeader
extends HBoxContainer
## The top of a Pouch panel (CPouchUse6, CPouchPassive6): the item's icon, or the [RewardIcon]'s
## "?" while it has none (P24 333), its name, and its uses chip ("1 use left · this run"), hidden
## for an item with unlimited uses. Its children are authored in the scene; it holds no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

@onready var _icon: RewardIcon = %Icon
@onready var _name: Label = %Name
@onready var _uses: Label = %Uses


## Shows [param view]'s item.
func show_item(view: PouchViewModel) -> void:
	_icon.texture = view.icon
	_name.text = view.item_name
	_uses.text = view.uses_text()
	_uses.visible = not _uses.text.is_empty()


## The uses chip's text; empty while hidden.
func get_uses_text() -> String:
	return _uses.text if _uses.visible else ""


## Whether the icon is the placeholder "?".
func is_placeholder() -> bool:
	return _icon.texture == null
