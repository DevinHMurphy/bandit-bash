# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     frozen_banner.gd
# Author:
# Created:  November 23, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name FrozenBanner
extends PanelContainer
## A frozen co-op map's banner ([method CombatEncounter.is_frozen]): no player unit is left there,
## so it waits at its next player phase until sent units land. [CoopBattle] shows it over the
## board while the viewed map is frozen, a red panel with the title above its line (CCoopView);
## the [SendPanel] shows its own copy inline, the title before the line, with the rule that binds
## a send while any map is frozen (CCoopSendSent). Reading only.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# ASSUMPTION: the banner's wordings; no design doc words them.
## The banner's title.
@export var title_text: String = "Frozen"

## The line on the seat's own frozen map.
@export var own_text: String = "None of your units are left; your map waits for a teammate's."

## The line on a teammate's frozen map: [code]%s[/code] its name ("Player 2's map").
@export var teammate_text: String = "%s has no player units left. It waits until help arrives."

## The send panel's line while more than one map is frozen: a send must take at least one unit
## there.
@export var rule_text: String = "A map is frozen: send at least one unit, to a frozen map."

# ASSUMPTION: P24 527, the board's line naming the one frozen map.
## The send panel's line while one map is frozen: [code]%s[/code] its name ("Player 3's map").
@export var rule_one_text: String = "%s is frozen: send at least one unit to it."

## Whether the banner draws inline, the title before its line on a smaller red strip, as the
## send panel's.[br]
## [b]Off:[/b] the board's banner, the title above its line.
@export var is_inline: bool = false:
	set(value):
		is_inline = value
		if not is_node_ready():
			return
		_apply_form()

@onready var _column: BoxContainer = %Column
@onready var _title: Label = %Title
@onready var _line: Label = %Line


func _ready() -> void:
	_title.text = title_text
	_apply_form()


## Shows the banner for the frozen map named [param map_title]; [param is_own]: the seat's own.
func show_map(map_title: String, is_own: bool) -> void:
	_line.text = own_text if is_own else teammate_text % [map_title]
	visible = true


## Shows the send rule while any map is frozen; [param frozen_title] names the one frozen map
## (empty: more than one, the general rule).
func show_rule(frozen_title: String = "") -> void:
	_line.text = rule_text if frozen_title.is_empty() else rule_one_text % [frozen_title]
	visible = true


## The line shown, for tests.
func get_line() -> String:
	return _line.text


# The board's banner or the inline strip: the layout, the looks and the line's alignment.
func _apply_form() -> void:
	_column.vertical = not is_inline
	theme_type_variation = &"CoopFrozenInline" if is_inline else &"CoopFrozenPanel"
	_title.theme_type_variation = &"CoopFrozenInlineTitle" if is_inline else &"CoopFrozenTitle"
	var alignment: HorizontalAlignment = (
			HORIZONTAL_ALIGNMENT_LEFT if is_inline else HORIZONTAL_ALIGNMENT_CENTER
	)
	_title.horizontal_alignment = alignment
	_line.horizontal_alignment = alignment
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_inline else Control.SIZE_FILL
