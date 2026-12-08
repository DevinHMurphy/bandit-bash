# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     reward_picker.gd
# Author:
# Created:  November 19, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name RewardPicker
extends Control
## The base of every reward's picker: a modal the [VictoryOverlay] opens over the Rewards stage
## when a [RewardRow] is chosen ([member VictoryReward.picker_path]).
##
## A picker sends its own commands through [code]CampaignService.submit_command()[/code], which
## saves, and then reports [signal resolved]: the overlay rebuilds the list from the saved run, so
## the taken row leaves it. Backing out reports [signal cancelled] and changes nothing. Each
## subclass's scene is its own look and focus.[br]
## Its enter and exit are Motion's ([method play_enter], [method play_exit]): the panel at
## [constant PANEL_PATH] rises in as the backdrop fades; leaving, it all fades out, ignoring input.
##
## @tutorial(UL5 plan): docs/plans/2026-11-19-ul5-victory-sequence.md

## The reward was taken or settled and saved; [param note] says what became of it (shown on the
## overlay's status line), or is empty.
signal resolved(note: String)

## The player backed out: nothing was sent.
signal cancelled()

## The picker's hint context changed; the overlay reads [method get_hint_context] again.
signal hint_context_changed()

## Where each picker's scene holds the panel that rises in.
const PANEL_PATH: NodePath = ^"Center/Panel"

var _is_closing: bool = false
# The fade play_enter started; play_exit stops it, so the two never pull the alpha both ways.
var _enter_fade: Tween = null


## Opens the picker for [param reward], seat [param seat]'s. Each subclass shows its own.
func open(_reward: VictoryReward, _seat: int) -> void:
	pass


## The overlay's [ScreenHints] context while the picker shows.
func get_hint_context() -> StringName:
	return &"PICK"


## Brings the picker in, Motion's panel enter: the backdrop fades in while the panel at
## [constant PANEL_PATH] rises 16 and fades (a fade alone under reduced motion, at once under
## instant). Focus is already placed by [method open]; input is never held back. Returns the tween.
func play_enter() -> Tween:
	# ASSUMPTION: (P24 447) motion.md's panel tokens; no board draws the victory screens' motion.
	modulate.a = 0.0
	var made: Tween = Motion.fade(self, 1.0, Motion.Duration.PANEL)
	_enter_fade = made
	var panel: Control = get_node_or_null(PANEL_PATH) as Control
	if panel != null:
		Motion.rise(panel)
	return made


## Takes the picker out, Motion's panel exit: shown again if it hid itself on closing, it fades
## out from where its enter left it, ignoring the mouse and every input from now. Returns the
## tween; the overlay frees the picker when it ends.
func play_exit() -> Tween:
	_is_closing = true
	visible = true
	if _enter_fade != null and _enter_fade.is_valid():
		_enter_fade.kill()
	set_process_input(false)
	set_process_unhandled_input(false)
	propagate_call(&"set", [&"mouse_filter", Control.MOUSE_FILTER_IGNORE])
	propagate_call(&"set", [&"focus_mode", Control.FOCUS_NONE])
	return Motion.fade(self, 0.0, Motion.Duration.PANEL, Motion.Ease.EXIT)


## Whether [method play_exit] has begun: the picker is leaving and takes no input.
func is_closing() -> bool:
	return _is_closing
