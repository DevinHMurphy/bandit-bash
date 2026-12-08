# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     action_wedge.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ActionWedge
extends Button
## One wedge of the radial action menu ([ActionMenu]): an annular sector of the ring at its
## [member slot], its action's glyph and name inside, its key's [ActionKeyChip] just outside
## (CActionMenu6). Drawn, not styled: the control covers the whole ring, and [method _has_point]
## takes only its sector, so the eight wedges tile the ring for the mouse.[br]
## A greyed wedge is disabled and drawn with a dashed grey outline; pointing at it shows its
## reason, which [ActionMenu] places ([method get_tip_anchor]). The pointed wedge slides out and
## turns gold; [member slide] and [member point_weight] are tweened by [ActionMenu] through Motion.
## It holds no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## The ring's slots, clockwise from up (CActionMenu6).
const SLOT_COUNT: int = 8

## The angle between two slots' centres. [b]Units:[/b] radians.
const SLOT_ANGLE: float = TAU / float(SLOT_COUNT)

## The board's inner radius of the ring: the hub inside shows the unit.[br]
## [b]Units:[/b] pixels.
@export_range(16.0, 256.0, 1.0) var inner_radius: float = 64.0:
	set(value):
		inner_radius = value
		queue_redraw()

## The board's outer radius of the ring.[br]
## [b]Units:[/b] pixels.
@export_range(32.0, 320.0, 1.0) var outer_radius: float = 128.0:
	set(value):
		outer_radius = value
		_place_chip()
		queue_redraw()

## The gap between two wedges, split between their sides.[br]
## [b]Units:[/b] degrees. [b]0.0:[/b] the wedges touch.
@export_range(0.0, 15.0, 0.5) var gap_degrees: float = 3.0:
	set(value):
		gap_degrees = value
		queue_redraw()

## How far the pointed wedge slides out from the ring's centre (motion.md: point).[br]
## [b]Units:[/b] pixels.
@export_range(0.0, 24.0, 1.0) var slide_distance: float = 6.0

## How far outside the ring the key chip's centre sits.[br]
## [b]Units:[/b] pixels.
@export_range(0.0, 64.0, 1.0) var key_gap: float = 16.0:
	set(value):
		key_gap = value
		_place_chip()

## The glyph's size, drawn in the icon font of [member glyph_theme_type].[br]
## [b]Units:[/b] pixels.
@export_range(12, 48, 1) var glyph_size: int = 22:
	set(value):
		glyph_size = value
		queue_redraw()

## The theme type whose font draws the glyph: the battle theme's icon font.
@export var glyph_theme_type: StringName = &"ModifierGlyph"

## The theme type whose font and size draw the name. Battle text is 12 or more.
@export var label_theme_type: StringName = &"CombatLabel"

## The outline's width: on the pointed wedge, and dashed on a greyed one.[br]
## [b]Units:[/b] pixels.
@export_range(0.5, 6.0, 0.5) var pointed_line_width: float = 2.5

## The length of each dash, and of each gap, of a greyed wedge's outline.[br]
## [b]Units:[/b] pixels.
@export_range(1.0, 12.0, 0.5) var dash_length: float = 4.0

## Which slot of the ring the wedge sits in, 0 (up) to 7, clockwise.
var slot: int = 0:
	set(value):
		slot = posmod(value, SLOT_COUNT)
		_place_chip()
		queue_redraw()

## The action's name, drawn inside the wedge.
var label_text: String = "":
	set(value):
		label_text = value
		queue_redraw()

## The action's glyph, as text in the icon font ([method GlyphTable.glyph_text]); empty for none.
var glyph_text: String = "":
	set(value):
		glyph_text = value
		queue_redraw()

## Whether the action is refused now: disabled, dimmed, outlined dashed.
var is_greyed: bool = false:
	set(value):
		is_greyed = value
		disabled = value
		queue_redraw()

## How far the wedge has slid out, 0.0 to [member slide_distance]; tweened.[br]
## [b]Units:[/b] pixels.
var slide: float = 0.0:
	set(value):
		slide = value
		queue_redraw()

## How pointed the wedge looks, 0.0 (at rest) to 1.0 (gold); tweened.
var point_weight: float = 0.0:
	set(value):
		point_weight = value
		queue_redraw()

@onready var _chip: ActionKeyChip = %KeyChip


func _ready() -> void:
	flat = true
	_chip.resized.connect(_place_chip)
	resized.connect(_place_chip)
	_place_chip()


func _has_point(point: Vector2) -> bool:
	var offset: Vector2 = point - get_centre()
	var distance: float = offset.length()
	if distance < inner_radius or distance > outer_radius + slide_distance:
		return false
	return absf(angle_difference(get_direction_angle(), offset.angle())) <= SLOT_ANGLE * 0.5


