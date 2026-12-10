# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     settings_data.gd
# Author:
# Created:  October 14, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name SettingsData
extends RefCounted
## The settings block of a save file, the one block players may edit, in Options or by hand.
##
## Stored as [constant FILE_NAME] in the save file's folder. Because players can edit the file,
## [method load_envelope] repairs bad values instead of rejecting the file: out-of-range volumes
## are clamped, and a value of the wrong type falls back to its default.[br]
## Volumes keep the old build's 0-10 scale and dB mapping ([code]options_config.gd[/code]), SFX
## reading [member sfx_volume]; [method apply] sets them on the audio buses, UI following SFX.[br]
## A battle reads [member is_opening_swap_on] as it begins; the board, [code]Motion[/code] and the
## battle's widgets (log, Tile panel, playback) follow the rest each time Apply replaces this
## object. Combat options edits the battle settings and the key bindings, which [method apply]
## sets on the [InputMap] ([KeyBindings]).
##
## @tutorial(Save system design): docs/design/save-system.md

## A volume setting.
enum Channel {
	## Everything; [member master_volume].
	MASTER = 0,
	## Music; [member music_volume].
	MUSIC = 1,
	## Sound effects; [member sfx_volume].
	SFX = 2,
}

## File name inside the save file's folder.
const FILE_NAME: String = "settings.json"

## How the enemy and darkness phases play back ([member playback_mode]).
enum PlaybackMode {
	## At the board's own pace; fast forward and the skip work as held or pressed.
	NORMAL = 0,
	## As if fast forward were held through those phases (in co-op it counts as this seat's hold).
	FAST = 1,
	## Skipped to their result as the skip key does, stopping before a key moment.
	SKIP = 2,
}

## How much item, trait and heirloom text shows ([member detail_level]).
enum DetailLevel {
	## The short effect text.
	SHORT = 0,
	## Triggers, exact amounts and limits too.
	EXTENDED = 1,
}

## Current schema version of this block. Raising it needs a step in [method _migration_steps].
const SCHEMA_VERSION: int = 6

## Lowest volume. [b]0 mutes[/b] the channel.
const MIN_VOLUME: int = 0
## Highest volume.
const MAX_VOLUME: int = 10
## Volume for a new save file, or for a missing or invalid value.
## From [code]options_config.gd:13-15[/code].
const DEFAULT_VOLUME: int = 5

## Volume used for a muted channel. [b]Units:[/b] dB. From [code]options_config.gd:27,31[/code].
## [br][b]Note:[/b] the old build muted master with a bus mute flag instead; -80 dB is inaudible.
const MUTED_DB: float = -80.0

## [member is_opening_swap_on] for a new save file, or for a missing or invalid value: on, for
## casual players (combat core plan, question 17; the orchestrator's P07 design item).
const DEFAULT_OPENING_SWAP: bool = true

## The opening-swap setting's key in the file's [code]core[/code]. Never rename it without a
## migration: the saved value would silently become the default.
const OPENING_SWAP_KEY: String = "opening_swap"

## [member is_unit_inventory_shown] for a new save file, or for a missing or invalid value: off, so
## the token stays as it is until a player asks for the slots (RF-074).
const DEFAULT_UNIT_INVENTORY_SHOWN: bool = false

## The unit inventory setting's key in the file's [code]core[/code]. Never rename it without a
## migration: the saved value would silently become the default.
const UNIT_INVENTORY_KEY: String = "unit_inventory_shown"

## [member is_reduced_motion_on] for a new save file, or for a missing or invalid value: off, the
## full motion.
const DEFAULT_REDUCED_MOTION: bool = false

## The reduced motion setting's key in the file's [code]core[/code]. Never rename it without a
## migration: the saved value would silently become the default.
const REDUCED_MOTION_KEY: String = "reduced_motion"

## The event log's kinds, as saved in [member log_filters], in the log's own order. Never rename
## one without a migration: a saved filter would silently drop it.
const LOG_KINDS: PackedStringArray = ["combat", "movement", "events", "effects"]

## The log filters' key in the file's [code]core[/code]: an array of [constant LOG_KINDS] entries.
const LOG_FILTERS_KEY: String = "log_filters"

## [member is_log_open_at_start] for a new save file, or for a missing or invalid value: the log
## starts collapsed to its bar.
const DEFAULT_LOG_OPEN_AT_START: bool = false

## The log start-open setting's key in the file's [code]core[/code].
const LOG_OPEN_AT_START_KEY: String = "log_open_at_start"

