# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     intent_line.gd
# Author:
# Created:  November 5, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name IntentLine
extends Node2D
## One numbered line from an enemy to its intent's target, its number the enemy's place in the
## expected enemy phase (the turn order lives on the line, never on the chip, CIntents).
##
## Drawn in its intent kind's colour ([constant UiTokens.INTENT_ATTACK] and the rest) with an
## arrowhead at the target; a move preview's line is dashed, in
## [constant UiTokens.INTENT_CHIP_PREVIEW_EDGE]. The number is a label authored in the scene,
## styled by the theme's [code]IntentOrderLabel[/code], at the line's middle and at the HUD's size
## ([method place]). [IntentDisplay] places and reuses these, one per intent with a target.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# ASSUMPTION: (P24 264) the line takes its intent's colour, as the board draws Attack's red line.
## How opaque the line is over the map.[br]
## [b]1.0:[/b] solid. [b]0.0:[/b] invisible.
@export_range(0.0, 1.0, 0.05) var line_alpha: float = 0.9:
	set(value):
		line_alpha = value
		queue_redraw()

## The line's width.[br]
## [b]Units:[/b] pixels on the board.
@export_range(1.0, 8.0, 0.5) var line_width: float = 2.0:
	set(value):
		line_width = value
		queue_redraw()

## The length of each dash of a preview's line.[br]
## [b]Units:[/b] pixels. [b]0.0:[/b] a preview's line is solid too.
@export_range(0.0, 32.0, 0.5) var dash_length: float = 6.0:
	set(value):
		dash_length = value
		queue_redraw()

## How far short of each tile centre the line stops, so it doesn't cover the tokens.[br]
## [b]Units:[/b] pixels. [b]0.0:[/b] centre to centre.
@export_range(0.0, 32.0, 0.5) var end_inset: float = 10.0:
	set(value):
		end_inset = value
		queue_redraw()

## The length of the arrowhead's sides at the target.[br]
## [b]Units:[/b] pixels. [b]0.0:[/b] no arrowhead.
@export_range(0.0, 24.0, 0.5) var arrow_size: float = 7.0:
	set(value):
		arrow_size = value
		queue_redraw()

## The enemy whose line this is; empty while unused.
var enemy_id: String = ""

## The tile it points at.
var target_tile: Vector2i = CombatFact.NO_TILE

## Its number as shown, from 1.
var number: int = 0

## Whether it shows a preview's intent.
var is_preview: bool = false

## The kind of the intent it draws, which sets its colour.
var kind: EnemyIntent.Kind = EnemyIntent.Kind.ATTACK

var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO

@onready var _number_label: Label = %OrderLabel


func _draw() -> void:
	var along: Vector2 = _to - _from
	if along.length() <= end_inset * 2.0:
		return
	var direction: Vector2 = along.normalized()
	var start: Vector2 = _from + direction * end_inset
	var end: Vector2 = _to - direction * end_inset
	var color: Color = get_line_color()
	if is_preview and dash_length > 0.0:
		draw_dashed_line(start, end, color, line_width, dash_length)
	else:
		draw_line(start, end, color, line_width, true)
	if arrow_size <= 0.0:
		return
	for side: float in [-1.0, 1.0]:
		var barb: Vector2 = end - direction.rotated(side * PI / 6.0) * arrow_size
		draw_line(end, barb, color, line_width, true)


## Shows [param entry]'s line from [param from] to [param to], tile centres in the board's space;
## [param is_previewed]: it is a move preview's. Call [method place] to size its number.
func show_entry(
		entry: IntentViewModel.Entry, from: Vector2, to: Vector2, is_previewed: bool
) -> void:
	enemy_id = entry.enemy_id
	target_tile = entry.target_tile
	number = entry.order + 1
	is_preview = is_previewed
	kind = entry.kind
	_from = from
	_to = to
	_number_label.text = str(number)
	visible = true
	queue_redraw()


## Draws the number at the HUD's size under [param canvas], the viewport's canvas transform (its
## zoom undone), centred on the line's middle.
func place(canvas: Transform2D) -> void:
	var zoom: Vector2 = canvas.get_scale()
	zoom = Vector2(maxf(zoom.x, 0.01), maxf(zoom.y, 0.01))
	var label_size: Vector2 = _number_label.get_combined_minimum_size()
	_number_label.size = label_size
	_number_label.scale = Vector2(1.0 / zoom.x, 1.0 / zoom.y)
	_number_label.position = (_from + _to) * 0.5 - label_size * 0.5 / zoom


## Hides the line and forgets its enemy.
func release() -> void:
	visible = false
	enemy_id = ""


## The colour drawn now: a preview's, else its kind's, at [member line_alpha].
func get_line_color() -> Color:
	if is_preview:
		return UiTokens.combat_with_alpha(UiTokens.INTENT_CHIP_PREVIEW_EDGE, line_alpha)
	return UiTokens.combat_with_alpha(color_token(kind), line_alpha)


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
