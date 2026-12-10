# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzzz_coop_battle.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The co-op battle frame on seeded co-op sessions standing in for the solo run in
## CampaignService, begun on the session itself, which saves nothing, as 492's are: the opening
## swap window; the co-op bar on the host's map, on a teammate's map whose call for aid is up, and
## with the host's own call raised (Lower the call); a teammate's map with staged darkness; an
## attack's dock mid-ease, docked, and its undock mid-ease (Motion.instant off for those three);
## the Maps strip with each card's captions; the Send panel over the won map, its Victory banner
## hidden, with units under Already sent, one on its way and one landed; and the arrival banner
## as a unit lands on a frozen map viewed (Motion.instant off). Staged states are noted. Runs after
## 499_zzzzzzzzzz_armory_guildhall by name; the solo session comes back after and it ends on the
## map.[br]
## Needs: the map with the throwaway run, as 499_zzzzzzzzzz_armory_guildhall leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# A hold longer than the group, so no staged battle ends and saves.
const LONG_HOLD: float = 600.0

# Frames into a dock's 150 ms ease before its mid-ease shot: about 50 ms at 60 frames a second.
const EASE_FRAMES: int = 3

# Frames into the arrival banner before its shot: about 400 ms at 60 frames a second, past its
# 250 ms rise and inside its 900 ms hold.
const ARRIVAL_FRAMES: int = 24

# The staged darkness on a teammate's map: a band of tiles from its top left, deepening.
const DARK_ROWS: int = 3
const DARK_COLUMNS: int = 6

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const STEPS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the co-op frame shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	note("co-op frame shots: seeded co-op runs %X, battles begun unsaved, for the host" % [
		RUN_SEED,
	])
	await _bar_shots()
	await _maps_and_send_shots()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# 2 seats: the swap window; the bar on each state; a teammate's darkness; an attack's dock.
func _bar_shots() -> void:
	var coop: CampaignSession = await _open_battle(2, true)
	if coop == null:
		return
	var screen: Node = scene()
	var parts: CoopBattle = screen.call(&"get_coop") as CoopBattle
	var battle: CombatEncounter = coop.encounter
	var controller: BattleController = battle_controller()
	if controller.swap_window.visible:
		await capture("coop_frame_swap_window")
	else:
		fail("coop_frame_swap_window: the opening swap window isn't showing")
	controller.request_start()
	settle(battle_view())
	await frames(SETTLE_FRAMES)
	(screen.call(&"get_hud") as BattleHud).get_phase_banner().visible = false
	await capture("coop_bar_yours")
	var mate: CombatSession = battle.session_of_seat(1)
	battle.submit(CallForAidCommand.new(1, true), mate.session_id)
	battle.resolve_queued()
	note("coop_bar_teammate_aid: Player 2 calls for aid, submitted for its seat")
	_flood(mate)
	note("coop_bar_teammate_aid: Player 2's map given darkness in its state (BUG-099)")
	screen.call(&"view_map", mate.session_id)
	settle(battle_view())
	parts.refresh()
	await frames(SETTLE_FRAMES)
	note("coop_bar_teammate_aid: Player 2's map is in its opening swap, turn %d" % [
		mate.state.turn,
	])
	await capture("coop_bar_teammate_aid")
	screen.call(&"view_map", battle.session_of_seat(0).session_id)
	settle(battle_view())
	parts.refresh()
	await frames(SETTLE_FRAMES)
	await capture("coop_own_map_dry")
	parts.request_aid(true)
	parts.refresh()
	await frames(SETTLE_FRAMES)
	await capture("coop_bar_lower_call")
	await _dock_shots(battle.session_of_seat(0), controller)
	coop.close()


