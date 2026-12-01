# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     goblin_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## The goblin classes' cases on the real catalog (enemy-roster.md; rebalance-and-features.md
## RF-059, RF-061, RF-043): the Goblin's Flank on and off, in the exchange, the forecast panel and
## the AI's estimate; the Warcaller's songs, War Song on odd turns and Blade Ward on even ones, to
## adjacent allies only, War Song's +3 lasting one attack, nothing on a miss; and the Sapper's
## Wrench three times as effective against a powder keg and debris, and not against a unit.
## Reports each case through the check callable it is given.
##
## Battles roll with [ForecastRolls] (every hit lands) unless a case says otherwise. The Flank and
## song amounts are read as differences or stat values, so the cases hold whatever the boards'
## other numbers are.
##
## @tutorial(Enemy roster): docs/design/enemy-roster.md

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "enemies/roster"

# A preloaded script used as a type (gdscript.md, Naming): the helper has no class name.
const AiWorld = preload("res://tests/enemies/ai_world.gd")

const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK

# Flank's bonus and War Song's (enemy-roster.md, Traits; RF-059, RF-061).
const FLANK_BONUS: int = 2
const WAR_SONG_BONUS: int = 3

# Blade Ward's Block (RF-061).
const BLADE_WARD_BLOCK: int = 4

# How many times the Sapper's Wrench counts against a breakable (RF-043), and its damage.
const WRENCH_TIMES: int = 3
const WRENCH_DAMAGE: int = 7

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_test_flank_exchange()
	_test_flank_estimates()
	_test_war_song()
	_test_blade_ward()
	_test_no_song_on_a_miss()
	_test_wrench_on_objects()


# A Goblin's hit on an Archer deals 2 more while another Goblin stands beside the Archer; an ally
# beside only the attacker, or a player unit beside the Archer, adds nothing.
func _test_flank_exchange() -> void:
	var boards: Dictionary[String, Array] = {
		"alone": [],
		"ally beside the target": [["e2", "goblin_axe", Vector2i(3, 1)]],
		"ally beside the attacker only": [["e2", "goblin_axe", Vector2i(1, 0)]],
		"a foe beside the target": [["p2", "", Vector2i(2, 0)]],
	}
	var dealt: Dictionary[String, int] = {}
	for label: String in boards:
		var world: AiWorld = _flank_world(boards[label])
		var attack: Array[UnitTurnCommand] = [_attack("e1", "p1")]
		var facts: Array[CombatFact] = _play_turn(world, 1, attack)
		dealt[label] = _first_hit(facts, "p1")
	var gaps: PackedStringArray = []
	for label: String in boards:
		gaps.append("%s %d" % [label, dealt[label] - dealt["alone"]])
	_check.call("flank: +2 only while another ally stands beside the target", (
			", ".join(gaps) == "alone 0, ally beside the target 2, ally beside the attacker only 0"
					+ ", a foe beside the target 0"
	), ", ".join(gaps))


# What the player sees and what the AI weighs agree with what lands, Flank on and off: the
# forecast panel's first hit, the AI's planned first hit, and the exchange's.
func _test_flank_estimates() -> void:
	var rows: PackedStringArray = []
	for is_flanked: bool in [false, true]:
		var allies: Array = [["e2", "goblin_axe", Vector2i(3, 1)]] if is_flanked else []
		var world: AiWorld = _flank_world(allies)
		var estimates: Array[int] = [-1, -1]
		var forecast: Callable = func(at: CombatSession, _left: int) -> void:
			var panel: CombatForecast.ExchangeForecast = CombatForecast.exchange(
					at.engine, _attack("e1", "p1"), ForecastRolls.new(), false
			)
			if panel != null and not panel.attacks.is_empty():
				estimates[0] = panel.attacks[0].damage
			var plan: EnemyPlan = EnemyAI.decide(at.engine, _catalog, "e1")
			var planned: CombatForecast.ExchangeForecast = (
					null if plan == null else plan.forecast as CombatForecast.ExchangeForecast
			)
			if planned != null and not planned.attacks.is_empty() and plan.target_id == "p1":
				estimates[1] = planned.attacks[0].damage
		var attack: Array[UnitTurnCommand] = [_attack("e1", "p1")]
		var facts: Array[CombatFact] = _play_turn(world, 1, attack, forecast)
		rows.append("%s: panel %d, ai %d, dealt %d" % [
			"flanked" if is_flanked else "alone", estimates[0], estimates[1],
			_first_hit(facts, "p1"),
		])
	var agree: bool = rows.size() == 2
	var values: Array[int] = []
	for row: String in rows:
		var numbers: PackedStringArray = row.get_slice(": ", 1).split(", ")
		var shown: PackedInt32Array = []
		for part: String in numbers:
			shown.append(part.get_slice(" ", 1).to_int())
		agree = agree and shown[0] == shown[1] and shown[1] == shown[2] and shown[0] > 0
		values.append(shown[0])
	_check.call("flank: the forecast, the AI's estimate and the hit agree, on and off", (
			agree and values[1] - values[0] == FLANK_BONUS
	), "; ".join(rows))


