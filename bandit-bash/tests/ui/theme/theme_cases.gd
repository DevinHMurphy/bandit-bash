# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     theme_cases.gd
# Author:
# Created:  November 18, 2026
# Modified: December 9, 2026
# ==============================================================================

extends RefCounted
## The out-of-battle theme against the UI style guide (docs/design/ui-style.md), for the ui/theme
## suite: [code]game_theme.tres[/code]'s Palette tokens, read alike through [UiTokens]; the
## contrast of text, keyword, seat and rarity colours on panels and chips; every colour in both
## themes a token of either set at some alpha, white, clear or a listed placeholder; no font size
## under 14 in the project theme or under 12 in the battle theme but the listed icon glyphs; the
## type scale's fonts with each font folder's licence; the row looks; each seat's event log frame;
## the modifier icon types; the New Run board's types. The combat set is [code]combat_theme_cases.gd[/code]'s. No autoload is
## named or needed.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/theme"

const GAME_THEME: String = "res://ui/theme/game_theme.tres"
const BATTLE_THEME: String = "res://ui/theme/battle_theme.tres"
const SANS_FILE: String = "res://assets/fonts/source_sans_3/source_sans_3.ttf"
const SERIF_FILE: String = "res://assets/fonts/alegreya/alegreya.ttf"

## The style guide's tokens.
const GUIDE: Dictionary[StringName, String] = {
	&"bg": "14171c", &"panel": "2a3038", &"panel_raised": "3a434d", &"border": "4a5560",
	&"text": "e8e2d4", &"text_muted": "a6afb9", &"accent": "d9b45a", &"parchment": "d8c9a3",
	&"danger": "c8463c", &"danger_fill": "9e352e", &"heal": "5fae6b", &"block": "6fa3d8",
	&"darkness": "6b4fa0", &"danger_text": "f4978e", &"heal_text": "7fbe89",
	&"block_text": "89b4df", &"darkness_text": "bba5ea", &"seat_0": "1f5ae0", &"seat_1": "4be37a",
	&"seat_2": "e486f5", &"seat_3": "fff06a", &"seat_0_text": "8fb0ff", &"seat_2_text": "eb9cf7",
	&"fire": "d98c3c", &"rarity_common": "a6afb9", &"rarity_uncommon": "89b4df",
	&"rarity_rare": "6fd6c8", &"rarity_legendary": "bba5ea", &"panel_sunken": "1c2026",
}

## The chip fills text sits on: warnings and the enemy side, the darkness banner and log rows.
const CHIP_FILLS: Array[StringName] = [&"danger_fill", &"darkness"]

## The theme type whose colours tint effect text's keywords, one per colour group.
const EFFECT_TEXT_TYPE: StringName = &"EffectText"

## WCAG AA for body text.
const MIN_CONTRAST: float = 4.5

## The guide's floor for text out of battle, in base units.
const MIN_FONT_SIZE: int = 14

## The guide's floor for text in battle (the battle theme), in base units.
const MIN_BATTLE_FONT_SIZE: int = 12

## The event log frame's own type, and its seat types' prefix (then the seat, 0 to 3).
const LOG_FRAME_TYPE: StringName = &"EventLogPanel"
const LOG_FRAME_SEAT_TYPE: String = "EventLogPanelSeat"

## A seat type's border width, in base units (the HUD's HudPanelSeatN too).
const SEAT_BORDER_WIDTH: int = 2

## Font sizes below [constant MIN_FONT_SIZE] that are icons, not text, each its size: the modifier
## glyph sits 12 units in its 16-unit circle, where 16 would cover the border (RF-063).
const ICON_FONT_SIZES: Dictionary[StringName, int] = {&"ModifierGlyph": 12}

## The icon font and its folder, which holds its LICENSE (Pictogrammers Free License).
const ICON_FONT_FILE: String = (
		"res://assets/fonts/material_design_icons/material_design_icons.ttf"
)
const ICON_FONT_LICENCE: String = "res://assets/fonts/material_design_icons/LICENSE"

