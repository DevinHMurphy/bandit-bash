# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     campaign_data.gd
# Author:
# Created:  October 14, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name CampaignData
extends RefCounted
## The campaign block: one run in progress, solo or multiplayer.
##
## A save file has one campaign slot per [enum Mode], stored as [method get_file_name] in its
## folder. [code]SaveService[/code] decides when to read and write it; this class converts between
## its fields and a [SaveFile] envelope. Solo and multiplayer share one shape: [member players]
## holds one [CampaignData.PlayerRun] per seat in the run (solo: seat 0, no Steam id); a seat that
## left mid-battle waits in [member departed] until the battle ends. [member summary] is what Save
## Select and the Main Menu show of the run, written at every save.[br]
## Level and progress fields carry the old build's meaning
## ([code]Godot_FE/overworld_new/player_overworld_data.gd:16-18[/code]) until the campaign system is
## ported and defines them.
##
## @tutorial(Save system design): docs/design/save-system.md

## Which campaign slot of a save file this is.
enum Mode {
	## Single player; [code]campaign_solo.json[/code].
	SOLO = 0,
	## Multiplayer, host only; [code]campaign_multi.json[/code].
	MULTIPLAYER = 1,
}

## Current schema version of this block. Raising it needs a step in [method _migration_steps].
const SCHEMA_VERSION: int = 3

## Seat of the host, and of the only player in solo.
const HOST_SEAT: int = 0

const _FILE_NAMES: Dictionary[Mode, String] = {
	Mode.SOLO: "campaign_solo.json",
	Mode.MULTIPLAYER: "campaign_multi.json",
}

# Stored as strings, not enum ints, so reordering Mode can't silently change saved files.
const _MODE_IDS: Dictionary[Mode, String] = {
	Mode.SOLO: "solo",
	Mode.MULTIPLAYER: "multiplayer",
}

const _KEY_MODE: String = "mode"
const _KEY_SEED: String = "seed"
const _KEY_DIFFICULTY: String = "difficulty"
const _KEY_MODIFIERS: String = "modifiers"
const _KEY_PLAY_TIME_SECONDS: String = "play_time_seconds"
const _KEY_STARTED_AT: String = "started_at"
const _KEY_LAST_OPENED: String = "last_opened"
const _KEY_LEVEL_ID: String = "level_id"
const _KEY_FLOORS_CLIMBED: String = "floors_climbed"
const _KEY_COMBAT_MAPS_COMPLETED: String = "combat_maps_completed"
const _KEY_PLAYERS: String = "players"
const _KEY_COMBAT_IN_PROGRESS: String = "combat_in_progress"
const _KEY_SUMMARY: String = "summary"

## Which slot this campaign lives in.
var mode: Mode = Mode.SOLO

## Seed the run was generated from. Generated results are saved too, so a later change to a
## generator can't alter a run in progress. Named [code]run_seed[/code] to avoid shadowing
## [method @GlobalScope.seed].
var run_seed: int = 0

## Difficulty id. Empty until run setup exists.
var difficulty: String = ""

## Run modifier ids. Empty until run setup exists.
var modifiers: PackedStringArray = []

## Time played in this run.[br]
## [b]Units:[/b] seconds.
var play_time_seconds: int = 0

## When the run started.[br]
## [b]Units:[/b] Unix seconds, UTC.
var started_at: int = 0

## When the run was last saved; shown as "last played".[br]
## [b]Units:[/b] Unix seconds, UTC.
var last_opened: int = 0

## True from the moment a battle's Begin is saved until the battle ends. While true, everything
## the battle changes lives only in the combat file and this campaign keeps its sections as they
## were at Begin, which is what lets a lost combat file restart the battle ([CombatData]).
var combat_in_progress: bool = false

## Counts every write of this campaign. A combat file is only valid beside the campaign write it
## was paired with (plan, "Combat crash protection").
var checkpoint_seq: int = 0

## Id of the current level. Empty until the campaign system defines levels.
var level_id: String = ""

