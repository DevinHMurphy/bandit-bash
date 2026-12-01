# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     rework_display_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## The combat rework's battle UI outside the forecast (profiles-and-defense.md; ui/display suite):
## the board's numbers for a hit armor took whole, a Smash (its Block spend part of the hit) and
## Off-balance's beat over a counter it cancelled, from facts played on the M1 board; the unit
## detail's crit multiplier from the weapon type (a saved per-weapon base ignored, an effect's
## replacement shown), no Parry row and the weapon's profile rule; a profile mark's tooltip; the
## terrain info as armor, a Camp's included; the Armory compare's type multiplier and rule. No
## autoload is named or needed.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const ForecastCases = preload("res://tests/ui/battle/forecast/rework_forecast_cases.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const DETAIL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_detail_panel.tscn")
const LAYER_SCENE: PackedScene = preload("res://ui/battle/unit/unit_info_layer.tscn")
const MARK_SCENE: PackedScene = preload("res://ui/battle/unit/profile_mark.tscn")
const TILE_INFO_SCENE: PackedScene = preload("res://ui/battle/board/tile_info.tscn")

# The other UI cases' seed: no case compares golden numbers.
const SEED: int = 0x0C0FFEE

# A per-weapon multiplier a battle saved before the type set it could hold.
const OLD_CRIT_X: float = 5.0

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null
var _duels: ForecastCases = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where boards and panels are added, so their nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()
	_duels = ForecastCases.new(check, root)


## Runs every case.
func run() -> void:
	_test_board_numbers()
	_test_off_balance_beat()
	_test_unit_detail()
	_test_mark_tooltip()
	_test_terrain_info()
	_test_armory_compare()


# A hit armor takes whole shows "No damage" once, at its Stance change (Slip) or the exchange's
# end; a Smash into 7 Block (3 absorbed, 3 more spent) shows what reached HP and one Block number
# of 6, no separate Block loss.
func _test_board_numbers() -> void:
	var board: BattleViewCases.Board = _board("board numbers: the M1 battle begins")
	if board == null:
		return
	var a: String = board.session.state.units_of(PLAYER)[0]
	var d: String = board.session.state.units_of(ENEMY)[0]
	var shown: Array[String] = []
	var on_shown: Callable = func(unit_id: String, style: DamageNumber.Style) -> void:
		if unit_id == d:
			shown.append(DamageNumber.Style.find_key(style))
	board.view.number_shown.connect(on_shown)
	_play(board, [
		_fact(CombatFact.Kind.ATTACK_MADE, a, d), _fact(CombatFact.Kind.HIT_TAKEN, d, a, 4),
		_fact(CombatFact.Kind.STANCE_CHANGED, d, a, -1),
		_fact(CombatFact.Kind.ATTACK_MADE, a, d),
	])
	_check.call("board: a hit armor took whole, with Slip, shows No damage then its Stance", (
			shown == ["NO_DAMAGE", "STANCE"]
	), str(shown))
	shown.clear()
	_play(board, [
		_fact(CombatFact.Kind.ATTACK_MADE, a, d), _fact(CombatFact.Kind.HIT_TAKEN, d, a, 3),
		_fact(CombatFact.Kind.AFTER_COMBAT, a, d),
	])
	_check.call("board: a hit armor took whole shows No damage once, at the exchange's end", (
			shown == ["NO_DAMAGE"]
	), str(shown))
	shown.clear()
	var block_text: Array[String] = []
	var on_lost: Callable = func(fact: CombatFact) -> void:
		var popups: Array[Node2D] = board.view.get_info_layer().get_popups()
		for popup: Node2D in popups:
			var number: DamageNumber = popup as DamageNumber
			if number != null and number.style == DamageNumber.Style.BLOCK:
				block_text.append(number.get_text())
		block_text.append("lost %d" % [fact.amount])
	board.session.bus.unit.block_lost.connect(on_lost)
	board.session.state.set_block(d, 7)
	var smashed: CombatFact = _fact(CombatFact.Kind.BLOCK_LOST, d, a, 3)
	smashed.block_amount = 3
	smashed.source = CombatFact.Source.ATTACK
	_play(board, [
		_fact(CombatFact.Kind.ATTACK_MADE, a, d), _fact(CombatFact.Kind.HIT_TAKEN, d, a, 13),
		_damage(d, a, 3, 1), smashed,
	])
	board.session.bus.unit.block_lost.disconnect(on_lost)
	board.view.number_shown.disconnect(on_shown)
	_check.call("board: Smash's spend joins its hit's Block number, no Block loss of its own", (
			shown == ["DAMAGE", "BLOCK"] and block_text == ["6", "lost 3"]
	), "%s; Block number %s" % [shown, block_text])
	board.close()


