# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     rework_forecast_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## The forecast's cases for the combat rework (profiles-and-defense.md; ui/display suite): the
## armor line for each damage type; damage past armor; Stance after each hit with the Exposed
## mark; a counter Off-balance cancels for certain and one cancelled only if Stance breaks; the
## Smash, Slip and Steadfast tags; the crit line's order (attack × multiplier − armor) and an
## effect's multiplier; and, for each, the forecast's numbers equal to the exchange it previews,
## resolved on the same session with forced rolls. The busiest forecast still fits the battle's
## panel column at 1280×720. Duels on a plain map in a real [CombatSession]; no autoload named.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const AiWorld = preload("res://tests/enemies/ai_world.gd")

const FORECAST_SCENE: PackedScene = preload("res://ui/battle/forecast/forecast_panel.tscn")

const PLAIN_8X8: Array[String] = [
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
]

# A weapon Hit past the plain's avoid, so a hit can't miss (its Hit clamps to 100).
const SURE_HIT: int = 120

const PHYSICAL: CombatFact.DamageType = CombatFact.DamageType.PHYSICAL
const MAGIC: CombatFact.DamageType = CombatFact.DamageType.MAGIC

# Weapon presets: damage, AtkX, profile, range min, range max, Hit, weight, weapon type, damage
# type. game-vision.md's Simple weapons (the combat tests' CombatWorld presets), every hit sure so
# a forecast's all-hits line is certain unless a case lowers it.
const PRESETS: Dictionary[String, Array] = {
	"sword": [5, 1, WeaponProfile.Profile.NIMBLE, 1, 1, SURE_HIT, 8, "sword", PHYSICAL],
	"axe": [10, 1, WeaponProfile.Profile.POWER, 1, 1, SURE_HIT, 15, "axe", PHYSICAL],
	"lance": [7, 1, WeaponProfile.Profile.BALANCE, 1, 1, SURE_HIT, 12, "lance", PHYSICAL],
	"bow": [6, 1, WeaponProfile.Profile.NONE, 2, 3, SURE_HIT, 5, "bow", PHYSICAL],
	"gauntlets": [2, 2, WeaponProfile.Profile.NONE, 1, 1, SURE_HIT, 1, "gauntlets", PHYSICAL],
	"dagger": [2, 1, WeaponProfile.Profile.NIMBLE, 1, 2, SURE_HIT, 3, "dagger", PHYSICAL],
	"fire": [5, 1, WeaponProfile.Profile.BALANCE, 1, 2, SURE_HIT, 1, "anima", MAGIC],
}

# Every duel unit's bases: exchange_cases.gd's, with HP 30 so no case's hits defeat it.
const BASES: Dictionary = {
	CombatValue.Key.HP: 30.0,
	CombatValue.Key.STANCE_MAX: 2.0,
	CombatValue.Key.MOVEMENT: 5.0,
	CombatValue.Key.MGT: 3.0,
	CombatValue.Key.SPD: 5.0,
	CombatValue.Key.DEF: 2.0,
	CombatValue.Key.RES: 1.0,
	CombatValue.Key.CON: 20.0,
}

# The forecast panel's column at the 1280×720 base size: panel_host.tscn's Scroll, 308 to 8 from
# the right and 112 from the top to 72 from the bottom.
const PANEL_AREA: Vector2 = Vector2(300.0, 536.0)

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the panel is added for the fit case.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_test_armor_by_damage_type()
	_test_stance_after_each_hit()
	_test_cancelled_for_certain()
	_test_cancelled_if_stance_breaks()
	_test_tags()
	_test_crit_line()
	_test_panel_fits()


