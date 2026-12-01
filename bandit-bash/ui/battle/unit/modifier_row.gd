# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     modifier_row.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name ModifierRow
extends Control
## A unit's active modifiers as a row of [ModifierIcon]s under its Stance pips on [UnitInfo]
## (RF-063): one per source, in the order [ModifierViewModel.read_unit] gives them, hidden while
## there are none.[br]
## The row is clipped to its own width, the HP bar's 44 units, where 2 icons fit with the
## [code]ModifierStrip[/code] gap. Icons that fit are centred. More than fit start at the left and
## scroll slowly to the last and back, pausing at each end, so every icon shows in turn; the
## scroll holds still while [method set_held] (the mouse over the row, so its tooltip's icon stays
## put). It draws what it is handed and holds no rules; it never takes the mouse.
##
## @tutorial(RF-063): docs/design/rebalance-and-features.md

## The icon placed for each modifier: a [ModifierIcon] scene.[br]
## [b]Unset:[/b] no icons show and an error is reported.
@export var icon_scene: PackedScene = null

# ASSUMPTION: no basis in the vision, the plan or Godot_FE; slow enough to read each glyph as it
# passes (about a second and a half per icon).
## How fast an overflowing row scrolls.[br]
## [b]Units:[/b] base units per second. [b]0.0:[/b] it never scrolls; the icons past the row's
## width can't be seen on the board (the unit detail still lists them).
@export_range(0.0, 200.0, 1.0) var scroll_speed: float = 12.0

# ASSUMPTION: no basis; long enough to read the two icons at an end before the row moves on.
## How long an overflowing row rests at each end before it scrolls back.[br]
## [b]Units:[/b] seconds. [b]0.0:[/b] it turns at each end without resting.
@export_range(0.0, 10.0, 0.1) var end_pause: float = 1.5

# The modifiers shown, in order.
var _views: Array[ModifierViewModel] = []

# The scroll running while the icons overflow; null otherwise.
var _scroll: Tween = null

var _is_held: bool = false

@onready var _strip: HBoxContainer = %Strip


func _ready() -> void:
	resized.connect(_lay_out)
	_lay_out()


## Shows [param views], one icon each; an empty list hides the row.
func show_modifiers(views: Array[ModifierViewModel]) -> void:
	_views = views.duplicate()
	visible = not _views.is_empty()
	if icon_scene == null:
		if not _views.is_empty():
			push_error("ModifierRow: no icon scene set")
		return
	while _strip.get_child_count() < _views.size():
		_strip.add_child(icon_scene.instantiate())
	for i: int in _strip.get_child_count():
		var icon: ModifierIcon = _strip.get_child(i) as ModifierIcon
		if icon == null:
			continue
		icon.visible = i < _views.size()
		icon.show_modifier(_views[i] if icon.visible else null)
	_lay_out()


## The modifiers shown, in order.
func get_views() -> Array[ModifierViewModel]:
	return _views.duplicate()


## The icons shown, in order.
func get_icons() -> Array[ModifierIcon]:
	var icons: Array[ModifierIcon] = []
	for child: Node in _strip.get_children():
		var icon: ModifierIcon = child as ModifierIcon
		if icon != null and icon.visible:
			icons.append(icon)
	return icons


## The icon under the mouse, inside the row's clip; null for none or while hidden.
func icon_under_mouse() -> ModifierIcon:
	if not is_visible_in_tree():
		return null
	if not Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
		return null
	for icon: ModifierIcon in get_icons():
		if Rect2(Vector2.ZERO, icon.size).has_point(icon.get_local_mouse_position()):
			return icon
	return null


## Holds the scroll still while [param is_held] (the mouse is over the row); lets it run on after.
func set_held(is_held: bool) -> void:
	_is_held = is_held
	if _scroll == null:
		return
	if is_held:
		_scroll.pause()
	else:
		_scroll.play()


## Whether the icons overflow the row, so it scrolls.
func is_scrolling() -> bool:
	return _scroll != null


## How far the row can scroll: the icons' width past the row's. [b]Units:[/b] base units; 0 when
## they fit.
func get_scroll_range() -> float:
	return maxf(_strip_width() - size.x, 0.0)


## How far the row is scrolled now. [b]Units:[/b] base units, 0 at the first icon.
func get_scroll() -> float:
	return -_strip.position.x if is_scrolling() else 0.0


## Runs the scroll on by [param seconds] at once, for tests, which step no frames. Does nothing
## while it doesn't scroll or is held.
func advance_scroll(seconds: float) -> void:
	if _scroll != null and not _is_held:
		_scroll.custom_step(seconds)


## Stops the scroll at [param offset] (clamped to [method get_scroll_range]), for tests and
## captures; [method show_modifiers] starts it again.
func set_scroll(offset: float) -> void:
	_stop_scroll()
	if get_scroll_range() <= 0.0:
		return
	_strip.position.x = -clampf(offset, 0.0, get_scroll_range())


## Whether the icon at [param index] lies wholly inside the row's clip now, as the strip lays it
## out (computed, so it holds before the strip's next sort).
func is_icon_shown(index: int) -> bool:
	var icons: Array[ModifierIcon] = get_icons()
	if not visible or index < 0 or index >= icons.size():
		return false
	var gap: float = float(_strip.get_theme_constant(&"separation"))
	var left: float = _strip.position.x
	for i: int in index:
		left += icons[i].get_combined_minimum_size().x + gap
	var right: float = left + icons[index].get_combined_minimum_size().x
	return left >= -0.5 and right <= size.x + 0.5


# Centres icons that fit; starts icons that overflow at the left and scrolls them.
func _lay_out() -> void:
	if not is_node_ready():
		return
	_stop_scroll()
	var width: float = _strip_width()
	_strip.size = Vector2(width, size.y)
	var spare: float = size.x - width
	if spare >= 0.0 or not visible:
		_strip.position = Vector2(roundf(maxf(spare, 0.0) / 2.0), 0.0)
		return
	_strip.position = Vector2.ZERO
	if scroll_speed <= 0.0:
		return
	var travel: float = -spare
	var seconds: float = travel / scroll_speed
	_scroll = create_tween()
	_scroll.set_loops()
	_scroll.tween_interval(maxf(end_pause, 0.0))
	_scroll.tween_property(_strip, ^"position:x", -travel, seconds)
	_scroll.tween_interval(maxf(end_pause, 0.0))
	_scroll.tween_property(_strip, ^"position:x", 0.0, seconds)
	if _is_held:
		_scroll.pause()


func _stop_scroll() -> void:
	if _scroll != null:
		_scroll.kill()
		_scroll = null


# The icons' width with the strip's gap between them, as the strip lays them out.
func _strip_width() -> float:
	var icons: Array[ModifierIcon] = get_icons()
	if icons.is_empty():
		return 0.0
	var gap: float = float(_strip.get_theme_constant(&"separation"))
	var width: float = gap * float(icons.size() - 1)
	for icon: ModifierIcon in icons:
		width += icon.get_combined_minimum_size().x
	return width
