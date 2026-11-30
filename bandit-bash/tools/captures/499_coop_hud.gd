# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_coop_hud.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The co-op battle HUD's follow-ups, each on a seeded co-op session standing in for the solo run
## in CampaignService, begun on the session itself, which saves nothing, as 492's are: a 2-seat
## battle's event log on the host's map after a wait, then on the teammate's map, its own history;
## a 2-seat battle with a swap visitor on the host's map, fast-forward held there while the
## teammate doesn't (the "waiting for Player 2" line); and the map's ready status fed the gate's
## names, the host's row reading "You". The solo session comes back after, so the next group
## starts on the map as 498 left it.[br]
## Needs: the map, as the Warcaller song shots leave it (498_warcaller_song).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# A hold longer than the group, so no staged battle ends and saves.
const LONG_HOLD: float = 600.0

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const WAIT: UnitTurnCommand.Action = UnitTurnCommand.Action.WAIT

# The gate's names, as the host announces them.
const GATE_NAMES: Dictionary[int, String] = {0: "Player 1", 1: "Player 2"}


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the co-op HUD shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	note("co-op HUD shots: seeded co-op runs %X, battles begun unsaved, for the host" % [RUN_SEED])
	await _event_log_shots()
	await _fast_forward_shot()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	await _ready_status_shot()
	return router_screen() == SCREEN_MAP


# 2 seats: a wait on each map; the host's log on its own map, then the teammate's map's own.
func _event_log_shots() -> void:
	var coop: CampaignSession = await _open_battle(false)
	if coop == null:
		return
	var battle: CombatEncounter = coop.encounter
	var own: CombatSession = battle.session_of_seat(0)
	var mate: CombatSession = battle.session_of_seat(1)
	_wait(battle, own, 0)
	_wait(battle, mate, 1)
	settle(battle_view())
	await frames(SETTLE_FRAMES)
	await capture("coop_event_log_own")
	scene().call(&"view_map", mate.session_id)
	settle(battle_view())
	await frames(SETTLE_FRAMES)
	await capture("coop_event_log_teammate")
	coop.close()


# 2 seats with the host's first unit swapped for the teammate's, every seat's Start pressed so the
# swap window leaves the top strip: on the host's map, which the visitor shares, fast-forward held
# while the teammate doesn't.
func _fast_forward_shot() -> void:
	var coop: CampaignSession = await _open_battle(true)
	if coop == null:
		return
	var battle: CombatEncounter = coop.encounter
	for map: CombatSession in battle.get_sessions():
		for seat: int in coop.seats:
			var start: StartCommand = TurnInputModel.start_command(map, seat)
			if start != null:
				battle.submit(start, map.session_id)
	battle.resolve_queued()
	settle(battle_view())
	await frames(SETTLE_FRAMES)
	_hold(true)
	await frames(SETTLE_FRAMES)
	var hud: BattleHud = scene().call(&"get_hud") as BattleHud
	if hud == null or hud.get_fast_forward_wait().get_text().is_empty():
		note("coop_fast_forward_wait: the wait line didn't show")
	await capture("coop_fast_forward_wait")
	_hold(false)
	await frames(SETTLE_FRAMES)
	coop.close()


# The map's ready status in the co-op column, fed the gate's names as the host hears them: the
# host's own row reads You. No session: the run's local seat (the host's) is this machine's.
func _ready_status_shot() -> void:
	var status: TeamReadyStatus = scene().call(&"get_ready_status")
	var side: Control = scene().get_node_or_null(^"%CoopSide") as Control
	if status == null or side == null:
		fail("the map has no ready status in a co-op column")
		return
	side.visible = true
	status.set_state(PackedInt32Array([0]), PackedInt32Array([0, 1]), {}, GATE_NAMES)
	await frames(SETTLE_FRAMES)
	if status.get_lines().is_empty() or not status.get_lines()[0].begins_with("You"):
		note("coop_ready_status_you: the host's row isn't You (%s)" % [status.get_lines()])
	await capture("coop_ready_status_you")
	status.clear()
	side.visible = false


# A wait for seat's first unit on map that can act, resolved on the battle, which saves nothing.
func _wait(battle: CombatEncounter, map: CombatSession, seat: int) -> void:
	for unit_id: String in map.state.units_of(PLAYER):
		if map.state.seat_of(unit_id) == seat and TurnInputModel.can_act(map, unit_id):
			battle.submit(UnitTurnCommand.new(seat, unit_id, WAIT), map.session_id)
			battle.resolve_queued()
			return
	note("no unit of seat %d could wait on map %d" % [seat, map.session_id])


# Presses or lets go of fast_forward through the window, as the key does.
func _hold(is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = &"fast_forward"
	event.pressed = is_down
	tree.root.push_input(event)


# A new 2-seat run inside its first Standard combat, its battle begun unsaved with every seat's
# opening swap as with_swap says (on with the swap, which needs it), shown on the gameplay screen
# for the host with its end hold lengthened; null, failing, when any step can't be done.
func _open_battle(with_swap: bool) -> CampaignSession:
	var coop: CampaignSession = _new_coop()
	if coop == null:
		fail("a 2-seat run couldn't be built")
		return null
	if with_swap and not _swap_first_units(coop):
		fail("the 2-seat run's swap was refused")
		coop.close()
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
		request.opening_swap[seat] = with_swap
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


# Swaps seat 0's first non-commander unit for seat 1's, both seats agreeing. False when refused.
func _swap_first_units(coop: CampaignSession) -> bool:
	var mine: String = _first_unit(coop.run, 0)
	var theirs: String = _first_unit(coop.run, 1)
	coop.submit(ProposeSwapCommand.new(0, mine, 1, theirs))
	coop.submit(AnswerSwapCommand.new(1, 0, true, mine, theirs))
	return coop.run.flow.swaps.size() == 1


func _first_unit(run: CampaignRunState, seat: int) -> String:
	var seat_run: SeatRun = run.seat_run(seat)
	for unit: UnitInstance in seat_run.army:
		if unit.instance_id != seat_run.commander_id:
			return unit.instance_id
	return ""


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
