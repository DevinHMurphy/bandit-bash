# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     keg_save_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## Saved keg tier cases (RF-065, P04 question 37): an authored tier 3 keg saved and loaded as 3,
## kept when its map spot is re-authored after the save, through a snapshot and through the
## combat save sections on a resume; a thrown keg saved as 2, a mirror's copy included; a version 2
## entities save with no tier deriving as before, also on a resume that matches a battle never
## saved; a saved tier out of 1 to 3 clamped, and a malformed one refused; a co-op snapshot round
## trip keeping every tier and the host's hash; and objects that aren't kegs carrying no tier.[br]
## In the sessions suite, which runs from the first frame, for the save fixture it shares with
## [code]tests/sessions/map_save_cases.gd[/code].

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "sessions"

# Preloaded scripts used as types (gdscript.md, Naming): fixtures of other case files.
const ObjectCases = preload("res://tests/map/object_cases.gd")
const MapSaveCases = preload("res://tests/sessions/map_save_cases.gd")
const BossCases = preload("res://tests/enemies/boss_cases.gd")
const WireCases = preload("res://tests/sessions/wire_cases.gd")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const KEG: MapLayout.ObjectKind = MapLayout.ObjectKind.POWDER_KEG
const DEBRIS: MapLayout.ObjectKind = MapLayout.ObjectKind.WOODEN_DEBRIS
const DOOR: MapLayout.ObjectKind = MapLayout.ObjectKind.DOOR
const CHEST: MapLayout.ObjectKind = MapLayout.ObjectKind.CHEST

const PLAIN_ROWS: Array[String] = [
	"plain plain plain plain plain plain",
	"plain plain plain plain plain plain",
	"plain plain plain plain plain plain",
	"plain plain plain plain plain plain",
]

# HP for a unit that takes a tier 3 splash whole: a damage fact's amount stops at the HP left.
const TOUGH_HP: int = 40

# The fields every captured map object carries; a keg adds "keg_tier".
const OBJECT_FIELDS: Array[String] = [
	"container_index", "fuse", "group_id", "id", "index", "is_destroyed", "is_lit", "is_open",
	"is_thrown", "is_used", "kind", "pair_id", "tile",
]

var _check: Callable


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_test_authored_tier_survives_relayout()
	_test_resume_keeps_saved_tier()
	_test_thrown_keg_saves_tier_2()
	_test_version_2_save_derives()
	_test_saved_tier_clamped()
	_test_coop_snapshot_round_trip()
	_test_non_keg_objects_unchanged()


# A tier 3 keg's snapshot entry holds 3. Its spot is then re-authored to tier 1: a battle loaded
# from the snapshot still has a tier 3 keg that splashes 30, though the map now derives 1.
func _test_authored_tier_survives_relayout() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[Vector2i(2, 1), KEG, -1, -1, 3],
	])
	_add_tough(world, "p1", Vector2i(2, 2))
	world.open()
	var saved: Dictionary = WireCases.Kit.through_json(world.session.snapshot()) as Dictionary
	var entry: Dictionary = _entry_of(saved["map"]["entities"] as Dictionary, "object:0")
	_ok("relayout: a tier 3 keg saves its tier", (
			WireCases.Kit.as_int(entry.get("keg_tier", -1)) == 3
	), JSON.stringify(entry))

	world.session.layout.object_spot(0).keg_tier = 1
	var loaded: CombatSession = _fresh_session(world.session.layout)
	var err: Error = loaded.load_snapshot(saved)
	var keg: MapState.ObjectState = loaded.state.map.object("object:0")
	var unset: MapState.ObjectState = null if keg == null else keg.copy()
	if unset != null:
		unset.keg_tier = 0
	_ok("relayout: the loaded keg stays tier 3 after its spot becomes tier 1", (
			err == OK
			and keg != null
			and MapObjects.keg_tier_of(loaded.state, "object:0") == 3
			and MapObjects.keg_tier(loaded.state, unset) == 1
	), error_string(err))
	var start: int = loaded.engine.fact_log.size()
	_erode_in(loaded.engine, loaded.state, "object:0")
	_same("relayout: it still splashes 30", _splashes(loaded.engine, start), "p1<object:0 30")


