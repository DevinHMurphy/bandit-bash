# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     exchange_pill.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ExchangePill
extends PanelContainer
## A gold pill on an [ExchangeRow] naming a profile rule its strike met ("Smash", "Slip",
## "Steadfast"), as the ExchangeRows board's "Effect fires" row draws it. Its look is the theme's
## [code]ExchangePill[/code] and [code]ExchangePillText[/code]. It holds no rules.
##
## @tutorial(UR18): docs/plans/2026-12-03-ui-redesign.md

@onready var _text: Label = %Text


## Shows [param words] on the pill.
func show_pill(words: String) -> void:
	_text.text = words


## The words shown, for tests.
func get_text() -> String:
	return _text.text
