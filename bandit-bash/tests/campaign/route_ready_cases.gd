# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     route_ready_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## Co-op route votes open until Ready, on the campaign layer ([RouteVoteCommand],
## [RouteDrawCommand]), on real runs from the real map rules: a vote changes freely before Ready;
## a Ready seat's vote is refused and nothing changes; taken back, it changes again; a seat with
## no vote follows the host's at the draw (a ROUTE_VOTED of its own, then the same node as had it
## voted so); the host's Ready and draw need a vote; only the host draws, and never in solo; a
## removal mid-vote leaves the tally; a quit mid-vote keeps the votes and saves no Ready.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "campaign"

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const RUN_SEED: int = 0x0C08
# Seeds a following seat's draw is compared over, each against a run where it voted so.
const FOLLOW_SEEDS: Array[int] = [0x0C08, 0x0C09, 0x0C0A, 0x0C0B, 0x0C0C, 0x0C0D, 0x0C0E, 0x0C0F]

var _report: Callable


func _init(check: Callable) -> void:
	_report = check


func run() -> void:
	_test_vote_changed_before_ready()
	_test_vote_locked_while_ready()
	_test_ready_taken_back()
	_test_follows_host()
	_test_host_needs_vote()
	_test_only_host_draws()
	_test_removed_mid_vote()
	_test_resume_mid_vote()


# A seat not Ready votes, then votes again: the second replaces the first, and neither draws.
func _test_vote_changed_before_ready() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED, 2)
	var next: PackedInt32Array = made.run.next_nodes()
	var first: CampaignBatch = made.submit(RouteVoteCommand.for_session(made, 1, next[0]))
	var again: CampaignBatch = made.submit(
			RouteVoteCommand.for_session(made, 1, next[next.size() - 1])
	)
	_check("ready: a vote changes before its seat is Ready, and no vote draws", (
			not first.is_rejected()
			and not again.is_rejected()
			and made.run.open_route_votes().size() == 1
			and _vote_of(made.run.open_route_votes(), 1) == next[next.size() - 1]
			and made.run.is_on_map()
	), "%s / %s" % [first.rejected_reason, again.rejected_reason])
	made.close()


# Seat 1 is Ready (locked): its vote is refused with a reason, records nothing and keeps its vote;
# another seat's vote still goes.
func _test_vote_locked_while_ready() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED, 3)
	var next: PackedInt32Array = made.run.next_nodes()
	made.submit(RouteVoteCommand.for_session(made, 1, next[0]))
	var facts: int = made.run.fact_log.size()
	var locked: PackedInt32Array = [1]
	var refused: CampaignBatch = made.submit(
			RouteVoteCommand.for_session(made, 1, next[next.size() - 1], locked)
	)
	var refused_facts: int = made.run.fact_log.size()
	var other: CampaignBatch = made.submit(
			RouteVoteCommand.for_session(made, 2, next[next.size() - 1], locked)
	)
	_check("ready: a Ready seat's vote is refused, and changes nothing", (
			refused.is_rejected()
			and refused.rejected_reason == "seat 1 is Ready; take Ready back to change its vote"
			and refused_facts == facts
			and _vote_of(made.run.open_route_votes(), 1) == next[0]
	), refused.rejected_reason)
	_check("ready: a seat not Ready still votes while another is Ready", (
			not other.is_rejected()
			and _vote_of(made.run.open_route_votes(), 2) == next[next.size() - 1]
	), other.rejected_reason)
	made.close()


# Seat 1 is Ready, then takes it back: the same vote that was refused now goes.
func _test_ready_taken_back() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED, 2)
	var next: PackedInt32Array = made.run.next_nodes()
	made.submit(RouteVoteCommand.for_session(made, 1, next[0]))
	var locked: CampaignBatch = made.submit(
			RouteVoteCommand.for_session(made, 1, next[next.size() - 1], PackedInt32Array([1]))
	)
	var unlocked: CampaignBatch = made.submit(
			RouteVoteCommand.for_session(made, 1, next[next.size() - 1])
	)
	_check("ready: once Ready is taken back, the vote changes", (
			locked.is_rejected()
			and not unlocked.is_rejected()
			and _vote_of(made.run.open_route_votes(), 1) == next[next.size() - 1]
	), unlocked.rejected_reason)
	made.close()


