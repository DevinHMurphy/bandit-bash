# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_sapper_and_sticks.gd
# Author:
# Created:  November 29, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The Sapper on the board and the right stick's hints, on a seeded solo run standing in for the run
## in CampaignService, as 499_hint_bars' is, which saves nothing. A Standard combat on the Watch
## Post map with a Sapper added on a lever: its chip pointed at, its description's action row its
## plan and follow-up as one line (staged as "Pull the lever, then attack <unit>" where the AI's own
## has none), then the danger zone with the doors its lever moves outlined, a door's tile panel
## warning. Then the event log opened, its hints (View → Close; Scroll only once the log scrolls) by
## an Xbox and a PlayStation pad. The phase banner is hidden, as it covers the top row. The run
## comes back after, so the next group starts on the map as 499_hint_bars left it. Runs after
## 499_hint_bars by name, before 500.[br]
## Needs: the map, as the hint bar shots leave it (499_hint_bars).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const MAP_PATH: String = "res://maps/standard/watch_post.tres"
const FACTION: String = "mercenary"
const HELPER_PATH: NodePath = ^"/root/InputHelper"
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

# The Sapper added to the staged battle; a capture id, not one the run mints.
const SAPPER_ID: String = "capture_sapper"
const SAPPER_CLASS: String = "sapper"


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the Sapper and stick shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _sapper_shots()
	node(^"CampaignService").set(&"session", solo)
	_set_family("keyboard")
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _sapper_shots() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("the staged solo run couldn't reach a Standard combat")
		if staged != null:
			staged.close()
		return
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	var map: CombatMapDefinition = load(MAP_PATH) as CombatMapDefinition
	if request == null or map == null:
		fail("the staged Watch Post battle couldn't be requested")
		staged.close()
		return
	request.pool = [map]
	var battle: CombatEncounter = staged.begin_battle(request)
	if battle == null or not _add_sapper(battle.get_session(0)):
		fail("the staged Watch Post battle couldn't begin with a Sapper on a lever")
		staged.close()
		return
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var view: BattleView = battle_view()
	var controller: BattleController = battle_controller()
	settle(view)
	controller.request_start()
	settle(view)
	await frames(SETTLE_FRAMES)
	# The phase start's banner covers the map's top row, where the enemies' chips stand.
	(scene().call(&"get_hud") as BattleHud).get_phase_banner().visible = false
	note("Sapper shots: the phase banner hidden, as it covers the top row")
	var session: CombatSession = view.get_session()
	await _hover_shot(session, view, controller)
	await _door_shot(session, controller)
	await _stick_shots(controller)
	staged.close()


# The Sapper's chip pointed at, its description's action row its plan and what it does after.
func _hover_shot(session: CombatSession, view: BattleView, controller: BattleController) -> void:
	var model: IntentViewModel = IntentViewModel.build(session, session.intents, false)
	var entry: IntentViewModel.Entry = model.entry_of(SAPPER_ID)
	var intent: EnemyIntent = null if session.intents == null else session.intents.intent_of(
			SAPPER_ID
	)
	if entry != null and (intent == null or intent.follow_up == null):
		entry.action_line = IntentViewModel.action_lines(session, _lever_then_attack(session))[0]
		note("Sapper hover: its own plan has no follow-up here, so its action row is staged")
	controller.move_cursor(session.state.tile_of(SAPPER_ID))
	controller.intent_display.show_intents(model, view.tile_to_position)
	controller.intent_display.point_at(SAPPER_ID)
	await frames(SETTLE_FRAMES)
	await capture("sapper_hover")
	controller.intent_display.point_at("")


# The danger zone on, its doors outlined: the cursor on the first door so the tile panel warns,
# then on the Sapper, so the cursor doesn't cover the door's outline.
func _door_shot(session: CombatSession, controller: BattleController) -> void:
	controller.toggle_danger_zone()
	var doors: Array[Vector2i] = []
	if session.intents != null and session.intents.danger != null:
		doors.assign(session.intents.danger.doors.keys())
	doors.sort_custom(MapLayout.is_before)
	if doors.is_empty():
		fail("the Sapper's lever moves no door on the staged board")
		return
	controller.move_cursor(doors[0])
	await frames(SETTLE_FRAMES)
	await capture("sapper_door_marks")
	controller.move_cursor(session.state.tile_of(SAPPER_ID))
	await frames(SETTLE_FRAMES)
	await capture("sapper_door_marks_outline")
	controller.toggle_danger_zone()


