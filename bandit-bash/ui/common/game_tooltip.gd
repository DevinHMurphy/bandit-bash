# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     game_tooltip.gd
# Author:
# Created:  November 19, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name GameTooltip
extends PanelContainer
## The style guide's tooltip (ui-style.md, Panels, rows and buttons): a panel at most
## [member max_width] wide with the name in Alegreya (a default weapon's with its [DefaultTag]
## beside it), then body text, then a muted footer (tier, counter). Text wider than the panel
## wraps; an empty name or footer hides its line. The body is an [EffectText], so effect text
## shows its keywords coloured ([method get_body]).
##
## Shared by every tooltip so they read alike; its owner places it and shows or hides it. It never
## takes the mouse, so it can sit over what it describes.
##
## @tutorial(UI style guide): docs/design/ui-style.md

## The widest the tooltip grows, border and padding included; longer text wraps.[br]
## [b]Units:[/b] base units (the style guide's 320).
@export_range(80.0, 640.0, 4.0) var max_width: float = 320.0

@onready var _name: Label = %TooltipName
@onready var _body: EffectText = %TooltipBody
@onready var _footer: Label = %TooltipFooter
@onready var _default_tag: DefaultTag = %DefaultTag


## Shows [param tip_name], [param body] and [param footer]; an empty one hides its line.
## [param body] may mark keywords ([EffectTerms]); plain text shows as written. The panel takes
## the width of its widest line, up to [member max_width]. [param has_default_tag]: the name is a
## default weapon's, so the [DefaultTag] shows beside it.
func show_tip(
		tip_name: String, body: String, footer: String = "", has_default_tag: bool = false
) -> void:
	_name.text = tip_name
	_name.visible = not tip_name.is_empty()
	_default_tag.visible = has_default_tag and _name.visible
	_body.marked_text = body
	_body.visible = not body.is_empty()
	_footer.text = footer
	_footer.visible = not footer.is_empty()
	var padding: float = get_theme_stylebox(&"panel").get_minimum_size().x
	var inner: float = maxf(max_width - padding, 1.0)
	# The tag's width beside the name, its gap included; the name wraps in what is left.
	var beside_name: float = 0.0
	if _default_tag.visible:
		beside_name = (
				_default_tag.get_combined_minimum_size().x
				+ float((_name.get_parent() as HBoxContainer).get_theme_constant(&"separation"))
		)
	var widest: float = 0.0
	for label: Label in [_name, _footer]:
		if label.visible:
			widest = maxf(widest, _text_width(
					label.text, label.get_theme_font(&"font"),
					label.get_theme_font_size(&"font_size")
			) + (beside_name if label == _name else 0.0))
	if _body.visible:
		widest = maxf(widest, _text_width(
				_body.get_plain_text(), _body.get_theme_font(&"normal_font"),
				_body.get_theme_font_size(&"normal_font_size")
		))
	var width: float = minf(ceilf(widest), inner)
	# Text that fits stays on one line, so its size is known at once; only longer text wraps, at the
	# cap, and the panel refits once the wrapped lines are measured.
	var wraps: bool = widest > inner
	for line: Control in [_name, _body, _footer]:
		line.set(&"autowrap_mode", (
				TextServer.AUTOWRAP_WORD_SMART if wraps else TextServer.AUTOWRAP_OFF
		))
		var line_width: float = width - (beside_name if line == _name else 0.0)
		line.custom_minimum_size.x = maxf(line_width, 1.0) if wraps else 0.0
	reset_size()
	if wraps:
		reset_size.call_deferred()


## Its lines as shown, for tests: name, body (its words, without keyword tags), footer (a hidden
## one as empty).
func get_texts() -> PackedStringArray:
	return PackedStringArray([
		_name.text if _name.visible else "",
		_body.get_plain_text() if _body.visible else "",
		_footer.text if _footer.visible else "",
	])


## Whether the [DefaultTag] shows beside the name, for tests.
func is_default_tag_shown() -> bool:
	return _default_tag.visible


## The body, whose keyword tooltips an owner may show ([method EffectText.show_all_keywords]).
func get_body() -> EffectText:
	return _body


# text's widest line on one line, in font at size.
func _text_width(text: String, font: Font, size: int) -> float:
	var widest: float = 0.0
	for line: String in text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return widest
