# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     lobby_commander_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 9, 2026
# ==============================================================================

extends RefCounted
## The lobby's commanders for tests/ui/menus/run_all.gd, on the real SteamNetwork hosting on the
## ENet dev transport in this process, with a second member added to its list as the host's
## admission would add it: each row shows its member's pick; Change commander opens the picker over
## the screen (hints COMMANDER, carousel focused, on the own pick, New Run's page title and line,
## 32 from the top, one glow) with every pick marked: "N players" and both pips for a shared pick
## with "Also chosen by" under the portrait, "You" for the own pick alone, the chooser's name for
## another's; a pick another chose is never blocked; a choice by keys goes through set_commander
## and comes back on the row; Ready locks the button with its reason under it, and taking it back
## frees it; a resume lobby locks it with its own reason and shows the saved picks. Everything is
## undone: the lobby left, the dev link and the campaign restored. Saves nothing.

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

# The picker's margin above its header, as New Run's (new_run_screen.tscn). Units: base units.
const PICKER_TOP: int = 32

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
	var button: Button = screen.get_node(^"%CommanderButton")
	var overlay: Control = screen.get_node(^"%CommanderOverlay")
	var picker: CommanderPicker = screen.get_node(^"%CommanderPicker")
	var hints: ScreenHints = screen.get_node(^"%ScreenHints")
	_check.call("lobby commanders: each row shows its member's pick; Change commander is free", (
			_picks(screen) == PackedStringArray([SERJEANT, SERJEANT])
			and _rows(screen)[1].get_chip().get_commander_name() == "Serjeant"
			and _rows(screen)[1].get_chip().get_sprite() != null
			and button.visible and not button.disabled
			and hints.get_hint_context() == &"LOBBY"
	), str(_picks(screen)))

	button.pressed.emit()
	_check.call("lobby commanders: Change commander opens the picker over the screen", (
			overlay.visible
			and picker.get_carousel().has_focus()
			and picker.get_selected_type_id() == SERJEANT
			and picker.get_confirm_button().text == "Choose"
			and hints.get_hint_context() == &"COMMANDER"
			and screen.call(&"get_picker_line") == "Player 1's lobby · you are Player 1"
	), "overlay %s, focus %s, line '%s'" % [
		overlay.visible, _root.gui_get_focus_owner(), screen.call(&"get_picker_line"),
	])
	var title: Label = screen.get_node(^"%PickerTitle")
	var line: Label = screen.get_node(^"%PickerLine")
	var margin: MarginContainer = overlay.get_node(^"Margin")
	var glows: Array[Node] = overlay.find_children("*", "BackgroundGlow", true, false)
	_check.call("lobby commanders: the title a PageTitleLabel over its line, as on New Run", (
			title.theme_type_variation == &"PageTitleLabel"
			and title.text == "Choose your commander"
			and line.theme_type_variation == &"PageSubtitleLabel"
			and margin.get_theme_constant(&"margin_top") == PICKER_TOP
			and glows.size() == 1 and glows[0] == picker.get_detail().get_glow()
	), "%s / %s, %d glows" % [
		title.theme_type_variation, line.theme_type_variation, glows.size(),
	])
	var card: CommanderCard = _selected_card(picker)
	var chip: ChosenByChip = picker.get_chosen_by_chip()
	_check.call("lobby commanders: a pick two chose reads 2 players, both pips, Also chosen by", (
			card.get_mark_text() == "2 players"
			and card.get_pip_seats() == PackedInt32Array([0, 1])
			and chip.get_text() == "Also chosen by Player 2"
			and chip.get_seats() == PackedInt32Array([1])
	), "'%s' %s; '%s' %s" % [
		card.get_mark_text(), card.get_pip_seats(), chip.get_text(), chip.get_seats(),
	])

	_press_key(KEY_RIGHT)
	_press_key(KEY_ENTER)
	_check.call("lobby commanders: a choice calls set_commander and the row shows it", (
			not overlay.visible
			and SteamNetwork.member_commander(HOST_STEAM_ID) == IRON_VIPER
			and _picks(screen)[0] == IRON_VIPER
			and button.has_focus()
			and hints.get_hint_context() == &"LOBBY"
	), str(_picks(screen)))

	button.pressed.emit()
	card = _selected_card(picker)
	_check.call("lobby commanders: the own pick alone reads You, with no chip", (
			card.get_type_id() == IRON_VIPER
			and card.get_mark_text() == "You"
			and card.get_pip_seats() == PackedInt32Array([0])
			and chip.get_text().is_empty()
	), "'%s'; '%s'" % [card.get_mark_text(), chip.get_text()])
	_press_key(KEY_ESCAPE)
	_check.call("lobby commanders: Esc closes the picker without a pick", (
			not overlay.visible and SteamNetwork.member_commander(HOST_STEAM_ID) == IRON_VIPER
	))

	SteamNetwork._set_member_commander(SECOND_PEER, BERSERKER)
	_check.call("lobby commanders: a second member's pick redraws the rows", (
			_picks(screen) == PackedStringArray([IRON_VIPER, BERSERKER])
			and _rows(screen)[1].get_chip().get_commander_name() == "Berserker"
	), str(_picks(screen)))
	button.pressed.emit()
	_select(picker, BERSERKER)
	card = _selected_card(picker)
	_check.call("lobby commanders: another's pick reads their name, and is never blocked", (
			card.get_mark_text() == "Player 2"
			and card.get_pip_seats() == PackedInt32Array([1])
			and chip.get_text() == "Also chosen by Player 2"
			and not picker.get_confirm_button().disabled
	), "'%s'; '%s'" % [card.get_mark_text(), chip.get_text()])
	_press_key(KEY_ENTER)
	_check.call("lobby commanders: two members may choose the same commander", (
			_picks(screen) == PackedStringArray([BERSERKER, BERSERKER])
	), str(_picks(screen)))

	SteamNetwork.set_local_ready(true)
	button.pressed.emit()
	_check.call("lobby commanders: Ready locks Change commander and says why under it", (
			button.disabled
			and screen.call(&"get_lock_text") == READY_LOCK_TEXT
			and button.tooltip_text == READY_LOCK_TEXT
			and not overlay.visible
	), "disabled %s, '%s'" % [button.disabled, screen.call(&"get_lock_text")])
	SteamNetwork.set_local_ready(false)
	_check.call("lobby commanders: taking Ready back frees it again", (
			not button.disabled and (screen.call(&"get_lock_text") as String).is_empty()
	))
	_end(screen, kept)


