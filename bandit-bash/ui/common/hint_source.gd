# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hint_source.gd
# Author:
# Created:  November 14, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name HintSource
extends Node
## What a [ControlHintBar] shows: the screen's hint context and the input actions live in it.
##
## The battle screen's is its [BattleController]; the other screens use [ScreenHints]. A subclass
## overrides [method get_hint_context] and [method get_live_actions], and emits
## [signal live_actions_changed] when its actions change within one context. The bar polls the
## context and the hold ([method get_hold_action]) once a frame, so both must stay cheap. This
## base shows nothing and holds nothing.

## What [method get_live_actions] returns may have changed without a change of hint context.
signal live_actions_changed()


## The context the screen is in, which picks the bar's labels ([member ControlHintBar.labels]);
## empty for none, which hides the bar.
func get_hint_context() -> StringName:
	return &""


## The input actions live in [method get_hint_context], in the order the bar shows them.
func get_live_actions() -> Array[StringName]:
	return []


## The live action held down toward its hold (a press that acts once it has been held long
## enough), whose hint the bar fills as [method get_hold_progress] rises; empty for none.
func get_hold_action() -> StringName:
	return &""


## How far the hold of [method get_hold_action] has gone: 0.0 just pressed, 1.0 done; 0.0 with
## none.
func get_hold_progress() -> float:
	return 0.0
