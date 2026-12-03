# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     net_contract.gd
# Author:
# Created:  November 19, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name NetContract
extends RefCounted
## The build fingerprint a host compares at admission: peers must be one build, since RPCs travel
## by method index and readers refuse what they don't know. A mismatch is refused as another build.
##
## [method fingerprint] covers the game version, the network format ([method format_parts]: the
## wire enums and patterns, the snapshot and run section formats, every command's wire name, every
## autoload's RPCs with their arguments, the relay's notice kinds and pack format, the protocol
## revision) and the content ([method content_digest] of [constant CONTENT_ROOTS]). All but the
## revision is computed: a new fact kind, command or RPC, changed arguments or an edited data file
## change it with no edit here. [b]Bump [constant PROTOCOL_REVISION][/b] with any change to how
## co-op talks that leaves those alone: what a message means, who routes, a ready gate's rules.
## A new wire enum or pattern joins [method format_parts]; a command base, [constant COMMAND_BASES].
##
## @tutorial(Net transport plan): docs/plans/2026-11-19-net-transport.md

## How co-op talks, where no computed part shows it: messages' meanings, routing and the ready
## gates' rules. Bumped by hand with any change to them (see the class doc), so two builds that
## would misread each other are refused at the lobby.
const PROTOCOL_REVISION: int = 11

## The folders whose every file the content digest covers: clients mirror rules with their own
## content, so different content desyncs silently.
const CONTENT_ROOTS: PackedStringArray = ["res://data/", "res://maps/"]

## Classes whose descendants under [constant SCRIPTS_ROOT] travel by their [code]WIRE_TYPE[/code]
## constant: the combat commands and the campaign and event commands.
const COMMAND_BASES: PackedStringArray = ["Command", "CampaignCommand"]

## Only classes in this folder count as command types: test fixtures elsewhere are never sent.
const SCRIPTS_ROOT: String = "res://scripts/"

# An exported build keeps a converted resource as a binary file and leaves this pointer at the
# original path, so the digest follows it to the content.
const _REMAP_SUFFIX: String = ".remap"
const _REMAP_SECTION: String = "remap"
const _REMAP_KEY: String = "path"

# Files and folders whose name starts with this are left out of the digest on every platform:
# .gitkeep placeholders and other tool files, which an export drops and some systems hide.
const _DOT_PREFIX: String = "."

# Text resources, which the digest hashes as _canonical_text() gives them. Every other file, and
# a remapped one, is hashed as stored.
const _TEXT_RESOURCE_EXTENSIONS: PackedStringArray = ["tres", "tscn"]

# A uid attribute on a text resource's header or ext_resource line (group 1 is the line before
# it). The editor adds one on resave, a scene's at random, so it differs between machines; the
# ext_resource's path beside it still counts. A uid anywhere else is content.
const _UID_ATTRIBUTE_PATTERN: String = (
		"(?m)^(\\[(?:gd_scene|gd_resource|ext_resource)\\b[^\\n]*?) uid=\"uid://[^\"]*\""
)

# The snapshot format constant CombatSession and CombatEncounter each declare.
const _SNAPSHOT_FORMAT_CONSTANT: String = "_SNAPSHOT_FORMAT"

# The NetRelay autoload's script and its notice kinds enum, read through its constant map.
const _RELAY_PATH: String = "res://scripts/autoload/net_relay.gd"
const _NOTICE_KINDS_CONSTANT: String = "NoticeKind"
const _PACK_FORMAT_CONSTANT: String = "_PACK_FORMAT"

# The key each RPC's arguments are added under in its config entry.
const _ARGUMENTS_KEY: String = "args"

static var _fingerprint: int = 0
static var _has_fingerprint: bool = false
static var _build_usec: int = 0
static var _parts: Dictionary[String, String] = {}
static var _uid_attribute: RegEx = RegEx.create_from_string(_UID_ATTRIBUTE_PATTERN)


