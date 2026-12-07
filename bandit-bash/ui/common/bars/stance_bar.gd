# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     stance_bar.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name StanceBar
extends Control
## The one Stance bar, for every screen (BarsReference): the [HpBar]'s length and height, one
## segment per point. Gold kept, grey spent, red once Exposed (0 left); points above the maximum
## (Triage) in the theme's [code]StanceBar[/code] [code]overflow_color[/code].[br]
## [b]A forecast[/b] ([method show_preview]): the points it takes pulse gold (1.0 to
## [member flash_low] each [member flash_period]); a point a hit only may take pulses at
## [member maybe_level] over [member maybe_period]. Reduced motion holds both still at
## [member maybe_level]. Taking the last point is Broken: the bar glows amber and, with
## [member are_chips_shown], the Broken chip with its odds sits on it. It holds no rules.
##
## @tutorial(Bars): docs/design/ui-redesign/revision-5.md

# The glow around a Broken bar: each ring's distance out, in units, and its alpha at full pulse.
const _GLOW_RINGS: Array[Vector2] = [Vector2(2.0, 1.0), Vector2(3.0, 0.45), Vector2(4.0, 0.2)]

## The gap between two segments, left undrawn so the panel shows through.[br]
## [b]Units:[/b] pixels at the bar's scale. [b]0.0:[/b] the segments touch.
@export_range(0.0, 4.0, 0.5) var gap: float = 2.0:
	set(value):
		gap = value
		queue_redraw()

## The bar's height, centred in the control, as [member HpBar.bar_height].[br]
## [b]Units:[/b] pixels at the bar's scale. [b]0.0:[/b] the control's full height.
@export_range(0.0, 32.0, 0.5) var bar_height: float = 0.0:
	set(value):
		bar_height = value
		queue_redraw()

## Whether a Broken forecast's chip and glow show. Off where the bar is too small for a chip.
@export var are_chips_shown: bool = false

@export_group("Pulse")

## One pulse of a point the forecast takes, as [member HpBar.flash_period] (1 s).[br]
## [b]Units:[/b] seconds.
@export_range(0.1, 4.0, 0.05) var flash_period: float = 1.0

## The opacity a taken point fades to mid-pulse, as [member HpBar.flash_low].
@export_range(0.0, 1.0, 0.05) var flash_low: float = 0.25

## One pulse of a point a hit only may take (BarsReference: 1.6 s).[br]
## [b]Units:[/b] seconds.
@export_range(0.1, 4.0, 0.05) var maybe_period: float = 1.6

## A may-break point's opacity at the pulse's peak, and every changed point's under reduced
## motion (55%).
@export_range(0.0, 1.0, 0.05) var maybe_level: float = 0.55

@export_group("")

## Stance now.
var stance: int = 0

## The Stance maximum; points above it are overflow.
var stance_max: int = 0

## The Stance the open forecast leaves; -1 while none is open.
var preview_after: int = -1

## The Stance a crit would leave, below [member preview_after]; -1 while no point only may break.
var maybe_after: int = -1

## The odds the Broken chip carries, such as [code]80%[/code]; empty for none.
var broken_odds: String = ""

# The taken points' pulse and the may-break points' pulse, each 1.0 at full.
var _lost_level: float = 1.0:
	set(level):
		_lost_level = level
		queue_redraw()
var _maybe_pulse: float = 1.0:
	set(level):
		_maybe_pulse = level
		queue_redraw()

var _lost_tween: Tween = null
var _maybe_tween: Tween = null

@onready var _chip: PanelContainer = %Chip
@onready var _chip_text: Label = %ChipText


func _ready() -> void:
	var motion: Node = _motion()
	if motion != null:
		motion.connect(&"reduced_changed", _on_motion_reduced_changed)
	_refresh()


func _draw() -> void:
	var count: int = segment_count()
	if count <= 0:
		return
	for index: int in count:
		var color: Color = segment_color(index)
		draw_rect(segment_rect(index), Color(color, color.a * segment_alpha(index)))
	if is_broken() and are_chips_shown:
		var glow: Color = UiTokens.combat_color(UiTokens.BAR_BROKEN_GLOW)
		for ring: Vector2 in _GLOW_RINGS:
			draw_rect(bar_rect().grow(ring.x), Color(glow, ring.y * _lost_level), false, 1.0)


## Shows [param current] Stance of [param maximum]; neither below 0. An open forecast stays.
func show_stance(current: int, maximum: int) -> void:
	stance = maxi(current, 0)
	stance_max = maxi(maximum, 0)
	_refresh()


