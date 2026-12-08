# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     detail_modifier_row.gd
# Author:
# Created:  December 1, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name DetailModifierRow
extends HBoxContainer
## One active modifier's card in the [UnitDetailPanel] (RF-063): its [ModifierIcon], its
## source's name, and its effect text in an [EffectText] with what it changes now, so keyboard
## and pad players read what the board's [ModifierRow] tooltips show. Holds no rules.[br]
## Like [DetailEffectRow] it is a focus stop the panel steps keys and pads through (the mouse
## never focuses it): key or pad focus shows its keywords beside it, and it draws the theme's
## focus look ([code]Button[/code]'s [code]focus[/code] style) on its edge meanwhile.
##
## @tutorial(RF-063): docs/design/rebalance-and-features.md

# ASSUMPTION: (P24 414) the live change stays its own "Now:" line under the text.
## Added under the effect text when the modifier's change now is known: [code]%s[/code] the
## change, such as "+3 Attack".[br]
## [b]Empty:[/b] the change isn't shown.
@export var change_format: String = "Now: %s"

## Added to the name when the unit holds several from one source: [code]%d[/code] how many.[br]
## [b]Empty:[/b] stacks read as one.
@export var stack_format: String = " ×%d"

## How far the row's contents sit inside its edge, where the focus outline draws, on every side,
## as [member DetailEffectRow.focus_inset].[br]
## [b]Units:[/b] base units. [b]0.0:[/b] the contents reach the edge, under the outline.
@export_range(0.0, 16.0, 1.0) var focus_inset: float = 4.0

var _view: ModifierViewModel = null

@onready var _inset: MarginContainer = %Inset
@onready var _icon: ModifierIcon = %Icon
@onready var _name: Label = %ModifierName
@onready var _text: EffectText = %ModifierText


func _ready() -> void:
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_inset.add_theme_constant_override(side, roundi(focus_inset))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	if has_focus(true):
		draw_style_box(get_theme_stylebox(&"focus", &"Button"), Rect2(Vector2.ZERO, size))


## Draws [param view]: its glyph, name and text, its keywords coloured.
func show_modifier(view: ModifierViewModel) -> void:
	_view = view
	if view == null:
		return
	_icon.show_modifier(view)
	_name.text = view.name
	if view.count > 1 and not stack_format.is_empty():
		_name.text += stack_format % [view.count]
	var text: String = view.marked_text
	if not view.change_text().is_empty() and not change_format.is_empty():
		text += "\n" + change_format % [view.change_text()]
	_text.marked_text = text


## The modifier shown; null before [method show_modifier].
func get_view() -> ModifierViewModel:
	return _view


## The icon, for tests.
func get_icon() -> ModifierIcon:
	return _icon


## The effect text, for tests of its keywords.
func get_effect_text() -> EffectText:
	return _text


## Its lines as shown, for tests: glyph, name, text (its words, without keyword tags).
func get_texts() -> PackedStringArray:
	return PackedStringArray([_icon.get_glyph_text(), _name.text, _text.get_plain_text()])
