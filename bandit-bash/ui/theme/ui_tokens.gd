# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     ui_tokens.gd
# Author:
# Created:  November 18, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name UiTokens
extends RefCounted
## The UI style guide's tokens, as code reads them. Static; never instanced.[br]
## Two sets, one per style. Out of battle: [code]UiTokens.color(UiTokens.DANGER)[/code], the
## colours of [code]game_theme.tres[/code]'s [constant THEME_TYPE] type. In battle:
## [code]UiTokens.combat_color(UiTokens.COMBAT_ALLY)[/code] and
## [code]UiTokens.combat_size(UiTokens.COMBAT_RADIUS_PANEL)[/code], the colours and constants of
## [code]battle_theme.tres[/code]'s [constant COMBAT_THEME_TYPE] type. Each value lives once, in
## its theme, where it is retuned. No combat name is also an out-of-battle one, so a token read
## through the wrong set logs an error and reads magenta. [code]tests/ui/theme/[/code] checks both
## sets against the style guide.
##
## @tutorial(UI style guide): docs/design/ui-style.md

## The theme type holding one colour per token.
const THEME_TYPE: StringName = &"Palette"

## Read when the project theme isn't set (a script run before the GUI loads it).
const THEME_PATH: String = "res://ui/theme/game_theme.tres"

## The battle theme's type holding the combat tokens: a colour each, and the sizes as constants.
const COMBAT_THEME_TYPE: StringName = &"CombatPalette"

## The battle theme, which holds [constant COMBAT_THEME_TYPE].
const BATTLE_THEME_PATH: String = "res://ui/theme/battle_theme.tres"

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
## The camp fire's background glow ([BackgroundGlow]); not a text colour.
const FIRE: StringName = &"fire"

## Every token, in the style guide's order.
const ALL: Array[StringName] = [
	BG, PANEL, PANEL_RAISED, BORDER, TEXT, TEXT_MUTED, ACCENT, PARCHMENT, DANGER, DANGER_FILL,
	HEAL, BLOCK, DARKNESS, DANGER_TEXT, HEAL_TEXT, BLOCK_TEXT, DARKNESS_TEXT,
	SEAT_0, SEAT_1, SEAT_2, SEAT_3, SEAT_0_TEXT, SEAT_2_TEXT, FIRE,
]

## Each seat's colour, by seat (join order: the host is seat 0) ([method seat_color]).
const SEATS: Array[StringName] = [SEAT_0, SEAT_1, SEAT_2, SEAT_3]

## Each seat's colour as text on panels, by seat ([method seat_text_color]).
const SEAT_TEXTS: Array[StringName] = [SEAT_0_TEXT, SEAT_1, SEAT_2_TEXT, SEAT_3]

## How opaque a disabled control is (the style guide's Disabled line).
const DISABLED_ALPHA: float = 0.45

## How opaque the [constant BG] dim layer under the pause menu is. A dim layer, a panel colour or
## a 1-unit border separates layers; nothing draws a drop shadow.
const DIM_PAUSE_ALPHA: float = 0.6

## How opaque the [constant BG] dim layer under the victory sequence is.
const DIM_VICTORY_ALPHA: float = 0.85

