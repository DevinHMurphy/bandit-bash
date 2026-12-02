# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     campaign_map_screen.gd
# Author:
# Created:  November 14, 2026
# Modified: December 2, 2026
# ==============================================================================

extends Control
## The campaign map for the local seat: the whole run's map, the route taken, and the nodes it can
## enter next. Solo chooses one ([ChooseNodeCommand]). Co-op votes ([RouteVoteCommand]) on the
## nodes and in the [RouteVoteStatus], whose Ready (a [ReadyToggle]) is the seat's Ready at the
## ready gate ([ScreenGate], shown by the [TeamReadyStatus]); a Ready seat's vote is locked, and
## the host's Ready needs a vote. Once every seat is through, the host draws ([RouteDrawCommand]);
## every machine shows the drawn node for [member draw_moment], then the host routes.
##
## Sends through a [CampaignLink]; once a batch the screen follows leaves the map with no draw to
## show, solo and the host go where the run belongs ([method RunScreen.go]). A refusal shows its
## reason. Army (its button, or unit_detail) opens the [ArmyView]; in co-op Team opens the
## [TeamPanel] and Swaps the [SwapPanel]; the [SwapStatus] shows the seat's swaps. Every batch
## rebuilds the screen; the run's facts play ([CampaignPlayback]) as it opens and after each batch.
##
## @tutorial(Campaign and run flow, Co-op): docs/design/campaign-run.md

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions; read through the GUI, not here):
#   "ui_left" / "ui_right" -> Left / Right arrows; d-pad, left stick    (move focus between the
#                             reachable nodes, in column order; the ends stop. On the heirloom
#                             bar: between its icons, wrapping)
#   "ui_up" / "ui_down"    -> Up / Down arrows; d-pad, left stick      (solo: deliberately inert,
#                             focus stays on the node; the map scrolls only to follow focus
#                             (MapScroll) and by the mouse wheel. Co-op: down from a node goes to
#                             the vote's Ready; up, left or right from Ready back to the nodes)
#   "ui_accept"            -> Enter, Space; pad A [Cross]               (choose the focused node;
#                             in co-op vote for it, or on Ready press or take back Ready)
#   "ui_cancel"            -> Esc; pad B [Circle], Menu [Options]       (the pause menu, which
#                             reads it; on the heirloom bar the bar reads it, closing itself)
#   "heirloom_bar_focus"   -> H; RS pushed left [R stick]               (read by the HeirloomBar:
#                             focuses it, then back to the node; hints HEIRLOOMS meanwhile)
# The army view opens on battle's unit_detail: no pad button is free, and a map-only action's pad
# binding would act in battle; "view details" reads the same on both.
#   "unit_detail"          -> Ctrl; LS [L3]                             (read here in
#                             _unhandled_input, not during the draw: opens the army view; inside
#                             it the view reads ui_cancel, closing it, and the GUI moves between
#                             its Scrap buttons and, in co-op, Team and Swaps, which open the team
#                             and swap panels; each reads its own ui_cancel, back to the view)
#   Mouse: a click on a reachable node chooses or votes for it, on Army opens the army view, on
#   Ready presses or takes back the seat's Ready; hovering any node describes it, a vote badge
#   names its voters, and any heirloom shows its tooltip; the wheel scrolls the map.
# ============================================================

## The hint context while choosing a node, solo.
const HINT_CONTEXT: StringName = &"MAP"

## The hint context while voting for a node, co-op.
const HINT_VOTE: StringName = &"VOTE"

## The hint context while the vote's Ready has focus, co-op.
const HINT_VOTE_READY: StringName = &"VOTE_READY"

## The hint context while the drawn node shows, with no session (tests): the team moves on.
const HINT_DRAWN: StringName = &"DRAWN"

## The hint context while the drawn node shows in co-op: the team moves on.
const HINT_DRAWN_COOP: StringName = &"DRAWN_COOP"

## The hint context while the army view shows.
const HINT_ARMY: StringName = &"ARMY"

