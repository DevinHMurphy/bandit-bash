# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_pick_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 2, 2026
# ==============================================================================

extends "res://tests/sessions/sessions_case_base.gd"
## A seat's commander pick through the real [code]SaveService[/code] and
## [code]CampaignService[/code], for tests/sessions/run_all.gd: a new solo run as each commander
## builds its army and Commander Heirloom and saves the pick in its first save; a crash between
## that save and the run sections rebuilds the same commander; a schema 1 campaign migrates with an
## empty pick and rebuilds the default army; an unlisted pick (the Drengr's included), or more
## picks than players, is refused before anything is written; the host builds a co-op run with two
## different picks, two equal picks and a missing one; the Berserker's Blood Mead heals its hurt
## units 9 HP after a won node battle, capped at max HP, and the healed HP is what Continue loads;
## a run saved with the Drengr, now unlisted, resumes and begins a battle.
## Skipped without a test user folder.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "sessions"

# The campaign suite's run_text(), which turns a run into comparable text.
const RunStateCases = preload("res://tests/campaign/run_state_cases.gd")
# The net suite's base, for its logger that keeps engine errors.
const NetCaseBase = preload("res://tests/net/net_case_base.gd")
# Turns a fresh army's three units into the Drengr's Hakkapel, Archer and Battle Medic.
const M1Army = preload("res://tests/m1_army.gd")

const FACTION_ID: String = "mercenary"
const SERJEANT: String = "serjeant"
const IRON_VIPER: String = "iron_viper"
const BERSERKER: String = "berserker"
const COMMANDERS: PackedStringArray = [SERJEANT, IRON_VIPER, BERSERKER]
# Unlisted since the Serjeant took its place, kept in the catalog so its saved runs resume.
const DRENGR: String = "drengr"
const DRENGR_WEAPON: String = "simple_sword"
const IRON_HEART: String = "iron_heart"
# A unit type the faction doesn't list as a commander.
const NOT_A_COMMANDER: String = "archer"
const BLOOD_MEAD: String = "blood_mead"
const MEAD_HEAL: int = 9

const RUN_KEYS: PackedStringArray = ["campaign_map", "run_flow"]
const SEAT_KEYS: PackedStringArray = ["roster", "heirlooms", "runes", "economy"]
const PICK_KEY: String = "commander_type_id"

# The co-op cases' Steam ids are this plus the seat.
const FIRST_STEAM_ID: int = 76561198000000001

# A unit's HP in battle when it should gain the whole heal, and how far below max HP the capped
# unit ends it: less than the heal.
const LOW_HP: int = 1
const SHORT_BY: int = 3


func run() -> void:
	_run(_test_each_commander)
	_run(_test_crash_rebuilds_commander)
	_run(_test_v1_migrates)
	_run(_test_unlisted_refused)
	_run(_test_coop_picks)
	_run(_test_blood_mead)
	_run(_test_drengr_run_resumes)


# A new solo run as each commander: its army in order (the commander, then its starting units), its
# Commander Heirloom, the faction's gold, and the pick in the save.
func _test_each_commander() -> bool:
	if _skipped("commander pick each commander"):
		return true
	var saves: Node = root.get_node(^"SaveService")
	var service: Node = root.get_node(^"CampaignService")
	for type_id: String in COMMANDERS:
		_open_fresh(saves)
		var started: Error = saves.call(&"start_new_solo_run", RUN_SEED, type_id)
		var session: CampaignSession = service.get(&"session")
		var seat_run: SeatRun = null
		if started == OK and session != null and session.run != null:
			seat_run = session.run.seat_run(0)
		var saved: CampaignData = _read_campaign(saves)
		_check("commander pick: a new solo run as %s builds its army and heirloom" % [type_id], (
				seat_run != null
				and _army_types(seat_run) == _expected_army(type_id)
				and seat_run.unit(seat_run.commander_id).unit_type_id == type_id
				and seat_run.heirloom_ids() == PackedStringArray([_heirloom_of(type_id)])
				and seat_run.gold == _faction().starting_gold
		), "%s: %s, heirlooms %s" % [
			error_string(started),
			"no run" if seat_run == null else str(_army_types(seat_run)),
			"-" if seat_run == null else str(seat_run.heirloom_ids()),
		])
		_check("commander pick: a solo run as %s saves the pick at schema 2" % [type_id], (
				saved.players.size() == 1
				and saved.players[0].commander_type_id == type_id
				and CampaignData.SCHEMA_VERSION == 2
		), "%s" % ["-" if saved.players.is_empty() else saved.players[0].commander_type_id])
		_finish(saves)
	_open_fresh(saves)
	saves.call(&"start_new_solo_run", RUN_SEED)
	var default_run: CampaignSession = service.get(&"session")
	_check("commander pick: no pick saves an empty one and builds the Serjeant's army", (
			default_run != null and default_run.run != null
			and _army_types(default_run.run.seat_run(0)) == _expected_army(SERJEANT)
			and _read_campaign(saves).players[0].commander_type_id.is_empty()
	))
	_finish(saves)
	return true