# An attack picked on the host's map with motion on: the dock mid-ease, docked, then the undock
# mid-ease as targeting is left.
func _dock_shots(session: CombatSession, controller: BattleController) -> void:
	var pair: PackedStringArray = _beside_pair(session)
	if pair.is_empty():
		note("coop_dock: no melee unit could stand beside an enemy; the dock shots are skipped")
		return
	note("coop_dock: %s stood beside %s in the state, the board drawn again" % [
		BattleText.name_of(session, pair[0]), BattleText.name_of(session, pair[1]),
	])
	var view: BattleView = battle_view()
	view.bind(session)
	settle(view)
	await frames(SETTLE_FRAMES)
	var motion: Node = node(^"Motion")
	motion.set(&"instant", false)
	var tile: Vector2i = session.state.tile_of(pair[0])
	controller.move_cursor(tile)
	controller.confirm_tile(tile)
	controller.confirm_tile(tile)
	var menu: ActionMenu = _host().top() as ActionMenu
	if menu == null or not menu.is_legal(ActionMenu.Slot.ATTACK):
		note("coop_dock: the action menu offered no attack; the dock shots are skipped")
		motion.set(&"instant", true)
		_back_out(controller)
		return
	menu.choose(ActionMenu.Slot.ATTACK)
	await frames(EASE_FRAMES)
	note("coop_dock_easing: %d frames into the dock's ease, Motion.instant off" % [EASE_FRAMES])
	await capture("coop_dock_easing")
	await frames(SETTLE_FRAMES)
	await capture("coop_docked")
	_back_out(controller)
	await frames(EASE_FRAMES)
	note("coop_undock_easing: %d frames into the undock's ease" % [EASE_FRAMES])
	await capture("coop_undock_easing")
	motion.set(&"instant", true)
	await frames(SETTLE_FRAMES)


# 4 seats: the Maps strip with Player 3's call and the host's own captions; then the host's win
# and sends: Already sent with a unit on its way, then with one landed on a frozen map too.
func _maps_and_send_shots() -> void:
	var coop: CampaignSession = await _open_battle(4, false)
	if coop == null:
		return
	var screen: Node = scene()
	var parts: CoopBattle = screen.call(&"get_coop") as CoopBattle
	var battle: CombatEncounter = coop.encounter
	var calling: CombatSession = battle.session_of_seat(2)
	battle.submit(CallForAidCommand.new(2, true), calling.session_id)
	battle.resolve_queued()
	note("coop_maps_strip: Player 3 calls for aid, submitted for its seat")
	parts.refresh()
	parts.open_maps()
	await frames(SETTLE_FRAMES)
	await capture("coop_maps_strip")
	parts.close_panels()
	var own: CombatSession = battle.session_of_seat(0)
	_end(own, PLAYER)
	settle(battle_view())
	parts.refresh()
	await frames(SETTLE_FRAMES)
	var panel: SendPanel = parts.get_send_panel()
	var rows: Array[SendUnitRow] = panel.get_unit_rows()
	if rows.size() < 3:
		fail("coop_send_already_sent: the host has %d units to send, not 3" % [rows.size()])
		coop.close()
		return
	var far: CombatSession = battle.session_of_seat(3)
	parts.send(PackedStringArray([rows[0].unit_id]), own.session_id, far.session_id)
	var frozen: CombatSession = battle.session_of_seat(1)
	_freeze(frozen)
	note("coop_send_already_sent: one unit sent to Player 4's map; Player 2's map frozen")
	parts.refresh()
	parts.open_send()
	await frames(SETTLE_FRAMES)
	rows = panel.get_unit_rows()
	if not rows.is_empty():
		rows[0].button_pressed = true
	await frames(SETTLE_FRAMES)
	var banner: PhaseBanner = (screen.call(&"get_hud") as BattleHud).get_phase_banner()
	note("coop_send_already_sent: over the won map, the Victory banner %s" % [
		"covered" if banner.is_covered() and not banner.visible else "showing",
	])
	await capture("coop_send_already_sent")
	if not rows.is_empty():
		parts.send(PackedStringArray([rows[0].unit_id]), own.session_id, frozen.session_id)
	_freeze(calling)
	note("coop_send_two_sent: a second unit landed on Player 2's map; Player 3's map frozen")
	parts.refresh()
	parts.open_send()
	await frames(SETTLE_FRAMES)
	await capture("coop_send_two_sent")
	parts.close_panels()
	if parts.open_maps():
		await frames(SETTLE_FRAMES)
		await capture("coop_maps_strip_after_sends")
		parts.close_panels()
	else:
		note("coop_maps_strip_after_sends: the Maps panel wouldn't open once the host's map won")
	await _arrival_shot(battle, own, calling)
	coop.close()