## Floors climbed this run.
var floors_climbed: int = 0

## Key combat maps completed this run.
var combat_maps_completed: int = 0

## One entry per seat in the run, ordered by seat. Never empty in a loaded or created campaign. A
## forfeited seat's entry goes ([method remove_player]), or, mid-battle, moves to
## [member departed]; the others keep their seats, so seats can have gaps.
var players: Array[PlayerRun] = []

## Seats that left the run during the battle in progress, ordered by seat, sections as at Begin:
## out of [member players], so nothing counts them in the run, but still in the file
## ([method to_save_envelope]) until the battle ends, so a resume can rebuild their maps. A loaded
## file has them in [member players]; [code]SaveService[/code] sets them aside ([method set_aside]).
var departed: Array[PlayerRun] = []

## Section key to [code]{"version": int, "data": Dictionary}[/code], as stored on disk.
## [code]SaveService[/code] moves it to and from the registered [SaveSection]s
## ([SaveSectionRegistry]); this class only stores it.
var sections: Dictionary = {}

## What the menus show of the run, as of its last save: [code]SaveService[/code] fills it from the
## run before each write. Empty until a save made while the run exists, as in a file migrated from
## schema 2, which shows the floor alone.
var summary: RunSummary = RunSummary.new()


## Returns this campaign as a [SaveFile] envelope of the run as it stands: [member players] only,
## for copies and the replica clients hold. The campaign file is [method to_save_envelope].
func to_envelope() -> Dictionary:
	return _make_envelope(players)


## Returns what the campaign file holds: [method to_envelope] with [member departed]'s entries
## among [member players] in seat order, ready for [method SaveFile.write].
func to_save_envelope() -> Dictionary:
	var entries: Array[PlayerRun] = players.duplicate()
	entries.append_array(departed)
	entries.sort_custom(_is_lower_seat)
	return _make_envelope(entries)


## Fills this campaign from [param envelope], migrating it to [constant SCHEMA_VERSION] first.
##
## Edits [param envelope] while migrating. Missing simple fields keep their defaults. On error the
## campaign is left unchanged. Every entry the file holds loads into [member players].
## Returns [constant OK]; [constant ERR_INVALID_DATA] for an unknown mode or a missing or malformed
## player list; or the [method SaveMigrations.run] error.
func load_envelope(envelope: Dictionary) -> Error:
	var err: Error = SaveMigrations.run(envelope, SCHEMA_VERSION, _migration_steps())
	if err != OK:
		return err

	var core: Dictionary = envelope[SaveFile.KEY_CORE]
	var mode_key: Variant = _MODE_IDS.find_key(str(core.get(_KEY_MODE, "")))
	if mode_key == null:
		return ERR_INVALID_DATA
	var loaded_players: Array[PlayerRun] = _read_players(core.get(_KEY_PLAYERS))
	if loaded_players.is_empty():
		return ERR_INVALID_DATA
	if mode_key == Mode.MULTIPLAYER and not _has_valid_steam_ids(loaded_players):
		return ERR_INVALID_DATA

	mode = mode_key
	run_seed = core.get(_KEY_SEED, 0) as int
	difficulty = str(core.get(_KEY_DIFFICULTY, ""))
	modifiers = _read_strings(core.get(_KEY_MODIFIERS))
	play_time_seconds = maxi(core.get(_KEY_PLAY_TIME_SECONDS, 0) as int, 0)
	started_at = core.get(_KEY_STARTED_AT, 0) as int
	last_opened = core.get(_KEY_LAST_OPENED, 0) as int
	checkpoint_seq = envelope[SaveFile.KEY_CHECKPOINT_SEQ] as int
	level_id = str(core.get(_KEY_LEVEL_ID, ""))
	floors_climbed = maxi(core.get(_KEY_FLOORS_CLIMBED, 0) as int, 0)
	combat_maps_completed = maxi(core.get(_KEY_COMBAT_MAPS_COMPLETED, 0) as int, 0)
	combat_in_progress = core.get(_KEY_COMBAT_IN_PROGRESS, false) == true
	players = loaded_players
	departed = []
	sections = envelope[SaveFile.KEY_SECTIONS]
	summary = RunSummary.from_value(core.get(_KEY_SUMMARY))
	return OK


