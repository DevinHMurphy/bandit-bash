# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     lobby_state_cases.gd
# Author:
# Created:  December 5, 2026
# Modified: December 5, 2026
# ==============================================================================

extends RefCounted
## The lobby's states for tests/ui/menus/run_all.gd, on the real SteamNetwork: the start (Host
## Lobby, the code field and Join, the friends' games, Back, hints START, Steam's absence in the
## danger text when it is missing); the resume start (Host Resume Lobby alone, the campaign's
## players Missing); the join errors and the closed lobby as the status line, in the danger text
## (without Steam, Steam's line shows in their place, so the lobby's own line is read);
## and, hosting on the ENet dev transport, the lobby (hints LOBBY, no Back, open seats up to its
## size) with Ready by R and its label. Everything is undone: the lobby left, the dev link and the
## campaign restored. Saves nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"

const SteamNetworkScript = preload("res://scripts/autoload/steam_network.gd")

const LOBBY_SCENE: String = "res://ui/screens/lobby_screen.tscn"

# The dev transport's host flag, on any free port.
const HOST_FLAG: String = "--enet-host=0"

const START_TEXT: String = "Host a lobby, or join one with a lobby code or from a friend's game."
const STEAM_OFF_TEXT: String = "Steam is not available. Open Steam, then restart the game."
const CLOSED_TEXT: String = "The host closed the lobby."
const JOIN_FAILED_TEXT: String = "Could not join that lobby. Check the code and try again."
const OPEN_LINE: String = "Open · share the code or invite a friend"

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
		_check.call("lobby states: SteamNetwork is out of a lobby and no campaign is loaded", (
				false
		), "lobby %d" % [SteamNetwork.current_lobby_id])
		return
	_test_start()
	_test_errors()
	_test_resume_start()
	_test_lobby()


func _test_start() -> void:
	var screen: Control = _add_screen()
	var status: Label = screen.get_node(^"%Status")
	var host: Button = screen.get_node(^"%HostButton")
	var expected: String = START_TEXT if SteamManager.is_available else STEAM_OFF_TEXT
	_check.call("lobby states: the start shows Host Lobby, Join, friends' games and Back", (
			(screen.get_node(^"%Title") as Label).text == "Lobby"
			and status.text == expected
			and host.is_visible_in_tree() and host.text == "Host Lobby"
			and (screen.get_node(^"%JoinRow") as Control).is_visible_in_tree()
			and (screen.get_node(^"%FriendsPanel") as Control).is_visible_in_tree()
			and (screen.get_node(^"%BackButton") as Control).is_visible_in_tree()
			and not (screen.get_node(^"%Actions") as Control).is_visible_in_tree()
			and not (screen.get_node(^"%LeaveButton") as Control).is_visible_in_tree()
			and _hints(screen) == &"START"
	), "'%s'; hints %s" % [status.text, _hints(screen)])
	if not SteamManager.is_available:
		_check.call("lobby states: without Steam, Host and Join are off, the line in danger text", (
				host.disabled
				and (screen.get_node(^"%JoinButton") as Button).disabled
				and _is_danger(status)
				and _friends_text(screen) == STEAM_OFF_TEXT
		), "'%s'" % [_friends_text(screen)])
	_end(screen)


func _test_errors() -> void:
	var screen: Control = _add_screen()
	var status: Label = screen.get_node(^"%Status")
	screen.call(&"_on_steam_network_lobby_joined", false)
	var failed: String = _lobby_line(screen)
	var failed_danger: bool = _is_danger(status)
	screen.call(&"_on_steam_network_join_refused", LobbyAdmission.Refusal.VERSION_MISMATCH)
	var refused: String = _lobby_line(screen)
	screen.call(&"_on_steam_network_session_ended")
	var closed: String = _lobby_line(screen)
	_check.call("lobby states: join errors and a closed lobby read on the status line in danger", (
			failed == JOIN_FAILED_TEXT and failed_danger
			and refused == LobbyAdmission.describe(LobbyAdmission.Refusal.VERSION_MISMATCH)
			and closed == CLOSED_TEXT and _is_danger(status)
	), "'%s' / '%s' / '%s'" % [failed, refused, closed])
	_end(screen)


