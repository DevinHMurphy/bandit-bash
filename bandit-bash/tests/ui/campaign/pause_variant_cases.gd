# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pause_variant_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The out-of-battle pause menu's variants, for tests/ui/campaign, the menu alone under the root
## at 1280×720 over real SaveService and CampaignService runs: solo (Paused, the floor line, no
## note), the co-op host (Menu, the note, Save & Quit asking first with the game's question), the
## client (Leave Match and Forfeit; Forfeit's dialog closing once confirmed, "Forfeiting..." with
## Forfeit greyed, a refusal on the status line), the save errors' lines solo and as the host,
## and no run (Quit to Menu, "No run in progress."). The battle's menu keeps its centred look.
## Nothing here changes scene: every save fails or is declined. Writes save files, so it runs
## only with a test user folder.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const MENU_SCENE: String = "res://ui/common/pause_menu.tscn"
const BOARD_KEY_SCENE: String = "res://ui/battle/key/board_key.tscn"
const BATTLE_THEME_PATH: String = "res://ui/theme/battle_theme.tres"

const SAVE_NUMBER: int = 3
const STEAM_IDS: Array[int] = [0x6111, 0x6222]
const RUN_SEED: int = 0x51A7E

# SeatDirectory.State.DROPPED and CONNECTED, as the host's seat change sends them.
const DROPPED: int = 1
const CONNECTED: int = 0

const NOTE_TEXT: String = "The game keeps running while this menu is open."
const SAVE_TITLE: String = "Save and end the match for everyone?"
const SAVE_QUESTION: String = (
		"Every player goes back to the main menu, and the run resumes from this save in the lobby."
)
const FORFEIT_TITLE: String = "Forfeit the run?"

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _relay: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the menus are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")
	_relay = root.get_node(^"NetRelay")


## Runs every case. Call only with a test user folder.
func run() -> void:
	_test_solo()
	_test_host()
	_test_client()
	_test_save_errors()
	_test_no_run()
	_test_battle_look()
	# The no-run case closed the run; a run still open goes back to the host seat before closing.
	if _service.get(&"session") != null:
		_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_root.get_tree().paused = false


func _test_solo() -> void:
	if not _start_solo():
		return
	var menu: PauseMenu = _add()
	menu.open_as(PauseMenu.Role.SOLO)
	var run: CampaignRunState = _session().run
	var where: String = "Floor %d / %d · progress saves at each stop" % [
		run.floor_number, run.graph.get_floor_count(),
	]
	_check.call("pause (solo): Paused, the floor line and seed, no note, the panel's look", (
			_title(menu) == "Paused"
			and _shown_buttons(menu) == ["Resume", "Options", "Save & Quit"]
			and menu.get_where_text() == where and not menu.get_seed_text().is_empty()
			and not menu.is_note_shown() and not menu.is_battle_look()
			and _root.get_tree().paused
	), "%s; '%s'" % [_shown_buttons(menu), menu.get_where_text()])
	menu.close()
	_remove(menu)


func _test_host() -> void:
	if not _start_coop():
		return
	var menu: PauseMenu = _add()
	menu.open_as(PauseMenu.Role.HOST)
	var note: Label = menu.get_node(^"%Note") as Label
	_check.call("pause (host): Menu, the game going on, the note", (
			_title(menu) == "Menu"
			and _shown_buttons(menu) == ["Resume", "Options", "Save & Quit"]
			and menu.is_note_shown() and note.text == NOTE_TEXT
			and not _root.get_tree().paused
	), "%s; '%s'" % [_shown_buttons(menu), note.text])
	_button(menu, &"SaveQuitButton").pressed.emit()
	var confirm: MenuConfirm = menu.get_save_quit_confirm()
	_check.call("pause (host): Save & Quit asks first, with the game's question", (
			confirm.visible and not menu.is_on_buttons() and menu.is_open()
			and confirm.get_title_text() == SAVE_TITLE
			and confirm.get_question_text() == SAVE_QUESTION
			and confirm.get_confirm_button().text == "Save & Quit"
	), "'%s' / '%s'" % [confirm.get_title_text(), confirm.get_question_text()])
	confirm.cancel()
	_check.call("pause (host): declined, the buttons again", (
			not confirm.visible and menu.is_on_buttons()
	))
	menu.close()
	_remove(menu)


func _test_client() -> void:
	if not _start_coop():
		return
	_service.call(&"set_local_seat", 1)
	var menu: PauseMenu = _add()
	menu.open_as(PauseMenu.Role.CLIENT)
	_check.call("pause (client): Resume, Options, Leave Match, Forfeit", (
			_shown_buttons(menu) == ["Resume", "Options", "Leave Match", "Forfeit"]
			and _title(menu) == "Menu" and menu.is_note_shown()
	), "%s" % [_shown_buttons(menu)])
	var forfeit: Button = _button(menu, &"ForfeitButton")
	forfeit.pressed.emit()
	var confirm: MenuConfirm = menu.get_forfeit_confirm()
	var asks: bool = confirm.visible and confirm.get_title_text() == FORFEIT_TITLE
	# Seat 0 dropped pauses the run, so the forfeit is refused and nothing leaves the run.
	_set_seat(0, DROPPED)
	confirm.get_confirm_button().pressed.emit()
	var status: String = menu.get_status_text()
	_set_seat(0, CONNECTED)
	_check.call("pause (client): Forfeit asks; confirmed, the dialog closes; the refusal shows", (
			asks and not confirm.visible and menu.is_on_buttons()
			and status == "Couldn't forfeit: paused." and not forfeit.disabled
	), "asks %s; '%s'" % [asks, status])
	menu.close()
	menu.set(&"_is_forfeiting", true)
	menu.open_as(PauseMenu.Role.CLIENT)
	_check.call("pause (client): a forfeit on its way reads \"Forfeiting...\", Forfeit greyed", (
			menu.get_status_text() == "Forfeiting..." and forfeit.disabled
	), "'%s' %s" % [menu.get_status_text(), forfeit.disabled])
	menu.set(&"_is_forfeiting", false)
	menu.close()
	_remove(menu)
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)


