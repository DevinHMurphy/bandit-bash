# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_stat_cell.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name UnitStatCell
extends PanelContainer
## One base stat in the [UnitPanel]'s grid: its short name on the left, its value on the right, on
## an inset tile. The panel makes one per stat, in [constant HudViewModel.STAT_ROWS] order.
##
## @tutorial(Battle HUD): docs/design/ui-redesign/decisions.md

@onready var _key: Label = %Key
@onready var _value: Label = %Value


## Shows the stat [param stat_name] at [param value].
func show_stat(stat_name: String, value: int) -> void:
	_key.text = stat_name
	_value.text = "%d" % [value]


## The cell as one line ("MGT 5"), for tests.
func get_text() -> String:
	return "%s %s" % [_key.text, _value.text]
