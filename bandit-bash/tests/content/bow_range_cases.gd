# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     bow_range_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends RefCounted
## The bow range cases over the real [code]res://data/[/code] (RF-057): every bow's range in an
## Archer's hands, without and with Bowyer's String, and with the Short Quiver; a lance the String
## leaves alone; Volley moving to range 3 with the String; an attack at 3 the String makes legal,
## its forecast equal to the attack; Bowyer's String offered only from the Uncommon tier at its
## price; the Long Bow in the Uncommon weapon pool at its price. Reports each case through the
## check callable it is given.
##
## The expected values are transcribed from weapons.md, items.md and heirlooms.md, never read from
## the data, so a changed .tres fails here until the docs and this file agree.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "content"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK

const STRING_ID: String = "bowyers_string"
const LONG_BOW_ID: String = "long_bow"

# Any fixed seed; the attack cases make every hit land with _sure_hit().
const SEED: int = 0xE2_0022

# Each bow's range in an Archer's hands, as (shortest, longest): without Bowyer's String, then
# with it. The String raises the longest to at least 3 and never lowers a range.
const RANGES: Dictionary[String, String] = {
	"simple_bow": "(2, 2) (2, 3)",
	"hunters_bow": "(2, 2) (2, 3)",
	"recurve_bow": "(2, 2) (2, 3)",
	"steppe_hornbow": "(2, 2) (2, 3)",
	"ebonflight": "(2, 2) (2, 3)",
	"long_bow": "(2, 3) (2, 3)",
	"short_bow": "(1, 2) (1, 3)",
	"dragonslayer_bow": "(3, 5) (3, 5)",
}

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_ranges()
	_test_short_quiver()
	_test_lance_untouched()
	_test_volley_moves()
	_test_attack_at_three()
	_test_string_offers()
	_test_long_bow_pool()


func _test_ranges() -> void:
	for bow: String in RANGES:
		var shown: PackedStringArray = []
		for heirloom: String in ["", STRING_ID]:
			shown.append(_held_range("archer", bow, "", heirloom))
		_same("range %s: without, then with Bowyer's String" % [bow], " ".join(shown), RANGES[bow])


# The Short Quiver turns a bow's 2 into 1-2 (items.md); Bowyer's String still reaches 3 past it.
func _test_short_quiver() -> void:
	var shown: PackedStringArray = []
	for heirloom: String in ["", STRING_ID]:
		shown.append(_held_range("archer", "simple_bow", "short_quiver", heirloom))
	_same("range short quiver on a Simple Bow: without, then with Bowyer's String", (
			" ".join(shown)
	), "(1, 2) (1, 3)")


# The String reads the weapon in hand: a Hakkapel's Simple Lance stays 1.
func _test_lance_untouched() -> void:
	_same("range bowyers_string: a Hakkapel's lance", _held_range(
			"hakkapel", "", "", STRING_ID
	), "(1, 1)")


# Volley (+2 at maximum range) on an Archer's Simple Bow against an enemy Ward: 6 + 5 MGT = 11
# before the Ward's armor, +2 at the maximum. Without the String the maximum is 2; with it, 3.
func _test_volley_moves() -> void:
	var rows: PackedStringArray = []
	for row: Array in [["", 2], [STRING_ID, 2], [STRING_ID, 3]]:
		var heirloom: String = row[0]
		var distance: int = row[1]
		var session: CombatSession = _session()
		_own(session, heirloom)
		var archer: String = _place(session, "archer", PLAYER, Vector2i(0, 0), "simple_bow")
		var ward: String = _place(session, "ward", ENEMY, Vector2i(distance, 0), "")
		if archer.is_empty() or ward.is_empty() or session.open_battle().is_rejected():
			_check.call("volley: the battle loads", false, "")
			return
		var forecast: CombatForecast.ExchangeForecast = _exchange(session, archer, ward)
		rows.append("%s at %d: %s" % [
			"with" if heirloom == STRING_ID else "without", distance,
			str(forecast.attacker.damage) if forecast.is_legal else forecast.reason,
		])
	_same("volley: damage by range, without and with Bowyer's String", ", ".join(rows), (
			"without at 2: 13, with at 2: 11, with at 3: 13"
	))


