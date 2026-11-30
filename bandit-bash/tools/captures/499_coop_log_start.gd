# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_coop_log_start.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The co-op battle HUD's second follow-ups, each on a seeded co-op session standing in for the
## solo run in CampaignService, begun on the session itself, which saves nothing, as 499_coop_hud's
## are: a 2-seat battle's own map with no opening swap, its event log starting with Begin's spawns
## and the Turn 1 header (after the resumed note, as for any battle on before the screen opens);
## and a 2-seat battle with a swap visitor on the host's map, in the opening swap, fast-forward held
## there while the teammate doesn't, the "waiting for Player 2" line below the swap window. The
## solo session comes back after, so the next group starts on the map as 499_coop_hud left it.[br]
## Needs: the map, as the co-op HUD shots leave it (499_coop_hud).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# A hold longer than the group, so no staged battle ends and saves.
const LONG_HOLD: float = 600.0


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the co-op log start shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	note("co-op log start shots: seeded co-op runs %X, battles begun unsaved" % [RUN_SEED])
	await _log_start_shot()
	await _wait_under_swap_shot()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# 2 seats, no opening swap: the host's own map's log as the screen opens.
func _log_start_shot() -> void:
	var coop: CampaignSession = await _open_battle(false, false)
	if coop == null:
		return
	var hud: BattleHud = scene().call(&"get_hud") as BattleHud
	var header: String = EventLogWriter.PHASE_HEADER_FORMAT % [
		1, EventLogWriter.PHASE_NAMES[CombatFact.CombatSide.PLAYER],
	]
	if hud == null or not hud.get_event_log().get_texts().has(header):
		note("coop_own_log_start: the own log has no Turn 1 header")
	await capture("coop_own_log_start")
	coop.close()


# 2 seats with the host's first unit swapped for the teammate's, every seat in the opening swap:
# on the host's map, which the visitor shares, fast-forward held while the teammate doesn't.
func _wait_under_swap_shot() -> void:
	var coop: CampaignSession = await _open_battle(true, true)
	if coop == null:
		return
	_hold(true)
	await frames(SETTLE_FRAMES)
	var hud: BattleHud = scene().call(&"get_hud") as BattleHud
	var swap: SwapWindow = battle_controller().swap_window if battle_controller() != null else null
	if hud == null or swap == null or not swap.is_visible_in_tree():
		note("coop_wait_under_swap: the swap window isn't open")
	elif hud.get_fast_forward_wait().get_text().is_empty():
		note("coop_wait_under_swap: the wait line didn't show")
	elif hud.get_fast_forward_wait().get_global_rect().intersects(swap.get_global_rect()):
		note("coop_wait_under_swap: the swap window covers the wait line")
	await capture("coop_wait_under_swap")
	_hold(false)
	await frames(SETTLE_FRAMES)
	coop.close()


# Presses or lets go of fast_forward through the window, as the key does.
func _hold(is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = &"fast_forward"
	event.pressed = is_down
	tree.root.push_input(event)


# A new 2-seat run inside its first Standard combat, its battle begun unsaved with every seat's
# opening swap as with_window says, seat 0's first unit traded with seat 1's when with_swap, shown
# on the gameplay screen for the host with its end hold lengthened; null, failing, when any step
# can't be done.
func _open_battle(with_swap: bool, with_window: bool) -> CampaignSession:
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
		request.opening_swap[seat] = with_window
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