# DEF 3 and RES 1: a sword meets 3 (DEF), fire 1 (RES), a Split weapon 2 ((3 + 1) / 2), Pure 0;
# Block from Before Combat is named in the cell. The sword's forecast is its exchange.
func _test_armor_by_damage_type() -> void:
	var cells: PackedStringArray = []
	var types: Array[Array] = [
		["sword", -1], ["fire", -1],
		["sword", CombatFact.DamageType.SPLIT], ["sword", CombatFact.DamageType.PURE],
	]
	for case: Array in types:
		var preset: String = case[0]
		var damage_type: int = case[1]
		var session: CombatSession = duel(preset, "bow", {}, {
			CombatValue.Key.DEF: 3.0, CombatValue.Key.RES: 1.0,
		})
		if damage_type >= 0:
			var held: CombatState.WeaponStats = session.state.weapon("w:p1")
			held.damage_type = damage_type as CombatFact.DamageType
			session.state.load_bases(session.engine, "p1")
		var model: ForecastViewModel = _model(session)
		cells.append(model.row(ForecastViewModel.ARMOR_LABEL).target)
	_same("armor: the target's cell for Physical, Magic, Split and Pure", " | ".join(cells), (
			"3 (DEF) | 1 (RES) | 2 (Split) | 0 (Pure)"
	))
	var mirrored: CombatSession = duel("sword", "bow", {}, {CombatValue.Key.DEF: 3.0})
	var shown: ForecastViewModel = _model(mirrored)
	_same("armor: damage past armor, 8 less 3", shown.row("Damage").actor, "5")
	var report: String = _mirrors(mirrored, shown, [1])
	_check.call("armor: the forecast's numbers are the exchange's", report.is_empty(), report)


# Gauntlets (AtkX 2) on a Stance-2 unit with no armor: its Stance after each hit, 2, 1, then 0 with
# the Exposed mark; the bow can't counter at range 1.
func _test_stance_after_each_hit() -> void:
	var session: CombatSession = duel("gauntlets", "bow", {}, {CombatValue.Key.DEF: 0.0})
	var model: ForecastViewModel = _model(session)
	_same("stance: before, then after each hit, Exposed marked", model.row("Stance").target, (
			"2 → 1 → 0" + ForecastViewModel.EXPOSED_MARK
	))
	_same("stance: every hit listed", model.row(ForecastViewModel.HITS_LABEL).actor, "5 · 5")
	var report: String = _mirrors(session, model, [1, 1])
	_check.call("stance: the forecast's numbers are the exchange's", report.is_empty(), report)


# Gauntlets that can't miss on a Stance-1 sword: the first hit Exposes it, so Off-balance cancels
# its counter whatever the rolls: no Hit, "Cancelled", the note, and no counter line.
func _test_cancelled_for_certain() -> void:
	var session: CombatSession = duel("gauntlets", "sword", {}, {
		CombatValue.Key.DEF: 0.0, CombatValue.Key.STANCE_MAX: 1.0,
	})
	_never_crits(session, "p1")
	var model: ForecastViewModel = _model(session)
	var found: CombatForecast.ExchangeForecast = model.forecast as CombatForecast.ExchangeForecast
	_check.call("cancelled: the forecast cancels the sword's one turn", (
			found != null and found.defender.turns == 1 and found.defender.cancelled_turns == 1
	))
	_check.call("cancelled for certain: no Hit, \"Cancelled\", the note, no counter line", (
			model.row("Hit").target == ForecastViewModel.NONE_TEXT
			and model.row("Strikes").target == ForecastViewModel.CANCELLED_TEXT
			and model.notes.has(ForecastViewModel.OFF_BALANCE_NOTE)
			and model.counter == null
	), "Hit %s, Strikes %s, notes %s" % [
		model.row("Hit").target, model.row("Strikes").target, model.notes,
	])
	# Both hits land; the second, on the Exposed sword, rolls a crit that fails.
	var report: String = _mirrors(session, model, [1, 1, 0])
	_check.call("cancelled: the forecast's numbers are the exchange's", report.is_empty(), report)

	var exposed: CombatSession = duel("gauntlets", "sword", {}, {CombatValue.Key.DEF: 0.0})
	exposed.state.set_stance("e1", 0)
	_never_crits(exposed, "p1")
	var from_start: ForecastViewModel = _model(exposed)
	_same("cancelled: Exposed from the start, for certain", from_start.row("Strikes").target, (
			ForecastViewModel.CANCELLED_TEXT
	))


# A sword with Hit 80 on a Stance-1 sword: its hit Exposes the target only if it lands, so the
# counter is cancelled only if Stance breaks; its Hit still shows, and the counter line its damage.
func _test_cancelled_if_stance_breaks() -> void:
	var session: CombatSession = duel("sword", "sword", {}, {
		CombatValue.Key.DEF: 0.0, CombatValue.Key.STANCE_MAX: 1.0,
	})
	session.state.weapon("w:p1").hit = 80
	session.state.load_bases(session.engine, "p1")
	var model: ForecastViewModel = _model(session)
	_same("cancelled if Stance breaks: the Strikes cell", model.row("Strikes").target, (
			"1 × 1" + ForecastViewModel.CANCELLED_IF_FORMAT % [1]
	))
	# The counter line's note says when it lands, so the risk note is left out.
	var risk: String = ForecastViewModel.OFF_BALANCE_RISK_NOTE % [model.target_label]
	_check.call("cancelled if Stance breaks: its Hit shows, the counter line its damage", (
			model.row("Hit").target == "100%"
			and model.counter != null
			and model.row("Damage").target == "6"
			and not model.notes.has(risk)
			and model.notes.size() == 1
	), "Hit %s, Damage %s, counter %s, notes %s" % [
		model.row("Hit").target, model.row("Damage").target, model.counter != null, model.notes,
	])


