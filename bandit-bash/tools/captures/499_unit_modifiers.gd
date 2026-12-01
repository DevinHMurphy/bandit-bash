# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_unit_modifiers.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The modifier row under the HP bar (RF-063) on a seeded solo run standing in for the run in
## CampaignService, which saves nothing, as 499_stance_detail's is. A Standard combat begins; its
## first player unit is given the Hakkapel's Charge with 3 tiles moved (a conditional modifier, on
## now), and its second the timed modifiers of Haunted, the Bloodied Banner, the Champion's Belt
## and the Hunter's Horn through their facts as they play, so its row overflows and scrolls. Shots:
## the one icon, the several at the row's start and scrolled to its end, a tooltip open, and the
## second unit's detail listing them. The run comes back after, so the next group starts on the
## map as 499_stance_detail left it. Runs after 499_stance_detail by name, before 500.[br]
## Needs: the map, as the Stance detail shot leaves it (499_stance_detail).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# The conditional modifier staged on the first unit: the Hakkapel's Charge, with tiles moved.
const CHARGE_TYPE: String = "hakkapel"
const CHARGE_EFFECT: String = "charge"
const TILES_MOVED: int = 3

# The heirlooms and curse whose timed modifiers the second unit is given, in order.
const TIMED_SOURCES: PackedStringArray = [
	"haunted", "bloodied_banner", "champions_belt", "hunters_horn",
]

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the modifier row shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _modifier_shots()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _modifier_shots() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("the staged solo run couldn't reach a Standard combat")
		if staged != null:
			staged.close()
		return
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null or staged.begin_battle(request) == null:
		fail("the staged Standard combat couldn't begin")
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
	var session: CombatSession = view.get_session()
	var units: PackedStringArray = session.state.units_of(PLAYER)
	if units.size() < 2:
		fail("the staged army has fewer than two units on the map")
		staged.close()
		return
	var one: String = units[0]
	var several: String = units[1]
	_stage_charge(session, one)
	_stage_timed(session, several)
	settle(view)
	view.get_info_layer().refresh_modifiers()
	note("modifier row: %s staged with Charge (%d tiles moved), %s with %s" % [
		BattleText.name_of(session, one), TILES_MOVED, BattleText.name_of(session, several),
		", ".join(TIMED_SOURCES),
	])
	controller.move_cursor(session.state.tile_of(one))
	await frames(SETTLE_FRAMES)
	await capture("unit_modifiers_one")
	controller.move_cursor(session.state.tile_of(several))
	await frames(SETTLE_FRAMES)
	var token: UnitToken = view.token_of(several)
	var row: ModifierRow = token.info.get_modifier_row() if token != null else null
	if row == null or not row.is_scrolling():
		fail("the second unit's modifier row doesn't scroll (%d icons)" % [
			0 if row == null else row.get_icons().size(),
		])
		staged.close()
		return
	row.set_scroll(0.0)
	await frames(SETTLE_FRAMES)
	await capture("unit_modifiers_several")
	row.set_scroll(row.get_scroll_range())
	await frames(SETTLE_FRAMES)
	await capture("unit_modifiers_scrolled")
	view.get_info_layer().point_at(row.get_icons()[0])
	await frames(SETTLE_FRAMES)
	await capture("unit_modifiers_tooltip")
	view.get_info_layer().point_at(null)
	if controller.request_unit_detail(several):
		await frames(SETTLE_FRAMES)
		await capture("unit_modifiers_detail")
		controller.step_back()
		await frames(SETTLE_FRAMES)
	else:
		fail("the second unit's detail didn't open")
	staged.close()


# Gives unit_id the Hakkapel's Charge as its own trait, with TILES_MOVED tiles moved this turn.
func _stage_charge(session: CombatSession, unit_id: String) -> void:
	var hakkapel: UnitTypeDefinition = EffectCatalog.unit_type(CHARGE_TYPE)
	var charge: EffectDefinition = null
	if hakkapel != null:
		for effect: EffectDefinition in hakkapel.effects:
			if effect != null and effect.id == CHARGE_EFFECT:
				charge = effect
	if charge == null:
		fail("no %s effect on the %s" % [CHARGE_EFFECT, CHARGE_TYPE])
		return
	var label: String = hakkapel.trait_name
	session.engine.register(EffectInstance.new(
			session.ids.next_effect_id(label), charge,
			EffectOwner.for_unit(unit_id, session.state.seat_of(unit_id), PLAYER),
			Modifier.SourceKind.UNIT_TRAIT, label,
	))
	session.state.unit(unit_id).tiles_moved = TILES_MOVED


# Gives unit_id each TIMED_SOURCES entry's first timed modifier through the engine, its facts
# queued for the board to play.
func _stage_timed(session: CombatSession, unit_id: String) -> void:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var mark: int = session.engine.fact_log.size()
	for source_id: String in TIMED_SOURCES:
		for instance: EffectInstance in Loadout.heirloom_effects(
				catalog, source_id, session.state.seat_of(unit_id), session.ids
		):
			session.engine.register(instance)
			for index: int in instance.definition.operations.size():
				var timed: AddTimedModifier = (
						instance.definition.operations[index] as AddTimedModifier
				)
				if timed == null:
					continue
				session.engine.add_timed_modifier(unit_id, Modifier.new(
						timed.key, timed.mode, timed.value, instance.source_kind,
						instance.instance_id, instance.label,
				), timed.end, timed.uses, instance.instance_id, index)
				break
	session.playback.enqueue(session.engine.fact_log.slice(mark))


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone, as after the
# pick (499_stance_detail's form).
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
