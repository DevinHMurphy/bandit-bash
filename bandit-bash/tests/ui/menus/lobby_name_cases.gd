# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     lobby_name_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 5, 2026
# ==============================================================================

extends RefCounted
## The lobby's member names for tests/ui/menus/run_all.gd, on the real SteamNetwork hosting on the
## ENet dev transport in this process, with a second member added as the host's admission adds
## one: each row and the title name members as the run names their seats, "Player N" on the dev
## transport and for a name Steam lacks ("[unknown]" or blank), never Steam's placeholder; a name
## that arrives late redraws its row and the title, Ready and the chips kept. The screen stops
## following names out of the tree, and a late name after it is freed logs no error. A staged
## name ([member CampaignLink.staged_names]) and the autoload's signal, emitted here, stand in for
## Steam's. Everything is undone: the lobby left, the dev link restored. Saves nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"

const SteamNetworkScript = preload("res://scripts/autoload/steam_network.gd")
const NetCaseBase = preload("res://tests/net/net_case_base.gd")

const LOBBY_SCENE: String = "res://ui/screens/lobby_screen.tscn"

# The dev transport's host flag, on any free port.
const HOST_FLAG: String = "--enet-host=0"

# The stand-in second member: its peer id and, on the dev transport, its Steam id.
const SECOND_PEER: int = 2

# A Steam account's id, as Steam's persona change carries one.
const STEAM_ID: int = 76561198000000204

const UNKNOWN_NAME: String = "[unknown]"
const HOST_NAME: String = "Sam"
const LATE_NAME: String = "Wren"

const HANDLER: StringName = &"_on_steam_network_member_name_changed"

var _check: Callable
var _root: Window = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the lobby screen is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	if SteamNetwork.current_lobby_id != 0 or SaveService.campaign != null:
		_check.call("lobby names: SteamNetwork is out of a lobby and no campaign is loaded", (
				false
		), "lobby %d" % [SteamNetwork.current_lobby_id])
		return
	var kept: SteamNetworkScript._DevLink = SteamNetwork._dev_link
	var followers: int = SteamNetwork.member_name_changed.get_connections().size()
	var screen: Control = (load(LOBBY_SCENE) as PackedScene).instantiate() as Control
	_root.add_child(screen)
	SteamNetwork._dev_link = SteamNetworkScript._dev_link_of(PackedStringArray([HOST_FLAG]), true)
	SteamNetwork._on_scene_router_screen_changed(SceneRouter.Screen.LOBBY)
	if not SteamNetwork.has_active_session():
		_check.call("lobby names: the dev host starts", false)
		_end(screen, kept, followers)
		return
	_add_second_member()
	var dev: PackedStringArray = _rows(screen)
	var dev_title: String = _title(screen)
	CampaignLink.staged_names = {1: UNKNOWN_NAME}
	_announce()
	var unknown: PackedStringArray = _rows(screen)
	CampaignLink.staged_names = {1: ""}
	_announce()
	var blank: PackedStringArray = _rows(screen)
	var waiting: PackedStringArray = [
		"Player 1 · Host · You · Not ready", "Player 2 · Not ready",
	]
	_check.call("lobby names: the dev transport and a name Steam lacks show Player N", (
			dev == waiting and unknown == waiting and blank == waiting
			and dev_title == "Player 1's Lobby"
	), "%s / %s / %s; %s" % [dev, unknown, blank, dev_title])

	SteamNetwork.set_local_ready(true)
	CampaignLink.staged_names = {0: HOST_NAME, 1: LATE_NAME}
	_announce()
	var late: PackedStringArray = _rows(screen)
	_check.call("lobby names: a late name redraws its row and the title, Ready and chips kept", (
			late == PackedStringArray(["Sam · Host · You · Ready", "Wren · Not ready"])
			and _title(screen) == "Sam's Lobby"
			and _chip_count(screen) == 2
	), "%s; %s" % [late, _title(screen)])
	_check.call("lobby names: no row shows Steam's [unknown]", (
			not "\n".join(dev + unknown + blank + late).contains(UNKNOWN_NAME)
	))
	_end(screen, kept, followers)


# A second member in the host's list, as its admission adds one, sent as the host sends it. The
# packed lists are copied out and set back, as appending to a property's copy changes nothing.
func _add_second_member() -> void:
	var peer_ids: PackedInt64Array = SteamNetwork._member_peer_ids
	var steam_ids: PackedInt64Array = SteamNetwork._member_steam_ids
	var ready_flags: PackedByteArray = SteamNetwork._member_ready
	var commanders: PackedStringArray = SteamNetwork._member_commanders
	peer_ids.append(SECOND_PEER)
	steam_ids.append(SECOND_PEER)
	ready_flags.append(0)
	commanders.append("")
	SteamNetwork._member_peer_ids = peer_ids
	SteamNetwork._member_steam_ids = steam_ids
	SteamNetwork._member_ready = ready_flags
	SteamNetwork._member_commanders = commanders
	SteamNetwork._broadcast_members()


# Steam's persona change for a member, as SteamNetwork announces it.
func _announce() -> void:
	SteamNetwork.member_name_changed.emit(STEAM_ID)


# Leaves the lobby, then checks the screen stops following names out of the tree, and that a late
# name before and after it is freed logs no error and leaves no connection beyond followers.
func _end(screen: Control, kept: SteamNetworkScript._DevLink, followers: int) -> void:
	SteamNetwork.leave_lobby()
	SteamNetwork._dev_link = kept
	_root.remove_child(screen)
	var is_following: bool = SteamNetwork.member_name_changed.is_connected(
			Callable(screen, HANDLER)
	)
	var catcher: NetCaseBase.ErrorCatcher = NetCaseBase.ErrorCatcher.new()
	OS.add_logger(catcher)
	_announce()
	screen.free()
	_announce()
	OS.remove_logger(catcher)
	CampaignLink.staged_names.clear()
	var connections: int = SteamNetwork.member_name_changed.get_connections().size()
	var errors: PackedStringArray = catcher.get_errors()
	_check.call("lobby names: stops following out of the tree; freed, a late name logs no error", (
			not is_following and errors.is_empty() and connections == followers
	), "following %s, connections %d of %d, errors %s" % [
		is_following, connections, followers, errors,
	])


# Each member row, in list order, as "<name> · <line under it> · <state>"; open seats are left out.
static func _rows(screen: Control) -> PackedStringArray:
	var found: PackedStringArray = []
	for row: LobbySeatRow in _seat_rows(screen):
		if row.is_open():
			continue
		var parts: PackedStringArray = [row.get_name_text()]
		if not row.get_sub_text().is_empty():
			parts.append(row.get_sub_text())
		parts.append(row.get_state_text())
		found.append(" · ".join(parts))
	return found


static func _seat_rows(screen: Control) -> Array[LobbySeatRow]:
	var rows: Array[LobbySeatRow] = []
	var got: Array = screen.call(&"get_rows")
	rows.assign(got)
	return rows


static func _title(screen: Control) -> String:
	return (screen.get_node(^"%Title") as Label).text


# The commander chips shown in member rows.
static func _chip_count(screen: Control) -> int:
	var count: int = 0
	for row: LobbySeatRow in _seat_rows(screen):
		if not row.is_open() and not row.get_chip().get_type_id().is_empty():
			count += 1
	return count
