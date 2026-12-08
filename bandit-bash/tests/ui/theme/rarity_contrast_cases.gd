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
## The rarity tokens in battle, for the ui/theme suite: each rarity line's text
## ([method RarityStyle.line_type]) draws its rarity's token and reads at 4.5:1 on the card it sits
## on (the detail's DetailCard fill, the combat panel) and on the inset; and the colours a band,
## frame or gem draws ([method RarityStyle.color_of], [method RarityStyle.gem_color]) stand apart
## from the card at 3:1, the WCAG floor for graphics. Out of battle, theme_cases.gd checks them.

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
	_test_lines()
	_test_frames()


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
	for look: RarityStyle.Look in [
		RarityStyle.Look.COMMON, RarityStyle.Look.UNCOMMON, RarityStyle.Look.RARE,
		RarityStyle.Look.LEGENDARY,
	]:
		for colour: Color in [RarityStyle.color_of(look), RarityStyle.gem_color(look)]:
			var ratio: float = ThemeCases.contrast(colour, back)
			_check.call("rarity frame: #%s (%s) on the card is %.2f:1 (at least %.1f)" % [
				colour.to_html(false), RarityStyle.Look.find_key(look), ratio,
				MIN_GRAPHIC_CONTRAST,
			], ratio >= MIN_GRAPHIC_CONTRAST)
