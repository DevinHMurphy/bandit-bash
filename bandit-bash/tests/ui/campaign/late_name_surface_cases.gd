# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     late_name_surface_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## Late Steam names on the campaign and event screens, for the ui/campaign suite: the route vote
## (open and drawn), the Camp and event team statuses, the event vote, the event outcome's
## "Waiting for" line, a Team view row, and the swap panel's rows, refusal and picker each show a
## teammate whose name Steam lacks as "Player N", and redraw it when the name arrives late, the
## swap panel and picker keeping their rows and focus. Each stops following when it leaves the
## tree, and a late name after it is freed logs no error and leaves no connection. A staged name
## ([member CampaignLink.staged_names]) and the autoload's signal, emitted here, stand in for
## Steam's. Autoloads are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const NetCaseBase = preload("res://tests/net/net_case_base.gd")
const EventScreenFixture = preload("res://tests/ui/events/event_screen_fixture.gd")
const EventFixture = preload("res://tests/events/event_fixture.gd")

const ROUTE_VOTE_SCENE: String = "res://ui/campaign/route_vote_status.tscn"
const CAMP_TEAM_SCENE: String = "res://ui/campaign/camp_team_status.tscn"
const SWAP_PANEL_SCENE: String = "res://ui/campaign/swap_panel.tscn"
const TEAMMATE_ROW_SCENE: String = "res://ui/campaign/teammate_row.tscn"

const RUN_SEED: int = 3034
const SEAT_COUNT: int = 3

# A Steam account's id, as Steam's persona change carries one.
const STEAM_ID: int = 76561198000000203

# What Steam answers for seat 1's player before it has the name, and the name that arrives.
const UNKNOWN_NAME: String = "[unknown]"
const LATE_NAME: String = "Wren"

const HANDLER: StringName = &"_on_steam_network_member_name_changed"

var _check: Callable
var _root: Window = null
var _steam: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where each surface is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_steam = root.get_node(^"SteamNetwork")


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	var made: CampaignSession = _map_session()
	_test_route_vote(made.run)
	_test_route_draw(made.run)
	_test_camp_team(made.run)
	_test_teammate_row(made.run)
	_test_swaps(made)
	made.close()
	_test_event_outcome()
	_test_event_vote()
	CampaignLink.staged_names.clear()


func _test_route_vote(run: CampaignRunState) -> void:
	var tag: String = "late names: route vote"
	var followers: int = _begin()
	var status: RouteVoteStatus = _instantiate(ROUTE_VOTE_SCENE) as RouteVoteStatus
	_root.add_child(status)
	status.show_vote(run, 0)
	var first: PackedStringArray = status.get_seat_lines()
	_arrive()
	var late: PackedStringArray = status.get_seat_lines()
	_check.call("%s: Player N until Steam has the name, then the name" % [tag], (
			first == PackedStringArray([
				"You: hasn't voted", "Player 2: hasn't voted", "Player 3: hasn't voted",
			])
			and late == PackedStringArray([
				"You: hasn't voted", "Wren: hasn't voted", "Player 3: hasn't voted",
			])
			and status.get_continue_button().visible
	), "%s -> %s" % [first, late])
	_leave(tag, status, followers)


func _test_route_draw(run: CampaignRunState) -> void:
	var tag: String = "late names: route draw"
	var followers: int = _begin()
	var status: RouteVoteStatus = _instantiate(ROUTE_VOTE_SCENE) as RouteVoteStatus
	_root.add_child(status)
	var drawn: int = run.next_nodes()[0] if not run.next_nodes().is_empty() else -1
	status.show_draw(run, 0, drawn)
	var heading: String = status.get_heading()
	_arrive()
	var late: PackedStringArray = status.get_seat_lines()
	_check.call("%s: the drawn moment redraws as a draw, the name in its line" % [tag], (
			status.is_drawing()
			and status.get_heading() == heading
			and not status.get_continue_button().visible
			and late.size() == SEAT_COUNT
			and late[1].begins_with("Wren: ")
	), "%s; %s" % [status.get_heading(), late])
	_leave(tag, status, followers)