# An Archer's Simple Bow can't reach a Ward 3 tiles away until the army owns the String; then the
# forecast is legal, the Ward can't counter, and the attack leaves the Ward at the forecast's HP.
func _test_attack_at_three() -> void:
	for heirloom: String in ["", STRING_ID]:
		var label: String = "attack at 3 %s Bowyer's String" % [
			"with" if heirloom == STRING_ID else "without",
		]
		var session: CombatSession = _session()
		_own(session, heirloom)
		var archer: String = _place(session, "archer", PLAYER, Vector2i(0, 0), "simple_bow")
		var ward: String = _place(session, "ward", ENEMY, Vector2i(3, 0), "")
		if archer.is_empty() or ward.is_empty() or session.open_battle().is_rejected():
			_check.call("%s: the battle loads" % [label], false, "")
			continue
		_sure_hit(session, archer)
		var forecast: CombatForecast.ExchangeForecast = _exchange(session, archer, ward)
		if heirloom.is_empty():
			_same("%s: out of range" % [label], forecast.reason, "out of range")
			continue
		var outcome: CombatForecast.UnitOutcome = (
				forecast.defender.outcome if forecast.is_legal else null
		)
		_check.call("%s: legal, no counter" % [label], (
				outcome != null and not forecast.can_counter
		), forecast.reason)
		if outcome == null:
			continue
		session.submit(UnitTurnCommand.new(0, archer, ATTACK, ward))
		var batch: CombatSession.FactBatch = session.resolve_next()
		_same("%s: the attack leaves the forecast's HP" % [label], "%s %d" % [
			batch != null and not batch.is_rejected(), session.state.get_hp(ward),
		], "true %d" % [outcome.hp_after])


# heirlooms.md: Uncommon, so it is drawn from the Uncommon tier only (Medium chests, the key
# combat and Armory rolls, Family Relic), priced 200, and never offered once owned.
func _test_string_offers() -> void:
	var seat_run: SeatRun = SeatRun.new(0)
	var tiers: PackedStringArray = []
	for tier: String in ["common", "uncommon", "rare", "shop"]:
		var found: PackedStringArray = HeirloomDraw.candidates(
				seat_run, _catalog, PackedStringArray([tier]), false
		)
		if found.has(STRING_ID):
			tiers.append(tier)
	_same("bowyers_string: the tiers that offer it", ", ".join(tiers), "uncommon")
	var heirloom: HeirloomDefinition = _catalog.heirloom(STRING_ID)
	_same("bowyers_string: its Armory price", str(
			-1 if heirloom == null else Prices.heirloom_price(heirloom.tier)
	), "200")
	seat_run.add_heirloom(STRING_ID)
	_check.call("bowyers_string: never offered once owned", not HeirloomDraw.candidates(
			seat_run, _catalog, HeirloomDraw.TIERS, false
	).has(STRING_ID), "")


# weapons.md: Uncommon, so it is in the Uncommon weapon pool (Armory, rewards, chests) and no
# other, at the Uncommon weapon price of 60.
func _test_long_bow_pool() -> void:
	var weapons: Array[EffectCatalog.Kind] = [EffectCatalog.Kind.WEAPON]
	var candidates: Array[ItemDefinition] = ItemPools.items_of(_catalog, weapons)
	var rarities: PackedStringArray = []
	for rarity: ItemDefinition.Rarity in ItemPools.DRAWN_RARITIES:
		for definition: ItemDefinition in ItemPools.of_rarity(candidates, rarity):
			if definition.id == LONG_BOW_ID:
				rarities.append(str(ItemDefinition.Rarity.find_key(rarity)))
	_same("long_bow: the weapon pools that hold it", ", ".join(rarities), "UNCOMMON")
	var bow: ItemDefinition = _catalog.weapon(LONG_BOW_ID)
	_same("long_bow: its price", str(-1 if bow == null else Prices.item_price(bow)), "60")