## The battle screen's background.
const COMBAT_SCREEN: StringName = &"combat_screen"
## Panels at rest.
const COMBAT_PANEL: StringName = &"combat_panel"
## Panel and row borders.
const COMBAT_PANEL_BORDER: StringName = &"combat_panel_border"
## Chips, and hovered and focused rows.
const COMBAT_CHIP: StringName = &"combat_chip"
## Wells set into a panel (stat grids, slots).
const COMBAT_INSET: StringName = &"combat_inset"
## The control hint bar's fill.
const COMBAT_HINT_BAR: StringName = &"combat_hint_bar"
## Body text, names, numbers.
const COMBAT_TEXT: StringName = &"combat_text"
## Secondary text a step below [constant COMBAT_TEXT].
const COMBAT_TEXT_SOFT: StringName = &"combat_text_soft"
## Muted text; the text on a chip where [constant COMBAT_LABEL] would fail contrast.
const COMBAT_TEXT_MUTED: StringName = &"combat_text_muted"
## Small captions and labels; never on [constant COMBAT_CHIP] (4.04:1).
const COMBAT_LABEL: StringName = &"combat_label"
## The player side's hue (marks, fills); as text use [constant COMBAT_ALLY_TEXT].
const COMBAT_ALLY: StringName = &"combat_ally"
## [constant COMBAT_ALLY]'s hue as text.
const COMBAT_ALLY_TEXT: StringName = &"combat_ally_text"
## A panel tinted to the player side.
const COMBAT_ALLY_TINT: StringName = &"combat_ally_tint"
## The enemy side's hue (marks, fills); as text use [constant COMBAT_ENEMY_TEXT].
const COMBAT_ENEMY: StringName = &"combat_enemy"
## [constant COMBAT_ENEMY]'s hue as text.
const COMBAT_ENEMY_TEXT: StringName = &"combat_enemy_text"
## A panel tinted to the enemy side.
const COMBAT_ENEMY_TINT: StringName = &"combat_enemy_tint"
## Block: its chip and badge.
const COMBAT_BLOCK: StringName = &"combat_block"
## Gold: focus, highlights, the selected unit's outline.
const COMBAT_GOLD: StringName = &"combat_gold"
## A lighter gold for text that must stand out.
const COMBAT_GOLD_TEXT: StringName = &"combat_gold_text"
## Damage and HP lost; on [constant COMBAT_CHIP] and [constant COMBAT_ENEMY_TINT] its text is
## [constant COMBAT_LOSS_TEXT].
const COMBAT_LOSS: StringName = &"combat_loss"
## [constant COMBAT_LOSS]'s hue light enough for text on a chip or the enemy tint (4.5:1).
const COMBAT_LOSS_TEXT: StringName = &"combat_loss_text"
## Healing and HP gained.
const COMBAT_HEAL: StringName = &"combat_heal"
## The darkness's hue; as text use [constant COMBAT_DARK_TEXT].
const COMBAT_DARK: StringName = &"combat_dark"
## [constant COMBAT_DARK]'s hue as text.
const COMBAT_DARK_TEXT: StringName = &"combat_dark_text"
## The boards' grass tile colour; never text.
const COMBAT_GRASS: StringName = &"combat_grass"
## Seat 0's edge colour in battle, the host's blue (the ally hue).
const COMBAT_SEAT_0: StringName = &"combat_seat_0"
## Seat 1's edge colour in battle, green.
const COMBAT_SEAT_1: StringName = &"combat_seat_1"
## Seat 2's edge colour in battle, pink.
const COMBAT_SEAT_2: StringName = &"combat_seat_2"
## Seat 3's edge colour in battle, yellow.
const COMBAT_SEAT_3: StringName = &"combat_seat_3"
## Seat 0's colour as text in battle.
const COMBAT_SEAT_0_TEXT: StringName = &"combat_seat_0_text"
## Seat 1's colour as text in battle.
const COMBAT_SEAT_1_TEXT: StringName = &"combat_seat_1_text"
## Seat 2's colour as text in battle.
const COMBAT_SEAT_2_TEXT: StringName = &"combat_seat_2_text"
## Seat 3's colour as text in battle.
const COMBAT_SEAT_3_TEXT: StringName = &"combat_seat_3_text"
## The selected unit's outline, [constant COMBAT_SELECTED_OUTLINE_WIDTH] units wide.
const COMBAT_SELECTED_OUTLINE: StringName = &"combat_selected_outline"
## The move range's tile fill, translucent.
const RANGE_MOVE: StringName = &"range_move"
## The move range's tile edge, translucent.
const RANGE_MOVE_EDGE: StringName = &"range_move_edge"
## The attack range's tile fill, translucent.
const RANGE_ATTACK: StringName = &"range_attack"
## The attack range's tile edge, translucent.
const RANGE_ATTACK_EDGE: StringName = &"range_attack_edge"
## The Attack intent's icon.
const INTENT_ATTACK: StringName = &"intent_attack"
## The Heal intent's icon.
const INTENT_HEAL: StringName = &"intent_heal"
## The Guard intent's icon.
const INTENT_GUARD: StringName = &"intent_guard"
## The Advance intent's icon.
const INTENT_ADVANCE: StringName = &"intent_advance"
## The Use object intent's icon.
const INTENT_USE_OBJECT: StringName = &"intent_use_object"
## The Signature intent's icon.
const INTENT_SIGNATURE: StringName = &"intent_signature"
## The song marker on an intent chip.
const INTENT_SONG: StringName = &"intent_song"
## The target rule's line and glyph in the intent tooltip.
const INTENT_TARGET_RULE: StringName = &"intent_target_rule"
## An intent chip's fill on the map, translucent.
const INTENT_CHIP: StringName = &"intent_chip"
## An intent chip's fill while a move is previewed.
const INTENT_CHIP_PREVIEW: StringName = &"intent_chip_preview"
## An intent chip's edge while a move is previewed.
const INTENT_CHIP_PREVIEW_EDGE: StringName = &"intent_chip_preview_edge"
## The fill marking an intent the previewed move changes.
const INTENT_CHIP_CHANGED: StringName = &"intent_chip_changed"
## The Seize tile's edge and flag.
const TILE_SEIZE: StringName = &"tile_seize"
## The Seize tile's fill, translucent.
const TILE_SEIZE_FILL: StringName = &"tile_seize_fill"
## The Defend tile's edge and shield.
const TILE_DEFEND: StringName = &"tile_defend"
## The Defend tile's fill, translucent.
const TILE_DEFEND_FILL: StringName = &"tile_defend_fill"
## A Defend tile with an enemy on it: its edge and mark.
const TILE_DEFEND_DANGER: StringName = &"tile_defend_danger"
## A Defend tile with an enemy on it: its fill, translucent.
const TILE_DEFEND_DANGER_FILL: StringName = &"tile_defend_danger_fill"
## A reinforcement point's hatch, edge and horn.
const TILE_REINFORCE: StringName = &"tile_reinforce"
## The "Turn N" chip's text on a reinforcement point.
const TILE_REINFORCE_WAVE_TEXT: StringName = &"tile_reinforce_wave_text"
## A closed reinforcement point's edge and strike.
const TILE_REINFORCE_CLOSED: StringName = &"tile_reinforce_closed"
## A closed reinforcement point's fill, translucent.
const TILE_REINFORCE_CLOSED_FILL: StringName = &"tile_reinforce_closed_fill"
## The fill behind a leader's crown badge, translucent.
const TILE_LEADER_BADGE: StringName = &"tile_leader_badge"
## The fill behind a boss's crown badge.
const TILE_BOSS_BADGE: StringName = &"tile_boss_badge"

