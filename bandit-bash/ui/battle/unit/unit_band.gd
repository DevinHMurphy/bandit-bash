# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_band.gd
# Author:
# Created:  December 5, 2026
# Modified: December 6, 2026
# ==============================================================================

class_name UnitBand
extends Control
## The solid band along the bottom of a unit's tile that its HP number, bar and pips sit on, with
## a tab rising from its faction line on the left that holds the [ProfileMark] (MapUnits7). Its
## edge is the unit's seat colour, else its side's; a unit with no profile has no tab. Dimmed, as a
## spent unit's info is, its edge turns gray. Draws itself to its own rect: the band is the rect's
## bottom [member band_height], the tab its left [member tab_width]. Holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The band's height, from the rect's bottom; the tab fills the rest of the rect's height.[br]
## [b]Units:[/b] pixels at the info's scale.
@export_range(4.0, 64.0, 1.0) var band_height: float = 17.0:
	set(value):
		band_height = value
		queue_redraw()

## The tab's width, from the rect's left.[br]
## [b]Units:[/b] pixels at the info's scale. [b]0.0:[/b] no tab, as for a unit with no profile.
@export_range(0.0, 64.0, 1.0) var tab_width: float = 16.0:
	set(value):
		tab_width = value
		queue_redraw()

## The edge's width, drawn inside the shape.[br]
## [b]Units:[/b] pixels at the info's scale. [b]0.0:[/b] no edge.
@export_range(0.0, 4.0, 0.5) var edge_width: float = 1.0:
	set(value):
		edge_width = value
		queue_redraw()

## The corners' radius, the tab's included.[br]
## [b]Units:[/b] pixels at the info's scale. [b]0.0:[/b] square corners.
@export_range(0.0, 8.0, 0.5) var corner_radius: float = 2.0:
	set(value):
		corner_radius = value
		queue_redraw()

## The fill's colour token ([method UiTokens.combat_color]): MapUnits7's #1C2128 band.
@export var fill_token: StringName = UiTokens.COMBAT_PANEL:
	set(value):
		fill_token = value
		queue_redraw()

## The edge's colour token while dimmed, in place of the unit's colour.
@export var dimmed_edge_token: StringName = UiTokens.COMBAT_LABEL:
	set(value):
		dimmed_edge_token = value
		queue_redraw()

var _edge: Color = Color.WHITE
var _has_tab: bool = true
# ASSUMPTION: a spent unit's info dims only its band's edge; its numbers stay full strength.
var _is_dimmed: bool = false


func _draw() -> void:
	var points: PackedVector2Array = outline()
	if points.size() < 3:
		return
	draw_colored_polygon(points, UiTokens.combat_color(fill_token))
	if edge_width > 0.0:
		var closed: PackedVector2Array = points.duplicate()
		closed.append(points[0])
		draw_polyline(closed, drawn_edge(), edge_width, true)


## Shows the unit's [param side] and [param seat]: a player unit's edge is its seat's colour
## ([method UiTokens.combat_seat_color]), or the ally hue with no seat; an enemy's the enemy hue;
## anything else the label gray.
func show_owner(side: CombatFact.CombatSide, seat: int) -> void:
	match side:
		CombatFact.CombatSide.PLAYER:
			_edge = (
					UiTokens.combat_seat_color(seat) if seat >= 0
					else UiTokens.combat_color(UiTokens.COMBAT_ALLY)
			)
		CombatFact.CombatSide.ENEMY:
			_edge = UiTokens.combat_color(UiTokens.COMBAT_ENEMY)
		_:
			_edge = UiTokens.combat_color(UiTokens.COMBAT_LABEL)
	queue_redraw()


## Shows the tab while [param has_tab]: the unit holds a weapon with a profile.
func show_tab(has_tab: bool) -> void:
	_has_tab = has_tab
	queue_redraw()


## Dims the edge to gray while [param is_dimmed]: the unit is spent in its side's phase.
func set_dimmed(is_dimmed: bool) -> void:
	_is_dimmed = is_dimmed
	queue_redraw()


## Whether the tab shows.
func has_tab() -> bool:
	return _has_tab and tab_width > 0.0


## Whether the edge is dimmed.
func is_dimmed() -> bool:
	return _is_dimmed


## The edge's colour as drawn.
func drawn_edge() -> Color:
	return UiTokens.combat_color(dimmed_edge_token) if _is_dimmed else _edge


## The shape's corners, clockwise from the top left, half an edge inside the rect: the band, and
## the tab on its left while [method has_tab]. Rounded corners are cut at 45 degrees.
func outline() -> PackedVector2Array:
	var inset: float = edge_width * 0.5
	var left: float = inset
	var right: float = size.x - inset
	var bottom: float = size.y - inset
	var band_top: float = maxf(size.y - band_height, 0.0) + inset
	var r: float = corner_radius
	var points: PackedVector2Array = []
	if has_tab():
		var tab_right: float = minf(tab_width, size.x) - inset
		var top: float = inset
		points.append_array([
			Vector2(left, top + r), Vector2(left + r, top), Vector2(tab_right - r, top),
			Vector2(tab_right, top + r), Vector2(tab_right, band_top - r),
			Vector2(tab_right + r, band_top),
		])
	else:
		points.append_array([Vector2(left, band_top + r), Vector2(left + r, band_top)])
	points.append_array([
		Vector2(right - r, band_top), Vector2(right, band_top + r), Vector2(right, bottom - r),
		Vector2(right - r, bottom), Vector2(left + r, bottom), Vector2(left, bottom - r),
	])
	return points