# The range of the weapon in hand of a new player unit of type_id holding weapon_id (empty: its
# starting weapon) with equipment_id, the army owning heirloom_id (empty: none).
func _held_range(
		type_id: String, weapon_id: String, equipment_id: String, heirloom_id: String
) -> String:
	var session: CombatSession = _session()
	_own(session, heirloom_id)
	var unit_id: String = _place(
			session, type_id, PLAYER, Vector2i(0, 0), weapon_id, equipment_id
	)
	if unit_id.is_empty() or session.open_battle().is_rejected():
		return "did not load"
	var held: String = session.state.unit(unit_id).equipped_weapon_id
	return str(ExchangeResolver.weapon_range(session.engine, unit_id, held))


func _exchange(
		session: CombatSession, attacker: String, defender: String
) -> CombatForecast.ExchangeForecast:
	return CombatForecast.exchange(
			session.engine, UnitTurnCommand.new(0, attacker, ATTACK, defender)
	)


# Registers heirloom_id's effects for seat 0's army, as a campaign does; none for an empty id.
func _own(session: CombatSession, heirloom_id: String) -> void:
	if heirloom_id.is_empty():
		return
	var instances: Array[EffectInstance] = Loadout.heirloom_effects(
			_catalog, heirloom_id, 0, session.ids
	)
	_check.call("%s: loads as carriers" % [heirloom_id], not instances.is_empty(), "")
	for instance: EffectInstance in instances:
		session.engine.register(instance)


# Makes every attack of unit_id hit, as a test delta: the cases are about range and damage.
func _sure_hit(session: CombatSession, unit_id: String) -> void:
	session.engine.add_delta(unit_id, Modifier.new(
			CombatValue.Key.HIT,
			Modifier.Mode.ADD,
			200.0,
			Modifier.SourceKind.UNIT_TRAIT,
			"",
			"test"
	))


# A plain row 8 tiles across.
func _session() -> CombatSession:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "bow_range"
	var plain: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("plain")
	)
	for x: int in 8:
		layout.set_terrain(Vector2i(x, 0), plain)
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), LiveRolls.new(RngStream.new(SEED)),
			InstanceIdAllocator.new()
	)


# Loads a new unit of type_id (seat 0 for a player, -1 for an enemy) holding weapon_id (empty:
# its type's starting weapon) with equipment_id (empty: none), and places it on tile; its id, or
# empty when it didn't load.
func _place(
		session: CombatSession,
		type_id: String,
		side: CombatFact.CombatSide,
		tile: Vector2i,
		weapon_id: String,
		equipment_id: String = ""
) -> String:
	var unit_type: UnitTypeDefinition = _catalog.unit_type(type_id)
	if unit_type == null:
		_check.call("%s: a unit type in the catalog" % [type_id], false, "")
		return ""
	var ids: InstanceIdAllocator = session.ids
	var unit_id: String = (
			ids.next_unit_id(type_id) if side == PLAYER else ids.next_enemy_id(type_id)
	)
	var unit: UnitInstance = UnitInstance.new(unit_id, type_id)
	var items: Dictionary[String, ItemInstance] = {}
	var held: String = unit_type.starting_weapon_id if weapon_id.is_empty() else weapon_id
	unit.weapon_id = _add_item(items, ids, held)
	unit.equipment_id = _add_item(items, ids, equipment_id)
	var seat: int = 0 if side == PLAYER else -1
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, unit, items, side, seat, ids)
	if not loaded.is_loaded() or not loaded.problems.is_empty():
		_check.call("%s: loads" % [type_id], false, str(loaded.problems))
		return ""
	for record: CombatState.WeaponStats in loaded.weapons:
		session.state.add_weapon(record)
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = tile
	return unit_id if session.add_unit(loaded.state, loaded.bases) else ""


func _add_item(
		items: Dictionary[String, ItemInstance], ids: InstanceIdAllocator, definition_id: String
) -> String:
	if definition_id.is_empty():
		return ""
	var item: ItemInstance = ItemInstance.new(ids.next_item_id(definition_id), definition_id)
	items[item.instance_id] = item
	return item.instance_id


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