# Smash: an axe's 13 on 7 Block (no armor): Block absorbs 3 and loses 6. Slip: a dagger's 5 into
# DEF 20 armor costs 1 Stance. Steadfast: the lance holder loses 1 Stance to the gauntlets' two
# hits, the second tagged. Each forecast is its exchange.
func _test_tags() -> void:
	var smash: CombatSession = duel("axe", "bow", {}, {CombatValue.Key.DEF: 0.0})
	smash.engine.gain_block("e1", 7.0)
	var smashed: ForecastViewModel = _model(smash)
	_same("tags: Smash on its one hit, in Damage", smashed.row("Damage").actor, "13 Smash")
	_same("tags: Smash's Block loss", smashed.row("Block").target, "7 → 1")
	var report: String = _mirrors(smash, smashed, [1])
	_check.call("tags: with Smash, the forecast is the exchange", report.is_empty(), report)

	var slip: CombatSession = duel("dagger", "bow", {}, {CombatValue.Key.DEF: 20.0})
	var slipped: ForecastViewModel = _model(slip)
	_same("tags: Slip on a hit armor took", slipped.row("Damage").actor, "0 Slip")
	_same("tags: Slip's Stance", slipped.row("Stance").target, "2 → 1")
	report = _mirrors(slip, slipped, [1])
	_check.call("tags: with Slip, the forecast is the exchange", report.is_empty(), report)

	var steady: CombatSession = duel("gauntlets", "lance", {}, {
		CombatValue.Key.DEF: 0.0, CombatValue.Key.STANCE_MAX: 3.0,
	})
	var held: ForecastViewModel = _model(steady)
	_same("tags: Steadfast on the hit it capped", held.row(ForecastViewModel.HITS_LABEL).actor, (
			"5 · 5 Steadfast"
	))
	_same("tags: Steadfast's Stance", held.row("Stance").target, "3 → 2 → 2")
	report = _mirrors(steady, held, [1, 1, 1])
	_check.call("tags: with Steadfast, the forecast is the exchange", report.is_empty(), report)


# An Exposed target with DEF 2: a dagger's crit is 5 × 3 − 2 = 13, a sword's 8 × 2 − 2 = 14, the
# record's own CritX ignored; an effect replacing the multiplier (Loaded Die's ×1.5) shows it.
# The exchange with the crit passing deals what the line says.
func _test_crit_line() -> void:
	var lines: PackedStringArray = []
	var dealt: PackedStringArray = []
	for preset: String in ["dagger", "sword"]:
		var session: CombatSession = duel(preset, "bow")
		var held: CombatState.WeaponStats = session.state.weapon("w:p1")
		held.crit = 75
		held.crit_x = 5.0
		session.state.load_bases(session.engine, "p1")
		session.state.set_stance("e1", 0)
		var model: ForecastViewModel = _model(session)
		var row: ForecastViewModel.Row = model.row(ForecastViewModel.CRIT_LINE_LABEL)
		lines.append(row.actor if row != null else "none")
		var hp: int = session.state.get_hp("e1")
		_execute(session, [1, 1])
		dealt.append(str(hp - session.state.get_hp("e1")))
	_same("crit line: attack × the type's multiplier − armor", " | ".join(lines), (
			"5 × 3 − 2 = 13 | 8 × 2 − 2 = 14"
	))
	_same("crit line: the crit deals what it says", " | ".join(dealt), "13 | 14")

	var die: CombatSession = duel("dagger", "bow")
	die.state.weapon("w:p1").crit = 75
	die.state.load_bases(die.engine, "p1")
	die.state.set_stance("e1", 0)
	add_effect(die, "p1", replace_crit_x(1.5))
	var replaced: ForecastViewModel = _model(die)
	var die_row: ForecastViewModel.Row = replaced.row(ForecastViewModel.CRIT_LINE_LABEL)
	_same("crit line: an effect's ×1.5 replaces it", "none" if die_row == null else die_row.actor, (
			"5 × 1.5 − 2 = 6"
	))
	var plain: ForecastViewModel = _model(duel("dagger", "bow"))
	_check.call("crit line: none while the target has Stance", (
			plain.row(ForecastViewModel.CRIT_LINE_LABEL) == null
	))


