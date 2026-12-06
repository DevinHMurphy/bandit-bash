# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzz_hud_frame.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The battle HUD frame in its states, on seeded runs standing in for the run in CampaignService,
## as 499_hint_bars' are, which save nothing. A solo Standard combat: before turn 1, then turn 1
## with no unit (the log in the unit panel's room), an enemy under the cursor, a unit selected,
## End Turn's hold halfway. Then staged on that battle: past par (the turn set 2 over par), the
## track drawn for par 14 and for a 6-turn hold, and the Saved chip's failed line (the save
## indicator told of a failed save, no save attempted). Last a 2-seat co-op battle: the co-op bar
## beside the hint bar. The run comes back after, so the next group starts on the map. Runs after
## 499_zzzz_rule_keywords by name, before 500.[br]
## Needs: the map, as 499_zzzz_rule_keywords leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# The staged track views: a long par, past ten cells; a held map's turns, as Survive's.
const LONG_PAR: int = 14
const HOLD_TURNS: int = 6

# How far past par the past-par shot sets the turn.
const TURNS_OVER_PAR: int = 2

# How far the hold shot holds: half its length, as 499_hint_bars' do.
const HOLD_SHOWN: float = 0.5

# A hold longer than the group, so no staged co-op battle ends and saves.
const LONG_HOLD: float = 600.0

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

# Preloaded script used as a type (gdscript.md, Naming): its Duration names the hold's length.
const MotionScript = preload("res://scripts/autoload/motion.gd")


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the HUD frame shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	note("HUD frame shots: seeded runs %X, battles begun unsaved" % [RUN_SEED])
	await _solo_shots()
	node(^"CampaignService").set(&"session", solo)
	await _coop_shot()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# The solo battle's shots, in play order, then the staged ones.
func _solo_shots() -> void:
	var staged: CampaignSession = _new_run(CampaignData.Mode.SOLO, PackedInt32Array([0]))
	if staged == null or not _enter_standard(staged.run):
		fail("HUD frame: the staged solo run couldn't reach a Standard combat")
		if staged != null:
			staged.close()
		return
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null or staged.begin_battle(request) == null:
		fail("HUD frame: the staged battle couldn't begin")
		staged.close()
		return
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var view: BattleView = battle_view()
	var controller: BattleController = battle_controller()
	settle(view)
	await frames(SETTLE_FRAMES)
	await capture("hud_frame_before_turn_1")
	controller.request_start()
	settle(view)
	var session: CombatSession = view.get_session()
	controller.move_cursor(_empty_tile(session))
	await frames(SETTLE_FRAMES)
	await capture("hud_frame_no_unit")
	var enemies: PackedStringArray = session.state.units_of(ENEMY)
	if enemies.is_empty():
		note("hud_frame_hover: no enemy on the map")
	else:
		controller.move_cursor(session.state.tile_of(enemies[0]))
		await frames(SETTLE_FRAMES)
		await capture("hud_frame_hover")
	await _selected_shot(session, controller)
	await _hold_shot(controller)
	await _staged_shots(session)
	staged.close()


# A unit selected, the cursor on an empty tile it can move to; then put back.
func _selected_shot(session: CombatSession, controller: BattleController) -> void:
	var unit_id: String = first_player(session)
	controller.confirm_tile(session.state.tile_of(unit_id))
	for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
		if session.state.occupant_at(tile).is_empty() and controller.move_cursor(tile):
			await frames(SETTLE_FRAMES)
			await capture("hud_frame_selected")
			break
	controller.step_back()
	await frames(SETTLE_FRAMES)


# End Turn's hold halfway by its key, the controller's frames stopped so it stays there; then let
# go (a tap: End Turn's question, declined).
func _hold_shot(controller: BattleController) -> void:
	controller.set_process(false)
	_push_action(&"end_turn", true)
	controller.advance_hold(HOLD_SHOWN * _hold_length())
	await frames(SETTLE_FRAMES)
	await capture("hud_frame_end_turn_hold")
	_push_action(&"end_turn", false)
	controller.set_process(true)
	await frames(SETTLE_FRAMES)
	if controller.get_hint_context() == &"END_CONFIRM":
		controller.step_back()
	await frames(SETTLE_FRAMES)
	if controller.get_hint_context() != &"IDLE":
		fail("HUD frame: the hold shot left the battle in %s" % [controller.get_hint_context()])


