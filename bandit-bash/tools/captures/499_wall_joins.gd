# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_wall_joins.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## Joined walls (RF-066) on seeded solo runs standing in for the run in CampaignService, as
## 499_keg_tiers' does, which save nothing: a Standard combat on the Old Mill, a Key combat on the
## Hall (its key-only door in a wall line) and the Boss combat on the Powder Keep, each map's walls
## joined at the start. On the Old Mill, a unit put beside the stone debris in the east wall (set
## to 1 HP, said in a NOTE) breaks it, shot before and after, and a unit on the outer lever then
## opens the mill door. The run comes back after, so the next group starts on the map. Runs after
## 499_stance_detail by name, before 500.[br]
## Needs: the map, as the Stance detail shot leaves it (499_stance_detail).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"
const OLD_MILL: String = "res://maps/standard/old_mill.tres"
const HALL: String = "res://maps/key/hall.tres"
const POWDER_KEEP: String = "res://maps/boss/powder_keep.tres"

# The Old Mill's stone debris in its east wall, the tiles beside it an attacker may stand on, and
# the lever outside the mill that opens its door (old_mill.tscn).
const MILL_DEBRIS: Vector2i = Vector2i(8, 3)
const DEBRIS_SIDES: Array[Vector2i] = [Vector2i(8, 4), Vector2i(8, 2)]
const OUTER_LEVER: Vector2i = Vector2i(5, 1)


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the wall join shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _mill_shots()
	await _map_shot(HALL, CampaignGraph.NodeType.KEY, "walls_key_hall")
	await _map_shot(POWDER_KEEP, CampaignGraph.NodeType.BOSS, "walls_boss_powder_keep")
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# The Old Mill at the start, then the debris broken by a unit beside it, then the door opened from
# the outer lever, each played on the board before its shot.
func _mill_shots() -> void:
	var staged: Array = _staged_battle(OLD_MILL, CampaignGraph.NodeType.STANDARD)
	if staged.is_empty():
		return
	var run_session: CampaignSession = staged[0]
	var battle: CombatEncounter = staged[1]
	var session: CombatSession = battle.get_session(0)
	var units: PackedStringArray = _place_mill_units(session)
	await _open_battle()
	await capture("walls_standard_old_mill")
	var view: BattleView = battle_view()
	if units.is_empty():
		fail("wall joins: no units could stand beside the Old Mill's debris and on its lever")
		run_session.close()
		return
	await _play(view, battle, view.get_session(), UnitTurnCommand.new(
			0, units[0], UnitTurnCommand.Action.ATTACK, _object_id(view.get_session(), MILL_DEBRIS)
	))
	await capture("walls_old_mill_debris_broken")
	await _play(view, battle, view.get_session(), UnitTurnCommand.new(
			0, units[1], UnitTurnCommand.Action.USE_OBJECT,
			_object_id(view.get_session(), OUTER_LEVER)
	))
	await capture("walls_old_mill_door_open")
	run_session.close()


func _map_shot(map_path: String, type: CampaignGraph.NodeType, shot_name: String) -> void:
	var staged: Array = _staged_battle(map_path, type)
	if staged.is_empty():
		return
	await _open_battle()
	# On a key map with a reinforcement point, the HUD's left column overflows a 720-high window
	# while a unit's panel shows (reported as its own bug), so the cursor rests on an empty tile.
	var session: CombatSession = battle_view().get_session()
	var empty: Vector2i = _empty_tile(session)
	if empty != CombatFact.NO_TILE:
		battle_controller().move_cursor(empty)
		settle(battle_view())
		await frames(SETTLE_FRAMES)
	await capture(shot_name)
	(staged[0] as CampaignSession).close()


# [the staged CampaignSession, its battle] on map_path at a node of type, set as CampaignService's
# session; empty, with a FAIL line, when it can't begin.
func _staged_battle(map_path: String, type: CampaignGraph.NodeType) -> Array:
	var map: CombatMapDefinition = load(map_path) as CombatMapDefinition
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if map == null or staged == null or not _stage_node(staged.run, type):
		fail("wall joins: the staged run couldn't reach a node for %s" % [map_path])
		if staged != null:
			staged.close()
		return []
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		fail("wall joins: no battle request for %s" % [map_path])
		staged.close()
		return []
	request.pool = [map]
	var battle: CombatEncounter = staged.begin_battle(request)
	if battle == null:
		fail("wall joins: the battle on %s couldn't begin" % [map_path])
		staged.close()
		return []
	node(^"CampaignService").set(&"session", staged)
	return [staged, battle]


