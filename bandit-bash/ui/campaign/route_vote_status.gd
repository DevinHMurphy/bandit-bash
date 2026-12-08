# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     route_vote_status.gd
# Author:
# Created:  November 23, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name RouteVoteStatus
extends VBoxContainer
## The co-op route vote in the campaign map's side panel. While the vote is open
## ([method show_vote]): the question and its rule, each reachable stop's share of the votes
## ([VoteShareRow], counted as [method shares] counts them), how many seats voted and are Ready, a
## line per seat naming its vote ([VoteSeatRow]), and the seat's Ready, a [ReadyToggle] the map
## screen sends to the ready gate; a press that takes Ready back reports nothing. A Ready seat's
## vote reads as locked, and one Ready with no vote as following the host's. Then, for a moment,
## the stop the votes drew ([method show_draw]) under the shares, with no Ready. Hidden in solo. A
## Steam name that arrives late redraws the last vote or draw shown. While the vote is open, a
## teammate's changed vote fades in on its line (motion.md), tracked here ([method Motion.track]).
##
## @tutorial(Campaign and run flow, Co-op): docs/design/campaign-run.md

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions):
#   "ui_accept" -> Enter, Space; pad A [Cross]   (through the GUI, on Ready while the vote is
#                  open: reports continued, or takes Ready back)
#   "ready_toggle" -> R; pad Y                   (not read here: the map screen reads it and
#                  presses Ready, get_continue_button())
#   Mouse: a click on Ready.
# ============================================================

## The player pressed Ready while the vote is open: the screen sends the seat's Ready.
signal continued()

const SHARE_SCENE: PackedScene = preload("res://ui/campaign/vote_share_row.tscn")
const SEAT_SCENE: PackedScene = preload("res://ui/campaign/vote_seat_row.tscn")

## Ready's least size, so it reads as a button at the side panel's width.[br]
## [b]Units:[/b] base units. [b](0, 0):[/b] as large as its text. A width of 0 with the side
## panel's fill still spans the panel.
@export var continue_size: Vector2 = Vector2(0.0, 44.0):
	set(value):
		continue_size = value
		if not is_node_ready():
			return
		_continue_button.custom_minimum_size = continue_size

var _is_drawing: bool = false

# The last show_vote or show_draw with its arguments, shown again when Steam reports a name late;
# empty before either.
var _last_shown: Callable = Callable()
# Each seat's vote words in the open vote last shown, by seat, and for which viewer; empty before
# one, so opening the vote fades nothing.
var _shown_votes: Dictionary[int, String] = {}
var _shown_viewer: int = -1

@onready var _heading_label: Label = %Heading
@onready var _line_label: Label = %Line
@onready var _shares_box: VBoxContainer = %Shares
@onready var _detail_label: Label = %Detail
@onready var _seats_box: VBoxContainer = %Seats
@onready var _result: Control = %Result
@onready var _result_heading: Label = %ResultHeading
@onready var _result_line: Label = %ResultLine
@onready var _continue_button: ReadyToggle = %ContinueButton


# Follows late Steam names while in the tree, so a status taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	visible = false
	_continue_button.visible = false
	_continue_button.custom_minimum_size = continue_size
	_continue_button.pressed.connect(_on_continue_button_pressed)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## Shows [param run]'s open vote for [param viewer]: each reachable stop's share, the count, every
## seat's vote, which of [param ready_seats] are Ready (their votes locked), and the viewer's
## Ready; hidden with one seat. Ready keeps its pressed state ([method set_ready]).
func show_vote(
		run: CampaignRunState,
		viewer: int,
		ready_seats: PackedInt32Array = PackedInt32Array(),
) -> void:
	_last_shown = show_vote.bind(run, viewer, ready_seats)
	_is_drawing = false
	visible = run != null and run.seats.size() > 1
	_continue_button.visible = visible
	_result.visible = false
	if not visible:
		return
	var votes: Dictionary[int, int] = run.open_route_votes()
	var ready_count: int = 0
	for seat: int in run.seat_numbers():
		if ready_seats.has(seat):
			ready_count += 1
	_show_shares(run, votes, _in_column_order(run, run.next_nodes()))
	_detail_label.visible = true
	_detail_label.text = "%d of %d voted · %d Ready · weighted draw" % [
		votes.size(), run.seats.size(), ready_count,
	]
	_continue_button.is_coop = true
	var lines: Array[PackedStringArray] = []
	for seat: int in run.seat_numbers():
		var vote: String = _vote_text(run, votes, seat)
		if ready_seats.has(seat):
			vote += " · Ready, locked" if votes.has(seat) else " · Ready, follows the host's vote"
		lines.append(PackedStringArray([str(seat), _who(seat, viewer), vote]))
	_show_seats(lines)
	_fade_changed_votes(lines, viewer)


