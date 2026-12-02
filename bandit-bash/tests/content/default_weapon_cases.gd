# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     default_weapon_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## The default weapon cases for tests/content/run_all.gd, over the real [code]res://data/[/code]: a
## player unit's empty Weapon slot holds its type's starting weapon in battle, as
## [method InstanceIdAllocator.default_weapon_id]. Every player type's default; the starting weapon
## rule's fixture trees; a load's record, label and ids; attacks and counters with the Simple
## Sword's numbers, executed as forecast; Sidearm swaps to the Pouch and back on a host and its
## mirror; spawn records, a snapshot and a mirror built alike; a save and resume with a legacy
## Basic item, a version 4 snapshot's unarmed unit, and the relink of a default's uses; a cross-map
## send; enemies and types naming none staying unarmed; deployment and the danger zone. Reports
## each case through the check callable it is given.
##
## @tutorial(Default weapon plan): docs/plans/2026-12-02-default-weapon.md

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "content"

# Preloaded scripts used as types (gdscript.md, Naming): neither has a class name.
const ContentRules = preload("res://tests/content/content_rules.gd")
const PackCatalog = preload("res://tests/enemies/pack_catalog.gd")

# The combat map tests' fixture: 5 x 4, deployment (0, 3) (1, 3) (2, 3), an enemy slot at (3, 2).
const FIXTURE_MAP: PackedScene = preload("res://tests/map/fixture_map.tscn")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const RULES_DIR: String = "res://tests/content/fixtures/rules/"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK
const STAFF: UnitTurnCommand.Action = UnitTurnCommand.Action.STAFF
const SWAP: UnitTurnCommand.Action = UnitTurnCommand.Action.SWAP_WEAPON
const WAIT: UnitTurnCommand.Action = UnitTurnCommand.Action.WAIT

# Any fixed seed: no check depends on what it draws.
const SEED: int = 0xDE_FA01

# Floor 1 is step 1, whose enemies are level 1; any node.
const FLOOR: int = 1
const NODE: int = 1

# The combat state section's version, which a default leaves alone (save-system.md).
const COMBAT_STATE_VERSION: int = 4

# unit-roster.md's Starting weapons table and each commander's entry, with the starting armies
# plan's basics and the Serjeant: every player type's default, the 14 roster types, the 3 basics
# and the 4 commanders (the Drengr unlisted).
const DEFAULTS: Dictionary[String, String] = {
	"archer": "simple_bow",
	"battle_medic": "shelter",
	"berserker": "simple_axe",
	"brawler": "simple_gauntlets",
	"chopper": "simple_axe",
	"drengr": "simple_sword",
	"fighter": "simple_axe",
	"freewing": "simple_sword",
	"hakkapel": "simple_lance",
	"iron_viper": "simple_dagger",
	"lance_armor": "simple_lance",
	"lancer": "simple_lance",
	"levy": "simple_lance",
	"mage": "simple_anima",
	"militia": "simple_sword",
	"sellsword": "simple_sword",
	"serjeant": "simple_lance",
	"shaman": "simple_dark",
	"suncaster": "simple_holy",
	"thief": "simple_dagger",
	"ward": "simple_lance",
}

# Each starting weapon fixture tree: the one rule it breaks, and words its message holds.
const STARTING_TREES: Dictionary[String, Array] = {
	"starting_weapon_empty": ["starting_weapon", "names no starting weapon"],
	"starting_weapon_unknown": ["dangling_reference", "\"fixture_missing\""],
	"starting_weapon_not_basic": ["starting_weapon", "Common, not Basic"],
	"starting_weapon_type": ["starting_weapon", "the type can't wield its weapon type, axe"],
	"starting_weapon_effect": ["starting_weapon", "it has 1 effect(s)"],
}

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_every_player_type_has_a_default()
	_test_starting_weapon_trees()
	_test_load_names_the_default()
	_test_no_default_stays_unarmed()
	_test_enemy_loads_unchanged()
	_test_attacks_and_counters()
	_test_sidearm_swaps()
	_test_mirrors()
	_test_save_and_resume()
	_test_relink_default_uses()
	_test_cross_map_send()
	_test_deploy_and_danger_zone()


# Every player type's default is its starting weapon: Basic, of a type it wields and with no
# effects. Sidearm adds a weapon type, not a default: Sellsword+ keeps the Simple Sword.
func _test_every_player_type_has_a_default() -> void:
	var found: Dictionary[String, String] = {}
	var broken: PackedStringArray = []
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.UNIT_TYPE):
		var unit_type: UnitTypeDefinition = resource as UnitTypeDefinition
		if unit_type == null:
			continue
		var unit: UnitInstance = UnitInstance.new("unit:1", unit_type.id)
		var weapon: WeaponDefinition = unit.default_weapon(_catalog)
		found[unit_type.id] = "" if weapon == null else weapon.id
		if (
				weapon == null
				or weapon.rarity != ItemDefinition.Rarity.BASIC
				or not unit_type.weapon_types.has(weapon.weapon_type)
				or not weapon.effects.is_empty()
		):
			broken.append(unit_type.id)
	_same("defaults: every player type's, by type", _pairs(found), _pairs(DEFAULTS))
	_ok("defaults: all %d are Basic, wieldable and without effects" % [DEFAULTS.size()], (
			found.size() == DEFAULTS.size() and broken.is_empty()
	), str(broken))
	var upgraded: UnitInstance = UnitInstance.new("unit:1", "sellsword")
	upgraded.is_upgraded = true
	var held: WeaponDefinition = upgraded.default_weapon(_catalog)
	_same("defaults: Sellsword+ keeps the Simple Sword; Sidearm adds a type, not a default", (
			"" if held == null else held.id
	), "simple_sword")


