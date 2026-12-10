# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     combat_theme_cases.gd
# Author:
# Created:  December 3, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The battle theme against the style guide's battle part (docs/design/ui-style.md), for the
## ui/theme suite: [code]battle_theme.tres[/code]'s CombatPalette colours and sizes with the
## guide's values and none besides, read alike through [UiTokens], no name shared with the
## Palette; Fira Sans's four weights beside their OFL; every text type, as a control under the
## battle theme reads it, in Fira Sans (Alegreya 800 for titles, the icon font for icons) at 12
## or more; the combat type scale; every look a project-theme type declares also declared by the
## battle theme; no out-of-battle neutral left in it; no drop shadow in either theme; the combat
## radii; and the contrast of every combat text colour on every combat fill, each pair under
## 4.5:1 listed with the tint that replaces it. Needs the root viewport (context).

const ThemeCases = preload("res://tests/ui/theme/theme_cases.gd")

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/theme"

const GAME_THEME: String = "res://ui/theme/game_theme.tres"
const BATTLE_THEME: String = "res://ui/theme/battle_theme.tres"
const FIRA_FOLDER: String = "res://assets/fonts/fira_sans/"
const FIRA_REGULAR: String = "res://assets/fonts/fira_sans/fira_sans_regular.ttf"
const FIRA_BOLD: String = "res://assets/fonts/fira_sans/fira_sans_bold.ttf"
const ALEGREYA: String = "res://assets/fonts/alegreya/alegreya.ttf"
const ICON_FONT: String = "res://assets/fonts/material_design_icons/material_design_icons.ttf"

## The guide's combat colours: hex, then alpha where translucent.
const GUIDE: Dictionary[StringName, String] = {
	&"combat_screen": "14171c", &"combat_panel": "262b33", &"combat_panel_border": "3a424d",
	&"combat_chip": "3a414b", &"combat_inset": "1f242b", &"combat_hint_bar": "1c2128",
	&"combat_text": "edebe6", &"combat_text_soft": "d4d9e0", &"combat_text_muted": "b4bcc6",
	&"combat_label": "9aa3ae", &"combat_ally": "6aa9ff", &"combat_ally_text": "8fc0ff",
	&"combat_ally_tint": "24344a", &"combat_enemy": "f08a4b", &"combat_enemy_text": "f6a979",
	&"combat_enemy_tint": "4a2e22", &"combat_block": "cfe3f7", &"combat_gold": "e3b341",
	&"combat_gold_text": "ffe08a", &"combat_loss": "ff6b6b", &"combat_loss_text": "ff8a8a",
	&"combat_heal": "7fd08c", &"combat_dark": "b48cff", &"combat_dark_text": "d9c7ff",
	&"combat_grass": "4f8e39",
	&"combat_seat_0": "6aa9ff", &"combat_seat_1": "5bd98a", &"combat_seat_2": "e486f5",
	&"combat_seat_3": "f2e66b", &"combat_seat_0_text": "8fc0ff", &"combat_seat_1_text": "8ee6ae",
	&"combat_seat_2_text": "efa9fa", &"combat_seat_3_text": "f7ee9a",
	&"combat_selected_outline": "e3b341",
	&"range_move": "6aa9ff@0.30", &"range_move_edge": "8fc0ff@0.22",
	&"range_attack": "ff6b6b@0.28", &"range_attack_edge": "ff6b6b@0.40",
	&"intent_attack": "ff6b6b", &"intent_heal": "7fd08c", &"intent_guard": "aec4da",
	&"intent_advance": "f6a979", &"intent_use_object": "d4d9e0", &"intent_signature": "ffd45c",
	&"intent_song": "6fd6c8", &"intent_target_rule": "b4bcc6", &"intent_chip": "101318@0.82",
	&"intent_chip_preview": "1d2836", &"intent_chip_preview_edge": "8fc0ff",
	&"intent_chip_changed": "8fc0ff",
	&"tile_seize": "ffcc33", &"tile_seize_fill": "ffcc33@0.22", &"tile_defend": "33d9bf",
	&"tile_defend_fill": "33d9bf@0.20", &"tile_defend_danger": "ff6b6b",
	&"tile_defend_danger_fill": "ff6b6b@0.32", &"tile_reinforce": "ff801a",
	&"tile_reinforce_wave_text": "ffb27a", &"tile_reinforce_closed": "8a939e",
	&"tile_reinforce_closed_fill": "14171c@0.16", &"tile_leader_badge": "101318@0.70",
	&"tile_boss_badge": "5a1e1e",
	&"bar_defeat": "ff5a5a", &"bar_broken_glow": "f0963c", &"chip_defeated": "b8323a",
	&"chip_broken": "ad5f1a", &"chip_ink": "ffffff", &"phase_player": "1f2a37",
	&"phase_enemy": "2d2622", &"phase_darkness": "3a2f55", &"phase_preparing": "1c2026",
	&"track_dark": "28243a", &"track_dark_border": "7a5fbf", &"tile_use": "8fb8ff",
	&"tile_use_hint": "1e2838", &"tile_use_hint_text": "c7daff", &"tile_seize_hint": "2d2a1e",
	&"tile_defend_hint": "1b2e2c", &"tile_defend_hint_text": "8febdd",
	&"tile_danger_hint": "3a1e22", &"tile_danger_hint_text": "ffb3b3",
	&"tile_reinforce_hint": "33251a", &"tile_closed_hint": "22262c",
}