# A crash between the first save (the pick, no run) and the second (the run sections): Continue
# builds the run again from the seed and the saved pick, the same commander and the same run.
func _test_crash_rebuilds_commander() -> bool:
	if _skipped("commander pick crash rebuild"):
		return true
	var saves: Node = root.get_node(^"SaveService")
	var service: Node = root.get_node(^"CampaignService")
	_open_fresh(saves)
	saves.call(&"start_new_solo_run", RUN_SEED, BERSERKER)
	var first: CampaignSession = service.get(&"session")
	var built: String = RunStateCases.run_text(first.run)
	saves.call(&"close_save_file")

	var path: String = _campaign_path(saves, CampaignData.Mode.SOLO)
	var envelope: Dictionary = SaveFile.read(path).envelope
	_strip_run(envelope)
	var rewritten: Error = SaveFile.write(path, envelope)

	saves.call(&"open_save_file", 1)
	saves.call(&"continue_solo_run")
	var continued: CampaignSession = service.get(&"session")
	var seat_run: SeatRun = null if continued.run == null else continued.run.seat_run(0)
	_check("commander pick: a crash before the run sections rebuilds the same commander", (
			rewritten == OK
			and seat_run != null
			and _army_types(seat_run) == _expected_army(BERSERKER)
			and RunStateCases.run_text(continued.run) == built
	), error_string(rewritten))
	_finish(saves)
	return true


# A campaign written at schema 1 (no picks) loads at schema 2 with an empty pick; with its run
# sections gone it rebuilds the default army, the faction's first commander's (the Serjeant's);
# written back, it is at schema 2 with the key.
func _test_v1_migrates() -> bool:
	if _skipped("commander pick v1 migration"):
		return true
	var saves: Node = root.get_node(^"SaveService")
	var service: Node = root.get_node(^"CampaignService")
	_open_fresh(saves)
	saves.call(&"start_new_solo_run", RUN_SEED, IRON_VIPER)
	saves.call(&"close_save_file")

	var path: String = _campaign_path(saves, CampaignData.Mode.SOLO)
	var envelope: Dictionary = SaveFile.read(path).envelope
	envelope[SaveFile.KEY_SCHEMA_VERSION] = 1
	for player: Variant in envelope[SaveFile.KEY_CORE]["players"] as Array:
		(player as Dictionary).erase(PICK_KEY)
	_strip_run(envelope)
	var rewritten: Error = SaveFile.write(path, envelope)

	var old: CampaignData = CampaignData.new()
	var loaded: Error = old.load_envelope(SaveFile.read(path).envelope)
	var written: Dictionary = old.to_envelope()
	var written_version: int = written[SaveFile.KEY_SCHEMA_VERSION]
	var written_entry: Dictionary = written[SaveFile.KEY_CORE]["players"][0]
	var written_pick: String = str(written_entry.get(PICK_KEY, "(missing)"))
	_check("commander pick: a schema 1 campaign migrates with an empty pick", (
			rewritten == OK
			and loaded == OK
			and old.players.size() == 1
			and old.players[0].commander_type_id.is_empty()
			and written_version == CampaignData.SCHEMA_VERSION
			and written_pick.is_empty()
	), "%s, %s; written at %d with pick %s" % [
		error_string(rewritten), error_string(loaded), written_version, written_pick,
	])

	saves.call(&"open_save_file", 1)
	var continued_err: Error = saves.call(&"continue_solo_run")
	var continued: CampaignSession = service.get(&"session")
	var seat_run: SeatRun = null
	if continued != null and continued.run != null:
		seat_run = continued.run.seat_run(0)
	var saved: CampaignData = _read_campaign(saves)
	_check("commander pick: a migrated schema 1 save rebuilds the default army", (
			continued_err == OK
			and seat_run != null
			and _army_types(seat_run) == _expected_army(SERJEANT)
			and seat_run.heirloom_ids() == PackedStringArray([_heirloom_of(SERJEANT)])
			and saved.players.size() == 1
			and saved.players[0].commander_type_id.is_empty()
	), "%s: %s" % [
		error_string(continued_err), "no run" if seat_run == null else str(_army_types(seat_run)),
	])
	_finish(saves)
	return true