func _draw() -> void:
	var outline: PackedVector2Array = get_outline()
	var fill: Color = UiTokens.combat_color(UiTokens.COMBAT_PANEL).lerp(
			UiTokens.combat_color(UiTokens.COMBAT_CHIP), point_weight
	)
	var edge: Color = UiTokens.combat_color(UiTokens.COMBAT_PANEL_BORDER)
	draw_colored_polygon(outline, fill)
	var closed: PackedVector2Array = outline.duplicate()
	closed.append(outline[0])
	if is_greyed:
		_draw_dashed(closed, UiTokens.combat_color(UiTokens.COMBAT_TEXT_MUTED))
	elif point_weight > 0.0:
		draw_polyline(closed, edge.lerp(
				UiTokens.combat_color(UiTokens.COMBAT_GOLD), point_weight
		), lerpf(1.0, pointed_line_width, point_weight), true)
	else:
		draw_polyline(closed, edge, 1.0, true)
	_draw_texts()


## The ring's centre, in the wedge's own space (the wedges and the ring share one rect).
func get_centre() -> Vector2:
	return size * 0.5


## The angle the wedge's middle points at, clockwise from right as Godot measures, up being
## -PI / 2. [b]Units:[/b] radians.
func get_direction_angle() -> float:
	return -PI * 0.5 + SLOT_ANGLE * float(slot)


## The unit vector the wedge points along.
func get_direction() -> Vector2:
	return Vector2.from_angle(get_direction_angle())


## The wedge's sector as a polygon in its own space, slid out by [member slide].
func get_outline() -> PackedVector2Array:
	var points: PackedVector2Array = []
	var half: float = SLOT_ANGLE * 0.5 - deg_to_rad(gap_degrees) * 0.5
	var middle: float = get_direction_angle()
	var centre: Vector2 = get_centre() + get_direction() * slide
	var steps: int = 12
	for i: int in steps + 1:
		var angle: float = middle - half + 2.0 * half * float(i) / float(steps)
		points.append(centre + Vector2.from_angle(angle) * outer_radius)
	for i: int in steps + 1:
		var angle: float = middle + half - 2.0 * half * float(i) / float(steps)
		points.append(centre + Vector2.from_angle(angle) * inner_radius)
	return points


## Where a reason tag starts, in the wedge's own space: just past the key chip, outward.
func get_tip_anchor() -> Vector2:
	return get_centre() + get_direction() * (outer_radius + key_gap * 2.0 + slide_distance)


## The key chip beside the wedge.
func get_chip() -> ActionKeyChip:
	return _chip


## Sets the action whose key the chip names, as [code]project.godot[/code] lists it.
func set_key_action(action: StringName) -> void:
	_chip.action = action


# The glyph above the name, centred between the radii; gold while pointed, muted while greyed.
func _draw_texts() -> void:
	var colour: Color = UiTokens.combat_color(UiTokens.COMBAT_TEXT_SOFT)
	if is_greyed:
		colour = UiTokens.combat_color(UiTokens.COMBAT_TEXT_MUTED)
	elif point_weight > 0.0:
		colour = colour.lerp(UiTokens.combat_color(UiTokens.COMBAT_GOLD_TEXT), point_weight)
	var middle: Vector2 = (
			get_centre() + get_direction() * ((inner_radius + outer_radius) * 0.5 + slide)
	)
	var label_font: Font = get_theme_font(&"font", label_theme_type)
	var label_size: int = get_theme_font_size(&"font_size", label_theme_type)
	if not glyph_text.is_empty():
		var glyph_font: Font = get_theme_font(&"font", glyph_theme_type)
		var glyph_width: float = glyph_font.get_string_size(
				glyph_text, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size
		).x
		var glyph_base: Vector2 = middle + Vector2(-glyph_width * 0.5, 0.0)
		draw_string(glyph_font, glyph_base, glyph_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				glyph_size, colour)
	var width: float = label_font.get_string_size(
			label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size
	).x
	var label_base: Vector2 = middle + Vector2(-width * 0.5, label_font.get_ascent(label_size))
	draw_string(label_font, label_base, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size,
			colour)


# Draws closed as dashes of dash_length with gaps of the same, walking its length.
func _draw_dashed(closed: PackedVector2Array, colour: Color) -> void:
	var is_on: bool = true
	var left: float = dash_length
	for i: int in closed.size() - 1:
		var from: Vector2 = closed[i]
		var to: Vector2 = closed[i + 1]
		var length: float = from.distance_to(to)
		var walked: float = 0.0
		while walked < length:
			var step: float = minf(left, length - walked)
			var a: Vector2 = from.lerp(to, walked / length)
			var b: Vector2 = from.lerp(to, (walked + step) / length)
			if is_on:
				draw_line(a, b, colour, 1.0, true)
			walked += step
			left -= step
			if left <= 0.0:
				is_on = not is_on
				left = dash_length


# Centres the key chip just outside the wedge's middle.
func _place_chip() -> void:
	if not is_node_ready():
		return
	var at: Vector2 = get_centre() + get_direction() * (outer_radius + key_gap)
	_chip.position = at - _chip.size * 0.5