## The Steam ids needed to resume: every seat's in [member players], in seat order, so not a
## [member departed] one's. Empty for a solo campaign.
##
## Derived from [member players] rather than stored separately, so the two can't disagree.
func get_required_steam_ids() -> PackedInt64Array:
	var steam_ids: PackedInt64Array = []
	if mode != Mode.MULTIPLAYER:
		return steam_ids
	for player: PlayerRun in players:
		steam_ids.append(player.steam_id.to_int())
	return steam_ids


## Moves the entry of [param seat], a multiplayer seat other than the host's, from
## [member players] to [member departed], sections and all: it left during the battle in progress.
## Returns [constant OK]; [constant ERR_INVALID_PARAMETER] for the host's seat or a solo campaign;
## [constant ERR_DOES_NOT_EXIST] when [member players] has no entry for it.
func set_aside(seat: int) -> Error:
	if mode != Mode.MULTIPLAYER or seat == HOST_SEAT:
		return ERR_INVALID_PARAMETER
	for index: int in players.size():
		if players[index].seat == seat:
			departed.append(players[index])
			departed.sort_custom(_is_lower_seat)
			players.remove_at(index)
			return OK
	return ERR_DOES_NOT_EXIST


## Removes the entry of [param seat], a multiplayer seat other than the host's, with its sections,
## from [member players] or [member departed]: the player forfeited or was removed, so a resume no
## longer needs them. Seats are never renumbered. Returns [constant OK];
## [constant ERR_INVALID_PARAMETER] for the host's seat or a solo campaign;
## [constant ERR_DOES_NOT_EXIST] for a seat with no entry.
func remove_player(seat: int) -> Error:
	if mode != Mode.MULTIPLAYER or seat == HOST_SEAT:
		return ERR_INVALID_PARAMETER
	for entries: Array[PlayerRun] in [players, departed]:
		for index: int in entries.size():
			if entries[index].seat == seat:
				entries.remove_at(index)
				return OK
	return ERR_DOES_NOT_EXIST


## The host's Steam id (seat [constant HOST_SEAT]), or 0 for a solo campaign.
func get_host_steam_id() -> int:
	if mode != Mode.MULTIPLAYER:
		return 0
	for player: PlayerRun in players:
		if player.seat == HOST_SEAT:
			return player.steam_id.to_int()
	return 0


# The envelope of this campaign with entries as its players.
func _make_envelope(entries: Array[PlayerRun]) -> Dictionary:
	var player_entries: Array[Dictionary] = []
	for player: PlayerRun in entries:
		player_entries.append(player.to_dict())

	var core: Dictionary = {
		_KEY_MODE: _MODE_IDS[mode],
		_KEY_SEED: run_seed,
		_KEY_DIFFICULTY: difficulty,
		_KEY_MODIFIERS: Array(modifiers),
		_KEY_PLAY_TIME_SECONDS: play_time_seconds,
		_KEY_STARTED_AT: started_at,
		_KEY_LAST_OPENED: last_opened,
		_KEY_LEVEL_ID: level_id,
		_KEY_FLOORS_CLIMBED: floors_climbed,
		_KEY_COMBAT_MAPS_COMPLETED: combat_maps_completed,
		_KEY_PLAYERS: player_entries,
		_KEY_COMBAT_IN_PROGRESS: combat_in_progress,
		_KEY_SUMMARY: summary.to_dict(),
	}
	return SaveFile.make_envelope(SCHEMA_VERSION, core, sections.duplicate(true), checkpoint_seq)


