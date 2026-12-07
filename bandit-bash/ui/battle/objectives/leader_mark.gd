# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     leader_mark.gd
# Author:
# Created:  November 7, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name LeaderMark
extends Node2D
## The outline around an enemy the objective marks: Defeat the Leader's leader or Defeat the
## Boss's boss ([method Objectives.marked_ids]), so the player sees which enemies end the map.
##
## [BattleView] adds one as a child of each marked enemy's token, so it walks, fades and goes
## with the token; its origin is the tile's centre. The shape and width are the theme's
## [code]LeaderMark[/code] panel style ([code]battle_theme.tres[/code]), drawn white and tinted by
## [member color]. A boss's ([constant BOSS]) adds a second, inner outline (CTileOverlays); the
## crown in the unit's badge column is [UnitInfo]'s. Distinct from a [TargetMark], which comes and
## goes with targeting. Holds no rules.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

## Which enemy the mark outlines.
enum Style {
	LEADER, ## A leader's, a key map's mini-boss's included: one outline.
	BOSS, ## A boss map's boss: the outline and a second one inside it.
}

# Half a tile, the Frame's reach from the tile's centre.
const TILE_HALF: float = 16.0

## The outline's colour, apart from the side outlines and the target marks. Its alpha is its
## opacity. Defaults to the [code]accent[/code] token.[br]
## [b]Alpha 0.0:[/b] the mark is invisible.
@export var color: Color = UiTokens.color(UiTokens.ACCENT):
	set(value):
		color = value
		queue_redraw()
		if is_node_ready():
			_outline.self_modulate = color

## How far inside the tile's edge the boss's inner outline is drawn.[br]
## [b]Units:[/b] board pixels, of a 32-pixel tile. [b]0.0:[/b] on the outer outline.
@export_range(0.0, 12.0, 0.5) var inner_inset: float = 4.0:
	set(value):
		inner_inset = value
		queue_redraw()

## The inner outline's width.[br]
## [b]Units:[/b] board pixels. [b]0.0:[/b] no inner outline.
@export_range(0.0, 4.0, 0.25) var inner_width: float = 1.5:
	set(value):
		inner_width = value
		queue_redraw()

## The mark's style: a leader's single outline, or a boss's double one.
var style: Style = Style.LEADER:
	set(value):
		style = value
		queue_redraw()

@onready var _outline: Panel = %Outline


func _ready() -> void:
	_outline.self_modulate = color


# The boss's inner outline, under the Frame's outer one.
func _draw() -> void:
	if not has_inner_outline():
		return
	var half: float = TILE_HALF - inner_inset
	draw_rect(Rect2(-half, -half, half * 2.0, half * 2.0), color, false, inner_width)


## Whether the mark draws a boss's inner outline.
func has_inner_outline() -> bool:
	return style == Style.BOSS and inner_width > 0.0


## The tint the outline is drawn with, for tests.
func get_tint() -> Color:
	return _outline.self_modulate