## The input action that opens the army view.
const ARMY_ACTION: StringName = &"unit_detail"

## How long every machine shows the drawn node and its votes before the host moves the team on.
## [br][b]Units:[/b] seconds. [b]0:[/b] at once, with no moment ([method end_draw_moment]).
# 1.5 s: the battle's phase banner hold (PhaseBanner.hold_time); RF-069 has no value.
@export_range(0.0, 5.0, 0.05) var draw_moment: float = 1.5

var _is_leaving: bool = false
# Whether the drawn node shows; the run is already inside it and the team is moving on.
var _is_drawing: bool = false
# Host: whether the draw was sent after the gate let every seat through, its batch not yet back.
var _is_draw_sent: bool = false
# Whether the choices have been scrolled into view since the screen opened.
var _is_revealed: bool = false
# The control focused when the army view opened, given focus back when it closes.
var _focus_before_army: Control = null
var _link: CampaignLink = null
var _gate: ScreenGate = null

@onready var _header: RunHeader = %RunHeader
@onready var _map_view: CampaignMapView = %CampaignMapView
@onready var _map_scroll: ScrollContainer = %MapScroll
@onready var _info_label: Label = %NodeInfo
@onready var _status_label: Label = %Status
@onready var _hints: ScreenHints = %ScreenHints
@onready var _heirlooms: HeirloomBar = %HeirloomBar
@onready var _army_button: Button = %ArmyButton
@onready var _army_view: ArmyView = %ArmyView
@onready var _team_panel: TeamPanel = %TeamPanel
@onready var _swap_panel: SwapPanel = %SwapPanel
@onready var _vote_status: RouteVoteStatus = %RouteVoteStatus
@onready var _ready_status: TeamReadyStatus = %TeamReadyStatus
@onready var _swap_status: SwapStatus = %SwapStatus
@onready var _coop_side: VBoxContainer = %CoopSide
@onready var _hint_bar: ControlHintBar = %ControlHintBar


# Follows late Steam names while in the tree, so a screen taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	var session: CampaignSession = CampaignService.session
	if RunScreen.of(session) != SceneRouter.Screen.CAMPAIGN_MAP:
		_is_leaving = true
		RunScreen.go()
		return
	_link = CampaignLink.new(
			session, CampaignService.local_seat(), CampaignService.submit_command
	)
	_link.batch_resolved.connect(_on_link_batch_resolved)
	_link.refused.connect(_on_link_refused)
	_map_view.node_chosen.connect(_on_map_view_node_chosen)
	_map_view.node_inspected.connect(_on_map_view_node_inspected)
	_heirlooms.navigation_started.connect(_on_heirloom_bar_navigation_started)
	_heirlooms.navigation_ended.connect(_on_heirloom_bar_navigation_ended)
	_army_button.pressed.connect(_open_army)
	_army_view.command_ready.connect(_on_army_view_command_ready)
	_army_view.closed.connect(_on_army_view_closed)
	_army_view.team_requested.connect(_on_army_view_team_requested)
	_army_view.swaps_requested.connect(_on_army_view_swaps_requested)
	_swap_panel.command_ready.connect(_on_swap_panel_command_ready)
	_gate = ScreenGate.new(SceneRouter.Screen.CAMPAIGN_MAP, _ready_status)
	_gate.released.connect(_on_gate_released)
	_gate.ready_seats_changed.connect(_on_gate_ready_seats_changed)
	_vote_status.continued.connect(_on_vote_status_continued)
	var ready_toggle: ReadyToggle = _ready_toggle()
	ready_toggle.hint_bar = _hint_bar
	ready_toggle.ready_changed.connect(_on_ready_toggle_ready_changed)
	ready_toggle.focus_entered.connect(_on_ready_toggle_focus_entered)
	ready_toggle.focus_exited.connect(_on_ready_toggle_focus_exited)
	var run: CampaignRunState = session.run
	# The vote and swaps have their own column, so the legend's column keeps solo's layout.
	_coop_side.visible = _link.is_coop()
	_map_view.focus_below = ready_toggle if _link.is_coop() else null
	_show_seat()
	_map_view.show_run(run)
	_show_coop()
	_status_label.text = "" if not _map_view.get_reachable().is_empty() else "No node is reachable."
	_info_label.text = (
			"Vote for the next node, then press Ready." if _link.is_coop()
			else "Choose the next node."
	)
	_hints.context = _map_context()
	_map_view.focus_first_reachable.call_deferred()
	# Follow-focus scrolls before the map's height is laid out, so each layout pass scrolls the
	# choices into view until they show; then never again, so the wheel stays free.
	_map_scroll.sort_children.connect(_on_map_scroll_sort_children)
	CampaignPlayback.play_pending(session)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)
	if _link != null:
		_link.close()
	if _gate != null:
		_gate.close()


