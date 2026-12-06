# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     seat_edge.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name SeatEdge
extends RefCounted
## The co-op boards' seat row look, shared by the rows that draw it ([TeamReadyRow], the lobby's
## [LobbySeatRow], the waiting overlay's [SeatWaitRow]): a copy of a theme panel with its border
## replaced by a coloured edge on the left. A copy, so the theme's own box is never changed. Static
## only; holds no state.


## A copy of [param base] (a [StyleBoxFlat]; anything else gives a plain box) filled with
## [param fill], edged [param width] base units on the left in [param edge] and nowhere else.
## [b]width 0:[/b] no edge.
static func box(base: StyleBox, fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var flat: StyleBoxFlat = base as StyleBoxFlat
	var painted: StyleBoxFlat = (
			flat.duplicate() as StyleBoxFlat if flat != null else StyleBoxFlat.new()
	)
	painted.bg_color = fill
	painted.set_border_width_all(0)
	painted.border_width_left = maxi(width, 0)
	painted.border_color = edge
	return painted


## A copy of [param base] in [param fill] with its own border, for the boards' chips and open
## seats; the border's colour becomes [param border].
static func filled(base: StyleBox, fill: Color, border: Color) -> StyleBoxFlat:
	var flat: StyleBoxFlat = base as StyleBoxFlat
	var painted: StyleBoxFlat = (
			flat.duplicate() as StyleBoxFlat if flat != null else StyleBoxFlat.new()
	)
	painted.bg_color = fill
	painted.border_color = border
	return painted
