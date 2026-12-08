# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzz_rework_forecast.gd
# Author:
# Created:  December 1, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The combat rework's battle UI (profiles-and-defense.md) on a seeded solo run standing in for the
## run in CampaignService, which saves nothing, as 499_x_token_slots' does. In its Standard combat a
## melee player unit is stood beside an enemy in the state (said in a NOTE; the tokens stay), and
## its weapon and the enemy's Stance, Block and DEF set per shot: forecasts, picked as the player
## picks them so targeting docks, with a Smash and a counter at risk, a Slip into armor, and a counter cancelled for certain with the crit line; the
## unit detail; an enemy's profile mark tooltip; the tile info as a Camp's; the board key; the
## Off-balance beat from played facts; and the Armory compare of a dagger and a sword. The run comes
## back after, so the next group starts on the map. Runs after 499_zz_rework_keywords by name.[br]
## Needs: the map, as 499_zz_rework_keywords leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"
const COMPARISON_SCENE: PackedScene = preload("res://ui/campaign/item_comparison.tscn")

# Above the pause menu's layer 10 and every other screen layer, for the Armory compare's panel.
const TOP_LAYER: int = 20

# Frames the Off-balance beat may take to play.
const BEAT_FRAMES: int = 240

# The enemy's DEF for the Slip shot: past any weapon's damage, so armor takes the hit whole.
const THICK_DEF: float = 40.0

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the rework shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	var staged: CampaignSession = _staged_battle()
	if staged != null:
		await _battle_shots()
		staged.close()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	await _armory_compare_shot()
	return router_screen() == SCREEN_MAP


# Every battle shot on the staged combat.
func _battle_shots() -> void:
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var view: BattleView = battle_view()
	var controller: BattleController = battle_controller()
	settle(view)
	controller.request_start()
	settle(view)
	await frames(SETTLE_FRAMES)
	var hud: BattleHud = scene().call(&"get_hud")
	hud.get_phase_banner().visible = false
	var session: CombatSession = view.get_session()
	var pair: PackedStringArray = _beside_pair(session)
	if pair.is_empty():
		fail("rework: no melee player unit could stand beside an enemy that counters it")
		return
	var actor: String = pair[0]
	var target: String = pair[1]
	note("rework: %s stood beside %s in the state; its weapon, the enemy's Stance, Block and DEF "
			% [BattleText.name_of(session, actor), BattleText.name_of(session, target)]
			+ "set per shot")
	controller.move_cursor(session.state.tile_of(target))
	await frames(SETTLE_FRAMES)
	await _forecast_shots(controller, session, actor, target)
	await _detail_shot(controller, session, actor)
	await _mark_shot(view, target)
	await _terrain_shot(hud)
	await _board_key_shot()
	await _beat_shot(view, session, actor, target)


# Three forecasts of actor's attack on target: a Power weapon into Block with the counter at risk;
# a Nimble one into armor that takes it whole; the target Exposed, its counter cancelled for
# certain and the crit line shown.
func _forecast_shots(
		controller: BattleController, session: CombatSession, actor: String, target: String
) -> void:
	var held: CombatState.WeaponStats = session.state.equipped_weapon(actor)
	var stance_max: int = session.stats(target).get_int(CombatValue.Key.STANCE_MAX)
	held.profile = WeaponProfile.Profile.POWER
	session.state.set_stance(target, 1)
	session.engine.gain_block(target, 5.0)
	await _forecast(controller, session, actor, target, "rework_forecast_smash")
	held.profile = WeaponProfile.Profile.NIMBLE
	session.state.set_block(target, 0)
	session.state.set_stance(target, maxi(stance_max, 2))
	var def: float = session.stats(target).get_value(CombatValue.Key.DEF)
	session.engine.set_base(target, CombatValue.Key.DEF, THICK_DEF)
	await _forecast(controller, session, actor, target, "rework_forecast_slip")
	session.engine.set_base(target, CombatValue.Key.DEF, def)
	held.crit = 30
	session.state.load_bases(session.engine, actor)
	session.state.set_stance(target, 0)
	await _forecast(controller, session, actor, target, "rework_forecast_cancelled_crit")
	session.state.set_stance(target, stance_max)


