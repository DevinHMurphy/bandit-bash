# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     object_ai_cases.gd
# Author:
# Created:  November 15, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## The map-object AI cases for tests/enemies/roster/run_all.gd, on the real catalog's classes
## ([EnemyAI], map-objects.md, Enemy AI): only Sappers work objects (a Brute leaves kegs, levers
## and Braziers alone); Cutthroat looting (a kill beats it, an attack doesn't; none after the
## darkness), its drop and its save; the Sapper's Saboteur turn: a keg set off without an attack,
## for a kill or for damage, a lever pulled then an attack, a Brazier doused, a Passage taken to
## strike, a kill beating its objects, its intents and danger zone; the free use's rules on the
## host and a mirror; Sapper's Fuse for a player as before; an object attack forecast as a certain
## hit; fliers over closed doors outdoors (the move preview and the real move, an enemy flier's
## reach, danger zone and attack, a Sapper's door) and held by them indoors. Reports each case
## through its check callable.
##
## Boards are plain, with walls where a case says. Enemies move by their movement type: the
## Brute and the Sapper 3, the Armored Goblin 2, the Cutthroat 4 (unit-roster.md, Movement and
## tags). A player unit has 20 HP and DEF 2: the Brute's Simple Axe hits it for 12, the Sapper's
## Wrench for 8; a tier 1 keg's blast deals 10 to every unit beside it.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "enemies/roster"

# Preloaded scripts used as types (gdscript.md, Naming): the helpers have no class name.
const AiWorld = preload("res://tests/enemies/ai_world.gd")

const KEG: MapLayout.ObjectKind = MapLayout.ObjectKind.POWDER_KEG
const CHEST: MapLayout.ObjectKind = MapLayout.ObjectKind.CHEST
const LEVER: MapLayout.ObjectKind = MapLayout.ObjectKind.LEVER
const DOOR: MapLayout.ObjectKind = MapLayout.ObjectKind.DOOR
const BRAZIER: MapLayout.ObjectKind = MapLayout.ObjectKind.BRAZIER
const PASSAGE: MapLayout.ObjectKind = MapLayout.ObjectKind.PASSAGE

# A chest's contents, as setup step 7 rolls one.
const CHEST_LOOT: Dictionary = {"kind": "item", "rarity": "rare"}

# The door on the door board, the only way across its spiked wall.
const DOOR_TILE: Vector2i = Vector2i(3, 2)

# The keg's blast around (5, 1) on the keg board, row-major.
const KEG_BLAST: Array[Vector2i] = [
	Vector2i(5, 0), Vector2i(4, 1), Vector2i(5, 1), Vector2i(6, 1), Vector2i(5, 2),
]

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_test_object_attack_forecast()
	_test_keg_left_by_others()
	_test_keg_not_for_damage()
	_test_sapper_keg_kill()
	_test_sapper_keg_for_damage()
	_test_cutthroat_loots()
	_test_cutthroat_kill_beats_loot()
	_test_cutthroat_after_darkness()
	_test_looter_marked_in_data()
	_test_cutthroat_denies_and_drops()
	_test_cutthroat_loot_saved()
	_test_lever_left_by_others()
	_test_sapper_lever_then_attack()
	_test_lever_unused_on_rout()
	_test_brazier_doused()
	_test_brazier_left_lit()
	_test_sapper_passage()
	_test_sapper_kill_first()
	_test_free_use_rules()
	_test_sappers_fuse_on_lever()
	_test_flier_preview_and_move()
	_test_enemy_flier_over_door()
	_test_sapper_door_and_flier()


# An attack on a powder keg forecasts with no hit roll and no error: a certain hit (P04: objects
# take no hit roll), so a keg kill's chance is 1.
func _test_object_attack_forecast() -> void:
	var world: AiWorld = _keg_world(3)
	var keg_id: String = _object_at(world, Vector2i(5, 1))
	var path: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]
	var command: UnitTurnCommand = UnitTurnCommand.new(
			-1, "e1", UnitTurnCommand.Action.ATTACK, keg_id, path
	)
	var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			world.engine(), command, ForecastRolls.new(), false
	)
	var first: CombatForecast.AttackForecast = (
			forecast.attacks[0] if not forecast.attacks.is_empty() else null
	)
	_check.call("object attack: forecast as a certain hit, no hit roll", (
			forecast.is_legal
			and first != null
			and first.hit_probability == 1.0
			and first.hit_roll == -1
			and first.is_hit
	), "legal %s, %s" % [forecast.is_legal, _attack_text(first)])


# Only Sappers blow kegs: a Brute with a keg beside a wounded foe it can't reach leaves the keg
# alone and attacks its foe in reach; its danger zone holds no blast, and the phase leaves the keg.
func _test_keg_left_by_others() -> void:
	var world: AiWorld = _keg_world(3)
	var plan: EnemyPlan = world.decide("e1")
	_check.call("keg: a Brute no longer blows a keg, even to kill", (
			plan.kind == EnemyPlan.Kind.ATTACK and plan.target_id == "p_near"
	), _describe(plan))
	_register(world)
	var zone: DangerZone = world.session.intents.danger if world.session.intents != null else null
	_check.call("keg danger zone: a Brute's holds no blast past its reach", (
			zone != null and not zone.tiles_of("e1").has(Vector2i(6, 1))
	))
	var keg_id: String = _object_at(world, Vector2i(5, 1))
	_send(world, EndTurnCommand.new(0))
	_check.call("keg phase: a Brute leaves it standing", (
			not world.state().map.object(keg_id).is_destroyed
			and world.state().has_unit("p_weak")
	), _rejections(world))