## The playback mode's key in the file's [code]core[/code]: a [constant PLAYBACK_MODE_NAMES] value.
const PLAYBACK_MODE_KEY: String = "playback_mode"

## Each playback mode's saved name. Never rename one without a migration.
const PLAYBACK_MODE_NAMES: Dictionary[PlaybackMode, String] = {
	PlaybackMode.NORMAL: "normal",
	PlaybackMode.FAST: "fast",
	PlaybackMode.SKIP: "skip",
}

## [member are_tile_hints_shown] for a new save file, or for a missing or invalid value: on.
const DEFAULT_TILE_HINTS: bool = true

## The tile hints setting's key in the file's [code]core[/code].
const TILE_HINTS_KEY: String = "tile_hints"

## The detail level's key in the file's [code]core[/code]: a [constant DETAIL_LEVEL_NAMES] value.
const DETAIL_LEVEL_KEY: String = "detail_level"

## Each detail level's saved name. Never rename one without a migration.
const DETAIL_LEVEL_NAMES: Dictionary[DetailLevel, String] = {
	DetailLevel.SHORT: "short",
	DetailLevel.EXTENDED: "extended",
}

## The key bindings' key in the file's [code]core[/code]: an object with
## [constant KeyBindings.FAMILY_KEYS]' keys, each an object of action names to ids
## ([code]"end_turn": "key:G"[/code]). Never rename it without a migration.
const KEY_BINDINGS_KEY: String = "key_bindings"

# dB added to the 0-10 level, per channel (options_config.gd:25,29,33). Master at 10 is +5 dB,
# above unity; carried over unchanged.
const _OFFSET_DB: Dictionary[Channel, float] = {
	Channel.MASTER: -5.0,
	Channel.MUSIC: -20.0,
	Channel.SFX: -20.0,
}

const _KEYS: Dictionary[Channel, String] = {
	Channel.MASTER: "master_volume",
	Channel.MUSIC: "music_volume",
	Channel.SFX: "sfx_volume",
}

## Master volume. [b]Range:[/b] [constant MIN_VOLUME] (muted) to [constant MAX_VOLUME].
var master_volume: int = DEFAULT_VOLUME
## Music volume. [b]Range:[/b] [constant MIN_VOLUME] (muted) to [constant MAX_VOLUME].
var music_volume: int = DEFAULT_VOLUME
## Sound effects volume. [b]Range:[/b] [constant MIN_VOLUME] (muted) to [constant MAX_VOLUME].
var sfx_volume: int = DEFAULT_VOLUME
## Whether a battle opens in the swap window before turn 1, closed by Start (on), or starts turn 1
## at once (off): [member CampaignSession.BattleRequest.opening_swap] for the run's seat. In co-op
## only the host's is read, for every seat ([method CampaignService.begin_battle]).
var is_opening_swap_on: bool = DEFAULT_OPENING_SWAP
## Whether each unit's three inventory slots show as small icons on its map token (on), or only in
## its unit detail (off). Never sent to the host: it changes nothing but this machine's board.
var is_unit_inventory_shown: bool = DEFAULT_UNIT_INVENTORY_SHOWN
## Whether every UI move and scale becomes a short fade and numbers show their final value (on), or
## the UI moves in full (off): [code]Motion.reduced[/code]. Never sent to the host: it changes
## nothing but this machine's screen.
var is_reduced_motion_on: bool = DEFAULT_REDUCED_MOTION
## The event log kinds shown, each a [constant LOG_KINDS] entry, in that order. Every kind for a
## new save file; empty hides every line but the turn and phase headers.
var log_filters: PackedStringArray = LOG_KINDS.duplicate()
## Whether each battle's event log starts open (on) or collapsed to its bar (off).
var is_log_open_at_start: bool = DEFAULT_LOG_OPEN_AT_START
## How the enemy and darkness phases play back. Never sent: in co-op Fast counts as this seat
## holding fast forward, which its teammates already hear.
var playback_mode: PlaybackMode = PlaybackMode.NORMAL
## Whether the Tile panel's hint line shows (on), or only the mark's icon by the terrain (off).
var are_tile_hints_shown: bool = DEFAULT_TILE_HINTS
## Whether item, trait and heirloom text shows short or extended. Nothing reads it yet.
var detail_level: DetailLevel = DetailLevel.SHORT
## The keyboard's rebindings: action to id, only where they differ from [code]project.godot[/code].
## Never sent: bindings are this machine's own.
var keyboard_bindings: Dictionary[StringName, String] = {}
## The controller's rebindings, as [member keyboard_bindings].
var controller_bindings: Dictionary[StringName, String] = {}