# Opens the forecast of actor's attack on target as the player does (the unit selected where it
# stands, Attack, the target made current and accepted), so targeting docks; shoots it, backs out.
func _forecast(
		controller: BattleController,
		session: CombatSession,
		actor: String,
		target: String,
		shot_name: String
) -> void:
	var tile: Vector2i = session.state.tile_of(actor)
	controller.move_cursor(tile)
	controller.confirm_tile(tile)
	controller.confirm_tile(tile)
	var menu: ActionMenu = controller.panel_host.top() as ActionMenu
	if menu != null and menu.is_legal(ActionMenu.Slot.ATTACK):
		menu.choose(ActionMenu.Slot.ATTACK)
		await frames(SETTLE_FRAMES)
	var list: TargetList = controller.get_target_list()
	var at: Vector2i = session.state.tile_of(target)
	if list != null:
		for _i: int in list.size():
			if list.current().tile == at:
				break
			controller.cycle_target(true)
		controller.confirm_tile(at)
		await frames(SETTLE_FRAMES)
	if controller.get_stage() == BattleController.Stage.CONFIRM:
		await capture(shot_name)
	else:
		fail("rework: %s's forecast didn't open" % [shot_name])
	while controller.step_back():
		pass
	await frames(SETTLE_FRAMES)


func _detail_shot(controller: BattleController, session: CombatSession, actor: String) -> void:
	var view: UnitDetailViewModel = UnitDetailViewModel.build(session, actor)
	controller.panel_host.open(controller.unit_detail_scene, view)
	await frames(SETTLE_FRAMES)
	await capture("rework_unit_detail")
	controller.panel_host.back()
	await frames(SETTLE_FRAMES)


func _mark_shot(view: BattleView, target: String) -> void:
	var layer: UnitInfoLayer = view.get_info_layer()
	var info: UnitInfo = layer.info_of(target)
	if info == null:
		fail("rework: the enemy has no info for its mark's tooltip")
		return
	layer.point_at_mark(info.get_profile_mark())
	await frames(SETTLE_FRAMES)
	await capture("rework_mark_tooltip")
	layer.point_at_mark(null)


# The HUD's tile info drawn as a Camp's (said in a NOTE): no Camp stands on the staged map.
func _terrain_shot(hud: BattleHud) -> void:
	var camp: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("camp")
	)
	var tile: HudViewModel.TileView = HudViewModel.TileView.new()
	tile.is_on_map = true
	tile.terrain_name = HudViewModel.terrain_name("camp")
	tile.avoid = camp.bonus.avoid
	tile.defense = camp.bonus.defense
	tile.resistance = camp.bonus.resistance
	hud.get_terrain_card().show_tile(tile)
	note("rework: the terrain card drawn as a Camp's")
	await frames(2)
	await capture("rework_terrain_camp")


func _board_key_shot() -> void:
	var pause: Node = scene().get_node(^"PauseMenu")
	pause.call(&"open")
	pause.call(&"open_board_key")
	await frames(SETTLE_FRAMES)
	await capture("rework_board_key")
	pause.call(&"close")
	await frames(SETTLE_FRAMES)


# actor hits target, Exposing it before its counter: the facts the exchange records, played on
# the board, shot as "Off-balance" rises.
func _beat_shot(view: BattleView, session: CombatSession, actor: String, target: String) -> void:
	var shown: Array[bool] = [false]
	var on_shown: Callable = func(_unit_id: String, style: DamageNumber.Style) -> void:
		if style == DamageNumber.Style.OFF_BALANCE:
			shown[0] = true
	view.number_shown.connect(on_shown)
	var stance: int = view.token_of(target).stance
	# The target's counter, turn 1 of the order, which Off-balance skips.
	var cancelled: CombatFact = _fact(CombatFact.Kind.COUNTER_CANCELLED, target, actor)
	cancelled.key = 1
	var facts: Array[CombatFact] = [
		_fact(CombatFact.Kind.BEFORE_COMBAT, actor, target),
		_fact(CombatFact.Kind.BEFORE_COMBAT, target, actor),
		_fact(CombatFact.Kind.ATTACK_MADE, actor, target),
		_fact(CombatFact.Kind.HIT_TAKEN, target, actor, 1),
		_damage(target, actor, 1),
		_fact(CombatFact.Kind.STANCE_CHANGED, target, actor, -stance),
		_fact(CombatFact.Kind.EXPOSED, target, actor),
		cancelled,
		_fact(CombatFact.Kind.AFTER_COMBAT, actor, target),
		_fact(CombatFact.Kind.AFTER_COMBAT, target, actor),
	]
	session.playback.enqueue(facts)
	for _frame: int in BEAT_FRAMES:
		if shown[0]:
			break
		await tree.process_frame
	view.number_shown.disconnect(on_shown)
	if not shown[0]:
		fail("rework: the Off-balance beat didn't play")
		return
	note("rework: the Off-balance beat from staged facts (a 1-damage hit Exposing the enemy)")
	await frames(6)
	await capture("rework_off_balance_beat")
	settle(view)