# Turn 1 (odd): the Warcaller's hit gives the Goblin beside it a War Song, +3 Attack, and nobody
# else one, not the Goblin two tiles off nor the Warcaller itself, and no Blade Ward; the bonus
# lasts until the end of that Goblin's next attack.
func _test_war_song() -> void:
	var world: AiWorld = _song_world(ForecastRolls.new())
	var watched: PackedStringArray = ["g_beside", "g_far", "w1"]
	var before_song: Array[int] = []
	var bonuses: Array[int] = []
	var read: Callable = func(at: CombatSession, left: int) -> void:
		# Before each command: the Warcaller's (2 left), then the Goblin's (1 left).
		for i: int in watched.size():
			if left == 2:
				before_song.append(_attack_value(at, watched[i]))
			else:
				bonuses.append(_attack_value(at, watched[i]) - before_song[i])
	var turns: Array[UnitTurnCommand] = [
		_attack("w1", "p1"),
		_attack("g_beside", "p1", [Vector2i(1, 0), Vector2i(2, 0)]),
	]
	var facts: Array[CombatFact] = _play_turn(world, 1, turns, read)
	var after: int = _attack_value(world.session, "g_beside")
	bonuses.append(after - (before_song[0] if not before_song.is_empty() else after))
	_check.call("war song: turn 1, +3 to the ally beside it only, until its next attack ends", (
			str(bonuses) == str([WAR_SONG_BONUS, 0, 0, 0])
	), "beside, far, itself, beside after its attack: %s" % [str(bonuses)])
	_check.call("war song: the song's units, and no Blade Ward on an odd turn", (
			_from(world, facts, "war_song", CombatFact.Kind.MODIFIER_GAINED) == "g_beside"
			and _from(world, facts, "blade_ward", CombatFact.Kind.BLOCK_GAINED).is_empty()
	), "war song %s; blade ward %s" % [
		_from(world, facts, "war_song", CombatFact.Kind.MODIFIER_GAINED),
		_from(world, facts, "blade_ward", CombatFact.Kind.BLOCK_GAINED),
	])


# Turn 2 (even): the Warcaller's hit gives the Goblin beside it 4 Block, Blade Ward, and nobody
# else any; no War Song.
func _test_blade_ward() -> void:
	var world: AiWorld = _song_world(ForecastRolls.new())
	var facts: Array[CombatFact] = _play_turn(world, 2, [_attack("w1", "p1")])
	var blocks: PackedStringArray = []
	for fact: CombatFact in facts:
		if fact.kind == CombatFact.Kind.BLOCK_GAINED and _is_from(world, fact, "blade_ward"):
			blocks.append("%s %d" % [fact.actor_id, fact.amount])
	_check.call("blade ward: turn 2, 4 Block to the ally beside it only, no War Song", (
			", ".join(blocks) == "g_beside %d" % [BLADE_WARD_BLOCK]
			and _from(world, facts, "war_song", CombatFact.Kind.MODIFIER_GAINED).is_empty()
	), "blade ward %s; war song %s" % [
		", ".join(blocks), _from(world, facts, "war_song", CombatFact.Kind.MODIFIER_GAINED),
	])


# A miss sings nothing: with every roll failing, the Warcaller's attack gives no War Song.
func _test_no_song_on_a_miss() -> void:
	var world: AiWorld = _song_world(ForcedRolls.new())
	var facts: Array[CombatFact] = _play_turn(world, 1, [_attack("w1", "p1")])
	var missed: bool = false
	for fact: CombatFact in facts:
		missed = missed or (fact.kind == CombatFact.Kind.MISSED and fact.actor_id == "w1")
	var sung: String = _from(world, facts, "war_song", CombatFact.Kind.MODIFIER_GAINED)
	_check.call("songs: nothing on a miss", missed and sung.is_empty(), (
			"missed %s, sung to %s" % [missed, sung]
	))


