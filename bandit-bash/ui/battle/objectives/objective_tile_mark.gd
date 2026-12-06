# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     objective_tile_mark.gd
# Author:
# Created:  December 5, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name ObjectiveTileMark
extends RefCounted
## One objective tile as the board, a unit's badge column and the Tile panel show it: its
## [enum Kind], its MDI glyph and colour token, and its title and rule. Built from a
## [HudViewModel.ObjectiveView] only ([method marks_of]), so the three never disagree; holds no
## rule of its own. A point is open while [method HudViewModel.PointView.is_open] holds and closed
## otherwise: after its last wave, once the darkness arrives, or when a Rout win cancels its waves,
## as the game holds it ([Reinforcements]).
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## What an objective tile is.
enum Kind {
	## A seize tile: won when a player unit ends its turn on it.
	SEIZE = 0,
	## A defend tile no enemy stands on.
	DEFEND = 1,
	## A defend tile an enemy stands on: lost if it ends its turn there.
	DEFEND_TAKEN = 2,
	## A reinforcement point with waves still to come.
	POINT_OPEN = 3,
	## A reinforcement point that sends no more.
	POINT_CLOSED = 4,
}

## Each kind's glyph, an MDI codepoint in hex ([method ModifierGlyphTable.codepoint_of]): a flag, a
## shield with a star, a thick "!", and a horn for a point, struck through once closed.
const GLYPHS: Dictionary[Kind, String] = {
	Kind.SEIZE: "F023B",
	Kind.DEFEND: "F113B",
	Kind.DEFEND_TAKEN: "F1238",
	Kind.POINT_OPEN: "F00E6",
	Kind.POINT_CLOSED: "F00E6",
}

## Each kind's colour, a combat token ([method UiTokens.combat_color]).
const COLOR_TOKENS: Dictionary[Kind, StringName] = {
	Kind.SEIZE: UiTokens.TILE_SEIZE,
	Kind.DEFEND: UiTokens.TILE_DEFEND,
	Kind.DEFEND_TAKEN: UiTokens.TILE_DEFEND_DANGER,
	Kind.POINT_OPEN: UiTokens.TILE_REINFORCE,
	Kind.POINT_CLOSED: UiTokens.TILE_REINFORCE_CLOSED,
}

## Each kind's fill, a translucent combat token; an open point has none of its own (below).
const FILL_TOKENS: Dictionary[Kind, StringName] = {
	Kind.SEIZE: UiTokens.TILE_SEIZE_FILL,
	Kind.DEFEND: UiTokens.TILE_DEFEND_FILL,
	Kind.DEFEND_TAKEN: UiTokens.TILE_DEFEND_DANGER_FILL,
	Kind.POINT_CLOSED: UiTokens.TILE_REINFORCE_CLOSED_FILL,
}

## An open point's fill: [constant UiTokens.TILE_REINFORCE] at this alpha, the low end of the
## board's 20 to 34% fills, so its hatch reads over it.
const POINT_FILL_ALPHA: float = 0.2

## Each kind's title on the Tile panel; an open point's takes its next wave's turn.
const TITLES: Dictionary[Kind, String] = {
	Kind.SEIZE: "Seize tile",
	Kind.DEFEND: "Defend tile",
	Kind.DEFEND_TAKEN: "An enemy stands on a defend tile!",
	Kind.POINT_OPEN: "Reinforcements: end of turn %d",
	Kind.POINT_CLOSED: "Closed",
}

## Each kind's rule on the Tile panel, under its title (CTileOverlays' hover text).
const RULES: Dictionary[Kind, String] = {
	Kind.SEIZE: "End a unit's turn here to win.",
	Kind.DEFEND: "If an enemy ends its turn here, the map is lost.",
	Kind.DEFEND_TAKEN: "Move it off before its turn ends, or the map is lost.",
	Kind.POINT_OPEN: "End a unit's turn here to close it. Closing gives XP.",
	Kind.POINT_CLOSED: "No more enemies arrive here.",
}

