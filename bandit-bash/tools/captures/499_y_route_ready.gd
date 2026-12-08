# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_y_route_ready.gd
# Author:
# Created:  December 1, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The co-op route vote open until Ready, for the host's seat in a 3-seat run: the host's Ready
## disabled before it votes (focused, so its glyph shows); every vote cast with seat 2 Ready and
## locked and seat 3 Ready with no vote, following the host; then the drawn node's moment after the
## host's Ready, every seat Ready and the follower marked. A seeded session stands in for the solo
## run in CampaignService, as 490's does; votes are staged on it directly, which saves nothing. No
## Steam session runs here, so the Ready seats are set on the elements directly, and the host's
## Ready lets it draw at once; the moment is held long enough to shoot. The solo session then comes back
## and the group ends on its map, as it found it.[br]
## Needs: the map, as the worst-case HUD shots leave it (499_worst_case_hud).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"
const SEAT_COUNT: int = 3
# Ready seats staged for the locked shot: seat 2 with its vote, seat 3 with none.
const STAGED_READY: Array[int] = [1, 2]
# Ready seats staged for the drawn shot: the host's Ready drew the node, and no gate runs here to
# mark its seat, so every seat is shown Ready as the gate would.
const DRAWN_READY: Array[int] = [0, 1, 2]
const NAMES: Dictionary[int, String] = {0: "You", 1: "Player 2", 2: "Player 3"}
# How long the drawn node is held for its shot, longer than the shots take.
# Units: seconds.
const HELD_MOMENT: float = 60.0

var _coop: CampaignSession = null


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the route ready shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	_coop = _new_coop()
	if _coop == null:
		fail("the %d-seat run couldn't be built" % [SEAT_COUNT])
		return true
	node(^"CampaignService").set(&"session", _coop)
	note("route ready shots: a %d-seat run seeded %X stands in for the solo run, for the host" % [
		SEAT_COUNT, RUN_SEED,
	])
	await _shoot()
	_coop.close()
	node(^"CampaignService").set(&"session", solo)
	node(^"CampaignService").call(&"set_local_seat", CampaignData.HOST_SEAT)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return true


func _shoot() -> void:
	var nodes: PackedInt32Array = _coop.run.next_nodes()
	if nodes.size() < 2:
		fail("the %d-seat map's floor 1 has one node" % [SEAT_COUNT])
		return
	_vote(1, nodes[1])
	await goto(SCREEN_MAP, "route_ready_host_unvoted")
	var status: RouteVoteStatus = scene().call(&"get_vote_status")
	var toggle: ReadyToggle = status.get_continue_button() as ReadyToggle
	if not toggle.disabled:
		fail("the host's Ready is enabled before it voted")
	toggle.grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("route_ready_host_disabled")
	var map_view: CampaignMapView = scene().call(&"get_map_view")
	map_view.focus_first_reachable()
	_vote(CampaignData.HOST_SEAT, nodes[0])
	await frames(SETTLE_FRAMES)
	_stage_ready(PackedInt32Array(STAGED_READY))
	await frames(SETTLE_FRAMES)
	await capture("route_ready_locked")
	scene().set(&"draw_moment", HELD_MOMENT)
	toggle.grab_focus()
	toggle.pressed.emit()
	await frames(SETTLE_FRAMES)
	if scene().call(&"is_drawing") != true:
		fail("the host's Ready didn't draw")
	_show_team_ready(PackedInt32Array(DRAWN_READY))
	await frames(SETTLE_FRAMES)
	await capture("route_ready_drawn")


# Shows ready_seats as Ready on the map's votes, the vote status and the team's ready status, as
# the gate's state would on the host.
func _stage_ready(ready_seats: PackedInt32Array) -> void:
	var run: CampaignRunState = _coop.run
	var host: int = CampaignData.HOST_SEAT
	var map_view: CampaignMapView = scene().call(&"get_map_view")
	var status: RouteVoteStatus = scene().call(&"get_vote_status")
	map_view.show_votes(run.open_route_votes(), host, ready_seats)
	status.show_vote(run, host, ready_seats)
	_show_team_ready(ready_seats)


# Shows ready_seats as Ready on the team's ready status, every seat loaded.
func _show_team_ready(ready_seats: PackedInt32Array) -> void:
	var ready_status: TeamReadyStatus = scene().call(&"get_ready_status")
	var loaded: PackedInt32Array = PackedInt32Array(NAMES.keys())
	var no_progress: Dictionary[int, float] = {}
	ready_status.set_state(ready_seats, loaded, no_progress, NAMES)


func _vote(seat: int, node_id: int) -> void:
	_coop.submit(RouteVoteCommand.for_session(_coop, seat, node_id))


# A new run of SEAT_COUNT seats on RUN_SEED, as CampaignService builds one, every starting offer
# put aside so the map opens.
func _new_coop() -> CampaignSession:
	var seats: PackedInt32Array = []
	var factions: Dictionary[int, String] = {}
	for seat: int in SEAT_COUNT:
		seats.append(seat)
		factions[seat] = FACTION
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.MULTIPLAYER, RUN_SEED, seats
	)
	var start: RunStart = RunStart.build(
			load(RULES_PATH) as CampaignMapRules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			EffectCatalog.index(),
			factions,
			made.ids,
			made.starting_offer_streams()
	)
	if start.run == null:
		return null
	made.run = start.run
	for seat: int in seats:
		made.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	return made