## The December 6 text-on-fill pairs (the bars' chips, the phase chips, the darkened turn panel,
## the Tile panel's hints and capsules), each at 4.5:1 or more: text, then fill.
const DECEMBER_6_PAIRS: Array[Array] = [
	[&"chip_ink", &"chip_defeated"], [&"chip_ink", &"chip_broken"],
	[&"combat_screen", &"combat_block"],
	[&"combat_ally_text", &"phase_player"], [&"combat_enemy_text", &"phase_enemy"],
	[&"combat_dark_text", &"phase_darkness"], [&"combat_text_soft", &"phase_preparing"],
	[&"combat_gold", &"track_dark"], [&"combat_text_soft", &"track_dark"],
	[&"combat_text_muted", &"track_dark"], [&"combat_dark_text", &"track_dark"],
	[&"combat_ally_text", &"track_dark"], [&"combat_label", &"track_dark"],
	[&"combat_gold_text", &"tile_seize_hint"], [&"tile_defend_hint_text", &"tile_defend_hint"],
	[&"tile_danger_hint_text", &"tile_danger_hint"],
	[&"tile_reinforce_wave_text", &"tile_reinforce_hint"],
	[&"combat_text_soft", &"tile_closed_hint"], [&"tile_use_hint_text", &"tile_use_hint"],
	[&"tile_use", &"combat_panel"], [&"combat_text_muted", &"combat_inset"],
]

## The intent chips' and description's pairs (CIntents, CIntentIcons), each at 4.5:1 or more:
## text or ink, then fill. The chip's number on its translucent chip is judged on the screen.
const INTENT_PAIRS: Array[Array] = [
	[&"combat_text", &"phase_enemy"], [&"intent_song", &"combat_panel"],
	[&"intent_signature", &"combat_panel"], [&"combat_dark_text", &"combat_panel"],
	[&"combat_text", &"combat_screen"], [&"combat_screen", &"intent_chip_changed"],
	[&"combat_screen", &"intent_song"], [&"combat_enemy_text", &"combat_panel"],
]

## The guide's combat sizes, in base units.
const SIZES: Dictionary[StringName, int] = {
	&"radius_panel": 8, &"radius_row": 6, &"radius_chip": 4, &"selected_outline_width": 3,
	&"selected_outline_radius": 8,
}

