# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hint_bar_slot.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name HintBarSlot
extends Control
## Where the [ScreenHost] draws the hints of the screen in its slot: one [ControlHintBar], the
## battle's own scene instanced unchanged, fed the screen's [HintSource] and labels, drawing the
## device glyphs of the [InputDeviceAdapter] beside it. Hidden while the screen declares none. It
## holds still between screens; only its hints change. Takes no input or focus.
##
## @tutorial(UI redesign, the screen host): docs/plans/2026-12-03-ui-redesign.md

@onready var _bar: ControlHintBar = %ControlHintBar


## Draws [param source]'s live actions, named by [param labels] (as
## [member ControlHintBar.labels]: by action, or [code]CONTEXT/action[/code]); an empty
## [param labels] keeps the bar's own. A null [param source] hides the bar.
func show_hints(source: HintSource, labels: Dictionary[String, String]) -> void:
	if not labels.is_empty():
		_bar.labels = labels
	_bar.controller = source
	_bar.refresh()


## Hides the bar until a screen declares hints again.
func clear() -> void:
	_bar.controller = null
	_bar.refresh()


## The source drawn; null while none is.
func get_source() -> HintSource:
	return _bar.controller if is_instance_valid(_bar.controller) else null


## The bar itself, for tests.
func get_bar() -> ControlHintBar:
	return _bar