# A pick the faction doesn't list, solo or for any co-op seat (the Drengr, unlisted, among them),
# and more picks than players, are refused with an error before anything is written: no campaign,
# no file.
func _test_unlisted_refused() -> bool:
	if _skipped("commander pick unlisted"):
		return true
	var saves: Node = root.get_node(^"SaveService")
	var service: Node = root.get_node(^"CampaignService")
	_open_fresh(saves)
	var catcher: NetCaseBase.ErrorCatcher = NetCaseBase.ErrorCatcher.new()
	OS.add_logger(catcher)
	var solo: Error = saves.call(&"start_new_solo_run", RUN_SEED, NOT_A_COMMANDER)
	var steam_ids: PackedInt64Array = [FIRST_STEAM_ID, FIRST_STEAM_ID + 1]
	var coop: Error = saves.call(
			&"start_new_multiplayer_run", steam_ids, PackedStringArray([DRENGR, "nobody"])
	)
	var extra: Error = saves.call(
			&"start_new_multiplayer_run", steam_ids,
			PackedStringArray([SERJEANT, SERJEANT, SERJEANT])
	)
	OS.remove_logger(catcher)
	var reported: int = 0
	for line: String in catcher.get_errors():
		if line.contains("lists no commander") or line.contains("commander picks for"):
			reported += 1
	var has_campaign: bool = saves.get(&"campaign") != null or service.get(&"session") != null
	var has_solo: bool = saves.call(&"has_solo_campaign")
	var has_multi: bool = saves.call(&"has_multiplayer_campaign")
	_check("commander pick: an unlisted pick or too many picks is refused, writing nothing", (
			solo == ERR_INVALID_PARAMETER
			and coop == ERR_INVALID_PARAMETER
			and extra == ERR_INVALID_PARAMETER
			and reported == 4
			and not has_campaign
			and not has_solo
			and not has_multi
			and not SaveFile.exists(_campaign_path(saves, CampaignData.Mode.SOLO))
	), "%s, %s, %s; %d reported: %s" % [
		error_string(solo), error_string(coop), error_string(extra), reported,
		catcher.get_errors(),
	])
	_finish(saves)
	return true