## The combat type scale: each type's size, then its font (true for Alegreya 800, else Fira).
const SCALE: Dictionary[StringName, int] = {
	&"CombatLabel": 12, &"CombatSmall": 12, &"CombatBody": 13, &"CombatEmphasis": 14,
	&"CombatPanelTitle": 15, &"CombatBannerTitle": 28,
}
const SCALE_TITLES: Array[StringName] = [&"CombatPanelTitle", &"CombatBannerTitle"]

## Text types drawn in Alegreya: under the battle theme, at weight 800.
const TITLE_TYPES: Array[StringName] = [
	&"TitleLabel", &"HeaderLabel", &"HudHeading", &"HudWarningHeading", &"ForecastHeading",
	&"TooltipName", &"RibbonLabel", &"KeywordTooltipName", &"EventLogHeaderLabel",
	&"EventLogDarknessLabel", &"HudHeadingSeat0", &"HudHeadingSeat1",
	&"HudHeadingSeat2", &"HudHeadingSeat3", &"CombatPanelTitle", &"CombatBannerTitle",
	&"UnitName", &"UnitNameAlly", &"DisplayTitleLabel", &"ScreenTitleLabel", &"DialogTitleLabel",
	&"CardTitleLabel", &"CardNameLabel", &"OptionsTitle", &"PhaseBannerTitlePlayer",
	&"PhaseBannerTitleEnemy", &"PhaseBannerTitleDarkness", &"PhaseBannerTitleVictory",
	&"PhaseBannerTitleDefeat", &"DetailName", &"DetailNameAlly", &"DetailNameEnemy",
	&"PageTitleLabel", &"CoopPanelTitle", &"CoopFrozenTitle", &"SwapWindowTitle",
	&"PhaseBannerTitleArrival0", &"PhaseBannerTitleArrival1", &"PhaseBannerTitleArrival2",
	&"PhaseBannerTitleArrival3", &"MutedHeaderLabel", &"CommanderNameLabel",
]

## Text types drawn in the icon font.
const ICON_TYPES: Array[StringName] = [
	&"ModifierGlyph", &"PhaseBannerIconPlayer", &"PhaseBannerIconEnemy", &"PhaseBannerIconDarkness",
	&"PhaseBannerIconVictory", &"PhaseBannerIconDefeat", &"PhaseBannerIconArrival0",
	&"PhaseBannerIconArrival1", &"PhaseBannerIconArrival2", &"PhaseBannerIconArrival3",
]

## The out-of-battle neutrals the battle theme no longer draws: panel, raised panel, border,
## text, muted text.
const OLD_NEUTRALS: PackedStringArray = ["2a3038", "3a434d", "4a5560", "e8e2d4", "a6afb9"]

## The accent, kept only by glyphs and marks that change in their own screen steps.
const ACCENT: String = "d9b45a"
const ACCENT_KEPT: Array[StringName] = [
	&"ObjectLootGlyph", &"StancePips", &"ModifierGlyph",
]

## The types drawn in the rarity tokens, which the neutrals check leaves to the rarity set.
const RARITY_TYPES: Array[StringName] = [
	&"RarityLineCommon", &"RarityLineUncommon", &"RarityLineRare", &"RarityLineLegendary",
]

## Combat text colours and the fills they sit on.
const TEXTS: Array[StringName] = [
	&"combat_text", &"combat_text_soft", &"combat_text_muted", &"combat_label",
	&"combat_ally_text", &"combat_enemy_text", &"combat_block", &"combat_gold",
	&"combat_gold_text", &"combat_loss", &"combat_loss_text", &"combat_heal",
	&"combat_dark_text", &"combat_seat_0_text", &"combat_seat_1_text", &"combat_seat_2_text",
	&"combat_seat_3_text", &"intent_target_rule", &"tile_reinforce_wave_text",
]
const FILLS: Array[StringName] = [
	&"combat_screen", &"combat_panel", &"combat_inset", &"combat_hint_bar", &"combat_chip",
	&"combat_ally_tint", &"combat_enemy_tint",
]

