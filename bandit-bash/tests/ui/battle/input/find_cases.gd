# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     find_cases.gd
# Author:
# Created:  December 5, 2026
# Modified: December 6, 2026
# ==============================================================================

extends RefCounted
## Find ([code]find_objective[/code]) for the ui/input suite: [ObjectiveFinder]'s targets and its
## cycling on fixture maps (seize and defend tiles in marker order, marked enemies, wrapping, and
## nowhere to go on Rout or Survive); on Gatehouse's real battle, the hint live in the idle and
## move rows, a press taking the cursor to the seize tile in both, again on a second press; on the
## M1 battle (Rout) the hint hidden and a press inert; and the pause menu's Options hints, with
## open_menu's Apply before ui_cancel. Fixture maps are tests/map/objective_cases.gd's
## ObjectiveWorld; the controller's harness is turn_input_cases.gd's, on the real map.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"

const ObjectiveCases = preload("res://tests/map/objective_cases.gd")
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const TurnInputCases = preload("res://tests/ui/battle/input/turn_input_cases.gd")

const GATEHOUSE: String = "res://maps/key/gatehouse.tres"
const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const PANEL_HOST_SCENE: PackedScene = preload("res://ui/battle/menus/panel_host.tscn")
const TURN_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/turn_bar.tscn")
const SWAP_WINDOW_SCENE: PackedScene = preload("res://ui/battle/menus/swap_window.tscn")
const MESSAGE_SCENE: PackedScene = preload("res://ui/battle/hud/battle_message.tscn")
const ACTION_MENU_SCENE: PackedScene = preload("res://ui/battle/menus/action_menu.tscn")
const TARGET_PICKER_SCENE: PackedScene = preload("res://ui/battle/input/target_picker.tscn")
const CONFIRM_SCENE: PackedScene = preload("res://ui/battle/menus/confirm_dialog.tscn")

# Any fixed seed: no case compares golden numbers.
const SEED: int = 0x0F1ED

# A key map's floor, as the map set suite plays them.
const KEY_FLOOR: int = 12
const NODE: int = 1

const FIND: StringName = &"find_objective"
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const NO_TILE: Vector2i = CombatFact.NO_TILE

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where boards are added, so their nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_test_finder_tiles()
	_test_finder_marked()
	_test_finder_nothing()
	_test_gatehouse()
	_test_rout_inert()
	_test_pause_options()


# Seize and Defend: their tiles in marker order, the next from each, wrapping, the first from
# anywhere else.
func _test_finder_tiles() -> void:
	var seized: Array = []
	for objective: CombatMapDefinition.Objective in [
		CombatMapDefinition.Objective.SEIZE, CombatMapDefinition.Objective.DEFEND,
	]:
		var kind: MapLayout.MarkerKind = (
				MapLayout.MarkerKind.SEIZE if objective == CombatMapDefinition.Objective.SEIZE
				else MapLayout.MarkerKind.DEFEND
		)
		var world: ObjectiveCases.ObjectiveWorld = ObjectiveCases.ObjectiveWorld.new(
				objective, 3, [[kind, Vector2i(1, 0)], [kind, Vector2i(3, 2)]]
		)
		world.add_unit("p1", PLAYER, Vector2i(0, 0))
		world.add_unit("e1", ENEMY, Vector2i(5, 3))
		world.session.open_battle()
		var first: Vector2i = ObjectiveFinder.next_tile(world.session, NO_TILE)
		var second: Vector2i = ObjectiveFinder.next_tile(world.session, first)
		var wrapped: Vector2i = ObjectiveFinder.next_tile(world.session, second)
		var elsewhere: Vector2i = ObjectiveFinder.next_tile(world.session, Vector2i(5, 3))
		seized.append([first, second, wrapped, elsewhere])
	var expected: Array = [Vector2i(1, 0), Vector2i(3, 2), Vector2i(1, 0), Vector2i(1, 0)]
	_check.call("find: seize and defend tiles cycle in marker order, wrapping", (
			seized.size() == 2 and seized[0] == expected and seized[1] == expected
	), str(seized))