# Each starting weapon tree breaks one rule once, in its Grunt's file, saying why. A missing weapon
# is the dangling rule's, so it isn't reported twice.
func _test_starting_weapon_trees() -> void:
	for tree: String in STARTING_TREES:
		var row: Array = STARTING_TREES[tree]
		var rule: String = row[0]
		var words: String = row[1]
		var index: EffectCatalog.Index = EffectCatalog.load_tree(RULES_DIR + tree)
		var findings: Array[ContentRules.Finding] = ContentRules.new(index).check()
		var lines: PackedStringArray = []
		var is_expected: bool = findings.size() == 1
		for finding: ContentRules.Finding in findings:
			lines.append(str(finding))
			is_expected = (
					is_expected
					and finding.rule == rule
					and finding.path.ends_with("units/fixture_grunt.tres")
					and finding.message.contains(words)
			)
		_ok("starting weapon tree %s: one %s finding on its Grunt" % [tree, rule], is_expected, (
				" | ".join(lines)
		))


# A Sellsword with an empty Weapon slot holds the Simple Sword's record under its default's id,
# named Simple Sword; the load mints nothing for it, every id it took being an effect's, and the
# sword brings no effects. A legacy Basic item in the slot loads as before, with no default.
func _test_load_names_the_default() -> void:
	var ids: InstanceIdAllocator = InstanceIdAllocator.new()
	var unit: UnitInstance = UnitInstance.new(ids.next_unit_id("Sellsword"), "sellsword")
	var default_id: String = InstanceIdAllocator.default_weapon_id(unit.instance_id)
	var before: int = ids.get_next_value()
	var no_items: Dictionary[String, ItemInstance] = {}
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, unit, no_items, PLAYER, 0, ids)
	var sword: WeaponDefinition = _catalog.weapon("simple_sword")
	var expected: String = ""
	if sword != null:
		expected = JSON.stringify(Loadout.weapon_record(sword, default_id).capture())
	var records: PackedStringArray = []
	for record: CombatState.WeaponStats in loaded.weapons:
		records.append(JSON.stringify(record.capture()))
	_ok("load: no problems", loaded.problems.is_empty(), str(loaded.problems))
	_same("load: the default's id", default_id, "default:%s" % [unit.instance_id])
	_same("load: one record, the Simple Sword's, under the default's id", " | ".join(records), (
			expected
	))
	_ok("load: held, nothing stowed, the unit's own slot still empty", (
			loaded.state.equipped_weapon_id == default_id
			and loaded.state.stowed_weapon_id.is_empty()
			and unit.weapon_id.is_empty()
	))
	_same("load: named in the allocator", ids.label_of(default_id), "Simple Sword")
	_same("load: it mints no id; each one taken is an effect's", (
			str(ids.get_next_value() - before)
	), str(loaded.effects.size()))
	_same("load: the Simple Sword brings no effects", str(_owned_by(loaded, default_id)), "0")

	var legacy: UnitInstance = UnitInstance.new(ids.next_unit_id("Sellsword"), "sellsword")
	var items: Dictionary[String, ItemInstance] = {}
	legacy.weapon_id = _add_item(items, ids, "simple_sword")
	var held: Loadout.LoadedUnit = Loadout.load_unit(_catalog, legacy, items, PLAYER, 0, ids)
	_ok("load: a legacy Basic item in the slot is held as before, with no default", (
			held.problems.is_empty()
			and held.state.equipped_weapon_id == legacy.weapon_id
			and held.weapons.size() == 1
			and held.weapons[0].id == legacy.weapon_id
			and not ids.is_known(InstanceIdAllocator.default_weapon_id(legacy.instance_id))
	), str(held.problems))


# A copy of the Sellsword naming no starting weapon has no default: its empty slot stays empty,
# nothing is named, and its attack on an adjacent enemy Ward is refused for no weapon.
func _test_no_default_stays_unarmed() -> void:
	var base: UnitTypeDefinition = _catalog.unit_type("sellsword")
	if base == null:
		_ok("no default: the Sellsword is in the catalog", false)
		return
	var bare: UnitTypeDefinition = base.duplicate() as UnitTypeDefinition
	bare.id = "default_weapon_bare"
	bare.starting_weapon_id = ""
	var index: EffectCatalog.Index = EffectCatalog.Index.new()
	index.root = "res://memory/"
	index.add("res://memory/units/default_weapon_bare.tres", bare)
	index.finish()
	_ok("no default: none for a type naming none", (
			UnitInstance.new("unit:1", bare.id).default_weapon(index) == null
	))
	var session: CombatSession = _session(ForecastRolls.new())
	var who: String = _place(session, index, bare.id, PLAYER, 0, Vector2i(0, 0))
	var foe: String = _place(session, _catalog, "ward", ENEMY, -1, Vector2i(1, 0), "simple_lance")
	if who.is_empty() or foe.is_empty() or session.open_battle().is_rejected():
		_ok("no default: the battle loads", false)
		return
	_same("no default: unarmed, nothing named, its attack refused", "%s %s %s" % [
		session.state.unit(who).equipped_weapon_id.is_empty(),
		session.ids.is_known(InstanceIdAllocator.default_weapon_id(who)),
		ExchangeResolver.check(session.engine, session.state, who, foe),
	], "true false no weapon")