## Text-on-fill pairs under 4.5:1, never drawn: "text on fill" and the text drawn there instead.
const AVOIDED: Dictionary[String, StringName] = {
	"combat_label on combat_chip": &"combat_text_muted",
	"combat_loss on combat_chip": &"combat_loss_text",
	"combat_loss on combat_enemy_tint": &"combat_loss_text",
}

## Spot checks of the combat radii: a type, its style box, the radius it carries.
const RADII: Array = [
	[&"PanelContainer", &"panel", 8], [&"EventLogPanel", &"panel", 8],
	[&"HudPanelSeat0", &"panel", 8], [&"TooltipPanel", &"panel", 8],
	[&"Button", &"normal", 6], [&"Button", &"focus", 6], [&"EventLogToggle", &"normal", 6],
	[&"EnemyChip", &"normal", 4], [&"ViewingChipSeat0", &"panel", 4],
]

const MIN_CONTRAST: float = 4.5
const MIN_BATTLE_FONT_SIZE: int = 12
const MIN_FONT_SIZE: int = 14

var _check: Callable
var _root: Node = null
var _game: Theme = null
var _battle: Theme = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the probe controls are added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_game = load(GAME_THEME)
	_battle = load(BATTLE_THEME)


## Runs every case.
func run() -> void:
	if _game == null or _battle == null:
		_check.call("combat: both theme files load", false, "%s, %s" % [_game, _battle])
		return
	_test_tokens()
	_test_sizes()
	_test_font_files()
	_test_fonts_as_read()
	_test_scale()
	_test_mirror()
	_test_neutrals()
	_test_shadows()
	_test_radii()
	_test_contrast()


# CombatPalette holds the guide's colours and nothing else; UiTokens reads them alike.
func _test_tokens() -> void:
	var wrong: PackedStringArray = []
	for token: StringName in GUIDE:
		var expected: Color = _guide_colour(token)
		if not _battle.has_color(token, UiTokens.COMBAT_THEME_TYPE):
			wrong.append("%s missing" % [token])
		elif not _battle.get_color(token, UiTokens.COMBAT_THEME_TYPE).is_equal_approx(expected):
			wrong.append("%s is %s" % [
				token, _battle.get_color(token, UiTokens.COMBAT_THEME_TYPE),
			])
		elif not UiTokens.combat_color(token).is_equal_approx(expected):
			wrong.append("UiTokens reads %s as %s" % [token, UiTokens.combat_color(token)])
	for name: StringName in _battle.get_color_list(UiTokens.COMBAT_THEME_TYPE):
		if not GUIDE.has(name):
			wrong.append("%s extra" % [name])
	var constants: Array[StringName] = UiTokens.COMBAT_ALL.duplicate()
	constants.sort()
	var guide: Array[StringName] = GUIDE.keys()
	guide.sort()
	_check.call("combat tokens: CombatPalette holds the guide's %d colours, read alike" % [
		GUIDE.size(),
	], wrong.is_empty() and constants == guide, "; ".join(wrong))
	var shared: PackedStringArray = []
	for token: StringName in UiTokens.COMBAT_ALL:
		if UiTokens.ALL.has(token) or _game.has_color(token, UiTokens.THEME_TYPE):
			shared.append(token)
	_check.call("combat tokens: no combat name is also an out-of-battle token", (
			shared.is_empty()
	), ", ".join(shared))
	var seats: PackedStringArray = []
	for seat: int in UiTokens.COMBAT_SEATS.size():
		var edge: Color = _guide_colour(StringName("combat_seat_%d" % [seat]))
		var text: Color = _guide_colour(StringName("combat_seat_%d_text" % [seat]))
		if (
				not UiTokens.combat_seat_color(seat).is_equal_approx(edge)
				or not UiTokens.combat_seat_text_color(seat).is_equal_approx(text)
				or not UiTokens.combat_seat_color(seat + 4).is_equal_approx(edge)
		):
			seats.append(str(seat))
	_check.call("combat tokens: seat colours by seat, the host on the ally blue", (
			seats.is_empty()
			and UiTokens.combat_seat_color(0) == UiTokens.combat_color(UiTokens.COMBAT_ALLY)
	), ", ".join(seats))


