# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzzz_action_menu.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The radial action menu and the Pouch (CActionMenu6, CPouchSwap6, CPouchUse6, CPouchPassive6),
## on a seeded solo run's Standard combat standing in for the run in CampaignService, as the
## intents shots do, which saves nothing: the ring on a unit, a legal wedge pointed, a greyed one
## with its reason, Peek; a Staff holder's ring when the army has one; the Potion's Use panel and
## its target pick under the reticle and the selected frame; a trinket's panel; a stowed
## weapon's Swap panel (staged: a catalog weapon put in the unit's hands, noted); and a second
## move's stage with no ring. The run comes back after, on its map.
## Runs after the 499_zzzzzzzzz_ groups by name.[br]
## Needs: the map with the throwaway run, as 499_zzzzzzzzz_menu_gaps leaves it.

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# The staged Pouch items, by the army's place: a Potion, then a trinket.
const POTION: String = "potion"
const TRINKET: String = "family_ring"

# HP the Potion's holder is left on, so it has someone to heal.
const HURT_HP: int = 5

# The staged stowed weapon's id in the battle's records.
const STOWED_ID: String = "capture:stowed_weapon"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ITEM: TurnInputModel.ActionKind = TurnInputModel.ActionKind.ITEM


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the action menu shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _menu_shots()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _menu_shots() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("the staged solo run couldn't reach a Standard combat")
		if staged != null:
			staged.close()
		return
	var army: Array[UnitInstance] = staged.run.seat_run(0).army
	if army.size() < 3:
		fail("the staged army has %d units, not 3" % [army.size()])
		staged.close()
		return
	var potion_unit: String = army[1].instance_id
	var trinket_unit: String = army[2].instance_id
	_give_pouch(staged, army[1], POTION)
	_give_pouch(staged, army[2], TRINKET)
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null or staged.begin_battle(request) == null:
		fail("the staged battle couldn't begin")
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
	(scene().call(&"get_hud") as BattleHud).get_phase_banner().visible = false
	var session: CombatSession = view.get_session()
	await _ring_shots(session, controller)
	await _pouch_shots(session, view, controller, potion_unit, trinket_unit)
	await _second_move_shot(session, view, controller)
	staged.close()


# The ring on the first acting unit: as opened, a legal wedge pointed, a greyed one with its
# reason, Peek; then a support staff holder's ring, if the army has one.
func _ring_shots(session: CombatSession, controller: BattleController) -> void:
	var unit_id: String = TurnInputModel.acting_units(session, 0)[0]
	var menu: ActionMenu = _open_menu(session, controller, unit_id)
	if menu == null:
		fail("the action menu didn't open on %s" % [unit_id])
		return
	await frames(SETTLE_FRAMES)
	await capture("action_menu_ring")
	menu.point(ActionMenu.Slot.WAIT)
	await frames(SETTLE_FRAMES)
	await capture("action_menu_pointed")
	var greyed: int = -1
	for slot: int in ActionWedge.SLOT_COUNT:
		if not menu.is_legal(slot) and not menu.reason_of(slot).is_empty():
			greyed = slot
			break
	if greyed >= 0:
		menu.point(greyed)
		await frames(SETTLE_FRAMES)
		await capture("action_menu_reason")
	else:
		note("action_menu_reason: every wedge was legal, no reason to show")
	menu.peek(true)
	await frames(SETTLE_FRAMES)
	await capture("action_menu_peek")
	menu.peek(false)
	_back_out(controller)
	for other: String in TurnInputModel.acting_units(session, 0):
		if TurnInputModel.support_ranges(session, other).is_empty():
			continue
		if _open_menu(session, controller, other) != null:
			await frames(SETTLE_FRAMES)
			await capture("action_menu_staff")
		_back_out(controller)
		return
	note("action_menu_staff: no unit in the staged army holds a Block or heal staff")


# The Potion's Use panel and target pick, the trinket's panel, and a staged stowed weapon's Swap.
func _pouch_shots(
		session: CombatSession,
		view: BattleView,
		controller: BattleController,
		potion_unit: String,
		trinket_unit: String
) -> void:
	session.state.set_hp(potion_unit, HURT_HP)
	note("pouch_use: %s left on %d HP so the Potion has someone to heal" % [
		BattleText.name_of(session, potion_unit), HURT_HP,
	])
	var opened: BattlePanel = await _open_pouch(session, controller, potion_unit)
	var use: PouchUsePanel = opened as PouchUsePanel
	if use != null:
		await capture("pouch_use")
		use.get_use_button().pressed.emit()
		await frames(SETTLE_FRAMES)
		await capture("pouch_target")
	else:
		fail("the Potion's Use panel didn't open")
	_back_out(controller)
	opened = await _open_pouch(session, controller, trinket_unit)
	if opened is PouchPassivePanel:
		await capture("pouch_passive")
	else:
		fail("the trinket's panel didn't open")
	_back_out(controller)
	var swapper: String = TurnInputModel.acting_units(session, 0)[0]
	_stow_catalog_weapon(session, swapper)
	note("pouch_swap: a catalog weapon stowed on %s for the shot" % [
		BattleText.name_of(session, swapper),
	])
	opened = await _open_pouch(session, controller, swapper)
	if opened is PouchSwapPanel:
		await capture("pouch_swap")
	else:
		fail("the Swap panel didn't open")
	_back_out(controller)
	settle(view)


