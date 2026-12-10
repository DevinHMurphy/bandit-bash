# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzzz_forecast.gd
# Author:
# Created:  December 8, 2026
# Modified: December 10, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## Targeting and the docked forecast, on a seeded solo run's Standard combat standing in for the
## run in CampaignService, which saves nothing: an attack's pick under the crosshair with the
## selected frame, unless one target snaps it to its forecast (strike, counter, crit line);
## its breakdown (Details); the target Exposed, so it can't counter (the dashed row); and a heal
## and a ward staff's forecasts. A melee unit is stood beside an enemy, a second unit beside it,
## the first hurt and the second's weapon made a staff, all in the state and noted, the board
## drawn again from it. The run comes back after, on its map. Runs after
## 499_zzzzzzzzzz_armory_guildhall by name.[br]
## Needs: the map with the throwaway run, as 499_zzzzzzzzzz_armory_guildhall leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# HP the staff's target is left on, so the heal has something to restore.
const HURT_HP: int = 5

# The staged staff's amount before Might, as the forecast tests stage one.
const STAFF_AMOUNT: int = 5

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const STEPS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the forecast shots need the map (screen %d)" % [router_screen()])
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
	(scene().call(&"get_hud") as BattleHud).get_phase_banner().visible = false
	var session: CombatSession = view.get_session()
	var pair: PackedStringArray = _beside_pair(session)
	if pair.is_empty():
		fail("forecast: no melee player unit could stand beside an enemy that counters it")
		return
	var actor: String = pair[0]
	var target: String = pair[1]
	note("forecast: %s stood beside %s in the state, the board drawn again" % [
		BattleText.name_of(session, actor), BattleText.name_of(session, target),
	])
	_redraw(view)
	await frames(SETTLE_FRAMES)
	await _attack_shots(session, controller, actor, target)
	await _no_counter_shot(session, controller, actor, target)
	await _staff_shots(session, view, controller, actor)


# The attack's pick under the crosshair, its forecast, then its breakdown.
func _attack_shots(
		session: CombatSession, controller: BattleController, actor: String, target: String
) -> void:
	if not await _pick(session, controller, actor, target):
		fail("forecast: %s's attack pick didn't open on its target" % [actor])
		return
	if controller.get_stage() == BattleController.Stage.TARGET:
		await capture("forecast_reticle")
	else:
		note("forecast_reticle: one target, so no pick; Attack went straight to its forecast")
	if await _confirm(session, controller, target):
		await capture("forecast_attack")
		controller.toggle_forecast_details()
		await frames(SETTLE_FRAMES)
		await capture("forecast_breakdown")
	else:
		fail("forecast: the attack's forecast didn't open")
	_back_out(controller)


# The target at Stance 0, Exposed: its counter cancelled for certain, the dashed row with why.
func _no_counter_shot(
		session: CombatSession, controller: BattleController, actor: String, target: String
) -> void:
	var stance: int = session.state.get_stance(target)
	session.state.set_stance(target, 0)
	note("forecast_cant_counter: %s's Stance set to 0" % [BattleText.name_of(session, target)])
	if await _pick(session, controller, actor, target) and await _confirm(
			session, controller, target
	):
		var panel: ForecastPanel = _host().top() as ForecastPanel
		if panel != null and panel.get_model().no_counter_reason.is_empty():
			note("forecast_cant_counter: the forecast still shows a counter")
		await capture("forecast_cant_counter")
	else:
		fail("forecast: the Exposed target's forecast didn't open")
	_back_out(controller)
	session.state.set_stance(target, stance)


# A second unit beside the hurt actor, its weapon a heal staff, then a Block staff: the heal and
# ward forecasts. The weapon, the HP and the tile are put back after.
func _staff_shots(
		session: CombatSession, view: BattleView, controller: BattleController, ally: String
) -> void:
	var state: CombatState = session.state
	var healer: String = ""
	var beside: Vector2i = CombatFact.NO_TILE
	for unit_id: String in TurnInputModel.acting_units(session, 0):
		if unit_id == ally:
			continue
		beside = _free_beside(state, state.tile_of(ally), unit_id)
		if beside != CombatFact.NO_TILE:
			healer = unit_id
			break
	if healer.is_empty():
		note("forecast_heal: no second unit could stand beside %s" % [ally])
		return
	var from: Vector2i = state.tile_of(healer)
	var hp: int = state.get_hp(ally)
	var held: CombatState.WeaponStats = state.equipped_weapon(healer)
	var staff: CombatState.WeaponStats.Staff = held.staff
	var amount: int = held.staff_amount
	state.move_unit(healer, beside)
	state.set_hp(ally, HURT_HP)
	note("forecast_heal: %s stood beside %s, left on %d HP; its weapon made a staff of %d" % [
		BattleText.name_of(session, healer), BattleText.name_of(session, ally), HURT_HP,
		STAFF_AMOUNT,
	])
	_redraw(view)
	var shots: Dictionary[CombatState.WeaponStats.Staff, String] = {
		CombatState.WeaponStats.Staff.HEAL: "forecast_heal",
		CombatState.WeaponStats.Staff.BLOCK: "forecast_ward",
	}
	for kind: CombatState.WeaponStats.Staff in shots:
		held.staff = kind
		held.staff_amount = STAFF_AMOUNT
		state.load_bases(session.engine, healer)
		if await _pick(session, controller, healer, ally) and await _confirm(
				session, controller, ally
		):
			await capture(shots[kind])
		else:
			fail("forecast: %s didn't open" % [shots[kind]])
		_back_out(controller)
	held.staff = staff
	held.staff_amount = amount
	state.load_bases(session.engine, healer)
	state.set_hp(ally, hp)
	state.move_unit(healer, from)
	_redraw(view)


