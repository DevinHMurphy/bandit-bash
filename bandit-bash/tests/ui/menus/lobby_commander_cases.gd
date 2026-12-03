# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     lobby_commander_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## The lobby's commander chips for tests/ui/menus/run_all.gd, on the real SteamNetwork hosting on
## the ENet dev transport in this process, with a second member added to its list as the host's
## admission would add it: each row's chip shows its member's pick, the own row's as the Commander
## button; the button opens the picker over the screen (hints COMMANDER, carousel focused, on the
## own pick) and a choice by keys goes through set_commander and comes back on the chip; a second
## member's pick, different and then equal, redraws the chips; Ready disables the button with its
## reason and taking it back enables it; a resume lobby disables it with its own reason and shows
## the saved picks. Everything is undone: the lobby left, the dev link and the campaign restored.
## Saves nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"

const SteamNetworkScript = preload("res://scripts/autoload/steam_network.gd")

const LOBBY_SCENE: String = "res://ui/screens/lobby_screen.tscn"

# The dev transport's host flag, on any free port.
const HOST_FLAG: String = "--enet-host=0"

const SERJEANT: String = "serjeant"
const IRON_VIPER: String = "iron_viper"
const BERSERKER: String = "berserker"

# The stand-in second member: its peer id and, on the dev transport, its Steam id.
const SECOND_PEER: int = 2

# The host's stand-in Steam id on the dev transport: its peer id.
const HOST_STEAM_ID: int = 1

const READY_LOCK_TEXT: String = "Take back Ready to change your commander"
const RESUME_LOCK_TEXT: String = "This run already has its commanders"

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
		_check.call("lobby commanders: SteamNetwork is out of a lobby and no campaign is loaded", (
				false
		), "lobby %d" % [SteamNetwork.current_lobby_id])
		return
	_test_new_lobby()
	_test_resume_lobby()


func _test_new_lobby() -> void:
	var kept: SteamNetworkScript._DevLink = SteamNetwork._dev_link
	var screen: Control = _add_screen()
	_host()
	if not SteamNetwork.has_active_session():
		_check.call("lobby commanders: the dev host starts", false)
		_end(screen, kept)
		return
	_add_second_member()
	var chips: Array[LobbyCommanderChip] = _chips(screen)
	_check.call("lobby commanders: each row shows its member's pick; the own row is a button", (
			chips.size() == 2
			and chips[0].get_type_id() == SERJEANT
			and chips[1].get_type_id() == SERJEANT
			and chips[0].get_pick_button().visible
			and not chips[0].get_pick_button().disabled
			and chips[0].get_pick_button().text.contains("Serjeant")
			and not chips[1].get_pick_button().visible
			and chips[1].get_commander_name() == "Serjeant"
			and chips[1].get_sprite() != null
	), _describe(chips))

	chips[0].get_pick_button().pressed.emit()
	var overlay: Control = screen.get_node(^"%CommanderOverlay")
	var picker: CommanderPicker = screen.get_node(^"%CommanderPicker")
	var hints: ScreenHints = screen.get_node(^"%ScreenHints")
	_check.call("lobby commanders: the Commander button opens the picker over the screen", (
			overlay.visible
			and picker.get_carousel().has_focus()
			and picker.get_selected_type_id() == SERJEANT
			and picker.get_confirm_button().text == "Choose"
			and hints.get_hint_context() == &"COMMANDER"
	), "overlay %s, focus %s" % [overlay.visible, _root.gui_get_focus_owner()])

	_press_key(KEY_RIGHT)
	_press_key(KEY_ENTER)
	chips = _chips(screen)
	_check.call("lobby commanders: a choice calls set_commander and the chip shows it", (
			not overlay.visible
			and SteamNetwork.member_commander(HOST_STEAM_ID) == IRON_VIPER
			and chips[0].get_type_id() == IRON_VIPER
			and chips[0].get_pick_button().has_focus()
			and hints.get_hint_context() == &"MENU"
	), _describe(chips))

	chips[0].get_pick_button().pressed.emit()
	_press_key(KEY_ESCAPE)
	_check.call("lobby commanders: Esc closes the picker without a pick", (
			not overlay.visible and SteamNetwork.member_commander(HOST_STEAM_ID) == IRON_VIPER
	))

	SteamNetwork._set_member_commander(SECOND_PEER, BERSERKER)
	chips = _chips(screen)
	_check.call("lobby commanders: a second member's pick redraws the chips", (
			chips.size() == 2
			and chips[0].get_type_id() == IRON_VIPER
			and chips[1].get_type_id() == BERSERKER
			and chips[1].get_commander_name() == "Berserker"
	), _describe(chips))
	SteamNetwork._set_member_commander(SECOND_PEER, IRON_VIPER)
	chips = _chips(screen)
	_check.call("lobby commanders: two members may show the same commander", (
			chips[0].get_type_id() == IRON_VIPER and chips[1].get_type_id() == IRON_VIPER
	), _describe(chips))

	SteamNetwork.set_local_ready(true)
	chips = _chips(screen)
	chips[0].get_pick_button().pressed.emit()
	_check.call("lobby commanders: Ready disables the button and says why", (
			chips[0].get_pick_button().disabled
			and chips[0].get_reason_text() == READY_LOCK_TEXT
			and chips[0].get_pick_button().tooltip_text == READY_LOCK_TEXT
			and not overlay.visible
	), "%s; '%s'" % [_describe(chips), chips[0].get_reason_text()])
	SteamNetwork.set_local_ready(false)
	chips = _chips(screen)
	_check.call("lobby commanders: taking Ready back enables it again", (
			not chips[0].get_pick_button().disabled and chips[0].get_reason_text().is_empty()
	), _describe(chips))
	_end(screen, kept)