## While a forecast is open: the points from now down to [param after] pulse; below it, down to
## [param maybe] (-1: none), the points a hit only may take. [param odds] goes on the Broken chip.
func show_preview(after: int, maybe: int = -1, odds: String = "") -> void:
	var clamped: int = clampi(after, 0, stance)
	var maybe_clamped: int = -1 if maybe < 0 else clampi(maybe, 0, clamped)
	if clamped == stance and (maybe_clamped < 0 or maybe_clamped == clamped):
		clear_preview()
		return
	preview_after = clamped
	maybe_after = -1 if maybe_clamped == clamped else maybe_clamped
	broken_odds = odds
	_refresh()


## Shows no forecast.
func clear_preview() -> void:
	preview_after = -1
	maybe_after = -1
	broken_odds = ""
	_refresh()


## Whether a forecast's change shows.
func is_previewing() -> bool:
	return preview_after >= 0


## Whether the open forecast takes the last point: the unit is then Exposed.
func is_broken() -> bool:
	return is_previewing() and stance > 0 and preview_after == 0


## Whether the Broken chip shows.
func is_chip_shown() -> bool:
	return _chip.visible


## The chip's text as drawn, capitals included; empty while none shows.
func get_chip_text() -> String:
	return _chip_text.text.to_upper() if _chip.visible else ""


## The chip panel, for tests that check where it sits.
func get_chip_panel() -> PanelContainer:
	return _chip


## How many segments: the maximum, or the Stance when overflow lifts it higher.
func segment_count() -> int:
	return maxi(stance_max, stance)


## Where the segments are drawn: the control's width, [member bar_height] tall and centred.
func bar_rect() -> Rect2:
	var height: float = size.y if bar_height <= 0.0 else minf(bar_height, size.y)
	return Rect2(0.0, (size.y - height) * 0.5, size.x, height)


## Where segment [param index] (0 first) is drawn: an equal share of the bar less the gaps.
func segment_rect(index: int) -> Rect2:
	var bar: Rect2 = bar_rect()
	var count: int = segment_count()
	var width: float = maxf((bar.size.x - gap * float(count - 1)) / float(maxi(count, 1)), 0.0)
	return Rect2(bar.position.x + float(index) * (width + gap), bar.position.y, width, bar.size.y)


## Segment [param index]'s colour before its pulse: gold kept or changing, the overflow colour
## above the maximum, red when Exposed, else grey.
func segment_color(index: int) -> Color:
	if index < stance:
		if index >= stance_max:
			return get_theme_color(&"overflow_color", &"StanceBar")
		return UiTokens.combat_color(UiTokens.COMBAT_GOLD)
	if stance == 0:
		return UiTokens.combat_color(UiTokens.COMBAT_LOSS)
	# ASSUMPTION: the empty track is combat_chip, nearest to the board's #2A3038 (P24 221).
	return UiTokens.combat_color(UiTokens.COMBAT_CHIP)


## Segment [param index]'s opacity now: 1.0 kept, the pulse's while a forecast takes it, the
## may-break pulse's while a hit only may.
func segment_alpha(index: int) -> float:
	if not is_previewing() or index >= stance:
		return 1.0
	var kept: int = preview_after if maybe_after < 0 else maybe_after
	if index < kept:
		return 1.0
	if index < preview_after:
		return maybe_level * (1.0 if _is_reduced() else _maybe_pulse)
	return maybe_level if _is_reduced() else _lost_level


func _refresh() -> void:
	if not is_node_ready():
		return
	_chip.visible = are_chips_shown and is_broken()
	_chip_text.text = "Broken" + ("" if broken_odds.is_empty() else " · " + broken_odds)
	_stop_pulses()
	if is_previewing() and not _is_reduced():
		_lost_tween = _pulse(^"_lost_level", flash_period)
		if maybe_after >= 0:
			_maybe_tween = _pulse(^"_maybe_pulse", maybe_period)
	queue_redraw()


# Full at once, then down to flash_low and back each period.
func _pulse(property: NodePath, period: float) -> Tween:
	var tween: Tween = create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, property, flash_low, period * 0.5)
	tween.tween_property(self, property, 1.0, period * 0.5)
	return tween


func _stop_pulses() -> void:
	for tween: Tween in [_lost_tween, _maybe_tween]:
		if is_instance_valid(tween):
			tween.kill()
	_lost_tween = null
	_maybe_tween = null
	_lost_level = 1.0
	_maybe_pulse = 1.0


# Whether reduced motion is on: off with no Motion autoload, as in a suite run before autoloads.
func _is_reduced() -> bool:
	var motion: Node = _motion()
	if motion == null:
		return false
	var is_on: bool = motion.get(&"reduced")
	return is_on


# The Motion autoload, reached as a node, as BattleController does: a script naming it can't
# compile in a suite run before autoloads (tests/case_files.gd). Null outside the tree.
func _motion() -> Node:
	return get_node_or_null(^"/root/Motion") if is_inside_tree() else null


func _on_motion_reduced_changed(_now_reduced: bool) -> void:
	_refresh()