## This build's fingerprint, computed on the first call and kept for the process.
## [code]SteamNetwork[/code] calls it at boot, so the content hash never stalls a join.
static func fingerprint() -> int:
	if not _has_fingerprint:
		var started: int = Time.get_ticks_usec()
		var parts: Dictionary = format_parts()
		_parts = {
			"version": SaveFile.get_running_version(),
			"format": format_hash(parts),
			"content": content_digest(CONTENT_ROOTS),
		}
		_fingerprint = combine(_parts["version"], parts, _parts["content"])
		_build_usec = Time.get_ticks_usec() - started
		_has_fingerprint = true
	return _fingerprint


## The three parts [method fingerprint] combines, for the boot log: [code]"version"[/code],
## [code]"format"[/code] ([method format_hash] of [method format_parts]) and [code]"content"[/code]
## (the content digest). Two builds whose fingerprints differ differ in at least one, so two
## machines' logs show which. Computes the fingerprint first if it hasn't run.
static func fingerprint_parts() -> Dictionary[String, String]:
	fingerprint()
	var copy: Dictionary[String, String] = _parts.duplicate()
	return copy


## How long the first [method fingerprint] took, in microseconds; 0 before it ran.
static func build_usec() -> int:
	return _build_usec


## The fingerprint of [param version], the format [param parts] and the [param content] digest:
## the first 8 bytes of a SHA-256 over their canonical JSON, keys sorted. Pure.
static func combine(version: String, parts: Dictionary, content: String) -> int:
	var text: String = JSON.stringify(
			{"version": version, "format": parts, "content": content}, "", true
	)
	return text.sha256_buffer().decode_s64(0)


## An MD5 over [param parts]' canonical JSON, keys sorted, as [method combine] reads them: the
## format part a log line can show. Pure.
static func format_hash(parts: Dictionary) -> String:
	return JSON.stringify(parts, "", true).md5_text()


## The network format as plain values, each part under its own name: every wire enum (name to
## value), wire pattern and snapshot format, each run section's version by key and the events
## section's (a campaign batch carries the run in their shape), the command wire names
## ([method command_wire_types]), the autoloads' RPCs ([method rpc_configs]),
## [code]NetRelay[/code]'s notice kinds and the format of its packed messages, and
## [constant PROTOCOL_REVISION].
static func format_parts() -> Dictionary:
	return {
		"NetContract.protocol_revision": PROTOCOL_REVISION,
		"CombatFact.Kind": CombatFact.Kind,
		"CombatFact.Source": CombatFact.Source,
		"CombatFact.CombatSide": CombatFact.CombatSide,
		"CombatFact.DamageType": CombatFact.DamageType,
		"CombatFact.Flag": CombatFact.Flag,
		"CombatFact.WIRE_PATTERN": CombatFact.WIRE_PATTERN,
		"CampaignFact.Kind": CampaignFact.Kind,
		"CampaignFact.WIRE_PATTERN": CampaignFact.WIRE_PATTERN,
		"LobbyAdmission.Refusal": LobbyAdmission.Refusal,
		"SeatDirectory.State": SeatDirectory.State,
		"CombatSession.snapshot_format": _snapshot_format(CombatSession),
		"CombatEncounter.snapshot_format": _snapshot_format(CombatEncounter),
		"RunSaveSections.versions": _run_section_versions(),
		"EventSaveSection.version": EventSaveSection.VERSION,
		"commands": command_wire_types(),
		"rpc": rpc_configs(),
		"NetRelay.NoticeKind": _notice_kinds(),
		"NetRelay.pack_format": _pack_format(),
	}


## Every command type's wire name, by class name: each global class under
## [constant SCRIPTS_ROOT] descending from a [constant COMMAND_BASES] class that declares a
## [code]WIRE_TYPE[/code] constant.
static func command_wire_types() -> Dictionary[String, String]:
	var bases: Dictionary[String, String] = {}
	var paths: Dictionary[String, String] = {}
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		bases[entry["class"] as String] = entry["base"] as String
		paths[entry["class"] as String] = entry["path"] as String
	var found: Dictionary[String, String] = {}
	for class_id: String in bases:
		if not paths[class_id].begins_with(SCRIPTS_ROOT) or not _descends(class_id, bases):
			continue
		var script: Script = load(paths[class_id]) as Script
		if script == null:
			push_error("NetContract: a command script can't load - %s" % [paths[class_id]])
			continue
		var constants: Dictionary = script.get_script_constant_map()
		if constants.has("WIRE_TYPE"):
			found[class_id] = str(constants["WIRE_TYPE"])
	found.sort()
	return found