## The New Run board's types, each its base: round arrows, carousel cards, wells, rows and labels.
const BOARD_TYPES: Dictionary[StringName, StringName] = {
	&"RoundButton": &"Button", &"CarouselCardButton": &"Button",
	&"SunkenRowPanel": &"PanelContainer", &"IconWellPanel": &"PanelContainer",
	&"UnitWellPanel": &"PanelContainer", &"BodySemiboldLabel": &"Label",
	&"MutedChipLabel": &"Label", &"MutedHeaderLabel": &"Label",
}

## The round arrows: 40 across, so each state's corner radius is half that.
const ROUND_RADIUS: int = 20

## Each font folder, which holds its OFL licence.
const FONT_FOLDERS: PackedStringArray = [
	"res://assets/fonts/alegreya/", "res://assets/fonts/source_sans_3/",
	"res://assets/fonts/fira_sans/",
]

## The modifier icon's circle: 16 units across, so its corner radius is half that.
const ICON_CIRCLE_RADIUS: int = 8

## The gap between modifier icons in their row, in base units.
const ICON_GAP: int = 4

# Colours in the themes that are no token, each with why (rebalance-and-features.md RF-008 lists
# the placeholders): "<theme file>:<type>/<item>".
const NOT_TOKENS: PackedStringArray = [
	"battle_theme.tres:StanceBar/overflow_color", # Stance above its maximum, StancePips' own
	"battle_theme.tres:StancePips/change_color", # forecast flash tint, placeholder
	"battle_theme.tres:StancePips/overflow_color", # Stance above its maximum, placeholder
	"battle_theme.tres:PreviewDamageLabel/font_color", # darkness damage preview, placeholder
	"battle_theme.tres:ObjectBrazierGlyph/font_color", # map object glyph, placeholder
	"battle_theme.tres:ObjectDoorGlyph/font_color", # map object glyph, placeholder
	"battle_theme.tres:ObjectPassageGlyph/font_color", # map object glyph, placeholder
]

var _check: Callable
var _game: Theme = null
var _battle: Theme = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check
	_game = load(GAME_THEME)
	_battle = load(BATTLE_THEME)


## Runs every case.
func run() -> void:
	if _game == null or _battle == null:
		_check.call("theme: both theme files load", false, "%s, %s" % [_game, _battle])
		return
	_test_tokens()
	_test_contrast()
	_test_theme_colours()
	_test_font_sizes()
	_test_fonts()
	_test_rows()
	_test_log_seat_frames()
	_test_icon_glyphs()
	_test_board_types()


# The Palette holds the guide's tokens and nothing else; UiTokens reads the same values.
func _test_tokens() -> void:
	var wrong: PackedStringArray = []
	for token: StringName in GUIDE:
		var expected: Color = Color(GUIDE[token])
		if not _game.has_color(token, UiTokens.THEME_TYPE):
			wrong.append("%s missing" % [token])
		elif not _game.get_color(token, UiTokens.THEME_TYPE).is_equal_approx(expected):
			wrong.append("%s is %s" % [token, _game.get_color(token, UiTokens.THEME_TYPE)])
		elif not UiTokens.color(token).is_equal_approx(expected):
			wrong.append("UiTokens reads %s as %s" % [token, UiTokens.color(token)])
	var extra: PackedStringArray = []
	for name: StringName in _game.get_color_list(UiTokens.THEME_TYPE):
		if not GUIDE.has(name):
			extra.append(name)
	var constants: Array[StringName] = UiTokens.ALL.duplicate()
	constants.sort()
	var guide: Array[StringName] = GUIDE.keys()
	guide.sort()
	_check.call("tokens: the Palette holds the guide's %d tokens, read alike by UiTokens" % [
		GUIDE.size(),
	], (
			wrong.is_empty() and extra.is_empty() and constants == guide
	), "; ".join(wrong + extra))
	var project: Theme = ThemeDB.get_project_theme()
	_check.call("tokens: the project theme is game_theme.tres", (
			project != null and project.resource_path == GAME_THEME
	), project.resource_path if project != null else "none")