# Off-balance's beat: a defender that can counter, Exposed by the attacker's hit before its turn,
# shows "Off-balance" once at the exchange's end; one that countered first, or kept its Stance,
# shows none.
func _test_off_balance_beat() -> void:
	var board: BattleViewCases.Board = _board("off-balance: the M1 battle begins")
	if board == null:
		return
	var pair: PackedStringArray = _counter_pair(board.session)
	if pair.is_empty():
		_check.call("off-balance: an M1 enemy can counter a player unit beside it", false)
		board.close()
		return
	var a: String = pair[0]
	var d: String = pair[1]
	var stance: int = board.view.token_of(d).stance
	var beats: Array[String] = []
	var on_shown: Callable = func(unit_id: String, style: DamageNumber.Style) -> void:
		if style == DamageNumber.Style.OFF_BALANCE:
			beats.append(unit_id)
	board.view.number_shown.connect(on_shown)
	var exposing: Array[CombatFact] = _opening(a, d)
	exposing.append_array(_hit(a, d, 1))
	exposing.append(_fact(CombatFact.Kind.STANCE_CHANGED, d, a, -stance))
	exposing.append(_fact(CombatFact.Kind.EXPOSED, d, a))
	exposing.append_array(_closing(a, d))
	_play(board, exposing)
	_check.call("off-balance: Exposed before its counter, the defender shows the beat once", (
			beats == [d]
	), str(beats))
	beats.clear()
	_play(board, [_fact(CombatFact.Kind.BLOCK_STANCE_REFRESHED, d)])
	# Every turn the order gives the defender taken, then Exposed by the attacker's last hit.
	var turns: int = ExchangeResolver.turn_order(
			board.session.engine, board.session.state, a, d
	).count(d)
	var countered: Array[CombatFact] = _opening(a, d)
	for _turn: int in turns:
		countered.append_array(_hit(a, d, 1))
		countered.append_array(_hit(d, a, 1))
	countered.append_array(_hit(a, d, 1))
	countered.append(_fact(CombatFact.Kind.STANCE_CHANGED, d, a, -stance))
	countered.append(_fact(CombatFact.Kind.EXPOSED, d, a))
	countered.append_array(_closing(a, d))
	var steady: Array[CombatFact] = _opening(a, d)
	steady.append_array(_hit(a, d, 1))
	steady.append_array(_hit(d, a, 1))
	steady.append_array(_closing(a, d))
	_play(board, countered)
	_play(board, [_fact(CombatFact.Kind.BLOCK_STANCE_REFRESHED, d)])
	_play(board, steady)
	board.view.number_shown.disconnect(on_shown)
	_check.call("off-balance: no beat after a counter, nor while the defender keeps Stance", (
			beats.is_empty()
	), str(beats))
	board.close()


# The unit detail: no Parry row; the crit multiplier from the weapon type, a saved per-weapon base
# ignored (a dagger ×3, a sword ×2); Loaded Die's ×1.5 replacing it; the weapon line with its
# profile's rule.
func _test_unit_detail() -> void:
	var labels: PackedStringArray = []
	for row: Array in UnitDetailViewModel.COMBAT_ROWS:
		labels.append(row[0] as String)
	var values: PackedStringArray = []
	for preset: String in ["dagger", "sword"]:
		var session: CombatSession = _duels.duel(preset, "bow")
		session.engine.set_base("p1", CombatValue.Key.CRIT_X, OLD_CRIT_X, "old save")
		var view: UnitDetailViewModel = UnitDetailViewModel.build(session, "p1")
		for row: UnitDetailViewModel.ValueRow in view.combat_rows:
			labels.append(row.label)
		values.append("%s %s" % [
			EffectTerms.format_number(view.crit_x),
			EffectTerms.format_number(view.weapon.crit_x),
		])
	_check.call("unit detail: no Parry row", not labels.has("Parry"), ", ".join(labels))
	_check.call("unit detail: the crit multiplier is the type's, a saved base ignored", (
			values == PackedStringArray(["3 3", "2 2"])
	), str(values))
	var die: CombatSession = _duels.duel("dagger", "bow")
	ForecastCases.add_effect(die, "p1", ForecastCases.replace_crit_x(1.5))
	var replaced: UnitDetailViewModel = UnitDetailViewModel.build(die, "p1")
	_check.call("unit detail: an effect's ×1.5 replaces it", (
			is_equal_approx(replaced.crit_x, 1.5)
	), str(replaced.crit_x))
	var view: UnitDetailViewModel = UnitDetailViewModel.build(_duels.duel("sword", "bow"), "p1")
	var panel: UnitDetailPanel = DETAIL_SCENE.instantiate()
	_root.add_child(panel)
	panel.show_detail(view)
	var weapon: String = panel.get_texts()[5]
	var rule: String = panel.rule_format % [
		ProfileMark.rule_name(WeaponProfile.Profile.NIMBLE),
		ProfileMark.rule_text(WeaponProfile.Profile.NIMBLE),
	]
	_check.call("unit detail: the weapon line shows ×2 and its profile's rule", (
			view.weapon.rule_name == "Slip" and weapon.contains("×2.0") and weapon.contains(rule)
	), weapon.replace("\n", " / "))
	panel.free()