# The busiest forecasts a plain exchange gives fit the panel's column at 1280×720 with the
# breakdown closed: a Smash through armor and Block with a counter at risk (both notes), and a crit
# line on an Exposed target with every hit listed. Longer ones (bonus turns and a defeat's chance)
# scroll in the panel host, as before.
func _test_panel_fits() -> void:
	var smash: CombatSession = duel("axe", "sword", {}, {
		CombatValue.Key.DEF: 4.0, CombatValue.Key.STANCE_MAX: 1.0,
	})
	smash.engine.gain_block("e1", 5.0)
	smash.state.weapon("w:p1").hit = 80
	smash.state.load_bases(smash.engine, "p1")
	var crit: CombatSession = duel("gauntlets", "sword")
	crit.engine.gain_block("e1", 3.0)
	crit.state.weapon("w:p1").crit = 30
	crit.state.load_bases(crit.engine, "p1")
	crit.state.set_stance("e1", 0)
	for case: Array in [["a Smash with a counter at risk", smash], ["a crit line", crit]]:
		var session: CombatSession = case[1]
		var model: ForecastViewModel = _model(session)
		var panel: ForecastPanel = FORECAST_SCENE.instantiate()
		_root.add_child(panel)
		panel.show_forecast(model)
		var needed: Vector2 = panel.get_combined_minimum_size()
		_check.call("panel fit: %s fits the 1280×720 panel column" % [case[0]], (
				needed.x <= PANEL_AREA.x and needed.y <= PANEL_AREA.y
				and model.row(ForecastViewModel.ARMOR_LABEL) != null
		), "needs %s of %s; %d rows, %d notes" % [
			needed, PANEL_AREA, model.rows.size(), model.notes.size(),
		])
		panel.free()


# A duel on an open map in a real session: p1 (seat 0) at (1, 1) holding [param own], e1 (the
## enemy) [param distance] tiles right holding [param theirs], each with [constant BASES] changed
## by its bases. Shared with rework_display_cases.gd.
func duel(
		own: String,
		theirs: String,
		own_bases: Dictionary = {},
		their_bases: Dictionary = {},
		distance: int = 1
) -> CombatSession:
	var world: AiWorld = AiWorld.new(_catalog, PLAIN_8X8)
	var session: CombatSession = world.session
	_add(session, "p1", PLAYER, 0, Vector2i(1, 1), own, own_bases)
	_add(session, "e1", ENEMY, -1, Vector2i(1 + distance, 1), theirs, their_bases)
	return session


func _add(
		session: CombatSession,
		unit_id: String,
		side: CombatFact.CombatSide,
		seat: int,
		tile: Vector2i,
		preset: String,
		changes: Dictionary
) -> void:
	var bases: Dictionary = BASES.duplicate()
	bases.merge(changes, true)
	var unit: CombatUnitState = CombatUnitState.new()
	unit.id = unit_id
	unit.side = side
	unit.seat = seat
	unit.tile = tile
	unit.hp = roundi(bases[CombatValue.Key.HP] as float)
	unit.equipped_weapon_id = "w:%s" % [unit_id]
	session.state.add_weapon(_weapon(unit.equipped_weapon_id, preset))
	session.add_unit(unit, bases)


# p1's attack on e1 from where it stands, as the forecast panel would show it.
func _model(session: CombatSession) -> ForecastViewModel:
	return ForecastViewModel.build(session, UnitTurnCommand.new(0, "p1", ATTACK, "e1"))


# Resolves p1's attack on e1 on session's own engine with outcomes as its rolls (1 lands or passes,
# 0 misses or fails); the exchange's tracker, null when none resolved.
func _execute(session: CombatSession, outcomes: Array) -> ExchangeTracker:
	var kept: Array[ExchangeTracker] = []
	session.engine.add_context_observer(func(fact: CombatFact, ctx: EffectContext) -> void:
		if fact.kind != CombatFact.Kind.ATTACK_MADE or not kept.is_empty():
			return
		if ctx != null and ctx.engine != null and ctx.engine.exchange != null:
			kept.append(ctx.engine.exchange)
	)
	session.engine.rolls = ForcedRolls.new(PackedInt32Array(outcomes))
	session.engine.begin_step()
	ExchangeResolver.resolve(session.engine, session.state, "p1", "e1")
	return null if kept.is_empty() else kept[0]


