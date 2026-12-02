# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     combat_rework_content_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## The combat rework's content, for the content suite, over the real [code]res://data/[/code]
## (profiles-and-defense.md, Content changes): every player unit type at Stance 2 or more but the
## Berserker; no weapon or prefix naming a per-weapon crit multiplier, each crit at its type's;
## Tactician's Manual gone from the catalog and the starting pool; a combat state captured with a
## weapon's own multiplier, or none, loading and playing at its type's; and an exchange for each
## rule the content changed: Professional, Bulwark, Breaker, the shields' armor, the Eye Shield's
## Steadfast, the Jester Mask's and the Kukri's crits, the Loaded Die's ×1.5 and Mandate's crit.
## Shield Up, Fortify, Critical Precision, Reckless Abandon and Viper Clan Training have their
## exchanges in roster_enemy_cases.gd, mini_boss_cases.gd and the combat suite.
##
## Rolls are forced: every roll lands, so every hit hits and every crit roll on an Exposed target
## crits. The expected values are transcribed from the design docs, never read from the data.
##
## @tutorial(Profiles and defense): docs/design/profiles-and-defense.md

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "content"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK

# The Stance floor of player unit types, and the one type below it (unit-roster.md).
const STANCE_FLOOR: int = 2
const BERSERKER: String = "berserker"
const BERSERKER_STANCE: int = 1

# Rolls forced to land, more than any case here makes.
const FORCED_ROLLS: int = 64

# Folders whose resources once named crit_x or crit_x_delta.
const WEAPON_FOLDERS: PackedStringArray = [
	"res://data/items/weapons/",
	"res://data/prefixes/weapons/",
]

const MANUAL: String = "tacticians_manual"

# The Ward's DEF, the armor against a physical hit in every case it defends (unit-roster.md).
const WARD_DEF: int = 7

# The Thief's Simple Dagger (2) and MGT 3: its attack, before the crit multiplier.
const THIEF_ATTACK: int = 5

# The crit multipliers (profiles-and-defense.md, Crits; items.md, Loaded Die).
const DAGGER_CRIT_X: int = 3
const LOADED_DIE_CRIT_X: float = 1.5

# Block given to a defender before the cases that show Block skipped.
const TARGET_BLOCK: int = 5

var _check: Callable
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_stance_floor()
	_test_no_weapon_crit_x()
	_test_manual_retired()
	_test_old_snapshot()
	_test_professional()
	_test_bulwark()
	_test_breaker()
	_test_shield_armor()
	_test_eye_shield()
	_test_crits_ignore_armor_and_block()
	_test_loaded_die()
	_test_mandate()


# Every player unit type, commanders included, has Stance 2 or more, but the Berserker's 1.
func _test_stance_floor() -> void:
	var below: PackedStringArray = []
	var types: Array[Resource] = _catalog.all_of(EffectCatalog.Kind.UNIT_TYPE)
	types.append_array(_catalog.all_of(EffectCatalog.Kind.COMMANDER))
	for resource: Resource in types:
		var unit_type: UnitTypeDefinition = resource as UnitTypeDefinition
		if unit_type == null or unit_type.id == BERSERKER:
			continue
		if unit_type.stance < STANCE_FLOOR:
			below.append("%s %d" % [unit_type.id, unit_type.stance])
	_ok("stance floor: every player unit type has 2 or more", (
			types.size() > 1 and below.is_empty()
	), ", ".join(below))
	var berserker: UnitTypeDefinition = _catalog.commander(BERSERKER)
	_ok("stance floor: the Berserker keeps 1", (
			berserker != null and berserker.stance == BERSERKER_STANCE
	))