# Three seats: the host and seat 1 vote for different nodes, seat 2 is Ready with none. The draw
# records seat 2's vote as the host's node first, and over every seed takes the node the same
# votes draw when seat 2 voted for the host's node itself.
func _test_follows_host() -> void:
	var recorded: bool = true
	var same: bool = true
	var detail: String = ""
	for run_seed: int in FOLLOW_SEEDS:
		var followed: CampaignSession = Fixture.session(run_seed, 3)
		var voted: CampaignSession = Fixture.session(run_seed, 3)
		var next: PackedInt32Array = followed.run.next_nodes()
		var hosts: int = next[0]
		var other: int = next[next.size() - 1]
		for made: CampaignSession in [followed, voted]:
			made.submit(RouteVoteCommand.for_session(made, CampaignData.HOST_SEAT, hosts))
			made.submit(RouteVoteCommand.for_session(made, 1, other))
		voted.submit(RouteVoteCommand.for_session(voted, 2, hosts))
		var drawn: CampaignBatch = followed.submit(RouteDrawCommand.for_session(followed))
		voted.submit(RouteDrawCommand.for_session(voted))
		recorded = recorded and (
				Fixture.kinds(drawn) == [
					CampaignFact.Kind.ROUTE_VOTED, CampaignFact.Kind.NODE_CHOSEN,
				]
				and drawn.facts[0].seat == 2
				and drawn.facts[0].amount == hosts
				and _vote_of(followed.run.route_votes, 2) == hosts
				and RouteDrawCommand.followers_in(drawn) == PackedInt32Array([2])
		)
		same = same and followed.run.node == voted.run.node and followed.run.node >= 0
		detail += "%d: %d/%d " % [run_seed, followed.run.node, voted.run.node]
		followed.close()
		voted.close()
	_check("ready: a seat Ready with no vote takes the host's node at the draw", recorded, detail)
	_check("ready: a follower draws the node it would have voting for the host's", same, detail)


# The host can't be Ready, nor draw, without a vote; a teammate can be Ready without one; solo
# has no rule.
func _test_host_needs_vote() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED, 2)
	var run: CampaignRunState = made.run
	var next: PackedInt32Array = run.next_nodes()
	made.submit(RouteVoteCommand.for_session(made, 1, next[0]))
	var host_before: String = RouteVoteCommand.ready_problem(run, CampaignData.HOST_SEAT)
	var teammate: String = RouteVoteCommand.ready_problem(run, 1)
	var facts: int = run.fact_log.size()
	var early: CampaignBatch = made.submit(RouteDrawCommand.for_session(made))
	var early_facts: int = run.fact_log.size()
	made.submit(RouteVoteCommand.for_session(made, CampaignData.HOST_SEAT, next[0]))
	var host_after: String = RouteVoteCommand.ready_problem(run, CampaignData.HOST_SEAT)
	var solo: CampaignSession = Fixture.session(RUN_SEED)
	_check("ready: the host's Ready and draw are refused until it votes", (
			host_before == "the host votes before it is Ready"
			and early.rejected_reason == host_before
			and early_facts == facts
			and run.is_on_map()
	), "%s / %s" % [host_before, early.rejected_reason])
	_check("ready: a teammate may be Ready unvoted; a host that voted may; solo has no rule", (
			teammate.is_empty()
			and host_after.is_empty()
			and RouteVoteCommand.ready_problem(solo.run, CampaignData.HOST_SEAT).is_empty()
	), "%s / %s" % [teammate, host_after])
	made.close()
	solo.close()