# Through the combat save sections and a resume: the outpost's kegs, plain tiles at tier 1, save
# as 1; with tier 3 written in their saved entries (as a map authored at 3 and re-laid at 1 since
# would hold), the resumed battle's kegs are tier 3.
func _test_resume_keeps_saved_tier() -> void:
	var host: MapSaveCases.Outpost = MapSaveCases.Outpost.new()
	var saved: Dictionary = host.save()
	var keg_ids: Array[String] = []
	for tile: Vector2i in MapSaveCases.Outpost.KEGS:
		keg_ids.append(host.object_at(tile))
	keg_ids.sort()
	var written: PackedStringArray = []
	for placed: Dictionary in _saved_objects(saved):
		if keg_ids.has(placed["id"]):
			written.append("%s:%d" % [placed["id"], WireCases.Kit.as_int(placed["keg_tier"])])
			placed["keg_tier"] = 3
	_same("resume: each authored keg saves tier 1", ", ".join(written), ", ".join(
			PackedStringArray(keg_ids.map(func(keg_id: String) -> String: return keg_id + ":1"))
	))
	var resumed: MapSaveCases.Outpost = MapSaveCases.Outpost.new(saved)
	var tiers: PackedStringArray = []
	for keg_id: String in keg_ids:
		tiers.append(str(MapObjects.keg_tier_of(resumed.session.state, keg_id)))
	_same("resume: the saved tier 3 wins over the map's tier 1", (
		"%s; %s" % [error_string(resumed.load_error), ", ".join(tiers)]
	), "%s; 3, 3, 3" % [error_string(OK)])


# The Powder Baron's keg saves as tier 2 and resumes at 2; a mirror's copy, made from its
# landing, holds 2 too.
func _test_thrown_keg_saves_tier_2() -> void:
	var host: MapSaveCases.Outpost = MapSaveCases.Outpost.new()
	var tile: Vector2i = _landing_tile(host.session.state, host.session.layout)
	host.act(BossCases.ThrowFixture.new(tile))
	var keg_id: String = host.session.state.occupant_at(tile)
	var saved: Dictionary = host.save()
	var tier: int = -1
	for placed: Dictionary in _saved_objects(saved):
		if placed["id"] == keg_id:
			tier = WireCases.Kit.as_int(placed.get("keg_tier", -1))
	var resumed: MapSaveCases.Outpost = MapSaveCases.Outpost.new(saved)
	var landed: MapState.ObjectState = MapObjects.thrown_keg(keg_id, 1000, tile)
	_ok("thrown: the Baron's keg saves as tier 2 and resumes at 2", (
			not keg_id.is_empty()
			and tier == MapObjects.THROWN_KEG_TIER
			and resumed.load_error == OK
			and MapObjects.keg_tier_of(resumed.session.state, keg_id) == 2
			and landed.keg_tier == 2
	), "%s saved %d, %s" % [keg_id, tier, error_string(resumed.load_error)])


# A version 2 entities save has no "keg_tier": its migration changes nothing, the resumed kegs
# take the map's tier 1, and the battle hashes as one never saved, then saves the tier. A snapshot
# without the key, loaded as a mirror does, derives a tier 3 keg's tier from its spot.
func _test_version_2_save_derives() -> void:
	var host: MapSaveCases.Outpost = MapSaveCases.Outpost.new()
	var saved: Dictionary = host.save()
	var old_entry: Dictionary = saved["entities"]
	old_entry["version"] = 2
	var stripped: int = 0
	for placed: Dictionary in _saved_objects(saved):
		if placed.has("keg_tier"):
			placed.erase("keg_tier")
			stripped += 1
	var before: String = JSON.stringify(old_entry["data"])
	var section: CombatMapSection = CombatMapSection.new()
	var migrated_data: Dictionary = (old_entry["data"] as Dictionary).duplicate(true)
	var migrate_err: Error = section.entities.migrate(migrated_data, 2)
	_ok("version 2: the migration changes nothing", (
			migrate_err == OK and JSON.stringify(migrated_data) == before
	), error_string(migrate_err))
	var resumed: MapSaveCases.Outpost = MapSaveCases.Outpost.new(saved)
	var unsaved: MapSaveCases.Outpost = MapSaveCases.Outpost.new()
	var keg_id: String = resumed.object_at(MapSaveCases.Outpost.KEGS[0])
	var resaved_tier: int = -1
	for placed: Dictionary in _saved_objects(resumed.save()):
		if placed["id"] == keg_id:
			resaved_tier = WireCases.Kit.as_int(placed.get("keg_tier", -1))
	_ok("version 2: a save with no tier resumes at the map's tier, as a battle never saved", (
			stripped == MapSaveCases.Outpost.KEGS.size()
			and resumed.load_error == OK
			and MapObjects.keg_tier_of(resumed.session.state, keg_id) == 1
			and resumed.session.state_hash() == unsaved.session.state_hash()
			and resaved_tier == 1
	), "%d stripped, %s, resaved %d" % [
		stripped, error_string(resumed.load_error), resaved_tier,
	])

	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[Vector2i(2, 1), KEG, -1, -1, 3],
	])
	world.open()
	var snapshot: Dictionary = WireCases.Kit.through_json(world.session.snapshot()) as Dictionary
	_entry_of(snapshot["map"]["entities"] as Dictionary, "object:0").erase("keg_tier")
	var loaded: CombatSession = _fresh_session(world.session.layout)
	var err: Error = loaded.load_snapshot(snapshot)
	var keg: MapState.ObjectState = loaded.state.map.object("object:0")
	_ok("version 2: a snapshot keg with no tier holds none and derives 3 from its spot", (
			err == OK
			and keg != null
			and keg.keg_tier == 0
			and MapObjects.keg_tier_of(loaded.state, "object:0") == 3
	), error_string(err))


