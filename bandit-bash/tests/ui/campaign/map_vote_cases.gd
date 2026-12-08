# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     map_vote_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The campaign map's co-op vote, Team tab and the quiet road, for tests/ui/campaign, on 4-seat
## host runs through the real SaveService and CampaignService at 1280×720, the screens in a
## [ScreenHost] ([HostedScreen]). The vote's shares and percentages before and after the host
## votes (non-voters count toward the host's stop once it has), the seat lines, and after the
## draw its result and the followers' lines; the host's "Ready (vote first)", R saying why and
## working once the host voted; the army view's Team tab by Tab, its teammate rows, sprites and
## notes; the quiet road titled Unknown solo and in co-op, R pressing its Ready. No press here
## leaves a screen. Writes save files, so it runs only with a test user folder.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const MAP_SCENE: String = "res://ui/campaign/campaign_map_screen.tscn"
const PLACEHOLDER_SCENE: String = "res://ui/campaign/node_placeholder_screen.tscn"
const VOTE_STATUS_SCENE: String = "res://ui/campaign/route_vote_status.tscn"

const SAVE_NUMBER: int = 3
const STEAM_IDS: Array[int] = [0x5111, 0x5222, 0x5333, 0x5444]
const RUN_SEED: int = 0x51A7E
const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screens are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")


## Runs every case. Call only with a test user folder.
func run() -> void:
	_test_shares()
	_test_draw()
	_test_ready_vote_first()
	_test_team_panel()
	_test_quiet_road_solo()
	_test_quiet_road_coop()
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)


# Shares before the host votes count only the votes cast; once it votes, every seat with no vote
# counts toward the host's stop.
func _test_shares() -> void:
	var session: CampaignSession = _start(4)
	var stops: PackedInt32Array = _two_stops(session)
	if stops.is_empty():
		return
	var run: CampaignRunState = session.run
	var status: RouteVoteStatus = _add_status()
	_submit(RouteVoteCommand.for_session(session, 1, stops[0]))
	_submit(RouteVoteCommand.for_session(session, 2, stops[1]))
	status.show_vote(run, CampaignData.HOST_SEAT)
	var before: PackedStringArray = status.get_share_lines()
	var detail: String = status.get_detail()
	var seats: PackedStringArray = status.get_seat_lines()
	_check.call("vote shares: before the host votes, only the votes cast count", (
			before == _shares(run, {stops[0]: 1, stops[1]: 1}, 2)
			and detail == "2 of 4 voted · 0 Ready · weighted draw"
			and seats == PackedStringArray([
				"You: hasn't voted",
				"%s: %s" % [CampaignLink.seat_name(1), _node(run, stops[0])],
				"%s: %s" % [CampaignLink.seat_name(2), _node(run, stops[1])],
				"%s: hasn't voted" % [CampaignLink.seat_name(3)],
			])
	), "%s; %s; %s" % [before, detail, seats])
	_check.call("vote: the heading and its rule are the board's drafts", (
			status.get_heading() == "Where does the team go?"
			and status.get_rule()
					== "When everyone is ready, one stop is drawn. More votes make it more likely."
	), "%s / %s" % [status.get_heading(), status.get_rule()])
	_submit(RouteVoteCommand.for_session(session, CampaignData.HOST_SEAT, stops[0]))
	status.show_vote(run, CampaignData.HOST_SEAT, PackedInt32Array([1]))
	var after: PackedStringArray = status.get_share_lines()
	seats = status.get_seat_lines()
	_check.call("vote shares: once the host votes, the seat with none counts toward its stop", (
			after == _shares(run, {stops[0]: 3, stops[1]: 1}, 4)
			and status.get_detail() == "3 of 4 voted · 1 Ready · weighted draw"
			and seats[1] == "%s: %s · Ready, locked" % [
				CampaignLink.seat_name(1), _node(run, stops[0]),
			]
	), "%s; %s" % [after, seats])
	_check.call("vote shares: the percentages round to whole numbers", (
			VoteShareRow.share_text(1, 3) == "1 of 3 · 33%"
			and VoteShareRow.share_text(2, 3) == "2 of 3 · 67%"
			and VoteShareRow.share_text(0, 0) == ""
	), "%s, %s" % [VoteShareRow.share_text(1, 3), VoteShareRow.share_text(2, 3)])
	HostedScreen.remove(status)


