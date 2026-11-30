# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_keg_tiers.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## Powder keg tiers (RF-065) on a seeded solo run standing in for the run in CampaignService, as
## 499_sapper_and_sticks' does, which saves nothing. A Standard combat on a copy of the Crossroads
## map with three [MapMarker] kegs added, tiers 1, 2 and 3, a tile apart in one row, so the loader
## reads their tiers as an authored map's: the three side by side, a hover on each, the tier 3
## keg's unit detail, then a player unit moved beside it targeting it with Demolish and its
## forecast. The run comes back after, so the next group starts on the map. Runs after
## 499_hint_bars by name, before 499_sapper_and_sticks.[br]
## Needs: the map, as the hint bar shots leave it (499_hint_bars).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const MAP_PATH: String = "res://maps/standard/crossroads.tres"
const FACTION: String = "mercenary"

# The kegs' tiers, in row order from the left.
const TIERS: Array[int] = [1, 2, 3]

# Tiles between one keg and the next in the row: 2 leaves a gap, so no blast reaches another keg.
const KEG_STEP: int = 2

# Q / E presses at most while making the tier 3 keg the current target.
const MAX_CYCLES: int = 32


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the keg tier shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _keg_shots()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _keg_shots() -> void:
	var map: CombatMapDefinition = load(MAP_PATH) as CombatMapDefinition
	var original: MapLayout = MapLoader.load_layout(map) if map != null else null
	var row: Array[Vector2i] = [] if original == null else _keg_row(original)
	if row.is_empty():
		fail("no row of free tiles on the Crossroads map for three kegs and an attacker")
		return
	var staged_map: CombatMapDefinition = _with_kegs(map, row)
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if (
			staged_map == null
			or staged == null
			or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD)
	):
		fail("the staged solo run couldn't reach a Standard combat on the keg map")
		if staged != null:
			staged.close()
		return
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		fail("the staged keg battle couldn't be requested")
		staged.close()
		return
	request.pool = [staged_map]
	var battle: CombatEncounter = staged.begin_battle(request)
	if battle == null:
		fail("the staged keg battle couldn't begin")
		staged.close()
		return
	var session: CombatSession = battle.get_session(0)
	var kegs: PackedStringArray = _kegs_on(session, row)
	if kegs.size() != TIERS.size():
		fail("the staged map placed %d of its %d kegs" % [kegs.size(), TIERS.size()])
		staged.close()
		return
	var attacker: String = _move_attacker(session, row[row.size() - 1] + Vector2i.DOWN)
	note("keg tiers: kegs of tiers 1, 2, 3 at %s on a copy of Crossroads; %s" % [
		row, "an attacker moved beside the tier 3" if not attacker.is_empty()
		else "no unit attacks at range 1, so no forecast",
	])
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var view: BattleView = battle_view()
	var controller: BattleController = battle_controller()
	settle(view)
	controller.request_start()
	settle(view)
	await frames(SETTLE_FRAMES)
	session = view.get_session()
	await _row_and_hover_shots(session, view, controller, kegs)
	await _detail_shot(controller, kegs[kegs.size() - 1])
	if not attacker.is_empty():
		await _forecast_shots(session, view, controller, attacker, kegs[kegs.size() - 1])
	staged.close()


# The row with the cursor on the middle keg, then the cursor on each keg for its hover panel. The
# board is settled before each: the HUD redraws its panels only once nothing plays (a Vanguard's
# Block number can still be rising).
func _row_and_hover_shots(
		session: CombatSession,
		view: BattleView,
		controller: BattleController,
		kegs: PackedStringArray
) -> void:
	controller.move_cursor(session.state.tile_of(kegs[1]))
	settle(view)
	await frames(SETTLE_FRAMES)
	await capture("keg_tiers_side_by_side")
	for i: int in kegs.size():
		controller.move_cursor(session.state.tile_of(kegs[i]))
		settle(view)
		await frames(SETTLE_FRAMES)
		await capture("keg_tier_%d_hover" % [TIERS[i]])


# The tier 3 keg's unit detail, which names its tier and its splash; closed after.
func _detail_shot(controller: BattleController, keg_id: String) -> void:
	if not controller.request_unit_detail(keg_id):
		fail("the tier 3 keg's unit detail didn't open")
		return
	await frames(SETTLE_FRAMES)
	await capture("keg_tier_3_detail")
	while controller.step_back():
		await tree.process_frame
	await frames(SETTLE_FRAMES)


# attacker_id's action menu on its own tile, Demolish, the tier 3 keg as the target (its blast
# drawn), then its forecast; backs out after, as 345_battle_object_attack does.
func _forecast_shots(
		session: CombatSession,
		view: BattleView,
		controller: BattleController,
		attacker_id: String,
		keg_id: String
) -> void:
	var tile: Vector2i = session.state.tile_of(attacker_id)
	controller.confirm_tile(tile)
	controller.confirm_tile(tile)
	settle(view)
	await frames(SETTLE_FRAMES)
	var host: PanelHost = scene().get_node(^"%PanelHost")
	var menu: ActionMenu = host.top() as ActionMenu
	if menu != null:
		var options: Array[TurnInputModel.ActionOption] = menu.get_options()
		for i: int in options.size():
			if options[i].kind == TurnInputModel.ActionKind.DEMOLISH:
				menu.get_rows()[i].pressed.emit()
				break
	var list: TargetList = controller.get_target_list()
	if list == null or list.index_of(keg_id) < 0:
		fail("keg tiers: the tier 3 keg isn't a Demolish target of %s" % [attacker_id])
	else:
		for _i: int in MAX_CYCLES:
			if list.current().target_id == keg_id:
				break
			controller.cycle_target(true)
		await frames(SETTLE_FRAMES)
		await capture("keg_tier_3_target")
		controller.confirm_tile(session.state.tile_of(keg_id))
		await frames(SETTLE_FRAMES)
		await capture("keg_tier_3_forecast")
	while controller.step_back():
		await tree.process_frame
	settle(view)
	await frames(SETTLE_FRAMES)


