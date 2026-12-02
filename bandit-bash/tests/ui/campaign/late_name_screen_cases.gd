# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     late_name_screen_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## Late Steam names on whole campaign screens, for tests/ui/campaign/run_all.gd: a 3-seat host run
## through the real SaveService and CampaignService, the local seat set to 1, at 1280×720. The
## starting heirloom screen's "Waiting for" line, and the Team view's notes on the map (a swap
## seat 0 proposed to seat 2) and at a Camp (seat 0's Feast), name seat 0's player as "Player 1"
## while Steam lacks the name and redraw it when the name arrives late: the Team rows in place,
## the focus kept. Each screen stops following when it leaves the tree, and a late name after it
## is freed logs no error. A staged name ([member CampaignLink.staged_names]) and the autoload's
## signal, emitted here, stand in for Steam's.
## Writes save files, so it runs only with a test user folder; it deletes user://saves/ before
## and after. It never names an autoload: they are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const Fixture = preload("res://tests/campaign/node_fixture.gd")
const NetCaseBase = preload("res://tests/net/net_case_base.gd")

const MAP_SCENE: String = "res://ui/campaign/campaign_map_screen.tscn"
const START_SCENE: String = "res://ui/campaign/starting_heirloom_screen.tscn"
const CAMP_SCENE: String = "res://ui/campaign/camp_screen.tscn"

# The save file the cases write, in the test user folder only.
const SAVE_NUMBER: int = 3
# Three made-up Steam ids, by seat.
const STEAM_IDS: Array[int] = [0x1111, 0x2222, 0x3333]
const LOCAL_SEAT: int = 1

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# A Steam account's id, as Steam's persona change carries one.
const STEAM_ID: int = 76561198000000206

# What Steam answers for seat 0's player before it has the name, and the name that arrives.
const UNKNOWN_NAME: String = "[unknown]"
const LATE_NAME: String = "Wren"

const HANDLER: StringName = &"_on_steam_network_member_name_changed"

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _steam: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screens are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")
	_steam = root.get_node(^"SteamNetwork")


## Runs every case. Call only with a test user folder.
func run() -> void:
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	if _new_run() != null:
		_test_starting_wait()
		_test_map_team()
		_test_camp_team()
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	CampaignLink.staged_names.clear()


# A new 3-seat host run, the local seat set to LOCAL_SEAT; every starting offer open.
func _new_run() -> CampaignSession:
	var ids: PackedInt64Array = []
	for steam_id: int in STEAM_IDS:
		ids.append(steam_id)
	var err: Error = _saves.call(&"start_new_multiplayer_run", ids)
	var session: CampaignSession = _session()
	var is_set: bool = session != null and _service.call(&"set_local_seat", LOCAL_SEAT)
	_check.call("late screens: a new 3-seat host run starts, the local seat 1", (
			err == OK and is_set and session.seats == PackedInt32Array([0, 1, 2])
	), error_string(err))
	return session if is_set else null


# Seat 1's offer taken while seats 0 and 2 choose: the line names both, seat 0 by its late name
# once it arrives; the view stays hidden.
func _test_starting_wait() -> void:
	var tag: String = "late screens: starting heirloom wait"
	var own: SeatRun = _session().run.seat_run(LOCAL_SEAT)
	var offer: StartingOffer = StartingOffer.pending(own)
	offer.is_resolved = true
	offer.store(own)
	var followers: int = _begin()
	var screen: Control = _add(START_SCENE)
	var line: Label = screen.call(&"get_waiting_line")
	var view: StartingOfferView = screen.call(&"get_view")
	var first: String = line.text
	_arrive()
	_check.call("%s: the line names Player N, then the name; nothing else redraws" % [tag], (
			first == "Waiting for Player 1 and Player 3."
			and line.text == "Waiting for Wren and Player 3."
			and line.visible and not view.visible
	), "%s -> %s" % [first, line.text])
	_leave(tag, screen, followers)
	offer.is_resolved = false
	offer.store(own)