# A resume lobby takes no picks: the button is locked with its reason, and each row shows the
# campaign's saved commander.
func _test_resume_lobby() -> void:
	var kept: SteamNetworkScript._DevLink = SteamNetwork._dev_link
	SaveService.campaign = CampaignData.create_multiplayer(
			0, PackedStringArray([str(HOST_STEAM_ID)]), PackedStringArray([BERSERKER])
	)
	var screen: Control = _add_screen()
	_host()
	var button: Button = screen.get_node(^"%CommanderButton")
	_check.call("lobby commanders: a resume lobby locks the button and shows the saved pick", (
			_picks(screen) == PackedStringArray([BERSERKER])
			and button.disabled
			and screen.call(&"get_lock_text") == RESUME_LOCK_TEXT
	), "%s; '%s'" % [_picks(screen), screen.call(&"get_lock_text")])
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


# Steps the picker's carousel until type_id is selected.
func _select(picker: CommanderPicker, type_id: String) -> void:
	for i: int in picker.get_carousel().get_cards().size() + 8:
		if picker.get_selected_type_id() == type_id:
			return
		picker.get_carousel().step(1)


# The member rows, in list order; open seats are left out.
static func _rows(screen: Control) -> Array[LobbySeatRow]:
	var all: Array[LobbySeatRow] = []
	var got: Array = screen.call(&"get_rows")
	all.assign(got)
	var members: Array[LobbySeatRow] = []
	for row: LobbySeatRow in all:
		if not row.is_open():
			members.append(row)
	return members


# Each member row's commander, in list order.
static func _picks(screen: Control) -> PackedStringArray:
	var found: PackedStringArray = []
	for row: LobbySeatRow in _rows(screen):
		found.append(row.get_chip().get_type_id())
	return found


static func _selected_card(picker: CommanderPicker) -> CommanderCard:
	for card: CommanderCard in picker.get_carousel().get_cards():
		if card.is_selected():
			return card
	return null


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)
