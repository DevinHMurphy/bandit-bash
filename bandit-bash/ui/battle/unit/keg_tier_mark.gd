# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     keg_tier_mark.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name KegTierMark
extends Panel
## A powder keg's tier on its [UnitInfo]: [code]I[/code], [code]II[/code] or [code]III[/code]
## ([method MapObjects.keg_tier]), so the tier reads without the token's tint (rebalance-and-
## features.md RF-065). The numeral carries it, never the colour.
##
## [UnitInfo] says which tier ([method show_tier]); the mark holds no rules. Its look is the
## theme's [code]KegTierMark[/code] panel and [code]KegTierMarkLabel[/code] label styles
## ([code]battle_theme.tres[/code]).
##
## @tutorial(Map objects): docs/design/map-objects.md

## The numerals the mark, the [UnitPanel] and the unit detail show for tiers 1 to 3, in order.
## Read through [method numeral_of].
const TIER_NUMERALS: PackedStringArray = ["I", "II", "III"]

## The text shown for each tier, from tier 1: index 0 is tier 1. A tier past the list shows its
## number.[br]
## [b]Empty:[/b] every tier shows its number.
@export var numerals: PackedStringArray = TIER_NUMERALS:
	set(value):
		numerals = value
		if is_node_ready():
			show_tier(tier)

## The tier shown; 0 for none, which hides the mark.
var tier: int = 0

@onready var _numeral: Label = %Numeral


func _ready() -> void:
	show_tier(tier)


## Shows tier [param value]; 0 or below hides the mark (no keg).
func show_tier(value: int) -> void:
	tier = maxi(value, 0)
	visible = tier > 0
	if tier <= 0:
		_numeral.text = ""
	elif tier <= numerals.size():
		_numeral.text = numerals[tier - 1]
	else:
		_numeral.text = str(tier)


## The numeral shown, for tests; empty while hidden.
func get_text() -> String:
	return _numeral.text if visible else ""


## The numeral of tier [param value] in [constant TIER_NUMERALS]; its number past them, empty
## for 0 or below.
static func numeral_of(value: int) -> String:
	if value <= 0:
		return ""
	return TIER_NUMERALS[value - 1] if value <= TIER_NUMERALS.size() else str(value)