# The December 6 bars, turn panel and Tile panel (tokens.json → combat: chips, phaseChips,
# turnPanelDarknessArrived, tilePanel).

## The HP a forecast's defeat takes, and the bar's glow then.
const BAR_DEFEAT: StringName = &"bar_defeat"
## The Stance bar's glow when a forecast breaks it.
const BAR_BROKEN_GLOW: StringName = &"bar_broken_glow"
## The Defeated and Destroyed chips' fill, under [constant CHIP_INK].
const CHIP_DEFEATED: StringName = &"chip_defeated"
# ASSUMPTION: the fill is #AD5F1A, the board's #B5651D darkened to pass 4.5:1 (P24 222).
## The Broken chip's fill, under [constant CHIP_INK].
const CHIP_BROKEN: StringName = &"chip_broken"
## The text and icon on the Defeated, Destroyed and Broken chips.
const CHIP_INK: StringName = &"chip_ink"
## The turn panel's player phase chip, under [constant COMBAT_ALLY_TEXT].
const PHASE_PLAYER: StringName = &"phase_player"
## The enemy phase chip, under [constant COMBAT_ENEMY_TEXT].
const PHASE_ENEMY: StringName = &"phase_enemy"
## The darkness phase chip, under [constant COMBAT_DARK_TEXT].
const PHASE_DARKNESS: StringName = &"phase_darkness"
## The Preparing chip before turn 1, under [constant COMBAT_TEXT_SOFT].
const PHASE_PREPARING: StringName = &"phase_preparing"
## The turn panel's fill once the darkness has arrived.
const TRACK_DARK: StringName = &"track_dark"
## The turn panel's border once the darkness has arrived.
const TRACK_DARK_BORDER: StringName = &"track_dark_border"
## A usable map object's icon and hint edge on the Tile panel.
const TILE_USE: StringName = &"tile_use"
## A usable object's hint fill, under [constant TILE_USE_HINT_TEXT].
const TILE_USE_HINT: StringName = &"tile_use_hint"
## A usable object's hint text.
const TILE_USE_HINT_TEXT: StringName = &"tile_use_hint_text"
## A Seize tile's hint fill, under [constant COMBAT_GOLD_TEXT].
const TILE_SEIZE_HINT: StringName = &"tile_seize_hint"
## A Defend tile's hint fill, under [constant TILE_DEFEND_HINT_TEXT].
const TILE_DEFEND_HINT: StringName = &"tile_defend_hint"
## A Defend tile's hint text.
const TILE_DEFEND_HINT_TEXT: StringName = &"tile_defend_hint_text"
## A Defend tile with an enemy on it: its hint fill, under [constant TILE_DANGER_HINT_TEXT].
const TILE_DANGER_HINT: StringName = &"tile_danger_hint"
## A Defend tile with an enemy on it: its hint text.
const TILE_DANGER_HINT_TEXT: StringName = &"tile_danger_hint_text"
## A reinforcement point's hint fill, under [constant TILE_REINFORCE_WAVE_TEXT].
const TILE_REINFORCE_HINT: StringName = &"tile_reinforce_hint"
## A closed point's or a used object's hint fill, under [constant COMBAT_TEXT_SOFT].
const TILE_CLOSED_HINT: StringName = &"tile_closed_hint"