# An enemy's empty Weapon slot stays empty: the Brute loads with no record and nothing named, and
# every id it took is an effect's. A player type loaded on the enemy side (the Archer) too. With
# its minted Simple Axe the Brute holds that item, as before.
func _test_enemy_loads_unchanged() -> void:
	var ids: InstanceIdAllocator = InstanceIdAllocator.new()
	var no_items: Dictionary[String, ItemInstance] = {}
	for type_id: String in ["brute", "archer"]:
		var unit: UnitInstance = UnitInstance.new(ids.next_enemy_id(type_id), type_id)
		var before: int = ids.get_next_value()
		var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, unit, no_items, ENEMY, -1, ids)
		_ok("enemy %s: an empty slot stays empty, nothing named, no id minted for it" % [type_id], (
				loaded.is_loaded()
				and loaded.problems.is_empty()
				and loaded.weapons.is_empty()
				and loaded.state.equipped_weapon_id.is_empty()
				and not ids.is_known(InstanceIdAllocator.default_weapon_id(unit.instance_id))
				and ids.get_next_value() - before == loaded.effects.size()
		), str(loaded.problems))
	var brute: EnemyClassDefinition = _catalog.enemy_class("brute")
	var armed: UnitInstance = UnitInstance.new(ids.next_enemy_id("brute"), "brute")
	var items: Dictionary[String, ItemInstance] = {}
	armed.weapon_id = _add_item(items, ids, "" if brute == null else brute.starting_weapon_id)
	var held: Loadout.LoadedUnit = Loadout.load_unit(_catalog, armed, items, ENEMY, -1, ids)
	_ok("enemy brute: its minted starting weapon is held as before", (
			not armed.weapon_id.is_empty()
			and held.state.equipped_weapon_id == armed.weapon_id
			and held.weapons.size() == 1
	), str(held.problems))


# Hits land, nothing crits (ForecastRolls). A Sellsword on its default and one holding a real
# Simple Sword, each beside an enemy Ward with a Simple Lance: the same numbers attacking and
# countering the Ward's attack, the default named as the weapon. The default's attack executes as
# forecast.
func _test_attacks_and_counters() -> void:
	var numbers: PackedStringArray = []
	var session: CombatSession = null
	var who: String = ""
	var foe: String = ""
	for weapon: String in ["simple_sword", ""]:
		session = _session(ForecastRolls.new())
		who = _place(session, _catalog, "sellsword", PLAYER, 0, Vector2i(0, 0), weapon)
		foe = _place(session, _catalog, "ward", ENEMY, -1, Vector2i(1, 0), "simple_lance")
		if who.is_empty() or foe.is_empty() or session.open_battle().is_rejected():
			_ok("attack: the battle loads", false)
			return
		var held: String = session.state.unit(who).equipped_weapon_id
		var attack: CombatForecast.ExchangeForecast = CombatForecast.exchange(
				session.engine, UnitTurnCommand.new(0, who, ATTACK, foe)
		)
		var countered: CombatForecast.ExchangeForecast = CombatForecast.exchange(
				session.engine, UnitTurnCommand.new(-1, foe, ATTACK, who)
		)
		numbers.append("attacks %s | counters %s" % [
			_numbers(attack, attack.attacker), _numbers(countered, countered.defender),
		])
		if weapon.is_empty():
			_ok("attack: the forecasts name the default in hand", (
					held == InstanceIdAllocator.default_weapon_id(who)
					and attack.attacker.weapon_id == held
					and countered.defender.weapon_id == held
			), held)
	_same("attack: the default attacks and counters with the Simple Sword's numbers", (
			numbers[1]
	), numbers[0])

	var command: UnitTurnCommand = UnitTurnCommand.new(0, who, ATTACK, foe)
	var forecast: CombatForecast.ExchangeForecast = CombatForecast.exchange(session.engine, command)
	command.based_on_seq = forecast.based_on_seq
	session.submit(command)
	var batch: CombatSession.FactBatch = session.resolve_next()
	_ok("attack: the default's attack resolves", (
			batch != null and not batch.is_rejected()
	), "" if batch == null else batch.rejected_reason)
	if batch != null:
		_same("attack: it executes as forecast", "\n".join(_fact_lines(batch.facts)), (
				"\n".join(_fact_lines(forecast.facts))
		))