## Every autoload's [method Script.get_rpc_config], by autoload name, each method's entry with its
## arguments added under [code]"args"[/code] ([code][name, type, hint string][/code] each); an
## autoload that isn't a script with RPCs adds nothing. RPCs are indexed by method name in sorted
## order and decode their arguments by position, so both are what peers must share.
static func rpc_configs() -> Dictionary[String, Variant]:
	var configs: Dictionary[String, Variant] = {}
	for property: Dictionary in ProjectSettings.get_property_list():
		var key: String = property["name"]
		if not key.begins_with("autoload/"):
			continue
		var path: String = (ProjectSettings.get_setting(key) as String).trim_prefix("*")
		var script: Script = load(path) as Script
		if script == null:
			continue
		var config: Variant = script.get_rpc_config()
		if config is Dictionary and not (config as Dictionary).is_empty():
			configs[key.trim_prefix("autoload/")] = _with_arguments(config as Dictionary, script)
	configs.sort()
	return configs


## An MD5 over every file under [param roots] but dotfiles and dot-folders: each file's path in
## its root, the root's index and the file's MD5, sorted. What the OS calls hidden doesn't count.
## A [code].tres[/code] or [code].tscn[/code] is hashed with LF endings and no uid attributes on
## its header and ext_resource lines (churn from resaves and checkouts). A [code].remap[/code]
## pointer counts as the file it names, hashed as stored, under the original name. An export
## matches an editor run only while [code]project.godot[/code] keeps text resources as text in
## exports ([code]editor/export/convert_text_resources_to_binary[/code] off; a net case checks).
static func content_digest(roots: PackedStringArray) -> String:
	var lines: PackedStringArray = []
	for i: int in roots.size():
		_digest_folder(roots[i], "", i, lines)
	lines.sort()
	return "\n".join(lines).md5_text()


# Adds one line per file under root/relative, at any depth, to lines.
static func _digest_folder(
		root: String, relative: String, root_index: int, lines: PackedStringArray
) -> void:
	var folder: String = root.path_join(relative)
	var dir: DirAccess = DirAccess.open(folder)
	if dir == null:
		push_error("NetContract: a content folder is missing - %s (%s)" % [
			folder, error_string(DirAccess.get_open_error()),
		])
		return
	dir.include_hidden = true
	for file: String in _listed(dir.get_files()):
		var listed: String = relative.path_join(file)
		var path: String = folder.path_join(file)
		var md5: String = ""
		if file.ends_with(_REMAP_SUFFIX):
			listed = listed.trim_suffix(_REMAP_SUFFIX)
			md5 = FileAccess.get_md5(_remap_target(path))
		elif _TEXT_RESOURCE_EXTENSIONS.has(file.get_extension().to_lower()):
			md5 = _canonical_text(path).md5_text()
		else:
			md5 = FileAccess.get_md5(path)
		lines.append("%d:%s=%s" % [root_index, listed, md5])
	for child: String in _listed(dir.get_directories()):
		_digest_folder(root, relative.path_join(child), root_index, lines)


# names without those starting with _DOT_PREFIX, sorted. The digest lists folders with hidden
# entries included and drops dot names itself, since which entries count as hidden differs by
# platform: macOS hides every dotfile, Windows only a file with the hidden attribute.
static func _listed(names: PackedStringArray) -> PackedStringArray:
	var kept: PackedStringArray = []
	for entry: String in names:
		if not entry.begins_with(_DOT_PREFIX):
			kept.append(entry)
	kept.sort()
	return kept