# A unit given a second move (staged, noted) after waiting a tile away: MOVE_AFTER's bar, no ring.
func _second_move_shot(
		session: CombatSession, view: BattleView, controller: BattleController
) -> void:
	var acting: PackedStringArray = TurnInputModel.acting_units(session, 0)
	if acting.is_empty():
		note("move_after: no unit left to act")
		return
	var unit_id: String = acting[acting.size() - 1]
	var skirmisher: SetPermission = SetPermission.new()
	skirmisher.permission = CombatValue.Permission.MAY_MOVE_AFTER_ACTING
	skirmisher.allow = true
	var definition: EffectDefinition = EffectDefinition.new()
	definition.trigger = EffectTerms.Trigger.ALWAYS
	definition.operations.assign([skirmisher])
	session.engine.register(EffectInstance.new(
			"capture:skirmisher", definition, EffectOwner.for_unit(unit_id, 0, PLAYER),
			Modifier.SourceKind.UNIT_TRAIT, "capture:skirmisher"
	))
	note("move_after: %s given a second move for the shot" % [BattleText.name_of(session, unit_id)])
	var own: Vector2i = session.state.tile_of(unit_id)
	var step: Vector2i = own
	for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
		if tile != own and (step == own or session.state.grid.distance(tile, own) < (
				session.state.grid.distance(step, own)
		)):
			step = tile
	controller.move_cursor(own)
	controller.confirm_tile(own)
	controller.confirm_tile(step)
	_arrive(view)
	var menu: ActionMenu = _host().top() as ActionMenu
	if menu == null:
		fail("the menu didn't open for the first move")
		return
	menu.choose(ActionMenu.Slot.WAIT)
	settle(view)
	await frames(SETTLE_FRAMES)
	await capture("move_after")
	_back_out(controller)


# --- Helpers ---------------------------------------------------------------------------------


# Selects unit_id and opens its menu on its own tile; the menu, or null.
func _open_menu(
		session: CombatSession, controller: BattleController, unit_id: String
) -> ActionMenu:
	var tile: Vector2i = session.state.tile_of(unit_id)
	controller.move_cursor(tile)
	controller.confirm_tile(tile)
	controller.confirm_tile(tile)
	return _host().top() as ActionMenu


# unit_id's menu, then its Item wedge; the Pouch panel opened, or null.
func _open_pouch(
		session: CombatSession, controller: BattleController, unit_id: String
) -> BattlePanel:
	var menu: ActionMenu = _open_menu(session, controller, unit_id)
	if menu == null or not menu.is_legal(ActionMenu.Slot.ITEM):
		return null
	menu.choose(ActionMenu.Slot.ITEM)
	await frames(SETTLE_FRAMES)
	if controller.get_stage() != BattleController.Stage.POUCH:
		return null
	return _host().top()


func _back_out(controller: BattleController) -> void:
	while controller.step_back():
		pass


func _host() -> PanelHost:
	return scene().get_node(^"%PanelHost") as PanelHost


# Lets a staged walk reach its tile, as the frames would.
func _arrive(view: BattleView) -> void:
	for _step: int in 600:
		if not view.is_staged_walking():
			return
		view.advance(1.0 / 60.0)


# A new item of definition_id in unit's Pouch and the run's items, its id labelled with the item's
# name as the game mints it, so the battle reads that name and icon.
static func _give_pouch(made: CampaignSession, unit: UnitInstance, definition_id: String) -> void:
	var definition: ItemDefinition = EffectCatalog.item(definition_id)
	var label: String = definition_id if definition == null else definition.display_name
	var item_id: String = made.ids.next_item_id(label)
	made.run.seat_run(0).items[item_id] = ItemInstance.new(item_id, definition_id)
	unit.pouch_id = item_id


# A catalog weapon other than the one held, as unit_id's stowed weapon in the battle's records.
static func _stow_catalog_weapon(session: CombatSession, unit_id: String) -> void:
	var held: String = BattleText.name_of(session, session.state.unit(unit_id).equipped_weapon_id)
	var label: String = "Stowed Blade"
	for resource: Resource in EffectCatalog.all_of(EffectCatalog.Kind.WEAPON):
		var weapon: WeaponDefinition = resource as WeaponDefinition
		if weapon != null and weapon.display_name != held and not weapon is StaffDefinition:
			label = weapon.display_name
			break
	var stats: CombatState.WeaponStats = CombatState.WeaponStats.new()
	stats.id = STOWED_ID
	stats.label = label
	stats.weapon_type = "sword"
	stats.damage = 5
	stats.atk_x = 1
	stats.profile = WeaponProfile.Profile.NIMBLE
	stats.range_min = 1
	stats.range_max = 1
	stats.hit = 80
	stats.weight = 8
	session.state.add_weapon(stats)
	session.state.unit(unit_id).stowed_weapon_id = STOWED_ID
	session.state.load_bases(session.engine, unit_id)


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