# Mage+ (Sidearm adds dark) on its default Simple Anima with a Simple Dark stowed, 2 tiles from an
# enemy Ward that can't counter there; hits land. Turn 1 a free swap to the tome sends the default
# to the Pouch; turn 2 a free swap brings it back; turn 3 the swap as the action stows it again.
# A mirror built alike applies every batch to the host's hash. The Ward is healed to full on both
# before each attack, a test shortcut, never a rule, so nothing falls.
func _test_sidearm_swaps() -> void:
	var host: CombatSession = _session(ForecastRolls.new())
	var mirror: CombatSession = _session(ForecastRolls.new())
	var who: String = ""
	var foe: String = ""
	for session: CombatSession in [host, mirror]:
		who = _place(
				session, _catalog, "mage", PLAYER, 0, Vector2i(0, 0), "", "simple_dark", true
		)
		foe = _place(session, _catalog, "ward", ENEMY, -1, Vector2i(2, 0), "simple_lance")
		if who.is_empty() or foe.is_empty() or session.open_battle().is_rejected():
			_ok("sidearm: the battle loads", false)
			return
	var default_id: String = InstanceIdAllocator.default_weapon_id(who)
	var tome: String = host.state.unit(who).stowed_weapon_id
	var names: Dictionary[String, String] = {default_id: "default", tome: "dark"}
	var steps: PackedStringArray = []
	var swapped: PackedStringArray = []
	for step: int in 5:
		var command: Command = EndTurnCommand.new(0)
		if step % 2 == 0:
			var attack: UnitTurnCommand = UnitTurnCommand.new(0, who, ATTACK, foe)
			attack.weapon_id = host.state.unit(who).stowed_weapon_id
			command = attack
			if step == 4:
				command = UnitTurnCommand.new(0, who, SWAP)
			for session: CombatSession in [host, mirror]:
				session.state.set_hp(foe, session.stats(foe).get_int(CombatValue.Key.HP))
		host.submit(command)
		var batch: CombatSession.FactBatch = host.resolve_next()
		if batch == null or batch.is_rejected():
			steps.append("rejected %s" % ["" if batch == null else batch.rejected_reason])
			break
		var applied: Error = mirror.apply_batch(batch)
		if step % 2 == 1:
			continue
		for fact: CombatFact in batch.facts:
			if fact.kind == CombatFact.Kind.WEAPON_SWAPPED:
				var in_hand: String = names.get(fact.item_id, fact.item_id)
				swapped.append(in_hand)
		var unit: CombatUnitState = host.state.unit(who)
		var mirrored: CombatUnitState = mirror.state.unit(who)
		steps.append("%s/%s %s" % [
			names.get(unit.equipped_weapon_id, unit.equipped_weapon_id),
			names.get(unit.stowed_weapon_id, unit.stowed_weapon_id),
			(
					applied == OK
					and mirror.state_hash() == host.state_hash()
					and mirrored.equipped_weapon_id == unit.equipped_weapon_id
					and mirrored.stowed_weapon_id == unit.stowed_weapon_id
			),
		])
	_same("sidearm: in hand and stowed after each swap, the mirror matching", " | ".join(steps), (
			"dark/default true | default/dark true | dark/default true"
	))
	_same("sidearm: each swap names the weapon now in hand", ", ".join(swapped), (
			"dark, default, dark"
	))


# Three mirrors of a host holding a defaulted Sellsword beside an enemy Ward: one built alike (its
# own loadout and allocator) names the default Simple Sword, with its icon, as the battle UI does;
# an empty one following the host's first batch gets the record from its spawn records; a fresh
# one loading the host's snapshot through JSON holds it too. Each matches the host's hash.
func _test_mirrors() -> void:
	var host: CombatSession = _session(ForecastRolls.new())
	var alike: CombatSession = _session(ForecastRolls.new())
	var who: String = ""
	var opened: CombatSession.FactBatch = null
	for session: CombatSession in [host, alike]:
		who = _place(session, _catalog, "sellsword", PLAYER, 0, Vector2i(0, 0))
		var foe: String = _place(
				session, _catalog, "ward", ENEMY, -1, Vector2i(1, 0), "simple_lance"
		)
		if who.is_empty() or foe.is_empty():
			_ok("mirrors: the battle loads", false)
			return
		var batch: CombatSession.FactBatch = session.open_battle()
		if session == host:
			opened = batch
	var default_id: String = InstanceIdAllocator.default_weapon_id(who)
	var record: String = _record_of(host, default_id)
	var sword: WeaponDefinition = _catalog.weapon("simple_sword")
	var icon: Texture2D = BattleText.item_icon(alike, default_id)
	_same("mirrors: one built alike names the default and shows its icon", "%s | %s | %s" % [
		BattleText.name_of(alike, default_id),
		icon != null and sword != null and icon == sword.icon,
		alike.describe(default_id).contains("Simple Sword"),
	], "Simple Sword | true | true")
	_ok("mirrors: one built alike matches the host", alike.state_hash() == host.state_hash())

	var empty: CombatSession = _session(ForecastRolls.new())
	var followed: Error = empty.apply_batch(opened)
	_same("mirrors: spawn records carry the default's record", _mirrored(empty, who, default_id), (
			"%s %s %s" % [record, default_id, true]
	))
	_ok("mirrors: the one following matches the host", (
			followed == OK and empty.state_hash() == host.state_hash()
	), error_string(followed))

	var fresh: CombatSession = _session(ForecastRolls.new())
	var loaded: Error = fresh.load_snapshot(_through_json(host.snapshot()))
	_same("mirrors: a snapshot carries the default's record", _mirrored(fresh, who, default_id), (
			"%s %s %s" % [record, default_id, true]
	))
	_ok("mirrors: the snapshot's matches the host", (
			loaded == OK and fresh.state_hash() == host.state_hash()
	), error_string(loaded))