# The text resource at path with LF line endings and no uid attributes (_UID_ATTRIBUTE_PATTERN);
# empty, loudly, when it can't be read.
static func _canonical_text(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("NetContract: a content file can't be read - %s (%s)" % [
			path, error_string(FileAccess.get_open_error()),
		])
		return ""
	var text: String = file.get_as_text().replace("\r\n", "\n")
	return _uid_attribute.sub(text, "$1", true)


# The file a remap pointer at path names, or path itself when it names none.
static func _remap_target(path: String) -> String:
	var remap: ConfigFile = ConfigFile.new()
	if remap.load(path) != OK:
		push_error("NetContract: a remap can't be read - %s" % [path])
		return path
	var target: String = str(remap.get_value(_REMAP_SECTION, _REMAP_KEY, ""))
	if target.is_empty():
		push_error("NetContract: a remap names no file - %s" % [path])
		return path
	return target


# The private _SNAPSHOT_FORMAT of script, read through its constant map: it guards dumped data,
# still bumps by hand, and has no public accessor. A rename fails here loudly, never silently.
static func _snapshot_format(script: Script) -> int:
	var constants: Dictionary = script.get_script_constant_map()
	if not constants.has(_SNAPSHOT_FORMAT_CONSTANT):
		push_error("NetContract: no snapshot format - %s" % [script.resource_path])
		return -1
	return constants[_SNAPSHOT_FORMAT_CONSTANT] as int


# Each run section's version by its key, sorted.
static func _run_section_versions() -> Dictionary[String, int]:
	var sections: RunSaveSections = RunSaveSections.new()
	var versions: Dictionary[String, int] = {
		sections.map.get_key(): sections.map.get_version(),
		sections.flow.get_key(): sections.flow.get_version(),
	}
	for section: RunSaveSections.SeatSection in sections.seat_sections:
		versions[section.get_key()] = section.get_version()
	versions.sort()
	return versions


# NetRelay's notice kinds (name to value), read from its script: an autoload has no class name,
# and a preload would make every script using this one compile the autoloads the relay names.
static func _notice_kinds() -> Dictionary:
	var script: Script = load(_RELAY_PATH) as Script
	if script == null or not script.get_script_constant_map().has(_NOTICE_KINDS_CONSTANT):
		push_error("NetContract: no notice kinds - %s" % [_RELAY_PATH])
		return {}
	return script.get_script_constant_map()[_NOTICE_KINDS_CONSTANT] as Dictionary


# The private format of NetRelay's packed messages, read as _notice_kinds() reads its enum; -1,
# loudly, when it is gone.
static func _pack_format() -> int:
	var script: Script = load(_RELAY_PATH) as Script
	if script == null or not script.get_script_constant_map().has(_PACK_FORMAT_CONSTANT):
		push_error("NetContract: no pack format - %s" % [_RELAY_PATH])
		return -1
	return script.get_script_constant_map()[_PACK_FORMAT_CONSTANT] as int


# config (an RPC config) with each method's arguments from script's method list added to its
# entry, so a changed signature changes the fingerprint as a changed mode does.
static func _with_arguments(config: Dictionary, script: Script) -> Dictionary:
	var arguments: Dictionary[String, Array] = {}
	for method: Dictionary in script.get_script_method_list():
		var listed: Array = []
		for argument: Dictionary in method["args"]:
			listed.append([argument["name"], argument["type"], argument["hint_string"]])
		arguments[method["name"] as String] = listed
	var combined: Dictionary = {}
	for method_name: Variant in config:
		var entry: Dictionary = (config[method_name] as Dictionary).duplicate()
		entry[_ARGUMENTS_KEY] = arguments.get(str(method_name), [])
		combined[method_name] = entry
	return combined


# Whether class_id has a COMMAND_BASES class among its ancestors in bases (class to base class).
static func _descends(class_id: String, bases: Dictionary[String, String]) -> bool:
	var current: String = bases.get(class_id, "")
	while not current.is_empty():
		if COMMAND_BASES.has(current):
			return true
		current = bases.get(current, "")
	return false