func _test_resume_start() -> void:
	SaveService.campaign = CampaignData.create_multiplayer(
			0, PackedStringArray(["11", "12"]), PackedStringArray(["serjeant", "berserker"])
	)
	var screen: Control = _add_screen()
	var host: Button = screen.get_node(^"%HostButton")
	var states: PackedStringArray = []
	for row: LobbySeatRow in _rows(screen):
		states.append(row.get_state_text())
	_check.call("lobby states: the resume start is Host Resume Lobby alone, players Missing", (
			host.is_visible_in_tree() and host.text == "Host Resume Lobby"
			and not (screen.get_node(^"%JoinRow") as Control).is_visible_in_tree()
			and not (screen.get_node(^"%FriendsPanel") as Control).is_visible_in_tree()
			and (screen.get_node(^"%Title") as Label).text == "Resume Campaign"
			and states == PackedStringArray(["Missing", "Missing"])
	), "%s; %s" % [host.text, states])
	SaveService.campaign = null
	_end(screen)


func _test_lobby() -> void:
	var kept: SteamNetworkScript._DevLink = SteamNetwork._dev_link
	var screen: Control = _add_screen()
	SteamNetwork._dev_link = SteamNetworkScript._dev_link_of(PackedStringArray([HOST_FLAG]), true)
	SteamNetwork._on_scene_router_screen_changed(SceneRouter.Screen.LOBBY)
	if not SteamNetwork.has_active_session():
		_check.call("lobby states: the dev host starts", false)
		SteamNetwork._dev_link = kept
		_end(screen)
		return
	var lines: PackedStringArray = []
	for row: LobbySeatRow in _rows(screen):
		lines.append(row.get_line())
	var expected: PackedStringArray = [
		"Player 1 · Host · You · Serjeant · Not ready",
		"Seat 2 · %s" % [OPEN_LINE], "Seat 3 · %s" % [OPEN_LINE], "Seat 4 · %s" % [OPEN_LINE],
	]
	_check.call("lobby states: in a lobby, the rows fill to its size with open seats", (
			lines == expected
			and (screen.get_node(^"%Title") as Label).text == "Player 1's Lobby"
			and (screen.get_node(^"%Status") as Label).text.ends_with(
					"Waiting for everyone to press Ready."
			)
			and not (screen.get_node(^"%BackButton") as Control).is_visible_in_tree()
			and (screen.get_node(^"%LeaveButton") as Control).is_visible_in_tree()
			and _hints(screen) == &"LOBBY"
	), "%s; hints %s" % [lines, _hints(screen)])

	var toggle: ReadyToggle = screen.get_node(^"%ReadyToggle")
	var before: String = toggle.text
	_press_key(KEY_R)
	var after: String = toggle.text
	var is_ready: bool = _rows(screen)[0].get_state_text() == "Ready"
	_check.call("lobby states: R presses Ready; the button reads Not ready and the row Ready", (
			before.begins_with("Ready") and after.begins_with("Not ready") and is_ready
			and (screen.get_node(^"%Status") as Label).text.ends_with("Everyone is ready.")
	), "%s -> %s" % [before, after])
	_press_key(KEY_R)
	_check.call("lobby states: R again takes Ready back", (
			toggle.text.begins_with("Ready")
			and _rows(screen)[0].get_state_text() == "Not ready"
	), toggle.text)
	SteamNetwork.leave_lobby()
	SteamNetwork._dev_link = kept
	_end(screen)


func _add_screen() -> Control:
	var screen: Control = (load(LOBBY_SCENE) as PackedScene).instantiate() as Control
	_root.add_child(screen)
	return screen


func _end(screen: Control) -> void:
	_root.remove_child(screen)
	screen.free()


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)


# The status line the lobby gives out of a lobby: the line shown, except that without Steam the
# Steam line takes its place on screen.
static func _lobby_line(screen: Control) -> String:
	if SteamManager.is_available:
		return (screen.get_node(^"%Status") as Label).text
	return screen.call(&"_get_lobby_status_text", false, false, "")


static func _rows(screen: Control) -> Array[LobbySeatRow]:
	var rows: Array[LobbySeatRow] = []
	var got: Array = screen.call(&"get_rows")
	rows.assign(got)
	return rows


static func _hints(screen: Control) -> StringName:
	return (screen.get_node(^"%ScreenHints") as ScreenHints).get_hint_context()


static func _is_danger(label: Label) -> bool:
	return label.get_theme_color(&"font_color").is_equal_approx(
			UiTokens.color(UiTokens.DANGER_TEXT)
	)


static func _friends_text(screen: Control) -> String:
	var shown: PackedStringArray = []
	for child: Node in screen.get_node(^"%FriendsList").get_children():
		var label: Label = child as Label
		if label != null and not label.is_queued_for_deletion():
			shown.append(label.text)
	return "\n".join(shown)