## Returns the 0-10 volume of [param channel].
func get_volume(channel: Channel) -> int:
	match channel:
		Channel.MUSIC:
			return music_volume
		Channel.SFX:
			return sfx_volume
	return master_volume


## Sets [param channel] to [param value], clamped to [constant MIN_VOLUME]-[constant MAX_VOLUME].
func set_volume(channel: Channel, value: int) -> void:
	var clamped: int = clampi(value, MIN_VOLUME, MAX_VOLUME)
	match channel:
		Channel.MASTER:
			master_volume = clamped
		Channel.MUSIC:
			music_volume = clamped
		Channel.SFX:
			sfx_volume = clamped


## Returns the bus volume for [param channel]: [constant MUTED_DB] at 0, otherwise the level plus
## the channel's offset. [b]Units:[/b] dB.
func get_volume_db(channel: Channel) -> float:
	var level: int = get_volume(channel)
	if level == MIN_VOLUME:
		return MUTED_DB
	return float(level) + _OFFSET_DB[channel]


## Whether the event log shows [param kind], a [constant LOG_KINDS] entry.
func is_log_kind_shown(kind: String) -> bool:
	return log_filters.has(kind)


## Shows or hides [param kind] in the event log, keeping [member log_filters] in
## [constant LOG_KINDS]' order. An unknown kind is reported and changes nothing.
func set_log_kind_shown(kind: String, is_shown: bool) -> void:
	if not LOG_KINDS.has(kind):
		push_error("SettingsData: no log kind %s" % [kind])
		return
	var shown: PackedStringArray = []
	for known: String in LOG_KINDS:
		if (known == kind and is_shown) or (known != kind and log_filters.has(known)):
			shown.append(known)
	log_filters = shown


## The rebindings of [param family], to edit in place.
func bindings_of(family: KeyBindings.Family) -> Dictionary[StringName, String]:
	return keyboard_bindings if family == KeyBindings.Family.KEYBOARD else controller_bindings


## Applies these settings to the game: each channel's [method get_volume_db] on its audio buses
## (Master, Music, and SFX with UI), a channel at 0 also muted, and the key bindings on the
## [InputMap] ([method KeyBindings.apply]). The opening swap is read when a battle begins, the
## unit inventory by the board and reduced motion by [code]Motion[/code] instead. A missing bus is
## reported.
func apply() -> void:
	_apply_bus(AudioCue.MASTER_BUS_NAME, Channel.MASTER)
	_apply_bus(AudioCue.MUSIC_BUS_NAME, Channel.MUSIC)
	_apply_bus(AudioCue.SFX_BUS_NAME, Channel.SFX)
	_apply_bus(AudioCue.UI_BUS_NAME, Channel.SFX)
	KeyBindings.apply(keyboard_bindings, controller_bindings)


## Returns an independent copy, for screens that edit settings before applying them.
func copy() -> SettingsData:
	var duplicate_settings: SettingsData = SettingsData.new()
	for channel: Channel in _KEYS:
		duplicate_settings.set_volume(channel, get_volume(channel))
	duplicate_settings.is_opening_swap_on = is_opening_swap_on
	duplicate_settings.is_unit_inventory_shown = is_unit_inventory_shown
	duplicate_settings.is_reduced_motion_on = is_reduced_motion_on
	duplicate_settings.log_filters = log_filters.duplicate()
	duplicate_settings.is_log_open_at_start = is_log_open_at_start
	duplicate_settings.playback_mode = playback_mode
	duplicate_settings.are_tile_hints_shown = are_tile_hints_shown
	duplicate_settings.detail_level = detail_level
	duplicate_settings.keyboard_bindings = keyboard_bindings.duplicate()
	duplicate_settings.controller_bindings = controller_bindings.duplicate()
	return duplicate_settings