# On the M1 map with the M1 pack, seat 0 brings a Sellsword on its default and a Fighter holding a
# legacy Simple Axe item. After one Wait, the battle is saved (encounter snapshot and allocator,
# through JSON) and resumed as CampaignService does: the records, the default's name and the hash
# come back, and the resume's scratch load names the same default. The same save with the
# Sellsword's default taken out, as a battle saved before defaults held it, resumes with it unarmed:
# its attack is refused for no weapon, and the record stays out (the snapshot is left as saved).
func _test_save_and_resume() -> void:
	var m1: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	if m1 == null:
		_ok("resume: the M1 map loads", false)
		return
	var m1_catalog: EffectCatalog.Index = PackCatalog.with_only(_catalog, "m1_pack")
	var first: CampaignSession = _run()
	var army: CampaignSession.Army = CampaignSession.Army.new()
	var sellsword: UnitInstance = UnitInstance.new(first.ids.next_unit_id("Sellsword"), "sellsword")
	var fighter: UnitInstance = UnitInstance.new(first.ids.next_unit_id("Fighter"), "fighter")
	fighter.weapon_id = _add_item(army.item_instances, first.ids, "simple_axe")
	army.unit_instances = [sellsword, fighter]
	# The campaign's counter, which a resume restores before rebuilding the battle's setup.
	var before_battle: Dictionary = _through_json(first.ids.capture())
	var battle: CombatEncounter = first.begin_battle(_request(army, m1_catalog, m1))
	if battle == null:
		_ok("resume: the battle begins", false)
		first.close()
		return
	var who: String = sellsword.instance_id
	var default_id: String = InstanceIdAllocator.default_weapon_id(who)
	battle.submit(UnitTurnCommand.new(0, who, WAIT), 0)
	battle.resolve_queued()
	var session: CombatSession = battle.get_session(0)
	var saved: Dictionary = _through_json(battle.snapshot())
	var saved_ids: Dictionary = _through_json(first.ids.capture())

	var again: CampaignSession = _run()
	var counted: Error = again.ids.restore(before_battle)
	var resumed: CombatEncounter = null if counted != OK else again.resume_battle(
			_request(army, m1_catalog, m1), _loader(again, saved.duplicate(true), saved_ids)
	)
	var back: CombatSession = null if resumed == null else resumed.get_session(0)
	if back == null:
		_ok("resume: the saved battle resumes", false)
	else:
		_same("resume: the default's record, held, after the Wait", _mirrored(back, who, (
				default_id
		)), "%s %s %s" % [_record_of(session, default_id), default_id, true])
		_same("resume: the legacy item's record, held", _mirrored(back, fighter.instance_id, (
				fighter.weapon_id
		)), "%s %s %s" % [_record_of(session, fighter.weapon_id), fighter.weapon_id, false])
		_same("resume: the default's name and the hash", "%s %s" % [
			BattleText.name_of(back, default_id), back.state_hash() == session.state_hash(),
		], "Simple Sword true")
		var scratch: Loadout.LoadedUnit = Loadout.load_unit(
				m1_catalog, sellsword, army.item_instances, PLAYER, 0, InstanceIdAllocator.new()
		)
		_same("resume: the scratch load names the same default", (
				scratch.state.equipped_weapon_id if scratch.is_loaded() else "not loaded"
		), default_id)

	var unarmed: Dictionary = _without_default(saved, who, default_id)
	var third: CampaignSession = _run()
	var recounted: Error = third.ids.restore(before_battle)
	var old: CombatEncounter = null if recounted != OK else third.resume_battle(
			_request(army, m1_catalog, m1), _loader(third, unarmed.duplicate(true), saved_ids)
	)
	var old_map: CombatSession = null if old == null else old.get_session(0)
	if old_map == null:
		_ok("unarmed save: resumes", false)
	else:
		var foes: PackedStringArray = old_map.state.units_of(ENEMY)
		var foe: String = "" if foes.is_empty() else foes[0]
		var state_part: Dictionary = (unarmed["sessions"] as Array)[0]["combat_state"]
		_same("unarmed save: resumes unarmed, its attack refused, no record added", "%s %s %s" % [
			old_map.state.unit(who).equipped_weapon_id.is_empty(),
			ExchangeResolver.check(old_map.engine, old_map.state, who, foe),
			old_map.state.weapon(default_id) == null,
		], "true no weapon true")
		_same("unarmed save: its weapon records are left as saved", JSON.stringify(
				_through_json({"weapons": old_map.state.capture()["weapons"]})
		), JSON.stringify({"weapons": state_part["weapons"]}))
	_same("unarmed save: the combat state section is still version %d" % [COMBAT_STATE_VERSION], (
			str(CombatStateSection.new().get_version())
	), str(COMBAT_STATE_VERSION))
	first.close()
	again.close()
	third.close()