# The host builds a co-op run from the lobby's picks: two different, two equal (each seat its own
# units), and one seat with no pick (the Serjeant's). The picks are in the first save.
func _test_coop_picks() -> bool:
	if _skipped("commander pick co-op"):
		return true
	var saves: Node = root.get_node(^"SaveService")
	var service: Node = root.get_node(^"CampaignService")
	var steam_ids: PackedInt64Array = [FIRST_STEAM_ID, FIRST_STEAM_ID + 1]
	# Each: the picks, then each seat's commander expected.
	var rows: Array = [
		[PackedStringArray([IRON_VIPER, BERSERKER]), [IRON_VIPER, BERSERKER], "different picks"],
		[PackedStringArray([BERSERKER, BERSERKER]), [BERSERKER, BERSERKER], "equal picks"],
		[PackedStringArray([IRON_VIPER]), [IRON_VIPER, SERJEANT], "a pick missing"],
	]
	for row: Array in rows:
		_open_fresh(saves)
		var picks: PackedStringArray = row[0]
		var expected: Array = row[1]
		var started: Error = saves.call(&"start_new_multiplayer_run", steam_ids, picks)
		var session: CampaignSession = service.get(&"session")
		var built: bool = started == OK and session != null and session.run != null
		var armies: Array = []
		var heirlooms: Array = []
		for seat: int in 2:
			if built:
				armies.append(_army_types(session.run.seat_run(seat)))
				heirlooms.append(session.run.seat_run(seat).heirloom_ids())
		var saved: CampaignData = _read_campaign(saves, CampaignData.Mode.MULTIPLAYER)
		var saved_picks: PackedStringArray = []
		for player: CampaignData.PlayerRun in saved.players:
			saved_picks.append(player.commander_type_id)
		var matches: bool = built and armies.size() == 2
		for seat: int in 2:
			var commander: String = expected[seat]
			matches = (
					matches
					and armies[seat] == _expected_army(commander)
					and heirlooms[seat] == PackedStringArray([_heirloom_of(commander)])
			)
		if built:
			matches = (
					matches
					and session.run.seat_run(0).commander_id != session.run.seat_run(1).commander_id
			)
		var padded: PackedStringArray = picks.duplicate()
		padded.resize(2)
		_check("commander pick: the host builds a co-op run with %s" % [row[2]], (
				matches and saved_picks == padded
		), "%s: %s, %s; saved %s" % [error_string(started), armies, heirlooms, saved_picks])
		_finish(saves)
	return true


# End to end: a solo run as the Berserker holds its army and Blood Mead; a won node battle with its
# commander hurt and a unit just short of full heals the commander 9 and the other only to full,
# a full unit not at all, each heal recorded as Blood Mead's; Continue loads the healed HP.
func _test_blood_mead() -> bool:
	if _skipped("commander pick blood mead"):
		return true
	var saves: Node = root.get_node(^"SaveService")
	var service: Node = root.get_node(^"CampaignService")
	_open_fresh(saves)
	saves.call(&"start_new_solo_run", RUN_SEED, BERSERKER)
	var run: CampaignSession = service.get(&"session")
	var seat_run: SeatRun = run.run.seat_run(0)
	_check("blood mead: a Berserker run holds its army and Blood Mead", (
			_army_types(seat_run) == _expected_army(BERSERKER)
			and seat_run.heirloom_ids() == PackedStringArray([BLOOD_MEAD])
	), "%s, %s" % [_army_types(seat_run), seat_run.heirloom_ids()])
	# These cases start past the starting heirloom offer, with nothing taken from it.
	seat_run.pending_offers.erase(StartingOffer.OFFER_KEY)
	service.call(&"submit_command", ChooseNodeCommand.new(0, run.run.graph.nodes_on_floor(1)[0]))
	var request: CampaignSession.BattleRequest = run.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null or service.call(&"begin_battle", request) != OK:
		_check("blood mead: the node battle begins", false)
		_finish(saves)
		return true
	var commander: String = seat_run.commander_id
	var short: String = seat_run.army[1].instance_id
	var full: String = seat_run.army[2].instance_id
	var map: CombatSession = run.encounter.get_session(0)
	map.state.unit(commander).hp = LOW_HP
	map.state.unit(short).hp = _max_hp(seat_run.unit(short)) - SHORT_BY
	var first: int = run.run.fact_log.size()
	var ended: CombatFact = CombatFact.new(CombatFact.Kind.COMBAT_ENDED)
	ended.side = PLAYER
	map.engine.record(ended)
	var result: CampaignSession.BattleResult = service.call(&"end_battle")
	if result == null or not result.is_won:
		_check("blood mead: the node battle ends won", false)
		_finish(saves)
		return true
	var after: SeatRun = run.run.seat_run(0)
	var heals: Dictionary[String, int] = {}
	for fact: CampaignFact in run.run.fact_log.slice(first):
		if fact.kind == CampaignFact.Kind.HP_CHANGED and fact.definition_id == BLOOD_MEAD:
			heals[fact.actor_id] = heals.get(fact.actor_id, 0) + fact.amount
	# A level-up after the heal may raise a hurt unit's HP further, never lower it.
	var commander_hp: int = after.unit(commander).hp
	var commander_heal: int = heals.get(commander, 0)
	var short_heal: int = heals.get(short, 0)
	_check("blood mead: the hurt commander heals 9 after the won battle", (
			commander_hp >= LOW_HP + MEAD_HEAL and commander_heal == MEAD_HEAL
	), "%d, heals %s" % [commander_hp, heals])
	_check("blood mead: capped at max HP: 3 short heals 3; a full unit heals nothing", (
			after.unit(short).hp == UnitInstance.FULL_HP
			and short_heal == SHORT_BY
			and not heals.has(full)
			and heals.size() == 2
	), str(heals))

	saves.call(&"close_save_file")
	saves.call(&"open_save_file", 1)
	saves.call(&"continue_solo_run")
	var continued: CampaignSession = service.get(&"session")
	var kept: SeatRun = null if continued.run == null else continued.run.seat_run(0)
	_check("blood mead: the healed HP is saved: Continue loads it", (
			kept != null
			and kept.unit(commander).hp == commander_hp
			and kept.unit(short).hp == UnitInstance.FULL_HP
	), "%s" % ["no run" if kept == null else str(kept.unit(commander).hp)])
	_finish(saves)
	return true