# A client's draw over the wire is refused, as its seat isn't the host's, and so is a solo run's;
# the host's fills and draws.
func _test_only_host_draws() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED, 2)
	var next: PackedInt32Array = made.run.next_nodes()
	made.submit(RouteVoteCommand.for_session(made, CampaignData.HOST_SEAT, next[0]))
	var wire: Array = RouteDrawCommand.new(1).to_wire()
	var parsed: Variant = JSON.parse_string(JSON.stringify(wire))
	var back: CampaignCommand = (
			CampaignCommand.from_wire(parsed as Array) if parsed is Array else null
	)
	var filled: CampaignCommand = HostFill.complete(back, made)
	var refused: CampaignBatch = made.submit(filled) if filled != null else null
	var solo: CampaignSession = Fixture.session(RUN_SEED)
	var alone: CampaignBatch = solo.submit(RouteDrawCommand.for_session(solo))
	_check("ready: only the host draws; a client's draw and a solo draw are refused", (
			wire == [RouteDrawCommand.WIRE_TYPE, 1, 0]
			and filled is RouteDrawCommand
			and (filled as RouteDrawCommand).draw_stream != null
			and refused != null
			and refused.rejected_reason == "only the host draws the route"
			and made.run.is_on_map()
			and alone.rejected_reason == "a route with one seat needs no vote"
	), "%s / %s" % [refused.rejected_reason if refused != null else "no batch", wire])
	made.close()
	solo.close()


# The host removes a dropped seat that voted: its vote leaves the tally and nothing is drawn, so
# the host's draw then picks among the votes left.
func _test_removed_mid_vote() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED, 3)
	var next: PackedInt32Array = made.run.next_nodes()
	made.submit(RouteVoteCommand.for_session(made, CampaignData.HOST_SEAT, next[0]))
	made.submit(RouteVoteCommand.for_session(made, 1, next[0]))
	made.submit(RouteVoteCommand.for_session(made, 2, next[next.size() - 1]))
	var removed: CampaignBatch = made.forfeit_seat(2, true)
	var tally: PackedInt32Array = RouteVoteCommand.tally(made.run)
	var drawn: CampaignBatch = made.submit(RouteDrawCommand.for_session(made))
	_check("ready: a removal mid-vote takes the seat's vote out and draws nothing", (
			Fixture.kinds(removed) == [CampaignFact.Kind.SEAT_FORFEITED]
			and removed.facts[0].amount == 1
			and tally[0] == 2
			and (next.size() == 1 or tally[tally.size() - 1] == 0)
	), "tally %s" % [tally])
	_check("ready: after a removal the host's draw takes the node the seats left voted for", (
			Fixture.kinds(drawn) == [CampaignFact.Kind.NODE_CHOSEN]
			and made.run.node == next[0]
	), drawn.rejected_reason)
	made.close()


# Every seat votes and the run goes through JSON as a quit and Continue: the votes come back and
# the run is still on the map with nothing drawn (Ready lives at the gate, outside the run, so a
# resumed gate starts with nobody Ready); the draw then takes the same node as the run that
# never quit.
func _test_resume_mid_vote() -> void:
	var made: CampaignSession = Fixture.session(RUN_SEED, 2)
	var next: PackedInt32Array = made.run.next_nodes()
	made.submit(RouteVoteCommand.for_session(made, CampaignData.HOST_SEAT, next[0]))
	made.submit(RouteVoteCommand.for_session(made, 1, next[next.size() - 1]))
	var copied: CampaignRunState = Fixture.through_json(made.run)
	var resumed: CampaignSession = CampaignSession.new(
			CampaignData.Mode.MULTIPLAYER, RUN_SEED, made.run.seat_numbers()
	)
	resumed.run = copied
	var kept: bool = (
			copied != null and copied.route_votes == made.run.route_votes and copied.is_on_map()
	)
	made.submit(RouteDrawCommand.for_session(made))
	var after: CampaignBatch = null
	if kept:
		after = resumed.submit(RouteDrawCommand.for_session(resumed))
	_check("ready: a quit mid-vote keeps every vote, and the draw takes the same node", (
			kept
			and after != null
			and not after.is_rejected()
			and copied.node == made.run.node
	), "%s / %s" % [made.run.route_votes, copied.route_votes if copied != null else null])
	made.close()
	resumed.close()


# seat's vote in votes; -1 with none.
func _vote_of(votes: Dictionary[int, int], seat: int) -> int:
	return votes[seat] if votes.has(seat) else -1


func _check(case_name: String, passed: bool, detail: String = "") -> void:
	_report.call(case_name, passed, detail)
