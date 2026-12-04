# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     focus_ring.gd
# Author:
# Created:  December 3, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name FocusRing
extends Control
## The one focus outline: a border in a token colour, drawn over the focused control's rect, that
## glides to each new focus over [code]Motion.Duration.INSTANT[/code] with the Move ease.
##
## Follows its viewport's [signal Viewport.gui_focus_changed]. It jumps instead of gliding under
## reduced motion or [code]Motion.instant[/code], and when it was hidden. It hides when focus
## leaves, goes to a hidden control, or was hidden by a mouse click (the project shows no focus
## state on pointer events). Each frame it re-reads the rect, so it follows a scroll or a layout;
## a control partly outside the window (a list scrolled) is outlined where it shows.
## Place it on an overlay above the screens, with the themes' focus boxes cleared there; it ignores
## the mouse and runs while paused. Draws itself, so no theme type is needed.
##
## @tutorial(Motion): docs/design/ui-redesign/motion.md

## The outline's width, drawn inside the focused control's rect (tokens.json, focus.outline).
## [b]Units:[/b] base units. [b]0:[/b] nothing is drawn.
@export_range(0.0, 8.0, 1.0) var outline_width: float = 2.0:
	set(value):
		outline_width = value
		if not is_node_ready():
			return
		_build_box()

## The outline's corner radius, as the theme's focus boxes have it. [b]Units:[/b] base units.
## [b]0:[/b] square corners.
@export_range(0, 16, 1) var corner_radius: int = 4:
	set(value):
		corner_radius = value
		if not is_node_ready():
			return
		_build_box()

## The [UiTokens] colour of the outline: the out-of-battle [constant UiTokens.ACCENT].
@export var color_token: StringName = UiTokens.ACCENT:
	set(value):
		color_token = value
		if not is_node_ready():
			return
		_build_box()

## The battle's [UiTokens] combat colour of the outline ([constant UiTokens.COMBAT_GOLD] for the
## battle's ring), read with [method UiTokens.combat_color] in place of [member color_token].[br]
## [b]Empty:[/b] the ring takes [member color_token], as out of battle.
@export var combat_color_token: StringName = &"":
	set(value):
		combat_color_token = value
		if not is_node_ready():
			return
		_build_box()

# The control the ring outlines; null while hidden.
var _target: Control = null
# The glide to the target's rect; null or finished once the ring sits on it.
var _glide: Tween = null
var _box: StyleBoxFlat = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_build_box()
	hide()
	get_viewport().gui_focus_changed.connect(_on_viewport_gui_focus_changed)
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		_on_viewport_gui_focus_changed(focused)


# Focus can change with no signal (released, its control hidden or freed, its state hidden by a
# click or shown again by a key), and a focused control can move; a glide on its way is left to
# land.
func _process(_delta: float) -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if not _is_shown_focus(focused):
		if _target != null:
			_lose_target()
		return
	if focused != _target:
		_follow(focused)
		return
	if _is_gliding():
		return
	var rect: Rect2 = _rect_of(_target)
	if rect != Rect2(position, size):
		_place(rect)


# ASSUMPTION: a Control drawing its own box, not a Panel: a Panel draws the theme's panel fill, and
# a theme type for the ring belongs to ui/theme/.
func _draw() -> void:
	if outline_width <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return
	draw_style_box(_box, Rect2(Vector2.ZERO, size))


## The control the ring outlines now; null while it is hidden.
func get_target() -> Control:
	return _target


## Whether the ring is on its way to a new focus.
func is_gliding() -> bool:
	return _is_gliding()


func _is_gliding() -> bool:
	return _glide != null and _glide.is_valid() and _glide.is_running()


# Focus visible to the player: the control has it, shows in the tree, and the focus state isn't
# hidden (Control.has_focus(true) is false after a mouse click; see project.godot's
# gui/common/show_focus_state_on_pointer_event).
func _is_shown_focus(control: Control) -> bool:
	return (
			is_instance_valid(control)
			and control.is_visible_in_tree()
			# ASSUMPTION: it hides with a click's hidden focus, as the theme's focus boxes do.
			and control.has_focus(true)
	)


# control's rect in the ring's parent's space, wherever either sits (a CanvasLayer included), cut
# to the window: the ring never reaches past it, and the part of a control that shows is outlined.
func _rect_of(control: Control) -> Rect2:
	var on_screen: Rect2 = control.get_global_transform_with_canvas() * Rect2(
			Vector2.ZERO, control.size
	)
	on_screen = on_screen.intersection(get_viewport().get_visible_rect())
	var parent_to_screen: Transform2D = (
			get_global_transform_with_canvas() * get_transform().affine_inverse()
	)
	return parent_to_screen.affine_inverse() * on_screen


func _place(rect: Rect2) -> void:
	position = rect.position
	size = rect.size


func _lose_target() -> void:
	_target = null
	_stop_glide()
	hide()


func _stop_glide() -> void:
	if _glide != null and _glide.is_valid():
		_glide.kill()
	_glide = null


func _build_box() -> void:
	_box = StyleBoxFlat.new()
	_box.draw_center = false
	_box.set_border_width_all(roundi(outline_width))
	_box.set_corner_radius_all(corner_radius)
	_box.border_color = (
			UiTokens.color(color_token) if combat_color_token.is_empty()
			else UiTokens.combat_color(combat_color_token)
	)
	queue_redraw()


# Outlines control: a glide from the focus before, or a jump when the ring was hidden, under
# reduced motion or while Motion is instant.
func _follow(control: Control) -> void:
	_stop_glide()
	var was_shown: bool = visible and _target != null
	_target = control
	var rect: Rect2 = _rect_of(control)
	show()
	if not was_shown or Motion.reduced or Motion.instant:
		_place(rect)
		return
	_glide = Motion.tween(self).set_parallel(true)
	var length: float = Motion.seconds(Motion.Duration.INSTANT)
	Motion.apply_ease(_glide.tween_property(self, ^"position", rect.position, length), (
			Motion.Ease.MOVE
	))
	Motion.apply_ease(_glide.tween_property(self, ^"size", rect.size, length), Motion.Ease.MOVE)


func _on_viewport_gui_focus_changed(node: Control) -> void:
	if _is_shown_focus(node):
		_follow(node)
	elif _target != null:
		_lose_target()
