# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_coop_seat_colours.gd
# Author:
# Created:  November 30, 2026
# Modified: December 9, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## Co-op seat colours and Steam names, each on a seeded co-op session standing in for the solo run
## in CampaignService, begun on the session itself, which saves nothing, as 499_coop_log_start's
## are (it runs after that group and any other 499_coop_log_* one): a 2-seat battle with a swap
## visitor on the host's map, its outline green and the unit panel naming its owner by a long
## Steam name; the teammate's map viewed, its panels and headings green under "Viewing <name>'s
## map"; a 4-seat battle whose host won while seat 1's map froze, the send panel open; the host's
## unit sent onto that map, still blue there; and the Maps panel naming each seat beside its
## colour. Staged Steam names stand in for Steam's, one cut to 16 characters, so the clipped-label
## scan sees the longest name. The solo session comes back after, so the next group starts on the
## map as 499_coop_log_start left it.[br]
## Needs: the map (499_coop_log_start leaves it there).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# A hold longer than the group, so no staged battle ends and saves.
const LONG_HOLD: float = 600.0

# Steam names to stand in for Steam's, by seat: the longest is cut to 16 characters.
const NAMES: Dictionary[int, String] = {
	1: "The Bandit Queen of the Northern Marches",
	2: "Rook",
}

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the seat colour shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	note("seat colour shots: seeded co-op runs %X, battles begun unsaved, Steam names staged" % [
		RUN_SEED,
	])
	CampaignLink.staged_names = NAMES.duplicate()
	await _two_seat_shots()
	await _four_seat_shots()
	CampaignLink.staged_names.clear()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# 2 seats, seat 0's first unit swapped for seat 1's: the host's map with the visitor in the unit
# panel, then the teammate's map viewed.
func _two_seat_shots() -> void:
	var coop: CampaignSession = await _open_battle(2, true)
	if coop == null:
		return
	var battle: CombatEncounter = coop.encounter
	var own: CombatSession = battle.session_of_seat(0)
	var visitor: String = _unit_of_seat(own, 1)
	if visitor.is_empty():
		note("coop_seat_colours_own: no visitor on the host's map")
	else:
		battle_controller().move_cursor(own.state.tile_of(visitor))
		await frames(SETTLE_FRAMES)
	await capture("coop_seat_colours_own")
	scene().call(&"view_map", battle.session_of_seat(1).session_id)
	settle(battle_view())
	await frames(SETTLE_FRAMES)
	var hud: BattleHud = scene().call(&"get_hud") as BattleHud
	if hud == null or hud.get_owner_seat() != 1:
		note("coop_seat_colours_teammate: the HUD doesn't show the teammate's colours")
	await capture("coop_seat_colours_teammate")
	coop.close()


# 4 seats: seat 1's map frozen and the host's won, the send panel open; the host's unit sent onto
# the frozen map and viewed there; then the Maps panel.
func _four_seat_shots() -> void:
	var coop: CampaignSession = await _open_battle(4, false)
	if coop == null:
		return
	var battle: CombatEncounter = coop.encounter
	var screen: Node = scene()
	var coop_ui: CoopBattle = screen.call(&"get_coop") as CoopBattle
	var own: CombatSession = battle.session_of_seat(0)
	var frozen: CombatSession = battle.session_of_seat(1)
	_freeze(frozen)
	_win(own, PLAYER)
	settle(battle_view())
	await frames(SETTLE_FRAMES)
	coop_ui.refresh()
	await frames(SETTLE_FRAMES)
	var panel: SendPanel = coop_ui.get_send_panel()
	if not panel.visible or panel.get_unit_rows().is_empty():
		note("coop_seat_colours_send: the send panel didn't open with units")
		await capture("coop_seat_colours_send")
		coop.close()
		return
	await capture("coop_seat_colours_send")
	var unit_id: String = panel.get_unit_rows()[0].unit_id
	coop_ui.send(PackedStringArray([unit_id]), own.session_id, frozen.session_id)
	coop_ui.refresh()
	screen.call(&"view_map", frozen.session_id)
	settle(battle_view())
	battle_controller().move_cursor(frozen.state.tile_of(unit_id))
	await frames(SETTLE_FRAMES)
	if not frozen.state.has_unit(unit_id):
		note("coop_seat_colours_sent: the sent unit isn't on the teammate's map")
	await capture("coop_seat_colours_sent")
	screen.call(&"view_map", battle.session_of_seat(2).session_id)
	settle(battle_view())
	coop_ui.open_maps()
	await frames(SETTLE_FRAMES)
	await capture("coop_seat_colours_maps")
	coop_ui.close_panels()
	coop.close()


# The first unit of seat on map; empty for none.
func _unit_of_seat(map: CombatSession, seat: int) -> String:
	for unit_id: String in map.state.units_of(PLAYER):
		if map.state.seat_of(unit_id) == seat:
			return unit_id
	return ""


# Ends map's combat with winner on its turn now, as the objectives check would, sent as its own
# batch.
func _win(map: CombatSession, winner: CombatFact.CombatSide) -> void:
	var ended: CombatFact = CombatFact.new(CombatFact.Kind.COMBAT_ENDED)
	ended.side = winner
	ended.amount = map.state.turn
	map.engine.record(ended)
	map.flush("capture end")


# Freezes map as a co-op map with no player unit left freezes: every player unit defeated, held
# after its enemy phase (CombatEncounter.is_frozen).
func _freeze(map: CombatSession) -> void:
	for unit_id: String in map.state.units_of(PLAYER):
		map.state.defeat(map.engine, unit_id, "")
	map.state.phase_side = ENEMY
	map.state.is_phase_ended = true


# A new run of seat_count seats inside its first Standard combat, its battle begun unsaved with no
# opening swap, seat 0's first unit traded with seat 1's when with_swap, shown on the gameplay
# screen for the host with its end hold lengthened; null, failing, when any step can't be done.
func _open_battle(seat_count: int, with_swap: bool) -> CampaignSession:
	var coop: CampaignSession = _new_coop(seat_count)
	if coop == null:
		fail("a %d-seat run couldn't be built" % [seat_count])
		return null
	if with_swap and not _swap_first_units(coop):
		fail("the %d-seat run's swap was refused" % [seat_count])
		coop.close()
		return null
	if not _enter_standard(coop.run):
		fail("the %d-seat run couldn't reach a Standard combat" % [seat_count])
		coop.close()
		return null
	var request: CampaignSession.BattleRequest = coop.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		fail("the %d-seat battle has no request" % [seat_count])
		coop.close()
		return null
	for seat: int in coop.seats:
		request.opening_swap[seat] = false
	if coop.begin_battle(request) == null:
		fail("the %d-seat battle couldn't begin" % [seat_count])
		coop.close()
		return null
	node(^"CampaignService").set(&"session", coop)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var screen: Node = scene()
	if screen == null or not screen.has_method(&"get_coop"):
		fail("the %d-seat battle's screen didn't open" % [seat_count])
		coop.close()
		return null
	screen.set(&"end_banner_time", LONG_HOLD)
	(screen.call(&"get_coop") as CoopBattle).send_offer_delay = 0.0
	settle(battle_view())
	await frames(SETTLE_FRAMES)
	return coop


# A new run of seat_count seats on RUN_SEED, as CampaignService builds one, with no starting offer
# left open.
func _new_coop(seat_count: int) -> CampaignSession:
	var seats: PackedInt32Array = []
	var factions: Dictionary[int, String] = {}
	for seat: int in seat_count:
		seats.append(seat)
		factions[seat] = FACTION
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