# The radii and the selected unit's outline, as theme constants read through UiTokens.
func _test_sizes() -> void:
	var wrong: PackedStringArray = []
	for token: StringName in SIZES:
		if UiTokens.combat_size(token) != SIZES[token]:
			wrong.append("%s is %d" % [token, UiTokens.combat_size(token)])
	var names: PackedStringArray = _battle.get_constant_list(UiTokens.COMBAT_THEME_TYPE)
	names.sort()
	var expected: PackedStringArray = []
	for token: StringName in UiTokens.COMBAT_SIZES:
		expected.append(token)
	expected.sort()
	var guide: PackedStringArray = []
	for token: StringName in SIZES:
		guide.append(token)
	guide.sort()
	_check.call("combat sizes: radii 8, 6, 4; the selected outline 3 wide, radius 8", (
			wrong.is_empty() and names == guide and expected == guide
	), "; ".join(wrong))


# Fira Sans 400, 500, 600 and 700 with its OFL; the battle theme's default font is Fira 400.
func _test_font_files() -> void:
	var missing: PackedStringArray = []
	for file: String in [
		"fira_sans_regular.ttf", "fira_sans_medium.ttf", "fira_sans_semibold.ttf",
		"fira_sans_bold.ttf", "OFL.txt",
	]:
		if not FileAccess.file_exists(FIRA_FOLDER + file):
			missing.append(file)
	_check.call("battle fonts: Fira Sans 400, 500, 600 and 700 beside its OFL", (
			missing.is_empty()
	), ", ".join(missing))
	var licence: String = FileAccess.get_file_as_string(FIRA_FOLDER + "OFL.txt")
	_check.call("battle fonts: Fira Sans's licence is the SIL Open Font License 1.1", (
			licence.contains("SIL Open Font License, Version 1.1")
	))
	var tnum: int = TextServerManager.get_primary_interface().name_to_tag("tnum")
	var body: FontVariation = _battle.default_font as FontVariation
	_check.call("battle fonts: the default is Fira Sans 400 with tabular digits", (
			body != null and body.base_font != null
			and body.base_font.resource_path == FIRA_REGULAR
			and body.opentype_features.get(tnum) == 1
			and not _battle.has_default_font_size()
	))


# Each text type as a control under the battle theme reads it: Fira, Alegreya 800 or icons.
func _test_fonts_as_read() -> void:
	var holder: Control = Control.new()
	holder.theme = _battle
	_root.add_child(holder)
	var wrong: PackedStringArray = []
	var low: PackedStringArray = []
	var count: int = 0
	for type: StringName in _text_types():
		var probe: Control = _probe(type)
		holder.add_child(probe)
		for item: StringName in _font_items(probe):
			count += 1
			var reason: String = _font_problem(type, item, probe.get_theme_font(item))
			if not reason.is_empty():
				wrong.append("%s/%s %s" % [type, item, reason])
		for item: StringName in _size_items(probe):
			var size: int = probe.get_theme_font_size(item)
			if size < MIN_BATTLE_FONT_SIZE:
				low.append("%s/%s %d" % [type, item, size])
	var bold_probe: RichTextLabel = RichTextLabel.new()
	holder.add_child(bold_probe)
	var bold: Font = bold_probe.get_theme_font(&"bold_font")
	_check.call("battle fonts: all %d text fonts read under the battle theme are Fira Sans, %s" % [
		count, "Alegreya 800 for titles",
	], wrong.is_empty() and count > 0, "; ".join(wrong))
	_check.call("battle fonts: bold rich text is Fira Sans 700", (
			_font_file(bold) == FIRA_BOLD
	), _font_file(bold))
	_check.call("battle fonts: every text size read under the battle theme is %d or more" % [
		MIN_BATTLE_FONT_SIZE,
	], low.is_empty(), "; ".join(low))
	holder.free()
	var outside: Control = Control.new()
	_root.add_child(outside)
	var small: PackedStringArray = []
	for type: StringName in _text_types():
		if _battle.get_type_list().has(type) and not _game.get_type_list().has(type):
			continue
		var probe: Control = _probe(type)
		outside.add_child(probe)
		for item: StringName in _size_items(probe):
			var size: int = probe.get_theme_font_size(item)
			if size < MIN_FONT_SIZE:
				small.append("%s/%s %d" % [type, item, size])
	_check.call("battle fonts: out of battle every text size read is still %d or more" % [
		MIN_FONT_SIZE,
	], small.is_empty(), "; ".join(small))
	outside.free()


