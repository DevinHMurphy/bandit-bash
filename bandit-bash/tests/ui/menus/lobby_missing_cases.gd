# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     lobby_missing_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## The resume lobby's missing players for tests/ui/menus/run_all.gd, on the real SteamNetwork
## hosting on the ENet dev transport in this process, a 3-seat multiplayer campaign loaded as the
## Main Menu loads it: a "<name>  ·  missing" line per campaign player not yet admitted, named by
## its seat ("Player N", never Steam's "[unknown]" or a raw id), redrawn with a late name; a
## joiner's member row replaces its missing line; the status and Resume's disabled state are as
## before, and no missing line takes focus. A staged name ([member CampaignLink.staged_names]) and the
## autoload's signal, emitted here, stand in for Steam's. Everything is undone: the lobby left, the
## dev link restored, the campaign unloaded. Saves nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"

const SteamNetworkScript = preload("res://scripts/autoload/steam_network.gd")

const LOBBY_SCENE: String = "res://ui/screens/lobby_screen.tscn"

# The dev transport's host flag, on any free port.
const HOST_FLAG: String = "--enet-host=0"

# The dev transport's stand-in Steam ids, its peer ids: the host's is always 1. The others are
# unlike their seats' numbers, so a raw id shown as "Player <id>" reads wrong.
const HOST_ID: int = 1
const SECOND_ID: int = 5
const THIRD_ID: int = 9

# A Steam account's id, as Steam's persona change carries one.
const STEAM_ID: int = 76561198000000207

const UNKNOWN_NAME: String = "[unknown]"
const LATE_NAME: String = "Kestrel"

const WAITING_TEXT: String = "Waiting for every player of the campaign to join."

var _check: Callable
var _root: Window = null
var _saves: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the lobby screen is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")


## Runs every case.
func run() -> void:
	if SteamNetwork.current_lobby_id != 0 or _saves.get(&"campaign") != null:
		_check.call("lobby missing: SteamNetwork is out of a lobby and no campaign is loaded", (
				false
		), "lobby %d" % [SteamNetwork.current_lobby_id])
		return
	_saves.set(&"campaign", _campaign())
	var kept: SteamNetworkScript._DevLink = SteamNetwork._dev_link
	var screen: Control = (load(LOBBY_SCENE) as PackedScene).instantiate() as Control
	_root.add_child(screen)
	SteamNetwork._dev_link = SteamNetworkScript._dev_link_of(PackedStringArray([HOST_FLAG]), true)
	SteamNetwork._on_scene_router_screen_changed(SceneRouter.Screen.LOBBY)
	if not SteamNetwork.has_active_session():
		_check.call("lobby missing: the dev host starts", false)
		_end(screen, kept)
		return
	CampaignLink.staged_names = {1: UNKNOWN_NAME}
	_announce()
	var first: PackedStringArray = _missing(screen)
	var start: Button = screen.get_node(^"%StartButton")
	var status: String = (screen.get_node(^"%Status") as Label).text
	_check.call("lobby missing: a line per player not joined, Player N by seat", (
			first == PackedStringArray(["Player 2  ·  missing", "Player 3  ·  missing"])
	), str(first))
	_check.call("lobby missing: the status still waits and Resume stays disabled", (
			status.ends_with(WAITING_TEXT) and start.disabled
			and start.text == "Resume Campaign"
	), "%s; disabled %s" % [status, start.disabled])
	_check.call("lobby missing: no missing line takes focus", _are_unfocusable(screen))

	CampaignLink.staged_names = {1: UNKNOWN_NAME, 2: LATE_NAME}
	_announce()
	var late: PackedStringArray = _missing(screen)
	_check.call("lobby missing: a late name redraws its line", (
			late == PackedStringArray(["Player 2  ·  missing", "Kestrel  ·  missing"])
	), str(late))

	_add_second_member()
	var joined: PackedStringArray = _missing(screen)
	var rows: PackedStringArray = _member_rows(screen)
	_check.call("lobby missing: a joiner's row replaces its missing line", (
			joined == PackedStringArray(["Kestrel  ·  missing"])
			and rows == PackedStringArray([
				"Player 1 (host)  ·  Not ready  ·", "Player 2  ·  Not ready  ·",
			])
			and start.disabled
	), "%s; %s" % [joined, rows])
	var shown: String = "\n".join(first + late + joined + rows)
	_check.call("lobby missing: no line shows Steam's [unknown] or a raw id", (
			not shown.contains(UNKNOWN_NAME)
			and not shown.contains("Player %d" % [SECOND_ID])
			and not shown.contains("Player %d" % [THIRD_ID])
	), shown)
	_end(screen, kept)


# A multiplayer campaign of three seats, each player's Steam id the dev transport's stand-in.
func _campaign() -> CampaignData:
	var campaign: CampaignData = CampaignData.create_solo(1)
	campaign.mode = CampaignData.Mode.MULTIPLAYER
	campaign.players[0].steam_id = str(HOST_ID)
	for seat: int in [1, 2]:
		var player: CampaignData.PlayerRun = CampaignData.PlayerRun.new()
		player.seat = seat
		player.steam_id = str(SECOND_ID if seat == 1 else THIRD_ID)
		campaign.players.append(player)
	return campaign


# Seat 1's player in the host's list, as its admission adds one, sent as the host sends it. The
# packed lists are copied out and set back, as appending to a property's copy changes nothing.
func _add_second_member() -> void:
	var peer_ids: PackedInt64Array = SteamNetwork._member_peer_ids
	var steam_ids: PackedInt64Array = SteamNetwork._member_steam_ids
	var ready_flags: PackedByteArray = SteamNetwork._member_ready
	var commanders: PackedStringArray = SteamNetwork._member_commanders
	peer_ids.append(SECOND_ID)
	steam_ids.append(SECOND_ID)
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


# Leaves the lobby, restores the dev link, unloads the campaign and frees the screen.
func _end(screen: Control, kept: SteamNetworkScript._DevLink) -> void:
	SteamNetwork.leave_lobby()
	SteamNetwork._dev_link = kept
	_root.remove_child(screen)
	screen.free()
	_saves.set(&"campaign", null)
	CampaignLink.staged_names.clear()


# The missing lines, in list order: the member list's own labels; the rows being rebuilt are left
# out.
static func _missing(screen: Control) -> PackedStringArray:
	var found: PackedStringArray = []
	for child: Node in screen.get_node(^"%MembersList").get_children():
		if child is Label and not child.is_queued_for_deletion():
			found.append((child as Label).text)
	return found


# Each member row's label, in list order; the rows being rebuilt are left out.
static func _member_rows(screen: Control) -> PackedStringArray:
	var found: PackedStringArray = []
	for row: Node in screen.get_node(^"%MembersList").get_children():
		if row is Label or row.is_queued_for_deletion() or row.get_child_count() == 0:
			continue
		var label: Label = row.get_child(0) as Label
		if label != null:
			found.append(label.text)
	return found


# Whether every missing line is out of the focus order.
static func _are_unfocusable(screen: Control) -> bool:
	for child: Node in screen.get_node(^"%MembersList").get_children():
		if child is Label and (child as Label).focus_mode != Control.FOCUS_NONE:
			return false
	return true
