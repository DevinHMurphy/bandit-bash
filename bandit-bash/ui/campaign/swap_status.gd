# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     swap_status.gd
# Author:
# Created:  November 23, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name SwapStatus
extends VBoxContainer
## The co-op unit swaps in the campaign map's side panel, for the viewer: a line per teammate
## with an open proposal or an accepted swap ([method SwapText.status_line]), then, while one
## waits for the viewer's answer, where to answer it ([constant ANSWER_HINT]), so it is seen
## without opening the [SwapPanel]. Hidden when there is none, and always in solo. A Steam name
## that arrives late redraws the lines. Reads no input.
##
## @tutorial(Unit swaps): docs/design/coop-unit-swaps.md

## The last line while a teammate's proposal waits for the viewer: how to reach the [SwapPanel].
const ANSWER_HINT: String = "Answer in Army, then Swaps."

# The run and viewer last shown, the lines drawn again from them when Steam reports a name late;
# null before show_swaps.
var _run: CampaignRunState = null
var _viewer: int = CampaignData.HOST_SEAT

@onready var _lines_label: Label = %Lines


# Follows late Steam names while in the tree, so a status taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	visible = false


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## Shows [param run]'s swaps for [param viewer]; hides when none names the viewer.
func show_swaps(run: CampaignRunState, viewer: int) -> void:
	_run = run
	_viewer = viewer
	var lines: PackedStringArray = []
	var is_waiting: bool = false
	if run != null and run.seats.size() > 1:
		for partner: int in run.seat_numbers():
			if partner == viewer:
				continue
			var line: String = SwapText.status_line(run, viewer, partner)
			if not line.is_empty():
				lines.append(line)
			is_waiting = is_waiting or (
					SwapText.status_of(run, viewer, partner)
					== SwapText.PairStatus.PROPOSED_TO_VIEWER
			)
	if is_waiting:
		lines.append(ANSWER_HINT)
	_lines_label.text = "\n".join(lines)
	visible = not lines.is_empty()


## The lines shown, in seat order, then [constant ANSWER_HINT] when it shows, for tests.
func get_lines() -> PackedStringArray:
	if _lines_label.text.is_empty():
		return PackedStringArray()
	return _lines_label.text.split("\n")


# Steam reported a name late: the lines again, from the run last shown.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _run != null:
		show_swaps(_run, _viewer)