# The six combat type sizes, their fonts and their colours' contrast on the panel.
func _test_scale() -> void:
	var wght: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	var wrong: PackedStringArray = []
	for type: StringName in SCALE:
		var font: FontVariation = _battle.get_font(&"font", type) as FontVariation
		var size: int = _battle.get_font_size(&"font_size", type)
		if _battle.get_type_variation_base(type) != &"Label":
			wrong.append("%s base" % [type])
		if size != SCALE[type]:
			wrong.append("%s %d" % [type, size])
		var file: String = _font_file(font)
		if SCALE_TITLES.has(type):
			if file != ALEGREYA or font.variation_opentype.get(wght) != 800:
				wrong.append("%s %s" % [type, file])
		elif not file.begins_with(FIRA_FOLDER):
			wrong.append("%s %s" % [type, file])
	_check.call("combat scale: label 12, small 12, body 13, emphasis 14, titles 15 and 28", (
			wrong.is_empty()
	), "; ".join(wrong))


# Every colour, style box and font a project-theme type declares, the battle theme declares too,
# so no battle-theme base type (Label, Button) shadows a project-theme variation's own look.
func _test_mirror() -> void:
	var missing: PackedStringArray = []
	for type: StringName in _game.get_type_list():
		if type == UiTokens.THEME_TYPE:
			continue
		for name: StringName in _game.get_color_list(type):
			if not _battle.has_color(name, type):
				missing.append("%s/colors/%s" % [type, name])
		for name: StringName in _game.get_stylebox_list(type):
			if not _battle.has_stylebox(name, type):
				missing.append("%s/styles/%s" % [type, name])
		for name: StringName in _game.get_font_list(type):
			if not _battle.get_font_list(type).has(name):
				missing.append("%s/fonts/%s" % [type, name])
	_check.call("mirror: every look a project-theme type declares, the battle theme declares", (
			missing.is_empty()
	), "; ".join(missing))


# No out-of-battle neutral in the battle theme; the accent only on the listed glyphs.
func _test_neutrals() -> void:
	var found: PackedStringArray = []
	for type: StringName in _battle.get_type_list():
		# The rarity tokens are their own set: Common's grey matches the old muted text by design.
		if RARITY_TYPES.has(type):
			continue
		var colours: Dictionary[String, Color] = {}
		for name: StringName in _battle.get_color_list(type):
			colours[String(name)] = _battle.get_color(name, type)
		for name: StringName in _battle.get_stylebox_list(type):
			var box: StyleBoxFlat = _battle.get_stylebox(name, type) as StyleBoxFlat
			if box != null:
				colours[String(name) + " fill"] = box.bg_color
				colours[String(name) + " border"] = box.border_color
		for key: String in colours:
			var hex: String = colours[key].to_html(false)
			if OLD_NEUTRALS.has(hex) or (hex == ACCENT and not ACCENT_KEPT.has(type)):
				found.append("%s/%s #%s" % [type, key, hex])
	_check.call("neutrals: the battle theme draws combat neutrals, the accent kept on glyphs", (
			found.is_empty()
	), "; ".join(found))