## Shows that [param run]'s votes drew node [param drawn] for [param viewer], with no Ready: the
## team moves on. The votes are the draw's ([member CampaignRunState.route_votes]), kept after it;
## those of [param followers] were Ready with none and took the host's.
func show_draw(
		run: CampaignRunState,
		viewer: int,
		drawn: int,
		followers: PackedInt32Array = PackedInt32Array(),
) -> void:
	_last_shown = show_draw.bind(run, viewer, drawn, followers)
	_is_drawing = true
	_shown_votes.clear()
	visible = true
	_continue_button.visible = false
	var votes: Dictionary[int, int] = run.route_votes
	var count: int = 0
	var voted: PackedInt32Array = []
	for seat: int in votes:
		if votes[seat] == drawn:
			count += 1
		if not voted.has(votes[seat]):
			voted.append(votes[seat])
	_show_shares(run, votes, _in_column_order(run, voted))
	_detail_label.visible = false
	_result.visible = true
	_result_heading.text = "The team drew %s" % [node_text(run.graph, drawn)]
	_result_line.text = "%d of %d votes were for it. Moving on." % [count, votes.size()]
	var lines: Array[PackedStringArray] = []
	for seat: int in run.seat_numbers():
		var vote: String = _vote_text(run, votes, seat)
		if followers.has(seat):
			vote += " (followed the host)"
		lines.append(PackedStringArray([str(seat), _who(seat, viewer), vote]))
	_show_seats(lines)


## Shows the viewer's Ready pressed or not, emitting nothing: after a refused draw, or when the
## screen's gate let it go.
func set_ready(is_ready: bool) -> void:
	_continue_button.set_ready(is_ready)


## Why the viewer can't be Ready yet, shown after Ready in brackets with Ready disabled ("vote
## first"). [b]Empty:[/b] Ready enabled.
func set_ready_problem(problem: String) -> void:
	_continue_button.detail = problem
	_continue_button.disabled = not problem.is_empty()


## Whether a drawn node shows: the team is moving on.
func is_drawing() -> bool:
	return _is_drawing


## The vote's Ready, a [ReadyToggle], for the screen's focus and for tests.
func get_continue_button() -> Button:
	return _continue_button


## The heading shown: the question while the vote is open, "The team drew …" once drawn. For
## tests.
func get_heading() -> String:
	return _result_heading.text if _is_drawing else _heading_label.text


## The line under the heading: the count while the vote is open, "N of M votes were for it.
## Moving on." once drawn. For tests.
func get_detail() -> String:
	return _result_line.text if _is_drawing else _detail_label.text


## The rule under the question, for tests.
func get_rule() -> String:
	return _line_label.text


## Each seat's vote as shown, "You: Floor 8 · Armory", one line each in seat order, for tests.
func get_seat_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	for child: Node in _seats_box.get_children():
		var row: VoteSeatRow = child as VoteSeatRow
		if row != null and not row.is_queued_for_deletion():
			lines.append(row.get_text())
	return lines


## Each stop's share as shown, "Floor 8 · Armory 3 of 4 · 75%", in column order, for tests.
func get_share_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	for child: Node in _shares_box.get_children():
		var row: VoteShareRow = child as VoteShareRow
		if row != null and not row.is_queued_for_deletion():
			lines.append(row.get_text())
	return lines


