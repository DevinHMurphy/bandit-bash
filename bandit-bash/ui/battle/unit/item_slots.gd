# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     item_slots.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name ItemSlots
extends Control
## A unit's three inventory slots (RF-074) as a column of [ItemSlotIcon]s down its token's left
## edge on [UnitInfo]: Weapon, Equipment, Pouch from the top, each at its own place, so the place
## says which slot it is even when an enemy's empty ones show nothing. Shown only while the
## "Show inventory on units" setting is on ([method UnitInfoLayer.set_items_shown]). Draws what it
## is handed and holds no rules; it never takes the mouse: [UnitInfoLayer] reads it and shows the
## tooltip.
##
## @tutorial(RF-074): docs/design/rebalance-and-features.md

# ASSUMPTION: each slot keeps its place, so an enemy's empty Equipment leaves a gap rather than
# its Pouch moving up.
@onready var _icons: Array[ItemSlotIcon] = [%WeaponSlot, %EquipmentSlot, %PouchSlot]


## Shows [param views], a unit's slots in [enum ItemSlotViewModel.Slot] order; fewer leaves the
## rest showing nothing.
func show_slots(views: Array[ItemSlotViewModel]) -> void:
	for index: int in _icons.size():
		_icons[index].show_slot(views[index] if index < views.size() else null)


## The slot icons, top to bottom.
func get_icons() -> Array[ItemSlotIcon]:
	return _icons.duplicate()


## The icon of [param slot].
func icon_of(slot: ItemSlotViewModel.Slot) -> ItemSlotIcon:
	return _icons[slot]


## The filled slot at [param point], a mouse event's position on the canvas the column draws on;
## null for none, an outline, or while hidden.
func icon_at(point: Vector2) -> ItemSlotIcon:
	if not is_visible_in_tree():
		return null
	for icon: ItemSlotIcon in _icons:
		if icon.is_filled() and icon.get_global_rect().has_point(point):
			return icon
	return null