# A resume lobby takes no picks: the button is disabled with its reason, and each chip shows the
# campaign's saved commander.
func _test_resume_lobby() -> void:
	var kept: SteamNetworkScript._DevLink = SteamNetwork._dev_link
	SaveService.campaign = CampaignData.create_multiplayer(
			0, PackedStringArray([str(HOST_STEAM_ID)]), PackedStringArray([BERSERKER])
	)
	var screen: Control = _add_screen()
	_host()
	var chips: Array[LobbyCommanderChip] = _chips(screen)
	_check.call("lobby commanders: a resume lobby disables the button and shows the saved pick", (
			chips.size() == 1
			and chips[0].get_type_id() == BERSERKER
			and chips[0].get_pick_button().disabled
			and chips[0].get_reason_text() == RESUME_LOCK_TEXT
	), "%s; '%s'" % [_describe(chips), "" if chips.is_empty() else chips[0].get_reason_text()])
	SaveService.campaign = null
	_end(screen, kept)


func _add_screen() -> Control:
	var scene: PackedScene = load(LOBBY_SCENE) as PackedScene
	var screen: Control = scene.instantiate() as Control
	_root.add_child(screen)
	return screen


# Hosts on the dev transport as entering the lobby with the host flag does.
func _host() -> void:
	SteamNetwork._dev_link = SteamNetworkScript._dev_link_of(PackedStringArray([HOST_FLAG]), true)
	SteamNetwork._on_scene_router_screen_changed(SceneRouter.Screen.LOBBY)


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


func _end(screen: Control, kept: SteamNetworkScript._DevLink) -> void:
	SteamNetwork.leave_lobby()
	SteamNetwork._dev_link = kept
	_root.remove_child(screen)
	screen.free()


# The chips in the member list, in row order; the rows being rebuilt are left out.
static func _chips(screen: Control) -> Array[LobbyCommanderChip]:
	var found: Array[LobbyCommanderChip] = []
	for row: Node in screen.get_node(^"%MembersList").get_children():
		if row.is_queued_for_deletion():
			continue
		for child: Node in row.get_children():
			var chip: LobbyCommanderChip = child as LobbyCommanderChip
			if chip != null:
				found.append(chip)
	return found


static func _describe(chips: Array[LobbyCommanderChip]) -> String:
	var parts: PackedStringArray = []
	for chip: LobbyCommanderChip in chips:
		parts.append("%s%s" % [
			chip.get_type_id(), " (own, locked)" if chip.get_pick_button().disabled else "",
		])
	return ", ".join(parts)


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)
