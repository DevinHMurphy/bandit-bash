# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     ui_tokens.gd
# Author:
# Created:  November 18, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name UiTokens
extends RefCounted
## The UI style guide's colour tokens, as code reads them:
## [code]UiTokens.color(UiTokens.DANGER)[/code]. Static; never instanced.[br]
## The values live once, in [code]game_theme.tres[/code] (the project theme) as the colours of
## its [constant THEME_TYPE] type, so the theme's Inspector is where a token is retuned. The names
## here are that type's colour names; a typo in a constant fails the parse check, and an unknown
## name logs an error and reads magenta. [code]tests/ui/theme/[/code] checks the two stay in step
## and that each value is the style guide's.
##
## @tutorial(UI style guide): docs/design/ui-style.md

## The theme type holding one colour per token.
const THEME_TYPE: StringName = &"Palette"

## Read when the project theme isn't set (a script run before the GUI loads it).
const THEME_PATH: String = "res://ui/theme/game_theme.tres"

## Screen background, and the victory overlay's base.
const BG: StringName = &"bg"
## Panels, menus, tooltips; a row at rest.
const PANEL: StringName = &"panel"
## Hovered and focused rows and buttons.
const PANEL_RAISED: StringName = &"panel_raised"
## Panel and row borders.
const BORDER: StringName = &"border"
## Body text, names, numbers.
const TEXT: StringName = &"text"
## Secondary text, disabled labels.
const TEXT_MUTED: StringName = &"text_muted"
## Focus, highlights, gold amounts, headers on dark.
const ACCENT: StringName = &"accent"
## The ribbon header's fill (its text is [constant BG]).
const PARCHMENT: StringName = &"parchment"
## Damage, enemy intents and the enemy side, lethal warnings, the danger zone.
const DANGER: StringName = &"danger"
## The fill of danger chips (warnings, the enemy chip, the enemy phase banner), under
## [constant TEXT] text: [constant DANGER] itself is too light for text on it or as text.
const DANGER_FILL: StringName = &"danger_fill"
## Healing, positive changes.
const HEAL: StringName = &"heal"
## Block, the player side's colour.
const BLOCK: StringName = &"block"
## The darkness's layers, its phase banner and its log lines.
const DARKNESS: StringName = &"darkness"
## [constant DANGER]'s hue light enough for text on [constant PANEL] and [constant PANEL_RAISED]
## (4.5:1): damage keywords in effect text.
const DANGER_TEXT: StringName = &"danger_text"
## [constant HEAL]'s hue as text on panels (4.5:1): healing keywords in effect text.
const HEAL_TEXT: StringName = &"heal_text"
## [constant BLOCK]'s hue as text on panels (4.5:1): Block keywords in effect text.
const BLOCK_TEXT: StringName = &"block_text"
## [constant DARKNESS]'s hue as text on panels (4.5:1): the darkness keyword in effect text.
const DARKNESS_TEXT: StringName = &"darkness_text"
# ASSUMPTION: the seat colours' and text tints' values in game_theme.tres are proposed, not
# confirmed (P11 questions 196 and 197).
## Seat 0's colour, the host's blue: its units' outlines (solo's too) and its marks in co-op.
const SEAT_0: StringName = &"seat_0"
## Seat 1's colour, green.
const SEAT_1: StringName = &"seat_1"
## Seat 2's colour, purple.
const SEAT_2: StringName = &"seat_2"
## Seat 3's colour, yellow.
const SEAT_3: StringName = &"seat_3"
## [constant SEAT_0]'s hue as text on panels (4.5:1); seat 1 and 3 pass as they are.
const SEAT_0_TEXT: StringName = &"seat_0_text"
## [constant SEAT_2]'s hue as text on panels (4.5:1).
const SEAT_2_TEXT: StringName = &"seat_2_text"

## Every token, in the style guide's order.
const ALL: Array[StringName] = [
	BG, PANEL, PANEL_RAISED, BORDER, TEXT, TEXT_MUTED, ACCENT, PARCHMENT, DANGER, DANGER_FILL,
	HEAL, BLOCK, DARKNESS, DANGER_TEXT, HEAL_TEXT, BLOCK_TEXT, DARKNESS_TEXT,
	SEAT_0, SEAT_1, SEAT_2, SEAT_3, SEAT_0_TEXT, SEAT_2_TEXT,
]

## Each seat's colour, by seat (join order: the host is seat 0) ([method seat_color]).
const SEATS: Array[StringName] = [SEAT_0, SEAT_1, SEAT_2, SEAT_3]

## Each seat's colour as text on panels, by seat ([method seat_text_color]).
const SEAT_TEXTS: Array[StringName] = [SEAT_0_TEXT, SEAT_1, SEAT_2_TEXT, SEAT_3]

## How opaque a disabled control is (the style guide's Disabled line).
const DISABLED_ALPHA: float = 0.45

# What an unknown token reads as, so the mistake shows on screen.
const _UNKNOWN: Color = Color(1.0, 0.0, 1.0, 1.0)

static var _theme: Theme = null


## The colour of [param token], one of the constants above, at full opacity.
static func color(token: StringName) -> Color:
	var theme: Theme = _palette_theme()
	if theme == null or not theme.has_color(token, THEME_TYPE):
		push_error("UiTokens: no colour token - %s" % [token])
		return _UNKNOWN
	return theme.get_color(token, THEME_TYPE)


## The colour of [param token] at [param alpha] (0.0 transparent, 1.0 opaque).
static func with_alpha(token: StringName, alpha: float) -> Color:
	return Color(color(token), alpha)


## The token of [param seat]'s colour ([constant SEATS]); seats past the fourth wrap around.
## A seat below 0 (none) logs an error and reads as an unknown token.
static func seat_token(seat: int) -> StringName:
	if seat < 0:
		push_error("UiTokens: no seat colour for seat %d" % [seat])
		return &""
	return SEATS[seat % SEATS.size()]


## [param seat]'s colour, at full opacity ([method seat_token]).
static func seat_color(seat: int) -> Color:
	return color(seat_token(seat))


## [param seat]'s colour as text on panels, at full opacity ([constant SEAT_TEXTS]); a seat below
## 0 reads as an unknown token, as in [method seat_token].
static func seat_text_color(seat: int) -> Color:
	if seat < 0:
		return seat_color(seat)
	return color(SEAT_TEXTS[seat % SEAT_TEXTS.size()])


## The theme the tokens are read from: the project theme, else [constant THEME_PATH].
static func _palette_theme() -> Theme:
	if _theme != null:
		return _theme
	var project: Theme = ThemeDB.get_project_theme()
	if project != null and project.has_color(TEXT, THEME_TYPE):
		_theme = project
		return _theme
	_theme = load(THEME_PATH) as Theme
	if _theme == null:
		push_error("UiTokens: the theme did not load - %s" % [THEME_PATH])
	return _theme