# A share row per stop of stops, counted from votes.
func _show_shares(
		run: CampaignRunState, votes: Dictionary[int, int], stops: PackedInt32Array
) -> void:
	_clear(_shares_box)
	var counts: Dictionary[int, int] = shares(run, votes)
	var total: int = 0
	for node_id: int in counts:
		total += counts[node_id]
	for node_id: int in stops:
		var count: int = counts.get(node_id, 0)
		var row: VoteShareRow = SHARE_SCENE.instantiate()
		_shares_box.add_child(row)
		row.show_share(node_id, node_text(run.graph, node_id), count, total)


# A seat row per line: [seat, who, vote].
func _show_seats(lines: Array[PackedStringArray]) -> void:
	_clear(_seats_box)
	for line: PackedStringArray in lines:
		var row: VoteSeatRow = SEAT_SCENE.instantiate()
		_seats_box.add_child(row)
		row.show_line(line[1], line[2], int(line[0]))


# Fades in each teammate's line whose vote words changed since the open vote shown before for
# viewer, then remembers lines ([seat, who, vote]) as shown.
# ASSUMPTION: (P24 513) motion.md's "their chip fades" is read as their line here fading in.
func _fade_changed_votes(lines: Array[PackedStringArray], viewer: int) -> void:
	var had_shown: bool = not _shown_votes.is_empty() and viewer == _shown_viewer
	var rows: Array[Node] = _seats_box.get_children()
	for i: int in lines.size():
		var seat: int = int(lines[i][0])
		var row: VoteSeatRow = rows[i] as VoteSeatRow
		var changed: bool = _shown_votes.get(seat, lines[i][2]) != lines[i][2]
		if had_shown and seat != viewer and changed and row != null:
			Motion.track(self, row.fade_in_vote())
		_shown_votes[seat] = lines[i][2]
	_shown_viewer = viewer


func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


# A seat's vote as its line shows it: "Floor 3 · Camp", or "hasn't voted".
func _vote_text(run: CampaignRunState, votes: Dictionary[int, int], seat: int) -> String:
	return node_text(run.graph, votes[seat]) if votes.has(seat) else "hasn't voted"


# How a seat's line names it: "You" for the viewer, else its player.
func _who(seat: int, viewer: int) -> String:
	return "You" if seat == viewer else CampaignLink.seat_name(seat)


# node_ids sorted by their column on run's map, as the map's focus moves between them.
func _in_column_order(run: CampaignRunState, node_ids: PackedInt32Array) -> PackedInt32Array:
	var ordered: Array[int] = []
	for node_id: int in node_ids:
		ordered.append(node_id)
	ordered.sort_custom(func(a: int, b: int) -> bool:
		return run.graph.column_of(a) < run.graph.column_of(b)
	)
	return PackedInt32Array(ordered)


func _on_continue_button_pressed() -> void:
	if not _is_drawing and not _continue_button.is_taking_back():
		continued.emit()


# Steam reported a name late: the last vote or draw again, with the same run and seats.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _last_shown.is_valid():
		_last_shown.call()


## Node [param node_id] of [param graph] as the map names it: "Floor 3 · Camp".
static func node_text(graph: CampaignGraph, node_id: int) -> String:
	if graph == null or not graph.has_node_id(node_id):
		return "?"
	var type_name: String = CampaignMapView.TYPE_NAMES.get(graph.type_of(node_id), "?")
	return "Floor %d · %s" % [graph.floor_of(node_id), type_name]


## How many votes each stop counts in [param votes] (seat to node): each seat's own, and once the
## host ([constant CampaignData.HOST_SEAT]) has voted, every seat of [param run] with no vote for
## the host's stop, as the draw counts them. A stop with no votes is left out.
static func shares(run: CampaignRunState, votes: Dictionary[int, int]) -> Dictionary[int, int]:
	var counts: Dictionary[int, int] = {}
	for seat: int in votes:
		counts[votes[seat]] = counts.get(votes[seat], 0) + 1
	if not votes.has(CampaignData.HOST_SEAT):
		return counts
	var host_stop: int = votes[CampaignData.HOST_SEAT]
	for seat: int in run.seat_numbers():
		if not votes.has(seat):
			counts[host_stop] = counts.get(host_stop, 0) + 1
	return counts
