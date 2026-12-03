# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     client_label_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## A co-op client's battle labels for the net suite ([ClientMirror], BUG-089, BUG-090). A two-seat
## run's battle on the host, its first units given Equipment and Pouch items on ids the client's
## own battle setup mints for its enemies, one of them modified, mirrored by a [ClientMirror] fed
## through an unconnected relay's signals as the host's sync and batches reach it. Every id the
## battle UI names (each unit, its weapons or default, Equipment and Pouch, each rune) shows the
## host's name and icon on the client: after the snapshot, after three rounds of batches, after a
## resync's fresh snapshot and on a new mirror built mid-battle, as a rejoin's. A prefixed enemy
## (the first seed tried with one) shows its prefix, an enemy weapon its name; the host's labels
## don't change.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")
const Fixture = preload("res://tests/campaign/node_fixture.gd")

# The first seed tried: the cases compare names, never rolled numbers, and take the first seed
# from here whose battle has a prefixed enemy (a leader's elite prefix), within SEED_TRIES.
const FIRST_SEED: int = 0xBF35
const SEED_TRIES: int = 40
const SEAT_COUNT: int = 2

# Rounds of every seat's End Turn on every map, so the enemy phases resolve.
const ROUNDS: int = 3

# Ids burned at most while looking for one the client's setup mints for an item of its own.
const MAX_BURNED: int = 400

const EQUIPMENT_ID: String = "power_band"
const POUCH_ID: String = "boost_bread"
const MODIFIED_ID: String = "old_soldiers_band"
const MODIFICATION_ID: String = "infuse"

var _check: Callable

# The seed every run here is built on (_find_seed()).
var _run_seed: int = FIRST_SEED

# The client relay the host's batches go to while _forward() connects them.
var _client_relay: NetRelayScript = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param _root]: the suite's root, unused: nothing here enters the tree.
func _init(check: Callable, _root: Node) -> void:
	_check = check


## Runs every case.
func run() -> void:
	if not _find_seed():
		return
	var minted: InstanceIdAllocator = _client_setup_ids()
	if minted == null:
		return
	var host: CampaignSession = _host_run()
	if host == null:
		return
	var given: Dictionary[String, String] = _give_items(host, minted)
	var battle: CombatEncounter = null if given.is_empty() else _begin(host)
	if battle == null:
		_check.call("client labels: the host's battle begins", false)
		host.close()
		return
	var host_ids_before: String = JSON.stringify(host.ids.capture())
	var on_host: Dictionary[String, String] = _names(battle)
	var relay: NetRelayScript = NetRelayScript.new()
	var mirror: ClientMirror = ClientMirror.new(relay, host.rng.run_seed)
	var client: CombatEncounter = _sync(host, battle, relay, mirror)
	if client == null:
		_check.call("client labels: the mirror builds the battle from the snapshot", false)
		_end(host, [mirror], [relay])
		return
	_test_built(battle, client, given, minted, on_host)
	_check.call("client labels: the host's own labels are unchanged", (
			JSON.stringify(host.ids.capture()) == host_ids_before
			and _differences(on_host, _names(battle)).is_empty()
	))
	_test_rounds(battle, client, relay)
	client = _sync(host, battle, relay, mirror)
	_same_names("after a resync's fresh snapshot", battle, client)
	var rejoined_relay: NetRelayScript = NetRelayScript.new()
	var rejoined: ClientMirror = ClientMirror.new(rejoined_relay, host.rng.run_seed)
	_same_names("on a mirror built mid-battle, as a rejoin's", battle, _sync(
			host, battle, rejoined_relay, rejoined
	))
	_end(host, [mirror, rejoined], [relay, rejoined_relay])


# The battle as the mirror first built it: every id named as on the host; the given items, which
# the client's setup labelled otherwise, with the host's names and icons; a prefixed enemy and
# every enemy weapon named.
func _test_built(
		battle: CombatEncounter,
		client: CombatEncounter,
		given: Dictionary[String, String],
		minted: InstanceIdAllocator,
		on_host: Dictionary[String, String]
) -> void:
	var on_client: Dictionary[String, String] = _names(client)
	var differences: String = _differences(on_host, on_client)
	_check.call("client labels: every id the battle UI names reads as on the host", (
			differences.is_empty()
	), differences)
	var items: PackedStringArray = []
	var is_named: bool = given.size() == 3
	for item_id: String in given:
		var expected: String = _named(given[item_id])
		var client_text: String = on_client.get(item_id, "")
		is_named = is_named and client_text == expected and on_host.get(item_id, "") == expected
		items.append("%s (client's own setup: \"%s\") -> \"%s\"" % [
			item_id, minted.label_of(item_id), client_text,
		])
	_check.call(
			"client labels: Equipment and Pouch items on ids the client minted show the host's "
			+ "names and icons", is_named, "; ".join(items)
	)
	# ASSUMPTION: a modified item shows its definition's name on the host and the client alike,
	# with its icon: the host's allocator never takes the "Infused" name (P11 question 224).
	var modified: String = str(given.find_key(MODIFIED_ID))
	_check.call("client labels: a modified item shows the host's name (its definition's), icon", (
			on_client.get(modified, "") == _named(MODIFIED_ID)
	), on_client.get(modified, ""))
	_test_enemies(battle, client)