# No weapon or prefix has a field for its own crit multiplier, and no resource names one; each
# weapon crits at its type's (×3 daggers, ×2 the rest).
func _test_no_weapon_crit_x() -> void:
	_ok("crit_x: no weapon field", not _has_property(WeaponDefinition.new(), "crit_x"))
	_ok("crit_x: no prefix field", not _has_property(WeaponPrefixDefinition.new(), "crit_x_delta"))
	var naming: PackedStringArray = []
	for folder: String in WEAPON_FOLDERS:
		for path: String in _resource_paths(folder):
			if FileAccess.get_file_as_string(path).contains("crit_x"):
				naming.append(path)
	_ok("crit_x: no weapon or prefix resource names it", naming.is_empty(), ", ".join(naming))
	var wrong: PackedStringArray = []
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.WEAPON):
		var weapon: WeaponDefinition = resource as WeaponDefinition
		var expected: float = 3.0 if weapon.weapon_type == ContentIds.WEAPON_DAGGER else 2.0
		if not is_equal_approx(DamagePipeline.crit_base(weapon.weapon_type), expected):
			wrong.append(weapon.id)
	_ok("crit_x: every weapon crits at its type's multiplier", wrong.is_empty(), str(wrong))


# Tactician's Manual and its value source are gone: no heirloom by its id, none in the starting
# pool, and no TriangleChange class.
func _test_manual_retired() -> void:
	var pool: PackedStringArray = StartingOffer.pool(_catalog)
	_ok("tactician's manual: in no pool", (
			_catalog.heirloom(MANUAL) == null and not pool.is_empty() and not pool.has(MANUAL)
	), str(pool))
	var classes: PackedStringArray = []
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		classes.append(str(entry.get("class", "")))
	_ok("tactician's manual: its TriangleChange is gone", not classes.has("TriangleChange"))


# A dagger's record captures its type's ×3, a sword's ×2. A combat state written with the dagger's
# old ×5, or with no multiplier at all, loads, and the Thief's crit on an Exposed Ward then deals
# its attack × 3 less the Ward's armor.
func _test_old_snapshot() -> void:
	var dagger: CombatState.WeaponStats = CombatState.WeaponStats.new()
	dagger.weapon_type = ContentIds.WEAPON_DAGGER
	var sword: CombatState.WeaponStats = CombatState.WeaponStats.new()
	sword.weapon_type = ContentIds.WEAPON_SWORD
	_same("old snapshot: a record captures its type's multiplier", "%.1f %.1f" % [
		dagger.capture()["crit_x"], sword.capture()["crit_x"],
	], "3.0 2.0")
	var dealt: PackedStringArray = []
	for variant: String in ["old", "missing"]:
		var session: CombatSession = _session()
		var thief: String = _place(session, "thief", PLAYER, 0, Vector2i(0, 0))
		var ward: String = _place(session, "ward", ENEMY, -1, Vector2i(1, 0))
		if thief.is_empty() or ward.is_empty() or session.open_battle().is_rejected():
			_ok("old snapshot: the battle loads", false)
			return
		session.state.set_stance(ward, 0)
		var data: Dictionary = JSON.parse_string(JSON.stringify(session.state.capture()))
		for entry: Variant in data["weapons"] as Array:
			var record: Dictionary = entry
			if record["weapon_type"] == ContentIds.WEAPON_DAGGER:
				if variant == "old":
					record["crit_x"] = 5.0
				else:
					record.erase("crit_x")
		var loaded: Error = session.state.restore(data)
		_ok("old snapshot: a state with the %s multiplier loads" % [variant], loaded == OK)
		var facts: Array[CombatFact] = _attack(session, thief, ward)
		dealt.append(_first_damage(facts, ward))
	var expected: String = "hp %d block 0" % [THIEF_ATTACK * DAGGER_CRIT_X - WARD_DEF]
	_same("old snapshot: the crit plays at the type's ×3", " | ".join(dealt), (
			"%s | %s" % [expected, expected]
	))


# After Combat, while the opponent is Exposed: the Sellsword gains 3 Block (Professional+ 5); none
# when the opponent isn't Exposed.
func _test_professional() -> void:
	var gained: PackedStringArray = []
	for row: Array in [[false, 0], [false, 3], [true, 0]]:
		var is_upgraded: bool = row[0]
		var stance: int = row[1]
		var session: CombatSession = _session()
		var sellsword: String = _place(
				session, "sellsword", PLAYER, 0, Vector2i(0, 0), "", "", "", is_upgraded
		)
		var ward: String = _place(session, "ward", ENEMY, -1, Vector2i(1, 0))
		if sellsword.is_empty() or ward.is_empty() or session.open_battle().is_rejected():
			_ok("professional: the battle loads", false)
			return
		session.state.set_hp(ward, 99)
		session.state.set_stance(ward, stance)
		_attack(session, sellsword, ward)
		gained.append(str(session.state.get_block(sellsword)))
	_same("professional: Block after an exchange with an Exposed foe, an unbroken one, and +", (
			" ".join(gained)
	), "3 0 5")