# With the wounded foe healthy, a Brute attacks its foe in reach, as before.
func _test_keg_not_for_damage() -> void:
	var world: AiWorld = _keg_world(20)
	var plan: EnemyPlan = world.decide("e1")
	_check.call("keg: a Brute attacks its foe", (
			plan.kind == EnemyPlan.Kind.ATTACK and plan.target_id == "p_near"
	), _describe(plan))


# A Sapper in the Brute's place sets the keg off from beside it, with no attack: the blast kills
# the wounded foe, certain, though its own ally and itself stand in it; nothing is left to strike
# after. Its intent shows the keg, the blast as its area and the foe it fells; its danger zone
# reaches the blast; and the phase blows it with no exchange.
func _test_sapper_keg_kill() -> void:
	var world: AiWorld = _keg_world(3, "sapper")
	var keg_id: String = _object_at(world, Vector2i(5, 1))
	var plan: EnemyPlan = world.decide("e1")
	_check.call("sapper keg: sets it off as an object use, for the kill", (
			plan.kind == EnemyPlan.Kind.USE_OBJECT
			and plan.target_id == keg_id
			and plan.tile == Vector2i(4, 1)
			and plan.is_kill
			and plan.kill_chance == 1.0
			and plan.decided_by == EnemyPlan.Step.KILL
			and plan.follow_up == null
	), _describe(plan))
	_check.call("sapper keg: its ally and itself in the blast don't stop it", (
			plan.object_defeats.has("p_weak") and plan.caught == 1
	), "defeats %s caught %d" % [plan.object_defeats, plan.caught])
	_register(world)
	var shown: EnemyIntent = _intent(world, "e1")
	_check.call("sapper keg intent: uses the keg, its blast the area, the foe it fells", (
			shown != null
			and shown.kind == EnemyIntent.Kind.USE_OBJECT
			and shown.target_id == keg_id
			and shown.is_kill
			and shown.defeats == PackedStringArray(["p_weak"])
			and shown.area == KEG_BLAST
			and shown.follow_up == null
	), "none" if shown == null else "%s area %s" % [shown.describe(), shown.area])
	var zone: DangerZone = world.session.intents.danger
	_check.call("sapper keg danger zone: the blast past its reach is threatened", (
			zone.tiles_of("e1").has(Vector2i(6, 1))
	))
	var start: int = world.engine().fact_log.size()
	_send(world, EndTurnCommand.new(0))
	var attacked: bool = false
	var used: bool = false
	for index: int in range(start, world.engine().fact_log.size()):
		var fact: CombatFact = world.engine().fact_log[index]
		if fact.actor_id != "e1":
			continue
		attacked = attacked or fact.kind == CombatFact.Kind.BEFORE_COMBAT
		used = used or (fact.kind == CombatFact.Kind.OBJECT_USED and fact.target_id == keg_id)
	_check.call("sapper keg phase: blown with no attack, felling the wounded foe", (
			used
			and not attacked
			and world.state().map.object(keg_id).is_destroyed
			and not world.state().has_unit("p_weak")
	), _rejections(world))


# Unlike every other enemy, the Sapper sets off a keg for damage alone: the blast catches a
# healthy foe (and its own ally), which ranks above its attack on the foe in reach.
func _test_sapper_keg_for_damage() -> void:
	var world: AiWorld = _keg_world(20, "sapper")
	var plan: EnemyPlan = world.decide("e1")
	_check.call("sapper keg: set off for damage, objects before its attack", (
			plan.kind == EnemyPlan.Kind.USE_OBJECT
			and plan.target_id == _object_at(world, Vector2i(5, 1))
			and not plan.is_kill
			and plan.caught == 1
			and plan.decided_by == EnemyPlan.Step.ACTION
	), _describe(plan))


# A Cutthroat with a chest in reach and a healthy foe it could stab loots the chest: only a kill
# beats looting. Its intent shows the chest, with no area.
func _test_cutthroat_loots() -> void:
	var world: AiWorld = _chest_world(20)
	var chest_id: String = _object_at(world, Vector2i(4, 1))
	var plan: EnemyPlan = world.decide("c1")
	_check.call("cutthroat: loots a chest over an attack that doesn't kill", (
			plan.kind == EnemyPlan.Kind.LOOT
			and plan.target_id == chest_id
			and plan.tile == Vector2i(4, 1)
			and plan.decided_by == EnemyPlan.Step.ACTION
	), _describe(plan))
	_register(world)
	var shown: EnemyIntent = _intent(world, "c1")
	_check.call("cutthroat intent: uses the chest", (
			shown != null
			and shown.kind == EnemyIntent.Kind.USE_OBJECT
			and shown.target_id == chest_id
			and shown.area.is_empty()
	), "none" if shown == null else shown.describe())


