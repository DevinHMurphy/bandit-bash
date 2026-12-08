# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     vote_seat_row.gd
# Author:
# Created:  December 4, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name VoteSeatRow
extends PanelContainer
## One seat's line in the co-op route vote ([RouteVoteStatus]): the seat's colour as an edge
## ([SeatSwatch]), who it is ("You", or the player's name) and its vote as the game words it
## ("Floor 8 · Armory · Ready, locked"; "hasn't voted"). Colour is never the only signal: the
## name is always beside it. Reading only; takes no input.
##
## @tutorial(UI redesign, CoopVote): docs/design/ui-redesign/revision-3.md

@onready var _edge: SeatSwatch = %Edge
@onready var _who_label: Label = %Who
@onready var _vote_label: Label = %Vote


## Shows [param who] with [param vote], at the colour of [param seat] (below 0: none).
func show_line(who: String, vote: String, seat: int) -> void:
	_edge.seat = seat
	_who_label.text = who
	_vote_label.text = vote


## Fades the vote in over Motion's Instant, its new words shown at once (the Motion board: the
## row's chip changes with a 100 ms fade); returns the tween. A fade under reduced motion too.
func fade_in_vote() -> Tween:
	_vote_label.modulate.a = 0.0
	return Motion.fade(_vote_label, 1.0, Motion.Duration.INSTANT)


## The vote's words, for tests: they fade in through [method fade_in_vote].
func get_vote_label() -> Label:
	return _vote_label


## The line as one string, "You: Floor 8 · Armory", for tests.
func get_text() -> String:
	return "%s: %s" % [_who_label.text, _vote_label.text]
