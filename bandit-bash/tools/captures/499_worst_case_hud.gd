# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_worst_case_hud.gd
# Author:
# Created:  December 1, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The battle HUD's left column at its tallest (BUG-077) on seeded solo runs standing in for the
## run in CampaignService, which save nothing, as 499_wall_joins' do: a Key combat on the Gatehouse
## and on the Hall, each with a reinforcement point. Every player unit gets a stowed weapon and a
## pouch item and many modifiers: Haunted, the Bloodied Banner, the Champion's Belt and the
## Hunter's Horn through their facts as they play. The unit with the army's longest weapon name,
## acted (3 tiles moved, its Charge on if it has one), is shot under the cursor on each map; on the
## Gatehouse another unit, not acted, is then selected with the cursor on an empty tile. Both come
## from the army the run holds, whatever its unit types. The run comes back after, so the next group
## starts on the map. Runs after 499_wall_joins by name, before 500.[br]
## Needs: the map, as the wall join shots leave it (499_wall_joins).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"
const GATEHOUSE: String = "res://maps/key/gatehouse.tres"
const HALL: String = "res://maps/key/hall.tres"

# The trait whose Charge the unit shot under the cursor shows, when it has it.
const CHARGE_EFFECT: String = "charge"
const TILES_MOVED: int = 3

# The heirlooms and curse whose timed modifiers every player unit is given, as 499_unit_modifiers
# gives its second unit.
const TIMED_SOURCES: PackedStringArray = [
	"haunted", "bloodied_banner", "champions_belt", "hunters_horn",
]

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the worst-case HUD shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _map_shots(GATEHOUSE, "hud_column_key_gatehouse", true)
	await _map_shots(HALL, "hud_column_key_hall", false)
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# The Key combat on map_path with every player unit staged, the one with the longest weapon name
# under the cursor; then, when is_moving_shot, another selected with the cursor on an empty tile.
func _map_shots(map_path: String, shot_name: String, is_moving_shot: bool) -> void:
	var staged: CampaignSession = _staged_battle(map_path)
	if staged == null:
		return
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var view: BattleView = battle_view()
	var controller: BattleController = battle_controller()
	settle(view)
	controller.request_start()
	settle(view)
	await frames(SETTLE_FRAMES)
	var session: CombatSession = view.get_session()
	var hovered: String = _longest_weapon_holder(session)
	var selected: String = _mover_other_than(session, hovered)
	if hovered.is_empty() or selected.is_empty():
		fail("worst-case HUD: no two player units to shoot on %s" % [map_path])
		staged.close()
		return
	_stage_units(session, hovered)
	settle(view)
	view.get_info_layer().refresh_modifiers()
	note("worst-case HUD: player units given gear and %s; %s acted, %d tiles moved" % [
		", ".join(TIMED_SOURCES), BattleText.name_of(session, hovered), TILES_MOVED,
	])
	controller.move_cursor(session.state.tile_of(hovered))
	await frames(SETTLE_FRAMES)
	await capture(shot_name)
	if is_moving_shot:
		controller.confirm_tile(session.state.tile_of(selected))
		var empty: Vector2i = _empty_move_tile(session, selected)
		if not controller.move_cursor(empty):
			fail("worst-case HUD: %s has no empty tile to move to" % [
				BattleText.name_of(session, selected),
			])
		else:
			await frames(SETTLE_FRAMES)
			await capture(shot_name + "_moving")
		controller.step_back()
		await frames(SETTLE_FRAMES)
	staged.close()


# A new solo run inside a Key combat on map_path, set as CampaignService's session; null, with a
# FAIL line, when it can't begin.
func _staged_battle(map_path: String) -> CampaignSession:
	var map: CombatMapDefinition = load(map_path) as CombatMapDefinition
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if map == null or staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.KEY):
		fail("worst-case HUD: the staged run couldn't reach a Key node for %s" % [map_path])
		if staged != null:
			staged.close()
		return null
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		fail("worst-case HUD: no battle request for %s" % [map_path])
		staged.close()
		return null
	request.pool = [map]
	if staged.begin_battle(request) == null:
		fail("worst-case HUD: the battle on %s couldn't begin" % [map_path])
		staged.close()
		return null
	node(^"CampaignService").set(&"session", staged)
	return staged


