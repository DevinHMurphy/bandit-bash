# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     screen_host.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name ScreenHost
extends Control
## The tree's current scene whenever no battle runs: every other screen is shown in its
## [ScreenSlot], under a [RunBar], a [HintBarSlot], a [FlyLayer] and one [FocusRing] on an overlay
## above every out-of-battle layer. [code]SceneRouter[/code] builds it and hands it screens; the
## battle is a scene change away from it, and a new host is built after. A screen asks for the
## chrome through optional methods on its root, read as it enters: a non-empty
## [code]get_run_bar_title() -> String[/code] shows the run bar with that title;
## [code]get_hint_source() -> HintSource[/code], with an optional
## [code]get_hint_labels() -> Dictionary[String, String][/code], fills the hint bar. Neither, and
## both stay hidden. The chrome never animates between screens. Takes no input itself.
##
## @tutorial(UI redesign, the screen host): docs/plans/2026-12-03-ui-redesign.md

## [param screen] entered the slot and its enter started ([signal ScreenSlot.screen_entered]),
## the chrome already set for it.
signal screen_entered(screen: Node)

# ASSUMPTION: screens ask for the chrome through these three optional methods on their root.
## The screen root's method naming its run bar title (see the class doc).
const RUN_BAR_TITLE_METHOD: StringName = &"get_run_bar_title"
## The screen root's method giving its [HintSource] (see the class doc).
const HINT_SOURCE_METHOD: StringName = &"get_hint_source"
## The screen root's method giving its hint labels (see the class doc).
const HINT_LABELS_METHOD: StringName = &"get_hint_labels"

# A screen handed over before the host was ready, given to the slot in _ready().
var _pending: PackedScene = null

@onready var _slot: ScreenSlot = %ScreenSlot
@onready var _run_bar: RunBar = %RunBar
@onready var _hint_bar: HintBarSlot = %HintBarSlot
@onready var _fly_layer: FlyLayer = %FlyLayer
# ASSUMPTION: its overlay is layer 11, over the pause menu's 10, the highest out of battle.
@onready var _focus_ring: FocusRing = $FocusOverlay/FocusRing


func _ready() -> void:
	_slot.screen_entered.connect(_on_screen_slot_screen_entered)
	if _pending != null:
		_slot.show_screen(_pending)
		_pending = null
	_slot.flush_pending()


## Shows [param scene] in the slot at the frame's end (or once the host enters the tree), the
## screen before exiting as it enters; the latest handed over wins.
func show_screen(scene: PackedScene) -> void:
	if not is_node_ready():
		_pending = scene
		return
	_slot.show_screen(scene)


## The screen shown, entering or entered; null before the first.
func get_screen() -> Node:
	return _slot.get_screen() if is_node_ready() else null


## Whether a swap's motion is under way.
func is_swapping() -> bool:
	return is_node_ready() and _slot.is_swapping()


## Ends the swap under way at once.
func skip_swap() -> void:
	if is_node_ready():
		_slot.skip()


func get_slot() -> ScreenSlot:
	return _slot


func get_run_bar() -> RunBar:
	return _run_bar


func get_hint_bar() -> HintBarSlot:
	return _hint_bar


func get_fly_layer() -> FlyLayer:
	return _fly_layer


func get_focus_ring() -> FocusRing:
	return _focus_ring


# The run bar and hint bar show what the entering screen asks for, at once.
func _apply_chrome(screen: Node) -> void:
	var bar_title: String = ""
	if screen.has_method(RUN_BAR_TITLE_METHOD):
		bar_title = screen.call(RUN_BAR_TITLE_METHOD)
	_run_bar.title = bar_title
	_run_bar.visible = not bar_title.is_empty()
	_run_bar.refresh()
	var source: HintSource = null
	if screen.has_method(HINT_SOURCE_METHOD):
		source = screen.call(HINT_SOURCE_METHOD) as HintSource
	if source == null:
		_hint_bar.clear()
		return
	var labels: Dictionary[String, String] = {}
	if screen.has_method(HINT_LABELS_METHOD):
		labels = screen.call(HINT_LABELS_METHOD)
	_hint_bar.show_hints(source, labels)


func _on_screen_slot_screen_entered(screen: Node) -> void:
	_apply_chrome(screen)
	screen_entered.emit(screen)