# No style box in either theme draws a shadow.
func _test_shadows() -> void:
	var found: PackedStringArray = []
	for pair: Array in [["game_theme.tres", _game], ["battle_theme.tres", _battle]]:
		var theme: Theme = pair[1]
		for type: StringName in theme.get_type_list():
			for name: StringName in theme.get_stylebox_list(type):
				var box: StyleBoxFlat = theme.get_stylebox(name, type) as StyleBoxFlat
				if box != null and box.shadow_size > 0:
					found.append("%s:%s/%s" % [pair[0], type, name])
	_check.call("shadows: no style box in either theme draws a drop shadow", (
			found.is_empty()
	), "; ".join(found))


func _test_radii() -> void:
	var wrong: PackedStringArray = []
	for entry: Array in RADII:
		var type: StringName = entry[0]
		var name: StringName = entry[1]
		var radius: int = entry[2]
		var box: StyleBoxFlat = _battle.get_stylebox(name, type) as StyleBoxFlat
		if box == null:
			wrong.append("%s/%s none" % [type, name])
			continue
		for corner: Corner in [
			CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT,
		]:
			if box.get_corner_radius(corner) != radius:
				wrong.append("%s/%s %d" % [type, name, box.get_corner_radius(corner)])
				break
	_check.call("radii: battle panels 8, rows 6, chips 4", wrong.is_empty(), "; ".join(wrong))
	var bar: StyleBoxFlat = _battle.get_stylebox(&"panel", &"ControlHintBar") as StyleBoxFlat
	_check.call("hint bar: the control hint bar's fill is combat_hint_bar", (
			bar != null
			and bar.bg_color.is_equal_approx(UiTokens.combat_color(UiTokens.COMBAT_HINT_BAR))
	))


# Every combat text colour on every combat fill at 4.5:1, but the avoided pairs, which fail and
# whose replacements pass; every battle-theme label drawn on a filled box, on that fill.
func _test_contrast() -> void:
	var low: PackedStringArray = []
	var count: int = 0
	for text: StringName in TEXTS:
		for fill: StringName in FILLS:
			var key: String = "%s on %s" % [text, fill]
			var ratio: float = ThemeCases.contrast(
					UiTokens.combat_color(text), UiTokens.combat_color(fill)
			)
			if AVOIDED.has(key):
				var instead: float = ThemeCases.contrast(
						UiTokens.combat_color(AVOIDED[key]), UiTokens.combat_color(fill)
				)
				_check.call("contrast: %s is %.2f:1, so it is drawn as %s, %.2f:1" % [
					key, ratio, AVOIDED[key], instead,
				], ratio < MIN_CONTRAST and instead >= MIN_CONTRAST)
				continue
			count += 1
			if ratio < MIN_CONTRAST:
				low.append("%s %.2f" % [key, ratio])
	_check.call("contrast: %d combat text-on-fill pairs at %.1f:1 or more" % [
		count, MIN_CONTRAST,
	], low.is_empty(), "; ".join(low))
	var new_low: PackedStringArray = []
	for pair: Array in DECEMBER_6_PAIRS:
		var text_token: StringName = pair[0]
		var fill_token: StringName = pair[1]
		var ratio: float = ThemeCases.contrast(
				UiTokens.combat_color(text_token), UiTokens.combat_color(fill_token)
		)
		if ratio < MIN_CONTRAST:
			new_low.append("%s on %s %.2f" % [pair[0], pair[1], ratio])
	_check.call("contrast: the %d December 6 pairs (chips, phase chips, Tile hints) at 4.5:1" % [
		DECEMBER_6_PAIRS.size(),
	], new_low.is_empty(), "; ".join(new_low))
	var intent_low: PackedStringArray = []
	for pair: Array in INTENT_PAIRS:
		var text_token: StringName = pair[0]
		var fill_token: StringName = pair[1]
		var ratio: float = ThemeCases.contrast(
				UiTokens.combat_color(text_token), UiTokens.combat_color(fill_token)
		)
		if ratio < MIN_CONTRAST:
			intent_low.append("%s on %s %.2f" % [pair[0], pair[1], ratio])
	_check.call("contrast: the %d intent chip and description pairs at 4.5:1" % [
		INTENT_PAIRS.size(),
	], intent_low.is_empty(), "; ".join(intent_low))
	var chips: PackedStringArray = []
	var chip_count: int = 0
	for type: StringName in _battle.get_type_list():
		if not _battle.has_stylebox(&"normal", type) or not _battle.has_color(&"font_color", type):
			continue
		var box: StyleBoxFlat = _battle.get_stylebox(&"normal", type) as StyleBoxFlat
		if box == null or not box.draw_center or box.bg_color.a < 1.0:
			continue
		chip_count += 1
		var text: Color = _battle.get_color(&"font_color", type)
		var ratio: float = ThemeCases.contrast(text, box.bg_color)
		if ratio < MIN_CONTRAST:
			chips.append("%s %.2f" % [type, ratio])
	_check.call("contrast: the text of all %d battle labels on filled boxes at %.1f:1 or more" % [
		chip_count, MIN_CONTRAST,
	], chips.is_empty() and chip_count > 0, "; ".join(chips))


