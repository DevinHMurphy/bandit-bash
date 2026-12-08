# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     detail_effect_row.gd
# Author:
# Created:  November 19, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name DetailEffectRow
extends HBoxContainer
## One prefix, trait, heirloom or curse card in the [UnitDetailPanel] (CUnitDetail6): its name with
## its kind on the right, its effect text, the same generated text as everywhere else
## ([method EffectDefinition.describe_marked], in an [EffectText]) with its charges left where it
## has a limit, and in Extended details its rows. A prefix's card is gold-edged, a trait's blue.
## Holds no rules.[br]
## It is a focus stop the panel steps keys and pads through (the mouse never focuses it), so key
## or pad focus shows its keywords beside it; it draws the theme's focus look
## ([code]Button[/code]'s [code]focus[/code] style) on its edge while that focus is on it.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## Added to the text of an effect with limited charges: [code]%d[/code] the charges left.
@export var charges_format: String = " (%d left)"

## Added to the name of one of the army's effects.[br]
## [b]Empty:[/b] the name reads alone; the card's kind ("Heirloom") already sets it apart.
@export var army_suffix: String = ""

## The kind written on an army effect's card whose line names none.
@export var army_kind_text: String = "Heirloom"

## How far the card sits inside the row's edge, where the focus outline draws, on every side, so
## the outline never touches it; the style guide's row gap.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] the card reaches the edge, under the outline.
@export_range(0.0, 16.0, 1.0) var focus_inset: float = 4.0

var _line: UnitDetailViewModel.EffectLine = null

@onready var _inset: MarginContainer = %Inset
@onready var _card: PanelContainer = %Card
@onready var _name: Label = %EffectName
@onready var _kind: Label = %Kind
@onready var _text: EffectText = %EffectText
@onready var _extended: DetailExtendedRows = %Extended


func _ready() -> void:
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_inset.add_theme_constant_override(side, roundi(focus_inset))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	if has_focus(true):
		draw_style_box(get_theme_stylebox(&"focus", &"Button"), Rect2(Vector2.ZERO, size))


## Draws [param line], its keywords coloured; [param is_army] when it is one of the army's
## heirlooms or curses; [param is_extended] adds its Extended rows.
func show_effect(
		line: UnitDetailViewModel.EffectLine, is_army: bool, is_extended: bool = false
) -> void:
	_line = line
	if line == null:
		return
	_name.text = line.label + (army_suffix if is_army else "")
	_kind.text = line.kind if not line.kind.is_empty() or not is_army else army_kind_text
	_kind.visible = not _kind.text.is_empty()
	var is_prefix: bool = line.kind == UnitDetailViewModel.KIND_PREFIX
	var is_trait: bool = line.kind == UnitDetailViewModel.KIND_TRAIT
	_card.theme_type_variation = (
			&"DetailCardGold" if is_prefix else &"DetailCardAlly" if is_trait else &"DetailCard"
	)
	var text: String = line.marked_text
	if line.charges_left >= 0:
		text += charges_format % [line.charges_left]
	_text.marked_text = text
	var rows: Array[UnitDetailViewModel.DetailRow] = []
	if is_extended:
		rows = line.extended
	_extended.show_rows(rows)


## The line shown; null before [method show_effect].
func get_line() -> UnitDetailViewModel.EffectLine:
	return _line


## The effect text, for tests of its keywords and tooltips.
func get_effect_text() -> EffectText:
	return _text


## The Extended rows, for tests.
func get_extended_rows() -> DetailExtendedRows:
	return _extended


## Its lines as shown, for tests: name, text (its words, without keyword tags), kind.
func get_texts() -> PackedStringArray:
	return PackedStringArray([_name.text, _text.get_plain_text(), _kind.text])
