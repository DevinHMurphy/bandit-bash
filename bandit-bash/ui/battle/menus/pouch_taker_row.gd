# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pouch_taker_row.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name PouchTakerRow
extends Button
## One unit that can take the Pouch item, as the item target pick lists it (CPouchUse6Target): its
## name, its HP on the shared [HpBar] with the change previewed, "HP 17 → 22 / 22", and each growth
## the item changes. A [TargetPicker] row: pressing it gives the unit the item. The Use panel shows
## the user's row unpressable. Its children are authored in the scene; it holds no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

@onready var _name: Label = %Name
@onready var _hp: Label = %Hp
@onready var _growth: Label = %Growth
@onready var _bar: HpBar = %Bar


## Shows [param taker], or only [param label] with no change when it is null.
func show_taker(taker: PouchViewModel.Taker, label: String = "") -> void:
	text = ""
	if taker == null:
		_name.text = label
		_hp.text = ""
		_growth.visible = false
		_bar.visible = false
		return
	_name.text = taker.name
	_hp.text = taker.hp_text()
	_bar.visible = true
	_bar.show_hp(taker.hp_before, taker.hp_max_after)
	_bar.show_preview(taker.hp_after)
	_growth.text = ", ".join(taker.growth_lines)
	_growth.visible = not taker.growth_lines.is_empty()


## The lines shown, for tests: the name, the HP line and the growth line.
func get_lines() -> PackedStringArray:
	return PackedStringArray([_name.text, _hp.text, _growth.text if _growth.visible else ""])


## The HP bar.
func get_bar() -> HpBar:
	return _bar