# A copy of the Battle Medic whose default is the Minor Heal (3 uses per map) heals a wounded
# Sellsword once. After a save through JSON, a scratch load (a fresh allocator, as a resume's)
# names the same default, and its uses effect, owned by the default's id, relinks to the restored
# instance with 2 uses left.
func _test_relink_default_uses() -> void:
	var base: UnitTypeDefinition = _catalog.unit_type("battle_medic")
	var heal: StaffDefinition = _catalog.staff("minor_heal")
	if base == null or heal == null:
		_ok("relink: the Battle Medic and the Minor Heal are in the catalog", false)
		return
	var medic_type: UnitTypeDefinition = base.duplicate() as UnitTypeDefinition
	medic_type.id = "default_weapon_medic"
	medic_type.starting_weapon_id = heal.id
	var index: EffectCatalog.Index = EffectCatalog.Index.new()
	index.root = "res://memory/"
	index.add("res://memory/units/default_weapon_medic.tres", medic_type)
	index.add("res://memory/items/weapons/staff/minor_heal.tres", heal)
	index.finish()
	var session: CombatSession = _session(ForecastRolls.new())
	var medic: String = _place(session, index, medic_type.id, PLAYER, 0, Vector2i(0, 0))
	var ally: String = _place(session, _catalog, "sellsword", PLAYER, 0, Vector2i(1, 0))
	if medic.is_empty() or ally.is_empty() or session.open_battle().is_rejected():
		_ok("relink: the battle loads", false)
		return
	var default_id: String = InstanceIdAllocator.default_weapon_id(medic)
	session.state.set_hp(ally, 5)
	session.submit(UnitTurnCommand.new(0, medic, STAFF, ally))
	var used: CombatSession.FactBatch = session.resolve_next()
	_ok("relink: the default Minor Heal heals", (
			used != null and not used.is_rejected() and session.state.get_hp(ally) > 5
	), "" if used == null else used.rejected_reason)

	var again: CombatSession = _session(ForecastRolls.new())
	var loaded: Error = again.load_snapshot(_through_json(session.snapshot()))
	var unit: UnitInstance = UnitInstance.new(medic, medic_type.id)
	var no_items: Dictionary[String, ItemInstance] = {}
	var scratch: Loadout.LoadedUnit = Loadout.load_unit(
			index, unit, no_items, PLAYER, 0, InstanceIdAllocator.new()
	)
	scratch.relink(again.engine.get_instances())
	var linked: String = "none"
	for instance: EffectInstance in scratch.effects:
		if instance.owner.owner_id == default_id and instance.definition.id == "uses":
			linked = "%s %d" % [
				again.engine.get_instance(instance.instance_id) == instance, instance.charges_left,
			]
	_same("relink: the default's uses relink to the restored instance, 2 left", "%s %s %s" % [
		error_string(loaded), scratch.state.equipped_weapon_id == default_id, linked,
	], "OK true true 2")


# Two seats on the fixture map: seat 0's Sellsword on its default is sent to seat 1's map once its
# own is won. On its way and after it lands, it carries the default's record and holds it there,
# named Simple Sword by the battle's one allocator.
func _test_cross_map_send() -> void:
	var ids: InstanceIdAllocator = InstanceIdAllocator.new()
	var encounter: CombatEncounter = CombatEncounter.new(
			FLOOR, NODE, PackedInt32Array([0, 1]), ids
	)
	var map: CombatMapDefinition = CombatMapDefinition.new()
	map.id = "default_weapon_send"
	map.scene = FIXTURE_MAP
	var pool: Array[CombatMapDefinition] = [map]
	var streams: CombatEncounter.SetupStreams = CombatEncounter.SetupStreams.new(
			SEED, FLOOR, NODE
	)
	var rolls: Dictionary[int, RngStream] = {0: RngStream.new(SEED), 1: RngStream.new(SEED + 1)}
	if encounter.run_setup(pool, streams) != OK or not encounter.open_sessions(rolls):
		_ok("send: the encounter opens", false)
		return
	var source: CombatSession = encounter.get_session(0)
	var target: CombatSession = encounter.get_session(1)
	var sent: String = _place(source, _catalog, "sellsword", PLAYER, 0, Vector2i(0, 3))
	var host: String = _place(target, _catalog, "fighter", PLAYER, 1, Vector2i(0, 3), "simple_axe")
	var foes: Array[String] = [
		_place(source, _catalog, "ward", ENEMY, -1, Vector2i(3, 2), "simple_lance"),
		_place(target, _catalog, "ward", ENEMY, -1, Vector2i(3, 2), "simple_lance"),
	]
	if sent.is_empty() or host.is_empty() or foes.has(""):
		_ok("send: the units load", false)
		return
	for session: CombatSession in encounter.get_sessions():
		session.open_battle()
	var default_id: String = InstanceIdAllocator.default_weapon_id(sent)
	var record: String = _record_of(source, default_id)
	encounter.submit(EndMapFixture.new(), 0)
	encounter.resolve_queued()
	var reason: String = _reason_of(
			encounter, SendUnitsCommand.new(0, PackedStringArray([sent]), 1), 0
	)
	var travelling: PackedStringArray = []
	var parts: Dictionary = _through_json(encounter.snapshot())
	for entry: Variant in ((parts["encounter"] as Dictionary)["in_transit"] as Array):
		for weapon: Variant in ((entry as Dictionary)["weapons"] as Array):
			travelling.append(JSON.stringify(weapon))
	_same("send: sent, its default's record on its way", "%s | %s" % [
		reason, " | ".join(travelling),
	], " | %s" % [record])
	for _turn: int in 3:
		if target.state.has_unit(sent):
			break
		encounter.submit(EndTurnCommand.new(1), 1)
		encounter.resolve_queued()
	_same("send: landed, holding its default, named", _mirrored(target, sent, default_id) + (
			" " + BattleText.name_of(target, default_id)
	), "%s %s %s Simple Sword" % [record, default_id, true])


