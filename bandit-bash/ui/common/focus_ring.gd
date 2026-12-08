# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     focus_ring.gd
# Author:
# Created:  December 3, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name FocusRing
extends Control
## The one focus outline: a border in a token colour over the focused control's rect, with that
## control's own corners, gliding to each new focus over [code]Motion.Duration.INSTANT[/code] with
## the Move ease; it jumps under reduced motion, [code]Motion.instant[/code], or when it was hidden.
##
## Follows its viewport's [signal Viewport.gui_focus_changed] and re-reads the rect each frame, so
## it follows a scroll or a layout, outlining only the part inside the window. A focused control
## with a [constant OUTLINE_METHOD] method has the control it names outlined in its place. It hides
## when focus leaves, goes to a hidden control, is hidden by a mouse click, or its control is freed.
## Place it on an overlay above the screens, with the themes' focus boxes cleared there; it ignores
## the mouse and runs while paused. Draws itself, so no theme type is needed.
##
## @tutorial(Motion): docs/design/ui-redesign/motion.md

## A focused control may have this method, [code]func get_focus_outline_control() -> Control[/code],
## to have the control it returns outlined in its place (the commander carousel names its selected
## card). Null, or a control not visible: the focused control is outlined.
const OUTLINE_METHOD: StringName = &"get_focus_outline_control"

# The style boxes whose corners the ring takes, the first flat one found: the theme's focus fill,
# drawn under focus in the control's shape, then the control's own look (a button's, a panel's).
# ASSUMPTION: P24 490 - these three boxes, the first flat one, not the box of the state drawn now.
const _CORNER_STYLES: Array[StringName] = [&"focus", &"normal", &"panel"]

## The outline's width, drawn inside the focused control's rect (tokens.json, focus.outline).
## [b]Units:[/b] base units. [b]0:[/b] nothing is drawn.
@export_range(0.0, 8.0, 1.0) var outline_width: float = 2.0:
	set(value):
		outline_width = value
		if not is_node_ready():
			return
		_build_box()

## The outline's corner radius for a control with no flat style box to take its corners from (a
## container, or a look drawn by a texture). [b]Units:[/b] base units. [b]0:[/b] square corners.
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

# The control the ring outlines; null while hidden. It is freed with no signal when its control is
# freed while focused, and a freed object compares equal to null: test it with is_instance_valid.
var _target: Control = null
# The glide to the target's rect; null or finished once the ring sits on it.
var _glide: Tween = null
var _box: StyleBoxFlat = null
# The target's style box whose corners the ring draws; null: corner_radius on every corner.
var _corner_source: StyleBoxFlat = null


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
		if _is_showing():
			_lose_target()
		return
	var outlined: Control = _outlined_for(focused)
	if outlined != _target or not is_instance_valid(_target):
		_follow(outlined)
		return
	if _is_gliding():
		return
	var rect: Rect2 = _rect_of(_target)
	if rect != Rect2(position, size):
		_place(rect)


# A Control drawing its own box, not a Panel: a Panel draws the theme's panel fill, and a theme
# type for the ring belongs to ui/theme/.
func _draw() -> void:
	if outline_width <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return
	draw_style_box(_box, Rect2(Vector2.ZERO, size))


## The control the ring outlines now; null while it is hidden.
func get_target() -> Control:
	return _target if is_instance_valid(_target) else null


## Whether the ring is on its way to a new focus.
func is_gliding() -> bool:
	return _is_gliding()


func _is_gliding() -> bool:
	return _glide != null and _glide.is_valid() and _glide.is_running()


# Whether the ring shows or holds a target. Its visibility is read too: a target freed while
# focused compares equal to null, and the ring would stay over no control.
func _is_showing() -> bool:
	return visible or is_instance_valid(_target)


# Focus visible to the player: the control has it, shows in the tree, and the focus state isn't
# hidden (Control.has_focus(true) is false after a mouse click; see project.godot's
# gui/common/show_focus_state_on_pointer_event).
func _is_shown_focus(control: Control) -> bool:
	return (
			is_instance_valid(control)
			and control.is_visible_in_tree()
			# It hides with a click's hidden focus, as the theme's focus fills do.
			and control.has_focus(true)
	)


# The control outlined for focused: the one it names through OUTLINE_METHOD while that shows,
# else focused itself.
func _outlined_for(focused: Control) -> Control:
	if not focused.has_method(OUTLINE_METHOD):
		return focused
	var named: Control = focused.call(OUTLINE_METHOD) as Control
	if is_instance_valid(named) and named.is_visible_in_tree():
		return named
	return focused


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
	_corner_source = null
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
	_box.border_color = (
			UiTokens.color(color_token) if combat_color_token.is_empty()
			else UiTokens.combat_color(combat_color_token)
	)
	_apply_corners()


# Each corner as the target's style box draws it, so a radius-6 card gets a radius-6 ring and a
# box with unequal corners keeps each; corner_radius on every corner when there is none to read.
func _apply_corners() -> void:
	if _corner_source == null:
		_box.set_corner_radius_all(corner_radius)
	else:
		_box.corner_radius_top_left = _corner_source.corner_radius_top_left
		_box.corner_radius_top_right = _corner_source.corner_radius_top_right
		_box.corner_radius_bottom_right = _corner_source.corner_radius_bottom_right
		_box.corner_radius_bottom_left = _corner_source.corner_radius_bottom_left
	queue_redraw()


# control's first flat style box of _CORNER_STYLES; null when it has none (a container, a look
# drawn by a texture), and the ring falls back to corner_radius.
func _corner_source_of(control: Control) -> StyleBoxFlat:
	for style: StringName in _CORNER_STYLES:
		if not control.has_theme_stylebox(style):
			continue
		var flat: StyleBoxFlat = control.get_theme_stylebox(style) as StyleBoxFlat
		if flat != null:
			return flat
	return null


# Outlines control: a glide from the focus before, or a jump when the ring was hidden, under
# reduced motion or while Motion is instant. Its corners change at once.
func _follow(control: Control) -> void:
	_stop_glide()
	var was_shown: bool = visible and is_instance_valid(_target)
	_target = control
	_corner_source = _corner_source_of(control)
	_apply_corners()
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
		_follow(_outlined_for(node))
	elif _is_showing():
		_lose_target()