## Every combat colour token, in the style guide's order.
const COMBAT_ALL: Array[StringName] = [
	COMBAT_SCREEN, COMBAT_PANEL, COMBAT_PANEL_BORDER, COMBAT_CHIP, COMBAT_INSET, COMBAT_HINT_BAR,
	COMBAT_TEXT, COMBAT_TEXT_SOFT, COMBAT_TEXT_MUTED, COMBAT_LABEL,
	COMBAT_ALLY, COMBAT_ALLY_TEXT, COMBAT_ALLY_TINT, COMBAT_ENEMY, COMBAT_ENEMY_TEXT,
	COMBAT_ENEMY_TINT, COMBAT_BLOCK, COMBAT_GOLD, COMBAT_GOLD_TEXT, COMBAT_LOSS, COMBAT_LOSS_TEXT,
	COMBAT_HEAL, COMBAT_DARK, COMBAT_DARK_TEXT, COMBAT_GRASS,
	COMBAT_SEAT_0, COMBAT_SEAT_1, COMBAT_SEAT_2, COMBAT_SEAT_3,
	COMBAT_SEAT_0_TEXT, COMBAT_SEAT_1_TEXT, COMBAT_SEAT_2_TEXT, COMBAT_SEAT_3_TEXT,
	COMBAT_SELECTED_OUTLINE, RANGE_MOVE, RANGE_MOVE_EDGE, RANGE_ATTACK, RANGE_ATTACK_EDGE,
	INTENT_ATTACK, INTENT_HEAL, INTENT_GUARD, INTENT_ADVANCE, INTENT_USE_OBJECT, INTENT_SIGNATURE,
	INTENT_SONG, INTENT_TARGET_RULE, INTENT_CHIP, INTENT_CHIP_PREVIEW, INTENT_CHIP_PREVIEW_EDGE,
	INTENT_CHIP_CHANGED, TILE_SEIZE, TILE_SEIZE_FILL, TILE_DEFEND, TILE_DEFEND_FILL,
	TILE_DEFEND_DANGER, TILE_DEFEND_DANGER_FILL, TILE_REINFORCE, TILE_REINFORCE_WAVE_TEXT,
	TILE_REINFORCE_CLOSED, TILE_REINFORCE_CLOSED_FILL, TILE_LEADER_BADGE, TILE_BOSS_BADGE,
	BAR_DEFEAT, BAR_BROKEN_GLOW, CHIP_DEFEATED, CHIP_BROKEN, CHIP_INK,
	PHASE_PLAYER, PHASE_ENEMY, PHASE_DARKNESS, PHASE_PREPARING, TRACK_DARK, TRACK_DARK_BORDER,
	TILE_USE, TILE_USE_HINT, TILE_USE_HINT_TEXT, TILE_SEIZE_HINT, TILE_DEFEND_HINT,
	TILE_DEFEND_HINT_TEXT, TILE_DANGER_HINT, TILE_DANGER_HINT_TEXT, TILE_REINFORCE_HINT,
	TILE_CLOSED_HINT,
]