# Past par, the track for a long par and for a held map, and the failed save's line, each staged
# on the battle as it stands; the turn is put back after.
func _staged_shots(session: CombatSession) -> void:
	var hud: BattleHud = scene().call(&"get_hud") as BattleHud
	if hud == null:
		fail("HUD frame: the battle screen has no HUD")
		return
	var turn: int = session.state.turn
	var par: int = session.setup.map.turn_par
	if par <= 0:
		note("hud_frame_past_par: the map has no par; skipped")
	else:
		session.state.turn = par + TURNS_OVER_PAR
		hud.refresh()
		await frames(SETTLE_FRAMES)
		note("hud_frame_past_par: the turn set to %d, par %d" % [session.state.turn, par])
		await capture("hud_frame_past_par")
		session.state.turn = turn
		hud.refresh()
	var track: TurnTrack = hud.get_turn_track()
	var long_par: HudViewModel.TrackView = HudViewModel.track_view(session)
	long_par.par = LONG_PAR
	track.show_track(long_par)
	await frames(SETTLE_FRAMES)
	note("hud_frame_par_14: the track drawn for par %d on turn %d" % [LONG_PAR, long_par.turn])
	await capture("hud_frame_par_14")
	var hold: HudViewModel.TrackView = HudViewModel.track_view(session)
	hold.hold_turns = HOLD_TURNS
	hold.turns_to_hold = HOLD_TURNS - hold.turn + 1
	hold.darkness.is_coming = false
	track.show_track(hold)
	await frames(SETTLE_FRAMES)
	note("hud_frame_track_hold: the track drawn for a %d-turn hold, no darkness" % [HOLD_TURNS])
	await capture("hud_frame_track_hold")
	hud.refresh()
	var line: Node = hud.get_saved_chip().get_node(^"%SaveIndicator")
	line.call(&"_on_save_service_checkpoint_saved", ERR_FILE_CANT_WRITE)
	await frames(SETTLE_FRAMES)
	note("hud_frame_save_failed: the save indicator told of a failed save; nothing saved")
	await capture("hud_frame_save_failed")


# A 2-seat battle on the host's map: the co-op bar beside the hint bar.
func _coop_shot() -> void:
	var coop: CampaignSession = _new_run(CampaignData.Mode.MULTIPLAYER, PackedInt32Array([0, 1]))
	if coop == null or not _enter_standard(coop.run):
		fail("HUD frame: the 2-seat run couldn't reach a Standard combat")
		if coop != null:
			coop.close()
		return
	var request: CampaignSession.BattleRequest = coop.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		fail("HUD frame: the 2-seat battle has no request")
		coop.close()
		return
	for seat: int in coop.seats:
		request.opening_swap[seat] = false
	if coop.begin_battle(request) == null:
		fail("HUD frame: the 2-seat battle couldn't begin")
		coop.close()
		return
	node(^"CampaignService").set(&"session", coop)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var screen: Node = scene()
	if screen == null or not screen.has_method(&"get_coop"):
		fail("HUD frame: the 2-seat battle's screen didn't open")
		coop.close()
		return
	screen.set(&"end_banner_time", LONG_HOLD)
	settle(battle_view())
	await frames(SETTLE_FRAMES)
	await capture("hud_frame_coop")
	coop.close()


# Presses or lets go of action as an event, as its key or button does.
func _push_action(action: StringName, is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = is_down
	tree.root.push_input(event, true)


# Motion's Reveal length, the hold's.
func _hold_length() -> float:
	var length: float = node(^"Motion").call(&"seconds", MotionScript.Duration.REVEAL)
	return length


# A new run of mode for seats on RUN_SEED, as CampaignService builds one, with no starting offer
# left open; null when it can't be built.
func _new_run(mode: CampaignData.Mode, seats: PackedInt32Array) -> CampaignSession:
	var made: CampaignSession = CampaignSession.new(mode, RUN_SEED, seats)
	var factions: Dictionary[int, String] = {}
	for seat: int in seats:
		factions[seat] = FACTION
	var start: RunStart = RunStart.build(
			load(RULES_PATH) as CampaignMapRules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			EffectCatalog.index(),
			factions,
			made.ids,
			made.starting_offer_streams()
	)
	if start.run == null:
		made.close()
		return null
	made.run = start.run
	for seat: int in seats:
		made.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	return made


# Puts run inside the first Standard combat reached from floor 1, breadth first, as choosing each
# node on the way would. False when the map has none.
static func _enter_standard(run: CampaignRunState) -> bool:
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


# A tile on the map with no unit on it, so the unit panel has nothing to show.
static func _empty_tile(session: CombatSession) -> Vector2i:
	var rect: Rect2i = session.layout.get_rect()
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var tile: Vector2i = Vector2i(x, y)
			if session.state.occupant_at(tile).is_empty():
				return tile
	return rect.position