# The Sapper's Wrench counts three times against a powder keg and wooden debris (its weapon
# damage 7 becomes 21, so +14 effective), and once against an Archer, whose forecast shows no
# effectiveness; the Simple Axe on the same debris shows none either. The hit on the debris
# lands what the forecast showed.
func _test_wrench_on_objects() -> void:
	var world: AiWorld = _object_world([
		[Vector2i(1, 0), MapLayout.ObjectKind.POWDER_KEG],
		[Vector2i(1, 2), MapLayout.ObjectKind.WOODEN_DEBRIS],
	])
	world.add_enemy("s1", "sapper", Vector2i(1, 1))
	world.add_enemy("g1", "goblin_axe", Vector2i(2, 2))
	world.add_player("p1", Vector2i(0, 1), "bow")
	var keg: String = _object_at(world, Vector2i(1, 0))
	var debris: String = _object_at(world, Vector2i(1, 2))
	var extra: int = (WRENCH_TIMES - 1) * WRENCH_DAMAGE
	var rows: PackedStringArray = []
	for pair: Array in [["s1", keg], ["s1", debris], ["s1", "p1"], ["g1", debris]]:
		var found: CombatForecast.ExchangeForecast = CombatForecast.exchange(
				world.engine(), _attack(str(pair[0]), str(pair[1])), ForecastRolls.new()
		)
		var side: CombatForecast.SideForecast = null if found == null else found.attacker
		var shown: float = -1.0
		if side != null and side.breakdown != null:
			shown = side.breakdown.effectiveness
		rows.append("%s %s" % [pair[0], roundi(shown)])
	_check.call("wrench: x3 against a keg and debris, not against a unit or with an axe", (
			", ".join(rows) == "s1 %d, s1 %d, s1 0, g1 0" % [extra, extra]
	), ", ".join(rows))

	var hp_before: int = world.state().get_hp(debris)
	var panel: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			world.engine(), _attack("s1", debris), ForecastRolls.new()
	)
	var shown_damage: int = -1 if panel == null else panel.attacker.damage
	_play_turn(world, 1, [_attack("s1", debris)])
	var taken: int = hp_before - world.state().get_hp(debris)
	_check.call("wrench: the hit on the debris deals what the forecast showed", (
			shown_damage > extra and taken == shown_damage
	), "shown %d, taken %d" % [shown_damage, taken])

	var tagged: PackedStringArray = []
	var kinds: Array[EffectCatalog.Kind] = [
		EffectCatalog.Kind.UNIT_TYPE, EffectCatalog.Kind.ENEMY_CLASS,
	]
	for kind: EffectCatalog.Kind in kinds:
		for resource: Resource in _catalog.all_of(kind):
			var unit_type: UnitTypeDefinition = resource as UnitTypeDefinition
			if unit_type != null and unit_type.tags.has(ContentIds.TAG_BREAKABLE):
				tagged.append(unit_type.id)
	_check.call("wrench: no unit type or enemy class carries the breakable tag", (
			tagged.is_empty()
	), str(tagged))


# 6 by 3 Plain: the Goblin e1 (Simple Sword) at (1, 1), the player's Archer-like p1 (a bow, so it
# never counters beside it) at (2, 1), and each of others ([id, class, tile]; an empty class is a
# player unit) placed on its tile.
func _flank_world(others: Array) -> AiWorld:
	var world: AiWorld = AiWorld.new(_catalog, _plain(6, 3), ForecastRolls.new())
	world.add_enemy("e1", "goblin_sword", Vector2i(1, 1))
	world.add_player("p1", Vector2i(2, 1), "bow")
	# Untyped: each entry is an array literal.
	for entry: Variant in others:
		var other: Array = entry
		if str(other[1]).is_empty():
			world.add_player(str(other[0]), other[2] as Vector2i, "bow")
		else:
			world.add_enemy(str(other[0]), str(other[1]), other[2] as Vector2i)
	return world