# A Fighter's axe (Power: 10 and MGT 6) on a Ward and on a Lance Armor, both DEF 7: Smash halves
# the Ward's armor to 3, so 13 reaches HP; Bulwark refuses it, so the Lance Armor's 7 holds and 9
# does.
func _test_bulwark() -> void:
	var dealt: PackedStringArray = []
	for defender_type: String in ["ward", "lance_armor"]:
		var session: CombatSession = _session()
		var fighter: String = _place(session, "fighter", PLAYER, 0, Vector2i(0, 0))
		var defender: String = _place(session, defender_type, ENEMY, -1, Vector2i(1, 0))
		if fighter.is_empty() or defender.is_empty() or session.open_battle().is_rejected():
			_ok("bulwark: the battle loads", false)
			return
		session.state.set_hp(defender, 99)
		dealt.append(_first_damage(_attack(session, fighter, defender), defender))
	_same("bulwark: a Power hit on a Ward, then on a Lance Armor", " | ".join(dealt), (
			"hp 13 block 0 | hp 9 block 0"
	))


# The Brawler's first hit (gauntlets 2 and MGT 6) on a Ward with 5 Block: armor 7 and 1 Block
# absorb it whole, so it reaches no HP, and still Breaker costs the Ward 1 Stance.
func _test_breaker() -> void:
	var session: CombatSession = _session()
	var brawler: String = _place(session, "brawler", PLAYER, 0, Vector2i(0, 0))
	var ward: String = _place(session, "ward", ENEMY, -1, Vector2i(1, 0))
	if brawler.is_empty() or ward.is_empty() or session.open_battle().is_rejected():
		_ok("breaker: the battle loads", false)
		return
	session.state.set_block(ward, TARGET_BLOCK)
	var before: int = session.state.get_stance(ward)
	var facts: Array[CombatFact] = _attack(session, brawler, ward)
	_same("breaker: an absorbed first hit, and the Ward's Stance before and after", "%s, %d %d" % [
		_first_damage(facts, ward), before, session.state.get_stance(ward),
	], "hp 0 block 1, 3 2")


# The Iron Shield's +2 DEF and +1 armor on a Ward: its armor against a physical hit rises by 3,
# against a magic one by 1 (armor counts against magic, DEF doesn't); a Mage's first hit on it
# then takes 1 less HP.
func _test_shield_armor() -> void:
	var armor: PackedStringArray = []
	var dealt: Array[int] = []
	for shield: String in ["", "iron_shield"]:
		var session: CombatSession = _session()
		var fighter: String = _place(session, "fighter", PLAYER, 0, Vector2i(0, 0))
		var ward: String = _place(session, "ward", ENEMY, -1, Vector2i(1, 0), shield)
		var mage: String = _place(session, "mage", PLAYER, 0, Vector2i(2, 0))
		if fighter.is_empty() or ward.is_empty() or mage.is_empty():
			_ok("shield armor: the battle loads", false)
			return
		if session.open_battle().is_rejected():
			_ok("shield armor: the battle opens", false)
			return
		session.state.set_hp(ward, 99)
		var physical: CombatForecast.ExchangeForecast = CombatForecast.exchange(
				session.engine, UnitTurnCommand.new(0, fighter, ATTACK, ward)
		)
		var magic: CombatForecast.ExchangeForecast = CombatForecast.exchange(
				session.engine, UnitTurnCommand.new(0, mage, ATTACK, ward)
		)
		armor.append("%d %d" % [physical.defender.armor, magic.defender.armor])
		dealt.append(_first_hp(_attack(session, mage, ward), ward))
	var bare: PackedStringArray = armor[0].split(" ")
	var worn: PackedStringArray = armor[1].split(" ")
	_same("shield armor: armor against physical and magic, bare then with the Iron Shield", (
			"%+d %+d" % [worn[0].to_int() - bare[0].to_int(), worn[1].to_int() - bare[1].to_int()]
	), "+3 +1")
	_same("shield armor: a magic hit takes 1 less HP", str(dealt[0] - dealt[1]), "1")