# The same Cutthroat with the foe wounded to a kill takes the kill instead.
func _test_cutthroat_kill_beats_loot() -> void:
	var world: AiWorld = _chest_world(1)
	var plan: EnemyPlan = world.decide("c1")
	_check.call("cutthroat: a kill beats looting", (
			plan.kind == EnemyPlan.Kind.ATTACK and plan.target_id == "p1" and plan.is_kill
	), _describe(plan))


# Once the darkness arrives, the Cutthroat only fights.
func _test_cutthroat_after_darkness() -> void:
	var world: AiWorld = _chest_world(20)
	world.state().map.has_darkness_arrived = true
	var plan: EnemyPlan = world.decide("c1")
	_check.call("cutthroat: no looting after the darkness arrives", (
			plan.kind == EnemyPlan.Kind.ATTACK and plan.target_id == "p1"
	), _describe(plan))


# Looting is read from enemy data: the Cutthroat's class grants CAN_LOOT; a Brute's doesn't, so a
# Brute on a chest can't open it.
func _test_looter_marked_in_data() -> void:
	var world: AiWorld = _chest_world(20)
	world.add_enemy("e1", "brute", Vector2i(4, 3))
	var engine: EffectEngine = world.engine()
	var state: CombatState = world.state()
	_check.call("looter: the Cutthroat's class grants it", (
			MapObjects.is_looter(engine, state, "c1")
			and engine.stats("c1").is_allowed(CombatValue.Permission.CAN_LOOT)
	))
	_check.call("looter: a Brute is no looter", not MapObjects.is_looter(engine, state, "e1"))


# A Cutthroat denies the chest in the enemy phase, carrying its contents; the player's unit that
# defeats it takes them.
func _test_cutthroat_denies_and_drops() -> void:
	var world: AiWorld = _chest_world(20)
	_register(world)
	var chest_id: String = _object_at(world, Vector2i(4, 1))
	_send(world, EndTurnCommand.new(0))
	var state: CombatState = world.state()
	var found: Array = state.map.found.get(0, [])
	_check.call("cutthroat phase: opens the chest and carries its loot", (
			state.map.object(chest_id).is_used
			and str(state.map.carried.get("c1", [])) == str([CHEST_LOOT])
			and found.is_empty()
	), "carried %s, found %s %s" % [state.map.carried, state.map.found, _rejections(world)])
	state.defeat(world.engine(), "c1", "p1")
	world.engine().drain()
	_check.call("cutthroat: drops the loot to the seat that defeats it", (
			str(state.map.found.get(0, [])) == str([CHEST_LOOT]) and state.map.carried.is_empty()
	), str(state.map.found))


# A battle saved after the Cutthroat loots restores what it carries and its looting, and it still
# drops the loot when defeated.
func _test_cutthroat_loot_saved() -> void:
	var world: AiWorld = _chest_world(20)
	_register(world)
	_send(world, EndTurnCommand.new(0))
	var taken: Variant = JSON.parse_string(JSON.stringify(world.session.snapshot()))
	var resumed: AiWorld = _chest_world(20, false)
	var loaded: Error = (
			resumed.session.load_snapshot(taken as Dictionary)
			if taken is Dictionary else ERR_INVALID_DATA
	)
	var state: CombatState = resumed.state()
	_check.call("cutthroat save: the loot it carries restores", (
			loaded == OK
			and str(state.map.carried.get("c1", [])) == str([CHEST_LOOT])
			and MapObjects.is_looter(resumed.engine(), state, "c1")
			and resumed.session.state_hash() == world.session.state_hash()
	), error_string(loaded))
	state.defeat(resumed.engine(), "c1", "p1")
	resumed.engine().drain()
	_check.call("cutthroat save: and drops to the seat that defeats it", (
			str(state.map.found.get(0, [])) == str([CHEST_LOOT])
	), str(state.map.found))


# On a Seize map whose only route to the seize tile is an open door, a Brute next to the door's
# lever, with nothing to attack, no longer pulls it: it advances, and the phase leaves the door
# open. The rules refuse it the lever too.
func _test_lever_left_by_others() -> void:
	var world: AiWorld = _lever_world(CombatMapDefinition.Objective.SEIZE)
	var lever_id: String = _object_at(world, Vector2i(6, 4))
	var door_id: String = _object_at(world, Vector2i(3, 2))
	var plan: EnemyPlan = world.decide("e1", {}, EnemyAI.objective_tiles(world.session))
	_check.call("lever: a Brute no longer pulls a lever that seals the route", (
			plan.kind == EnemyPlan.Kind.ADVANCE
	), _describe(plan))
	world.state().move_unit("e1", Vector2i(6, 4))
	_check.call("lever: the rules refuse a Brute standing on it", MapObjects.check_use(
			world.engine(), world.state(), "e1", lever_id
	) == "only Sappers work objects")
	world.state().move_unit("e1", Vector2i(8, 4))
	_register(world)
	_send(world, EndTurnCommand.new(0))
	_check.call("lever phase: the door stays open", (
			world.state().map.object(door_id).is_open
	), _rejections(world))