# The draw: the host and seat 1 vote, seats 2 and 3 follow the host; the result's lines and the
# followers'.
func _test_draw() -> void:
	var session: CampaignSession = _start(4)
	var stops: PackedInt32Array = _two_stops(session)
	if stops.is_empty():
		return
	var run: CampaignRunState = session.run
	_submit(RouteVoteCommand.for_session(session, CampaignData.HOST_SEAT, stops[0]))
	_submit(RouteVoteCommand.for_session(session, 1, stops[1]))
	var batch: CampaignBatch = _service.call(
			&"submit_command", RouteDrawCommand.for_session(session)
	)
	if batch == null or batch.is_rejected():
		_check.call("draw: the host's draw resolves", false, "rejected")
		return
	var followers: PackedInt32Array = RouteDrawCommand.followers_in(batch)
	var drawn: int = run.node
	var count: int = 0
	for seat: int in run.route_votes:
		if run.route_votes[seat] == drawn:
			count += 1
	var status: RouteVoteStatus = _add_status()
	status.show_draw(run, CampaignData.HOST_SEAT, drawn, followers)
	var seats: PackedStringArray = status.get_seat_lines()
	_check.call("draw: the drawn stop and the votes for it", (
			status.get_heading() == "The team drew %s" % [_node(run, drawn)]
			and status.get_detail() == "%d of 4 votes were for it. Moving on." % [count]
			and not status.get_continue_button().visible
	), "%s / %s" % [status.get_heading(), status.get_detail()])
	_check.call("draw: a follower's line names the host's stop and that it followed", (
			followers == PackedInt32Array([2, 3])
			and seats[2] == "%s: %s (followed the host)" % [
				CampaignLink.seat_name(2), _node(run, stops[0]),
			]
			and seats[1] == "%s: %s" % [CampaignLink.seat_name(1), _node(run, stops[1])]
	), "%s; %s" % [followers, seats])
	HostedScreen.remove(status)


# The host with no vote: Ready reads "Ready (vote first)", greyed; R says why; once the host
# votes, Ready is plain and R presses it.
func _test_ready_vote_first() -> void:
	var session: CampaignSession = _start(4)
	var stops: PackedInt32Array = _two_stops(session)
	if stops.is_empty():
		return
	var screen: Control = _add(MAP_SCENE)
	var status: RouteVoteStatus = screen.call(&"get_vote_status")
	var toggle: ReadyToggle = status.get_continue_button() as ReadyToggle
	var greyed: bool = toggle.disabled and toggle.text == "Ready (vote first)"
	_press_key(KEY_R)
	var said: String = screen.call(&"get_status_text")
	_check.call("ready: the host's Ready reads \"Ready (vote first)\", greyed; R says why", (
			greyed and not toggle.is_ready()
			and said == "Vote for a node before you're Ready."
	), "'%s' %s; '%s'" % [toggle.text, toggle.disabled, said])
	var map_view: CampaignMapView = screen.call(&"get_map_view")
	map_view.get_node_button(stops[0]).grab_focus()
	_press_key(KEY_ENTER)
	var plain: bool = not toggle.disabled and toggle.text == "Ready"
	_check.call("ready: once the host votes, Ready is the plain toggle", plain, (
			"'%s' %s" % [toggle.text, toggle.disabled]
	))
	var menu: PauseMenu = screen.call(&"get_pause_menu")
	var bar: ControlHintBar = HostedScreen.hint_bar_of(screen)
	menu.open_as(PauseMenu.Role.SOLO)
	bar.refresh()
	var screen_hints: ScreenHints = screen.get_node(^"%ScreenHints") as ScreenHints
	var paused_live: Array[StringName] = screen_hints.get_live_actions()
	var context: StringName = bar.get_context()
	menu.close()
	_check.call("pause bar: paused over the map, Menu is live and reads Resume", (
			context == ScreenHints.PAUSED_CONTEXT and paused_live.has(&"open_menu")
			and bar.label_for(ScreenHints.PAUSED_CONTEXT, &"open_menu") == "Resume"
			and bar.label_for(ScreenHints.PAUSED_CONTEXT, &"ui_cancel") == "Resume"
	), "%s; %s" % [context, paused_live])
	HostedScreen.remove(screen)


