# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     route_draw_command.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name RouteDrawCommand
extends CampaignCommand
## In co-op, the host draws the team's node from the open route votes and enters it, as
## [ChooseNodeCommand] does: every seat with no vote first takes the host's
## ([constant CampaignFact.Kind.ROUTE_VOTED] for it), then one weighted roll of the next floor's
## [code]ROUTE_DRAW[/code] stream ([method RouteVoteCommand.draw]) picks the node, recording
## [constant CampaignFact.Kind.NODE_CHOSEN] for no seat.
##
## The host's map screen sends it once every seat is Ready at the map's ready gate; the rules don't
## see the gate. Only the host's seat may draw, and only with a vote of its own
## ([method RouteVoteCommand.ready_problem]). The same votes draw the same node from the same
## stream position as a vote that completed the set once did. Built by [method for_session].
##
## @tutorial(Campaign and run flow, Co-op): docs/design/campaign-run.md

## Its name on the wire ([method CampaignCommand.get_wire_type]): nothing but the sender travels.
## A client's is refused, as its seat isn't the host's.
const WIRE_TYPE: String = "route_draw"

## The next floor's shared [code]ROUTE_DRAW[/code] stream, drawn from once.
var draw_stream: RngStream = null


func _init(sender: int = CampaignData.HOST_SEAT) -> void:
	seat = sender


func get_label() -> String:
	return "draw the route"


func validate(run: CampaignRunState) -> String:
	if run.seats.size() < 2:
		return "a route with one seat needs no vote"
	if seat != CampaignData.HOST_SEAT:
		return "only the host draws the route"
	var problem: String = RouteVoteCommand.ready_problem(run, seat)
	if not problem.is_empty():
		return problem
	problem = ChooseNodeCommand.route_problem(run, run.open_route_votes()[seat])
	if not problem.is_empty():
		return problem
	if draw_stream == null:
		return "no route draw stream to draw from"
	return ""


func resolve(run: CampaignRunState) -> void:
	run.route_votes = run.open_route_votes()
	var hosts: int = run.route_votes[seat]
	for seat_number: int in run.seat_numbers():
		if run.route_votes.has(seat_number):
			continue
		run.route_votes[seat_number] = hosts
		var followed: CampaignFact = CampaignFact.new(CampaignFact.Kind.ROUTE_VOTED, seat_number)
		followed.amount = hosts
		run.record(followed)
	var drawn: int = RouteVoteCommand.draw(run, draw_stream)
	if drawn == CampaignGraph.NO_NODE:
		return
	run.enter_node(drawn)
	var chosen: CampaignFact = CampaignFact.new(CampaignFact.Kind.NODE_CHOSEN)
	chosen.amount = drawn
	run.record(chosen)


func get_wire_type() -> String:
	return WIRE_TYPE


## The host's draw on [param session]'s run, with the next floor's [code]ROUTE_DRAW[/code]
## stream. Null, reported, with no run.
static func for_session(session: CampaignSession) -> RouteDrawCommand:
	if session == null or session.run == null:
		push_error("RouteDrawCommand: no run to draw the route in")
		return null
	var command: RouteDrawCommand = RouteDrawCommand.new()
	command.draw_stream = RouteVoteCommand.draw_stream_of(session)
	return command


## The seats whose votes [param batch] recorded as the host's at its draw: each
## [constant CampaignFact.Kind.ROUTE_VOTED] in the batch that holds the draw's
## [constant CampaignFact.Kind.NODE_CHOSEN] for no seat. Empty for any other batch.
static func followers_in(batch: CampaignBatch) -> PackedInt32Array:
	var seats: PackedInt32Array = []
	var is_draw: bool = false
	for fact: CampaignFact in batch.facts:
		if fact.kind == CampaignFact.Kind.ROUTE_VOTED:
			seats.append(fact.seat)
		elif fact.kind == CampaignFact.Kind.NODE_CHOSEN and fact.seat == CampaignFact.NO_SEAT:
			is_draw = true
	return seats if is_draw else PackedInt32Array()