func _test_camp_team(run: CampaignRunState) -> void:
	var tag: String = "late names: Camp team status"
	var followers: int = _begin()
	var status: CampTeamStatus = _instantiate(CAMP_TEAM_SCENE) as CampTeamStatus
	_root.add_child(status)
	status.show_choices(run, PackedInt32Array([1, 2]))
	var first: PackedStringArray = status.get_lines()
	_arrive()
	var late: PackedStringArray = status.get_lines()
	_check.call("%s: Player N until Steam has the name, then the name" % [tag], (
			first == PackedStringArray([
				"Player 2 is still choosing.", "Player 3 is still choosing.",
			])
			and late == PackedStringArray([
				"Wren is still choosing.", "Player 3 is still choosing.",
			])
	), "%s -> %s" % [first, late])
	_leave(tag, status, followers)


func _test_teammate_row(run: CampaignRunState) -> void:
	var tag: String = "late names: Team view row"
	var followers: int = _begin()
	var row: TeammateRow = _instantiate(TEAMMATE_ROW_SCENE) as TeammateRow
	_root.add_child(row)
	row.show_seat(run, 1, _catalog, "A note.")
	var first: String = row.get_name_button().text
	var note: String = row.get_note_text()
	_arrive()
	var late: String = row.get_name_button().text
	_check.call("%s: the button names Player N, then the name, the rest kept" % [tag], (
			first.begins_with("Player 2 · Gold ")
			and late == first.replace("Player 2", LATE_NAME)
			and row.get_note_text() == note
	), "%s -> %s" % [first, late])
	_leave(tag, row, followers)


# The swap panel's rows redraw in place, focus kept on the row it was on; then the picker's prompt
# and a refusal shown over it redraw, the picker's focus kept.
func _test_swaps(made: CampaignSession) -> void:
	var tag: String = "late names: swap panel"
	var followers: int = _begin()
	var panel: SwapPanel = _instantiate(SWAP_PANEL_SCENE) as SwapPanel
	_root.add_child(panel)
	panel.show_swaps(made, 0)
	var rows: Array[SwapRow] = panel.get_rows()
	if rows.size() != SEAT_COUNT - 1:
		_check.call("%s: a row per teammate" % [tag], false, str(rows.size()))
		_leave(tag, panel, followers)
		return
	var focused: Button = rows[1].get_buttons()[0]
	focused.grab_focus()
	var first: String = rows[0].get_summary()
	_arrive()
	_check.call("%s: rows redraw in place, the focus kept" % [tag], (
			first == "No swap with Player 2."
			and rows[0].get_summary() == "No swap with Wren."
			and rows[1].get_summary() == "No swap with Player 3."
			and panel.get_rows() == rows
			and focused.has_focus()
	), "%s -> %s" % [first, rows[0].get_summary()])

	CampaignLink.staged_names = {1: UNKNOWN_NAME}
	rows[0].get_propose_button().pressed.emit()
	var picker: SwapPicker = panel.get_picker()
	panel.show_refusal("a commander stays on its own map")
	var prompt: String = picker.get_prompt()
	var refusal: String = panel.get_status_text()
	var picker_focus: Control = _root.gui_get_focus_owner()
	_arrive()
	var reason: String = ": a commander stays on its own map."
	_check.call("%s: the picker's prompt and the refusal redraw, its focus kept" % [tag], (
			picker.visible
			and prompt == "Choose your unit to send to Player 2's map."
			and picker.get_prompt() == "Choose your unit to send to Wren's map."
			and refusal == "Can't swap with Player 2" + reason
			and panel.get_status_text() == "Can't swap with Wren" + reason
			and picker_focus != null
			and _root.gui_get_focus_owner() == picker_focus
	), "%s | %s" % [picker.get_prompt(), panel.get_status_text()])
	_leave(tag, panel, followers)