# Defeat the leader: the marked enemy's tile, and again from there, as it is the only one.
func _test_finder_marked() -> void:
	var world: ObjectiveCases.ObjectiveWorld = ObjectiveCases.ObjectiveWorld.new(
			CombatMapDefinition.Objective.DEFEAT_LEADER, 0,
			[[MapLayout.MarkerKind.LEADER_SLOT, Vector2i(5, 2)]]
	)
	world.add_unit("p1", PLAYER, Vector2i(0, 0))
	world.add_unit("e1", ENEMY, Vector2i(5, 0))
	world.add_unit("e2", ENEMY, Vector2i(5, 2))
	world.session.open_battle()
	var first: Vector2i = ObjectiveFinder.next_tile(world.session, Vector2i(0, 0))
	var again: Vector2i = ObjectiveFinder.next_tile(world.session, first)
	_check.call("find: the leader's tile, and again from there with no other", (
			first == Vector2i(5, 2) and again == Vector2i(5, 2)
	), "%s, %s" % [first, again])


# Rout and Survive mark nothing: no target, no tile.
func _test_finder_nothing() -> void:
	var found: PackedStringArray = []
	for objective: CombatMapDefinition.Objective in [
		CombatMapDefinition.Objective.ROUT, CombatMapDefinition.Objective.SURVIVE,
	]:
		var world: ObjectiveCases.ObjectiveWorld = ObjectiveCases.ObjectiveWorld.new(objective, 3)
		world.add_unit("p1", PLAYER, Vector2i(0, 0))
		world.add_unit("e1", ENEMY, Vector2i(5, 3))
		world.session.open_battle()
		if (
				not ObjectiveFinder.targets(world.session).is_empty()
				or ObjectiveFinder.next_tile(world.session, Vector2i(0, 0)) != NO_TILE
		):
			found.append(str(objective))
	_check.call("find: a map that marks nothing has nowhere to go", (
			found.is_empty()
	), ", ".join(found))


# Gatehouse (Seize, one tile): Find is live in IDLE and MOVE; a press takes the cursor to the
# seize tile, a second keeps it there; in MOVE the press moves the cursor and keeps the unit.
func _test_gatehouse() -> void:
	var h: TurnInputCases.Harness = _harness(GATEHOUSE, KEY_FLOOR, "find: Gatehouse begins")
	if h == null:
		return
	var seize: Array[Vector2i] = HudViewModel.objective_view(h.session).seize_tiles
	var unit_id: String = h.session.state.units_of(PLAYER)[0]
	var unit_tile: Vector2i = h.session.state.tile_of(unit_id)
	h.controller.move_cursor(unit_tile)
	var idle_live: bool = h.controller.get_live_actions().has(FIND)
	var idle_stage: BattleController.Stage = h.controller.get_stage()
	var once: Vector2i = h.controller.find_objective()
	var cursor_once: Vector2i = h.controller.get_cursor_tile()
	var twice: Vector2i = h.controller.find_objective()
	h.controller.move_cursor(unit_tile)
	h.controller.confirm_tile(unit_tile)
	var move_stage: BattleController.Stage = h.controller.get_stage()
	var move_live: bool = h.controller.get_live_actions().has(FIND)
	var in_move: Vector2i = h.controller.find_objective()
	var kept: String = h.controller.get_selected_unit()
	_check.call("find: on Gatehouse Find is live in idle and move and finds the seize tile", (
			seize.size() == 1
			and idle_stage == BattleController.Stage.IDLE
			and idle_live
			and once == seize[0] and cursor_once == seize[0] and twice == seize[0]
			and move_stage == BattleController.Stage.MOVE
			and move_live
			and in_move == seize[0] and h.controller.get_cursor_tile() == seize[0]
			and kept == unit_id
	), "seize %s; idle %s %s: %s %s %s; move %s %s: %s, unit %s" % [
		seize, idle_stage, idle_live, once, cursor_once, twice, move_stage, move_live, in_move,
		kept,
	])
	h.close()


# The M1 battle is Rout: no Find in the live hints, and a press leaves the cursor where it was.
func _test_rout_inert() -> void:
	var map: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	var h: TurnInputCases.Harness = _harness_on(map, 1, "find: the M1 battle begins")
	if h == null:
		return
	var tile: Vector2i = h.session.state.tile_of(h.session.state.units_of(PLAYER)[0])
	h.controller.move_cursor(tile)
	var live: bool = h.controller.get_live_actions().has(FIND)
	var found: Vector2i = h.controller.find_objective()
	_check.call("find: on a Rout map the hint hides and a press does nothing", (
			h.controller.get_stage() == BattleController.Stage.IDLE
			and not live and found == NO_TILE and h.controller.get_cursor_tile() == tile
	), "live %s, found %s, cursor %s" % [live, found, h.controller.get_cursor_tile()])
	h.close()