# Seat 0 proposed a swap to seat 2: on the map, Team's row for seat 2 notes it by seat 0's name,
# then the late name, the rows and focus kept.
func _test_map_team() -> void:
	var tag: String = "late screens: map Team notes"
	var run: CampaignRunState = _session().run
	for seat: int in run.seat_numbers():
		run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	run.swap_proposals.append(UnitSwap.new(
			0, run.seat_run(0).army[0].instance_id, 2, run.seat_run(2).army[0].instance_id
	))
	var followers: int = _begin()
	var screen: Control = _add(MAP_SCENE)
	_press_key(KEY_CTRL)
	var army: ArmyView = screen.call(&"get_army_view")
	army.get_team_button().pressed.emit()
	var panel: TeamPanel = screen.call(&"get_team_panel")
	var rows: Array[TeammateRow] = panel.get_rows()
	if not panel.visible or rows.size() != 2:
		_check.call("%s: Team opens with a row per teammate" % [tag], false, str(rows.size()))
		_leave(tag, screen, followers)
		run.swap_proposals.clear()
		return
	var focused: Button = rows[1].get_name_button()
	focused.grab_focus()
	var first: String = rows[1].get_note_text()
	_arrive()
	var late: String = rows[1].get_note_text()
	_check.call("%s: seat 2's note names Player 1, then the name" % [tag], (
			first.contains("Player 1 proposed Player 1's ")
			and late == first.replace("Player 1", LATE_NAME)
			and rows[0].get_name_button().text.begins_with(LATE_NAME + " · Gold ")
	), "%s -> %s" % [first, late])
	_check.call("%s: the rows redraw in place, the focus kept" % [tag], (
			panel.get_rows() == rows and focused.has_focus() and panel.visible
	), "focus %s" % [_root.gui_get_focus_owner()])
	_leave(tag, screen, followers)
	run.swap_proposals.clear()


# Seat 0 feasted at a Camp: Team's row for seat 0 notes it by name, then the late name.
func _test_camp_team() -> void:
	var tag: String = "late screens: Camp Team notes"
	var session: CampaignSession = _session()
	Fixture.enter(session.run, CampaignGraph.NodeType.CAMP)
	var batch: CampaignBatch = _service.call(&"submit_command", FeastCommand.new(0))
	if batch == null or batch.is_rejected():
		_check.call("%s: seat 0 feasts" % [tag], false, (
				batch.rejected_reason if batch != null else "no batch"
		))
		return
	var followers: int = _begin()
	var screen: Control = _add(CAMP_SCENE)
	(screen.call(&"get_team_button") as Button).pressed.emit()
	var panel: TeamPanel = screen.call(&"get_team_panel")
	var rows: Array[TeammateRow] = panel.get_rows()
	if not panel.visible or rows.is_empty() or rows[0].shown_seat != 0:
		_check.call("%s: Team opens on seat 0's row" % [tag], false, str(rows.size()))
		_leave(tag, screen, followers)
		return
	var focused: Button = rows[0].get_name_button()
	focused.grab_focus()
	var first: String = rows[0].get_note_text()
	_arrive()
	_check.call("%s: the note names Player 1, then the name, the rows and focus kept" % [tag], (
			first.contains("Player 1 chose Feast.")
			and rows[0].get_note_text() == first.replace("Player 1", LATE_NAME)
			and panel.get_rows() == rows and focused.has_focus()
	), "%s -> %s" % [first, rows[0].get_note_text()])
	_leave(tag, screen, followers)


# Starts a case: Steam doesn't have seat 0's name yet (staged as it answers then). Returns how many
# listeners follow names before the case adds any.
func _begin() -> int:
	CampaignLink.staged_names = {0: UNKNOWN_NAME}
	return _followers()


# Steam has seat 0's name at last: staged, and announced as Steam's persona change would be.
func _arrive() -> void:
	CampaignLink.staged_names = {0: LATE_NAME}
	_steam.emit_signal(&"member_name_changed", STEAM_ID)


# Removes screen from the tree, checks it no longer follows names, then frees it between two more
# late names, checking neither logs an error and no connection is left beyond followers.
func _leave(tag: String, screen: Node, followers: int) -> void:
	_root.remove_child(screen)
	var is_following: bool = _steam.is_connected(
			&"member_name_changed", Callable(screen, HANDLER)
	)
	var catcher: NetCaseBase.ErrorCatcher = NetCaseBase.ErrorCatcher.new()
	OS.add_logger(catcher)
	_steam.emit_signal(&"member_name_changed", STEAM_ID)
	screen.free()
	_steam.emit_signal(&"member_name_changed", STEAM_ID)
	OS.remove_logger(catcher)
	CampaignLink.staged_names.clear()
	var errors: PackedStringArray = catcher.get_errors()
	_check.call("%s: stops following out of the tree; freed, a late name logs no error" % [tag], (
			not is_following and errors.is_empty() and _followers() == followers
	), "following %s, connections %d of %d, errors %s" % [
		is_following, _followers(), followers, errors,
	])


# How many listeners follow late names now.
func _followers() -> int:
	return _steam.get_signal_connection_list(&"member_name_changed").size()


func _session() -> CampaignSession:
	return _service.get(&"session") as CampaignSession


# scene instanced into the root at SCREEN_SIZE, anchored top-left, laid out.
func _add(path: String) -> Control:
	var scene: PackedScene = load(path)
	var screen: Control = scene.instantiate()
	_root.add_child(screen)
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen.size = SCREEN_SIZE
	_lay_out(screen)
	return screen


# Sorts the screen's containers twice, parents first, as a frame's deferred sort would.
func _lay_out(screen: Control) -> void:
	for _pass: int in 2:
		for node: Node in screen.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)