## Returns these settings as a [SaveFile] envelope, ready for [method SaveFile.write].
func to_envelope() -> Dictionary:
	var core: Dictionary = {}
	for channel: Channel in _KEYS:
		core[_KEYS[channel]] = get_volume(channel)
	core[OPENING_SWAP_KEY] = is_opening_swap_on
	core[UNIT_INVENTORY_KEY] = is_unit_inventory_shown
	core[REDUCED_MOTION_KEY] = is_reduced_motion_on
	core[LOG_FILTERS_KEY] = Array(log_filters)
	core[LOG_OPEN_AT_START_KEY] = is_log_open_at_start
	core[PLAYBACK_MODE_KEY] = PLAYBACK_MODE_NAMES[playback_mode]
	core[TILE_HINTS_KEY] = are_tile_hints_shown
	core[DETAIL_LEVEL_KEY] = DETAIL_LEVEL_NAMES[detail_level]
	var bindings: Dictionary = {}
	for family: KeyBindings.Family in KeyBindings.FAMILY_KEYS:
		var saved: Dictionary = {}
		var overrides: Dictionary[StringName, String] = bindings_of(family)
		for action: StringName in overrides:
			saved[String(action)] = overrides[action]
		bindings[KeyBindings.FAMILY_KEYS[family]] = saved
	core[KEY_BINDINGS_KEY] = bindings
	return SaveFile.make_envelope(SCHEMA_VERSION, core)


## Fills these settings from [param envelope], migrating it to [constant SCHEMA_VERSION] first.
##
## Edits [param envelope] while migrating. Each volume is clamped to range; a missing value or one
## that isn't a number becomes [constant DEFAULT_VOLUME]. A missing or non-bool toggle, and a
## playback mode or detail level that names none, becomes its default; the log filters keep their
## known kinds once each ([method _read_log_filters]); the key bindings keep only what
## [method KeyBindings.repaired] keeps. On error the settings are unchanged.
## Returns [constant OK] or the [method SaveMigrations.run] error.
func load_envelope(envelope: Dictionary) -> Error:
	var err: Error = SaveMigrations.run(envelope, SCHEMA_VERSION, _migration_steps())
	if err != OK:
		return err

	var core: Dictionary = envelope[SaveFile.KEY_CORE]
	for channel: Channel in _KEYS:
		set_volume(channel, _read_volume(core.get(_KEYS[channel])))
	is_opening_swap_on = _read_bool(core.get(OPENING_SWAP_KEY), DEFAULT_OPENING_SWAP)
	is_unit_inventory_shown = _read_bool(
			core.get(UNIT_INVENTORY_KEY), DEFAULT_UNIT_INVENTORY_SHOWN
	)
	is_reduced_motion_on = _read_bool(core.get(REDUCED_MOTION_KEY), DEFAULT_REDUCED_MOTION)
	log_filters = _read_log_filters(core.get(LOG_FILTERS_KEY))
	is_log_open_at_start = _read_bool(core.get(LOG_OPEN_AT_START_KEY), DEFAULT_LOG_OPEN_AT_START)
	playback_mode = _read_name(
			core.get(PLAYBACK_MODE_KEY), PLAYBACK_MODE_NAMES, PlaybackMode.NORMAL
	) as PlaybackMode
	are_tile_hints_shown = _read_bool(core.get(TILE_HINTS_KEY), DEFAULT_TILE_HINTS)
	detail_level = _read_name(
			core.get(DETAIL_LEVEL_KEY), DETAIL_LEVEL_NAMES, DetailLevel.SHORT
	) as DetailLevel
	var bindings: Variant = core.get(KEY_BINDINGS_KEY)
	var families: Dictionary = bindings if typeof(bindings) == TYPE_DICTIONARY else {}
	keyboard_bindings = KeyBindings.repaired(
			families.get(KeyBindings.FAMILY_KEYS[KeyBindings.Family.KEYBOARD]),
			KeyBindings.Family.KEYBOARD
	)
	controller_bindings = KeyBindings.repaired(
			families.get(KeyBindings.FAMILY_KEYS[KeyBindings.Family.CONTROLLER]),
			KeyBindings.Family.CONTROLLER
	)
	return OK


# Sets bus bus_name to channel's volume, muted at 0 (the old build muted Master with the flag too).
func _apply_bus(bus_name: StringName, channel: Channel) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		push_error("SettingsData: no audio bus %s" % [bus_name])
		return
	AudioServer.set_bus_volume_db(index, get_volume_db(channel))
	AudioServer.set_bus_mute(index, get_volume(channel) == MIN_VOLUME)


# Fractional values round to the nearest step; anything that isn't a number is the default.
func _read_volume(value: Variant) -> int:
	match typeof(value):
		TYPE_INT:
			var whole: int = value
			return whole
		TYPE_FLOAT:
			var fractional: float = value
			return roundi(fractional)
	return DEFAULT_VOLUME


# Only a JSON bool counts; 0, 1, "true" or null give the default, as a mistyped volume does.
func _read_bool(value: Variant, fallback: bool) -> bool:
	if typeof(value) != TYPE_BOOL:
		return fallback
	var flag: bool = value
	return flag


