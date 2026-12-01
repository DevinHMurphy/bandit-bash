# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     recap_heal_line.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name RecapHealLine
extends HBoxContainer
## One heirloom's Combat ended heal in the victory sequence: its icon, drawn and pulsed as the
## heirloom bar draws its icons ([HeirloomIcon]), beside a line of text such as
## [code]+9 HP · Blood Mead[/code]. A [UnitRecapRow] shows one per heirloom that healed its unit,
## a lost map's [LostMapHeals] one per heirloom over all its units.
##
## The battle's heirloom bar sits under the overlay, so the icon here is the one that pulses as
## the recap opens. Takes no focus or clicks: the row around it does.
##
## @tutorial(Commanders plan, UL26): docs/plans/2026-11-30-commanders.md

@onready var _icon: HeirloomIcon = %Icon
@onready var _text: Label = %Text


## Shows [param line]'s heirloom icon (its generic mark when it has none) beside [param text].
## Call once it is in the tree.
func show_heal(line: CombatResultsModel.HealLine, text: String) -> void:
	var view: HeirloomViewModel = HeirloomViewModel.new()
	view.heirloom_id = line.heirloom_id
	view.display_name = line.name
	view.icon = line.icon
	view.is_curse = line.is_curse
	_icon.show_view(view)
	_text.text = text


## Lights the icon at full and fades it back to rest ([method HeirloomIcon.pulse]).
func pulse() -> void:
	_icon.pulse()


## The text shown, for tests.
func get_text() -> String:
	return _text.text


## The icon, for tests.
func get_icon() -> HeirloomIcon:
	return _icon