# A mark's tooltip gives its profile and rule as profiles-and-defense.md words it; a mark showing
# nothing (a map object) hides it.
func _test_mark_tooltip() -> void:
	var layer: UnitInfoLayer = LAYER_SCENE.instantiate()
	_root.add_child(layer)
	var mark: ProfileMark = MARK_SCENE.instantiate()
	layer.add_child(mark)
	var texts: PackedStringArray = []
	for profile: WeaponProfile.Profile in [
		WeaponProfile.Profile.POWER, WeaponProfile.Profile.BALANCE,
		WeaponProfile.Profile.NIMBLE, WeaponProfile.Profile.NONE,
	]:
		mark.show_mark(ENEMY, profile)
		layer.point_at_mark(mark)
		var shown: PackedStringArray = layer.get_tip().get_texts()
		texts.append("%s: %s" % [shown[0], shown[1]])
	_check.call("mark tooltip: each profile's rule", (
			texts == PackedStringArray([
				"Power: Smash: Block and armor count half against this unit's hits.",
				"Balance: Steadfast: This unit loses at most 1 Stance per exchange.",
				"Nimble: Slip: This unit's hit costs the target 1 Stance even when it doesn't "
				+ "reach HP. Once per exchange.",
				"None: No rule.",
			])
			and layer.get_pointed_mark() == mark
	), " / ".join(texts))
	mark.show_mark(CombatFact.CombatSide.NONE, WeaponProfile.Profile.POWER)
	layer.point_at_mark(mark)
	_check.call("mark tooltip: a mark showing nothing hides it", (
			layer.get_pointed_mark() == null and not layer.get_tip().visible
	))
	layer.free()


# The terrain info reads the tile's DEF and RES bonus as armor, one figure when they match (a
# Camp's), else one per damage type; never a heal line.
func _test_terrain_info() -> void:
	var info: TileInfo = TILE_INFO_SCENE.instantiate()
	_root.add_child(info)
	var camp: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("camp")
	)
	var lines: PackedStringArray = []
	for bonus: Array in [
		[camp.bonus.avoid, camp.bonus.defense, camp.bonus.resistance], [10, 2, 1], [0, 0, 0],
	]:
		var view: HudViewModel.TileView = HudViewModel.TileView.new()
		view.is_on_map = true
		view.terrain_name = "Tile"
		view.avoid = bonus[0]
		view.defense = bonus[1]
		view.resistance = bonus[2]
		info.show_tile(view)
		lines.append(info.get_texts()[1])
	var expected: PackedStringArray = [
		"Avoid %d · %+d armor" % [camp.bonus.avoid, camp.bonus.defense],
		"Avoid 10 · +2 armor, +1 vs Magic",
		"Avoid 0 · +0 armor",
	]
	_check.call("terrain info: the bonus as armor, a Camp's included, no heal", (
			camp.bonus.defense == camp.bonus.resistance and lines == expected
	), " / ".join(lines))
	info.free()