# Every prefixed enemy shows "<prefix> <class>" on both, at least one; every enemy weapon is named
# as its record, never by its id.
func _test_enemies(battle: CombatEncounter, client: CombatEncounter) -> void:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var prefixed: PackedStringArray = []
	var weapons: PackedStringArray = []
	var is_prefixed_right: bool = true
	var is_weapon_named: bool = true
	for map: CombatSession in battle.get_sessions():
		var mirrored: CombatSession = client.get_session(map.session_id)
		for enemy_id: String in map.state.units_of(CombatFact.CombatSide.ENEMY):
			var enemy: CombatUnitState = map.state.unit(enemy_id)
			var weapon_id: String = enemy.equipped_weapon_id
			if not weapon_id.is_empty():
				var shown_weapon: String = BattleText.name_of(mirrored, weapon_id)
				weapons.append("%s=%s" % [weapon_id, shown_weapon])
				is_weapon_named = (
						is_weapon_named
						and shown_weapon == map.state.weapon(weapon_id).label
						and shown_weapon != weapon_id
				)
			var prefix: UnitPrefixDefinition = catalog.unit_prefix(enemy.prefix_id)
			if prefix == null:
				continue
			var expected: String = "%s %s" % [
				prefix.display_name, catalog.enemy_class(enemy.unit_type).display_name,
			]
			var shown: String = BattleText.name_of(mirrored, enemy_id)
			prefixed.append("%s=%s" % [enemy_id, shown])
			is_prefixed_right = (
					is_prefixed_right and shown == expected
					and BattleText.name_of(map, enemy_id) == expected
			)
	_check.call("client labels: a prefixed host enemy shows its prefixed name", (
			not prefixed.is_empty() and is_prefixed_right
	), ", ".join(prefixed))
	_check.call("client labels: every enemy weapon is named", (
			not weapons.is_empty() and is_weapon_named
	), ", ".join(weapons))


# ROUNDS rounds of End Turn for every seat on every map, each batch forwarded to relay as the
# host's relay sends it: the mirror follows (equal state hashes) and names every id as the host.
func _test_rounds(battle: CombatEncounter, client: CombatEncounter, relay: NetRelayScript) -> void:
	_forward(battle, relay)
	for _round: int in ROUNDS:
		for map: CombatSession in battle.get_sessions():
			for seat: int in PhaseRunner.seats_with_units(map):
				battle.submit(EndTurnCommand.new(seat), map.session_id)
				battle.resolve_queued()
	_forward(battle, null)
	var hashes: PackedStringArray = []
	var is_alike: bool = true
	for map: CombatSession in battle.get_sessions():
		var mirrored: CombatSession = client.get_session(map.session_id)
		var is_map_alike: bool = (
				mirrored != null and mirrored.state_hash() == map.state_hash()
		)
		is_alike = is_alike and is_map_alike
		hashes.append("s%d %s" % [map.session_id, is_map_alike])
	_check.call("client labels: the mirror follows %d rounds of batches" % [ROUNDS], (
			is_alike
	), ", ".join(hashes))
	_same_names("after %d rounds of batches" % [ROUNDS], battle, client)


func _same_names(when: String, battle: CombatEncounter, client: CombatEncounter) -> void:
	if client == null:
		_check.call("client labels: %s, the mirror holds the battle" % [when], false)
		return
	var differences: String = _differences(_names(battle), _names(client))
	_check.call("client labels: %s, every id reads as on the host" % [when], (
			differences.is_empty()
	), differences)


