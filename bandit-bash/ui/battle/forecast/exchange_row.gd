# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     exchange_row.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ExchangeRow
extends Control
## One forecast row (the ExchangeRow board): an arrow-shaped bar with a lead at one end (a hit
## chance, a word, or the Block shield), profile pills and words, and the value at the tip. Every
## forecast row is one: a strike points at the target, a counter points back, heal, ward, harm
## and neutral rows point on, and "can't counter" is a dashed grey box with its reason.[br]
## The shape is drawn here from [UiTokens] (a [StyleBox] can't point); the words are labels in
## the scene, typed by [enum Look]. A conditional row ([member Spec.is_dashed]) dashes its edge.
## Content keeps [member content_margin] from both outer edges, so stacked rows line up whichever
## way they point. It holds no rules: [method show_row] takes a [Spec].
##
## @tutorial(UR18): docs/plans/2026-12-03-ui-redesign.md

## How a row looks: its colours, its lead and which way it points.
enum Look {
	## The actor's strike: ally blue, pointing at the target.
	STRIKE = 0,
	## The target's counter: enemy orange, pointing back.
	COUNTER = 1,
	## HP restored: green.
	HEAL = 2,
	## Block gained: the shield in place of the lead.
	WARD = 3,
	## HP lost: red.
	HARM = 4,
	## A move, a blast: grey with a word.
	NEUTRAL = 5,
	## The target can't counter: a dashed grey box, no point.
	NO_COUNTER = 6,
}

# Each look's lead and value label types (battle_theme.tres).
const _LEAD_TYPES: Dictionary[Look, StringName] = {
	Look.STRIKE: &"ExchangeLeadAlly",
	Look.COUNTER: &"ExchangeLeadEnemy",
	Look.HEAL: &"ExchangeLeadHeal",
	Look.WARD: &"ExchangeLeadAlly",
	Look.HARM: &"ExchangeLeadLoss",
	Look.NEUTRAL: &"ExchangeLeadNeutral",
	Look.NO_COUNTER: &"ExchangeLeadNeutral",
}
const _VALUE_TYPES: Dictionary[Look, StringName] = {
	Look.STRIKE: &"ExchangeValue",
	Look.COUNTER: &"ExchangeValue",
	Look.HEAL: &"ExchangeValueHeal",
	Look.WARD: &"ExchangeValueBlock",
	Look.HARM: &"ExchangeValueLoss",
	Look.NEUTRAL: &"ExchangeValueLoss",
	Look.NO_COUNTER: &"ExchangeValue",
}

# The no-entry mark's points round its circle.
const _MARK_POINTS: int = 24

## The pill placed for each profile rule a strike met ([ExchangePill]).[br]
## [b]Unset:[/b] no pills show.
@export var pill_scene: PackedScene = null

# ASSUMPTION: (P24 480) the row's shape read off the ExchangeRow board at its 300 px width.
## How far the point reaches past the body's end.[br]
## [b]Units:[/b] pixels. [b]0:[/b] a plain box.
@export_range(0.0, 24.0, 0.5) var arrow_depth: float = 10.0:
	set(value):
		arrow_depth = value
		queue_redraw()

## The edge's width.[br]
## [b]Units:[/b] pixels. [b]0:[/b] no edge.
@export_range(0.0, 4.0, 0.5) var edge_width: float = 1.0:
	set(value):
		edge_width = value
		queue_redraw()

## How opaque the edge is over the fill; the look's colour at this alpha.[br]
## [b]0.0:[/b] no edge shows. [b]1.0:[/b] the full colour.
@export_range(0.0, 1.0, 0.01) var edge_alpha: float = 0.4:
	set(value):
		edge_alpha = value
		queue_redraw()

## How opaque the heal and harm fills are, their colour over the panel.[br]
## [b]0.0:[/b] the panel shows through. [b]1.0:[/b] the full colour.
@export_range(0.0, 1.0, 0.01) var tint_alpha: float = 0.14:
	set(value):
		tint_alpha = value
		queue_redraw()

## A dashed edge's dash and gap lengths, x then y.[br]
## [b]Units:[/b] pixels.
@export var dash: Vector2 = Vector2(4.0, 3.0):
	set(value):
		dash = value
		queue_redraw()