# Resolves the exchange model previews and compares its rows: the target's armor, each of p1's
# hits past armor with its tags, the target's HP and Stance after. Empty when they agree.
func _mirrors(session: CombatSession, model: ForecastViewModel, outcomes: Array) -> String:
	var problems: PackedStringArray = []
	var tracker: ExchangeTracker = _execute(session, outcomes)
	if tracker == null:
		return "no exchange resolved"
	var armor: String = model.row(ForecastViewModel.ARMOR_LABEL).target
	if not armor.begins_with("%d " % [tracker.armor_at_start.get("e1", -1)]):
		problems.append("armor %s, resolved %d" % [armor, tracker.armor_at_start.get("e1", -1)])
	var hits: PackedStringArray = []
	for index: int in tracker.hits:
		var hit: ExchangeTracker.Hit = tracker.hits[index]
		if hit.attacker_id != "p1":
			continue
		var text: String = "%d" % [hit.damage - hit.armor_absorbed]
		for tag: Array in [[hit.is_smash, "Smash"], [hit.is_slip, "Slip"],
				[hit.is_steadfast, "Steadfast"]]:
			if tag[0]:
				text += " " + (tag[1] as String)
		hits.append(text)
	var hits_row: ForecastViewModel.Row = model.row(ForecastViewModel.HITS_LABEL)
	var shown: String = model.row("Damage").actor if hits_row == null else hits_row.actor
	var resolved: String = ForecastViewModel.HIT_SEPARATOR.join(hits)
	if shown != resolved:
		problems.append("hits %s, resolved %s" % [shown, resolved])
	var hp: String = model.row("HP").target
	var after: String = "→ %d" % [session.state.get_hp("e1")]
	if not hp.contains(after):
		problems.append("HP %s, resolved %s" % [hp, after])
	var stance: String = model.row("Stance").target.trim_suffix(ForecastViewModel.EXPOSED_MARK)
	if not stance.ends_with("%d" % [session.state.get_stance("e1")]):
		problems.append("Stance %s, resolved %d" % [stance, session.state.get_stance("e1")])
	if not session.engine.diagnostics.is_empty():
		problems.append(str(session.engine.diagnostics))
	return "; ".join(problems)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\", expected \"%s\"" % [actual, expected])


# unit_id's crit chance to 0, so a hit on an Exposed target never crits.
static func _never_crits(session: CombatSession, unit_id: String) -> void:
	session.state.weapon("w:%s" % [unit_id]).crit = -ExchangeResolver.CRIT_BASE
	session.state.load_bases(session.engine, unit_id)


## Registers [param definition] as a trait of [param unit_id].
static func add_effect(
		session: CombatSession, unit_id: String, definition: EffectDefinition
) -> void:
	var instance_id: String = "effect:test:%s" % [unit_id]
	var owner: EffectOwner = EffectOwner.for_unit(unit_id, session.state.seat_of(unit_id), PLAYER)
	session.engine.register(EffectInstance.new(
			instance_id, definition, owner, Modifier.SourceKind.UNIT_TRAIT, instance_id
	))


## "Crits deal ×times" (Loaded Die): the crit multiplier's base replaced by [param times], always.
static func replace_crit_x(times: float) -> EffectDefinition:
	var die: ModifyValue = ModifyValue.new()
	die.key = CombatValue.Key.CRIT_X
	die.mode = Modifier.Mode.REPLACE_BASE
	die.value = times
	var definition: EffectDefinition = EffectDefinition.new()
	definition.trigger = EffectTerms.Trigger.ALWAYS
	definition.operations.assign([die])
	return definition


static func _weapon(weapon_id: String, preset: String) -> CombatState.WeaponStats:
	var stats: CombatState.WeaponStats = CombatState.WeaponStats.new()
	stats.id = weapon_id
	stats.label = preset.capitalize()
	# Columns: damage, AtkX, profile, range min, range max, Hit, weight, type, damage type.
	var columns: Array = PRESETS[preset]
	stats.damage = columns[0]
	stats.atk_x = columns[1]
	stats.profile = columns[2]
	stats.range_min = columns[3]
	stats.range_max = columns[4]
	stats.hit = columns[5]
	stats.weight = columns[6]
	stats.weapon_type = columns[7]
	stats.damage_type = columns[8]
	return stats
