# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     target_mark.gd
# Author:
# Created:  November 5, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name TargetMark
extends Node2D
## The outline around one valid target while an action is aimed: every target in the
## [TargetList] gets one, all at one strength; the [TargetReticle] on the [TileCursor] marks the
## current target, so its outline is no stronger than the rest.
##
## Coloured by the target's side, as Godot_FE's [code]StrokeShader[/code] outlined units
## ([code]combat_unit_display.gd[/code]: NAVY_BLUE for players, DARK_RED for enemies, white for
## neither). The outline's shape and widths are the theme's [code]TargetMark[/code] and
## [code]TargetMarkCurrent[/code] panel styles ([code]battle_theme.tres[/code]), drawn white and
## tinted here. [BattleView] places one per target on the target's tile, over the tokens; its
## origin is the tile's centre. It stays apart from a sprite's own side outline
## ([UnitToken]) because targets also include map objects and lettered units, which have no
## sprite to outline. It holds no rules.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

## The theme type of a target's outline, the current target's included.
const OTHER_STYLE: StringName = &"TargetMark"

## The theme type of a picked target's outline ([member Spec.is_picked]).
const CURRENT_STYLE: StringName = &"TargetMarkCurrent"

## The outline of a player-side target (Godot_FE's [code]Color.NAVY_BLUE[/code]).
@export var player_color: Color = Color(0.0, 0.0, 0.501961, 1.0)

## The outline of an enemy-side target (Godot_FE's [code]Color.DARK_RED[/code]).
@export var enemy_color: Color = Color(0.545098, 0.0, 0.0, 1.0)

## The outline of a target on neither side, such as a map object (Godot_FE's white).
@export var other_color: Color = Color(1.0, 1.0, 1.0, 1.0)

## How opaque every target's outline is, the current target's included; a picked target's is
## fully opaque.[br]
## [b]0.0:[/b] no outline shows. [b]1.0:[/b] fully opaque.
@export_range(0.0, 1.0, 0.01) var other_alpha: float = 0.75

## The outline of a target already picked while the next is chosen: Recall's first unit while
## its partner is picked. Drawn strong and fully opaque, whatever [member other_alpha]. Defaults
## to the [code]accent[/code] token, the guide's highlight.
@export var picked_color: Color = UiTokens.color(UiTokens.ACCENT)

## The tile the mark stands on; [constant CombatFact.NO_TILE] until [method show_mark].
var tile: Vector2i = CombatFact.NO_TILE

## The side it is coloured for.
var side: CombatFact.CombatSide = CombatFact.CombatSide.NONE

## Whether it marks the current target; it draws the same as the others.
var is_current: bool = false

## Whether it marks a target already picked ([member Spec.is_picked]).
var is_picked: bool = false

@onready var _outline: Panel = %Outline


## Marks [param mark]'s tile for its side at [member other_alpha], the current target as the
## rest; a picked target strongly in [member picked_color].
func show_mark(mark: Spec) -> void:
	tile = mark.tile
	side = mark.side
	is_current = mark.is_current
	is_picked = mark.is_picked
	# ASSUMPTION: (P24 481) the reticle marks the current target; its outline matches the rest.
	_outline.theme_type_variation = CURRENT_STYLE if is_picked else OTHER_STYLE
	var tint: Color = picked_color if is_picked else color_of(side)
	if not is_picked:
		tint.a *= other_alpha
	_outline.self_modulate = tint


## The outline's colour for [param of_side], before [member other_alpha].
func color_of(of_side: CombatFact.CombatSide) -> Color:
	match of_side:
		CombatFact.CombatSide.PLAYER:
			return player_color
		CombatFact.CombatSide.ENEMY:
			return enemy_color
	return other_color


## The theme type the outline is drawn with now, for tests.
func get_style() -> StringName:
	return _outline.theme_type_variation


## The tint the outline is drawn with now, for tests.
func get_tint() -> Color:
	return _outline.self_modulate


## What one mark shows.
class Spec:
	extends RefCounted

	## The target's tile.
	var tile: Vector2i = CombatFact.NO_TILE
	## The target's side; NONE for a map object.
	var side: CombatFact.CombatSide = CombatFact.CombatSide.NONE
	## Whether it is the current target.
	var is_current: bool = false
	## Whether it was picked already and the next target is being chosen (Recall's first unit).
	var is_picked: bool = false
