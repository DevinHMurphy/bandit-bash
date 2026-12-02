# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzz_rule_keywords.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The profile rules' keywords (keywords.md) on a seeded solo run standing in for the run in
## CampaignService, which saves nothing, as 499_zzz_rework_forecast's does: the unit detail's
## weapon row with key focus showing its keywords' column, then a hover on the rule's name alone;
## the board key, then with its Power row focused; and a player mark's tooltip with its keywords'
## column. Each NOTE line gives the measured fit: every row and column inside its frame and the
## screen. The run comes back after, so the next group starts on the map. Runs after
## 499_zzz_rework_forecast by name.[br]
## Needs: the map, as 499_zzz_rework_forecast leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("rule keywords: the shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	var staged: CampaignSession = _staged_battle()
	if staged != null:
		await _battle_shots()
		staged.close()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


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
	var unit_id: String = _ruled_player(session)
	if unit_id.is_empty():
		fail("rule keywords: no player unit holds a weapon")
		return
	await _detail_shots(controller, session, unit_id)
	await _board_key_shots()
	await _mark_shot(view, unit_id)


# The weapon row focused by key (its keywords' column), then a hover on the rule's name alone.
func _detail_shots(
		controller: BattleController, session: CombatSession, unit_id: String
) -> void:
	var view: UnitDetailViewModel = UnitDetailViewModel.build(session, unit_id)
	controller.panel_host.open(controller.unit_detail_scene, view)
	await frames(SETTLE_FRAMES)
	var panel: UnitDetailPanel = controller.panel_host.top() as UnitDetailPanel
	if panel == null:
		fail("rule keywords: the unit detail didn't open")
		return
	var row: DetailGearRow = panel.get_node(^"%WeaponRow") as DetailGearRow
	var text: EffectText = row.get_effect_text()
	row.grab_focus()
	await frames(SETTLE_FRAMES)
	_note_fit("detail weapon row", row.get_global_rect(), panel.get_popup_rect())
	_note_fit("detail rule text", text.get_global_rect(), row.get_global_rect())
	_note_fit("detail keyword column", text.get_tooltip_column().get_global_rect(), _screen())
	await capture("rule_keywords_detail_focus")
	panel.get_close_button().grab_focus()
	await frames(2)
	var id: String = EffectTerms.KEYWORD_IDS.get(view.weapon.rule_name, "")
	text.meta_hover_started.emit(id)
	await frames(SETTLE_FRAMES)
	_note_fit("detail rule-name tooltip", text.get_tooltip_column().get_global_rect(), _screen())
	await capture("rule_keywords_detail_hover")
	text.meta_hover_ended.emit(id)
	controller.panel_host.back()
	await frames(SETTLE_FRAMES)


# The key as it opens, Back focused; then its Power row focused, its keywords' column open.
func _board_key_shots() -> void:
	var pause: Node = scene().get_node(^"PauseMenu")
	pause.call(&"open")
	pause.call(&"open_board_key")
	await frames(SETTLE_FRAMES)
	var key: BoardKey = pause.call(&"get_board_key")
	if key == null:
		fail("rule keywords: the battle's pause menu has no board key")
		pause.call(&"close")
		return
	var panel: Rect2 = (pause.get_node(^"%Panel") as Control).get_global_rect()
	_note_fit("board key", key.get_global_rect(), panel)
	for row: BoardKeyRow in key.get_rows():
		_note_fit("board key row '%s'" % [row.get_text().left(24)], row.get_global_rect(),
				key.get_global_rect())
	await capture("rule_keywords_board_key")
	var power: BoardKeyRow = key.get_rows()[0]
	power.grab_focus()
	await frames(SETTLE_FRAMES)
	_note_fit("board key keyword column",
			power.get_effect_text().get_tooltip_column().get_global_rect(), _screen())
	await capture("rule_keywords_board_key_row")
	pause.call(&"close")
	await frames(SETTLE_FRAMES)


# unit_id's mark tooltip, the rule's keywords' column beside it.
func _mark_shot(view: BattleView, unit_id: String) -> void:
	var layer: UnitInfoLayer = view.get_info_layer()
	var info: UnitInfo = layer.info_of(unit_id)
	if info == null:
		fail("rule keywords: the unit has no info for its mark's tooltip")
		return
	layer.point_at_mark(info.get_profile_mark())
	await frames(SETTLE_FRAMES)
	var tip: GameTooltip = layer.get_tip()
	_note_fit("mark tooltip", tip.get_global_rect(), _screen())
	_note_fit("mark keyword column", tip.get_body().get_tooltip_column().get_global_rect(),
			_screen())
	await capture("rule_keywords_mark_tooltip")
	layer.point_at_mark(null)


# A NOTE with what's size and whether it lies inside frame; a FAIL when it doesn't.
func _note_fit(what: String, rect: Rect2, frame: Rect2) -> void:
	var inside: bool = frame.grow(0.5).encloses(rect)
	note("rule keywords: %s %dx%d at (%d, %d), %s its frame %dx%d" % [
		what, roundi(rect.size.x), roundi(rect.size.y), roundi(rect.position.x),
		roundi(rect.position.y), "inside" if inside else "PAST", roundi(frame.size.x),
		roundi(frame.size.y),
	])
	if not inside:
		fail("rule keywords: %s grows past its frame" % [what])


func _screen() -> Rect2:
	return tree.root.get_visible_rect()


# The first player unit with a weapon in hand, its weapon made Power (said in a NOTE) when its
# own has no rule, so the rule shows; empty when none has a weapon.
func _ruled_player(session: CombatSession) -> String:
	var fallback: String = ""
	for unit_id: String in session.state.units_of(PLAYER):
		var held: CombatState.WeaponStats = session.state.equipped_weapon(unit_id)
		if held == null or held.is_staff():
			continue
		if not ProfileMark.rule_name(held.profile).is_empty():
			return unit_id
		if fallback.is_empty():
			fallback = unit_id
	if not fallback.is_empty():
		session.state.equipped_weapon(fallback).profile = WeaponProfile.Profile.POWER
		note("rule keywords: %s's weapon made Power in the state, so its rule shows" % [
			BattleText.name_of(session, fallback),
		])
	return fallback


# A new solo run inside a combat at its first Standard node, set as CampaignService's session;
# null, with a FAIL line, when it can't begin (499_zzz_rework_forecast's form).
func _staged_battle() -> CampaignSession:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("rule keywords: the staged run couldn't reach a Standard node")
		if staged != null:
			staged.close()
		return null
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null or staged.begin_battle(request) == null:
		fail("rule keywords: the staged battle couldn't begin")
		staged.close()
		return null
	node(^"CampaignService").set(&"session", staged)
	return staged


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone.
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


# Puts run inside the first node of type reached from floor 1, breadth first over nodes.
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
