# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     route_vote_command.gd
# Author:
# Created:  November 22, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name RouteVoteCommand
extends CampaignCommand
## In co-op, the seat votes for a node on the next floor, replacing its own earlier vote, recording
## [constant CampaignFact.Kind.ROUTE_VOTED]. A vote never draws: the host's [RouteDrawCommand] does,
## once every seat is Ready at the map's ready gate.
##
## A vote is valid for any node [ChooseNodeCommand] accepts
## ([method ChooseNodeCommand.route_problem]); with one seat there is no vote, and
## [ChooseNodeCommand] chooses. A Ready seat's vote is locked ([member locked_seats]) until it takes
## Ready back; a vote is never withdrawn. Votes stay in [member CampaignRunState.route_votes] after
## the draw, so the tally still shows, until the next floor's first vote; saved in
## [code]campaign_map[/code], so a quit mid-vote keeps them. Built by [method for_session].
##
## @tutorial(Campaign and run flow, Co-op): docs/design/campaign-run.md

## Its name on the wire ([method CampaignCommand.get_wire_type]): the node travels; the draw
## stream and the locked seats are the host's.
const WIRE_TYPE: String = "route_vote"

## The node voted for, by its [CampaignGraph] id.
var node_id: int = CampaignGraph.NO_NODE

## The next floor's shared [code]ROUTE_DRAW[/code] stream. A vote draws nothing from it; it is
## required so a vote is only taken where a draw could follow.
var draw_stream: RngStream = null

## The seats Ready at the map's ready gate as the vote arrives, whose votes are locked. The host's
## to fill from its gate, never on the wire. [b]Empty:[/b] no seat is Ready.
var locked_seats: PackedInt32Array = []


func _init(sender: int = -1, node: int = CampaignGraph.NO_NODE) -> void:
	seat = sender
	node_id = node


func get_label() -> String:
	return "vote for node %d" % [node_id]


func validate(run: CampaignRunState) -> String:
	if run.seats.size() < 2:
		return "a route with one seat needs no vote"
	if locked_seats.has(seat):
		return "seat %d is Ready; take Ready back to change its vote" % [seat]
	var problem: String = ChooseNodeCommand.route_problem(run, node_id)
	if not problem.is_empty():
		return problem
	if draw_stream == null:
		return "no route draw stream to draw from"
	return ""


func resolve(run: CampaignRunState) -> void:
	run.route_votes = run.open_route_votes()
	run.route_votes[seat] = node_id
	var voted: CampaignFact = CampaignFact.new(CampaignFact.Kind.ROUTE_VOTED, seat)
	voted.amount = node_id
	run.record(voted)


func get_wire_type() -> String:
	return WIRE_TYPE


func _wire_fields() -> Array:
	return [node_id]


func _read_wire_fields(values: Array) -> bool:
	if values.size() != 1:
		return false
	var node: Variant = _wire_at_least(values[0], CampaignGraph.NO_NODE)
	if node == null:
		return false
	node_id = node
	return true


## The vote of seat [param sender] for node [param node] on the floor after [param session]'s
## run, with that floor's [code]ROUTE_DRAW[/code] stream, the votes of [param locked] locked.
## Null, reported, with no run.
static func for_session(
		session: CampaignSession,
		sender: int,
		node: int,
		locked: PackedInt32Array = PackedInt32Array(),
) -> RouteVoteCommand:
	if session == null or session.run == null:
		push_error("RouteVoteCommand: no run to vote in")
		return null
	var command: RouteVoteCommand = RouteVoteCommand.new(sender, node)
	command.draw_stream = RouteVoteCommand.draw_stream_of(session)
	command.locked_seats = locked.duplicate()
	return command


## The shared [code]ROUTE_DRAW[/code] stream of the floor after [param session]'s run, which every
## draw of that floor takes. [param session] must have a run.
static func draw_stream_of(session: CampaignSession) -> RngStream:
	return session.rng.stream(RngKey.new(
			RngKey.RngPurpose.ROUTE_DRAW, session.run.floor_number + 1
	))


## Why [param seat] can't be Ready on [param run]'s co-op map now; empty when it can. The host
## needs a vote of its own, since a seat Ready with none follows it ([RouteDrawCommand]); any
## other seat may be Ready without one. Empty in solo.
static func ready_problem(run: CampaignRunState, seat: int) -> String:
	if run == null or run.seats.size() < 2 or seat != CampaignData.HOST_SEAT:
		return ""
	if not run.open_route_votes().has(seat):
		return "the host votes before it is Ready"
	return ""


## The open votes for each of [param run]'s next nodes ([method CampaignRunState.next_nodes]), in
## the same order. Only the run's own seats count.
static func tally(run: CampaignRunState) -> PackedInt32Array:
	var next: PackedInt32Array = run.next_nodes()
	var votes: Dictionary[int, int] = run.open_route_votes()
	var counts: PackedInt32Array = []
	counts.resize(next.size())
	for seat_number: int in run.seat_numbers():
		if not votes.has(seat_number):
			continue
		var index: int = next.find(votes[seat_number])
		if index >= 0:
			counts[index] += 1
	return counts


## The node [param run]'s open votes draw among its next nodes, from [param stream] with one
## weighted roll: each node's chance is its share of the votes, so 2 votes against 1 is a 2-in-3
## chance. [constant CampaignGraph.NO_NODE], reported and without drawing, with no vote.
static func draw(run: CampaignRunState, stream: RngStream) -> int:
	var picked: int = stream.pick_weighted(RouteVoteCommand.tally(run))
	return run.next_nodes()[picked] if picked >= 0 else CampaignGraph.NO_NODE