# Text, muted, seat, rarity and keyword text on panel and raised panel, by WCAG luminance.
func _test_contrast() -> void:
	for text: StringName in [UiTokens.TEXT, UiTokens.TEXT_MUTED]:
		for back: StringName in [UiTokens.PANEL, UiTokens.PANEL_RAISED]:
			var ratio: float = contrast(UiTokens.color(text), UiTokens.color(back))
			_check.call("contrast: %s on %s is %.2f:1 (at least %.1f)" % [
				text, back, ratio, MIN_CONTRAST,
			], ratio >= MIN_CONTRAST)
	for fill: StringName in CHIP_FILLS:
		var on_fill: float = contrast(UiTokens.color(UiTokens.TEXT), UiTokens.color(fill))
		_check.call("contrast: text on the %s chip is %.2f:1 (at least %.1f)" % [
			fill, on_fill, MIN_CONTRAST,
		], on_fill >= MIN_CONTRAST)
	for seat: int in UiTokens.SEAT_TEXTS.size():
		for back: StringName in [UiTokens.PANEL, UiTokens.PANEL_RAISED]:
			var as_text: float = contrast(UiTokens.seat_text_color(seat), UiTokens.color(back))
			_check.call("contrast: seat %d's text colour %s on %s is %.2f:1 (at least %.1f)" % [
				seat, UiTokens.SEAT_TEXTS[seat], back, as_text, MIN_CONTRAST,
			], as_text >= MIN_CONTRAST)
	for rarity: StringName in [
		UiTokens.RARITY_COMMON, UiTokens.RARITY_UNCOMMON, UiTokens.RARITY_RARE,
		UiTokens.RARITY_LEGENDARY,
	]:
		for back: StringName in [UiTokens.PANEL, UiTokens.PANEL_RAISED]:
			var as_rarity: float = contrast(UiTokens.color(rarity), UiTokens.color(back))
			_check.call("contrast: rarity text %s on %s is %.2f:1 (at least %.1f)" % [
				rarity, back, as_rarity, MIN_CONTRAST,
			], as_rarity >= MIN_CONTRAST)
	var groups: int = 0
	for group: int in KeywordEntry.ColourGroup.values():
		var item: StringName = KeywordEntry.colour_item(group)
		if not _game.has_color(item, EFFECT_TEXT_TYPE):
			_check.call("contrast: EffectText has keyword colour %s" % [item], false, "")
			continue
		groups += 1
		var tint: Color = _game.get_color(item, EFFECT_TEXT_TYPE)
		for back: StringName in [UiTokens.PANEL, UiTokens.PANEL_RAISED]:
			var ratio: float = contrast(tint, UiTokens.color(back))
			_check.call("contrast: keyword %s #%s on %s is %.2f:1 (at least %.1f)" % [
				item, tint.to_html(false), back, ratio, MIN_CONTRAST,
			], ratio >= MIN_CONTRAST)
	_check.call("contrast: every keyword colour group has its EffectText colour", (
			groups == KeywordEntry.ColourGroup.size()
	), "%d of %d" % [groups, KeywordEntry.ColourGroup.size()])


# Every colour either theme draws is a token of either set (any alpha), white or clear, or listed.
func _test_theme_colours() -> void:
	var stray: PackedStringArray = []
	for pair: Array in [["game_theme.tres", _game], ["battle_theme.tres", _battle]]:
		var file: String = pair[0]
		var theme: Theme = pair[1]
		for type: StringName in theme.get_type_list():
			if type == UiTokens.THEME_TYPE:
				continue
			for name: StringName in theme.get_color_list(type):
				_note_colour(stray, file, type, name, theme.get_color(name, type))
			for name: StringName in theme.get_stylebox_list(type):
				var box: StyleBoxFlat = theme.get_stylebox(name, type) as StyleBoxFlat
				if box == null:
					continue
				for colour: Color in _drawn_colours(box):
					_note_colour(stray, file, type, name, colour)
	_check.call("theme colours: every colour is a token of either set, white, clear or listed", (
			stray.is_empty()
	), "; ".join(stray))


