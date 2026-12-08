# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     action_ring.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ActionRing
extends Control
## The radial action menu's ring around the acting unit (CActionMenu6): the hub ring inside the
## wedges, the gold notch turned toward the pointed wedge, and the eight [ActionWedge]s, made from
## [member wedge_scene] by [method build]. It sits on top of the screen
## ([member CanvasItem.top_level]) so the panel slot doesn't clip it, centred on the unit by
## [method centre_on]. Drawn, not styled; [ActionMenu] reads input and plays its motion. It holds
## no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## The wedge placed in each slot: an [ActionWedge] scene.[br]
## [b]Unset:[/b] [method build] makes no wedges and an error is reported.
@export var wedge_scene: PackedScene = null

## The wedges' inner radius, given to each wedge ([member ActionWedge.inner_radius]).[br]
## [b]Units:[/b] pixels.
@export_range(16.0, 256.0, 1.0) var inner_radius: float = 64.0

## The wedges' outer radius ([member ActionWedge.outer_radius]).[br]
## [b]Units:[/b] pixels.
@export_range(32.0, 320.0, 1.0) var outer_radius: float = 128.0

## The room kept around the wedges for the key chips, so the ring's rect holds them all.[br]
## [b]Units:[/b] pixels.
@export_range(0.0, 96.0, 1.0) var margin: float = 32.0

## The radius of the hub's ring, inside the wedges, and of the notch's tip.[br]
## [b]Units:[/b] pixels.
@export_range(8.0, 256.0, 1.0) var hub_radius: float = 62.0

## The notch's width and depth: a gold triangle pointing out from the hub.[br]
## [b]Units:[/b] pixels.
@export var notch_size: Vector2 = Vector2(14.0, 9.0)

## The angle the notch points at, as [method ActionWedge.get_direction_angle]; tweened.[br]
## [b]Units:[/b] radians.
var notch_angle: float = -PI * 0.5:
	set(value):
		notch_angle = value
		queue_redraw()

## How visible the notch is, 0.0 (nothing pointed) to 1.0; tweened.
var notch_weight: float = 0.0:
	set(value):
		notch_weight = value
		queue_redraw()

## The hub's scale around the centre, 0.6 to 1.0 as the ring opens; tweened.
var plate_scale: float = 1.0:
	set(value):
		plate_scale = value
		queue_redraw()

var _wedges: Array[ActionWedge] = []

@onready var _reason: WedgeReason = %Reason


func _ready() -> void:
	top_level = true
	size = Vector2.ONE * 2.0 * (outer_radius + margin)
	pivot_offset = size * 0.5


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var edge: Color = UiTokens.combat_color(UiTokens.COMBAT_PANEL_BORDER)
	# ASSUMPTION: (P24 435) the board's Choose and Cancel folds on the hub aren't drawn; the hint
	# bar names both.
	draw_arc(centre, hub_radius * plate_scale, 0.0, TAU, 48, edge, 1.0, true)
	if notch_weight <= 0.0:
		return
	var direction: Vector2 = Vector2.from_angle(notch_angle)
	var side: Vector2 = direction.orthogonal()
	var base_centre: Vector2 = centre + direction * (hub_radius - notch_size.y) * plate_scale
	var tip: Vector2 = centre + direction * hub_radius * plate_scale
	var gold: Color = UiTokens.combat_color(UiTokens.COMBAT_GOLD)
	gold.a *= notch_weight
	draw_colored_polygon(PackedVector2Array([
		base_centre + side * notch_size.x * 0.5,
		tip + direction * notch_size.y,
		base_centre - side * notch_size.x * 0.5,
	]), gold)


## Makes the eight wedges, slot 0 (up) to 7 clockwise, in this order, freeing any made before.
## Returns them, indexed by slot.
func build() -> Array[ActionWedge]:
	for wedge: ActionWedge in _wedges:
		wedge.queue_free()
	_wedges.clear()
	if wedge_scene == null:
		push_error("ActionRing: no wedge scene set")
		return _wedges
	for slot: int in ActionWedge.SLOT_COUNT:
		var wedge: ActionWedge = wedge_scene.instantiate() as ActionWedge
		if wedge == null:
			push_error("ActionRing: %s is not an ActionWedge scene" % [wedge_scene.resource_path])
			return _wedges
		wedge.inner_radius = inner_radius
		wedge.outer_radius = outer_radius
		add_child(wedge)
		wedge.slot = slot
		wedge.pivot_offset = size * 0.5
		_wedges.append(wedge)
	return _wedges.duplicate()


## Centres the ring on [param point], in the canvas's space, kept wholly inside [param bounds]
## when it fits.
func centre_on(point: Vector2, bounds: Rect2) -> void:
	var at: Vector2 = point - size * 0.5
	if bounds.size.x >= size.x and bounds.size.y >= size.y:
		at.x = clampf(at.x, bounds.position.x, bounds.end.x - size.x)
		at.y = clampf(at.y, bounds.position.y, bounds.end.y - size.y)
	global_position = at


## The ring's centre, in the canvas's space.
func get_centre() -> Vector2:
	return global_position + size * 0.5


## The tip a greyed wedge's reason shows in, drawn over the wedges.
func get_reason() -> WedgeReason:
	return _reason