func _unhandled_input(event: InputEvent) -> void:
	if (
			_is_leaving or _is_drawing or _army_view.visible or _team_panel.visible
			or _swap_panel.visible or not event.is_action_pressed(ARMY_ACTION)
	):
		return
	get_viewport().set_input_as_handled()
	_open_army()


## The army view, for tests and captures.
func get_army_view() -> ArmyView:
	return _army_view


## The Army button, for tests.
func get_army_button() -> Button:
	return _army_button


## The map, for tests.
func get_map_view() -> CampaignMapView:
	return _map_view


## The info line's text, for tests.
func get_info_text() -> String:
	return _info_label.text


## The heirloom bar, for tests.
func get_heirloom_bar() -> HeirloomBar:
	return _heirlooms


## The status line's text, for tests.
func get_status_text() -> String:
	return _status_label.text


## The team panel, for tests and captures.
func get_team_panel() -> TeamPanel:
	return _team_panel


## The swap panel, for tests and captures.
func get_swap_panel() -> SwapPanel:
	return _swap_panel


## The route vote's status, for tests and captures.
func get_vote_status() -> RouteVoteStatus:
	return _vote_status


## Who the team waits for, from the ready gate's state, shown in a session; for tests and
## captures.
func get_ready_status() -> TeamReadyStatus:
	return _ready_status


## The swaps' status in the side panel, for tests and captures.
func get_swap_status() -> SwapStatus:
	return _swap_status


## Whether the drawn node shows while the team moves on, for tests and captures.
func is_drawing() -> bool:
	return _is_drawing


## Ends the drawn node's moment now: solo and the host go where the run belongs
## ([method RunScreen.go]). Its timer calls it after [member draw_moment]; tests and captures may
## call it sooner. Nothing on a client, before a draw shows, or once the screen is leaving.
func end_draw_moment() -> void:
	if _is_leaving or not _is_drawing or not _gate.routes_here() or not is_inside_tree():
		return
	_is_leaving = true
	RunScreen.go()


# The header and heirloom bar for the local seat, as the run saved them.
func _show_seat() -> void:
	var run: CampaignRunState = _link.session.run
	_header.show_run(run, _link.seat)
	_heirlooms.show_views(HeirloomViewModel.for_run(run.seat_run(_link.seat)))


# In co-op, the open vote on the nodes and in the side panel, each Ready seat's vote locked, the
# seat's Ready (disabled with its reason while it can't be pressed) and the seat's swaps.
func _show_coop() -> void:
	var run: CampaignRunState = _link.session.run
	if not _link.is_coop():
		# Solo, or a run the forfeits left with one seat: no vote shows, and down stays put.
		var no_votes: Dictionary[int, int] = {}
		_vote_status.show_vote(run, _link.seat)
		_map_view.show_votes(no_votes, _link.seat)
		_map_view.focus_below = null
		return
	var ready_seats: PackedInt32Array = _gate.ready_seats()
	_map_view.show_votes(run.open_route_votes(), _link.seat, ready_seats)
	_vote_status.show_vote(run, _link.seat, ready_seats)
	var problem: String = RouteVoteCommand.ready_problem(run, _link.seat)
	var ready_toggle: ReadyToggle = _ready_toggle()
	_vote_status.set_ready_problem(
			"vote first" if not problem.is_empty() and not ready_toggle.is_ready() else ""
	)
	# Up, left and right from Ready go back to the seat's vote, else to the first choice.
	var reachable: PackedInt32Array = _map_view.get_reachable()
	var back: int = run.open_route_votes().get(
			_link.seat, reachable[0] if not reachable.is_empty() else CampaignGraph.NO_NODE
	)
	var back_button: MapNodeButton = _map_view.get_node_button(back)
	var back_path: NodePath = (
			ready_toggle.get_path_to(back_button) if back_button != null
			else ready_toggle.get_path_to(ready_toggle)
	)
	ready_toggle.focus_neighbor_top = back_path
	ready_toggle.focus_neighbor_left = back_path
	ready_toggle.focus_neighbor_right = back_path
	ready_toggle.focus_neighbor_bottom = ready_toggle.get_path_to(ready_toggle)
	_swap_status.show_swaps(run, _link.seat)