# The same Seize board with a Sapper, and a foe beside the lever: it walks onto the lever, pulls it
# (sealing the player's only route), and still attacks that foe from there in one turn. Its intent
# shows the lever, the door as its area and the attack after; its danger zone shows the door; the
# phase closes the door and lands the hit.
func _test_sapper_lever_then_attack() -> void:
	var world: AiWorld = _lever_world(CombatMapDefinition.Objective.SEIZE, "sapper", true)
	var lever_id: String = _object_at(world, Vector2i(6, 4))
	var door_id: String = _object_at(world, Vector2i(3, 2))
	var plan: EnemyPlan = world.decide("e1", {}, EnemyAI.objective_tiles(world.session))
	var follow: EnemyPlan = plan.follow_up
	_check.call("sapper lever: pulls it, then attacks the foe beside it", (
			plan.kind == EnemyPlan.Kind.USE_OBJECT
			and plan.target_id == lever_id
			and plan.tile == Vector2i(6, 4)
			and plan.caught == 1
			and follow != null
			and follow.kind == EnemyPlan.Kind.ATTACK
			and follow.target_id == "p2"
			and follow.path.is_empty()
			and plan.value == follow.value
			and plan.decided_by == EnemyPlan.Step.ACTION
	), _describe(plan))
	_register(world)
	var shown: EnemyIntent = _intent(world, "e1")
	var doors: Array[Vector2i] = [Vector2i(3, 2)]
	_check.call("sapper lever intent: the lever, the door, then the attack", (
			shown != null
			and shown.kind == EnemyIntent.Kind.USE_OBJECT
			and shown.target_id == lever_id
			and shown.area == doors
			and shown.follow_up != null
			and shown.follow_up.kind == EnemyIntent.Kind.ATTACK
			and shown.follow_up.target_id == "p2"
			and shown.follow_up.tile == Vector2i(6, 4)
	), "none" if shown == null else "%s area %s" % [shown.describe(), shown.area])
	var zone: DangerZone = world.session.intents.danger
	_check.call("sapper lever danger zone: the door it can close", (
			zone.doors_of("e1") == doors and zone.doors.has(Vector2i(3, 2))
	), str(zone.doors))
	_send(world, EndTurnCommand.new(0))
	_check.call("sapper lever phase: the door closes and its attack lands", (
			not world.state().map.object(door_id).is_open
			and world.state().get_hp("p2") < 20
			and world.state().tile_of("e1") == Vector2i(6, 4)
	), "hp %d %s" % [world.state().get_hp("p2"), _rejections(world)])


# The same board on a Rout map: the lever seals nothing the player must reach, so the Sapper
# advances.
func _test_lever_unused_on_rout() -> void:
	var world: AiWorld = _lever_world(CombatMapDefinition.Objective.ROUT, "sapper")
	var plan: EnemyPlan = world.decide("e1", {}, EnemyAI.objective_tiles(world.session))
	_check.call("sapper lever: left alone off a Seize or Defend map", (
			plan.kind == EnemyPlan.Kind.ADVANCE
	), _describe(plan))


# A Sapper with nothing to attack douses a lit Brazier whose light covers a player unit, from
# beside it; a Brute no longer does, and a Guard never did; the phase douses it.
func _test_brazier_doused() -> void:
	var world: AiWorld = _brazier_world(Vector2i(8, 1), "sapper")
	var brazier_id: String = _object_at(world, Vector2i(6, 1))
	var plan: EnemyPlan = world.decide("e1")
	_check.call("sapper brazier: douses the one lighting a foe", (
			plan.kind == EnemyPlan.Kind.USE_OBJECT
			and plan.target_id == brazier_id
			and plan.tile == Vector2i(5, 1)
			and plan.caught == 1
	), _describe(plan))
	var guard: EnemyPlan = world.decide("g1")
	_check.call("brazier: a Guard never douses", guard.kind == EnemyPlan.Kind.WAIT, (
			_describe(guard)
	))
	var brute_world: AiWorld = _brazier_world(Vector2i(8, 1))
	var brute: EnemyPlan = brute_world.decide("e1")
	_check.call("brazier: a Brute no longer douses", brute.kind == EnemyPlan.Kind.ADVANCE, (
			_describe(brute)
	))
	_register(world)
	_send(world, EndTurnCommand.new(0))
	_check.call("sapper brazier phase: doused", (
			not world.state().map.object(brazier_id).is_lit
	), _rejections(world))


# With no player unit in its light, the lit Brazier is left alone: the Sapper advances.
func _test_brazier_left_lit() -> void:
	var world: AiWorld = _brazier_world(Vector2i(13, 1), "sapper")
	var plan: EnemyPlan = world.decide("e1")
	_check.call("sapper brazier: left lit when it lights no foe", (
			plan.kind == EnemyPlan.Kind.ADVANCE
	), _describe(plan))