# An enemy Archer (a bow: no profile rule) hit twice to HP by a Brawler's gauntlets: bare, it loses
# 2 Stance and is Exposed; with the Eye Shield's Steadfast it loses only 1.
func _test_eye_shield() -> void:
	var left: PackedStringArray = []
	for shield: String in ["", "eye_shield"]:
		var session: CombatSession = _session()
		var brawler: String = _place(session, "brawler", PLAYER, 0, Vector2i(0, 0))
		var archer: String = _place(session, "archer", ENEMY, -1, Vector2i(1, 0), shield)
		if brawler.is_empty() or archer.is_empty() or session.open_battle().is_rejected():
			_ok("eye shield: the battle loads", false)
			return
		session.state.set_hp(archer, 99)
		_attack(session, brawler, archer)
		left.append(str(session.state.get_stance(archer)))
	_same("eye shield: the Archer's Stance after two hits, bare then with it", " ".join(left), (
			"0 1"
	))


# The Thief's crit on an Exposed Ward holding 5 Block: plain, armor 7 and the Block take their
# share; with the Jester Mask, or with the Kukri (1 damage, so 4 × 3), the crit ignores both and
# the Block stays.
func _test_crits_ignore_armor_and_block() -> void:
	var dealt: PackedStringArray = []
	for gear: Array in [["", ""], ["", "jester_mask"], ["kukri", ""]]:
		var weapon_id: String = gear[0]
		var trinket_id: String = gear[1]
		var session: CombatSession = _session()
		var thief: String = _place(
				session, "thief", PLAYER, 0, Vector2i(0, 0), "", trinket_id, weapon_id
		)
		var ward: String = _place(session, "ward", ENEMY, -1, Vector2i(1, 0))
		if thief.is_empty() or ward.is_empty() or session.open_battle().is_rejected():
			_ok("crits ignore armor and Block: the battle loads", false)
			return
		session.state.set_stance(ward, 0)
		session.state.set_block(ward, TARGET_BLOCK)
		var facts: Array[CombatFact] = _attack(session, thief, ward)
		dealt.append("%s, Block left %d" % [
			_first_damage(facts, ward), session.state.get_block(ward),
		])
	_same("crits ignore armor and Block: plain, Jester Mask, Kukri", " | ".join(dealt), (
			"hp 3 block 5, Block left 0 | hp 15 block 0, Block left 5"
			+ " | hp 12 block 0, Block left 5"
	))


# The Loaded Die: +30 Crit, and the Thief's dagger crits at ×1.5, not ×3: 5 × 1.5 rounds to 8,
# less armor 7.
func _test_loaded_die() -> void:
	var crits: Array[int] = []
	var dealt: PackedStringArray = []
	for trinket: String in ["", "loaded_die"]:
		var session: CombatSession = _session()
		var thief: String = _place(session, "thief", PLAYER, 0, Vector2i(0, 0), "", trinket)
		var ward: String = _place(session, "ward", ENEMY, -1, Vector2i(1, 0))
		if thief.is_empty() or ward.is_empty() or session.open_battle().is_rejected():
			_ok("loaded die: the battle loads", false)
			return
		crits.append(session.engine.stats(thief).get_int(CombatValue.Key.CRIT_CHANCE))
		session.state.set_stance(ward, 0)
		dealt.append(_first_damage(_attack(session, thief, ward), ward))
	_same("loaded die: +30 Crit", str(crits[1] - crits[0]), "30")
	var die_damage: int = roundi(THIEF_ATTACK * LOADED_DIE_CRIT_X) - WARD_DEF
	_same("loaded die: a dagger crit, plain then with it", " | ".join(dealt), (
			"hp %d block 0 | hp %d block 0" % [THIEF_ATTACK * DAGGER_CRIT_X - WARD_DEF, die_damage]
	))