# --- Helpers ---------------------------------------------------------------------------------


# Selects unit_id where it stands, chooses the ring's Attack wedge (Staff while one is held) and
# makes target current: true once in TARGET on it, or in CONFIRM on it when it is the only target.
func _pick(
		session: CombatSession, controller: BattleController, unit_id: String, target: String
) -> bool:
	var tile: Vector2i = session.state.tile_of(unit_id)
	controller.move_cursor(tile)
	controller.confirm_tile(tile)
	controller.confirm_tile(tile)
	var menu: ActionMenu = _host().top() as ActionMenu
	if menu == null or not menu.is_legal(ActionMenu.Slot.ATTACK):
		return false
	menu.choose(ActionMenu.Slot.ATTACK)
	await frames(SETTLE_FRAMES)
	var at: Vector2i = session.state.tile_of(target)
	if controller.get_stage() == BattleController.Stage.CONFIRM:
		return controller.get_cursor_tile() == at
	var list: TargetList = controller.get_target_list()
	if controller.get_stage() != BattleController.Stage.TARGET or list == null:
		return false
	for _i: int in list.size():
		if list.current().tile == at:
			break
		controller.cycle_target(true)
	await frames(SETTLE_FRAMES)
	return list.current().tile == at


# Accept on target's tile in TARGET: true once its forecast shows (CONFIRM), as it already does
# after a one-target snap.
func _confirm(session: CombatSession, controller: BattleController, target: String) -> bool:
	if controller.get_stage() == BattleController.Stage.CONFIRM:
		return true
	controller.confirm_tile(session.state.tile_of(target))
	await frames(SETTLE_FRAMES)
	return controller.get_stage() == BattleController.Stage.CONFIRM


func _back_out(controller: BattleController) -> void:
	while controller.step_back():
		pass


func _host() -> PanelHost:
	return scene().get_node(^"%PanelHost") as PanelHost


# Draws the board again from the state, so tokens stand on their staged tiles.
func _redraw(view: BattleView) -> void:
	view.bind(view.get_session())
	settle(view)


# A free tile beside around that unit_id may stand on; NO_TILE when none.
static func _free_beside(state: CombatState, around: Vector2i, unit_id: String) -> Vector2i:
	for step: Vector2i in STEPS:
		var beside: Vector2i = around + step
		if state.grid.step(beside, Vector2i.ZERO) == CombatFact.NO_TILE:
			continue
		var standing: String = state.occupant_at(beside)
		if standing.is_empty() or standing == unit_id:
			return beside
	return CombatFact.NO_TILE


# A melee player unit and an enemy that counters it, the player unit stood on a free tile beside
# the enemy in the state (499_zzz_rework_forecast's staging); empty when none can.
static func _beside_pair(session: CombatSession) -> PackedStringArray:
	var state: CombatState = session.state
	for actor: String in state.units_of(PLAYER):
		var held: CombatState.WeaponStats = state.equipped_weapon(actor)
		if held == null or held.is_staff() or held.range_min > 1:
			continue
		for target: String in state.units_of(ENEMY):
			var from: Vector2i = state.tile_of(actor)
			for step: Vector2i in STEPS:
				var beside: Vector2i = state.tile_of(target) + step
				if state.grid.step(beside, Vector2i.ZERO) == CombatFact.NO_TILE:
					continue
				var standing: String = state.occupant_at(beside)
				if not standing.is_empty() and standing != actor:
					continue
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
		fail("forecast: the staged run couldn't reach a Standard node")
		if staged != null:
			staged.close()
		return null
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null or staged.begin_battle(request) == null:
		fail("forecast: the staged battle couldn't begin")
		staged.close()
		return null
	node(^"CampaignService").set(&"session", staged)
	return staged


# A solo session seeded run_seed with a fresh run, its starting offers skipped, as the intents
# shots make one.
static func _new_solo(run_seed: int) -> CampaignSession:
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


# Puts run inside the first node of type reached from floor 1, breadth first. False when the map
# has none.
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
