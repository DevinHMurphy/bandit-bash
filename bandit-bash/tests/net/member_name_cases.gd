# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     member_name_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tests/net/net_case_base.gd"
## Late Steam names for tests/net/run_all.gd ([code]SteamNetwork[/code]'s member_name_changed):
## Steam's persona change for an admitted member of a Steam lobby is announced, whatever its
## flags; with no lobby, or on the ENet dev transport (whose names are fixed), nothing is, so the
## dev transport's names never redraw. Steam's own signal is emitted on its singleton, standing in
## for Steam; the autoload's lobby fields are set by hand and put back. An account in no lobby
## isn't driven here: telling it apart asks Steam for the lobby's members, which needs Steam.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

# An admitted member's Steam account.
const MEMBER_ID: int = 76561198000000301
# Stands in for a Steam lobby's id: any id but the dev transport's (1).
const STEAM_LOBBY_ID: int = 109775240000000001
# The dev transport's lobby id, and a client's peer id standing in for its Steam id there.
const DEV_LOBBY_ID: int = 1
const DEV_MEMBER_ID: int = 1837462

# The accounts announced since the last clear, in order.
var _heard: PackedInt64Array = []


## Runs every case, putting the autoload's lobby fields back after.
func run() -> void:
	var steam: Node = _root.get_node(^"SteamNetwork")
	var kept_lobby: int = steam.get(&"current_lobby_id")
	var kept_dev: bool = steam.get(&"_is_dev_session")
	var kept_members: PackedInt64Array = steam.get(&"_member_steam_ids")
	steam.connect(&"member_name_changed", _on_steam_network_member_name_changed)

	steam.set(&"current_lobby_id", 0)
	steam.set(&"_is_dev_session", false)
	steam.set(&"_member_steam_ids", PackedInt64Array())
	var alone: PackedInt64Array = _announced(MEMBER_ID, Steam.PERSONA_CHANGE_NAME)

	steam.set(&"current_lobby_id", DEV_LOBBY_ID)
	steam.set(&"_is_dev_session", true)
	steam.set(&"_member_steam_ids", PackedInt64Array([1, DEV_MEMBER_ID]))
	var dev: PackedInt64Array = _announced(DEV_MEMBER_ID, Steam.PERSONA_CHANGE_NAME)

	steam.set(&"current_lobby_id", STEAM_LOBBY_ID)
	steam.set(&"_is_dev_session", false)
	steam.set(&"_member_steam_ids", PackedInt64Array([MEMBER_ID]))
	var named: PackedInt64Array = _announced(MEMBER_ID, Steam.PERSONA_CHANGE_NAME)
	var first_set: PackedInt64Array = _announced(
			MEMBER_ID, Steam.PERSONA_CHANGE_NAME_FIRST_SET | Steam.PERSONA_CHANGE_AVATAR
	)

	steam.disconnect(&"member_name_changed", _on_steam_network_member_name_changed)
	steam.set(&"current_lobby_id", kept_lobby)
	steam.set(&"_is_dev_session", kept_dev)
	steam.set(&"_member_steam_ids", kept_members)

	_check("member names: Steam's persona change for a lobby member is announced, any flags", (
			named == PackedInt64Array([MEMBER_ID]) and first_set == PackedInt64Array([MEMBER_ID])
	), "%s, %s" % [named, first_set])
	_check("member names: nothing with no lobby, nor on the ENet dev transport", (
			alone.is_empty() and dev.is_empty()
	), "%s, %s" % [alone, dev])


# The accounts announced when Steam reports a persona change of steam_id with flags.
func _announced(steam_id: int, flags: int) -> PackedInt64Array:
	_heard.clear()
	Steam.emit_signal(&"persona_state_change", steam_id, flags)
	return _heard.duplicate()


func _on_steam_network_member_name_changed(steam_id: int) -> void:
	_heard.append(steam_id)
