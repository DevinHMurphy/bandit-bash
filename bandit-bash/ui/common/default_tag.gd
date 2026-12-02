# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     default_tag.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name DefaultTag
extends Label
## The "Default" chip beside a weapon's name when it is its unit's default: the type's starting
## weapon an empty Weapon slot holds ([method UnitInstance.default_weapon]). A neutral chip,
## [code]text[/code] on [code]panel_raised[/code] (7.78:1) inside a [code]border[/code] outline, so
## it reads as a word, not a warning: the Enemy chip's shape, [code]HudNote[/code]'s 14-unit size.
## Its fill and colours are its own, from [UiTokens], so it looks alike on battle and campaign
## screens. It never takes focus or the mouse: it sits inside what does (a gear row, a tooltip).
## Its owner shows and hides it.
##
## @tutorial(Default weapon plan): docs/plans/2026-12-02-default-weapon.md

## The chip's fill. Defaults to the [code]panel_raised[/code] token.
@export var fill_color: Color = UiTokens.color(UiTokens.PANEL_RAISED)

## The chip's outline. Defaults to the [code]border[/code] token.
@export var outline_color: Color = UiTokens.color(UiTokens.BORDER)

## The word's colour. Defaults to the [code]text[/code] token.
@export var text_color: Color = UiTokens.color(UiTokens.TEXT)

## The outline's thickness.[br]
## [b]Units:[/b] base units. [b]0:[/b] no outline, the fill alone.
@export_range(0, 4, 1) var outline_width: int = 1

## Space left and right of the word inside the chip, as the Enemy chip's.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] the word touches the outline.
@export_range(0.0, 16.0, 1.0) var side_margin: float = 8.0

## How round the chip's corners are, as the Enemy chip's.[br]
## [b]Units:[/b] base units. [b]0:[/b] square corners.
@export_range(0, 8, 1) var corner_radius: int = 4


func _ready() -> void:
	var chip: StyleBoxFlat = StyleBoxFlat.new()
	chip.bg_color = fill_color
	chip.border_color = outline_color
	chip.set_border_width_all(outline_width)
	chip.set_corner_radius_all(corner_radius)
	chip.content_margin_left = side_margin
	chip.content_margin_right = side_margin
	add_theme_stylebox_override(&"normal", chip)
	add_theme_color_override(&"font_color", text_color)