# Tab opens the army view on its Team tab: a row per teammate with the game's line, a sprite per
# unit and a note naming the vote; Tab again closes it, the hints given back.
func _test_team_panel() -> void:
	var session: CampaignSession = _start(4)
	var stops: PackedInt32Array = _two_stops(session)
	if stops.is_empty():
		return
	var run: CampaignRunState = session.run
	_submit(RouteVoteCommand.for_session(session, 1, stops[1]))
	var screen: Control = _add(MAP_SCENE)
	var hints: ScreenHints = screen.get_node(^"%ScreenHints")
	var army: ArmyView = screen.call(&"get_army_view")
	var panel: TeamList = army.get_team_list()
	_press_key(KEY_TAB)
	var rows: Array[TeammateRow] = panel.get_rows()
	var opened: bool = panel.is_visible_in_tree() and hints.context == ArmyView.HINT_TEAM
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var wrong: PackedStringArray = []
	for row: TeammateRow in rows:
		var seat_run: SeatRun = run.seat_run(row.shown_seat)
		var line: String = "%s · Gold %d · Army %d / %d" % [
			CampaignLink.seat_name(row.shown_seat), seat_run.gold, seat_run.army.size(),
			RunOperations.max_army_size(seat_run, catalog),
		]
		if row.get_name_button().text != line:
			wrong.append("line %s" % [row.get_name_button().text])
		if row.get_unit_names().size() != seat_run.army.size():
			wrong.append("units %d" % [row.get_unit_names().size()])
		var vote: String = (
				"Voted for %s." % [_node(run, stops[1])] if row.shown_seat == 1
				else "Hasn't voted."
		)
		if not row.get_note_text().ends_with(vote):
			wrong.append("note '%s'" % [row.get_note_text()])
	_check.call("team: Tab opens a row per teammate, the game's line, sprites and vote notes", (
			opened and rows.size() == 3 and rows[0].shown_seat == 1 and wrong.is_empty()
	), "%d rows; %s" % [rows.size(), ", ".join(wrong)])
	_press_key(KEY_TAB)
	_check.call("team: Tab again closes it, the map's hints back", (
			not army.visible and hints.context == &"VOTE"
	), "%s" % [hints.context])
	HostedScreen.remove(screen)


# Solo, the quiet road is titled by its type, Unknown, in the run bar too, with no Team.
func _test_quiet_road_solo() -> void:
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var session: CampaignSession = _service.get(&"session") as CampaignSession
	var entered: bool = (
			err == OK and session != null
			and Fixture.enter(session.run, CampaignGraph.NodeType.UNKNOWN)
	)
	if not entered:
		_check.call("quiet road (solo): a solo run reaches an Unknown node", false, (
				error_string(err)
		))
		return
	session.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	var screen: Control = _add(PLACEHOLDER_SCENE)
	var bar: PackedStringArray = HostedScreen.run_bar_of(screen).get_texts()
	_check.call("quiet road (solo): Unknown in the run bar and the title; no Team, no ready rows", (
			bar[0] == "Unknown" and screen.call(&"get_title_text") == "Unknown"
			and screen.call(&"get_eyebrow_text") == _node(session.run, session.run.node)
			and not (screen.call(&"get_team_button") as Button).visible
			and not (screen.call(&"get_ready_status") as TeamReadyStatus).visible
	), "%s; '%s'" % [bar, screen.call(&"get_title_text")])
	HostedScreen.remove(screen)