# The labels a client's own battle setup mints for the host's battle with no items given: a run
# like the host's on the same seed, its battle resumed from its snapshot on a fresh session, as
# ClientMirror._build_battle resumes one, with no labelling after. Null, with a failed case, when
# a battle doesn't begin or rebuild.
func _client_setup_ids() -> InstanceIdAllocator:
	var probe: CampaignSession = _host_run()
	var battle: CombatEncounter = null if probe == null else _begin(probe)
	if battle == null:
		_check.call("client labels: the probe battle begins", false)
		if probe != null:
			probe.close()
		return null
	var saved: Dictionary = _through_json(battle.snapshot())
	var plain: CampaignSession = CampaignSession.new(
			CampaignData.Mode.MULTIPLAYER, probe.rng.run_seed, probe.seats
	)
	plain.is_mirror = true
	var load_snapshot: Callable = func(rebuilt: CombatEncounter) -> Error:
		return rebuilt.load_snapshot(saved)
	var rebuilt: CombatEncounter = plain.resume_battle(
			probe.run.battle_request(CombatMapPools.load_default(), EffectCatalog.index()),
			load_snapshot
	)
	var minted: InstanceIdAllocator = plain.ids
	probe.close()
	plain.close()
	if rebuilt == null:
		_check.call("client labels: the probe battle rebuilds on a fresh session", false)
		return null
	return minted


# Sets _run_seed to the first seed from FIRST_SEED whose battle has a prefixed enemy. False, with
# a failed case, when none of SEED_TRIES has.
func _find_seed() -> bool:
	for offset: int in SEED_TRIES:
		_run_seed = FIRST_SEED + offset
		var probe: CampaignSession = _host_run()
		var battle: CombatEncounter = null if probe == null else _begin(probe)
		var is_found: bool = false
		var maps: Array[CombatSession] = []
		if battle != null:
			maps = battle.get_sessions()
		for map: CombatSession in maps:
			for enemy_id: String in map.state.units_of(CombatFact.CombatSide.ENEMY):
				is_found = is_found or not map.state.unit(enemy_id).prefix_id.is_empty()
		if probe != null:
			probe.close()
		if is_found:
			return true
	_check.call("client labels: a seed whose battle has a prefixed enemy", false, (
			"%d seeds from %d" % [SEED_TRIES, FIRST_SEED]
	))
	return false


# A SEAT_COUNT-seat run on _run_seed inside its first Standard combat node; null, with a failed
# case, when the map has none.
func _host_run() -> CampaignSession:
	var made: CampaignSession = Fixture.session(_run_seed, SEAT_COUNT)
	if not Fixture.enter(made.run, CampaignGraph.NodeType.STANDARD):
		_check.call("client labels: the run has a Standard combat node", false)
		made.close()
		return null
	return made


# Gives seat 0's first unit EQUIPMENT_ID and POUCH_ID, and seat 1's MODIFIED_ID modified by
# MODIFICATION_ID, each minted by its name, as the run's items are, on an id the client's own
# setup (minted) labels otherwise. The given items' content ids by instance id; empty when one
# can't be given.
func _give_items(
		host: CampaignSession, minted: InstanceIdAllocator
) -> Dictionary[String, String]:
	var given: Dictionary[String, String] = {}
	var first: SeatRun = host.run.seat_run(0)
	var second: SeatRun = host.run.seat_run(1)
	if first.army.is_empty() or second.army.is_empty():
		_check.call("client labels: each seat has a unit", false)
		return given
	var plan: Array[Array] = [
		[first, EQUIPMENT_ID, false], [first, POUCH_ID, true], [second, MODIFIED_ID, false],
	]
	for entry: Array in plan:
		var seat_run: SeatRun = entry[0]
		var definition_id: String = entry[1]
		var is_pouch: bool = entry[2]
		var item_id: String = _mint_clashing(host.ids, minted, _definition_name(definition_id))
		if item_id.is_empty():
			given.clear()
			return given
		var item: ItemInstance = ItemInstance.new(item_id, definition_id)
		if definition_id == MODIFIED_ID:
			item.granted_effect_ids.append(MODIFICATION_ID)
		seat_run.items[item_id] = item
		if is_pouch:
			seat_run.army[0].pouch_id = item_id
		else:
			seat_run.army[0].equipment_id = item_id
		given[item_id] = definition_id
	return given


# A new item id from ids labelled label, on an id minted labels otherwise: ids are burned until
# the next one is such. Empty, with a failed case, after MAX_BURNED.
func _mint_clashing(
		ids: InstanceIdAllocator, minted: InstanceIdAllocator, label: String
) -> String:
	for _burned: int in MAX_BURNED:
		var ahead: InstanceIdAllocator = InstanceIdAllocator.new()
		ahead.restore(ids.capture())
		var next_id: String = ahead.next_item_id()
		var theirs: String = minted.label_of(next_id)
		if not theirs.is_empty() and theirs != label:
			return ids.next_item_id(label)
		ids.next_effect_id()
	_check.call("client labels: an item id the client's setup labels otherwise", false, label)
	return ""