# Opens the battle screen on CampaignService's session and starts the battle.
func _open_battle() -> void:
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var view: BattleView = battle_view()
	settle(view)
	battle_controller().request_start()
	settle(view)
	await frames(SETTLE_FRAMES)


# Submits command for seat 0, resolves it and plays its facts on the board.
func _play(
		view: BattleView, battle: CombatEncounter, session: CombatSession, command: Command
) -> void:
	battle.submit(command, session.session_id)
	for batch: CombatSession.FactBatch in battle.resolve_queued():
		if batch.is_rejected():
			fail("wall joins: %s" % [batch.rejected_reason])
	settle(view)
	await frames(SETTLE_FRAMES)


# Moves seat 0's first unit that strikes at range 1 beside the debris and the next unit onto the
# outer lever, before the board draws them, and sets the debris to 1 HP: [attacker, puller]. Empty
# when it can't.
func _place_mill_units(session: CombatSession) -> PackedStringArray:
	var state: CombatState = session.state
	var side: Vector2i = CombatFact.NO_TILE
	for tile: Vector2i in DEBRIS_SIDES:
		if side == CombatFact.NO_TILE and state.occupant_at(tile).is_empty():
			side = tile
	var attacker: String = ""
	var puller: String = ""
	for unit_id: String in state.units_of(CombatFact.CombatSide.PLAYER):
		if state.seat_of(unit_id) != 0:
			continue
		var held: CombatState.WeaponStats = state.equipped_weapon(unit_id)
		var reach_min: int = session.stats(unit_id).get_int(CombatValue.Key.RANGE_MIN)
		if attacker.is_empty() and held != null and not held.is_staff() and reach_min <= 1:
			attacker = unit_id
		elif puller.is_empty():
			puller = unit_id
	var debris_id: String = _object_id(session, MILL_DEBRIS)
	if attacker.is_empty() or puller.is_empty() or side == CombatFact.NO_TILE or debris_id == "":
		return PackedStringArray()
	state.move_unit(attacker, side)
	state.move_unit(puller, OUTER_LEVER)
	state.set_hp(debris_id, 1)
	note("wall joins: %s put beside the Old Mill's debris at %s (set to 1 HP), %s on its lever" % [
		attacker, side, puller,
	])
	return PackedStringArray([attacker, puller])


# The last tile in row order with no unit or object on it, standable on foot; NO_TILE for none.
static func _empty_tile(session: CombatSession) -> Vector2i:
	var found: Vector2i = CombatFact.NO_TILE
	for tile: Vector2i in session.layout.tiles():
		var is_free: bool = (
				session.state.occupant_at(tile).is_empty()
				and session.state.map.objects_at(tile).is_empty()
				and session.state.can_stand(tile, CombatGrid.MovementType.DEFAULT)
		)
		if is_free:
			found = tile
	return found


# The id of the object on tile; empty for none.
static func _object_id(session: CombatSession, tile: Vector2i) -> String:
	for placed: MapState.ObjectState in session.state.map.objects.values():
		if placed.tile == tile:
			return placed.id
	return ""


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


# Puts run inside the first node of type reached from floor 1, breadth first over nodes (the Boss
# is on the last floor, so a search over whole routes would grow with every fork), as 499_keg_tiers
# stages a node. False when the map has none.
static func _stage_node(run: CampaignRunState, type: CampaignGraph.NodeType) -> bool:
	var came_from: Dictionary[int, int] = {}
	var queue: Array[int] = []
	for start: int in run.graph.nodes_on_floor(1):
		came_from[start] = -1
		queue.append(start)
	while not queue.is_empty():
		var at: int = queue.pop_front()
		if run.graph.type_of(at) == type:
			var route: PackedInt32Array = []
			var step: int = at
			while step >= 0:
				route.insert(0, step)
				step = came_from[step]
			run.visited = route
			run.floor_number = route.size()
			run.node = at
			run.flow.stage = RunFlow.Stage.NODE
			return true
		for child: int in run.graph.children_of(at):
			if not came_from.has(child):
				came_from[child] = at
				queue.append(child)
	return false