# In co-op the quiet road keeps its title, adds Team and each seat's Ready row; R presses Ready.
func _test_quiet_road_coop() -> void:
	var session: CampaignSession = _start(4)
	if session == null or not Fixture.enter(session.run, CampaignGraph.NodeType.UNKNOWN):
		_check.call("quiet road (co-op): the run reaches an Unknown node", false)
		return
	var screen: Control = _add(PLACEHOLDER_SCENE)
	var bar: PackedStringArray = HostedScreen.run_bar_of(screen).get_texts()
	# The ready rows follow the ready gate's state, which a session sends; the net suite shows them.
	var toggle: ReadyToggle = screen.call(&"get_continue_button") as ReadyToggle
	_check.call("quiet road (co-op): Unknown, the co-op chip, Team, and Continue as Ready", (
			bar[0] == "Unknown" and screen.call(&"get_title_text") == "Unknown"
			and bar[5] == "Co-op · 4 players"
			and (screen.call(&"get_team_button") as Button).visible
			and toggle.text == "Ready"
	), "%s; '%s'" % [bar, toggle.text])
	# On the map stage the Leave is refused, so R's press shows without leaving the screen.
	session.run.flow.stage = RunFlow.Stage.MAP
	_press_key(KEY_R)
	_check.call("quiet road (co-op): R presses Ready, whose Leave the run refuses here", (
			screen.call(&"get_status_text") == "Couldn't leave: the run is on the map."
	), screen.call(&"get_status_text") as String)
	_press_key(KEY_TAB)
	var panel: TeamPanel = screen.call(&"get_team_panel")
	var opened: bool = panel.visible and panel.get_rows().size() == 3
	_press_key(KEY_TAB)
	_check.call("quiet road (co-op): Tab opens the Team panel and closes it", (
			opened and not panel.visible
	))
	HostedScreen.remove(screen)


# A new host run of count seats on its map, every starting offer resolved; null, reported, if it
# doesn't start.
func _start(count: int) -> CampaignSession:
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var ids: PackedInt64Array = []
	for i: int in count:
		ids.append(STEAM_IDS[i])
	var err: Error = _saves.call(&"start_new_multiplayer_run", ids)
	var session: CampaignSession = _service.get(&"session") as CampaignSession
	if err != OK or session == null or session.seats.size() != count:
		_check.call("map vote: a %d-seat host run starts" % [count], false, error_string(err))
		return null
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	for seat: int in session.run.seat_numbers():
		session.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	return session


# The run's next stops in column order, two or more; empty, reported, with fewer.
func _two_stops(session: CampaignSession) -> PackedInt32Array:
	if session == null:
		return PackedInt32Array()
	var run: CampaignRunState = session.run
	var next: Array[int] = []
	for node_id: int in run.next_nodes():
		next.append(node_id)
	next.sort_custom(func(a: int, b: int) -> bool:
		return run.graph.column_of(a) < run.graph.column_of(b)
	)
	if next.size() < 2:
		_check.call("map vote: the first floor has two stops", false, str(next))
		return PackedInt32Array()
	return PackedInt32Array(next)


func _add(path: String) -> Control:
	var screen: Control = HostedScreen.add(_root, path, SCREEN_SIZE)
	_lay_out(HostedScreen.host_of(screen))
	return screen


func _add_status() -> RouteVoteStatus:
	var status: RouteVoteStatus = (load(VOTE_STATUS_SCENE) as PackedScene).instantiate()
	_root.add_child(status)
	return status


func _submit(command: CampaignCommand) -> void:
	var batch: CampaignBatch = _service.call(&"submit_command", command)
	if batch == null or batch.is_rejected():
		_check.call("map vote: %s resolves" % [command.get_label()], false, (
				batch.rejected_reason if batch != null else "no batch"
		))


func _node(run: CampaignRunState, node_id: int) -> String:
	return RouteVoteStatus.node_text(run.graph, node_id)


# The share rows' texts as the vote shows them: every next stop of run in column order, each with
# its count in counts (none: 0) of total.
func _shares(run: CampaignRunState, counts: Dictionary, total: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	for node_id: int in _two_stops(_session_of(run)):
		var count: int = counts.get(node_id, 0)
		lines.append("%s %d of %d · %d%%" % [
			_node(run, node_id), count, total, roundi(count * 100.0 / total),
		])
	return lines


# The session whose run is run: the service's.
func _session_of(_run: CampaignRunState) -> CampaignSession:
	return _service.get(&"session") as CampaignSession


# Sorts the containers under node twice, parents first, as a frame's deferred sort would.
func _lay_out(node: Node) -> void:
	for _pass: int in 2:
		for found: Node in node.find_children("*", "Container", true, false):
			found.notification(Container.NOTIFICATION_SORT_CHILDREN)


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)