# Mandate keeps its 5 crit chance and, a holy weapon, crits at ×2.
func _test_mandate() -> void:
	var mandate: WeaponDefinition = _catalog.weapon("mandate")
	_ok("mandate: 5 crit, a holy weapon's ×2", (
			mandate != null
			and mandate.crit == 5
			and is_equal_approx(DamagePipeline.crit_base(mandate.weapon_type), 2.0)
	))


# A plain row with every roll forced to land.
func _session() -> CombatSession:
	var outcomes: PackedInt32Array = []
	outcomes.resize(FORCED_ROLLS)
	outcomes.fill(1)
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "combat_rework_content"
	var plain: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("plain")
	)
	for x: int in 4:
		layout.set_terrain(Vector2i(x, 0), plain)
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), ForcedRolls.new(outcomes),
			InstanceIdAllocator.new()
	)


# Loads a new unit of [param type_id] with [param weapon_id] (empty: its type's starting weapon),
# [param equipment_id] and [param pouch_id] (empty for none), upgraded when [param is_upgraded],
# and places it on [param tile]; its id, or empty when it didn't load.
func _place(
		session: CombatSession,
		type_id: String,
		side: CombatFact.CombatSide,
		seat: int,
		tile: Vector2i,
		equipment_id: String = "",
		pouch_id: String = "",
		weapon_id: String = "",
		is_upgraded: bool = false
) -> String:
	var unit_type: UnitTypeDefinition = _catalog.unit_type(type_id)
	if unit_type == null:
		return ""
	var ids: InstanceIdAllocator = session.ids
	var unit_id: String = (
			ids.next_unit_id(type_id) if side == PLAYER else ids.next_enemy_id(type_id)
	)
	var unit: UnitInstance = UnitInstance.new(unit_id, type_id)
	unit.is_upgraded = is_upgraded
	var items: Dictionary[String, ItemInstance] = {}
	var weapon: String = unit_type.starting_weapon_id if weapon_id.is_empty() else weapon_id
	unit.weapon_id = _add_item(items, ids, weapon)
	unit.equipment_id = _add_item(items, ids, equipment_id)
	unit.pouch_id = _add_item(items, ids, pouch_id)
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, unit, items, side, seat, ids)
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


# Seat 0's attacker_id attacks defender_id as its action, refreshed first (a test shortcut, never a
# rule); the exchange's facts.
func _attack(
		session: CombatSession, attacker_id: String, defender_id: String
) -> Array[CombatFact]:
	session.state.unit(attacker_id).has_acted = false
	session.submit(UnitTurnCommand.new(0, attacker_id, ATTACK, defender_id))
	var batch: CombatSession.FactBatch = session.resolve_next()
	if batch.is_rejected():
		_ok("attack %s on %s: legal" % [attacker_id, defender_id], false, batch.rejected_reason)
		var none: Array[CombatFact] = []
		return none
	return batch.facts


# The first hit on unit_id that reached Block or HP, as "hp <n> block <n>"; "hp 0 block 0" when
# armor took all of every hit.
static func _first_damage(facts: Array[CombatFact], unit_id: String) -> String:
	for fact: CombatFact in facts:
		if fact.kind == CombatFact.Kind.DAMAGE_TAKEN and fact.actor_id == unit_id:
			return "hp %d block %d" % [fact.hp_amount, fact.block_amount]
	return "hp 0 block 0"


# The HP unit_id lost to the first hit that reached Block or HP; 0 when none did.
static func _first_hp(facts: Array[CombatFact], unit_id: String) -> int:
	for fact: CombatFact in facts:
		if fact.kind == CombatFact.Kind.DAMAGE_TAKEN and fact.actor_id == unit_id:
			return fact.hp_amount
	return 0


# Whether object has a property named name.
static func _has_property(object: Object, name: String) -> bool:
	for property: Dictionary in object.get_property_list():
		if property["name"] == name:
			return true
	return false


# Every .tres under folder, at any depth.
static func _resource_paths(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var directory: DirAccess = DirAccess.open(folder)
	if directory == null:
		return found
	for file: String in directory.get_files():
		if file.ends_with(".tres"):
			found.append(folder.path_join(file))
	for child: String in directory.get_directories():
		found.append_array(_resource_paths(folder.path_join(child) + "/"))
	return found


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