# The event log open, its hints by an Xbox pad and a PlayStation pad.
func _stick_shots(controller: BattleController) -> void:
	if not controller.request_event_log():
		fail("the event log didn't open for the stick hint shots")
		return
	for device: String in ["xbox", "playstation"]:
		_set_family(device)
		await frames(SETTLE_FRAMES)
		await capture("stick_hints_event_log_%s" % [device])
	_set_family("keyboard")
	controller.request_event_log()
	await frames(SETTLE_FRAMES)


# The Sapper's lever pull, then an attack on the first player unit, as an intent.
static func _lever_then_attack(session: CombatSession) -> EnemyIntent:
	var lever_id: String = ""
	for lever: MapState.ObjectState in session.state.map.objects_of(MapLayout.ObjectKind.LEVER):
		if lever.tile == session.state.tile_of(SAPPER_ID):
			lever_id = lever.id
	var intent: EnemyIntent = _intent_of(EnemyPlan.Kind.USE_OBJECT, lever_id)
	intent.follow_up = _intent_of(
			EnemyPlan.Kind.ATTACK, session.state.units_of(CombatFact.CombatSide.PLAYER)[0]
	)
	return intent


static func _intent_of(kind: EnemyPlan.Kind, target_id: String) -> EnemyIntent:
	var plan: EnemyPlan = EnemyPlan.new()
	plan.actor_id = SAPPER_ID
	plan.kind = kind
	plan.target_id = target_id
	var intent: EnemyIntent = EnemyIntent.new()
	intent.unit_id = SAPPER_ID
	intent.plan = plan
	intent.target_id = target_id
	intent.kind = (
			EnemyIntent.Kind.ATTACK if kind == EnemyPlan.Kind.ATTACK
			else EnemyIntent.Kind.USE_OBJECT
	)
	return intent


# Loads a Sapper with its class's weapon onto the first free lever of a door group on session's
# map, and plans the intents again. False when there is none.
func _add_sapper(session: CombatSession) -> bool:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var lever_tile: Vector2i = CombatFact.NO_TILE
	for lever: MapState.ObjectState in session.state.map.objects_of(MapLayout.ObjectKind.LEVER):
		if lever.group_id >= 0 and session.state.occupant_at(lever.tile).is_empty():
			lever_tile = lever.tile
			break
	var definition: EnemyClassDefinition = catalog.enemy_class(SAPPER_CLASS)
	if lever_tile == CombatFact.NO_TILE or definition == null:
		return false
	var weapon_id: String = "item:%s" % [SAPPER_ID]
	var unit: UnitInstance = UnitInstance.new(SAPPER_ID, SAPPER_CLASS)
	unit.weapon_id = weapon_id
	var items: Dictionary[String, ItemInstance] = {
		weapon_id: ItemInstance.new(weapon_id, definition.starting_weapon_id),
	}
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(catalog, unit, items, ENEMY, -1, session.ids)
	for weapon: CombatState.WeaponStats in loaded.weapons:
		session.state.add_weapon(weapon)
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = lever_tile
	session.add_unit(loaded.state, loaded.bases)
	# Named as a minted unit and item are, so its panel reads as any enemy's.
	session.ids.set_label(SAPPER_ID, definition.display_name)
	var weapon: ItemDefinition = catalog.item(definition.starting_weapon_id)
	if weapon != null:
		session.ids.set_label(weapon_id, weapon.display_name)
	Intents.refresh(session, catalog)
	note("Sapper shots: a Sapper added on the lever at %s of the staged Watch Post battle" % [
		lever_tile,
	])
	return loaded.problems.is_empty()


# Tells the device adapters the family in use, as the addon does when a device is pressed.
func _set_family(device: String) -> void:
	var helper: Node = node(HELPER_PATH) if tree.root.has_node(HELPER_PATH) else null
	if helper != null:
		helper.emit_signal(&"device_changed", device, -1 if device == "keyboard" else 0)


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone, as after the
# pick.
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
