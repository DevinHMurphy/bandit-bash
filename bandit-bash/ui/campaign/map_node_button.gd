# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     map_node_button.gd
# Author:
# Created:  November 14, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name MapNodeButton
extends Button
## One node of the campaign map: a circle on the panel, ringed and lettered in its type's colour
## (or showing its icon), marked by where it stands on the run's route ([enum Mark]): a reachable
## node ringed in [member reachable_color] on the raised panel, the route in [member route_color],
## the current node filled with the parchment token.
##
## Only a [constant Mark.REACHABLE] node takes focus and presses; the others stay disabled, but
## still show their tooltip and report hovering, so any node can be inspected. Placed and wired by
## [CampaignMapView], which sets its colour, letter and mark; it reads no input action itself.

## How far a chosen stop's press shrinks it, then swells it (motion.md, Choose a stop: 0.95 →
## 1.08). [b]Units:[/b] times its size.
const PRESS_LOW: float = 0.95

## See [constant PRESS_LOW]: the size the press ends at, held while the screen pushes in.
const PRESS_HIGH: float = 1.08

## Where the node stands on the run's route.
enum Mark {
	## Not on the route and not reachable: dimmed and inert.
	OTHER = 0,
	## One of the nodes the run can enter next: focusable and pressable.
	REACHABLE = 1,
	## On the route taken, before the current node.
	VISITED = 2,
	## The node the run last entered.
	CURRENT = 3,
}

# What focus on a node sounds (Godot_FE's campaign_map_room.gd).
const _FOCUS_CUE: StringName = &"campaign_map_room_hovered"

# The ring of a stop off the route and out of reach, in its type's colour: the boards' 2.
const _RING_WIDTH: int = 2

# A corner radius past any node's half side, which StyleBoxFlat caps to a circle.
const _ROUND: int = 64

## How a node off the route and out of reach is tinted (Godot_FE drew its unfocused rooms at
## [code]#828282[/code]).[br]
## [b]White:[/b] no dimming.
@export var dimmed_modulate: Color = Color("828282")

## The outline of a reachable node, so the choices stand out. Defaults to the [code]accent[/code]
## token.
@export var reachable_color: Color = UiTokens.color(UiTokens.ACCENT)

## The outline of a node on the route taken, the current one included. Defaults to the
## [code]block[/code] token (the player's side).
@export var route_color: Color = UiTokens.color(UiTokens.BLOCK)

# A greybox outline width; Godot_FE marked reachable rooms with a highlight animation and visited
# rooms as selected, with no width to carry over.

## How thick the outline of a reachable or route node is.[br]
## [b]Units:[/b] pixels at the base size. [b]0:[/b] no outline, only the colour shows the mark.
@export_range(0, 8, 1) var outline_width: int = 3

## The node's [CampaignGraph] id.
var node_id: int = CampaignGraph.NO_NODE

## The node's type.
var node_type: CampaignGraph.NodeType = CampaignGraph.NodeType.STANDARD

var _mark: Mark = Mark.OTHER
var _fill: Color = Color.GRAY


# Focus on a node sounds Godot_FE's room-hover cue, not the menu cursor ([UiSoundHook]); so does
# the mouse moving onto a reachable one, which takes no focus.
func _ready() -> void:
	set_meta(UiSoundHook.FOCUS_CUE_META, _FOCUS_CUE)
	mouse_entered.connect(_on_mouse_entered)


## Shows node [param id] of [param type]: its [param fill] colour, its [param node_icon] when
## set, else its [param letter], and [param tooltip] on hover.
func setup(
		id: int,
		type: CampaignGraph.NodeType,
		tooltip: String,
		fill: Color,
		letter: String,
		node_icon: Texture2D
) -> void:
	node_id = id
	node_type = type
	_fill = fill
	icon = node_icon
	text = "" if node_icon != null else letter
	tooltip_text = tooltip
	_apply_mark()


## Marks the node as [param mark]: how it is drawn, and whether it takes focus and presses.
func set_mark(mark: Mark) -> void:
	_mark = mark
	_apply_mark()


## How the node is marked.
func get_mark() -> Mark:
	return _mark


## Plays the chosen stop's press over Motion's Instant: about its centre it shrinks to
## [constant PRESS_LOW], then swells to [constant PRESS_HIGH] and stays there; returns the tween.
## Under reduced motion it fades up from Motion's flash alpha instead, at its own size.
func play_press() -> Tween:
	if Motion.reduced:
		return Motion.pulse(self, PRESS_HIGH)
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	offset_transform_scale = Vector2.ONE
	var half: float = Motion.seconds(Motion.Duration.INSTANT) * 0.5
	var made: Tween = Motion.tween(self)
	Motion.apply_ease(made.tween_property(
			self, ^"offset_transform_scale", Vector2(PRESS_LOW, PRESS_LOW), half
	), Motion.Ease.EXIT)
	Motion.apply_ease(made.tween_property(
			self, ^"offset_transform_scale", Vector2(PRESS_HIGH, PRESS_HIGH), half
	), Motion.Ease.SETTLE)
	return made


func _apply_mark() -> void:
	var is_reachable: bool = _mark == Mark.REACHABLE
	disabled = not is_reachable
	focus_mode = Control.FOCUS_ALL if is_reachable else Control.FOCUS_NONE
	modulate = dimmed_modulate if _mark == Mark.OTHER else Color.WHITE
	var ring: Color = _fill
	var width: int = _RING_WIDTH
	if is_reachable:
		ring = reachable_color
		width = outline_width
	elif _mark != Mark.OTHER:
		ring = route_color
		width = outline_width
	var back: Color = UiTokens.color(UiTokens.PANEL)
	if _mark == Mark.CURRENT:
		back = UiTokens.color(UiTokens.PARCHMENT)
	elif is_reachable:
		back = UiTokens.color(UiTokens.PANEL_RAISED)
	for style_name: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = back.lightened(0.15) if style_name == &"hover" else back
		box.border_color = ring
		box.set_border_width_all(width)
		# StyleBoxFlat caps a corner at half the side, so this draws a circle at any size.
		box.set_corner_radius_all(_ROUND)
		box.anti_aliasing = true
		add_theme_stylebox_override(style_name, box)
	# The current node's parchment keeps the theme's dark letter; every other stop is lettered in
	# its type's colour, as the key draws it.
	for color_name: StringName in [&"font_color", &"font_disabled_color", &"font_hover_color"]:
		if _mark == Mark.CURRENT:
			remove_theme_color_override(color_name)
		else:
			add_theme_color_override(color_name, _fill)


# ASSUMPTION: hovering a reachable node by mouse sounds the focus cue (Godot_FE's rooms sounded
# on focus only); a node already focused, or one out of reach, stays silent.
func _on_mouse_entered() -> void:
	if _mark == Mark.REACHABLE and not has_focus():
		Sound.play(_FOCUS_CUE)