# Begins the battle of host's node from its run, every opening swap window off.
func _begin(host: CampaignSession) -> CombatEncounter:
	var request: CampaignSession.BattleRequest = host.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		return null
	for seat: int in host.seats:
		request.opening_swap[seat] = false
	return host.begin_battle(request)


# Sends mirror, through relay, the host's run and a fresh snapshot of battle as the host answers
# a request for state on the battle screen. The mirror's battle, or null.
func _sync(
		host: CampaignSession,
		battle: CombatEncounter,
		relay: NetRelayScript,
		mirror: ClientMirror
) -> CombatEncounter:
	var host_relay: NetRelayScript = NetRelayScript.new()
	host_relay._follow(host)
	var run_capture: Dictionary = host_relay._capture_run()
	host_relay._follow(null)
	host_relay.free()
	relay.sync_received.emit(
			run_capture, _through_json(battle.snapshot()), [], SceneRouter.Screen.GAMEPLAY
	)
	return null if mirror.session == null else mirror.session.encounter


# Sends battle's batches to relay as the host's relay does, or stops on null.
func _forward(battle: CombatEncounter, relay: NetRelayScript) -> void:
	var maps: Array[CombatSession] = battle.get_sessions()
	if relay == null:
		battle.batch_resolved.disconnect(_on_host_encounter_batch_resolved)
		for map: CombatSession in maps:
			map.batch_resolved.disconnect(_on_host_map_batch_resolved)
		_client_relay = null
		return
	_client_relay = relay
	battle.batch_resolved.connect(_on_host_encounter_batch_resolved)
	for map: CombatSession in maps:
		map.batch_resolved.connect(_on_host_map_batch_resolved)


# Every id the battle UI names on battle's maps, as "name [icon path]" by id: each living unit,
# its Weapon, stowed weapon, Equipment and Pouch item, and every seat's runes.
func _names(battle: CombatEncounter) -> Dictionary[String, String]:
	var shown: Dictionary[String, String] = {}
	for map: CombatSession in battle.get_sessions():
		var named: PackedStringArray = []
		for unit_id: String in map.state.unit_ids():
			var unit: CombatUnitState = map.state.unit(unit_id)
			for id: String in [
				unit_id, unit.equipped_weapon_id, unit.stowed_weapon_id, unit.equipment_id,
				unit.pouch_item_id,
			]:
				named.append(id)
		for seat: int in map.state.rune_slots:
			named.append_array(map.state.rune_slots[seat])
		for id: String in named:
			if id.is_empty():
				continue
			var icon: Texture2D = BattleText.item_icon(map, id)
			shown[id] = "%s [%s]" % [
				BattleText.name_of(map, id), "-" if icon == null else icon.resource_path,
			]
	return shown


func _end(
		host: CampaignSession, mirrors: Array[ClientMirror], relays: Array[NetRelayScript]
) -> void:
	for mirror: ClientMirror in mirrors:
		mirror.close()
	for relay: NetRelayScript in relays:
		relay.free()
	host.close()


func _on_host_encounter_batch_resolved(batch: CombatSession.FactBatch) -> void:
	_client_relay.encounter_batch_received.emit(batch.to_wire())


func _on_host_map_batch_resolved(batch: CombatSession.FactBatch) -> void:
	_client_relay.combat_batch_received.emit(batch.to_wire())


# How _names() shows the catalog item definition_id: its name and icon.
static func _named(definition_id: String) -> String:
	var item: ItemDefinition = EffectCatalog.index().item(definition_id)
	if item == null:
		return definition_id
	return "%s [%s]" % [item.display_name, "-" if item.icon == null else item.icon.resource_path]


static func _definition_name(definition_id: String) -> String:
	var item: ItemDefinition = EffectCatalog.index().item(definition_id)
	return definition_id if item == null else item.display_name


# Each id whose text differs between expected (the host's) and actual (the client's), or that
# only one names; empty when they agree.
static func _differences(
		expected: Dictionary[String, String], actual: Dictionary[String, String]
) -> String:
	var lines: PackedStringArray = []
	for id: String in expected:
		var theirs: String = actual.get(id, "(none)")
		if theirs != expected[id]:
			lines.append("%s: host \"%s\", client \"%s\"" % [id, expected[id], theirs])
	for id: String in actual:
		if not expected.has(id):
			lines.append("%s: client only, \"%s\"" % [id, actual[id]])
	return "; ".join(lines)


# value after a trip through JSON, as a save gives it.
static func _through_json(value: Dictionary) -> Dictionary:
	var parsed: Variant = JSON.parse_string(JSON.stringify(value))
	var back: Dictionary = parsed if parsed is Dictionary else {}
	return back
