# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzz_map_tokens.gd
# Author:
# Created:  December 6, 2026
# Modified: December 6, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The map tokens and objectives (MapUnits7, CTileOverlays, CObjectives) on seeded solo runs
## standing in for the run in CampaignService, as 499_keg_tiers' do, which save nothing: each
## objective's map on turn 1 (seize, defend, defend with an enemy on its tile, survive, boss,
## rout), an open and a closed reinforcement point, a leader, a boss and an elite side by side,
## the darkness's next hurt in both Block styles, the Tile panel on an objective tile, and Find
## after one press and after two. Staged states are noted. The run comes back after, on its map,
## so 500 starts as before. Runs after 499_zzzzz_map_vote_states by name.[br]
## Needs: the map, as 499_zzzzz_map_vote_states leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

const BANDIT_CAMP: String = "res://maps/standard/bandit_camp.tres"
const CROSSROADS: String = "res://maps/standard/crossroads.tres"
const GATEHOUSE: String = "res://maps/key/gatehouse.tres"
const HILLTOP: String = "res://maps/key/hilltop.tres"
const VILLAGE: String = "res://maps/key/village.tres"
const POWDER_KEEP: String = "res://maps/boss/powder_keep.tres"

const STANDARD: CampaignGraph.NodeType = CampaignGraph.NodeType.STANDARD
const KEY: CampaignGraph.NodeType = CampaignGraph.NodeType.KEY
const BOSS: CampaignGraph.NodeType = CampaignGraph.NodeType.BOSS
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

# Block shown on the darkness shot's units, so both Block styles have some to draw.
const STAGED_BLOCK: int = 4

# The staged run whose battle is on screen; null between shots.
var _staged: CampaignSession = null


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the map token shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _objective_shots()
	await _point_shots()
	await _mark_shots()
	await _darkness_shots()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# Each objective's map on turn 1; on Gatehouse the Tile panel on the seize tile and Find after one
# press and two (its one seize tile, so the second stays there); on Village an enemy moved onto
# the defend tile.
func _objective_shots() -> void:
	for shot: Array in [
		[CROSSROADS, STANDARD, "map_objective_rout"],
		[BANDIT_CAMP, STANDARD, "map_objective_leader"],
		[HILLTOP, KEY, "map_objective_survive"],
		[VILLAGE, KEY, "map_objective_defend"],
		[POWDER_KEEP, BOSS, "map_objective_boss"],
	]:
		var path: String = shot[0]
		var type: CampaignGraph.NodeType = shot[1]
		var shot_name: String = shot[2]
		var session: CombatSession = await _open(path, type, Callable())
		if session == null:
			continue
		await capture(shot_name)
		_close()

	var seize: CombatSession = await _open(GATEHOUSE, KEY, Callable())
	if seize != null:
		await capture("map_objective_seize")
		var controller: BattleController = battle_controller()
		var tile: Vector2i = controller.find_objective()
		await frames(SETTLE_FRAMES)
		await capture("map_find_once")
		controller.find_objective()
		await frames(SETTLE_FRAMES)
		await capture("map_find_twice")
		note("map tokens: Find on Gatehouse reached %s; its one seize tile, so twice stays" % [
			tile,
		])
		await capture("map_tile_panel_seize")
		_close()

	var defend: CombatSession = await _open(VILLAGE, KEY, _enemy_on_defend_tile)
	if defend != null:
		note("map tokens: Village staged with an enemy moved onto its defend tile")
		var defend_tile: Vector2i = HudViewModel.objective_view(defend).defend_tiles[0]
		battle_controller().move_cursor(defend_tile)
		await frames(SETTLE_FRAMES)
		await capture("map_objective_defend_enemy")
		_close()


# Hilltop with one point closed and one open, staged; the Tile panel on each.
func _point_shots() -> void:
	var session: CombatSession = await _open(HILLTOP, KEY, _close_first_point)
	if session == null:
		return
	note("map tokens: Hilltop staged with its first reinforcement point closed")
	await capture("map_points_open_and_closed")
	var view: HudViewModel.ObjectiveView = HudViewModel.objective_view(session)
	for point: HudViewModel.PointView in view.points:
		battle_controller().move_cursor(point.tile)
		await frames(SETTLE_FRAMES)
		await capture("map_tile_panel_point_%s" % ["open" if point.is_open() else "closed"])
	_close()


