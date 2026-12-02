# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     route_vote_status.gd
# Author:
# Created:  November 23, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name RouteVoteStatus
extends VBoxContainer
## The co-op route vote in the campaign map's side panel. While the vote is open
## ([method show_vote]): how many seats voted and are Ready, a line per seat naming its vote, and
## the seat's Ready, a [ReadyToggle] the map screen sends to the ready gate; a press that takes
## Ready back reports nothing. A Ready seat's vote reads as locked, and one Ready with no vote as
## following the host's. Then, for a moment, the node the votes drew ([method show_draw]), with no
## Ready. Hidden in solo. A Steam name that arrives late redraws the last vote or draw shown.
##
## @tutorial(Campaign and run flow, Co-op): docs/design/campaign-run.md

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions):
#   "ui_accept" -> Enter, Space; pad A [Cross]   (through the GUI, on Ready while the vote is
#                  open: reports continued, or takes Ready back)
#   Mouse: a click on Ready.
# ============================================================

## The player pressed Ready while the vote is open: the screen sends the seat's Ready.
signal continued()

## Ready's least size, so it reads as a button at the side panel's width.[br]
## [b]Units:[/b] base units. [b](0, 0):[/b] as large as its text.
@export var continue_size: Vector2 = Vector2(120.0, 36.0):
	set(value):
		continue_size = value
		if not is_node_ready():
			return
		_continue_button.custom_minimum_size = continue_size

var _is_drawing: bool = false

# The last show_vote or show_draw with its arguments, shown again when Steam reports a name late;
# empty before either.
var _last_shown: Callable = Callable()

@onready var _heading_label: Label = %Heading
@onready var _detail_label: Label = %Detail
@onready var _seats_label: Label = %Seats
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
	var steam: Node = get_node_or_null(^"/root/SteamNetwork")
	if steam != null and steam.is_connected(
			&"member_name_changed", _on_steam_network_member_name_changed
	):
		steam.disconnect(&"member_name_changed", _on_steam_network_member_name_changed)


## Shows [param run]'s open vote for [param viewer]: the count, the rule, every seat's vote, which
## of [param ready_seats] are Ready (their votes locked), and the viewer's Ready; hidden with one
## seat. Ready keeps its pressed state ([method set_ready]).
func show_vote(
		run: CampaignRunState,
		viewer: int,
		ready_seats: PackedInt32Array = PackedInt32Array(),
) -> void:
	_last_shown = show_vote.bind(run, viewer, ready_seats)
	_is_drawing = false
	visible = run != null and run.seats.size() > 1
	_continue_button.visible = visible
	if not visible:
		return
	var votes: Dictionary[int, int] = run.open_route_votes()
	var ready_count: int = 0
	for seat: int in run.seat_numbers():
		if ready_seats.has(seat):
			ready_count += 1
	_heading_label.text = "Team vote"
	_detail_label.text = "%d of %d voted · %d Ready · weighted draw" % [
		votes.size(), run.seats.size(), ready_count,
	]
	_continue_button.is_coop = true
	var lines: PackedStringArray = []
	for seat: int in run.seat_numbers():
		var vote: String = _vote_text(run, votes, seat)
		if ready_seats.has(seat):
			vote += " · Ready, locked" if votes.has(seat) else " · Ready, follows the host's vote"
		lines.append("%s: %s" % [_who(seat, viewer), vote])
	_seats_label.text = "\n".join(lines)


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
	visible = true
	_continue_button.visible = false
	var votes: Dictionary[int, int] = run.route_votes
	var count: int = 0
	for seat: int in votes:
		if votes[seat] == drawn:
			count += 1
	_heading_label.text = "The team drew %s" % [node_text(run.graph, drawn)]
	_detail_label.text = "%d of %d votes were for it. Moving on." % [count, votes.size()]
	var lines: PackedStringArray = []
	for seat: int in run.seat_numbers():
		var vote: String = _vote_text(run, votes, seat)
		if followers.has(seat):
			vote += " (followed the host)"
		lines.append("%s: %s" % [_who(seat, viewer), vote])
	_seats_label.text = "\n".join(lines)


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


## The heading shown, for tests.
func get_heading() -> String:
	return _heading_label.text


## The detail line shown, for tests.
func get_detail() -> String:
	return _detail_label.text


## Each seat's vote as shown, one line each in seat order, for tests.
func get_seat_lines() -> PackedStringArray:
	if _seats_label.text.is_empty():
		return PackedStringArray()
	return _seats_label.text.split("\n")


# A seat's vote as its line shows it: "Floor 3 · Camp", or "hasn't voted".
func _vote_text(run: CampaignRunState, votes: Dictionary[int, int], seat: int) -> String:
	return node_text(run.graph, votes[seat]) if votes.has(seat) else "hasn't voted"


# How a seat's line names it: "You" for the viewer, else its player.
func _who(seat: int, viewer: int) -> String:
	return "You" if seat == viewer else CampaignLink.seat_name(seat)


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