# Seat 0 has chosen alone; the summary's "Waiting for" line and the team status redraw.
func _test_event_outcome() -> void:
	var tag: String = "late names: event outcome"
	var fixture: EventScreenFixture = EventScreenFixture.new(_root)
	var made: CampaignSession = fixture.session_with(EventScreenFixture.runes(), SEAT_COUNT)
	var batch: CampaignBatch = fixture.base.choose(
			made, fixture.pool, 0, EventScreenFixture.WALK_AWAY
	)
	if batch == null or batch.is_rejected():
		var reason: String = "no batch" if batch == null else batch.rejected_reason
		_check.call("%s: seat 0 chooses" % [tag], false, reason)
		return
	var followers: int = _begin()
	var panel: EventPanel = fixture.open_panel(made, 0)
	var first: String = panel.get_summary().get_lines()
	var first_team: PackedStringArray = panel.get_team_status().get_lines()
	_arrive()
	var late: String = panel.get_summary().get_lines()
	var late_team: PackedStringArray = panel.get_team_status().get_lines()
	_check.call("%s: the Waiting for line and team status name Player N, then the name" % [tag], (
			panel.get_step() == EventPanel.Step.OUTCOME
			and first.contains("Waiting for Player 2 and Player 3 to choose.")
			and late.contains("Waiting for Wren and Player 3 to choose.")
			and first_team == PackedStringArray([
				"Player 2 is still choosing.", "Player 3 is still choosing.",
			])
			and late_team == PackedStringArray([
				"Wren is still choosing.", "Player 3 is still choosing.",
			])
	), "%s -> %s; %s" % [first, late, late_team])
	_leave(tag, panel, followers)
	made.close()


# A team vote still open: each teammate's vote line redraws.
func _test_event_vote() -> void:
	var tag: String = "late names: event vote"
	var fixture: EventScreenFixture = EventScreenFixture.new(_root)
	var made: CampaignSession = fixture.session_with(EventScreenFixture.toll(), SEAT_COUNT)
	var followers: int = _begin()
	var panel: EventPanel = fixture.open_panel(made, 0)
	var votes: EventVoteStatus = panel.get_vote_status()
	var first: PackedStringArray = votes.get_seat_lines()
	_arrive()
	var late: PackedStringArray = votes.get_seat_lines()
	_check.call("%s: each teammate's line names Player N, then the name" % [tag], (
			panel.get_step() == EventPanel.Step.VOTE
			and first == PackedStringArray(["Player 2 hasn't voted.", "Player 3 hasn't voted."])
			and late == PackedStringArray(["Wren hasn't voted.", "Player 3 hasn't voted."])
	), "%s -> %s" % [first, late])
	_leave(tag, panel, followers)
	made.close()


# Starts a case: Steam doesn't have seat 1's name yet (staged as it answers then). Returns how many
# listeners follow names before the case adds any.
func _begin() -> int:
	CampaignLink.staged_names = {1: UNKNOWN_NAME}
	return _followers()


# Steam has seat 1's name at last: staged, and announced as Steam's persona change would be.
func _arrive() -> void:
	CampaignLink.staged_names = {1: LATE_NAME}
	_steam.emit_signal(&"member_name_changed", STEAM_ID)


# Removes node from the tree, checks it no longer follows names, then frees it between two more
# late names, checking neither logs an error and no connection is left beyond followers.
func _leave(tag: String, node: Node, followers: int) -> void:
	_root.remove_child(node)
	var is_following: bool = _steam.is_connected(&"member_name_changed", Callable(node, HANDLER))
	var catcher: NetCaseBase.ErrorCatcher = NetCaseBase.ErrorCatcher.new()
	OS.add_logger(catcher)
	_steam.emit_signal(&"member_name_changed", STEAM_ID)
	node.free()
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


func _instantiate(path: String) -> Node:
	return (load(path) as PackedScene).instantiate()


# A new Mercenary run of SEAT_COUNT seats on its map, built as the event fixture builds one.
func _map_session() -> CampaignSession:
	var base: EventFixture = EventFixture.new()
	var seats: PackedInt32Array = []
	var factions: Dictionary[int, String] = {}
	for seat: int in SEAT_COUNT:
		seats.append(seat)
		factions[seat] = EventFixture.MERCENARY
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.MULTIPLAYER, RUN_SEED, seats
	)
	var start: RunStart = RunStart.build(
			base.map_rules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			base.catalog,
			factions,
			made.ids
	)
	made.run = start.run
	return made