## Returns a new solo campaign: seat 0 only, started now.
## [param new_seed]: the run seed. [param commander_type_id]: the seat's picked commander
## ([member PlayerRun.commander_type_id]); [b]empty:[/b] the faction's first.
static func create_solo(new_seed: int, commander_type_id: String = "") -> CampaignData:
	var campaign: CampaignData = CampaignData.new()
	var now: int = int(Time.get_unix_time_from_system())
	campaign.mode = Mode.SOLO
	campaign.run_seed = new_seed
	campaign.started_at = now
	campaign.last_opened = now

	var host: PlayerRun = PlayerRun.new()
	host.seat = HOST_SEAT
	host.commander_type_id = commander_type_id
	campaign.players.append(host)
	return campaign


## Returns a new multiplayer campaign: one seat per Steam id, in order, started now.
##
## [param steam_ids]: decimal Steam id strings; the first is the host (seat 0). No seat joins
## later; one can only leave ([method remove_player]). [param commander_type_ids]: each seat's
## picked commander, by the same index; one missing or empty takes the faction's first.
static func create_multiplayer(
		new_seed: int,
		steam_ids: PackedStringArray,
		commander_type_ids: PackedStringArray = PackedStringArray()
) -> CampaignData:
	var campaign: CampaignData = create_solo(new_seed)
	campaign.mode = Mode.MULTIPLAYER
	campaign.players.clear()
	for seat: int in steam_ids.size():
		var player: PlayerRun = PlayerRun.new()
		player.seat = seat
		player.steam_id = steam_ids[seat]
		if seat < commander_type_ids.size():
			player.commander_type_id = commander_type_ids[seat]
		campaign.players.append(player)
	return campaign


## File name of the campaign slot for [param slot_mode], inside a save file's folder.
static func get_file_name(slot_mode: Mode) -> String:
	return _FILE_NAMES[slot_mode]


## The id [param slot_mode] is saved as: [code]"solo"[/code] or [code]"multiplayer"[/code].
static func get_mode_id(slot_mode: Mode) -> String:
	return _MODE_IDS[slot_mode]


## The [enum Mode] saved as [param mode_id], or -1 when it isn't a known id.
static func find_mode(mode_id: String) -> int:
	var mode_key: Variant = _MODE_IDS.find_key(mode_id)
	return -1 if mode_key == null else (mode_key as int)


# Returns an empty array when the list is missing or any entry is malformed; the caller treats
# that as invalid data rather than loading a campaign with players silently dropped.
static func _read_players(value: Variant) -> Array[PlayerRun]:
	var loaded: Array[PlayerRun] = []
	if typeof(value) != TYPE_ARRAY:
		return loaded

	var entries: Array = value
	for entry: Variant in entries:
		var player: PlayerRun = PlayerRun.from_dict(entry)
		if player == null:
			loaded.clear()
			return loaded
		loaded.append(player)
	return loaded


# Orders entries by seat, for sort_custom().
static func _is_lower_seat(first: PlayerRun, second: PlayerRun) -> bool:
	return first.seat < second.seat


# A multiplayer campaign needs a distinct, numeric Steam id per seat to know who may resume it.
static func _has_valid_steam_ids(loaded_players: Array[PlayerRun]) -> bool:
	var seen: PackedStringArray = []
	for player: PlayerRun in loaded_players:
		var steam_id: String = player.steam_id
		if not steam_id.is_valid_int() or steam_id.to_int() <= 0 or seen.has(steam_id):
			return false
		seen.append(steam_id)
	return true


static func _read_strings(value: Variant) -> PackedStringArray:
	var strings: PackedStringArray = []
	if typeof(value) != TYPE_ARRAY:
		return strings
	var entries: Array = value
	for entry: Variant in entries:
		strings.append(str(entry))
	return strings


# One step per schema version after 1, oldest first; see SaveMigrations.
static func _migration_steps() -> Array[Callable]:
	return [_add_commander_picks, _add_summary]