# The vote's Ready, a ReadyToggle in the vote status.
func _ready_toggle() -> ReadyToggle:
	return _vote_status.get_continue_button() as ReadyToggle


# The hint context while the nodes have focus.
func _map_context() -> StringName:
	return HINT_VOTE if _link != null and _link.is_coop() else HINT_CONTEXT


# Each teammate's vote and swaps, for the team panel's notes.
func _team_notes() -> Dictionary[int, String]:
	var run: CampaignRunState = _link.session.run
	var votes: Dictionary[int, int] = run.open_route_votes()
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var notes: Dictionary[int, String] = {}
	for teammate: int in _link.teammates():
		var vote: String = (
				"Voted for %s." % [RouteVoteStatus.node_text(run.graph, votes[teammate])]
				if votes.has(teammate) else "Hasn't voted."
		)
		var swaps: String = SwapText.team_note(run, teammate, _link.seat, catalog)
		notes[teammate] = (vote + " " + swaps).strip_edges()
	return notes


func _on_map_view_node_chosen(node_id: int) -> void:
	if _is_leaving or _is_drawing:
		return
	if not _link.is_coop():
		_link.send(ChooseNodeCommand.new(_link.seat, node_id))
		return
	var run: CampaignRunState = _link.session.run
	if run.open_route_votes().get(_link.seat, CampaignGraph.NO_NODE) == node_id:
		return
	if _ready_toggle().is_ready():
		_status_label.text = "You're Ready: take Ready back to change your vote."
		return
	var vote: RouteVoteCommand = RouteVoteCommand.for_session(
			_link.session, _link.seat, node_id, _gate.ready_seats()
	)
	if vote != null:
		_link.send(vote)


# Any seat's batch: one the screen follows plays its facts and, once the run left the map, moves
# the screen on, after showing a co-op draw; while the run is still here its parts show again.
func _on_link_batch_resolved(batch: CampaignBatch, is_answer: bool) -> void:
	if _is_leaving or _is_drawing:
		return
	var follows: bool = _link.moves_with(batch, is_answer)
	if follows:
		CampaignPlayback.play_pending(_link.session)
	if RunScreen.of(_link.session) != SceneRouter.Screen.CAMPAIGN_MAP:
		if not follows:
			return
		var drawn: int = _drawn_node(batch)
		if drawn != CampaignGraph.NO_NODE:
			_show_draw(drawn, RouteDrawCommand.followers_in(batch))
			return
		_is_leaving = true
		if _gate.routes_here():
			RunScreen.go()
		return
	if is_answer:
		_status_label.text = ""
	_show_seat()
	_show_coop()
	if _army_view.visible and (_link.touches_seat(batch) or _names_seat_in_swap(batch)):
		_army_view.refresh()
	if _link.is_coop():
		_team_panel.refresh(_team_notes())
	_swap_panel.refresh()


# The node batch's route draw entered: its NODE_CHOSEN for no seat. NO_NODE without one.
func _drawn_node(batch: CampaignBatch) -> int:
	for fact: CampaignFact in batch.facts:
		if fact.kind == CampaignFact.Kind.NODE_CHOSEN and fact.seat == CampaignFact.NO_SEAT:
			return fact.amount
	return CampaignGraph.NO_NODE