# On a row of Plain, defaulted units deploy by their defaults' roles (the Mage's tome is ranged,
# the Battle Medic's Shelter support) and threaten what their defaults reach: the Archer's bow 2,
# the Sellsword's sword 1, the same tiles as a Sellsword holding a real Simple Sword.
func _test_deploy_and_danger_zone() -> void:
	var session: CombatSession = _session(ForecastRolls.new())
	var placed: Dictionary[String, String] = {}
	var x: int = 0
	for type_id: String in ["mage", "battle_medic", "archer", "sellsword"]:
		placed[type_id] = _place(session, _catalog, type_id, PLAYER, 0, Vector2i(x, 0))
		x += 1
	if placed.values().has(""):
		_ok("deploy: the units load", false)
		return
	var roles: PackedStringArray = []
	for type_id: String in ["mage", "battle_medic", "archer"]:
		var role: AutoDeploy.Role = AutoDeploy.role_of(
				session.state, session.state.unit(placed[type_id])
		)
		roles.append("%s %s" % [type_id, AutoDeploy.Role.find_key(role)])
	_same("deploy: roles read from the defaults", ", ".join(roles), (
			"mage RANGED, battle_medic SUPPORT, archer RANGED"
	))
	_same("danger zone: each default's reach", "%s %s" % [
		DangerZone.attack_ranges(session.engine, placed["archer"]),
		DangerZone.attack_ranges(session.engine, placed["sellsword"]),
	], "[(2, 2)] [(1, 1)]")
	# Each alone on its own row, so no ally takes a tile either could reach.
	var threats: PackedStringArray = []
	for weapon: String in ["", "simple_sword"]:
		var alone: CombatSession = _session(ForecastRolls.new())
		var who: String = _place(alone, _catalog, "sellsword", PLAYER, 0, Vector2i(0, 0), weapon)
		threats.append("none" if who.is_empty() else str(DangerZone.tiles_for(alone.engine, who)))
	_ok("danger zone: a default threatens what a real Simple Sword does", (
			threats[0] == threats[1] and threats[0] != "[]" and threats[0] != "none"
	), " vs ".join(threats))


# A battle on a row of Plain 6 tiles wide, rolling from [param rolls], with its own allocator.
func _session(rolls: RollSource) -> CombatSession:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "default_weapon"
	var plain: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("plain")
	)
	for column: int in 6:
		layout.set_terrain(Vector2i(column, 0), plain)
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), rolls, InstanceIdAllocator.new()
	)


# Loads a new unit of [param type_id] from [param catalog] on [param tile]: [param weapon_id] in
# its Weapon slot (empty: none, so a player unit holds its default) and [param pouch_id] in its
# Pouch, minted by the session's allocator; its id, or empty when it didn't load cleanly.
func _place(
		session: CombatSession,
		catalog: EffectCatalog.Index,
		type_id: String,
		side: CombatFact.CombatSide,
		seat: int,
		tile: Vector2i,
		weapon_id: String = "",
		pouch_id: String = "",
		is_upgraded: bool = false
) -> String:
	var ids: InstanceIdAllocator = session.ids
	var unit_id: String = (
			ids.next_unit_id(type_id) if side == PLAYER else ids.next_enemy_id(type_id)
	)
	var unit: UnitInstance = UnitInstance.new(unit_id, type_id)
	unit.is_upgraded = is_upgraded
	var items: Dictionary[String, ItemInstance] = {}
	unit.weapon_id = _add_item(items, ids, weapon_id)
	unit.pouch_id = _add_item(items, ids, pouch_id)
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(catalog, unit, items, side, seat, ids)
	if not loaded.is_loaded() or not loaded.problems.is_empty():
		_ok("%s: loads" % [type_id], false, str(loaded.problems))
		return ""
	for record: CombatState.WeaponStats in loaded.weapons:
		session.state.add_weapon(record)
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = tile
	return unit_id if session.add_unit(loaded.state, loaded.bases) else ""


# A new instance of [param definition_id] in [param items]; its id, or empty for no definition.
func _add_item(
		items: Dictionary[String, ItemInstance], ids: InstanceIdAllocator, definition_id: String
) -> String:
	if definition_id.is_empty():
		return ""
	var item: ItemInstance = ItemInstance.new(ids.next_item_id(definition_id), definition_id)
	items[item.instance_id] = item
	return item.instance_id