# The pause menu's Options page hints Apply on open_menu (☰), before Back on ui_cancel.
func _test_pause_options() -> void:
	var options: Array = PauseMenu.LIVE_ACTIONS.get(PauseMenu.HINT_OPTIONS, [])
	var apply_at: int = options.find(&"open_menu")
	var back_at: int = options.find(&"ui_cancel")
	_check.call("find: pause Options hints Apply on open_menu before ui_cancel", (
			apply_at >= 0 and back_at > apply_at
			and ControlHintBar.COOP_MENU_LABELS.get("COOP_OPTIONS/open_menu", "") == "Apply"
	), "%s" % [options])


func _harness(path: String, floor_number: int, case_name: String) -> TurnInputCases.Harness:
	var map: CombatMapDefinition = load(path) as CombatMapDefinition
	if map == null:
		_check.call(case_name, false, path)
		return null
	return _harness_on(map, floor_number, case_name)


# turn_input_cases.gd's harness on map's battle at floor_number, the full catalog's packs, with
# the opening swap started; null, with the case failed, when it can't begin.
func _harness_on(
		map: CombatMapDefinition, floor_number: int, case_name: String,
) -> TurnInputCases.Harness:
	var h: TurnInputCases.Harness = TurnInputCases.Harness.new()
	h.run = CampaignSession.new(CampaignData.Mode.SOLO, SEED, PackedInt32Array([0]))
	h.battle = begin_on(_catalog, map, h.run, floor_number)
	if h.battle == null:
		_check.call(case_name, false, "begin_battle gave no battle")
		h.run.close()
		return null
	h.session = h.battle.get_session(0)
	h.view = VIEW_SCENE.instantiate()
	_root.add_child(h.view)
	h.hud = CanvasLayer.new()
	_root.add_child(h.hud)
	h.bar = TURN_BAR_SCENE.instantiate()
	h.swap = SWAP_WINDOW_SCENE.instantiate()
	h.host = PANEL_HOST_SCENE.instantiate()
	h.message = MESSAGE_SCENE.instantiate()
	for widget: Control in [h.bar, h.swap, h.host, h.message]:
		h.hud.add_child(widget)
	h.controller = BattleController.new()
	h.controller.action_menu_scene = ACTION_MENU_SCENE
	h.controller.target_picker_scene = TARGET_PICKER_SCENE
	h.controller.confirm_dialog_scene = CONFIRM_SCENE
	h.controller.view = h.view
	h.controller.panel_host = h.host
	h.controller.turn_bar = h.bar
	h.controller.swap_window = h.swap
	h.controller.message = h.message
	_root.add_child(h.controller)
	h.view.bind(h.session)
	h.controller.bind(h.battle, h.session, 0)
	if h.session.state.map.opening_swap_open:
		h.battle.submit(StartCommand.new(0), h.session.session_id)
		h.battle.resolve_queued()
	BattleViewCases.settle(h.view)
	return h


## A solo battle on [param map] at [param floor_number] for the mercenary starting army, drawn
## from [param catalog]'s packs as a run draws them; null when it can't begin. Shared with the
## objective display cases.
static func begin_on(
		catalog: EffectCatalog.Index, map: CombatMapDefinition, run: CampaignSession,
		floor_number: int,
) -> CombatEncounter:
	var mercenary: StartingArmy = StartingArmy.build(catalog, "mercenary", "", run.ids)
	var army: CampaignSession.Army = CampaignSession.Army.new()
	army.unit_instances = mercenary.units
	army.item_instances = mercenary.items
	army.heirloom_ids = mercenary.heirloom_ids
	var request: CampaignSession.BattleRequest = CampaignSession.BattleRequest.new()
	request.floor_number = floor_number
	request.node = NODE
	request.pool = [map]
	request.catalog = catalog
	request.armies[0] = army
	return run.begin_battle(request)