# Whether a swap fact of batch names the local seat as its partner (its amount); a proposer's
# facts carry its own seat, which touches_seat() already reads.
func _names_seat_in_swap(batch: CampaignBatch) -> bool:
	for fact: CampaignFact in batch.facts:
		var is_swap: bool = (
				fact.kind == CampaignFact.Kind.SWAP_PROPOSED
				or fact.kind == CampaignFact.Kind.SWAP_ACCEPTED
				or fact.kind == CampaignFact.Kind.SWAP_ENDED
		)
		if is_swap and fact.amount == _link.seat:
			return true
	return false


# Shows the node the votes drew, the run already inside it: every panel closed, no node
# focusable, the draw's votes on their nodes (followers marked in the status). Solo and the host
# move the team on after draw_moment; a client waits for the host's route.
func _show_draw(drawn: int, followers: PackedInt32Array) -> void:
	_is_drawing = true
	_is_draw_sent = false
	_swap_panel.close()
	_team_panel.close()
	_army_view.close()
	var run: CampaignRunState = _link.session.run
	# The drawn node was in view while voting; the rebuild would scroll the map back to its top.
	var kept_scroll: int = _map_scroll.scroll_vertical
	_map_view.show_run(run, false)
	_map_view.show_votes(run.route_votes, _link.seat)
	_map_scroll.set_deferred(&"scroll_vertical", kept_scroll)
	_vote_status.show_draw(run, _link.seat, drawn, followers)
	_swap_status.show_swaps(run, _link.seat)
	_show_seat()
	_info_label.text = "The team's next node is drawn."
	_status_label.text = ""
	_hints.context = HINT_DRAWN_COOP if _gate.is_gated() else HINT_DRAWN
	if not _gate.routes_here():
		return
	if draw_moment <= 0.0:
		end_draw_moment()
		return
	get_tree().create_timer(draw_moment).timeout.connect(end_draw_moment)


# Ready pressed while the vote is open: the seat's Ready, unless it can't be Ready yet.
func _on_vote_status_continued() -> void:
	if _is_leaving or _is_drawing:
		return
	var problem: String = RouteVoteCommand.ready_problem(_link.session.run, _link.seat)
	if not problem.is_empty():
		_vote_status.set_ready(false)
		_status_label.text = "Vote for a node before you're Ready."
		return
	_status_label.text = ""
	_gate.set_ready(true)


# A press that takes Ready back unlocks the seat's vote.
func _on_ready_toggle_ready_changed(is_ready: bool) -> void:
	if _is_leaving or _is_drawing or is_ready:
		return
	_gate.set_ready(false)
	_show_coop()


# Every seat is Ready and loaded: the host (no session: the press) draws the team's node; its
# batch shows the draw. A run the forfeits left with one seat chooses that seat's vote instead,
# as a solo run does, and moves on with no draw to show. Only the host's seat draws: with no
# session, a screen acting for a teammate (tests) draws nothing.
func _on_gate_released() -> void:
	if _is_leaving or _is_drawing or _is_draw_sent or _link.seat != CampaignData.HOST_SEAT:
		return
	var run: CampaignRunState = _link.session.run
	if not _link.is_coop():
		var vote: int = run.open_route_votes().get(_link.seat, CampaignGraph.NO_NODE)
		if vote != CampaignGraph.NO_NODE:
			_link.send(ChooseNodeCommand.new(_link.seat, vote))
		return
	var draw: RouteDrawCommand = RouteDrawCommand.for_session(_link.session)
	if draw == null:
		return
	_is_draw_sent = true
	_link.send(draw)


# Another seat's Ready changed: the locks on the votes and the status show it.
func _on_gate_ready_seats_changed(_ready_seats: PackedInt32Array) -> void:
	if not _is_leaving and not _is_drawing:
		_show_coop()


