# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     swap_state_chip.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name SwapStateChip
extends Label
## The state chip at the top right of a [SwapRow]'s card: "Swapped", "Offer for you", "Offer
## sent" or "Declined", each on its own fill from [UiTokens] ([constant FILLS]), the [DefaultTag]'s
## shape. Hidden when there is nothing between the pair. Its fill and colours are drawn by itself
## so it reads alike on any theme. Never takes focus or the mouse. Reads no input.

## What the chip says, and so its look.
enum State {
	## Nothing between the pair: the chip hides.
	NONE = 0,
	## The viewer's proposal waits for the teammate.
	SENT = 1,
	## The teammate's proposal waits for the viewer.
	OFFERED = 2,
	## Both agreed: it applies to the next combat.
	SWAPPED = 3,
	## The teammate declined the viewer's last proposal.
	DECLINED = 4,
}

# ASSUMPTION: (P24 322) "Offer sent" is drafted here (no board draws the state); "Declined"
# replaces the board's "Refused" (review §5).
## Each state's word.
const WORDS: Dictionary[State, String] = {
	State.SENT: "Offer sent",
	State.OFFERED: "Offer for you",
	State.SWAPPED: "Swapped",
	State.DECLINED: "Declined",
}

## Each state's fill token.
const FILLS: Dictionary[State, StringName] = {
	State.SENT: UiTokens.PANEL_RAISED,
	State.OFFERED: UiTokens.ACCENT,
	State.SWAPPED: UiTokens.HEAL,
	State.DECLINED: UiTokens.DANGER_FILL,
}

## Each state's word colour token, legible on its fill.
const INKS: Dictionary[State, StringName] = {
	State.SENT: UiTokens.TEXT_MUTED,
	State.OFFERED: UiTokens.BG,
	State.SWAPPED: UiTokens.BG,
	State.DECLINED: UiTokens.DANGER_TEXT,
}

## How round the chip's corners are, as the [DefaultTag]'s.[br]
## [b]Units:[/b] base units. [b]0:[/b] square corners.
@export_range(0, 8, 1) var corner_radius: int = 4

## Space left and right of the word inside the chip.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] the word touches the chip's edge.
@export_range(0.0, 16.0, 1.0) var side_margin: float = 8.0

var _state: State = State.NONE


func _ready() -> void:
	show_state(_state)


## Shows [param state]: its word on its fill, or nothing for [constant State.NONE].
func show_state(state: State) -> void:
	_state = state
	visible = state != State.NONE
	if not visible or not is_node_ready():
		return
	text = WORDS[state]
	var chip: StyleBoxFlat = StyleBoxFlat.new()
	chip.bg_color = UiTokens.color(FILLS[state])
	chip.set_corner_radius_all(corner_radius)
	chip.content_margin_left = side_margin
	chip.content_margin_right = side_margin
	add_theme_stylebox_override(&"normal", chip)
	add_theme_color_override(&"font_color", UiTokens.color(INKS[state]))


## The state shown.
func get_state() -> State:
	return _state