## The gap between the content and both outer edges, the point included, so leads and values
## line up down a stack whichever way the rows point (ExchangeRows board: 24).[br]
## [b]Units:[/b] pixels.
@export_range(0.0, 48.0, 1.0) var content_margin: float = 24.0:
	set(value):
		content_margin = value
		_place_content()

## The no-entry mark's radius on a "can't counter" row.[br]
## [b]Units:[/b] pixels.
@export_range(2.0, 16.0, 0.5) var mark_radius: float = 7.0:
	set(value):
		mark_radius = value
		queue_redraw()

var _spec: Spec = Spec.new()
var _pills: Array[Control] = []

@onready var _content: HBoxContainer = %Content
@onready var _lead: Label = %Lead
@onready var _shield: TextureRect = %Shield
@onready var _mark_space: Control = %MarkSpace
@onready var _pill_box: HBoxContainer = %Pills
@onready var _text: Label = %Text
@onready var _detail: Label = %Detail
@onready var _value: Label = %Value
@onready var _dashes: DashedBorder = %Dashes


func _ready() -> void:
	_place_content()
	_apply()


func _draw() -> void:
	var outline: PackedVector2Array = get_outline()
	if outline.size() < 3:
		return
	draw_colored_polygon(outline, fill_color())
	if _spec.look == Look.NO_COUNTER:
		_draw_mark()
		return
	if edge_width <= 0.0:
		return
	var closed: PackedVector2Array = outline.duplicate()
	closed.append(outline[0])
	if not _spec.is_dashed:
		draw_polyline(closed, edge_color(), edge_width, true)
		return
	for i: int in outline.size():
		draw_dashed_line(closed[i], closed[i + 1], edge_color(), edge_width, dash.x, false)


## Shows [param spec], replacing what was shown.
func show_row(spec: Spec) -> void:
	_spec = spec if spec != null else Spec.new()
	if is_node_ready():
		_apply()


## The shown spec, for tests.
func get_spec() -> Spec:
	return _spec


## The words shown, for tests: lead, pills joined with ",", text, detail, value.
func get_texts() -> PackedStringArray:
	return PackedStringArray([
		_lead.text if _lead.visible else "",
		",".join(_spec.pills),
		_text.text if _text.visible else "",
		_detail.text if _detail.visible else "",
		_value.text if _value.visible else "",
	])


## Whether the row points back at the actor (a counter).
func is_pointing_back() -> bool:
	return _spec.look == Look.COUNTER


## Whether its edge is dashed: a conditional row, or "can't counter".
func is_dashed() -> bool:
	return _spec.is_dashed or _spec.look == Look.NO_COUNTER


## The row's outline in its own space: the body and its point (none for NO_COUNTER).
func get_outline() -> PackedVector2Array:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return PackedVector2Array()
	var depth: float = 0.0 if _spec.look == Look.NO_COUNTER else minf(arrow_depth, w * 0.5)
	if _spec.look == Look.COUNTER:
		return PackedVector2Array([
			Vector2(depth, 0.0), Vector2(w, 0.0), Vector2(w, h), Vector2(depth, h),
			Vector2(0.0, h * 0.5),
		])
	return PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(w - depth, 0.0), Vector2(w, h * 0.5), Vector2(w - depth, h),
		Vector2(0.0, h),
	])


## The fill drawn now, by [enum Look].
func fill_color() -> Color:
	match _spec.look:
		Look.STRIKE, Look.WARD:
			return UiTokens.combat_color(UiTokens.COMBAT_ALLY_TINT)
		Look.COUNTER:
			return UiTokens.combat_color(UiTokens.COMBAT_ENEMY_TINT)
		Look.HEAL:
			return UiTokens.combat_with_alpha(UiTokens.COMBAT_HEAL, tint_alpha)
		Look.HARM:
			return UiTokens.combat_with_alpha(UiTokens.COMBAT_LOSS, tint_alpha)
		Look.NEUTRAL:
			return UiTokens.combat_color(UiTokens.COMBAT_CHIP)
	return UiTokens.combat_color(UiTokens.COMBAT_INSET)


