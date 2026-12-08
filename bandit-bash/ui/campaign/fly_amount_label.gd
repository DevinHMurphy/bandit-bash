# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     fly_amount_label.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name FlyAmountLabel
extends Label
## A gain or cost as it moves out of battle (motion.md): "+12" gold flying to the run bar
## ([RunMotion]), "+8" HP floating up off a Camp card and fading ([method float_up]). Its look is
## the [member amount_type] theme type, an HP gain in the heal text token as the Camp card's own
## "+N" is ([CampUnitCard]). Lives on the host's [FlyLayer] (not a Container) until it lands or
## fades, then is freed. Ignores the mouse and focus.
##
## @tutorial(Motion): docs/design/ui-redesign/motion.md

## What an amount is of: its sign and its colour.
enum Kind {
	## Gold, in [member amount_type]'s own colour.
	GOLD = 0,
	## HP healed, in the heal text token.
	HEAL = 1,
}

## How far [method float_up] rises (the Motion board: the "+8" rises 16).
## [b]Units:[/b] base units.
const FLOAT_DISTANCE: float = 16.0

## The theme type of an amount: the accent's bold 14 ([code]TagLabel[/code]); an HP gain keeps
## its font and size and takes the heal text token's colour.
@export var amount_type: StringName = &"TagLabel"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Shows [param amount] of [param kind]: "+N" for a gain, "−N" for a cost, in its kind's colour.
func show_amount(amount: int, kind: Kind) -> void:
	text = ("+%d" if amount >= 0 else "−%d") % [absi(amount)]
	theme_type_variation = amount_type
	# ASSUMPTION: (P24 518) the heal colour is set here, as CampUnitCard's "+N"; no theme type.
	if kind == Kind.HEAL:
		add_theme_color_override(&"font_color", UiTokens.color(UiTokens.HEAL_TEXT))
	else:
		remove_theme_color_override(&"font_color")
	size = get_combined_minimum_size()


## Floats the label up [constant FLOAT_DISTANCE] from where it sits while it fades out, over
## Motion's Reveal after [param delay] seconds, then frees it; returns the tween. Under reduced
## motion it fades where it sits over 100 ms.
func float_up(delay: float = 0.0) -> Tween:
	var made: Tween = Motion.tween(self).set_parallel(true)
	var length: float = Motion.seconds(
			Motion.REDUCED_DURATION if Motion.reduced else Motion.Duration.REVEAL
	)
	if not Motion.reduced:
		Motion.apply_ease(made.tween_property(
				self, ^"position:y", position.y - FLOAT_DISTANCE, length
		).set_delay(delay), Motion.Ease.ENTER)
	Motion.apply_ease(made.tween_property(
			self, ^"modulate:a", 0.0, length
	).set_delay(delay), Motion.Ease.EXIT)
	made.chain().tween_callback(queue_free)
	return made
