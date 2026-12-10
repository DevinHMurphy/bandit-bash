# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     intent_line.gd
# Author:
# Created:  November 5, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name IntentLine
extends Node2D
## One line from an enemy to its intent's target, styled as the player's own path preview
## ([PathPreview]): solid, the preview's width, in its intent kind's colour
## ([constant UiTokens.INTENT_ATTACK] and the rest), a move preview's re-planned lines too. It
## ends in an arrowhead at the target: [member arrowhead]'s art when set, else two drawn barbs.
## The turn order isn't shown. [IntentDisplay] places and reuses these, one per intent with a
## target.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# ASSUMPTION: (P24 264) the line takes its intent's colour, as the board draws Attack's red line.
## How opaque the line is over the map.[br]
## [b]1.0:[/b] solid. [b]0.0:[/b] invisible.
@export_range(0.0, 1.0, 0.05) var line_alpha: float = 0.9:
	set(value):
		line_alpha = value
		queue_redraw()

## The line's width, the path preview's ([member PathPreview.line_width]).[br]
## [b]Units:[/b] pixels on the board.
@export_range(1.0, 16.0, 0.5) var line_width: float = 4.0:
	set(value):
		line_width = value
		queue_redraw()

## How far short of each tile centre the line stops, so it doesn't cover the tokens.[br]
## [b]Units:[/b] pixels. [b]0.0:[/b] centre to centre.
@export_range(0.0, 32.0, 0.5) var end_inset: float = 10.0:
	set(value):
		end_inset = value
		queue_redraw()

## The drawn arrowhead's side length at the target, or the length [member arrowhead]'s art is
## scaled to along the line.[br]
## [b]Units:[/b] pixels. [b]0.0:[/b] no arrowhead.
@export_range(0.0, 32.0, 0.5) var arrow_size: float = 7.0:
	set(value):
		arrow_size = value
		queue_redraw()

## The arrowhead's art, pointing right with its tip at the texture's right edge and centred
## vertically, tinted in the line's colour and turned along it.[br]
## [b]Unset:[/b] two barbs are drawn in its place.
@export var arrowhead: Texture2D = null:
	set(value):
		arrowhead = value
		queue_redraw()

## The enemy whose line this is; empty while unused.
var enemy_id: String = ""

## The tile it points at.
var target_tile: Vector2i = CombatFact.NO_TILE

## Whether it shows a preview's intent; it draws the same either way.
var is_preview: bool = false

## The kind of the intent it draws, which sets its colour.
var kind: EnemyIntent.Kind = EnemyIntent.Kind.ATTACK

var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO


func _draw() -> void:
	var along: Vector2 = _to - _from
	if along.length() <= end_inset * 2.0:
		return
	var direction: Vector2 = along.normalized()
	var start: Vector2 = _from + direction * end_inset
	var end: Vector2 = _to - direction * end_inset
	var color: Color = get_line_color()
	draw_line(start, end, color, line_width, true)
	if arrow_size <= 0.0:
		return
	if arrowhead != null:
		_draw_arrowhead_art(end, direction, color)
		return
	for side: float in [-1.0, 1.0]:
		var barb: Vector2 = end - direction.rotated(side * PI / 6.0) * arrow_size
		draw_line(end, barb, color, line_width, true)


## Shows [param entry]'s line from [param from] to [param to], tile centres in the board's space;
## [param is_previewed]: it is a move preview's.
func show_entry(
		entry: IntentViewModel.Entry, from: Vector2, to: Vector2, is_previewed: bool
) -> void:
	enemy_id = entry.enemy_id
	target_tile = entry.target_tile
	is_preview = is_previewed
	kind = entry.kind
	_from = from
	_to = to
	visible = true
	queue_redraw()


## Hides the line and forgets its enemy.
func release() -> void:
	visible = false
	enemy_id = ""


## The colour drawn now: its kind's, at [member line_alpha].
func get_line_color() -> Color:
	# ASSUMPTION: (P24 627) a re-planned intent's line keeps its kind's colour, not the preview blue.
	return UiTokens.combat_with_alpha(color_token(kind), line_alpha)


# The arrowhead's art at end, turned along direction, scaled to arrow_size along the line.
func _draw_arrowhead_art(end: Vector2, direction: Vector2, color: Color) -> void:
	var art: Vector2 = arrowhead.get_size()
	if art.x <= 0.0 or art.y <= 0.0:
		return
	var scale: float = arrow_size / art.x
	draw_set_transform(end, direction.angle(), Vector2(scale, scale))
	draw_texture(arrowhead, Vector2(-art.x, -art.y * 0.5), color)
	draw_set_transform(Vector2.ZERO)


## The colour token of [param of_kind]'s icon and line.
static func color_token(of_kind: EnemyIntent.Kind) -> StringName:
	match of_kind:
		EnemyIntent.Kind.ATTACK:
			return UiTokens.INTENT_ATTACK
		EnemyIntent.Kind.HEAL:
			return UiTokens.INTENT_HEAL
		EnemyIntent.Kind.ADVANCE:
			return UiTokens.INTENT_ADVANCE
		EnemyIntent.Kind.USE_OBJECT:
			return UiTokens.INTENT_USE_OBJECT
		EnemyIntent.Kind.SIGNATURE:
			return UiTokens.INTENT_SIGNATURE
	return UiTokens.INTENT_GUARD