# Every font size in each theme, and its default, at that theme's floor or above.
func _test_font_sizes() -> void:
	for pair: Array in [["game_theme.tres", _game, MIN_FONT_SIZE], [
		"battle_theme.tres", _battle, MIN_BATTLE_FONT_SIZE,
	]]:
		var file: String = pair[0]
		var theme: Theme = pair[1]
		var floor_size: int = pair[2]
		var low: PackedStringArray = []
		var count: int = 0
		if theme.has_default_font_size() and theme.default_font_size < floor_size:
			low.append("default %d" % [theme.default_font_size])
		for type: StringName in theme.get_type_list():
			for name: StringName in theme.get_font_size_list(type):
				count += 1
				var size: int = theme.get_font_size(name, type)
				if size < floor_size and ICON_FONT_SIZES.get(type, -1) != size:
					low.append("%s/%s %d" % [type, name, size])
		_check.call("font sizes: all %d in %s are %d base units or more" % [
			count, file, floor_size,
		], low.is_empty() and count > 0, "; ".join(low))
	var scale: Dictionary[StringName, int] = {
		&"TitleLabel": 24, &"HeaderLabel": 18, &"BodyLabel": 16, &"SmallLabel": 14,
		&"BigNumberLabel": 28,
	}
	var wrong: PackedStringArray = []
	for type: StringName in scale:
		if _game.get_font_size(&"font_size", type) != scale[type]:
			wrong.append("%s %d" % [type, _game.get_font_size(&"font_size", type)])
	_check.call("font sizes: the type scale is 24, 18, 16, 14 and 28", (
			wrong.is_empty() and _game.default_font_size == 16
	), "; ".join(wrong))


# Source Sans 3 (regular, bold; tabular digits) and Alegreya Bold, each beside its licence.
func _test_fonts() -> void:
	var wght: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	var tnum: int = TextServerManager.get_primary_interface().name_to_tag("tnum")
	var body: FontVariation = _game.default_font as FontVariation
	var title: FontVariation = _game.get_font(&"font", &"TitleLabel") as FontVariation
	var big: FontVariation = _game.get_font(&"font", &"BigNumberLabel") as FontVariation
	var ok: bool = body != null and title != null and big != null
	if ok:
		# By file: a variable font names itself after its default instance (ExtraLight).
		ok = (
				body.base_font.resource_path == SANS_FILE
				and body.variation_opentype.get(wght) == 400
				and body.opentype_features.get(tnum) == 1
				and big.base_font.resource_path == SANS_FILE
				and big.variation_opentype.get(wght) == 700
				and title.base_font.resource_path == SERIF_FILE
				and title.variation_opentype.get(wght) == 700
		)
	_check.call("fonts: body Source Sans 3 400 (tabular), big numbers 700, titles Alegreya 700", ok)
	var missing: PackedStringArray = []
	for folder: String in FONT_FOLDERS:
		if not FileAccess.file_exists(folder + "OFL.txt"):
			missing.append(folder)
	_check.call("fonts: each font folder holds its OFL licence", missing.is_empty(), (
			", ".join(missing)
	))


# Rest: panel with a border; hover: raised; focus: raised with no outline of its own (the
# FocusRing is the only outline); primary: an accent border; disabled: 45% with muted text.
func _test_rows() -> void:
	var rest: StyleBoxFlat = _game.get_stylebox(&"normal", &"Button")
	var hover: StyleBoxFlat = _game.get_stylebox(&"hover", &"Button")
	var focus: StyleBoxFlat = _game.get_stylebox(&"focus", &"Button")
	var disabled: StyleBoxFlat = _game.get_stylebox(&"disabled", &"Button")
	var primary: StyleBoxFlat = _game.get_stylebox(&"normal", &"PrimaryButton")
	var accent: Color = UiTokens.color(UiTokens.ACCENT)
	var muted: Color = _game.get_color(&"font_disabled_color", &"Button")
	_check.call("rows: rest, hover, focus, primary and disabled as the guide sets them", (
			rest.bg_color == UiTokens.color(UiTokens.PANEL)
			and rest.border_color == UiTokens.color(UiTokens.BORDER)
			and rest.border_width_top == 1
			and hover.bg_color == UiTokens.color(UiTokens.PANEL_RAISED)
			and hover.border_color != accent
			and focus.bg_color == UiTokens.color(UiTokens.PANEL_RAISED)
			and focus.border_width_left == 0
			and focus.border_width_top == 0
			and focus.border_width_right == 0
			and focus.border_width_bottom == 0
			and primary.border_color == accent
			and is_equal_approx(disabled.bg_color.a, UiTokens.DISABLED_ALPHA)
			and Color(muted, 1.0).is_equal_approx(UiTokens.color(UiTokens.TEXT_MUTED))
			and is_equal_approx(muted.a, UiTokens.DISABLED_ALPHA)
	))


