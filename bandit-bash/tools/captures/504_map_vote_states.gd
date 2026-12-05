# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     504_map_vote_states.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The co-op map's vote states and the quiet road, in the screen host: on a 4-seat run seeded
## RUN_SEED standing in for the run in CampaignService (as 490's does; nothing is saved), the host
## not yet voted while two teammates have ("Ready (vote first)"), the shares once the host votes,
## the Team panel opened by Tab, and the draw with a follower's line, its moment held; then the
## quiet road in co-op and solo, each an Unknown entered on a run built in memory. Last, the solo
## pause menu with no run (the run has ended by now): Quit to Menu and "No run in progress.". The
## run comes back after, on its map.[br]
## The other pause variants need a live run, so 494_coop_pause_menu shoots them.[br]
## Needs: the map, as 503_key_recruit_pick leaves it.

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"
const SCREEN_PLACEHOLDER: int = 11

# Long enough that the draw's moment outlasts its shot.
const HELD_DRAW: float = 60.0

var _session: CampaignSession = null


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the map vote shots need the map (screen %d)" % [router_screen()])
		return true
	var kept: CampaignSession = campaign()
	await _vote_states()
	await _quiet_road(4, "quiet_road_coop4")
	await _quiet_road(1, "quiet_road_solo")
	_use(kept)
	await goto(SCREEN_MAP, "map_after_vote_states")
	var menu: PauseMenu = scene().get_node_or_null(^"PauseMenu") as PauseMenu
	if menu != null:
		menu.open_as(PauseMenu.Role.SOLO)
		await frames(SETTLE_FRAMES)
		await capture("pause_no_run")
		menu.close()
		await frames(SETTLE_FRAMES)
	return true


# The 4-seat vote: the host unvoted, then voted, the Team panel, then the draw.
func _vote_states() -> void:
	_use(_new_run(4))
	if _session == null:
		fail("the 4-seat run couldn't be built")
		return
	var nodes: PackedInt32Array = _session.run.next_nodes()
	if nodes.size() < 2:
		fail("the 4-seat map's floor 1 has one node")
		return
	_vote(1, nodes[1])
	_vote(2, nodes[0])
	note("map vote shots: a 4-seat run seeded %X stands in for the run, for the host" % [RUN_SEED])
	await goto(SCREEN_MAP, "coop4_vote_host_unvoted")
	_vote(CampaignData.HOST_SEAT, nodes[0])
	await frames(SETTLE_FRAMES)
	await capture("coop4_vote_host_voted")
	_press_key(KEY_TAB)
	await frames(SETTLE_FRAMES)
	var team: TeamPanel = scene().call(&"get_team_panel")
	if not team.visible:
		fail("Tab didn't open the Team panel")
	await capture("coop4_team_panel")
	team.close()
	scene().set(&"draw_moment", HELD_DRAW)
	var status: RouteVoteStatus = scene().call(&"get_vote_status")
	status.get_continue_button().pressed.emit()
	await frames(SETTLE_FRAMES)
	if scene().call(&"is_drawing") != true:
		fail("the host's draw didn't show")
	await capture("coop4_draw_followed")
	_session.close()


# The quiet road on a run of count seats built in memory, inside its first Unknown.
func _quiet_road(count: int, shot_name: String) -> void:
	_use(_new_run(count))
	if _session == null or not Fixture.enter(_session.run, CampaignGraph.NodeType.UNKNOWN):
		fail("no Unknown to stage the quiet road on (%d seats)" % [count])
		return
	note("%s: a %d-seat run built in memory, inside its first Unknown" % [shot_name, count])
	await goto(SCREEN_PLACEHOLDER, shot_name)
	if router_screen() != SCREEN_PLACEHOLDER:
		fail("the staged Unknown didn't show the quiet road (screen %d)" % [router_screen()])
	_session.close()


# Puts session in CampaignService for the host's seat.
func _use(session: CampaignSession) -> void:
	_session = session
	node(^"CampaignService").set(&"session", session)
	node(^"CampaignService").call(&"set_local_seat", CampaignData.HOST_SEAT)


# Stages seat's vote for node_id on the session, as its own command would resolve.
func _vote(seat: int, node_id: int) -> void:
	_session.submit(RouteVoteCommand.for_session(_session, seat, node_id))


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		tree.root.push_input(event, true)


# A new run of count seats on RUN_SEED, as CampaignService builds one, every starting offer put
# aside so the map opens; solo for one seat.
func _new_run(count: int) -> CampaignSession:
	var seats: PackedInt32Array = []
	var factions: Dictionary[int, String] = {}
	for seat: int in count:
		seats.append(seat)
		factions[seat] = FACTION
	var mode: CampaignData.Mode = (
			CampaignData.Mode.MULTIPLAYER if count > 1 else CampaignData.Mode.SOLO
	)
	var made: CampaignSession = CampaignSession.new(mode, RUN_SEED, seats)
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
