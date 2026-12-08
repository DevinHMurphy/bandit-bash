# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     sapper_hover_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The Sapper's plan in the [IntentDisplay]'s description, its chip pointed at, for the ui/board
## suite: its object use and what it does after ([member EnemyIntent.follow_up]) as one line, by
## names, never ids. Staged intents on a board with a lever, a lit Brazier, a powder keg and a
## Passage give every wording: "Pull the lever, then attack Archer", "Douse the brazier, then …",
## "Set off the powder keg, then …", the keg alone, "Take the passage, then attack Archer" and "…
## then douse the brazier". The real AI's plans on [code]tests/enemies/ai_world.gd[/code]'s boards
## (a lever on a Seize map, a Passage past a wall) hover the same; a Brute on the lever board has no
## follow-up line.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const AiWorld = preload("res://tests/enemies/ai_world.gd")
const DISPLAY_SCENE: PackedScene = preload("res://ui/battle/intents/intent_display.tscn")

const SAPPER_ID: String = "e1"
const PLAYER_ID: String = "p1"
const PLAYER_NAME: String = "Archer"
const FAR_PLAYER_ID: String = "p0"
const FAR_PLAYER_NAME: String = "Fighter"

const LEVER: MapLayout.ObjectKind = MapLayout.ObjectKind.LEVER
const DOOR: MapLayout.ObjectKind = MapLayout.ObjectKind.DOOR
const BRAZIER: MapLayout.ObjectKind = MapLayout.ObjectKind.BRAZIER
const KEG: MapLayout.ObjectKind = MapLayout.ObjectKind.POWDER_KEG
const PASSAGE: MapLayout.ObjectKind = MapLayout.ObjectKind.PASSAGE

# The staged board's objects, by tile: 10 by 3 Plain.
const LEVER_TILE: Vector2i = Vector2i(2, 0)
const DOOR_TILE: Vector2i = Vector2i(9, 0)
const BRAZIER_TILE: Vector2i = Vector2i(4, 0)
const KEG_TILE: Vector2i = Vector2i(6, 0)
const PASSAGE_TILE: Vector2i = Vector2i(8, 1)
const PASSAGE_FAR_TILE: Vector2i = Vector2i(8, 2)

# A tile's centre on the display: any spacing reads the same.
const TILE_SIZE: float = 32.0

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the display is added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


func run() -> void:
	_test_staged_lines()
	_test_lever_plan()
	_test_passage_plan()
	_test_brute_has_none()


# Each object use a Sapper can make, with and without what it does after, staged as intents: the
# hover's first line names the object and the attack's target, never an id.
func _test_staged_lines() -> void:
	var world: AiWorld = _staged_world()
	var session: CombatSession = world.session
	var lever: String = _object_at(world, LEVER_TILE)
	var brazier: String = _object_at(world, BRAZIER_TILE)
	var keg: String = _object_at(world, KEG_TILE)
	var passage: String = _object_at(world, PASSAGE_TILE)
	var attack: EnemyPlan.Kind = EnemyPlan.Kind.ATTACK
	var use: EnemyPlan.Kind = EnemyPlan.Kind.USE_OBJECT
	var ids: PackedStringArray = [SAPPER_ID, PLAYER_ID, lever, brazier, keg, passage]
	_test_staged(session, ids, _staged(lever, attack, PLAYER_ID), (
			"Pull the lever, then attack Archer"
	))
	_test_staged(session, ids, _staged(brazier, attack, PLAYER_ID), (
			"Douse the brazier, then attack Archer"
	))
	_test_staged(session, ids, _staged(keg, attack, PLAYER_ID), (
			"Set off the powder keg, then attack Archer"
	))
	_test_staged(session, ids, _staged(keg, attack, ""), "Set off the powder keg")
	_test_staged(session, ids, _staged(passage, attack, PLAYER_ID), (
			"Take the passage, then attack Archer"
	))
	_test_staged(session, ids, _staged(passage, use, brazier), (
			"Take the passage, then douse the brazier"
	))