# The Armory compares a dagger with a sword: the type's multiplier (×3 against ×2) and each
# profile's rule name in its Type row; no per-weapon CritX row.
func _test_armory_compare() -> void:
	var dagger: WeaponDefinition = null
	var sword: WeaponDefinition = null
	for definition: ItemDefinition in ItemPools.items_of(_catalog, [EffectCatalog.Kind.WEAPON]):
		var weapon: WeaponDefinition = definition as WeaponDefinition
		if weapon == null:
			continue
		if weapon.weapon_type == ContentIds.WEAPON_DAGGER and dagger == null:
			dagger = weapon
		elif weapon.weapon_type == ContentIds.WEAPON_SWORD and sword == null:
			sword = weapon
	if dagger == null or sword == null:
		_check.call("armory compare: a dagger and a sword in the catalog", false)
		return
	var held: ItemInstance = ItemInstance.new("held_dagger", dagger.id)
	var rows: Array[ArmoryModel.Row] = ArmoryModel.comparison_rows(held, sword, _catalog)
	var cells: Dictionary[String, String] = {}
	for row: ArmoryModel.Row in rows:
		cells[row.label] = "%s > %s" % [row.before, row.after]
	var type_row: String = cells.get("Type", "")
	_check.call("armory compare: the type's multiplier, the rules, no CritX row", (
			cells.get(ArmoryModel.CRIT_X_LABEL, "") == "×3 > ×2"
			and type_row.contains(": %s > " % [ProfileMark.rule_name(dagger.profile)])
			and not cells.has("CritX")
	), str(cells))


# The M1 battle on a board, as combat_feedback_cases.gd builds it.
func _board(case_name: String) -> BattleViewCases.Board:
	var run: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SEED, PackedInt32Array([0])
	)
	var map: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	var battle: CombatEncounter = BattleViewCases.begin_m1(_catalog, map, run)
	if battle == null:
		_check.call(case_name, false, "begin_battle gave no battle")
		run.close()
		return null
	var board: BattleViewCases.Board = BattleViewCases.Board.new()
	board.run = run
	board.battle = battle
	board.session = battle.get_session(0)
	board.view = VIEW_SCENE.instantiate()
	_root.add_child(board.view)
	board.view.bind(board.session)
	if board.session.state.map.opening_swap_open:
		board.battle.submit(StartCommand.new(0), board.session.session_id)
		board.battle.resolve_queued()
		BattleViewCases.settle(board.view)
	return board


# A player unit and an enemy that can counter it once the player unit stands beside it in the
# state (the board's tokens stay put; only the rules' turn order reads the state); empty for none.
func _counter_pair(session: CombatSession) -> PackedStringArray:
	var state: CombatState = session.state
	var a: String = state.units_of(PLAYER)[0]
	for d: String in state.units_of(ENEMY):
		var tile: Vector2i = state.tile_of(d)
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var beside: Vector2i = tile + step
			if state.grid.step(beside, Vector2i.ZERO) == CombatFact.NO_TILE:
				continue
			var standing: String = state.occupant_at(beside)
			if not standing.is_empty() and standing != a:
				continue
			state.move_unit(a, beside)
			if ExchangeResolver.turn_order(session.engine, state, a, d).has(d):
				return PackedStringArray([a, d])
	return PackedStringArray()


func _play(board: BattleViewCases.Board, facts: Array[CombatFact]) -> void:
	board.session.playback.enqueue(facts)
	BattleViewCases.settle(board.view)


# The two Before Combat facts that open a's exchange on d.
static func _opening(a: String, d: String) -> Array[CombatFact]:
	var facts: Array[CombatFact] = [
		_fact(CombatFact.Kind.BEFORE_COMBAT, a, d), _fact(CombatFact.Kind.BEFORE_COMBAT, d, a),
	]
	return facts


static func _closing(a: String, d: String) -> Array[CombatFact]:
	var facts: Array[CombatFact] = [
		_fact(CombatFact.Kind.AFTER_COMBAT, a, d), _fact(CombatFact.Kind.AFTER_COMBAT, d, a),
	]
	return facts


# One strike of damage, all to HP, as ExchangeResolver.attack and DamagePipeline.apply record it.
static func _hit(a: String, d: String, damage: int) -> Array[CombatFact]:
	var facts: Array[CombatFact] = [
		_fact(CombatFact.Kind.ATTACK_MADE, a, d), _fact(CombatFact.Kind.HIT_TAKEN, d, a, damage),
		_damage(d, a, 0, damage),
	]
	return facts


static func _fact(
		kind: CombatFact.Kind, actor: String, target: String = "", amount: int = 0,
) -> CombatFact:
	var fact: CombatFact = CombatFact.new(kind, actor, target)
	fact.amount = amount
	return fact


# A strike's Damage taken: absorbed by Block, to_hp to HP.
static func _damage(d: String, a: String, absorbed: int, to_hp: int) -> CombatFact:
	var fact: CombatFact = _fact(CombatFact.Kind.DAMAGE_TAKEN, d, a, absorbed + to_hp)
	fact.hp_amount = to_hp
	fact.block_amount = absorbed
	fact.source = CombatFact.Source.ATTACK
	return fact
