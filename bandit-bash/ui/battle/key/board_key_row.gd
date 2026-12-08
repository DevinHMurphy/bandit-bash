# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     board_key_row.gd
# Author:
# Created:  November 23, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name BoardKeyRow
extends HBoxContainer
## One line of the [BoardKey]: a weapon profile's [ProfileKeyTile] (its icon on a chip tile, its
## name under it; None's tile dashed), then what the profile means in an [EffectText], its keywords
## coloured. Filled by the key ([method show_row]).[br]
## A row whose text has keywords is a focus stop the key steps keys and pads through (the mouse
## never focuses it), so key or pad focus shows its keywords beside it; it draws the theme's focus
## look ([code]Button[/code]'s [code]focus[/code] style) on its edge while that focus is on it, its
## contents [member focus_inset] inside, as the unit detail's rows do.

## The profile icon's side on its tile.[br]
## [b]Units:[/b] base units; WeaponTypes draws 26 on a 40-unit tile. At or above the tile's side
## the icon fills the tile.
@export_range(8.0, 40.0, 1.0) var mark_size: float = 26.0:
	set(value):
		mark_size = value
		if not is_node_ready():
			return
		_tile.icon_size = mark_size

## How far the row's contents sit inside its edge, where the focus outline draws, on every side,
## so the outline never touches the text; the style guide's row gap.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] the contents reach the edge, under the outline.
@export_range(0.0, 16.0, 1.0) var focus_inset: float = 4.0

@onready var _inset: MarginContainer = %Inset
@onready var _tile: ProfileKeyTile = %ProfileTile
@onready var _text: EffectText = %Text


func _ready() -> void:
	_tile.icon_size = mark_size
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_inset.add_theme_constant_override(side, roundi(focus_inset))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	if has_focus(true):
		draw_style_box(get_theme_stylebox(&"focus", &"Button"), Rect2(Vector2.ZERO, size))


## Shows [param profile]'s tile, then [param text], its keywords coloured ([EffectTerms] markup;
## plain text shows as written). The row is a focus stop only while the text has a keyword the
## glossary knows.
func show_row(profile: WeaponProfile.Profile, text: String) -> void:
	_tile.show_profile(profile)
	_text.marked_text = text
	focus_mode = (
			Control.FOCUS_ALL if not _text.get_keyword_ids().is_empty() else Control.FOCUS_NONE
	)


## The line's words, without keyword tags ("Power · Smash: Block and armor count half against
## this unit's hits.").
func get_text() -> String:
	return _text.get_plain_text()


## The line's text, for tests of its keywords and tooltips.
func get_effect_text() -> EffectText:
	return _text


## The profile's tile, for tests.
func get_tile() -> ProfileKeyTile:
	return _tile


## The tile's icon, for tests.
func get_profile_mark() -> ProfileMark:
	return _tile.get_profile_mark()