# intent's hover reads expected as its first line, showing none of ids.
func _test_staged(
		session: CombatSession, ids: PackedStringArray, intent: EnemyIntent, expected: String
) -> void:
	var lines: PackedStringArray = IntentViewModel.action_lines(session, intent)
	var shown_ids: PackedStringArray = _ids_in(lines[0], ids)
	_check.call("sapper hover: a staged plan reads \"%s\"" % [expected], (
			lines[0] == expected and shown_ids.is_empty()
	), "shows '%s'; ids %s" % [" / ".join(lines), shown_ids])


# The real AI on the lever board pulls the lever, then attacks the foe beside it: the hover shows it
# as one line.
func _test_lever_plan() -> void:
	var world: AiWorld = _lever_world("sapper")
	_register(world)
	var text: String = _hover_text(world, SAPPER_ID)
	_check.call("sapper hover: the AI's lever plan reads \"Pull the lever, then attack Archer\"", (
			text.split("\n")[0] == "Pull the lever, then attack %s" % [PLAYER_NAME]
	), "shows '%s'" % [text.replace("\n", " / ")])


# The real AI past a wall takes the Passage, then attacks from its far end.
func _test_passage_plan() -> void:
	var rows: Array[String] = []
	for y: int in 3:
		var cells: PackedStringArray = []
		for x: int in 12:
			cells.append("wall" if x == 5 else "plain")
		rows.append(" ".join(cells))
	var world: AiWorld = _object_world(rows, [
		[Vector2i(2, 1), PASSAGE, -1, 0],
		[Vector2i(8, 1), PASSAGE, -1, 0],
	])
	world.add_enemy(SAPPER_ID, "sapper", Vector2i(0, 1))
	world.add_player(PLAYER_ID, Vector2i(9, 1))
	world.session.ids.set_label(PLAYER_ID, PLAYER_NAME)
	_register(world)
	var text: String = _hover_text(world, SAPPER_ID)
	_check.call("sapper hover: the AI's Passage plan reads \"Take the passage, then attack …\"", (
			text.split("\n")[0] == "Take the passage, then attack %s" % [PLAYER_NAME]
	), "shows '%s'" % [text.replace("\n", " / ")])


# A Brute in the Sapper's place works no object, so it has no follow-up and no ", then" line.
func _test_brute_has_none() -> void:
	var world: AiWorld = _lever_world("brute")
	_register(world)
	var intent: EnemyIntent = (
			null if world.session.intents == null else world.session.intents.intent_of(SAPPER_ID)
	)
	var text: String = _hover_text(world, SAPPER_ID)
	_check.call("sapper hover: a Brute has no follow-up line", (
			intent != null
			and intent.follow_up == null
			and not text.is_empty()
			and not text.contains(", then ")
	), "shows '%s'" % [text.replace("\n", " / ")])


# The action rows of unit_id's description, its chip pointed at, as the board shows the
# session's intents.
func _hover_text(world: AiWorld, unit_id: String) -> String:
	var display: IntentDisplay = DISPLAY_SCENE.instantiate()
	_root.add_child(display)
	var model: IntentViewModel = IntentViewModel.build(world.session, world.session.intents, false)
	display.show_intents(model, _to_position)
	display.point_at(unit_id)
	var text: String = display.get_tooltip().get_action_text()
	_root.remove_child(display)
	display.free()
	return text


# The Sapper's object use of object_id as an intent, then an action of then_kind on then_target
# as its follow-up; none when then_target is empty.
func _staged(object_id: String, then_kind: EnemyPlan.Kind, then_target: String) -> EnemyIntent:
	var intent: EnemyIntent = _intent_of(EnemyPlan.Kind.USE_OBJECT, object_id)
	if not then_target.is_empty():
		intent.follow_up = _intent_of(then_kind, then_target)
	return intent


func _intent_of(kind: EnemyPlan.Kind, target_id: String) -> EnemyIntent:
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


# 10 by 3 Plain with the staged objects (a lit Brazier; the lever's door), the Sapper at (0, 0)
# and the player's Archer at (0, 2).
func _staged_world() -> AiWorld:
	var rows: Array[String] = []
	for y: int in 3:
		var cells: PackedStringArray = []
		for x: int in 10:
			cells.append("plain")
		rows.append(" ".join(cells))
	var world: AiWorld = _object_world(rows, [
		[LEVER_TILE, LEVER, 0],
		[DOOR_TILE, DOOR, 0],
		[BRAZIER_TILE, BRAZIER],
		[KEG_TILE, KEG],
		[PASSAGE_TILE, PASSAGE, -1, 0],
		[PASSAGE_FAR_TILE, PASSAGE, -1, 0],
	])
	world.state().map.object(_object_at(world, BRAZIER_TILE)).is_lit = true
	world.add_enemy(SAPPER_ID, "sapper", Vector2i(0, 0))
	world.add_player(PLAYER_ID, Vector2i(0, 2))
	world.session.ids.set_label(PLAYER_ID, PLAYER_NAME)
	return world