func _run() -> CampaignSession:
	return CampaignSession.new(CampaignData.Mode.SOLO, SEED, PackedInt32Array([0]))


# A request for [param map] on [param catalog] with [param army] as seat 0's, its opening swap
# window off so a turn can be taken at once.
func _request(
		army: CampaignSession.Army, catalog: EffectCatalog.Index, map: CombatMapDefinition
) -> CampaignSession.BattleRequest:
	var request: CampaignSession.BattleRequest = CampaignSession.BattleRequest.new()
	request.floor_number = FLOOR
	request.node = NODE
	request.pool = [map]
	request.catalog = catalog
	request.armies[0] = army
	request.opening_swap[0] = false
	return request


# Loads [param data], an encounter snapshot, then [param ids_data] into [param run]'s allocator,
# as CampaignService loads a saved battle's sections.
func _loader(run: CampaignSession, data: Dictionary, ids_data: Dictionary) -> Callable:
	return func(battle: CombatEncounter) -> Error:
		var err: Error = battle.load_snapshot(data)
		if err == OK:
			err = run.ids.restore(ids_data)
		return err


# [param saved] with [param unit_id] holding nothing and the record [param default_id] gone from
# its map's weapons: a battle saved before defaults filled an empty slot.
static func _without_default(saved: Dictionary, unit_id: String, default_id: String) -> Dictionary:
	var edited: Dictionary = saved.duplicate(true)
	var state_part: Dictionary = (edited["sessions"] as Array)[0]["combat_state"]
	for entry: Variant in state_part["units"] as Array:
		var unit: Dictionary = entry
		if unit["id"] == unit_id:
			unit["equipped_weapon_id"] = ""
	var kept: Array = []
	for entry: Variant in state_part["weapons"] as Array:
		if (entry as Dictionary)["id"] != default_id:
			kept.append(entry)
	state_part["weapons"] = kept
	return edited


# Submits [param command] through [param encounter] and returns why it was refused; empty when it
# resolved.
static func _reason_of(encounter: CombatEncounter, command: Command, session_id: int) -> String:
	var arrival: int = encounter.submit(command, session_id)
	for batch: CombatSession.FactBatch in encounter.resolve_queued():
		if batch.arrival == arrival and batch.is_rejected():
			return batch.rejected_reason
	return ""


# The record of [param weapon_id] on [param session] through JSON, as text; empty for none.
static func _record_of(session: CombatSession, weapon_id: String) -> String:
	var record: CombatState.WeaponStats = session.state.weapon(weapon_id)
	if record == null:
		return ""
	return JSON.stringify(JSON.parse_string(JSON.stringify(record.capture())))


# What [param session] holds of [param weapon_id] for [param unit_id]: the record through JSON, the
# id in its hand, and whether that is the unit's default.
static func _mirrored(session: CombatSession, unit_id: String, weapon_id: String) -> String:
	var unit: CombatUnitState = session.state.unit(unit_id)
	var held: String = "" if unit == null else unit.equipped_weapon_id
	return "%s %s %s" % [
		_record_of(session, weapon_id), held,
		held == InstanceIdAllocator.default_weapon_id(unit_id),
	]


# A side's numbers in [param forecast]: legal, Hit, first hit's damage, attacks per turn, turns.
static func _numbers(
		forecast: CombatForecast.ExchangeForecast, side: CombatForecast.SideForecast
) -> String:
	return "legal %s counter %s hit %d dmg %d x%d turns %d" % [
		forecast.is_legal, forecast.can_counter, side.hit, side.damage, side.attacks_per_turn,
		side.turns,
	]


static func _owned_by(loaded: Loadout.LoadedUnit, owner_id: String) -> int:
	var count: int = 0
	for instance: EffectInstance in loaded.effects:
		if instance.owner.owner_id == owner_id:
			count += 1
	return count


static func _fact_lines(facts: Array[CombatFact]) -> PackedStringArray:
	var lines: PackedStringArray = []
	for fact: CombatFact in facts:
		lines.append(fact.to_log_line())
	return lines


# [param value] after a trip through JSON, as a save or the wire gives it.
static func _through_json(value: Dictionary) -> Dictionary:
	var parsed: Variant = JSON.parse_string(JSON.stringify(value))
	var back: Dictionary = parsed if parsed is Dictionary else {}
	return back


# Each key and value as "key=value", sorted by key.
static func _pairs(values: Dictionary[String, String]) -> String:
	var keys: Array[String] = []
	keys.assign(values.keys())
	keys.sort()
	var parts: PackedStringArray = []
	for key: String in keys:
		parts.append("%s=%s" % [key, values[key]])
	return ", ".join(parts)


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])


# Ends its map's combat as the objectives check would, won by the player side.
class EndMapFixture:
	extends Command

	func resolve(session: CombatSession) -> void:
		var ended: CombatFact = CombatFact.new(CombatFact.Kind.COMBAT_ENDED)
		ended.side = CombatFact.CombatSide.PLAYER
		session.engine.record(ended)
