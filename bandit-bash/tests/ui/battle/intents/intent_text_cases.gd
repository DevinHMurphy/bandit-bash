# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     intent_text_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## What an enemy will do this turn, its description's action rows
## ([method IntentRuleTooltip.get_action_text]), for the ui/board suite, on the seeded M1 battle:
## every enemy the session plans for, its chip pointed at, shows its action, naming its target,
## never an id or its target rule; and one intent of every kind the enemy AI makes, against the
## battle's own units and map objects, pointed at on the [IntentDisplay], reads as its decision
## row words it:
## attack (a unit, a powder keg, debris, with the units it could defeat), heal (an ally, itself),
## advance, regroup, wait, loot a chest, search, pull a lever, douse a Brazier, a signature move,
## and an intent with no plan. Object kinds the M1 map lacks are added to its state as fixtures,
## labelled as the map labels its own.[br]
## [b]The harness[/b] is intent_cases.gd's (turn_input_cases.gd's, with the intent display).

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const TurnInputCases = preload("res://tests/ui/battle/input/turn_input_cases.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const PANEL_HOST_SCENE: PackedScene = preload("res://ui/battle/menus/panel_host.tscn")
const TURN_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/turn_bar.tscn")
const SWAP_WINDOW_SCENE: PackedScene = preload("res://ui/battle/menus/swap_window.tscn")
const MESSAGE_SCENE: PackedScene = preload("res://ui/battle/hud/battle_message.tscn")
const ACTION_MENU_SCENE: PackedScene = preload("res://ui/battle/menus/action_menu.tscn")
const TARGET_PICKER_SCENE: PackedScene = preload("res://ui/battle/input/target_picker.tscn")
const CONFIRM_SCENE: PackedScene = preload("res://ui/battle/menus/confirm_dialog.tscn")
const FORECAST_SCENE: PackedScene = preload("res://ui/battle/forecast/forecast_panel.tscn")
const DISPLAY_SCENE: PackedScene = preload("res://ui/battle/intents/intent_display.tscn")

# turn_input_cases.gd's seed: no case compares golden numbers.
const SEED: int = 0x0C0FFEE

# Spot indices for fixture objects, past any map's own.
const FIXTURE_SPOT: int = 900

# A signature move's name as a class gives it; any name reads the same.
const SIGNATURE: String = "War Horn"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null
var _map: CombatMapDefinition = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the harness is added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_map = load(M1_DEFINITION) as CombatMapDefinition
	if _map == null:
		_check.call("intent text: the M1 map definition loads", false, M1_DEFINITION)
		return
	var h: TurnInputCases.Harness = _harness()
	if h == null:
		return
	_test_seeded_battle(h)
	_test_every_kind(h)
	h.close()


# The session's own intents, each enemy under the cursor with its chip pointed at.
func _test_seeded_battle(h: TurnInputCases.Harness) -> void:
	var display: IntentDisplay = h.controller.intent_display
	var state: CombatState = h.session.state
	var problems: PackedStringArray = []
	var kinds: PackedStringArray = []
	for intent: EnemyIntent in h.session.intents.enemies:
		h.controller.move_cursor(state.tile_of(intent.unit_id))
		display.point_at(intent.unit_id)
		var shown: String = display.get_tooltip().get_action_text()
		var kind: String = EnemyPlan.Kind.find_key(intent.plan.kind) as String
		if not kinds.has(kind):
			kinds.append(kind)
		var problem: String = _text_problem(h.session, intent, shown)
		if not problem.is_empty():
			problems.append("%s: %s" % [intent.unit_id, problem])
	print("      (seeded battle plans: %s)" % [", ".join(kinds)])
	display.point_at("")
	_check.call("intent text: on the seeded battle each enemy pointed at shows its action, named", (
			problems.is_empty() and not h.session.intents.enemies.is_empty()
	), "; ".join(problems))


# One intent of each kind, built on the battle's units and objects, pointed at on the display.
func _test_every_kind(h: TurnInputCases.Harness) -> void:
	var session: CombatSession = h.session
	var state: CombatState = session.state
	var players: PackedStringArray = state.units_of(PLAYER)
	var enemies: PackedStringArray = state.units_of(ENEMY)
	var actor: String = enemies[0]
	var ally: String = enemies[1]
	var foe: String = players[0]
	var foe_name: String = BattleText.name_of(session, foe)
	var second_name: String = BattleText.name_of(session, players[1])
	var third_name: String = BattleText.name_of(session, players[2])
	var objects: Dictionary[MapLayout.ObjectKind, String] = _objects_of_every_kind(session)
	var rows: Array[Array] = [
		["attack", _intent(actor, EnemyIntent.Kind.ATTACK, EnemyPlan.Kind.ATTACK, foe),
				["Attack %s" % [foe_name]]],
		["attack, one defeat", _defeating(
				_intent(actor, EnemyIntent.Kind.ATTACK, EnemyPlan.Kind.ATTACK, foe), [foe]
		), ["Attack %s" % [foe_name], "Could defeat %s" % [foe_name]]],
		["attack, three defeats", _defeating(
				_intent(actor, EnemyIntent.Kind.ATTACK, EnemyPlan.Kind.ATTACK, foe),
				[foe, players[1], players[2]]
		), ["Attack %s" % [foe_name], "Could defeat %s, %s and %s" % [
			foe_name, second_name, third_name,
		]]],
		["a powder keg", _intent(actor, EnemyIntent.Kind.ATTACK, EnemyPlan.Kind.ATTACK,
				objects[MapLayout.ObjectKind.POWDER_KEG]), ["Blow up the powder keg"]],
		["debris", _intent(actor, EnemyIntent.Kind.ATTACK, EnemyPlan.Kind.ATTACK,
				objects[MapLayout.ObjectKind.WOODEN_DEBRIS]), ["Attack the wooden debris"]],
		["heal an ally", _intent(actor, EnemyIntent.Kind.HEAL, EnemyPlan.Kind.STAFF, ally),
				["Heal %s" % [BattleText.name_of(session, ally)]]],
		["heal itself", _intent(actor, EnemyIntent.Kind.HEAL, EnemyPlan.Kind.STAFF, actor),
				["Heal itself"]],
		["advance", _intent(actor, EnemyIntent.Kind.ADVANCE, EnemyPlan.Kind.ADVANCE, foe),
				["Move into attack range of %s" % [foe_name]]],
		["regroup", _intent(actor, EnemyIntent.Kind.GUARD, EnemyPlan.Kind.REGROUP, ""),
				["Regroup with its allies"]],
		["wait", _intent(actor, EnemyIntent.Kind.GUARD, EnemyPlan.Kind.WAIT, ""), ["Wait"]],
		["loot a chest", _intent(actor, EnemyIntent.Kind.USE_OBJECT, EnemyPlan.Kind.LOOT,
				objects[MapLayout.ObjectKind.CHEST]), ["Loot the chest"]],
		["search a house", _intent(actor, EnemyIntent.Kind.USE_OBJECT, EnemyPlan.Kind.LOOT,
				objects[MapLayout.ObjectKind.HOUSE]), ["Search the house"]],
		["search a weapon rack", _intent(actor, EnemyIntent.Kind.USE_OBJECT, EnemyPlan.Kind.LOOT,
				objects[MapLayout.ObjectKind.WEAPON_RACK]), ["Search the weapon rack"]],
		["pull a lever", _intent(actor, EnemyIntent.Kind.USE_OBJECT, EnemyPlan.Kind.USE_OBJECT,
				objects[MapLayout.ObjectKind.LEVER]), ["Pull the lever"]],
		["douse a Brazier", _intent(actor, EnemyIntent.Kind.USE_OBJECT,
				EnemyPlan.Kind.USE_OBJECT, objects[MapLayout.ObjectKind.BRAZIER]),
				["Douse the brazier"]],
		["a signature move", _signature(
				_intent(actor, EnemyIntent.Kind.ATTACK, EnemyPlan.Kind.ATTACK, foe)
		), ["Attack %s" % [foe_name], "Also use %s" % [SIGNATURE]]],
		["no plan: an attack", _planless(actor, EnemyIntent.Kind.ATTACK, foe),
				["Attack %s" % [foe_name]]],
		["no plan: a guard that stays", _planless(actor, EnemyIntent.Kind.GUARD, ""), ["Wait"]],
	]
	var display: IntentDisplay = h.controller.intent_display
	for row: Array in rows:
		var intent: EnemyIntent = row[1]
		var lines: Array = row[2]
		var expected: String = "\n".join(PackedStringArray(lines))
		var intents: Intents = Intents.new()
		intents.enemies.append(intent)
		var model: IntentViewModel = IntentViewModel.build(session, intents, false)
		display.show_intents(model, h.view.tile_to_position)
		display.point_at(actor)
		var shown: String = display.get_tooltip().get_action_text()
		var problem: String = _text_problem(session, intent, shown)
		_check.call("intent text: %s reads \"%s\"" % [row[0], expected.replace("\n", " / ")], (
				shown == expected and problem.is_empty()
		), "shows '%s'; %s" % [shown.replace("\n", " / "), problem])
	display.point_at("")


# What is wrong with shown as intent's action rows: empty, not its action lines, its target not
# named, or an id or the target rule in it. Empty when nothing is.
func _text_problem(session: CombatSession, intent: EnemyIntent, shown: String) -> String:
	var expected: String = "\n".join(IntentViewModel.action_lines(session, intent))
	if shown.is_empty() or shown != expected:
		return "shows '%s', expected '%s'" % [shown, expected]
	var target: String = BattleText.name_of(session, intent.target_id).to_lower()
	if (
			not intent.target_id.is_empty() and intent.target_id != intent.unit_id
			and not shown.to_lower().contains(target)
	):
		return "'%s' doesn't name %s" % [shown, target]
	for id: String in [intent.unit_id, intent.target_id]:
		if not id.is_empty() and shown.contains(id):
			return "'%s' shows the id %s" % [shown, id]
	if not intent.target_rule_text.is_empty() and shown.contains(intent.target_rule_text):
		return "'%s' shows the target rule" % [shown]
	return ""


# An intent of icon kind with a plan of plan_kind on target, as Intents builds one.
func _intent(
		actor: String, kind: EnemyIntent.Kind, plan_kind: EnemyPlan.Kind, target: String
) -> EnemyIntent:
	var plan: EnemyPlan = EnemyPlan.new()
	plan.actor_id = actor
	plan.kind = plan_kind
	plan.target_id = target
	if plan_kind == EnemyPlan.Kind.REGROUP:
		plan.path = [Vector2i.ZERO, Vector2i.RIGHT]
	var intent: EnemyIntent = EnemyIntent.new()
	intent.unit_id = actor
	intent.kind = kind
	intent.plan = plan
	intent.target_id = target
	intent.path = plan.path.duplicate()
	return intent


func _planless(actor: String, kind: EnemyIntent.Kind, target: String) -> EnemyIntent:
	var intent: EnemyIntent = EnemyIntent.new()
	intent.unit_id = actor
	intent.kind = kind
	intent.target_id = target
	return intent


func _defeating(intent: EnemyIntent, defeated: Array) -> EnemyIntent:
	intent.is_kill = true
	for unit_id: String in defeated:
		intent.defeats.append(unit_id)
	return intent


func _signature(intent: EnemyIntent) -> EnemyIntent:
	var tiles: Array[Vector2i] = []
	intent.show_signature(SIGNATURE, tiles)
	return intent


# A map object of each kind the wording tells apart: the battle's own where it has one, else a
# fixture added to its state at an empty tile, labelled as the map labels its own.
func _objects_of_every_kind(session: CombatSession) -> Dictionary[MapLayout.ObjectKind, String]:
	var found: Dictionary[MapLayout.ObjectKind, String] = {}
	var state: CombatState = session.state
	for object_id: String in state.map.objects:
		var kind: MapLayout.ObjectKind = state.map.objects[object_id].kind
		if not found.has(kind):
			found[kind] = object_id
	var wanted: Array[MapLayout.ObjectKind] = [
		MapLayout.ObjectKind.CHEST, MapLayout.ObjectKind.HOUSE, MapLayout.ObjectKind.WEAPON_RACK,
		MapLayout.ObjectKind.LEVER, MapLayout.ObjectKind.BRAZIER,
		MapLayout.ObjectKind.POWDER_KEG, MapLayout.ObjectKind.WOODEN_DEBRIS,
	]
	var spot: int = FIXTURE_SPOT
	for kind: MapLayout.ObjectKind in wanted:
		if found.has(kind):
			continue
		var placed: MapState.ObjectState = MapState.ObjectState.new()
		placed.id = InstanceIdAllocator.object_id(spot)
		placed.index = spot
		placed.kind = kind
		placed.tile = Vector2i(spot, spot)
		state.map.objects[placed.id] = placed
		session.ids.set_label(
				placed.id, (MapLayout.ObjectKind.find_key(kind) as String).capitalize()
		)
		found[kind] = placed.id
		spot += 1
	return found


# intent_cases.gd's harness past Start: the board, the HUD widgets, the intent display and a
# BattleController on the seeded M1 battle.
func _harness() -> TurnInputCases.Harness:
	var h: TurnInputCases.Harness = TurnInputCases.Harness.new()
	h.run = CampaignSession.new(CampaignData.Mode.SOLO, SEED, PackedInt32Array([0]))
	h.battle = BattleViewCases.begin_m1(_catalog, _map, h.run)
	if h.battle == null:
		_check.call("intent text: the M1 battle begins", false, "begin_battle gave no battle")
		h.run.close()
		return null
	h.session = h.battle.get_session(0)
	h.view = VIEW_SCENE.instantiate()
	_root.add_child(h.view)
	var display: IntentDisplay = DISPLAY_SCENE.instantiate()
	h.view.add_child(display)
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
	h.controller.forecast_panel_scene = FORECAST_SCENE
	h.controller.view = h.view
	h.controller.panel_host = h.host
	h.controller.turn_bar = h.bar
	h.controller.swap_window = h.swap
	h.controller.message = h.message
	h.controller.intent_display = display
	_root.add_child(h.controller)
	h.view.bind(h.session)
	h.controller.bind(h.battle, h.session, 0)
	h.session.batch_resolved.connect(h.record)
	h.controller.request_start()
	BattleViewCases.settle(h.view)
	return h
