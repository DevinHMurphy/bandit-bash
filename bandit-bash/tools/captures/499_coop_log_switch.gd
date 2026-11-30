# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_coop_log_switch.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The event log across co-op view switches, after 499_coop_log_start: a 2-seat battle on a
## seeded co-op session standing in for the solo run in CampaignService, begun on the session
## itself, which saves nothing, some of each seat's units waiting on its own map, so the two logs
## differ.
## The view goes to the teammate's map and back, the Movement filter is turned off on the host's
## map, and the view goes over and back again: one shot of each map's log, the filter off on both
## (the filters are the log's, not a map's). The solo session comes back after, so the next group
## starts on the map as 499_coop_log_start left it.[br]
## Needs: the map, as 499_coop_log_start leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# A hold longer than the group, so no staged battle ends and saves.
const LONG_HOLD: float = 600.0

const MOVEMENT: EventLogWriter.Group = EventLogWriter.Group.MOVEMENT
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const WAIT: UnitTurnCommand.Action = UnitTurnCommand.Action.WAIT

# Units each seat waits on its own map: fewer than its army, so its player phase goes on and no
# enemy phase plays during the shots. The armies and maps are alike, so the teammate waits fewer,
# from the back of its army, and the two logs read differently.
const OWN_WAITS: int = 3
const MATE_WAITS: int = 2


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the co-op log switch shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	note("co-op log switch shots: a seeded co-op run %X, its battle begun unsaved" % [RUN_SEED])
	await _switch_shots()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# Each seat waits some units on its own map; the view goes over and back, the Movement filter goes
# off on the host's map, and the view goes over (a shot) and back (a shot).
func _switch_shots() -> void:
	var coop: CampaignSession = await _open_battle()
	if coop == null:
		return
	var screen: Node = scene()
	var hud: BattleHud = screen.call(&"get_hud") as BattleHud
	var own: CombatSession = coop.encounter.session_of_seat(0)
	var mate: CombatSession = coop.encounter.session_of_seat(1)
	_wait_some(coop.encounter, own, 0, OWN_WAITS, false)
	_wait_some(coop.encounter, mate, 1, MATE_WAITS, true)
	settle(battle_view())
	await frames(SETTLE_FRAMES)
	var event_log: EventLog = hud.get_event_log()
	var own_texts: PackedStringArray = event_log.get_texts()
	await _view(screen, mate)
	await _view(screen, own)
	event_log.get_filter_row().set_group_shown(MOVEMENT, false)
	await frames(SETTLE_FRAMES)
	await _view(screen, mate)
	if event_log.get_texts() == own_texts:
		note("coop_log_switch_mate: the teammate's map shows the host's log")
	if event_log.get_filter_row().is_group_shown(MOVEMENT):
		note("coop_log_switch_mate: the Movement filter didn't carry to the teammate's map")
	await capture("coop_log_switch_mate")
	await _view(screen, own)
	if event_log.get_texts() != own_texts:
		note("coop_log_switch_own: the host's log changed across the switches")
	await capture("coop_log_switch_own")
	event_log.get_filter_row().set_group_shown(MOVEMENT, true)
	coop.close()


# Views map on the screen and lets the board and the log settle.
func _view(screen: Node, map: CombatSession) -> void:
	if not screen.call(&"view_map", map.session_id):
		note("the view didn't move to map %d" % [map.session_id])
	settle(battle_view())
	await frames(SETTLE_FRAMES)


# Waits count units of seat's that can act on map, from the back of the army when is_reversed,
# resolving each at once.
func _wait_some(
		battle: CombatEncounter, map: CombatSession, seat: int, count: int, is_reversed: bool
) -> void:
	var units: PackedStringArray = map.state.units_of(PLAYER)
	if is_reversed:
		units.reverse()
	var waited: int = 0
	for unit_id: String in units:
		if waited == count:
			return
		if map.state.seat_of(unit_id) != seat or not TurnInputModel.can_act(map, unit_id):
			continue
		battle.submit(UnitTurnCommand.new(seat, unit_id, WAIT), map.session_id)
		battle.resolve_queued()
		waited += 1


# A new 2-seat run inside its first Standard combat, its battle begun unsaved with no opening
# swap, shown on the gameplay screen for the host with its end hold lengthened; null, failing,
# when any step can't be done.
func _open_battle() -> CampaignSession:
	var coop: CampaignSession = _new_coop()
	if coop == null:
		fail("a 2-seat run couldn't be built")
		return null
	if not _enter_standard(coop.run):
		fail("the 2-seat run couldn't reach a Standard combat")
		coop.close()
		return null
	var request: CampaignSession.BattleRequest = coop.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		fail("the 2-seat battle has no request")
		coop.close()
		return null
	for seat: int in coop.seats:
		request.opening_swap[seat] = false
	if coop.begin_battle(request) == null:
		fail("the 2-seat battle couldn't begin")
		coop.close()
		return null
	node(^"CampaignService").set(&"session", coop)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var screen: Node = scene()
	if screen == null or not screen.has_method(&"get_coop"):
		fail("the 2-seat battle's screen didn't open")
		coop.close()
		return null
	screen.set(&"end_banner_time", LONG_HOLD)
	(screen.call(&"get_coop") as CoopBattle).send_offer_delay = 0.0
	settle(battle_view())
	await frames(SETTLE_FRAMES)
	return coop


# A new 2-seat run on RUN_SEED, as CampaignService builds one, with no starting offer left open.
func _new_coop() -> CampaignSession:
	var seats: PackedInt32Array = [0, 1]
	var factions: Dictionary[int, String] = {0: FACTION, 1: FACTION}
	var made: CampaignSession = CampaignSession.new(CampaignData.Mode.MULTIPLAYER, RUN_SEED, seats)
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
	for seat: int in made.seats:
		made.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	return made


# Puts run inside the first Standard combat reached from floor 1, breadth first, as choosing each
# node on the way would. False when the map has none.
func _enter_standard(run: CampaignRunState) -> bool:
	var routes: Array[PackedInt32Array] = []
	for start: int in run.graph.nodes_on_floor(1):
		routes.append(PackedInt32Array([start]))
	while not routes.is_empty():
		var route: PackedInt32Array = routes.pop_front()
		var last: int = route[route.size() - 1]
		if run.graph.type_of(last) == CampaignGraph.NodeType.STANDARD:
			run.visited = route
			run.floor_number = route.size()
			run.node = last
			run.flow.stage = RunFlow.Stage.NODE
			return true
		for child: int in run.graph.children_of(last):
			var longer: PackedInt32Array = route.duplicate()
			longer.append(child)
			routes.append(longer)
	return false