# object_ai_cases.gd's lever board on a Seize map: 10 by 5, a wall down column 3 but for an open
# door at (3, 2) (lever group 0), its lever at (6, 4); attacker e1 at (8, 4); the player's p0 at
# (0, 2), whose route to the seize tile at (9, 2) the door holds, and p1, the Archer, at (6, 3),
# beside the lever.
func _lever_world(attacker: String) -> AiWorld:
	var rows: Array[String] = []
	for y: int in 5:
		var cells: PackedStringArray = []
		for x: int in 10:
			cells.append("wall" if x == 3 and y != 2 else "plain")
		rows.append(" ".join(cells))
	var world: AiWorld = _object_world(rows, [
		[Vector2i(3, 2), DOOR, 0],
		[Vector2i(6, 4), LEVER, 0],
	], [Vector2i(9, 2)])
	var door: MapState.ObjectState = world.state().map.object(_object_at(world, Vector2i(3, 2)))
	door.is_open = true
	world.state().map.set_blocking(door.tile, MapState.Blocking.NONE)
	var setup: CombatEncounter.EncounterSetup = CombatEncounter.EncounterSetup.new()
	setup.map = CombatMapDefinition.new()
	setup.map.objective = CombatMapDefinition.Objective.SEIZE
	setup.layout = world.session.layout
	world.session.setup = setup
	world.add_enemy(SAPPER_ID, attacker, Vector2i(8, 4))
	world.add_player(FAR_PLAYER_ID, Vector2i(0, 2))
	world.session.ids.set_label(FAR_PLAYER_ID, FAR_PLAYER_NAME)
	world.add_player(PLAYER_ID, Vector2i(6, 3))
	world.session.ids.set_label(PLAYER_ID, PLAYER_NAME)
	return world


# A world on rows with spots ([tile, ObjectKind, group id, pair id]) placed as object spots and
# seize markers on seize, objects placed before any unit.
func _object_world(rows: Array[String], spots: Array, seize: Array[Vector2i] = []) -> AiWorld:
	var world: AiWorld = AiWorld.new(_catalog, rows, ForecastRolls.new())
	var layout: MapLayout = world.session.layout
	# Untyped: each spot is an array literal.
	for spot: Variant in spots:
		var entry: Array = spot
		var marker: MapLayout.Marker = layout.add_marker(
				MapLayout.MarkerKind.OBJECT_SPOT, entry[0] as Vector2i, entry[1] as int
		)
		marker.group_id = entry[2] if entry.size() > 2 else -1
		marker.pair_id = entry[3] if entry.size() > 3 else -1
	for tile: Vector2i in seize:
		layout.add_marker(MapLayout.MarkerKind.SEIZE, tile)
	layout.index_markers()
	MapObjects.place(world.session)
	return world


# The AI and intents registered and turn 1 open, as a battle has them.
func _register(world: AiWorld) -> void:
	EnemyAI.register(world.session, _catalog)
	Intents.register(world.session, _catalog)
	world.session.open_battle()
	_check.call("sapper hover: the board's units load", world.problems.is_empty(), (
			"; ".join(world.problems)
	))


# The id of the object on tile; empty when none.
func _object_at(world: AiWorld, tile: Vector2i) -> String:
	for object_id: String in world.state().map.objects:
		if world.state().map.objects[object_id].tile == tile:
			return object_id
	return ""


# The ids of ids that text shows.
static func _ids_in(text: String, ids: PackedStringArray) -> PackedStringArray:
	var shown: PackedStringArray = []
	for id: String in ids:
		if not id.is_empty() and text.contains(id):
			shown.append(id)
	return shown


static func _to_position(tile: Vector2i) -> Vector2:
	return Vector2(tile) * TILE_SIZE
