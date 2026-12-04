# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     screen_slot.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name ScreenSlot
extends Control
## Where the [ScreenHost] shows its out-of-battle screens. [method show_screen] queues a screen,
## put in at the frame's end as a scene change would be; the latest queued wins. The new screen
## enters (fades in, rising [member enter_rise]) while the one before exits (fades out), both
## starting together and each taking half of Motion's Screen token; reduced motion makes both
## 100 ms fades. The leaving screen is frozen, takes no mouse or focus and hides its own layers
## from the start of its exit, and is freed when the exit ends. [signal screen_entered] comes as
## the new screen enters, after its [code]_ready()[/code], never at the end of the motion. Any
## press during a swap skips it to its end; the press still reaches the new screen.
##
## @tutorial(Motion): docs/design/ui-redesign/motion.md

# ============================================================
# INPUT MAP SETUP: no action is read. Any key, pad button or mouse button press during a swap
# skips it to its end (_input); the press is never handled here, so it reaches the screens.
# ============================================================

## [param screen] is in the slot and has run its [code]_ready()[/code]; its enter has just
## started. Not emitted for a screen that queued another in its own [code]_ready()[/code].
signal screen_entered(screen: Node)

# Each side of a swap takes this share of Motion's Screen token: motion.md's "200 out,
# overlapping 200 in", the two starting together.
const _SWAP_SHARE: float = 0.5

## How far below its place an entering screen starts, rising into it (motion.md: content rises
## 16). [b]Units:[/b] base units, cut to Motion's longest move (24). [b]0:[/b] a fade alone.
## Negative starts above. Ignored under reduced motion.
@export_range(-24.0, 24.0, 1.0, "suffix:units") var enter_rise: float = 16.0

# The screen shown, entering or entered; null before the first.
var _screen: Node = null
# The screen exiting, frozen; null when none is.
var _leaving: Node = null
# The screen queued by show_screen(), put in by flush_pending().
var _pending: PackedScene = null
var _is_flush_queued: bool = false
# The swap's motion: the enter and exit together, then _end_swap(); null once it has ended. A
# finished tween stays valid until the tree drops it, so this, not the tween, says a swap is on.
var _swap: Tween = null


func _input(event: InputEvent) -> void:
	if is_swapping() and _is_press(event):
		skip()


## Queues [param scene] to be put in at the frame's end, replacing any queued before.
func show_screen(scene: PackedScene) -> void:
	_pending = scene
	if _is_flush_queued:
		return
	_is_flush_queued = true
	flush_pending.call_deferred()


## Puts the queued screen in now: a swap under way ends first. Does nothing with none queued, or
## while outside the tree, where the screen stays queued; the host calls it once it enters.
func flush_pending() -> void:
	_is_flush_queued = false
	if _pending == null or not is_inside_tree():
		return
	var scene: PackedScene = _pending
	_pending = null
	skip()
	var entering: Node = scene.instantiate()
	if entering == null:
		push_error("ScreenSlot: %s didn't instantiate." % [scene.resource_path])
		return
	var leaving: Node = _screen if is_instance_valid(_screen) else null
	if leaving != null:
		_retire(leaving)
	_screen = entering
	var shown: CanvasItem = entering as CanvasItem
	if shown != null:
		shown.modulate.a = 0.0
	add_child(entering)
	_start_swap(entering, leaving)
	if _pending == null:
		screen_entered.emit(entering)


## Ends the swap under way at once: the new screen in its place, the leaving one freed.
func skip() -> void:
	if _swap != null and _swap.is_valid():
		Motion.skip(_swap)
	if _swap != null or is_instance_valid(_leaving):
		_end_swap()


## The screen shown, entering or entered; null before the first.
func get_screen() -> Node:
	return _screen if is_instance_valid(_screen) else null


## The screen exiting during a swap; null when none is.
func get_leaving_screen() -> Node:
	return _leaving if is_instance_valid(_leaving) else null


## Whether a swap's motion is under way, held ([method Tween.pause]) included.
func is_swapping() -> bool:
	return _swap != null


## The swap's tween while one is under way, else null: for tests and captures, which step or
## hold it.
func get_swap() -> Tween:
	return _swap if _swap != null and _swap.is_valid() else null


# The leaving screen is frozen as the router freezes a screen during a route's load, takes no
# mouse or focus, and hides its CanvasLayers (a pause menu, an overlay): a layer doesn't fade with
# the screen it is in.
func _retire(leaving: Node) -> void:
	_leaving = leaving
	leaving.process_mode = Node.PROCESS_MODE_DISABLED
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and leaving.is_ancestor_of(focused):
		focused.release_focus()
	var control: Control = leaving as Control
	if control != null:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		control.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		control.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	for layer: Node in leaving.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()


# One tween bound to the slot, which keeps running while the leaving screen is frozen.
func _start_swap(entering: Node, leaving: Node) -> void:
	var length: float = Motion.seconds(Motion.Duration.SCREEN) * _SWAP_SHARE
	if Motion.reduced:
		length = Motion.seconds(Motion.REDUCED_DURATION)
	_swap = Motion.tween(self).set_parallel(true)
	var shown: CanvasItem = entering as CanvasItem
	if shown != null:
		var faded_in: PropertyTweener = _swap.tween_property(shown, ^"modulate:a", 1.0, length)
		Motion.apply_ease(faded_in, Motion.Ease.ENTER)
	var risen: Control = entering as Control
	if risen != null and not Motion.reduced and enter_rise != 0.0:
		risen.offset_transform_enabled = true
		risen.offset_transform_position = Vector2(
				0.0, clampf(enter_rise, -Motion.MAX_MOVE, Motion.MAX_MOVE)
		)
		Motion.apply_ease(_swap.tween_property(
				risen, ^"offset_transform_position", Vector2.ZERO, length
		), Motion.Ease.ENTER)
	var hidden: CanvasItem = leaving as CanvasItem
	if hidden != null:
		var faded_out: PropertyTweener = _swap.tween_property(hidden, ^"modulate:a", 0.0, length)
		Motion.apply_ease(faded_out, Motion.Ease.EXIT)
	_swap.chain().tween_callback(_end_swap)


func _end_swap() -> void:
	_swap = null
	if is_instance_valid(_leaving):
		_leaving.queue_free()
	_leaving = null


# A press of a key, pad button or mouse button: what skips a transition (motion.md, Rules).
func _is_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key: InputEventKey = event
		return key.pressed and not key.echo
	if event is InputEventJoypadButton or event is InputEventMouseButton:
		return event.is_pressed()
	return false