# An array keeps each known kind once, in LOG_KINDS' order, an unknown entry dropped (a kind of a
# later build reads as hidden, never as an error); anything else shows every kind, the default.
func _read_log_filters(value: Variant) -> PackedStringArray:
	if typeof(value) != TYPE_ARRAY:
		return LOG_KINDS.duplicate()
	var entries: Array = value
	var shown: PackedStringArray = []
	for kind: String in LOG_KINDS:
		if entries.has(kind):
			shown.append(kind)
	return shown


# The key of names whose value is value; fallback for a value that names none or isn't a String.
func _read_name(value: Variant, names: Dictionary, fallback: int) -> int:
	if typeof(value) != TYPE_STRING:
		return fallback
	var found: Variant = names.find_key(value)
	if found == null:
		return fallback
	var key: int = found
	return key


# One step per schema version after 1, oldest first; see SaveMigrations.
static func _migration_steps() -> Array[Callable]:
	return [
		_add_opening_swap, _add_unit_inventory, _add_reduced_motion, _add_battle_settings,
		_add_key_bindings,
	]


# 1 -> 2: adds the opening-swap setting at its default. A value already there (a hand edit) is
# kept for load_envelope to read or repair.
static func _add_opening_swap(envelope: Dictionary) -> Error:
	var core: Variant = envelope.get(SaveFile.KEY_CORE)
	if not core is Dictionary:
		return ERR_INVALID_DATA
	var fields: Dictionary = core
	if not fields.has(OPENING_SWAP_KEY):
		fields[OPENING_SWAP_KEY] = DEFAULT_OPENING_SWAP
	return OK


# 2 -> 3: adds the unit inventory setting off. A value already there (a hand edit) is kept for
# load_envelope to read or repair.
static func _add_unit_inventory(envelope: Dictionary) -> Error:
	var core: Variant = envelope.get(SaveFile.KEY_CORE)
	if not core is Dictionary:
		return ERR_INVALID_DATA
	var fields: Dictionary = core
	if not fields.has(UNIT_INVENTORY_KEY):
		fields[UNIT_INVENTORY_KEY] = DEFAULT_UNIT_INVENTORY_SHOWN
	return OK


# 3 -> 4: adds the reduced motion setting off. A value already there (a hand edit) is kept for
# load_envelope to read or repair.
static func _add_reduced_motion(envelope: Dictionary) -> Error:
	var core: Variant = envelope.get(SaveFile.KEY_CORE)
	if not core is Dictionary:
		return ERR_INVALID_DATA
	var fields: Dictionary = core
	if not fields.has(REDUCED_MOTION_KEY):
		fields[REDUCED_MOTION_KEY] = DEFAULT_REDUCED_MOTION
	return OK


# 4 -> 5: adds the battle settings at their defaults: every log kind shown, the log collapsed at the
# start, normal playback, tile hints on, short details. Values already there (hand edits) are kept
# for load_envelope to read or repair.
static func _add_battle_settings(envelope: Dictionary) -> Error:
	var core: Variant = envelope.get(SaveFile.KEY_CORE)
	if not core is Dictionary:
		return ERR_INVALID_DATA
	var fields: Dictionary = core
	var defaults: Dictionary = {
		LOG_FILTERS_KEY: Array(LOG_KINDS),
		LOG_OPEN_AT_START_KEY: DEFAULT_LOG_OPEN_AT_START,
		PLAYBACK_MODE_KEY: PLAYBACK_MODE_NAMES[PlaybackMode.NORMAL],
		TILE_HINTS_KEY: DEFAULT_TILE_HINTS,
		DETAIL_LEVEL_KEY: DETAIL_LEVEL_NAMES[DetailLevel.SHORT],
	}
	for key: String in defaults:
		if not fields.has(key):
			fields[key] = defaults[key]
	return OK


# 5 -> 6: adds the key bindings with no overrides, every action on its project.godot binding. A
# value already there (a hand edit) is kept for load_envelope to repair.
static func _add_key_bindings(envelope: Dictionary) -> Error:
	var core: Variant = envelope.get(SaveFile.KEY_CORE)
	if not core is Dictionary:
		return ERR_INVALID_DATA
	var fields: Dictionary = core
	if not fields.has(KEY_BINDINGS_KEY):
		var empty: Dictionary = {}
		for family: KeyBindings.Family in KeyBindings.FAMILY_KEYS:
			empty[KeyBindings.FAMILY_KEYS[family]] = {}
		fields[KEY_BINDINGS_KEY] = empty
	return OK