# A saved tier above 3 loads as 3, and 0 or below as 1, as the rules clamp a map's; a tier that
# isn't a whole number makes the object malformed, refusing the map.
func _test_saved_tier_clamped() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[Vector2i(2, 1), KEG, -1, -1, 2],
	])
	world.open()
	var loaded: PackedStringArray = []
	for saved_tier: Variant in [7, 4.0, 0, -2, 1, 3]:
		var data: Dictionary = WireCases.Kit.through_json(world.state().map.capture()) as Dictionary
		_entry_of(data["entities"] as Dictionary, "object:0")["keg_tier"] = saved_tier
		var map: MapState = MapState.new()
		var err: Error = map.restore(data)
		var keg: MapState.ObjectState = map.object("object:0")
		var held: String = "-" if err != OK or keg == null else str(keg.keg_tier)
		loaded.append("%s:%s" % [saved_tier, held])
	_same("clamp: a saved tier out of 1 to 3 loads clamped", ", ".join(loaded), (
		"7:3, 4.0:3, 0:1, -2:1, 1:1, 3:3"
	))
	var refused: PackedStringArray = []
	for saved_tier: Variant in ["3", 2.5, null]:
		var data: Dictionary = WireCases.Kit.through_json(world.state().map.capture()) as Dictionary
		_entry_of(data["entities"] as Dictionary, "object:0")["keg_tier"] = saved_tier
		refused.append(error_string(MapState.new().restore(data)))
	_same("clamp: a tier that isn't a whole number is malformed", ", ".join(refused), ", ".join([
		error_string(ERR_INVALID_DATA), error_string(ERR_INVALID_DATA),
		error_string(ERR_INVALID_DATA),
	]))


# A host with kegs of tiers 1, 2 and 3 and a thrown one sends its snapshot through JSON, as a
# rejoin message carries it: the mirror holds every tier, hashes as the host, and a sandbox copy
# keeps them.
func _test_coop_snapshot_round_trip() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[Vector2i(0, 0), KEG, -1, -1, 1],
		[Vector2i(2, 0), KEG, -1, -1, 2],
		[Vector2i(4, 0), KEG, -1, -1, 3],
	])
	world.add_unit("e1", ENEMY, Vector2i(5, 3))
	_add_tough(world, "p1", Vector2i(0, 3))
	world.open()
	var thrown_id: String = MapObjects.throw_keg(world.session, Vector2i(2, 2), "e1")
	var message: Dictionary = WireCases.Kit.through_json(world.session.snapshot()) as Dictionary
	var mirror: CombatSession = _fresh_session(world.session.layout)
	var err: Error = mirror.load_snapshot(message)
	var sandbox: MapState = mirror.state.map.copy()
	var tiers: PackedStringArray = []
	for object_id: String in ["object:0", "object:1", "object:2", thrown_id]:
		var held: MapState.ObjectState = mirror.state.map.object(object_id)
		var copied: MapState.ObjectState = sandbox.object(object_id)
		tiers.append("%d/%d/%d" % [
			MapObjects.keg_tier_of(mirror.state, object_id),
			-1 if held == null else held.keg_tier,
			-1 if copied == null else copied.keg_tier,
		])
	_same("co-op: a snapshot round trip keeps every tier, in the state and its copy", (
		"%s; %s" % [error_string(err), ", ".join(tiers)]
	), "%s; 1/1/1, 2/2/2, 3/3/3, 2/2/2" % [error_string(OK)])
	_ok("co-op: the mirror hashes as the host", (
			mirror.state_hash() == world.session.state_hash()
	))