# A save that fails keeps the menu open with the game's line: solo the game isn't closed; as the
# host, after its question, the match goes on. The save file is closed under the open menu.
func _test_save_errors() -> void:
	if not _start_solo():
		return
	var menu: PauseMenu = _add()
	menu.open_as(PauseMenu.Role.SOLO)
	_saves.call(&"close_save_file")
	_button(menu, &"SaveQuitButton").pressed.emit()
	var solo: String = menu.get_status_text()
	menu.close()
	_check.call("pause (solo): a failed save says the game was not closed", (
			solo == "Couldn't save (%s). The game was not closed." % [
				error_string(ERR_UNCONFIGURED),
			]
			and menu.is_inside_tree()
	), "'%s'" % [solo])
	if not _start_coop():
		_remove(menu)
		return
	menu.open_as(PauseMenu.Role.HOST)
	_button(menu, &"SaveQuitButton").pressed.emit()
	_saves.call(&"close_save_file")
	menu.get_save_quit_confirm().get_confirm_button().pressed.emit()
	var host: String = menu.get_status_text()
	_check.call("pause (host): a failed save after the question says the match goes on", (
			host == "Couldn't save (%s). The match goes on." % [error_string(ERR_UNCONFIGURED)]
			and menu.is_open() and menu.is_on_buttons()
	), "'%s'" % [host])
	menu.close()
	_remove(menu)


func _test_no_run() -> void:
	_saves.call(&"close_save_file")
	var menu: PauseMenu = _add()
	menu.open_as(PauseMenu.Role.SOLO)
	_check.call("pause (no run): Quit to Menu last, \"No run in progress.\", no seed", (
			_shown_buttons(menu) == ["Resume", "Options", "Quit to Menu"]
			and menu.get_where_text() == "No run in progress."
			and menu.get_seed_text().is_empty()
	), "%s; '%s'" % [_shown_buttons(menu), menu.get_where_text()])
	menu.close()
	_remove(menu)


# With a board key (the battle's), the menu takes the battle's look: the battle theme on its
# buttons, the options beside them, each question a dialog over them with its own heading.
func _test_battle_look() -> void:
	var menu: PauseMenu = (load(MENU_SCENE) as PackedScene).instantiate() as PauseMenu
	menu.board_key_scene = load(BOARD_KEY_SCENE) as PackedScene
	_root.add_child(menu)
	var panel: Control = menu.get_node(^"%Panel") as Control
	var dialog_panel: Node = menu.get_node(^"%DialogPanel")
	var confirm: MenuConfirm = menu.get_save_quit_confirm()
	_check.call("pause (battle): the battle theme, Options beside, questions a dialog", (
			menu.is_battle_look()
			and panel.theme == load(BATTLE_THEME_PATH)
			and not panel.is_ancestor_of(menu.get_options_panel())
			and confirm.get_parent() == dialog_panel
			and confirm.get_title_text() == SAVE_TITLE
			and confirm.get_question_text() == SAVE_QUESTION
	), "%s" % [confirm.get_question_text()])
	_remove(menu)


func _start_solo() -> bool:
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var started: bool = err == OK and _session() != null and _session().run != null
	if not started:
		_check.call("pause: a solo run starts", false, error_string(err))
	return started


func _start_coop() -> bool:
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var ids: PackedInt64Array = []
	for steam_id: int in STEAM_IDS:
		ids.append(steam_id)
	var err: Error = _saves.call(&"start_new_multiplayer_run", ids)
	var started: bool = err == OK and _session() != null and _session().run != null
	if not started:
		_check.call("pause: a 2-seat host run starts", false, error_string(err))
	return started


func _add() -> PauseMenu:
	var menu: PauseMenu = (load(MENU_SCENE) as PackedScene).instantiate() as PauseMenu
	_root.add_child(menu)
	return menu


func _remove(menu: Node) -> void:
	_root.get_tree().paused = false
	_root.remove_child(menu)
	menu.free()


# Tells the NetRelay autoload seat's connection is now state, as the host's word would; Godot's
# solo peer stands in for the session meanwhile (as coop_pause_menu_cases.gd does).
func _set_seat(seat: int, state: int) -> void:
	var api: MultiplayerAPI = _relay.multiplayer
	var kept: MultiplayerPeer = api.multiplayer_peer
	if kept == null:
		api.multiplayer_peer = OfflineMultiplayerPeer.new()
	_relay.call(&"_seat_changed", seat, state, 0.0)
	if kept == null:
		api.multiplayer_peer = null
	for child: Node in _relay.get_children():
		if child is SeatWaitOverlay:
			(child as SeatWaitOverlay).refresh()


func _session() -> CampaignSession:
	return _service.get(&"session") as CampaignSession


func _button(menu: PauseMenu, node_name: StringName) -> Button:
	return menu.get_node("%%%s" % [node_name]) as Button


func _title(menu: PauseMenu) -> String:
	return (menu.get_node(^"%Title") as Label).text


# The texts of the menu's visible buttons, top to bottom.
func _shown_buttons(menu: PauseMenu) -> Array[String]:
	var shown: Array[String] = []
	for child: Node in menu.get_node(^"%Column").get_children():
		var button: Button = child as Button
		if button != null and button.visible:
			shown.append(button.text)
	return shown