# Bandit Camp's leader, with a second enemy shown as a boss and a third as an elite, staged, so
# the three marks stand side by side.
func _mark_shots() -> void:
	var session: CombatSession = await _open(BANDIT_CAMP, STANDARD, Callable())
	if session == null:
		return
	var view: BattleView = battle_view()
	var marked: PackedStringArray = HudViewModel.objective_view(session).marked_left_ids
	var others: PackedStringArray = []
	for unit_id: String in session.state.units_of(ENEMY):
		if not marked.has(unit_id):
			others.append(unit_id)
	if marked.is_empty() or others.size() < 2:
		fail("map tokens: Bandit Camp has no leader and two other enemies")
		_close()
		return
	view.token_of(others[0]).show_leader(true, LeaderMark.Style.BOSS)
	view.token_of(others[1]).info.show_elite(true)
	note("map tokens: %s staged as a boss and %s as an elite beside the leader %s" % [
		others[0], others[1], marked[0],
	])
	battle_controller().move_cursor(session.state.tile_of(marked[0]))
	await frames(SETTLE_FRAMES)
	await capture("map_leader_boss_elite")
	_close()


# Crossroads with the darkness under two player units, staged, and Block shown on their tokens
# (the phase start clears Block on the state): the stripes in the badge style, then in the
# segment style.
func _darkness_shots() -> void:
	var session: CombatSession = await _open(CROSSROADS, STANDARD, _flood_two)
	if session == null:
		return
	note("map tokens: Crossroads staged with Gloom under two player units, %d Block on each" % [
		STAGED_BLOCK,
	])
	var view: BattleView = battle_view()
	var units: PackedStringArray = session.state.units_of(PLAYER)
	for i: int in mini(2, units.size()):
		view.token_of(units[i]).show_block(STAGED_BLOCK)
	view.show_darkness_damage()
	await frames(SETTLE_FRAMES)
	await capture("map_darkness_block_badge")
	for unit_id: String in session.state.unit_ids():
		var token: UnitToken = view.token_of(unit_id)
		if token != null and is_instance_valid(token.info):
			token.info.set_block_style(HpBar.BlockStyle.SEGMENT)
	await frames(SETTLE_FRAMES)
	await capture("map_darkness_block_segment")
	_close()


# A staged solo run's battle on path at a node of type, prepare(session) run on its state before
# the board draws it, shown on the battle screen and started; null, with a FAIL line, when any
# step fails.
func _open(path: String, type: CampaignGraph.NodeType, prepare: Callable) -> CombatSession:
	var map: CombatMapDefinition = load(path) as CombatMapDefinition
	_staged = _new_solo(RUN_SEED)
	if map == null or _staged == null or not _stage_node(_staged.run, type):
		fail("map tokens: no staged run reached a %s node for %s" % [type, path])
		_close()
		return null
	var request: CampaignSession.BattleRequest = _staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		fail("map tokens: the battle on %s couldn't be requested" % [path])
		_close()
		return null
	request.pool = [map]
	var battle: CombatEncounter = _staged.begin_battle(request)
	if battle == null:
		fail("map tokens: the battle on %s couldn't begin" % [path])
		_close()
		return null
	if prepare.is_valid():
		prepare.call(battle.get_session(0))
	node(^"CampaignService").set(&"session", _staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var view: BattleView = battle_view()
	settle(view)
	battle_controller().request_start()
	settle(view)
	await frames(SETTLE_FRAMES)
	return view.get_session()


func _close() -> void:
	if _staged != null:
		_staged.close()
	_staged = null


func _enemy_on_defend_tile(session: CombatSession) -> void:
	var tiles: Array[Vector2i] = HudViewModel.objective_view(session).defend_tiles
	var enemies: PackedStringArray = session.state.units_of(ENEMY)
	if (
			tiles.is_empty() or enemies.is_empty()
			or not session.state.occupant_at(tiles[0]).is_empty()
	):
		fail("map tokens: no enemy could be moved onto Village's defend tile")
		return
	session.state.move_unit(enemies[0], tiles[0])


func _close_first_point(session: CombatSession) -> void:
	var points: Dictionary[int, MapState.PointState] = session.state.map.points
	if points.size() < 2:
		fail("map tokens: Hilltop has %d reinforcement points, not two" % [points.size()])
		return
	points[points.keys()[0]].is_closed = true


func _flood_two(session: CombatSession) -> void:
	var units: PackedStringArray = session.state.units_of(PLAYER)
	for i: int in mini(2, units.size()):
		session.state.map.darkness.layers[session.state.tile_of(units[i])] = (
				WhileLayerCondition.Layer.GLOOM
		)


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone, as after the
# pick (499_keg_tiers' own).
func _new_solo(run_seed: int) -> CampaignSession:
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, run_seed, PackedInt32Array([0])
	)
	var factions: Dictionary[int, String] = {0: FACTION}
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
	made.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	return made


# Puts run inside the first node of type reached from floor 1, breadth first (499_keg_tiers').
# False when the map has none.
static func _stage_node(run: CampaignRunState, type: CampaignGraph.NodeType) -> bool:
	var routes: Array[PackedInt32Array] = []
	for start: int in run.graph.nodes_on_floor(1):
		routes.append(PackedInt32Array([start]))
	while not routes.is_empty():
		var route: PackedInt32Array = routes.pop_front()
		var last: int = route[route.size() - 1]
		if run.graph.type_of(last) == type:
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