# 6 by 3 Plain: the Warcaller w1 at (1, 1), its foe p1 (a bow, so it never counters beside it) at
# (2, 1), a Goblin g_beside at (1, 0) beside the Warcaller and a Goblin g_far at (3, 2), two
# tiles from it. rolls: the session's roll source.
func _song_world(rolls: RollSource) -> AiWorld:
	var world: AiWorld = AiWorld.new(_catalog, _plain(6, 3), rolls)
	world.add_enemy("w1", "warcaller", Vector2i(1, 1))
	world.add_enemy("g_beside", "goblin_sword", Vector2i(1, 0))
	world.add_enemy("g_far", "goblin_lance", Vector2i(3, 2))
	world.add_player("p1", Vector2i(2, 1), "bow")
	return world


# 4 by 3 Plain with objects ([tile, ObjectKind]) placed as object spots before any unit.
func _object_world(spots: Array) -> AiWorld:
	var world: AiWorld = AiWorld.new(_catalog, _plain(4, 3), ForecastRolls.new())
	var layout: MapLayout = world.session.layout
	# Untyped: each spot is an array literal.
	for spot: Variant in spots:
		var entry: Array = spot
		layout.add_marker(
				MapLayout.MarkerKind.OBJECT_SPOT, entry[0] as Vector2i, entry[1] as int
		)
	layout.index_markers()
	MapObjects.place(world.session)
	return world


# Opens world's battle and plays to the enemy phase of turn: every earlier enemy phase waits, and
# in that one the enemies act as commands say, in order; before(session, commands left), when
# valid, runs as each is asked for. Returns that enemy phase's facts, from its player Phase End.
func _play_turn(
		world: AiWorld,
		turn: int,
		commands: Array[UnitTurnCommand],
		before: Callable = Callable()
) -> Array[CombatFact]:
	var queue: Array[UnitTurnCommand] = commands.duplicate()
	world.session.hooks.add(CombatHooks.Hook.ENEMY_COMMANDS, func(at: CombatSession) -> Command:
		if at.state.turn != turn or queue.is_empty():
			return null
		if before.is_valid():
			before.call(at, queue.size())
		return queue.pop_front()
	)
	world.session.open_battle()
	var facts: Array[CombatFact] = []
	for played: int in turn:
		var start: int = world.engine().fact_log.size()
		world.session.submit(EndTurnCommand.new(0))
		var batch: CombatSession.FactBatch = world.session.resolve_next()
		if batch != null and batch.is_rejected():
			_check.call("play: end turn %d accepted" % [played + 1], false, batch.rejected_reason)
		facts = world.engine().fact_log.slice(start)
	return facts


# An enemy attack on target along path (its own tile first; empty to stay).
static func _attack(
		attacker: String, target: String, path: Array[Vector2i] = []
) -> UnitTurnCommand:
	return UnitTurnCommand.new(-1, attacker, ATTACK, target, path)


# unit_id's Attack stage outside any attack: its weapon's damage plus its timed modifiers' and
# always-on effects', which Flank (an attack's condition) never adds to.
static func _attack_value(session: CombatSession, unit_id: String) -> int:
	return session.stats(unit_id).get_int(DamageStage.Key.ATTACK)


# The damage of the first hit target took in facts, before its armor and Block (Hit taken, which
# splash never records): what the forecast's damage shows; -1 for none.
static func _first_hit(facts: Array[CombatFact], target: String) -> int:
	for fact: CombatFact in facts:
		if fact.kind == CombatFact.Kind.HIT_TAKEN and fact.actor_id == target:
			return fact.amount
	return -1


# The units a fact of kind from the effect named effect_id is about, in fact order.
static func _from(
		world: AiWorld, facts: Array[CombatFact], effect_id: String, kind: CombatFact.Kind
) -> String:
	var units: PackedStringArray = []
	for fact: CombatFact in facts:
		if fact.kind == kind and _is_from(world, fact, effect_id):
			units.append(fact.actor_id)
	return ", ".join(units)


# Whether fact came from an instance of the effect named effect_id.
static func _is_from(world: AiWorld, fact: CombatFact, effect_id: String) -> bool:
	var instance: EffectInstance = world.engine().get_instance(fact.source_effect_id)
	return instance != null and instance.definition.id == effect_id


# The id of the object on tile; empty when none.
static func _object_at(world: AiWorld, tile: Vector2i) -> String:
	for object_id: String in world.state().map.objects:
		if world.state().map.objects[object_id].tile == tile:
			return object_id
	return ""


static func _plain(width: int, height: int) -> Array[String]:
	var rows: Array[String] = []
	for y: int in height:
		var cells: PackedStringArray = []
		for x: int in width:
			cells.append("plain")
		rows.append(" ".join(cells))
	return rows