# 1 -> 2: gives every player an empty commander pick, which means the faction's first commander:
# the one every run took before picks existed, so an old save rebuilds as before. A pick already
# there (a hand edit) is kept for load_envelope to read or refuse. A malformed player list or
# entry is left for load_envelope to refuse, as without the step.
static func _add_commander_picks(envelope: Dictionary) -> Error:
	var core: Variant = envelope.get(SaveFile.KEY_CORE)
	if not core is Dictionary:
		return ERR_INVALID_DATA
	var entries: Variant = (core as Dictionary).get(_KEY_PLAYERS)
	if not entries is Array:
		return OK
	for entry: Variant in entries as Array:
		if entry is Dictionary and not (entry as Dictionary).has(PlayerRun.KEY_COMMANDER_TYPE_ID):
			(entry as Dictionary)[PlayerRun.KEY_COMMANDER_TYPE_ID] = ""
	return OK


# 2 -> 3: gives the core an empty summary, so the menus show the floor alone until the run's next
# save fills it. A summary already there (a hand edit) is kept for load_envelope to read or repair.
static func _add_summary(envelope: Dictionary) -> Error:
	var core: Variant = envelope.get(SaveFile.KEY_CORE)
	if not core is Dictionary:
		return ERR_INVALID_DATA
	if not (core as Dictionary).has(_KEY_SUMMARY):
		(core as Dictionary)[_KEY_SUMMARY] = {}
	return OK


## One player's part of a campaign: the seat, the commander it picked and the data owned per
## player.
class PlayerRun:
	extends RefCounted

	## The key [member commander_type_id] is saved under. Not [code]commander_id[/code]: the
	## roster's [member SeatRun.commander_id] is the commander's instance id.
	const KEY_COMMANDER_TYPE_ID: String = "commander_type_id"

	const _KEY_SEAT: String = "seat"
	const _KEY_STEAM_ID: String = "steam_id"
	const _KEY_SECTIONS: String = "sections"

	## Stable id for the life of the campaign; [constant CampaignData.HOST_SEAT] is the host.
	var seat: int = 0
	## Steam id as a decimal string (too large for a JSON number). Empty in solo.
	var steam_id: String = ""
	## The commander this seat picked, a unit type content id such as [code]"berserker"[/code].
	## [b]Empty:[/b] the faction's first. Read only when the run is built from the seed, so it is
	## in the first save; once the run exists its roster holds the commander.
	var commander_type_id: String = ""
	## Per-player section key (roster, inventory, convoy, economy) to
	## [code]{"version": int, "data": Dictionary}[/code], as stored on disk. Moved to and from the
	## registered [PlayerSaveSection]s by [SaveSectionRegistry].
	var sections: Dictionary = {}

	## Returns this player as plain data for the envelope.
	func to_dict() -> Dictionary:
		return {
			_KEY_SEAT: seat,
			_KEY_STEAM_ID: steam_id,
			KEY_COMMANDER_TYPE_ID: commander_type_id,
			_KEY_SECTIONS: sections.duplicate(true),
		}

	## Returns a player read from [param value], or null when it isn't a well-formed entry. A
	## missing pick reads as empty; one that isn't a string is malformed.
	static func from_dict(value: Variant) -> PlayerRun:
		if typeof(value) != TYPE_DICTIONARY:
			return null
		var entry: Dictionary = value
		var seat_type: int = typeof(entry.get(_KEY_SEAT))
		if seat_type != TYPE_INT and seat_type != TYPE_FLOAT:
			return null
		if typeof(entry.get(_KEY_SECTIONS, {})) != TYPE_DICTIONARY:
			return null
		if typeof(entry.get(KEY_COMMANDER_TYPE_ID, "")) != TYPE_STRING:
			return null

		var player: PlayerRun = PlayerRun.new()
		player.seat = entry[_KEY_SEAT] as int
		player.steam_id = str(entry.get(_KEY_STEAM_ID, ""))
		player.commander_type_id = entry.get(KEY_COMMANDER_TYPE_ID, "") as String
		player.sections = entry.get(_KEY_SECTIONS, {})
		return player