## Each seat's edge colour in battle, by seat ([method combat_seat_color]).
const COMBAT_SEATS: Array[StringName] = [
	COMBAT_SEAT_0, COMBAT_SEAT_1, COMBAT_SEAT_2, COMBAT_SEAT_3,
]

## Each seat's text colour in battle, by seat ([method combat_seat_text_color]).
const COMBAT_SEAT_TEXTS: Array[StringName] = [
	COMBAT_SEAT_0_TEXT, COMBAT_SEAT_1_TEXT, COMBAT_SEAT_2_TEXT, COMBAT_SEAT_3_TEXT,
]

## A battle panel's corner radius, in base units ([method combat_size]).
const COMBAT_RADIUS_PANEL: StringName = &"radius_panel"
## A battle row's corner radius, in base units.
const COMBAT_RADIUS_ROW: StringName = &"radius_row"
## A battle chip's corner radius, in base units.
const COMBAT_RADIUS_CHIP: StringName = &"radius_chip"
## The selected unit's outline width, in base units.
const COMBAT_SELECTED_OUTLINE_WIDTH: StringName = &"selected_outline_width"
## The selected unit's outline corner radius, in base units.
const COMBAT_SELECTED_OUTLINE_RADIUS: StringName = &"selected_outline_radius"

## Every combat size token, in the style guide's order.
const COMBAT_SIZES: Array[StringName] = [
	COMBAT_RADIUS_PANEL, COMBAT_RADIUS_ROW, COMBAT_RADIUS_CHIP, COMBAT_SELECTED_OUTLINE_WIDTH,
	COMBAT_SELECTED_OUTLINE_RADIUS,
]

# The rarity colours (tokens.json → rarity): reward cards and Unit detail's gear cards, in battle
# and out of it, read them through rarity_color(), from one home in the battle theme.

## The battle theme's type holding the rarity colours ([method rarity_color]).
const RARITY_THEME_TYPE: StringName = &"RarityPalette"
## Common items (and Unique ones, which take Common's look): band, art frame and written line.
const RARITY_COMMON: StringName = &"rarity_common"
## Uncommon items.
const RARITY_UNCOMMON: StringName = &"rarity_uncommon"
## Rare items.
const RARITY_RARE: StringName = &"rarity_rare"
## Legendary items; their band runs to [constant RARITY_LEGENDARY_GOLD] and back.
const RARITY_LEGENDARY: StringName = &"rarity_legendary"
## The gold in the Legendary band, and the Legendary gem.
const RARITY_LEGENDARY_GOLD: StringName = &"rarity_legendary_gold"
## The setting behind an Uncommon gem; never text.
const RARITY_GEM_UNCOMMON: StringName = &"rarity_gem_uncommon"
## The setting behind a Rare gem; never text.
const RARITY_GEM_RARE: StringName = &"rarity_gem_rare"
## The slate of a card off the loot ladder (shop, starting and commander heirlooms).
const RARITY_NEUTRAL: StringName = &"rarity_neutral"

