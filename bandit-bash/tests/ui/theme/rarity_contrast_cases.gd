# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     rarity_contrast_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The rarity colours, for the ui/theme suite: every [UiTokens] rarity token reads from the battle
## theme's RarityPalette; each rarity line's text ([RarityStyle.line_type]) is its rarity's colour
## and reads at 4.5:1 on the card it sits on (the detail's DetailCard fill, the combat panel) and
## on the inset; and the rarity colours a frame or band draws stand apart from the card at 3:1, the
## WCAG floor for graphics.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/theme"

const ThemeCases = preload("res://tests/ui/theme/theme_cases.gd")

const MIN_CONTRAST: float = 4.5
const MIN_GRAPHIC_CONTRAST: float = 3.0

var _check: Callable


func _init(check: Callable, _root: Node) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_test_tokens()
	_test_lines()
	_test_frames()


# Every rarity token resolves from the battle theme, none to the unknown colour.
func _test_tokens() -> void:
	var missing: PackedStringArray = []
	var theme: Theme = load(UiTokens.BATTLE_THEME_PATH) as Theme
	for token: StringName in UiTokens.RARITY_ALL:
		if theme == null or not theme.has_color(token, UiTokens.RARITY_THEME_TYPE):
			missing.append(String(token))
	_check.call("rarity tokens: each is a colour of the battle theme's RarityPalette", (
			theme != null and missing.is_empty() and UiTokens.RARITY_ALL.size() == 8
	), ", ".join(missing))


# Each look's line type draws its rarity's colour, at 4.5:1 on the card and on the inset.
func _test_lines() -> void:
	var theme: Theme = load(UiTokens.BATTLE_THEME_PATH) as Theme
	var backs: Array[StringName] = [UiTokens.COMBAT_PANEL, UiTokens.COMBAT_INSET]
	for look: RarityStyle.Look in [
		RarityStyle.Look.COMMON, RarityStyle.Look.UNCOMMON, RarityStyle.Look.RARE,
		RarityStyle.Look.LEGENDARY,
	]:
		var type: StringName = RarityStyle.line_type(look)
		var text: Color = theme.get_color(&"font_color", type)
		_check.call("rarity line: %s draws its rarity's colour" % [type], (
				text.is_equal_approx(RarityStyle.color_of(look))
		), "#%s / #%s" % [text.to_html(false), RarityStyle.color_of(look).to_html(false)])
		for back: StringName in backs:
			var ratio: float = ThemeCases.contrast(text, UiTokens.combat_color(back))
			_check.call("rarity line: %s on %s is %.2f:1 (at least %.1f)" % [
				type, back, ratio, MIN_CONTRAST,
			], ratio >= MIN_CONTRAST)


# Each colour a band, frame or gem draws stands apart from the card at 3:1.
func _test_frames() -> void:
	var back: Color = UiTokens.combat_color(UiTokens.COMBAT_PANEL)
	for token: StringName in [
		UiTokens.RARITY_COMMON, UiTokens.RARITY_UNCOMMON, UiTokens.RARITY_RARE,
		UiTokens.RARITY_LEGENDARY, UiTokens.RARITY_LEGENDARY_GOLD,
	]:
		var ratio: float = ThemeCases.contrast(UiTokens.rarity_color(token), back)
		_check.call("rarity frame: %s on the card is %.2f:1 (at least %.1f)" % [
			token, ratio, MIN_GRAPHIC_CONTRAST,
		], ratio >= MIN_GRAPHIC_CONTRAST)
