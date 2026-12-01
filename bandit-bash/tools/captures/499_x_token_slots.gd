# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_x_token_slots.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The inventory slots on map tokens (RF-074) on seeded solo runs standing in for the run in
## CampaignService, which save nothing, as 499_unit_modifiers' do. Before each battle the army's
## first unit gets a Fancy Cloak (if it has no Equipment) and a Large Potion (2 uses), its second
## an empty Pouch and its third a Potion (1 use). Shots, the slots on and the phase banner hidden
## (it covers the enemies' row): a Standard combat, the Large Potion's tooltip, and a Key combat on
## the Gatehouse with its tight cluster; then the Options screen with the row focused. The run comes back after,
## so the next group starts on the map. Runs after 499_worst_case_hud by name, before 500.[br]
## Needs: the map, as the worst-case HUD shots leave it (499_worst_case_hud).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"
const GATEHOUSE: String = "res://maps/key/gatehouse.tres"

const CLOAK: String = "fancy_cloak"
const LARGE_POTION: String = "large_potion"
const POTION: String = "potion"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the token slot shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _battle_shots(CampaignGraph.NodeType.STANDARD, "", "token_slots_standard", true)
	await _battle_shots(CampaignGraph.NodeType.KEY, GATEHOUSE, "token_slots_key_cluster", false)
	node(^"CampaignService").set(&"session", solo)
	await _options_shot()
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# A combat at the first node of type (on map_path when given), its army geared, the slots on;
# the cursor on the first unit for shot_name, then, when is_tip_shot, the Large Potion's tooltip.
func _battle_shots(
		type: CampaignGraph.NodeType, map_path: String, shot_name: String, is_tip_shot: bool
) -> void:
	var staged: CampaignSession = _staged_battle(type, map_path)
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
	var layer: UnitInfoLayer = view.get_info_layer()
	layer.set_items_shown(true)
	# The phase start's banner covers the map's top row while it shows, where the enemies stand.
	var hud: BattleHud = scene().call(&"get_hud")
	hud.get_phase_banner().visible = false
	note("token slots: the phase banner hidden, as it covers the top row")
	var first: String = first_player(session)
	if first.is_empty():
		fail("token slots: no player unit on the board")
		staged.close()
		return
	note("token slots: %s with a Large Potion, the second unit's Pouch empty" % [
		BattleText.name_of(session, first),
	])
	controller.move_cursor(session.state.tile_of(first))
	await frames(SETTLE_FRAMES)
	await capture(shot_name)
	if is_tip_shot:
		var info: UnitInfo = layer.info_of(first)
		var pouch: ItemSlotIcon = (
				info.get_item_slots().icon_of(ItemSlotViewModel.Slot.POUCH) if info != null
				else null
		)
		if pouch == null or not pouch.is_filled():
			fail("token slots: the first unit's Pouch shows no item")
		else:
			layer.point_at_slot(pouch)
			await frames(SETTLE_FRAMES)
			await capture("token_slots_tooltip")
			layer.point_at_slot(null)
	layer.set_items_shown(false)
	staged.close()


# The Options screen with the "Show inventory on units" row focused.
func _options_shot() -> void:
	node(^"SceneRouter").call(&"goto_screen", SCREEN_OPTIONS)
	await frames(SETTLE_FRAMES)
	var toggle: SettingToggle = scene().get_node_or_null(
			^"%OptionsPanel/%UnitInventoryToggle"
	) as SettingToggle
	if toggle == null:
		fail("token slots: the Options screen has no unit inventory row")
		return
	toggle.get_button().grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("token_slots_options_row")


# A new solo run inside a combat at the first node of type, its army geared, set as
# CampaignService's session; on map_path when given. Null, with a FAIL line, when it can't begin.
func _staged_battle(type: CampaignGraph.NodeType, map_path: String) -> CampaignSession:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, type):
		fail("token slots: the staged run couldn't reach a %s node" % [
			CampaignGraph.NodeType.find_key(type),
		])
		if staged != null:
			staged.close()
		return null
	_give_gear(staged.run.seat_run(0), staged.ids)
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		fail("token slots: no battle request")
		staged.close()
		return null
	if not map_path.is_empty():
		var map: CombatMapDefinition = load(map_path) as CombatMapDefinition
		if map == null:
			fail("token slots: no map at %s" % [map_path])
			staged.close()
			return null
		request.pool = [map]
	if staged.begin_battle(request) == null:
		fail("token slots: the staged battle couldn't begin")
		staged.close()
		return null
	node(^"CampaignService").set(&"session", staged)
	return staged


# The first unit: a Fancy Cloak when it has no Equipment, and a Large Potion; the second: nothing
# in its Pouch; the third: a Potion.
func _give_gear(seat: SeatRun, ids: InstanceIdAllocator) -> void:
	var army: Array[UnitInstance] = seat.army
	if army.size() > 0:
		if army[0].equipment_id.is_empty():
			army[0].equipment_id = _mint(seat, ids, CLOAK)
		army[0].pouch_id = _mint(seat, ids, LARGE_POTION)
	if army.size() > 1:
		army[1].pouch_id = ""
	if army.size() > 2:
		army[2].pouch_id = _mint(seat, ids, POTION)


# A new instance of definition_id in seat's items, labelled by its name as a run's are; its id.
func _mint(seat: SeatRun, ids: InstanceIdAllocator, definition_id: String) -> String:
	var definition: ItemDefinition = EffectCatalog.index().item(definition_id)
	var label: String = definition.display_name if definition != null else definition_id
	var item: ItemInstance = ItemInstance.new(ids.next_item_id(label), definition_id)
	seat.items[item.instance_id] = item
	return item.instance_id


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