# Every type in either theme that draws text, but the palettes.
func _text_types() -> Array[StringName]:
	var types: Array[StringName] = []
	for theme: Theme in [_game, _battle]:
		for type: StringName in theme.get_type_list():
			if types.has(type) or _probe_class(type).is_empty():
				continue
			types.append(type)
	return types


# The engine class a type's controls are: its variation chain's root, if it draws text.
func _probe_class(type: StringName) -> String:
	var current: StringName = type
	for _step: int in 8:
		if current in [
			&"Label", &"Button", &"RichTextLabel", &"LineEdit", &"CheckBox", &"CheckButton",
		]:
			return String(current)
		var base: StringName = _battle.get_type_variation_base(current)
		if base == &"":
			base = _game.get_type_variation_base(current)
		if base == &"":
			return ""
		current = base
	return ""


func _probe(type: StringName) -> Control:
	var probe: Control = ClassDB.instantiate(_probe_class(type))
	if String(type) != _probe_class(type):
		probe.theme_type_variation = type
	return probe


func _font_items(probe: Control) -> Array[StringName]:
	if probe is RichTextLabel:
		return [&"normal_font", &"bold_font"]
	return [&"font"]


func _size_items(probe: Control) -> Array[StringName]:
	if probe is RichTextLabel:
		return [&"normal_font_size", &"bold_font_size"]
	return [&"font_size"]


# Why a type's font item is wrong under the battle theme, or "" when it is right: icons in the
# icon font, a title's own font Alegreya 800, bold rich text Fira 700, the rest Fira.
func _font_problem(type: StringName, item: StringName, font: Font) -> String:
	var file: String = _font_file(font)
	if ICON_TYPES.has(type):
		return "" if file == ICON_FONT else file
	if item == &"bold_font":
		return "" if file == FIRA_BOLD else file
	if TITLE_TYPES.has(type):
		var wght: int = TextServerManager.get_primary_interface().name_to_tag("wght")
		var variation: FontVariation = font as FontVariation
		var weight: int = variation.variation_opentype.get(wght, 0) if variation != null else 0
		if file == ALEGREYA and weight == 800:
			return ""
		return file
	return "" if file.begins_with(FIRA_FOLDER) else file


func _font_file(font: Font) -> String:
	var variation: FontVariation = font as FontVariation
	if variation != null and variation.base_font != null:
		return variation.base_font.resource_path
	if font != null:
		return font.resource_path
	return "none"


func _guide_colour(token: StringName) -> Color:
	var parts: PackedStringArray = GUIDE[token].split("@")
	if parts.size() == 1:
		return Color(parts[0])
	return Color(Color(parts[0]), parts[1].to_float())