# Debris, a door and a chest capture the fields they did before tiers, hold tier 0 and read as no
# keg, and come back from JSON with the same text; a tier written on one is dropped.
func _test_non_keg_objects_unchanged() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[Vector2i(0, 0), DEBRIS],
		[Vector2i(2, 0), DOOR],
		[Vector2i(4, 0), CHEST],
	])
	world.open()
	var captured: Dictionary = world.state().map.capture()
	var mismatched: PackedStringArray = []
	for entry: Variant in (captured["entities"] as Dictionary)["objects"]:
		var fields: Array[String] = []
		fields.assign((entry as Dictionary).keys())
		fields.sort()
		var object_id: String = (entry as Dictionary)["id"]
		if (
				fields != OBJECT_FIELDS
				or world.state().map.object(object_id).keg_tier != 0
				or MapObjects.keg_tier_of(world.state(), object_id) != 0
		):
			mismatched.append(object_id)
	var text: String = JSON.stringify(captured)
	var back: MapState = MapState.new()
	var err: Error = back.restore(WireCases.Kit.through_json(captured) as Dictionary)
	_ok("non-kegs: no tier field, tier 0, the same text after a round trip", (
			mismatched.is_empty() and err == OK and JSON.stringify(back.capture()) == text
	), "%s; %s" % [", ".join(mismatched), error_string(err)])

	var tagged: Dictionary = WireCases.Kit.through_json(captured) as Dictionary
	_entry_of(tagged["entities"] as Dictionary, "object:0")["keg_tier"] = 3
	var dropped: MapState = MapState.new()
	var dropped_err: Error = dropped.restore(tagged)
	_ok("non-kegs: a tier saved on debris is dropped", (
			dropped_err == OK
			and dropped.object("object:0").keg_tier == 0
			and JSON.stringify(dropped.capture()) == text
	), error_string(dropped_err))


# Places a unit with TOUGH_HP, so a splash's fact shows its whole amount.
func _add_tough(world: ObjectCases.ObjectWorld, unit_id: String, tile: Vector2i) -> void:
	var no_tags: Array[String] = []
	world.add_unit(
			unit_id, PLAYER, tile, "", no_tags, CombatGrid.MovementType.DEFAULT, "", TOUGH_HP
	)


# The darkness erodes object_id in one step, setting off a keg.
func _erode_in(engine: EffectEngine, state: CombatState, object_id: String) -> void:
	engine.begin_step()
	MapObjects.erode(engine, state, object_id)
	engine.drain()


# Every damage taken from start on, as "<taker><<source> <amount>", in log order.
func _splashes(engine: EffectEngine, start: int) -> String:
	var dealt: PackedStringArray = []
	var facts: Array[CombatFact] = engine.fact_log
	for index: int in range(start, facts.size()):
		var fact: CombatFact = facts[index]
		if fact.kind == CombatFact.Kind.DAMAGE_TAKEN:
			dealt.append("%s<%s %d" % [fact.actor_id, fact.target_id, fact.amount])
	return ", ".join(dealt)


# The object entry with object_id in an entities part; an empty one when there is none.
func _entry_of(entities: Dictionary, object_id: String) -> Dictionary:
	# Untyped: the part came through JSON.
	for entry: Variant in entities.get("objects", []):
		if entry is Dictionary and (entry as Dictionary).get("id", "") == object_id:
			return entry
	return {}


# Every saved object entry of a save's entities section, across its maps, to read or edit.
func _saved_objects(saved: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var data: Dictionary = (saved["entities"] as Dictionary)["data"]
	# Untyped: the sections came through JSON.
	for map: Variant in data["sessions"]:
		for placed: Variant in (map as Dictionary)["objects"]:
			found.append(placed as Dictionary)
	return found


# The first tile on the map a thrown keg may land on; NO_TILE when there is none.
func _landing_tile(state: CombatState, layout: MapLayout) -> Vector2i:
	var rect: Rect2i = layout.get_rect()
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if MapObjects.can_land(state, Vector2i(x, y)):
				return Vector2i(x, y)
	return CombatFact.NO_TILE


# A session on layout with nothing placed, as a mirror or a resumed battle loads a snapshot into.
func _fresh_session(layout: MapLayout) -> CombatSession:
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), ForcedRolls.new(),
			InstanceIdAllocator.new()
	)


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