## Every rarity colour token.
const RARITY_ALL: Array[StringName] = [
	RARITY_COMMON, RARITY_UNCOMMON, RARITY_RARE, RARITY_LEGENDARY, RARITY_LEGENDARY_GOLD,
	RARITY_GEM_UNCOMMON, RARITY_GEM_RARE, RARITY_NEUTRAL,
]

# What an unknown token reads as, so the mistake shows on screen.
const _UNKNOWN: Color = Color(1.0, 0.0, 1.0, 1.0)

static var _theme: Theme = null
static var _battle_theme: Theme = null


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


## The colour of the combat token [param token], one of the [code]COMBAT_[/code],
## [code]RANGE_[/code], [code]INTENT_[/code] and [code]TILE_[/code] constants, at the alpha the
## battle theme gives it (translucent for fills and ranges).
static func combat_color(token: StringName) -> Color:
	var theme: Theme = _combat_theme()
	if theme == null or not theme.has_color(token, COMBAT_THEME_TYPE):
		push_error("UiTokens: no combat colour token - %s" % [token])
		return _UNKNOWN
	return theme.get_color(token, COMBAT_THEME_TYPE)


## The combat token [param token]'s hue at [param alpha] (0.0 transparent, 1.0 opaque).
static func combat_with_alpha(token: StringName, alpha: float) -> Color:
	return Color(combat_color(token), alpha)


## [param seat]'s edge colour in battle ([constant COMBAT_SEATS]); seats past the fourth wrap
## around, and a seat below 0 (none) logs an error and reads as an unknown token.
static func combat_seat_color(seat: int) -> Color:
	if seat < 0:
		return combat_color(&"")
	return combat_color(COMBAT_SEATS[seat % COMBAT_SEATS.size()])


## [param seat]'s text colour in battle ([constant COMBAT_SEAT_TEXTS]), as in
## [method combat_seat_color].
static func combat_seat_text_color(seat: int) -> Color:
	if seat < 0:
		return combat_color(&"")
	return combat_color(COMBAT_SEAT_TEXTS[seat % COMBAT_SEAT_TEXTS.size()])


## The combat size token [param token] ([constant COMBAT_SIZES]), in base units. An unknown name
## logs an error and reads 0.
static func combat_size(token: StringName) -> int:
	var theme: Theme = _combat_theme()
	if theme == null or not theme.has_constant(token, COMBAT_THEME_TYPE):
		push_error("UiTokens: no combat size token - %s" % [token])
		return 0
	return theme.get_constant(token, COMBAT_THEME_TYPE)


## The colour of the rarity token [param token] ([constant RARITY_ALL]), in battle or out of it.
## An unknown name logs an error and reads magenta.
static func rarity_color(token: StringName) -> Color:
	var theme: Theme = _combat_theme()
	if theme == null or not theme.has_color(token, RARITY_THEME_TYPE):
		push_error("UiTokens: no rarity colour token - %s" % [token])
		return _UNKNOWN
	return theme.get_color(token, RARITY_THEME_TYPE)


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


## The theme the combat tokens are read from, [constant BATTLE_THEME_PATH].
static func _combat_theme() -> Theme:
	if _battle_theme != null:
		return _battle_theme
	_battle_theme = load(BATTLE_THEME_PATH) as Theme
	if _battle_theme == null:
		push_error("UiTokens: the battle theme did not load - %s" % [BATTLE_THEME_PATH])
	return _battle_theme