# Past a wall no walk crosses, a Sapper takes a Passage to the foe beside its far end and attacks
# it from there in the same turn. Its intent shows the Passage, then the attack from the far end;
# its danger zone reaches past the far end; the phase leaves it there, the hit landed.
func _test_sapper_passage() -> void:
	var world: AiWorld = _passage_world()
	var near_id: String = _object_at(world, Vector2i(2, 1))
	var plan: EnemyPlan = world.decide("e1")
	var follow: EnemyPlan = plan.follow_up
	_check.call("sapper passage: takes it to strike the foe past the wall", (
			plan.kind == EnemyPlan.Kind.USE_OBJECT
			and plan.target_id == near_id
			and plan.tile == Vector2i(2, 1)
			and plan.caught == 0
			and follow != null
			and follow.kind == EnemyPlan.Kind.ATTACK
			and follow.target_id == "p1"
			and follow.tile == Vector2i(8, 1)
	), _describe(plan))
	_register(world)
	var shown: EnemyIntent = _intent(world, "e1")
	_check.call("sapper passage intent: the Passage, then the attack from its far end", (
			shown != null
			and shown.kind == EnemyIntent.Kind.USE_OBJECT
			and shown.target_id == near_id
			and shown.follow_up != null
			and shown.follow_up.kind == EnemyIntent.Kind.ATTACK
			and shown.follow_up.tile == Vector2i(8, 1)
	), "none" if shown == null else shown.describe())
	_check.call("sapper passage danger zone: reaches the foe past the far end", (
			world.session.intents.danger.tiles_of("e1").has(Vector2i(9, 1))
	))
	_send(world, EndTurnCommand.new(0))
	_check.call("sapper passage phase: across, and its attack lands", (
			world.state().tile_of("e1") == Vector2i(8, 1) and world.state().get_hp("p1") < 20
	), "at %s hp %d %s" % [
		world.state().tile_of("e1"), world.state().get_hp("p1"), _rejections(world),
	])


# Kills still come first: with a lit Brazier lighting one foe and a foe beside it at 1 HP, the
# Sapper strikes the kill and leaves the Brazier.
func _test_sapper_kill_first() -> void:
	var world: AiWorld = _brazier_world(Vector2i(8, 1), "sapper")
	world.add_player("p_weak", Vector2i(0, 0))
	world.wound("p_weak", 1)
	var plan: EnemyPlan = world.decide("e1")
	_check.call("sapper: a kill beats its objects", (
			plan.kind == EnemyPlan.Kind.ATTACK
			and plan.target_id == "p_weak"
			and plan.is_kill
			and plan.decided_by == EnemyPlan.Step.KILL
	), _describe(plan))


# The free use's rules, on the lever board: a Sapper's first object use each turn leaves its action
# (the door closes, it hasn't acted); then it acts only from where it stands, and a second use
# takes its action. A player unit's use and a Brute's are unchanged. A mirror following the facts
# reads the same rule.
func _test_free_use_rules() -> void:
	var world: AiWorld = _lever_world(CombatMapDefinition.Objective.SEIZE, "sapper")
	var engine: EffectEngine = world.engine()
	var state: CombatState = world.state()
	var lever_id: String = _object_at(world, Vector2i(6, 4))
	var door_id: String = _object_at(world, Vector2i(3, 2))
	state.move_unit("e1", Vector2i(6, 4))
	var is_free: bool = MapObjects.is_free_use(engine, state, "e1")
	var reason: String = MapObjects.use(engine, state, "e1", lever_id)
	engine.drain()
	var sapper: CombatUnitState = state.unit("e1")
	_check.call("free use: the first leaves its action", (
			is_free
			and reason.is_empty()
			and not state.map.object(door_id).is_open
			and not sapper.has_acted
			and sapper.has_used_free_object
			and not MapObjects.is_free_use(engine, state, "e1")
	), reason)
	state.phase_side = CombatFact.CombatSide.ENEMY
	var walk: Array[Vector2i] = [Vector2i(6, 4), Vector2i(7, 4)]
	var moving: UnitTurnCommand = UnitTurnCommand.new(
			-1, "e1", UnitTurnCommand.Action.WAIT, "", walk
	)
	_check.call("free use: then it acts from where it stands", (
			moving.validate(world.session) == "e1 acts from where it used its object"
			and UnitTurnCommand.new(-1, "e1").validate(world.session).is_empty()
	), moving.validate(world.session))
	state.phase_side = CombatFact.CombatSide.PLAYER
	MapObjects.use(engine, state, "e1", lever_id)
	engine.drain()
	_check.call("free use: a second use takes its action", (
			sapper.has_acted and state.map.object(door_id).is_open
	))
	_check.call("free use: never a player unit's", (
			not MapObjects.is_free_use(engine, state, "p1")
			and not MapObjects.works_objects(engine, state, "p1")
	))

	var mirror: AiWorld = _lever_world(CombatMapDefinition.Objective.SEIZE, "sapper")
	mirror.state().move_unit("e1", Vector2i(6, 4))
	var used: CombatFact = CombatFact.new(CombatFact.Kind.OBJECT_USED, "e1", lever_id)
	var facts: Array[CombatFact] = [used]
	mirror.state().follow(mirror.engine(), facts)
	var copy: CombatUnitState = mirror.state().unit("e1")
	var first_free: bool = not copy.has_acted and copy.has_used_free_object
	mirror.state().follow(mirror.engine(), facts)
	_check.call("free use: a mirror follows the same rule", first_free and copy.has_acted)