# A run saved with the Drengr before it left the faction's list: its commander, army and Iron
# Heart, and its pick, written over a fresh run's and saved at a checkpoint. Continue loads it as
# saved, since saved ids are never checked against the faction, and its node battle begins with the
# Drengr on the map.
func _test_drengr_run_resumes() -> bool:
	if _skipped("commander pick drengr run"):
		return true
	var saves: Node = root.get_node(^"SaveService")
	var service: Node = root.get_node(^"CampaignService")
	_open_fresh(saves)
	saves.call(&"start_new_solo_run", RUN_SEED)
	var run: CampaignSession = service.get(&"session")
	var problem: String = _make_drengr_run(run, run.run.seat_run(0))
	var campaign: CampaignData = saves.get(&"campaign")
	campaign.players[0].commander_type_id = DRENGR
	var saved: Error = saves.call(&"save_checkpoint")
	saves.call(&"close_save_file")
	saves.call(&"open_save_file", 1)
	var continued_err: Error = saves.call(&"continue_solo_run")
	var continued: CampaignSession = service.get(&"session")
	var kept: SeatRun = null
	if continued != null and continued.run != null:
		kept = continued.run.seat_run(0)
	_check("commander pick: a saved Drengr run resumes with its army and Iron Heart", (
			problem.is_empty()
			and saved == OK
			and continued_err == OK
			and kept != null
			and _army_types(kept) == _expected_army(DRENGR)
			and kept.unit(kept.commander_id).unit_type_id == DRENGR
			and kept.heirloom_ids() == PackedStringArray([IRON_HEART])
			and _read_campaign(saves).players[0].commander_type_id == DRENGR
	), "%s; saved %s, continued %s: %s" % [
		problem, error_string(saved), error_string(continued_err),
		"no run" if kept == null else "%s %s" % [_army_types(kept), kept.heirloom_ids()],
	])
	if kept == null:
		_finish(saves)
		return true
	kept.pending_offers.erase(StartingOffer.OFFER_KEY)
	service.call(&"submit_command", ChooseNodeCommand.new(
			0, continued.run.graph.nodes_on_floor(1)[0]
	))
	var request: CampaignSession.BattleRequest = continued.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	var began: Error = ERR_UNCONFIGURED
	if request != null:
		began = service.call(&"begin_battle", request)
	var map: CombatSession = null if began != OK else continued.encounter.get_session(0)
	_check("commander pick: the resumed Drengr run's battle begins with the Drengr", (
			map != null and map.state.has_unit(kept.commander_id)
	), error_string(began))
	_finish(saves)
	return true


