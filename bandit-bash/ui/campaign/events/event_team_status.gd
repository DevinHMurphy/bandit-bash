# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     event_team_status.gd
# Author:
# Created:  November 19, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name EventTeamStatus
extends VBoxContainer
## Each teammate's part in the event open at a co-op node, a [VoteSeatRow] per seat in seat order
## (its colour, its name, its part): in an event each seat chooses alone, what they chose or that
## they are still choosing; in a team vote, its vote while the vote is open, then whether they
## have taken the drawn option for their own army yet. Three or more rows sit in
## [member wide_columns] columns. The node is left only once every seat has chosen. Hidden in solo
## and with no event. A Steam name that arrives late redraws the rows. Reading only; takes no input.
##
## @tutorial(Co-op combat plan, Screens): docs/plans/2026-11-20-coop-combat.md

const ROW_SCENE: PackedScene = preload("res://ui/campaign/vote_seat_row.tscn")

## The columns the rows sit in once there are three or more, as the four-seat boards set them.
## [br][b]1:[/b] always one column.
@export_range(1, 3, 1) var wide_columns: int = 2

# The view last shown, shown again when Steam reports a name late; null before the first.
var _view: EventView = null

@onready var _rows: GridContainer = %Rows


# Follows late Steam names while in the tree, so a status taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	visible = false


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## Shows each teammate of [param view]'s seat, or hides as the class doc says.
func show_team(view: EventView) -> void:
	_view = view
	var teammates: PackedInt32Array = teammates_of(view)
	visible = view.is_open() and not teammates.is_empty()
	var phrases: PackedStringArray = []
	if visible:
		for seat: int in teammates:
			phrases.append(choice_phrase(view, seat))
	show_seat_rows(_rows, teammates, phrases, wide_columns)


## Every line shown, in seat order, as sentences ([method choice_text]), for tests.
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	if _view == null or not visible:
		return lines
	for seat: int in teammates_of(_view):
		lines.append(choice_text(_view, seat))
	return lines


# Steam reported a name late: the last view again.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _view != null:
		show_team(_view)


## Fills [param rows] with a [VoteSeatRow] per seat of [param seats] showing its name and the
## phrase at the same index of [param phrases]; [param wide_columns] columns from three rows.
static func show_seat_rows(
		rows: GridContainer,
		seats: PackedInt32Array,
		phrases: PackedStringArray,
		wide_columns: int
) -> void:
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	rows.columns = wide_columns if seats.size() >= 3 else 1
	for i: int in mini(seats.size(), phrases.size()):
		var row: VoteSeatRow = ROW_SCENE.instantiate()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_child(row)
		row.show_line(CampaignLink.seat_name(seats[i]), phrases[i], seats[i])


## Every seat of [param view]'s event but its own, ascending; empty with no event open.
static func teammates_of(view: EventView) -> PackedInt32Array:
	var others: PackedInt32Array = []
	for seat: int in view.choices:
		if seat != view.seat:  # ASSUMPTION: (P24 247)
			others.append(seat)
	others.sort()
	return others


## Seat [param seat]'s part in [param view] as one line: "Player 2 chose Drink Deep." or "Player 2
## is still choosing."; in a team vote "Player 2 took Intimidate." or "Player 2 hasn't taken
## Intimidate yet.", and before the draw its vote ([method EventVoteStatus.vote_text]).
static func choice_text(view: EventView, seat: int) -> String:
	return "%s %s." % [CampaignLink.seat_name(seat), choice_phrase(view, seat)]


## [method choice_text] without the seat's name or the full stop, as its row shows it beside the
## name: "chose Drink Deep", "is still choosing".
static func choice_phrase(view: EventView, seat: int) -> String:
	if view.is_vote_needed():
		return EventVoteStatus.vote_phrase(view, seat)
	var chosen: int = view.choices.get(seat, EventRunState.NO_OPTION)
	if view.is_team_vote and view.drawn >= 0 and view.drawn < view.options.size():
		var drawn_title: String = view.options[view.drawn].option.title
		if chosen == EventRunState.NO_OPTION:
			return "hasn't taken %s yet" % [drawn_title]
		return "took %s" % [drawn_title]
	if chosen < 0 or chosen >= view.options.size():
		return "is still choosing"
	return "chose %s" % [view.options[chosen].option.title]