## What the menus show of a run, for its host's seat (the only seat in solo): the commander, its
## level, the gold, the army and its max size, the heirlooms, and the stop it was saved at. Derived
## display data, never read by rules, so a malformed one is repaired to empty rather than refusing
## the file ([method from_value]). Saved in the core as [code]summary[/code].
class RunSummary:
	extends RefCounted

	const _KEY_COMMANDER: String = "commander_type_id"
	const _KEY_LEVEL: String = "level"
	const _KEY_GOLD: String = "gold"
	const _KEY_ARMY: String = "army_type_ids"
	const _KEY_ARMY_SIZE: String = "army_size"
	const _KEY_HEIRLOOMS: String = "heirloom_ids"
	const _KEY_STOP: String = "stop"

	## The commander's unit type content id, such as [code]"serjeant"[/code]. [b]Empty:[/b] the
	## whole summary is empty ([method is_empty]).
	var commander_type_id: String = ""
	## The commander's level.
	var level: int = 0
	## The seat's gold.
	var gold: int = 0
	# ASSUMPTION: the army is saved as its unit type ids, commander first, so the cards draw its
	# sprites; its count is their number. The plan names only a count.
	## The living army's unit type ids in roster order, the commander first; the count is its size.
	var army_type_ids: PackedStringArray = []
	## The seat's max army size as of the save.
	var army_size: int = 0
	## The held heirlooms' and curses' content ids, in gain order.
	var heirloom_ids: PackedStringArray = []
	## Where the run was saved: the current stop's [enum CampaignGraph.NodeType] key in lower case
	## ([code]"camp"[/code]), or [b]empty[/b] between stops, on the map.
	var stop: String = ""

	## Whether nothing is known: a run not yet built, or a save from before the summary.
	func is_empty() -> bool:
		return commander_type_id.is_empty()

	## This summary as plain data for the core; an empty one is an empty dictionary.
	func to_dict() -> Dictionary:
		if is_empty():
			return {}
		return {
			_KEY_COMMANDER: commander_type_id,
			_KEY_LEVEL: level,
			_KEY_GOLD: gold,
			_KEY_ARMY: Array(army_type_ids),
			_KEY_ARMY_SIZE: army_size,
			_KEY_HEIRLOOMS: Array(heirloom_ids),
			_KEY_STOP: stop,
		}

	## A summary read from [param value]; an empty one for anything missing or malformed: a field of
	## the wrong type, a negative number, or a list holding a non-string.
	static func from_value(value: Variant) -> RunSummary:
		var read: RunSummary = RunSummary.new()
		if not value is Dictionary:
			return read
		var data: Dictionary = value
		var commander: Variant = data.get(_KEY_COMMANDER)
		var stop_id: Variant = data.get(_KEY_STOP, "")
		var army: Variant = data.get(_KEY_ARMY)
		var heirlooms: Variant = data.get(_KEY_HEIRLOOMS)
		var numbers: Array[int] = []
		for key: String in [_KEY_LEVEL, _KEY_GOLD, _KEY_ARMY_SIZE]:
			numbers.append(_count(data.get(key)))
		if (
				not commander is String or (commander as String).is_empty()
				or not stop_id is String or numbers.has(-1)
				or not _is_strings(army) or not _is_strings(heirlooms)
		):
			return read
		read.commander_type_id = commander
		read.stop = stop_id
		read.level = numbers[0]
		read.gold = numbers[1]
		read.army_size = numbers[2]
		read.army_type_ids = PackedStringArray(army as Array)
		read.heirloom_ids = PackedStringArray(heirlooms as Array)
		return read

	# A whole number of 0 or more (JSON gives floats), else -1.
	static func _count(value: Variant) -> int:
		if not (value is int or value is float):
			return -1
		var number: float = value
		if number < 0.0 or number != floorf(number):
			return -1
		return int(number)

	static func _is_strings(value: Variant) -> bool:
		if not value is Array:
			return false
		for entry: Variant in value as Array:
			if not entry is String:
				return false
		return true