# A player unit with Sapper's Fuse pulling a lever gains 3 Block, and the pull is its action, as
# before.
func _test_sappers_fuse_on_lever() -> void:
	var world: AiWorld = _lever_world(CombatMapDefinition.Objective.SEIZE)
	var lever_id: String = _object_at(world, Vector2i(6, 4))
	world.state().move_unit("p1", Vector2i(6, 3))
	for instance: EffectInstance in Loadout.heirloom_effects(
			_catalog, "sappers_fuse", 0, world.session.ids
	):
		world.engine().register(instance)
	_register(world)
	var walk: Array[Vector2i] = [Vector2i(6, 3), Vector2i(6, 4)]
	_send(world, UnitTurnCommand.new(0, "p1", UnitTurnCommand.Action.USE_OBJECT, lever_id, walk))
	_check.call("sapper's fuse: a player's pull gives 3 Block and takes its action", (
			world.state().get_block("p1") == 3 and world.state().unit("p1").has_acted
	), "block %d" % [world.state().get_block("p1")])


# 8 by 4 Plain: a keg at (5, 1); attacker e1 (a Brute unless named) at (1, 1), its Hedge Healer
# ally e2 beside the keg at (5, 0) (it never attacks); p_near at (0, 3), in e1's reach; p_weak at
# (6, 1), beside the keg, at weak_hp. e1 stands beside the keg at (4, 1), 3 tiles away; every tile
# it could strike p_weak from is 6 away.
func _keg_world(weak_hp: int, attacker: String = "brute") -> AiWorld:
	var world: AiWorld = _object_world(_plain(8, 4), [[Vector2i(5, 1), KEG]])
	world.add_enemy("e1", attacker, Vector2i(1, 1))
	world.add_enemy("e2", "hedge_healer", Vector2i(5, 0))
	world.add_player("p_near", Vector2i(0, 3))
	world.add_player("p_weak", Vector2i(6, 1))
	world.wound("p_weak", weak_hp)
	return world


# 8 by 3 Plain: a chest holding CHEST_LOOT at (4, 1), the Cutthroat c1 at (1, 1) and the player's
# p1 at (1, 0), beside it, at foe_hp. placed: whether the units are placed (a save loads them).
func _chest_world(foe_hp: int, placed: bool = true) -> AiWorld:
	var world: AiWorld = _object_world(_plain(8, 3), [[Vector2i(4, 1), CHEST]])
	world.state().map.contents[0] = CHEST_LOOT.duplicate()
	if not placed:
		return world
	world.add_enemy("c1", "cutthroat", Vector2i(1, 1))
	world.add_player("p1", Vector2i(1, 0))
	world.wound("p1", foe_hp)
	return world


# On the door board outdoors, a player flier's move tiles (what the board offers) reach past the
# closed door and not onto it, the path the board sends crosses it, and the real move lands there;
# a move ending on the door is rejected. Indoors the board offers nothing past it.
func _test_flier_preview_and_move() -> void:
	var past: Vector2i = Vector2i(4, 2)
	var world: AiWorld = _door_world(false)
	_flier_player(world, "p1", Vector2i(1, 2))
	_register(world)
	var tiles: Array[Vector2i] = TurnInputModel.move_tiles(world.session, "p1")
	var path: Array[Vector2i] = TurnInputModel.path_to(world.session, "p1", past)
	var expected: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 2), DOOR_TILE, past]
	_check.call("flier preview: offers the tile past the door, not the door", (
			tiles.has(past) and not tiles.has(DOOR_TILE)
			and TurnInputModel.path_to(world.session, "p1", DOOR_TILE).is_empty()
	), str(tiles))
	_check.call("flier preview: its path crosses the door", path == expected, str(path))
	var onto: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 2), DOOR_TILE]
	world.session.submit(UnitTurnCommand.new(0, "p1", UnitTurnCommand.Action.WAIT, "", onto))
	var refused: CombatSession.FactBatch = world.session.resolve_next()
	_check.call("flier move: one ending on the door is rejected", (
			refused != null and refused.is_rejected()
			and refused.rejected_reason.contains("can't stand on (3, 2)")
	), "none" if refused == null else refused.rejected_reason)
	_send(world, UnitTurnCommand.new(0, "p1", UnitTurnCommand.Action.WAIT, "", path))
	_check.call("flier move: the real move lands where the preview showed", (
			world.state().tile_of("p1") == past
	), str(world.state().tile_of("p1")))

	var roofed: AiWorld = _door_world(true)
	_flier_player(roofed, "p1", Vector2i(1, 2))
	_register(roofed)
	_check.call("flier preview: indoors, nothing past the door", (
			not TurnInputModel.move_tiles(roofed.session, "p1").has(past)
			and TurnInputModel.path_to(roofed.session, "p1", past).is_empty()
	), str(TurnInputModel.move_tiles(roofed.session, "p1")))