# Every player unit: a stowed weapon and a pouch item (the army's longest weapon name standing for
# both) and each TIMED_SOURCES entry's first timed modifier; acted_id acted, with its own Charge
# on. The facts are queued for the board to play.
func _stage_units(session: CombatSession, acted_id: String) -> void:
	var state: CombatState = session.state
	var gear: String = _longest_weapon(session)
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var mark: int = session.engine.fact_log.size()
	var players: PackedStringArray = state.units_of(PLAYER)
	for unit_id: String in players:
		var unit: CombatUnitState = state.unit(unit_id)
		unit.pouch_item_id = gear
		unit.stowed_weapon_id = gear if unit.equipped_weapon_id != gear else ""
	for source_id: String in TIMED_SOURCES:
		var instances: Array[EffectInstance] = Loadout.heirloom_effects(
				catalog, source_id, 0, session.ids
		)
		for instance: EffectInstance in instances:
			session.engine.register(instance)
			var index: int = _timed_index(instance)
			if index < 0:
				continue
			var timed: AddTimedModifier = instance.definition.operations[index] as AddTimedModifier
			for unit_id: String in players:
				session.engine.add_timed_modifier(unit_id, Modifier.new(
						timed.key, timed.mode, timed.value, instance.source_kind,
						instance.instance_id, instance.label,
				), timed.end, timed.uses, instance.instance_id, index)
	session.playback.enqueue(session.engine.fact_log.slice(mark))
	var acted: CombatUnitState = state.unit(acted_id)
	acted.has_acted = true
	acted.tiles_moved = TILES_MOVED
	if not _has_effect(session, acted_id, CHARGE_EFFECT):
		note("worst-case HUD: %s has no %s trait; the row shows the timed modifiers" % [
			BattleText.name_of(session, acted_id), CHARGE_EFFECT,
		])


# The player unit whose equipped weapon has the longest name, so its weapon line wraps most and
# its unit panel is the army's tallest; empty for none.
static func _longest_weapon_holder(session: CombatSession) -> String:
	var found: String = ""
	var longest: int = -1
	for unit_id: String in session.state.units_of(PLAYER):
		var weapon_id: String = session.state.unit(unit_id).equipped_weapon_id
		var length: int = BattleText.name_of(session, weapon_id).length()
		if not weapon_id.is_empty() and length > longest:
			found = unit_id
			longest = length
	return found


# The first player unit but other_id that has an empty tile to move to; empty for none.
static func _mover_other_than(session: CombatSession, other_id: String) -> String:
	for unit_id: String in session.state.units_of(PLAYER):
		if unit_id != other_id and _empty_move_tile(session, unit_id) != CombatFact.NO_TILE:
			return unit_id
	return ""


# The instance id of the player weapon with the longest name, so the gear line wraps most.
static func _longest_weapon(session: CombatSession) -> String:
	var found: String = ""
	var longest: int = -1
	for unit_id: String in session.state.units_of(PLAYER):
		var weapon_id: String = session.state.unit(unit_id).equipped_weapon_id
		var length: int = BattleText.name_of(session, weapon_id).length()
		if not weapon_id.is_empty() and length > longest:
			found = weapon_id
			longest = length
	return found


# The index of instance's first timed modifier operation; -1 for none.
static func _timed_index(instance: EffectInstance) -> int:
	if instance.definition == null:
		return -1
	for index: int in instance.definition.operations.size():
		if instance.definition.operations[index] is AddTimedModifier:
			return index
	return -1


# Whether unit_id owns an effect whose definition is effect_id, such as its type's own trait.
static func _has_effect(session: CombatSession, unit_id: String, effect_id: String) -> bool:
	for instance: EffectInstance in session.engine.get_instances():
		var is_its: bool = instance.owner != null and instance.owner.owner_id == unit_id
		if is_its and instance.definition != null and instance.definition.id == effect_id:
			return true
	return false


# A tile unit_id can move to with no unit on it; NO_TILE for none.
static func _empty_move_tile(session: CombatSession, unit_id: String) -> Vector2i:
	for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
		if session.state.occupant_at(tile).is_empty():
			return tile
	return CombatFact.NO_TILE


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone, as after the
# pick (499_wall_joins' own).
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


# Puts run inside the first node of type reached from floor 1, breadth first over nodes, as
# 499_wall_joins stages one. False when the map has none.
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