# EventLogPanelSeat0 to 3: each a PanelContainer type drawing EventLogPanel's box (fill, margins,
# corners, shadow) with a 2-unit border in its seat's colour.
func _test_log_seat_frames() -> void:
	var own: StyleBoxFlat = _battle.get_stylebox(&"panel", LOG_FRAME_TYPE) as StyleBoxFlat
	if own == null:
		_check.call("seat frames: EventLogPanel draws a flat box", false, "")
		return
	for seat: int in UiTokens.SEATS.size():
		var type: StringName = StringName(LOG_FRAME_SEAT_TYPE + str(seat))
		var box: StyleBoxFlat = null
		if _battle.has_stylebox(&"panel", type):
			box = _battle.get_stylebox(&"panel", type) as StyleBoxFlat
		var wrong: PackedStringArray = []
		if _battle.get_type_variation_base(type) != &"PanelContainer":
			wrong.append("base %s" % [_battle.get_type_variation_base(type)])
		if box == null:
			wrong.append("no flat panel box")
		else:
			wrong.append_array(_frame_differences(own, box, UiTokens.seat_color(seat)))
		_check.call("seat frames: %s is EventLogPanel with a %d-unit %s border" % [
			type, SEAT_BORDER_WIDTH, UiTokens.SEATS[seat],
		], wrong.is_empty(), "; ".join(wrong))


# The New Run board's types in both themes on their bases; the round arrows round in every state;
# the selected card raised with no border; the sunken row's fill panel_sunken, text and muted on it.
func _test_board_types() -> void:
	var wrong: PackedStringArray = []
	for theme: Theme in [_game, _battle]:
		for type: StringName in BOARD_TYPES:
			if theme.get_type_variation_base(type) != BOARD_TYPES[type]:
				wrong.append("%s %s base %s" % [theme.resource_path.get_file(), type,
					theme.get_type_variation_base(type)])
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var box: StyleBoxFlat = _game.get_stylebox(state, &"RoundButton") as StyleBoxFlat
		if box == null or box.corner_radius_bottom_right != ROUND_RADIUS:
			wrong.append("RoundButton %s" % [state])
	var card: StyleBoxFlat = _game.get_stylebox(&"pressed", &"CarouselCardButton") as StyleBoxFlat
	if (
			card == null or card.bg_color != UiTokens.color(UiTokens.PANEL_RAISED)
			or card.border_width_top + card.border_width_bottom != 0
	):
		wrong.append("CarouselCardButton pressed")
	var row: StyleBoxFlat = _game.get_stylebox(&"panel", &"SunkenRowPanel") as StyleBoxFlat
	if row == null or row.bg_color != UiTokens.color(UiTokens.PANEL_SUNKEN):
		wrong.append("SunkenRowPanel fill")
	_check.call("board types: New Run's types on their bases, in both themes", wrong.is_empty(), (
			"; ".join(wrong)
	))
	for text: StringName in [UiTokens.TEXT, UiTokens.TEXT_MUTED]:
		var ratio: float = contrast(UiTokens.color(text), UiTokens.color(UiTokens.PANEL_SUNKEN))
		_check.call("contrast: %s on panel_sunken is %.2f:1 (at least %.1f)" % [
			text, ratio, MIN_CONTRAST,
		], ratio >= MIN_CONTRAST)