# An enemy flier (a Brute made to fly; no enemy class flies yet) on the door board's east side,
# the player's p1 at (1, 2): outdoors its reach and danger zone cross the closed door, never
# ending on it, and it attacks p1 from (2, 2) through the door; indoors it can't.
func _test_enemy_flier_over_door() -> void:
	var world: AiWorld = _door_world(false)
	world.add_enemy("e1", "brute", Vector2i(5, 2))
	world.state().unit("e1").movement_type = CombatGrid.MovementType.FLIER
	world.add_player("p1", Vector2i(1, 2))
	var reach: Dictionary[Vector2i, int] = Pathing.reach(world.engine(), world.state(), "e1")
	var zone: Array[Vector2i] = DangerZone.tiles_for(world.engine(), "e1")
	_check.call("enemy flier: reaches past the door, not onto it", (
			reach.has(Vector2i(2, 2)) and not reach.has(DOOR_TILE)
	), str(reach.keys()))
	_check.call("enemy flier: its danger zone crosses the door", zone.has(Vector2i(1, 2)), (
			str(zone)
	))
	var plan: EnemyPlan = world.decide("e1")
	_check.call("enemy flier: attacks through the door", (
			plan.kind == EnemyPlan.Kind.ATTACK
			and plan.target_id == "p1"
			and plan.tile == Vector2i(2, 2)
			and plan.path.has(DOOR_TILE)
	), "%s path %s" % [_describe(plan), plan.path])

	var roofed: AiWorld = _door_world(true)
	roofed.add_enemy("e1", "brute", Vector2i(5, 2))
	roofed.state().unit("e1").movement_type = CombatGrid.MovementType.FLIER
	roofed.add_player("p1", Vector2i(1, 2))
	var shut: EnemyPlan = roofed.decide("e1")
	_check.call("enemy flier: indoors, the door holds it", (
			not DangerZone.tiles_for(roofed.engine(), "e1").has(Vector2i(1, 2))
			and shut.kind != EnemyPlan.Kind.ATTACK
	), _describe(shut))


# The door board on a Seize map with the door open and a Sapper at (8, 4), its lever 2 away: it
# pulls the lever to seal a foe on foot from the seize tile, but not a flier outdoors, whose route
# a closed door doesn't lengthen; indoors it seals the flier too. Its danger zone still marks the
# door it can move, for a flier as for anyone: the door still stops every other unit, and a flier
# can't stand in it.
func _test_sapper_door_and_flier() -> void:
	var foot: AiWorld = _door_world(false, CombatMapDefinition.Objective.SEIZE, true)
	foot.add_enemy("e1", "sapper", Vector2i(8, 4))
	foot.add_player("p1", Vector2i(0, 2))
	var lever_id: String = _object_at(foot, Vector2i(6, 4))
	var sealed: EnemyPlan = foot.decide("e1", {}, EnemyAI.objective_tiles(foot.session))
	_check.call("sapper door: seals a foe on foot", (
			sealed.kind == EnemyPlan.Kind.USE_OBJECT and sealed.target_id == lever_id
	), _describe(sealed))

	var outdoors: AiWorld = _door_world(false, CombatMapDefinition.Objective.SEIZE, true)
	outdoors.add_enemy("e1", "sapper", Vector2i(8, 4))
	_flier_player(outdoors, "p1", Vector2i(0, 2))
	var left: EnemyPlan = outdoors.decide("e1", {}, EnemyAI.objective_tiles(outdoors.session))
	_check.call("sapper door: outdoors, leaves the lever to a flier", (
			not (left.kind == EnemyPlan.Kind.USE_OBJECT and left.target_id == lever_id)
	), _describe(left))
	_register(outdoors)
	var zone: DangerZone = outdoors.session.intents.danger
	_check.call("sapper door: its door is still marked", (
			zone.doors_of("e1") == [DOOR_TILE] and zone.doors.has(DOOR_TILE)
	), str(zone.doors))

	var indoors: AiWorld = _door_world(true, CombatMapDefinition.Objective.SEIZE, true)
	indoors.add_enemy("e1", "sapper", Vector2i(8, 4))
	_flier_player(indoors, "p1", Vector2i(0, 2))
	var roofed: EnemyPlan = indoors.decide("e1", {}, EnemyAI.objective_tiles(indoors.session))
	_check.call("sapper door: indoors, seals a flier too", (
			roofed.kind == EnemyPlan.Kind.USE_OBJECT and roofed.target_id == lever_id
	), _describe(roofed))


# 10 by 5: spiked walls down column 3 but for a door at DOOR_TILE (lever group 0), closed unless
# is_open, so it is the only way across, for fliers too; its lever at (6, 4), a seize tile at
# (9, 2). Indoors when is_indoors; the battle's objective is objective.
func _door_world(
		is_indoors: bool,
		objective: CombatMapDefinition.Objective = CombatMapDefinition.Objective.ROUT,
		is_open: bool = false
) -> AiWorld:
	var rows: Array[String] = []
	for y: int in 5:
		var cells: PackedStringArray = []
		for x: int in 10:
			cells.append("spiked_wall" if x == DOOR_TILE.x and y != DOOR_TILE.y else "plain")
		rows.append(" ".join(cells))
	var world: AiWorld = _object_world(rows, [
		[DOOR_TILE, DOOR, 0],
		[Vector2i(6, 4), LEVER, 0],
	], [Vector2i(9, 2)])
	world.session.layout.is_indoors = is_indoors
	if is_open:
		var door: MapState.ObjectState = world.state().map.object(_object_at(world, DOOR_TILE))
		door.is_open = true
		world.state().map.set_blocking(door.tile, MapState.Blocking.NONE)
	var setup: CombatEncounter.EncounterSetup = CombatEncounter.EncounterSetup.new()
	setup.map = CombatMapDefinition.new()
	setup.map.objective = objective
	setup.map.is_indoors = is_indoors
	setup.layout = world.session.layout
	world.session.setup = setup
	return world