func _on_ready_toggle_focus_entered() -> void:
	if not _is_drawing:
		_hints.context = HINT_VOTE_READY


func _on_ready_toggle_focus_exited() -> void:
	if not _is_drawing and _hints.context == HINT_VOTE_READY:
		_hints.context = _map_context()


func _on_link_refused(reason: String) -> void:
	if _is_draw_sent:
		# The rules refused the draw (a seat's last change raced it): every seat readies again.
		_is_draw_sent = false
		_vote_status.set_ready(false)
		_gate.hand_off_refused()
		_status_label.text = "Can't draw the route: %s." % [reason]
		_show_coop()
		return
	if _swap_panel.visible:
		_swap_panel.show_refusal(reason)
	elif _army_view.visible:
		_army_view.show_problem("Can't do that: %s." % [reason])
	else:
		_status_label.text = "Can't go there: %s." % [reason]


# Scrolls the focused choice (else the first) into view after a layout pass; done once it shows.
func _reveal_choices() -> void:
	var reachable: PackedInt32Array = _map_view.get_reachable()
	if _is_revealed or reachable.is_empty() or not is_inside_tree():
		return
	var target: Control = _map_view.get_node_button(reachable[0])
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused is MapNodeButton:
		target = focused
	if _map_scroll.get_global_rect().encloses(target.get_global_rect()):
		_is_revealed = true
		return
	_map_scroll.ensure_control_visible(target)


func _on_map_scroll_sort_children() -> void:
	if not _is_revealed:
		_reveal_choices.call_deferred()


# Ending a run routes away from the map, but an inspect can still arrive after the run is gone.
func _on_map_view_node_inspected(node_id: int) -> void:
	var session: CampaignSession = CampaignService.session
	if session == null or session.run == null:
		return
	var where: String = RouteVoteStatus.node_text(session.run.graph, node_id)
	var hint: String = "  (vote for it)" if _link.is_coop() else "  (choose it)"
	_info_label.text = where + (hint if _map_view.get_reachable().has(node_id) else "")


# Opens the army view to view and scrap, remembering the focus to give back.
func _open_army() -> void:
	if _is_leaving or _is_drawing or _army_view.visible:
		return
	_focus_before_army = get_viewport().gui_get_focus_owner()
	_army_view.open(_link.session, _link.seat, ArmyView.Mode.VIEW)
	_hints.context = HINT_ARMY


func _on_army_view_command_ready(command: CampaignCommand) -> void:
	_link.send(command)


func _on_army_view_team_requested() -> void:
	_team_panel.open(_link.session, _link.seat, _team_notes())


func _on_army_view_swaps_requested() -> void:
	_swap_panel.open(_link.session, _link.seat)


func _on_swap_panel_command_ready(command: CampaignCommand) -> void:
	_link.send(command)


func _on_army_view_closed() -> void:
	if _is_drawing:
		_focus_before_army = null
		return
	_hints.context = _map_context()
	if is_instance_valid(_focus_before_army) and _focus_before_army.is_visible_in_tree():
		_focus_before_army.grab_focus()
	else:
		_map_view.focus_first_reachable()
	_focus_before_army = null


func _on_heirloom_bar_navigation_started() -> void:
	_hints.context = HeirloomBar.HINT_CONTEXT


func _on_heirloom_bar_navigation_ended() -> void:
	_hints.context = _map_context()

# Steam reported a name late: the open Team view's notes again, each row redrawn in place so focus
# on a teammate's heirlooms stays (TeamPanel.refresh() would rebuild the rows and drop it).
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _is_leaving or _link == null or _link.session == null or not _team_panel.visible:
		return
	var notes: Dictionary[int, String] = _team_notes()
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	# The screen redraws the panel's rows (TeamPanel.get_rows()) in place, so no TeamPanel method
	# takes the notes and focus on a teammate's heirlooms stays.
	for row: TeammateRow in _team_panel.get_rows():
		var note: String = notes.get(row.shown_seat, "")
		row.show_seat(_link.session.run, row.shown_seat, catalog, note)