## An open point's title before any wave is set to come (none of the maps has one).
const POINT_TITLE: String = "Reinforcement point"

## The text of a closed point's chip on the board.
const CLOSED_CHIP: String = "Closed"

## The text of an open point's chip on the board while a wave is due.
const WAVE_CHIP: String = "Turn %d"

## What the tile is.
var kind: Kind = Kind.SEIZE

## The tile.
var tile: Vector2i = CombatFact.NO_TILE

## An open point's next arrival turn ([member HudViewModel.PointView.next_turn]); -1 for none.
var wave_turn: int = -1


## The glyph's codepoint; 0 when the font table has none.
func glyph() -> int:
	return ModifierGlyphTable.codepoint_of(GLYPHS[kind])


## The glyph as text, drawn in the icon font.
func glyph_text() -> String:
	var code: int = glyph()
	return "" if code <= 0 else String.chr(code)


## The edge, icon and text colour.
func color() -> Color:
	return UiTokens.combat_color(COLOR_TOKENS[kind])


## The tile's fill, translucent.
func fill() -> Color:
	if kind == Kind.POINT_OPEN:
		return UiTokens.combat_with_alpha(UiTokens.TILE_REINFORCE, POINT_FILL_ALPHA)
	return UiTokens.combat_color(FILL_TOKENS[kind])


## The Tile panel's title, such as "Seize tile" or "Reinforcements: end of turn 4".
func title() -> String:
	if kind != Kind.POINT_OPEN:
		return TITLES[kind]
	return TITLES[kind] % [wave_turn] if wave_turn >= 0 else POINT_TITLE


## The Tile panel's rule under the title.
func rule() -> String:
	return RULES[kind]


## The board's chip under the tile: "Turn N" on an open point with a wave due, "Closed" on a
## closed one, empty for the rest.
func chip_text() -> String:
	match kind:
		Kind.POINT_OPEN:
			return WAVE_CHIP % [wave_turn] if wave_turn >= 0 else ""
		Kind.POINT_CLOSED:
			return CLOSED_CHIP
	return ""


## Whether the glyph is drawn struck through: a closed point.
func is_struck() -> bool:
	return kind == Kind.POINT_CLOSED


## Every objective tile of [param view], seize tiles, then defend tiles, then points, each in
## marker order; empty for a null view.
static func marks_of(view: HudViewModel.ObjectiveView) -> Array[ObjectiveTileMark]:
	var marks: Array[ObjectiveTileMark] = []
	if view == null:
		return marks
	for tile_at: Vector2i in view.seize_tiles:
		marks.append(_made(Kind.SEIZE, tile_at, -1))
	for tile_at: Vector2i in view.defend_tiles:
		var taken: bool = view.taken_defend_tiles.has(tile_at)
		marks.append(_made(Kind.DEFEND_TAKEN if taken else Kind.DEFEND, tile_at, -1))
	for point: HudViewModel.PointView in view.points:
		var open: bool = point.is_open()
		marks.append(_made(
				Kind.POINT_OPEN if open else Kind.POINT_CLOSED, point.tile,
				point.next_turn if open else -1,
		))
	return marks


## The mark of [param at] in [param view]; null for a tile the objective doesn't mark. A tile
## with two marks gives its first in [method marks_of]'s order.
static func mark_at(view: HudViewModel.ObjectiveView, at: Vector2i) -> ObjectiveTileMark:
	for mark: ObjectiveTileMark in marks_of(view):
		if mark.tile == at:
			return mark
	return null


static func _made(of_kind: Kind, at: Vector2i, turn: int) -> ObjectiveTileMark:
	var mark: ObjectiveTileMark = ObjectiveTileMark.new()
	mark.kind = of_kind
	mark.tile = at
	mark.wave_turn = turn
	return mark