# Writes the Drengr's army over seat_run's fresh one in place, ids kept: the Drengr with its
# Simple Sword, then its Hakkapel, Archer and Battle Medic, and Iron Heart for the Commander
# Heirloom. Returns what was wrong, empty when made.
func _make_drengr_run(run: CampaignSession, seat_run: SeatRun) -> String:
	var problem: String = M1Army.swap_in_run(run)
	if not problem.is_empty():
		return problem
	var commander: UnitInstance = seat_run.unit(seat_run.commander_id)
	commander.unit_type_id = DRENGR
	run.ids.set_label(commander.instance_id, "Drengr")
	seat_run.items[commander.weapon_id].definition_id = DRENGR_WEAPON
	if seat_run.heirlooms.size() != 1:
		return "%d heirlooms, not the Commander Heirloom alone" % [seat_run.heirlooms.size()]
	seat_run.heirlooms[0] = SeatRun.OwnedHeirloom.new(IRON_HEART)
	return ""


# Counts a skip and says so when this run has no test user folder.
func _skipped(case_name: String) -> bool:
	if _has_test_user_dir():
		return false
	_skips += 1
	print("SKIP  %s: needs a test user folder (see run_all.gd's class doc)" % [case_name])
	return true


# Save file 1, opened with no saves in it.
func _open_fresh(saves: Node) -> void:
	SaveFile.delete_folder("user://saves/")
	saves.call(&"open_save_file", 1)


# Closes the save file and deletes the test saves; a run still active is abandoned first.
func _finish(saves: Node) -> void:
	for slot_mode: CampaignData.Mode in [CampaignData.Mode.SOLO, CampaignData.Mode.MULTIPLAYER]:
		if saves.call(&"has_campaign", slot_mode):
			saves.call(&"abandon_run", slot_mode)
	saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# Empties every run section of envelope, shared and per seat, as a first save holds them: the run
# is built again from the seed on Continue.
func _strip_run(envelope: Dictionary) -> void:
	var sections: Dictionary = envelope[SaveFile.KEY_SECTIONS]
	for key: String in RUN_KEYS:
		sections[key] = {"version": 1, "data": {}}
	sections["rng"] = {"version": 1, "data": {}}
	sections["instance_ids"] = {"version": 1, "data": InstanceIdAllocator.new().capture()}
	for player: Variant in envelope[SaveFile.KEY_CORE]["players"] as Array:
		var player_sections: Dictionary = (player as Dictionary)["sections"]
		for key: String in SEAT_KEYS:
			player_sections[key] = {"version": 1, "data": {}}


func _campaign_path(saves: Node, slot_mode: CampaignData.Mode) -> String:
	return (saves.call(&"get_save_file_dir", 1) as String) + CampaignData.get_file_name(slot_mode)


# The open save file 1's campaign of slot_mode as written on disk; empty when there is none.
func _read_campaign(
		saves: Node, slot_mode: CampaignData.Mode = CampaignData.Mode.SOLO
) -> CampaignData:
	var loaded: CampaignData = CampaignData.new()
	var result: SaveFile.ReadResult = SaveFile.read(_campaign_path(saves, slot_mode))
	if result.error == OK:
		loaded.load_envelope(result.envelope)
	return loaded


# The unit type ids of seat_run's army, in roster order.
func _army_types(seat_run: SeatRun) -> PackedStringArray:
	var types: PackedStringArray = []
	for unit: UnitInstance in seat_run.army:
		types.append(unit.unit_type_id)
	return types


# The army type_id commands, from the content: the commander, then its starting units.
func _expected_army(type_id: String) -> PackedStringArray:
	var types: PackedStringArray = [type_id]
	types.append_array(EffectCatalog.index().unit_type(type_id).starting_unit_type_ids)
	return types


func _heirloom_of(type_id: String) -> String:
	return EffectCatalog.index().unit_type(type_id).commander_heirloom_id


func _faction() -> FactionDefinition:
	return EffectCatalog.index().faction(FACTION_ID)


func _max_hp(unit: UnitInstance) -> int:
	return unit.stats(EffectCatalog.index()).get_int(CombatValue.Key.HP)