# How box differs from own, the frame's own look, past a 2-unit border in border.
# The modifier icon (RF-063): ModifierGlyph in the icon font at its listed size in accent;
# ModifierIcon the placeholder dark circle (the combat panel fill, a 1-unit combat border, 16
# across); ModifierStrip's gap; the font's licence beside it.
func _test_icon_glyphs() -> void:
	var glyph: StringName = &"ModifierGlyph"
	var font: Font = _battle.get_font(&"font", glyph) if _battle.has_font(&"font", glyph) else null
	_check.call("icon glyphs: ModifierGlyph is the MDI font at 12 units in accent", (
			_battle.get_type_variation_base(glyph) == &"Label"
			and font != null and font.resource_path == ICON_FONT_FILE
			and _battle.get_font_size(&"font_size", glyph) == ICON_FONT_SIZES[glyph]
			and _battle.get_color(&"font_color", glyph) == UiTokens.color(UiTokens.ACCENT)
	), "%s, %d" % [font.resource_path if font != null else "no font", (
			_battle.get_font_size(&"font_size", glyph)
	)])
	var circle: StyleBoxFlat = _battle.get_stylebox(&"panel", &"ModifierIcon") as StyleBoxFlat
	_check.call("icon glyphs: ModifierIcon is a dark circle with a 1-unit border", (
			_battle.get_type_variation_base(&"ModifierIcon") == &"Panel"
			and circle != null
			and circle.bg_color.is_equal_approx(UiTokens.combat_color(UiTokens.COMBAT_PANEL))
			and circle.border_color.is_equal_approx(
					UiTokens.combat_color(UiTokens.COMBAT_PANEL_BORDER)
			)
			and circle.border_width_left == 1 and circle.border_width_bottom == 1
			and circle.corner_radius_top_left == ICON_CIRCLE_RADIUS
			and circle.corner_radius_bottom_right == ICON_CIRCLE_RADIUS
	))
	_check.call("icon glyphs: ModifierStrip spaces icons 4 units apart", (
			_battle.get_type_variation_base(&"ModifierStrip") == &"HBoxContainer"
			and _battle.get_constant(&"separation", &"ModifierStrip") == ICON_GAP
	))
	_check.call("icon glyphs: the icon font's folder holds its LICENSE", (
			FileAccess.file_exists(ICON_FONT_LICENCE)
	))


func _frame_differences(own: StyleBoxFlat, box: StyleBoxFlat, border: Color) -> PackedStringArray:
	var wrong: PackedStringArray = []
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		if box.get_border_width(side) != SEAT_BORDER_WIDTH:
			wrong.append("border %d on side %d" % [box.get_border_width(side), side])
		if box.get_content_margin(side) != own.get_content_margin(side):
			wrong.append("margin %.1f on side %d" % [box.get_content_margin(side), side])
	for corner: Corner in [
		CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT,
	]:
		if box.get_corner_radius(corner) != own.get_corner_radius(corner):
			wrong.append("corner %d on %d" % [box.get_corner_radius(corner), corner])
	if not box.border_color.is_equal_approx(border):
		wrong.append("border colour %s" % [box.border_color])
	if not box.bg_color.is_equal_approx(own.bg_color) or box.draw_center != own.draw_center:
		wrong.append("fill %s" % [box.bg_color])
	if (
			box.shadow_size != own.shadow_size
			or not box.shadow_color.is_equal_approx(own.shadow_color)
			or box.shadow_offset != own.shadow_offset
	):
		wrong.append("shadow %d %s" % [box.shadow_size, box.shadow_offset])
	return wrong


func _note_colour(
		stray: PackedStringArray, file: String, type: StringName, name: StringName, colour: Color
) -> void:
	if colour.a == 0.0 or Color(colour, 1.0).is_equal_approx(Color.WHITE):
		return
	for token: StringName in GUIDE:
		if Color(colour, 1.0).is_equal_approx(Color(GUIDE[token])):
			return
	for token: StringName in UiTokens.COMBAT_ALL:
		if Color(colour, 1.0).is_equal_approx(Color(UiTokens.combat_color(token), 1.0)):
			return
	var key: String = "%s:%s/%s" % [file, type, name]
	if not NOT_TOKENS.has(key):
		stray.append("%s %s" % [key, colour])


# The colours a flat style box draws: its fill, its border and its shadow, where each shows.
func _drawn_colours(box: StyleBoxFlat) -> Array[Color]:
	var colours: Array[Color] = []
	if box.draw_center:
		colours.append(box.bg_color)
	var widths: int = (
			box.border_width_left + box.border_width_top + box.border_width_right
			+ box.border_width_bottom
	)
	if widths > 0:
		colours.append(box.border_color)
	if box.shadow_size > 0:
		colours.append(box.shadow_color)
	return colours


## The WCAG contrast ratio of [param a] against [param b], from 1.0 to 21.0 (alpha ignored).
static func contrast(a: Color, b: Color) -> float:
	var la: float = _luminance(a)
	var lb: float = _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(colour: Color) -> float:
	var channels: Array[float] = []
	for value: float in [colour.r, colour.g, colour.b]:
		channels.append(value / 12.92 if value <= 0.04045 else pow((value + 0.055) / 1.055, 2.4))
	return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