# A player unit on tile that flies (the Freewing's movement type).
func _flier_player(world: AiWorld, unit_id: String, tile: Vector2i) -> void:
	world.add_player(unit_id, tile)
	world.state().unit(unit_id).movement_type = CombatGrid.MovementType.FLIER


# 10 by 5: a wall down column 3 but for an open door at (3, 2) (lever group 0), its lever at
# (6, 4); the player's p1 at (0, 2), attacker e1 (a Brute unless named) at (8, 4), a seize tile at
# (9, 2); with foe_beside, the player's p2 at (6, 3), beside the lever, whose route the door
# doesn't hold. The battle's objective is objective, so EnemyAI.objective_tiles reads the seize
# tile only on a Seize map.
func _lever_world(
		objective: CombatMapDefinition.Objective,
		attacker: String = "brute",
		foe_beside: bool = false
) -> AiWorld:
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
	setup.map.objective = objective
	setup.layout = world.session.layout
	world.session.setup = setup
	world.add_enemy("e1", attacker, Vector2i(8, 4))
	world.add_player("p1", Vector2i(0, 2))
	if foe_beside:
		world.add_player("p2", Vector2i(6, 3))
	return world


# 14 by 3 Plain: a lit Brazier at (6, 1); attacker e1 (a Brute unless named) at (2, 1) and an
# Armored Goblin g1 (a Guard) at (4, 0), each able to reach (5, 1) beside it; the player's p1 at
# foe_tile. Every tile either enemy could strike (8, 1) or (13, 1) from is beyond its movement
# (3 for e1, the Armored Goblin's 2).
func _brazier_world(foe_tile: Vector2i, attacker: String = "brute") -> AiWorld:
	var world: AiWorld = _object_world(_plain(14, 3), [[Vector2i(6, 1), BRAZIER]])
	world.state().map.object(_object_at(world, Vector2i(6, 1))).is_lit = true
	world.add_enemy("e1", attacker, Vector2i(2, 1))
	world.add_enemy("g1", "armored_goblin", Vector2i(4, 0))
	world.add_player("p1", foe_tile)
	return world


# 12 by 3: a wall down column 5; a Passage linking (2, 1) and (8, 1); the Sapper e1 at (0, 1) and
# the player's p1 at (9, 1), beside the far end, which no walk reaches.
func _passage_world() -> AiWorld:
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
	world.add_enemy("e1", "sapper", Vector2i(0, 1))
	world.add_player("p1", Vector2i(9, 1))
	return world


# A world on rows with spots ([tile, ObjectKind, group id, pair id]) placed as object spots and
# seize markers on seize, objects placed before any unit.
func _object_world(
		rows: Array[String], spots: Array, seize: Array[Vector2i] = []
) -> AiWorld:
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


# The id of the object on tile; empty when none.
func _object_at(world: AiWorld, tile: Vector2i) -> String:
	for object_id: String in world.state().map.objects:
		if world.state().map.objects[object_id].tile == tile:
			return object_id
	return ""


# The intent the latest intents show for unit_id; null when none.
func _intent(world: AiWorld, unit_id: String) -> EnemyIntent:
	if world.session.intents == null:
		return null
	return world.session.intents.intent_of(unit_id)


# The AI and intents registered and turn 1 open, as a battle has them.
func _register(world: AiWorld) -> void:
	EnemyAI.register(world.session, _catalog)
	Intents.register(world.session, _catalog)
	world.session.open_battle()


func _send(world: AiWorld, command: Command) -> void:
	world.session.submit(command)
	var batch: CombatSession.FactBatch = world.session.resolve_next()
	if batch != null and batch.is_rejected():
		_check.call("send: %s accepted" % [batch.label], false, batch.rejected_reason)


# Every enemy plan the AI rejected into a Wait, as its diagnostics name them.
func _rejections(world: AiWorld) -> String:
	var rejected: PackedStringArray = []
	for line: String in world.engine().diagnostics:
		if line.begins_with("EnemyAI") or line.begins_with("PhaseRunner"):
			rejected.append(line)
	return "; ".join(rejected)


static func _attack_text(attack: CombatForecast.AttackForecast) -> String:
	if attack == null:
		return "no attack"
	return "p %s roll %d hit %s" % [attack.hit_probability, attack.hit_roll, attack.is_hit]


static func _describe(plan: EnemyPlan) -> String:
	if plan == null:
		return "null"
	var then: String = ""
	if plan.follow_up != null:
		then = ", then %s -> %s at %s" % [
			EnemyPlan.Kind.find_key(plan.follow_up.kind),
			plan.follow_up.target_id,
			plan.follow_up.tile,
		]
	return "%s %s -> %s at %s (%s, kill %s %s, caught %d%s)" % [
		plan.actor_id,
		EnemyPlan.Kind.find_key(plan.kind),
		plan.target_id,
		plan.tile,
		EnemyPlan.Step.find_key(plan.decided_by),
		plan.is_kill,
		plan.kill_chance,
		plan.caught,
		then,
	]


# Rows of Plain, width tiles by height, as AiWorld reads them.
static func _plain(width: int, height: int) -> Array[String]:
	var cells: PackedStringArray = []
	cells.resize(width)
	cells.fill("plain")
	var rows: Array[String] = []
	for _y: int in height:
		rows.append(" ".join(cells))
	return rows
