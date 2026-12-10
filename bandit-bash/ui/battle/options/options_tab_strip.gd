# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     options_tab_strip.gd
# Author:
# Created:  December 8, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name OptionsTabStrip
extends HBoxContainer
## Combat options' tabs: an [OptionChoice] of their names between the key chips of the actions
## that step through them. The chips show only with more than one tab. The tabs take no focus, so
## the page's rows keep it; a click or [method step] changes the tab and emits
## [signal tab_changed]. The panel that owns the strip reads the step keys ([CombatOptions]).

## The tab shown changed to [param index].
signal tab_changed(index: int)

## Each tab's name, left to right.[br]
## [b]One:[/b] the strip shows the name alone, without step keys.
@export var tab_names: PackedStringArray = ["General"]:
	set(value):
		tab_names = value
		if is_node_ready():
			_apply_tabs()

## The action that steps to the tab on the left; its chip shows before the tabs.
@export var prev_action: StringName = &"target_prev"

## The action that steps to the tab on the right; its chip shows after the tabs.
@export var next_action: StringName = &"target_next"

@onready var _prev_chip: ActionKeyChip = %PrevChip
@onready var _tabs: OptionChoice = %Tabs
@onready var _next_chip: ActionKeyChip = %NextChip


func _ready() -> void:
	_prev_chip.action = prev_action
	_next_chip.action = next_action
	_tabs.chosen.connect(_on_tabs_chosen)
	_apply_tabs()


## Steps [param delta] tabs (−1 left, 1 right), stopping at the ends; emits [signal tab_changed]
## when the tab changes. Returns whether it did.
func step(delta: int) -> bool:
	var index: int = clampi(_tabs.get_chosen() + delta, 0, tab_names.size() - 1)
	if index == _tabs.get_chosen():
		return false
	_tabs.choose(index)
	tab_changed.emit(index)
	return true


## The tab shown.
func get_tab() -> int:
	return _tabs.get_chosen()


## Whether the step keys' chips show.
func are_keys_shown() -> bool:
	return _prev_chip.is_wanted and _next_chip.is_wanted


# Each tab is as wide as its name, as the board draws them, not trimmed to share the choice's
# least width as a setting's segments are.
func _apply_tabs() -> void:
	_tabs.choices = tab_names
	for index: int in tab_names.size():
		_tabs.get_segment(index).text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var has_steps: bool = tab_names.size() > 1
	_prev_chip.is_wanted = has_steps
	_next_chip.is_wanted = has_steps


func _on_tabs_chosen(index: int) -> void:
	tab_changed.emit(index)