# A unit of the host's sent from its won map own to target, frozen, while the host views target:
# the Player Phase banner as the map resumes, skipped as a press would, then the arrival's, shot
# inside its hold with Motion.instant off.
func _arrival_shot(battle: CombatEncounter, own: CombatSession, target: CombatSession) -> void:
	var screen: Node = scene()
	var parts: CoopBattle = screen.call(&"get_coop") as CoopBattle
	var units: Array[CoopViewModel.SendableUnit] = CoopViewModel.sendable(battle, 0)
	if units.is_empty():
		note("coop_arrival_banner: the host has no unit left to send; the shot is skipped")
		return
	screen.call(&"view_map", target.session_id)
	settle(battle_view())
	parts.refresh()
	await frames(SETTLE_FRAMES)
	var motion: Node = node(^"Motion")
	motion.set(&"instant", false)
	parts.send(PackedStringArray([units[0].unit_id]), own.session_id, target.session_id)
	settle(battle_view())
	parts.refresh()
	var banner: PhaseBanner = (screen.call(&"get_hud") as BattleHud).get_phase_banner()
	banner.skip()
	await frames(ARRIVAL_FRAMES)
	if banner.visible and banner.get_kind() == PhaseBanner.Kind.ARRIVAL:
		note("coop_arrival_banner: %s landed on Player 3's frozen map; %d frames in" % [
			units[0].name, ARRIVAL_FRAMES,
		])
		await capture("coop_arrival_banner")
	else:
		fail("coop_arrival_banner: no arrival banner after the landing (kind %s, shown %s)" % [
			PhaseBanner.Kind.find_key(banner.get_kind()), banner.visible,
		])
	motion.set(&"instant", true)
	banner.skip()
	await frames(SETTLE_FRAMES)


# A band of darkness on map's state, deepening down its rows, as the darkness's waves leave it.
func _flood(map: CombatSession) -> void:
	var layers: Array[WhileLayerCondition.Layer] = [
		WhileLayerCondition.Layer.GLOOM,
		WhileLayerCondition.Layer.DUSK,
		WhileLayerCondition.Layer.DUSK,
	]
	for row: int in DARK_ROWS:
		for column: int in DARK_COLUMNS:
			map.state.map.darkness.layers[Vector2i(column, row)] = layers[mini(row, 2)]


# A new seat_count-seat run inside its first Standard combat, its battle begun unsaved with every
# seat's opening swap window as with_window says, shown on the gameplay screen for the host with
# its end hold lengthened; null, failing, when any step can't be done.
func _open_battle(seat_count: int, with_window: bool) -> CampaignSession:
	var coop: CampaignSession = _new_coop(seat_count)
	if coop == null:
		fail("a %d-seat run couldn't be built" % [seat_count])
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
		request.opening_swap[seat] = with_window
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


# A new seat_count-seat run on RUN_SEED, as CampaignService builds one, with no starting offer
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


# Ends map's combat with winner on its turn now, sent as its own batch, as the objectives check
# would: that check never runs before turn 1, so a map ends on turn 1 at the earliest.
func _end(map: CombatSession, winner: CombatFact.CombatSide) -> void:
	var ended: CombatFact = CombatFact.new(CombatFact.Kind.COMBAT_ENDED)
	ended.side = winner
	ended.amount = map.state.turn
	map.engine.record(ended)
	map.flush("capture end")


# Freezes map as a co-op map with no player unit left freezes: every player unit defeated, held
# after its enemy phase (CombatEncounter.is_frozen). Staged: no fact records it.
func _freeze(map: CombatSession) -> void:
	for unit_id: String in map.state.units_of(PLAYER):
		map.state.defeat(map.engine, unit_id, "")
	map.state.phase_side = ENEMY
	map.state.is_phase_ended = true
	map.flush("capture freeze")


func _back_out(controller: BattleController) -> void:
	while controller.step_back():
		pass


func _host() -> PanelHost:
	return scene().get_node(^"%PanelHost") as PanelHost


# A melee player unit and an enemy, the player unit stood on a free tile beside the enemy in the
# state; empty when none can.
static func _beside_pair(session: CombatSession) -> PackedStringArray:
	var state: CombatState = session.state
	for actor: String in TurnInputModel.acting_units(session, 0):
		var held: CombatState.WeaponStats = state.equipped_weapon(actor)
		if held == null or held.is_staff() or held.range_min > 1:
			continue
		for target: String in state.units_of(ENEMY):
			for step: Vector2i in STEPS:
				var beside: Vector2i = state.tile_of(target) + step
				if state.grid.step(beside, Vector2i.ZERO) == CombatFact.NO_TILE:
					continue
				var standing: String = state.occupant_at(beside)
				if not standing.is_empty() and standing != actor:
					continue
				state.move_unit(actor, beside)
				return PackedStringArray([actor, target])
	return PackedStringArray()