## The edge drawn now, by [enum Look], at [member edge_alpha].
func edge_color() -> Color:
	match _spec.look:
		Look.STRIKE:
			return UiTokens.combat_with_alpha(UiTokens.COMBAT_ALLY, edge_alpha)
		Look.COUNTER:
			return UiTokens.combat_with_alpha(UiTokens.COMBAT_ENEMY, edge_alpha)
		Look.HEAL:
			return UiTokens.combat_with_alpha(UiTokens.COMBAT_HEAL, edge_alpha)
		Look.WARD:
			return UiTokens.combat_with_alpha(UiTokens.COMBAT_BLOCK, edge_alpha)
		Look.HARM:
			return UiTokens.combat_with_alpha(UiTokens.COMBAT_LOSS, edge_alpha)
	return UiTokens.combat_color(UiTokens.COMBAT_PANEL_BORDER)


func _apply() -> void:
	var look: Look = _spec.look
	var is_box: bool = look == Look.NO_COUNTER
	_dashes.visible = is_box
	_mark_space.visible = is_box
	_lead.visible = not _spec.lead.is_empty() and look != Look.WARD
	_lead.text = _spec.lead
	_lead.theme_type_variation = _LEAD_TYPES[look]
	_shield.visible = look == Look.WARD
	_text.text = _spec.text
	_text.visible = not _spec.text.is_empty()
	_text.theme_type_variation = &"ExchangeTitle" if is_box else &"ExchangeText"
	_detail.text = _spec.detail
	_detail.visible = not _spec.detail.is_empty()
	_value.text = _spec.value
	_value.visible = not _spec.value.is_empty()
	_value.theme_type_variation = _VALUE_TYPES[look]
	_show_pills()
	accessibility_name = _spec.accessible_name()
	_place_content()
	queue_redraw()


# One pill per rule, reused as the spec changes; extras hidden.
func _show_pills() -> void:
	if pill_scene == null:
		_pill_box.visible = false
		return
	while _pills.size() < _spec.pills.size():
		var added: Control = pill_scene.instantiate() as Control
		_pill_box.add_child(added)
		_pills.append(added)
	for i: int in _pills.size():
		var is_used: bool = i < _spec.pills.size()
		_pills[i].visible = is_used
		if is_used:
			(_pills[i] as ExchangePill).show_pill(_spec.pills[i])
	_pill_box.visible = not _spec.pills.is_empty()


# The content sits content_margin in from both outer edges.
func _place_content() -> void:
	if not is_node_ready():
		return
	_content.offset_left = content_margin
	_content.offset_right = -content_margin


# The no-entry mark: a circle with a slash, centred in its space.
func _draw_mark() -> void:
	var centre: Vector2 = Vector2(
			_content.position.x + _mark_space.position.x + _mark_space.size.x * 0.5, size.y * 0.5
	)
	var colour: Color = UiTokens.combat_color(UiTokens.COMBAT_LABEL)
	draw_arc(centre, mark_radius, 0.0, TAU, _MARK_POINTS, colour, 1.5, true)
	# From the lower left to the upper right, as ⊘.
	var slash: Vector2 = Vector2(mark_radius, -mark_radius) * sqrt(0.5)
	draw_line(centre - slash, centre + slash, colour, 1.5, true)


## What one row shows.
class Spec:
	extends RefCounted

	## Its look.
	var look: Look = Look.STRIKE
	## The lead: a chance ("95%"), a word ("HP", "Move"); unused for WARD, which shows the shield.
	var lead: String = ""
	## The profile rules' names, each a pill ("Smash").
	var pills: PackedStringArray = []
	## Its words, such as "Bonus turn"; the first line of a "can't counter" row.
	var text: String = ""
	## A second line under [member text]; empty for none.
	var detail: String = ""
	## The value at the tip ("16", "+5", "−2"); empty for none.
	var value: String = ""
	## Whether the edge is dashed: the row comes only if the strikes before it miss.
	var is_dashed: bool = false
	## What screen readers say for it first, such as "Counter"; empty: the look's own word.
	var role: String = ""

	## The row as one line for screen readers.
	func accessible_name() -> String:
		var parts: PackedStringArray = []
		if not role.is_empty():
			parts.append(role)
		for part: String in [lead, " ".join(pills), text, detail, value]:
			if not part.is_empty():
				parts.append(part)
		return ", ".join(parts)
