# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     panel_host.gd
# Author:
# Created:  November 4, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name PanelHost
extends Control
## The battle screen's one panel stack: opening pushes a [BattlePanel], [method back] pops exactly
## one, [method flush] clears them all, and only the top panel takes input (Godot_FE
## [code]12_ui_architecture.md[/code], FR-UI-2 and its PanelHost recipe).
##
## Panels below the top are hidden and disabled, so neither the mouse nor focus reaches them; the
## one uncovered by [method back] shows again with focus on its first choice. Panels go in the
## [code]%Slot[/code] node, inside the [code]%Scroll[/code] area whose place on screen is set in
## the scene: 330 wide, the forecast's width, above the turn bar, over the HUD's right column,
## which gives way while targeting docks ([BattleHud]). A panel taller than the area (the forecast
## with its breakdown open) scrolls, following focus and the mouse wheel, instead of growing over
## the turn bar; the bar's room is kept in the screen margin, so a panel keeps its 330 when the bar
## shows.
## The host and the area let clicks through, so clicks off a panel reach the board.[br]
## [b]Focus:[/b] while a panel is open some control inside it always has focus, so a pad or the
## keyboard can always move: each frame ([method keep_focus]) a top panel that lost focus to a
## click elsewhere gets it back ([method BattlePanel.restore_focus]). The host pauses with the
## tree, so the pause menu keeps its own focus.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

# ============================================================
# INPUT MAP SETUP:
#   Mouse wheel up / down   (read in _input while a panel taller than the area shows and the
#                            pointer is over it: scrolls the area. The panels stop mouse events,
#                            so the wheel never reaches the scroll through the GUI)
# ============================================================

# ASSUMPTION: P24 532, a notch scrolls an eighth of the area's height.
## How far one wheel notch scrolls, as a share of the area's visible height.[br]
## [b]0.0:[/b] the wheel never scrolls. [b]1.0:[/b] a whole area per notch.
@export_range(0.0, 1.0, 0.025) var wheel_share: float = 0.125

var _stack: Array[BattlePanel] = []
# The scrollbar's room the area keeps at its right, in base units.
var _bar_room: float = 0.0

@onready var _slot: Control = %Slot
@onready var _scroll: ScrollContainer = %Scroll


func _ready() -> void:
	_reserve_bar_room()


func _process(_delta: float) -> void:
	keep_focus()


func _input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	var direction: float = 0.0
	if button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		direction = 1.0
	elif button.button_index == MOUSE_BUTTON_WHEEL_UP:
		direction = -1.0
	if direction == 0.0 or not scroll_by_wheel(button.global_position, direction * button.factor):
		return
	get_viewport().set_input_as_handled()


## Scrolls the area by [param notches] wheel notches (down positive) when the top panel is taller
## than the area and [param at], a screen position, is over the panel's shown part. Returns
## whether it scrolled. [method _input] calls it for the wheel; tests call it to stand for one.
func scroll_by_wheel(at: Vector2, notches: float) -> bool:
	var panel: BattlePanel = top()
	if panel == null or not panel.is_visible_in_tree() or not is_overflowing():
		return false
	var shown: Rect2 = panel.get_global_rect().intersection(get_area_rect())
	if not shown.has_point(at):
		return false
	var before: int = _scroll.scroll_vertical
	_scroll.scroll_vertical = before + roundi(notches * wheel_share * _scroll.size.y)
	return _scroll.scroll_vertical != before


## Whether the open panels are taller than the area, so it scrolls.
func is_overflowing() -> bool:
	return _slot.get_combined_minimum_size().y > _scroll.size.y


## Opens an instance of [param scene] (a [BattlePanel] scene) on top with [param payload], and
## returns it; null, opening nothing, when [param scene] is unset or isn't a panel.
func open(scene: PackedScene, payload: Variant) -> BattlePanel:
	if scene == null:
		push_error("PanelHost: no panel scene given")
		return null
	var panel: BattlePanel = scene.instantiate() as BattlePanel
	if panel == null:
		push_error("PanelHost: %s is not a BattlePanel scene" % [scene.resource_path])
		return null
	_slot.add_child(panel)
	_stack.append(panel)
	panel.open_with(payload)
	_show_top()
	return panel


## Closes the top panel and shows the one under it. Returns false, doing nothing, when the stack
## is empty.
func back() -> bool:
	if _stack.is_empty():
		return false
	var closing: BattlePanel = _stack.pop_back()
	_free(closing)
	_show_top()
	return true


## Closes every panel.
func flush() -> void:
	while not _stack.is_empty():
		var closing: BattlePanel = _stack.pop_back()
		_free(closing)


## The panel taking input; null when none is open.
func top() -> BattlePanel:
	return null if _stack.is_empty() else _stack[_stack.size() - 1]


## How many panels are open.
func depth() -> int:
	return _stack.size()


## Gives the top panel focus back when no control inside it has focus. [method Node._process]
## calls it each frame; tests call it to stand for one. Returns whether it moved focus.
func keep_focus() -> bool:
	var panel: BattlePanel = top()
	if panel == null or not panel.is_visible_in_tree():
		return false
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and panel.is_ancestor_of(focused):
		return false
	panel.restore_focus()
	return true


## The area panels show in, on screen, the scrollbar's room beside it left out; a panel's part
## outside it is clipped and scrolls into view.
func get_area_rect() -> Rect2:
	var area: Rect2 = _scroll.get_global_rect()
	area.size.x -= _bar_room * get_global_transform().get_scale().x
	return area


## The width panels lay out in, the area less the scrollbar's reserved room.
func get_column_width() -> float:
	return _slot.size.x


# The area reserves the bar's room ([constant ScrollContainer.SCROLL_MODE_RESERVE]), so a panel
# keeps the column's width when the bar shows, and widens right by that room into the screen
# margin; a bar wider than the margin takes the rest from the left.
func _reserve_bar_room() -> void:
	var bar: float = _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var margin: float = maxf(-_scroll.offset_right, 0.0)
	var into_margin: float = minf(bar, margin)
	_scroll.offset_right += into_margin
	_scroll.offset_left -= bar - into_margin
	_bar_room = bar


func _show_top() -> void:
	var last: int = _stack.size() - 1
	for i: int in _stack.size():
		var panel: BattlePanel = _stack[i]
		var is_top: bool = i == last
		panel.visible = is_top
		panel.process_mode = Node.PROCESS_MODE_INHERIT if is_top else Node.PROCESS_MODE_DISABLED
	if last >= 0:
		_stack[last].focus_first()


func _free(panel: BattlePanel) -> void:
	if not is_instance_valid(panel):
		return
	_slot.remove_child(panel)
	panel.queue_free()