# The Armory's compare of a dagger held against a sword offered, on its own panel over the map.
func _armory_compare_shot() -> void:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var dagger: WeaponDefinition = null
	var sword: WeaponDefinition = null
	for definition: ItemDefinition in ItemPools.items_of(catalog, [EffectCatalog.Kind.WEAPON]):
		var weapon: WeaponDefinition = definition as WeaponDefinition
		if weapon == null:
			continue
		if weapon.weapon_type == ContentIds.WEAPON_DAGGER and dagger == null:
			dagger = weapon
		elif weapon.weapon_type == ContentIds.WEAPON_SWORD and sword == null:
			sword = weapon
	if dagger == null or sword == null:
		fail("rework: no dagger and sword in the catalog for the compare")
		return
	var held: ItemInstance = ItemInstance.new("held_dagger", dagger.id)
	var rows: Array[ArmoryModel.Row] = ArmoryModel.comparison_rows(held, sword, catalog)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = TOP_LAYER
	var frame: PanelContainer = PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
	frame.grow_vertical = Control.GROW_DIRECTION_BOTH
	var comparison: ItemComparison = COMPARISON_SCENE.instantiate()
	frame.add_child(comparison)
	layer.add_child(frame)
	tree.root.add_child(layer)
	comparison.show_comparison(dagger.display_name, sword.display_name, rows)
	note("rework: the Armory compare on its own panel over the map")
	await frames(SETTLE_FRAMES)
	await capture("rework_armory_compare")
	layer.queue_free()
	await frames(2)


# A melee player unit and an enemy that counters it, the player unit stood on a free tile beside
# the enemy in the state; empty when none can.
func _beside_pair(session: CombatSession) -> PackedStringArray:
	var state: CombatState = session.state
	for actor: String in state.units_of(PLAYER):
		var held: CombatState.WeaponStats = state.equipped_weapon(actor)
		if held == null or held.is_staff() or held.range_min > 1:
			continue
		for target: String in state.units_of(ENEMY):
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var beside: Vector2i = state.tile_of(target) + step
				if state.grid.step(beside, Vector2i.ZERO) == CombatFact.NO_TILE:
					continue
				var standing: String = state.occupant_at(beside)
				if not standing.is_empty() and standing != actor:
					continue
				var from: Vector2i = state.tile_of(actor)
				state.move_unit(actor, beside)
				var order: PackedStringArray = ExchangeResolver.turn_order(
						session.engine, state, actor, target
				)
				if order.has(target):
					return PackedStringArray([actor, target])
				state.move_unit(actor, from)
	return PackedStringArray()


# A new solo run inside a combat at its first Standard node, set as CampaignService's session;
# null, with a FAIL line, when it can't begin.
func _staged_battle() -> CampaignSession:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("rework: the staged run couldn't reach a Standard node")
		if staged != null:
			staged.close()
		return null
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null or staged.begin_battle(request) == null:
		fail("rework: the staged battle couldn't begin")
		staged.close()
		return null
	node(^"CampaignService").set(&"session", staged)
	return staged


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone, as after the
# pick (499_worst_case_hud's form).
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
# 499_worst_case_hud stages one. False when the map has none.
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


static func _fact(
		kind: CombatFact.Kind, actor: String, target: String = "", amount: int = 0,
) -> CombatFact:
	var fact: CombatFact = CombatFact.new(kind, actor, target)
	fact.amount = amount
	return fact


static func _damage(struck: String, source: String, to_hp: int) -> CombatFact:
	var fact: CombatFact = _fact(CombatFact.Kind.DAMAGE_TAKEN, struck, source, to_hp)
	fact.hp_amount = to_hp
	fact.source = CombatFact.Source.ATTACK
	return fact