# Three keg tiles KEG_STEP apart in one row and the tile below the last, for an attacker: each on
# standable ground with no marker, and no object spot beside a keg (no chain, no blocked door);
# the row whose attacker tile is nearest a deployment tile. Empty when the map has none.
func _keg_row(layout: MapLayout) -> Array[Vector2i]:
	var grid: MapGrid = MapGrid.new(layout)
	var marked: Dictionary[Vector2i, bool] = {}
	for marker: MapLayout.Marker in layout.markers:
		marked[marker.tile] = true
	var objects: Array[Vector2i] = layout.tiles_of(MapLayout.MarkerKind.OBJECT_SPOT)
	var deployment: Array[Vector2i] = layout.tiles_of(MapLayout.MarkerKind.DEPLOYMENT)
	var best: Array[Vector2i] = []
	var best_gap: int = -1
	for start: Vector2i in layout.tiles():
		var row: Array[Vector2i] = []
		for i: int in TIERS.size():
			row.append(start + Vector2i(KEG_STEP * i, 0))
		var attacker: Vector2i = row[row.size() - 1] + Vector2i.DOWN
		var fits: bool = _is_free(grid, marked, attacker)
		for tile: Vector2i in row:
			fits = fits and _is_free(grid, marked, tile) and _nearest(grid, tile, objects) != 1
		if not fits:
			continue
		var gap: int = _nearest(grid, attacker, deployment)
		if best_gap < 0 or gap < best_gap:
			best_gap = gap
			best = row
	return best


# Whether tile is on the map, standable on foot and holds no marker.
func _is_free(grid: MapGrid, marked: Dictionary[Vector2i, bool], tile: Vector2i) -> bool:
	return (
			grid.layout.has_tile(tile)
			and not marked.has(tile)
			and grid.can_stand(tile, CombatGrid.MovementType.DEFAULT)
	)


func _nearest(grid: MapGrid, from: Vector2i, tiles: Array[Vector2i]) -> int:
	var nearest: int = -1
	for tile: Vector2i in tiles:
		var gap: int = grid.distance(from, tile)
		if nearest < 0 or gap < nearest:
			nearest = gap
	return nearest


# A copy of map whose scene has a MapMarker keg of each of TIERS on row, in order; null when the
# scene can't be packed.
func _with_kegs(map: CombatMapDefinition, row: Array[Vector2i]) -> CombatMapDefinition:
	var root: Node = map.scene.instantiate()
	var terrain: TileMapLayer = root.get_node_or_null(NodePath(MapLoader.TERRAIN_LAYER))
	if terrain == null:
		root.free()
		return null
	for i: int in row.size():
		var keg: MapMarker = MapMarker.new()
		keg.name = "CaptureKegTier%d" % [TIERS[i]]
		keg.kind = MapMarker.Kind.POWDER_KEG
		keg.keg_tier = TIERS[i]
		keg.position = terrain.transform * terrain.map_to_local(row[i])
		root.add_child(keg)
		keg.owner = root
	var packed: PackedScene = PackedScene.new()
	var err: Error = packed.pack(root)
	root.free()
	if err != OK:
		return null
	var copy: CombatMapDefinition = map.duplicate() as CombatMapDefinition
	if copy == null:
		return null
	copy.scene = packed
	return copy


# The kegs on row's tiles, in row order.
func _kegs_on(session: CombatSession, row: Array[Vector2i]) -> PackedStringArray:
	var found: PackedStringArray = []
	for tile: Vector2i in row:
		for placed: MapState.ObjectState in session.state.map.objects_at(tile):
			if placed.kind == MapLayout.ObjectKind.POWDER_KEG:
				found.append(placed.id)
	return found


# Moves seat 0's first unit that attacks at range 1 onto tile, before the board draws it (the
# battle hasn't started, so no unit is acting yet); its id, or empty when none can or the tile is
# taken.
func _move_attacker(session: CombatSession, tile: Vector2i) -> String:
	var state: CombatState = session.state
	if not state.occupant_at(tile).is_empty():
		return ""
	for unit_id: String in state.units_of(CombatFact.CombatSide.PLAYER):
		if state.seat_of(unit_id) != 0:
			continue
		var held: CombatState.WeaponStats = state.equipped_weapon(unit_id)
		if held == null or held.is_staff():
			continue
		var sheet: StatSheet = session.stats(unit_id)
		if sheet.get_int(CombatValue.Key.RANGE_MIN) > 1:
			continue
		state.move_unit(unit_id, tile)
		return unit_id
	return ""


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone, as after the
# pick (499_sapper_and_sticks' own).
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


# Puts run inside the first node of type reached from floor 1, breadth first, as 460 and 496-499
# do. False when the map has none.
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
