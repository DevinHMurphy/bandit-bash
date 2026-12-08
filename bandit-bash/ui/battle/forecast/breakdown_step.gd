# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     breakdown_step.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name BreakdownStep
extends PanelContainer
## One strike of the breakdown (the Breakdown board): "Turn N · strike N", who strikes whom and
## its Hit, each damage stage as a [BreakdownGroup], then the HP it takes from the struck unit.
## A strike that comes only if the ones before it miss says so on its second line. It holds no
## rules: [method show_strike] takes a [ForecastViewModel.Strike].
##
## @tutorial(UR18): docs/plans/2026-12-03-ui-redesign.md

# ASSUMPTION: (P24 476) the step's words; the board's "Turn 1 · strike 1", the rest drafts.
## The heading: the turn, then the strike in it.
const HEADING_FORMAT: String = "Turn %d · strike %d"

## The second line: the striker, the struck unit, then the Hit.
const LINE_FORMAT: String = "%s → %s · %d%% hit"

## Added to the second line of a strike that comes only if the strikes before it miss.
const CONDITIONAL_TEXT: String = " · if you miss"

## The footer: the struck unit's HP before and after this strike.
const FOOTER_FORMAT: String = "%s HP %d → %d"

## The footer of a strike that misses in the line it comes from.
const MISS_FOOTER: String = "Misses"

## The stage group placed for each of the strike's stages: a [BreakdownGroup] scene.[br]
## [b]Unset:[/b] the step shows only its heading and footer.
@export var group_scene: PackedScene = null

var _shown: ForecastViewModel.Strike = null
var _groups: Array[BreakdownGroup] = []

@onready var _heading: Label = %Heading
@onready var _line: Label = %Line
@onready var _group_box: VBoxContainer = %Groups
@onready var _footer: Label = %Footer


func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


# Each step is a focus stop, so a pad walks a breakdown taller than its column and the panel
# host's scroll follows; the outline is the buttons' focus look, as the detail rows draw it.
func _draw() -> void:
	if has_focus(true):
		draw_style_box(get_theme_stylebox(&"focus", &"Button"), Rect2(Vector2.ZERO, size))


## Shows [param strike].
func show_strike(strike: ForecastViewModel.Strike) -> void:
	_shown = strike
	if strike == null:
		return
	_heading.text = HEADING_FORMAT % [strike.turn, strike.number]
	_line.text = LINE_FORMAT % [strike.attacker_label, strike.defender_label, strike.hit]
	if strike.is_conditional:
		_line.text += CONDITIONAL_TEXT
	_footer.text = (
			FOOTER_FORMAT % [strike.defender_label, strike.hp_before, strike.hp_after]
			if strike.is_hit else MISS_FOOTER
	)
	var groups: Array[ForecastViewModel.StageGroup] = []
	if strike.is_hit:
		groups = strike.groups
	_show_groups(groups)
	accessibility_name = "%s, %s" % [_heading.text, _line.text]


## The strike shown; null before [method show_strike].
func get_strike() -> ForecastViewModel.Strike:
	return _shown


## The words shown, for tests: heading, second line, each group's lines, footer.
func get_texts() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray([_heading.text, _line.text])
	for group: BreakdownGroup in _groups:
		if group.visible:
			texts.append_array(group.get_lines())
	texts.append(_footer.text)
	return texts


func _show_groups(groups: Array[ForecastViewModel.StageGroup]) -> void:
	if group_scene == null:
		_group_box.visible = false
		return
	while _groups.size() < groups.size():
		var added: BreakdownGroup = group_scene.instantiate() as BreakdownGroup
		_group_box.add_child(added)
		_groups.append(added)
	for i: int in _groups.size():
		var is_used: bool = i < groups.size()
		_groups[i].visible = is_used
		if is_used:
			_groups[i].show_group(groups[i])
	_group_box.visible = not groups.is_empty()
