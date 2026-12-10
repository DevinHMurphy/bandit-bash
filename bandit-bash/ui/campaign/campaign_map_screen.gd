# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     campaign_map_screen.gd
# Author:
# Created:  November 14, 2026
# Modified: December 9, 2026
# ==============================================================================

extends Control
## The campaign map for the local seat: the whole run's map at the left, the route taken and the
## stops it can enter next, and a side panel. Solo chooses one ([ChooseNodeCommand]), each next
## stop a [MapStopCard] in the panel. Co-op votes ([RouteVoteCommand]) on the stops and in the
## [RouteVoteStatus], whose Ready (a [ReadyToggle]) is the seat's Ready at the ready gate
## ([ScreenGate]); the host's Ready needs a vote. Once every seat is through, the host draws
## ([RouteDrawCommand]); every machine plays the draw for [member draw_moment], then the host
## routes. Once a batch leaves the map with no draw, the chosen stop's press and dash play, then
## solo and the host go on ([method RunScreen.go]). A refusal shows its reason. Army opens the
## [ArmyView], Heirlooms the run bar's heirlooms; in co-op Team opens the view's Team tab. Shown in
## a [ScreenHost]. Its motion (motion.md: the floors' reveal or the pull out, the choice, the push
## in, the votes, the draw, the swap offer) only shows what happened: any press ends it.
##
## @tutorial(Campaign and run flow, Co-op): docs/design/campaign-run.md

# ============================================================
# INPUT MAP SETUP (project.godot [input]; ui_* through the GUI unless named here):
#   "ui_left" / "ui_right" -> Left / Right arrows; d-pad, left stick   (move focus between the
#                             reachable stops, in column order; the ends stop. On the heirlooms:
#                             between their icons, wrapping)
#   "ui_up" / "ui_down"    -> Up / Down arrows; d-pad, left stick     (solo: deliberately inert,
#                             focus stays on the stop; the map scrolls only to follow focus and by
#                             the mouse wheel. Co-op: down from a stop goes to the vote's Ready;
#                             up, left or right from Ready back to the stops)
#   "ui_accept"            -> Enter, Space; pad A [Cross]              (choose the focused stop;
#                             in co-op vote for it, or on Ready press or take back Ready)
#   "ui_cancel"            -> Esc; pad B [Circle]   (the pause menu, which reads it; while the
#                             heirlooms have focus, read here in _input: back to the map)
#   "open_menu"            -> no key; pad Menu      (the pause menu, which reads it)
#   "open_army"            -> U; pad L3              (read in _unhandled_input: opens the army view
#                             on Gear; inside it the view reads ui_cancel, closing it, and
#                             target_prev / target_next, changing tabs)
#   "open_heirlooms"       -> H; pad R3              (read in _unhandled_input: focus onto the run
#                             bar's heirlooms; again, or ui_cancel, back to the map)
#   "ready_toggle"         -> R; pad Y               (co-op, read in _unhandled_input: presses the
#                             vote's Ready, or says why it can't be pressed yet)
#   "team_panel"           -> Tab; pad X             (co-op, read in _input before the GUI, which
#                             takes Tab for focus: opens the army view on Team; on Team, closes
#                             it; on another tab, shows Team. Not while the co-op menu is open)
#   None is read during the draw or while a panel is open over the map. Any key, pad button or
#   mouse button press first ends the motion playing (_input), then acts as it would.
#   Mouse: a click on a reachable stop chooses or votes for it, on Army or Heirlooms opens them, on
#   Ready presses or takes back the seat's Ready; hovering any stop describes it, a vote badge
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

## The hint context while the army view shows Gear alone; the view sets it and its other tabs'.
const HINT_ARMY: StringName = ArmyView.HINT_GEAR

## The input action that opens the army view.
const ARMY_ACTION: StringName = &"open_army"

## The input action that moves focus onto the run bar's heirlooms.
const HEIRLOOMS_ACTION: StringName = &"open_heirlooms"

## The input action that presses the vote's Ready.
const READY_ACTION: StringName = &"ready_toggle"

## The input action that opens the army view on Team, and closes it there.
const TEAM_ACTION: StringName = &"team_panel"

## The run bar's title while the map shows.
const RUN_BAR_TITLE: String = "Campaign map"

const CARD_SCENE: PackedScene = preload("res://ui/campaign/map_stop_card.tscn")

# Mixes the draw's parts into its cosmetic seed (_draw_seed): any large prime spreads them.
const _SEED_PRIME: int = 1_000_003

## How long every machine shows the drawn node and its votes before the host moves the team on.
## [br][b]Units:[/b] seconds. [b]0:[/b] at once, with no moment ([method end_draw_moment]).
# 1.5 s: RF-069 has no value. It doesn't follow the phase banner's hold (PhaseBanner.hold_time,
# 0.9 s).
# ASSUMPTION: (P24 500) kept at 1.5 s, so the host moves on in the winner's pulse's last 100 ms.
@export_range(0.0, 5.0, 0.05) var draw_moment: float = 1.5

## What the host's hint bar calls each action, by action or [code]CONTEXT/action[/code], as
## [member ControlHintBar.labels] reads them ([method get_hint_labels]).
@export var hint_labels: Dictionary[String, String] = {}

var _is_leaving: bool = false
# The stop the map pushes in on as the screen leaves (its process disabled by the host's swap or
# the router's load); NO_NODE: none, the map only fades.
var _push_node: int = CampaignGraph.NO_NODE
# Whether the view eases to the choices as the run's first map reveals, and whether it is easing.
var _eases_view: bool = false
var _is_view_easing: bool = false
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
# The run bar's heirlooms while followed (shown in a ScreenHost); null outside one.
var _run_heirlooms: HeirloomBar = null

@onready var _map_view: CampaignMapView = %CampaignMapView
@onready var _map_scroll: ScrollContainer = %MapScroll
@onready var _info_label: Label = %NodeInfo
@onready var _stop_cards: VBoxContainer = %StopCards
@onready var _status_label: Label = %Status
@onready var _key_box: Control = %KeyBox
@onready var _hints: ScreenHints = %ScreenHints
@onready var _army_button: Button = %ArmyButton
@onready var _heirlooms_button: Button = %HeirloomsButton
@onready var _army_view: ArmyView = %ArmyView
@onready var _vote_status: RouteVoteStatus = %RouteVoteStatus
@onready var _ready_status: TeamReadyStatus = %TeamReadyStatus
@onready var _swap_status: SwapStatus = %SwapStatus
@onready var _coop_side: VBoxContainer = %CoopSide
@onready var _pause_menu: PauseMenu = %PauseMenu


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
	_follow_run_heirlooms(_host_heirlooms())
	_army_button.pressed.connect(_open_army)
	_heirlooms_button.pressed.connect(_open_heirlooms)
	_army_view.command_ready.connect(_on_army_view_command_ready)
	_army_view.closed.connect(_on_army_view_closed)
	_gate = ScreenGate.new(SceneRouter.Screen.CAMPAIGN_MAP, _ready_status)
	_gate.released.connect(_on_gate_released)
	_gate.ready_seats_changed.connect(_on_gate_ready_seats_changed)
	_vote_status.continued.connect(_on_vote_status_continued)
	var ready_toggle: ReadyToggle = _ready_toggle()
	ready_toggle.hint_bar = _host_hint_bar()
	ready_toggle.ready_changed.connect(_on_ready_toggle_ready_changed)
	ready_toggle.focus_entered.connect(_on_ready_toggle_focus_entered)
	ready_toggle.focus_exited.connect(_on_ready_toggle_focus_exited)
	var run: CampaignRunState = session.run
	_coop_side.visible = _link.is_coop()
	# The vote takes the key's room in co-op; solo lists the stops it can enter.
	_key_box.visible = not _link.is_coop()
	_stop_cards.visible = not _link.is_coop()
	_map_view.focus_below = ready_toggle if _link.is_coop() else null
	_map_view.show_run(run)
	_show_coop()
	_map_view.drops_new_votes = true
	_show_stop_cards()
	_play_enter(run)
	_status_label.text = "" if not _map_view.get_reachable().is_empty() else "No node is reachable."
	_info_label.text = (
			"Vote for the next node, then press Ready." if _link.is_coop()
			else "Choose the next node."
	)
	_info_label.theme_type_variation = &"MutedLabel" if _link.is_coop() else &"HeaderLabel"
	_hints.context = _map_context()
	_map_view.focus_first_reachable.call_deferred()
	# Follow-focus scrolls before the map's height is laid out, so each layout pass scrolls the
	# choices into view until they show; then never again, so the wheel stays free.
	_map_scroll.sort_children.connect(_on_map_scroll_sort_children)
	CampaignPlayback.play_pending(session)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)
	_follow_run_heirlooms(null)
	if _link != null:
		_link.close()
	if _gate != null:
		_gate.close()


func _input(event: InputEvent) -> void:
	# ASSUMPTION: (P24 511) the press that ends the motion still acts, as it would without it.
	if Motion.is_press(event):
		skip_motion()
	if _is_leaving or _link == null or not event.is_pressed() or event.is_echo():
		return
	if is_instance_valid(_run_heirlooms) and _run_heirlooms.is_navigable():
		if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(HEIRLOOMS_ACTION):
			get_viewport().set_input_as_handled()
			_run_heirlooms.close_focus()
		return
	if not event.is_action_pressed(TEAM_ACTION) or not _link.is_coop() or _pause_menu.is_open():
		return
	if _army_view.visible:
		get_viewport().set_input_as_handled()
		if _army_view.get_current_tab() == ArmyView.Tab.TEAM:
			_army_view.close()
		else:
			_army_view.show_tab(ArmyView.Tab.TEAM)
	elif not _is_drawing:
		get_viewport().set_input_as_handled()
		_open_army(ArmyView.Tab.TEAM)


func _unhandled_input(event: InputEvent) -> void:
	if _is_leaving or _is_drawing or _is_panel_open() or event.is_echo():
		return
	if event.is_action_pressed(ARMY_ACTION):
		get_viewport().set_input_as_handled()
		_open_army()
	elif event.is_action_pressed(HEIRLOOMS_ACTION):
		get_viewport().set_input_as_handled()
		_open_heirlooms()
	elif event.is_action_pressed(READY_ACTION) and _link.is_coop():
		get_viewport().set_input_as_handled()
		_press_ready()


# Disabled as it leaves (the host's swap freezes it, or the router while the next screen loads):
# the push in plays on a tween bound to the parent, which keeps processing.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED and _push_node != CampaignGraph.NO_NODE:
		var holder: Node = get_parent()
		if holder != null:
			_map_view.push_in(_push_node, holder)
		_push_node = CampaignGraph.NO_NODE


## The run bar's title while the map shows ([ScreenHost]).
func get_run_bar_title() -> String:
	return RUN_BAR_TITLE


## The hints the host's hint bar draws ([ScreenHost]).
func get_hint_source() -> HintSource:
	return _hints


## What the host's hint bar calls each action ([member hint_labels]).
func get_hint_labels() -> Dictionary[String, String]:
	return hint_labels


## The army view, with its Team and Swaps tabs in co-op, for tests and captures.
func get_army_view() -> ArmyView:
	return _army_view


## The Army button, for tests.
func get_army_button() -> Button:
	return _army_button


## The Heirlooms button, for tests.
func get_heirlooms_button() -> Button:
	return _heirlooms_button


## The map, for tests.
func get_map_view() -> CampaignMapView:
	return _map_view


## The info line's text, for tests.
func get_info_text() -> String:
	return _info_label.text


## The run bar's heirlooms the screen moves focus onto, for tests; null outside a [ScreenHost].
func get_heirloom_bar() -> HeirloomBar:
	return _run_heirlooms if is_instance_valid(_run_heirlooms) else null


## The status line's text, for tests.
func get_status_text() -> String:
	return _status_label.text


## The solo side panel's cards, one per stop the run can enter next, for tests and captures.
func get_stop_cards() -> Array[MapStopCard]:
	var cards: Array[MapStopCard] = []
	for child: Node in _stop_cards.get_children():
		if child is MapStopCard and not child.is_queued_for_deletion():
			cards.append(child as MapStopCard)
	return cards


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


## The pause menu, for tests and captures.
func get_pause_menu() -> PauseMenu:
	return _pause_menu


## Whether the drawn node shows while the team moves on, for tests and captures.
func is_drawing() -> bool:
	return _is_drawing


## Ends every sequence playing on the screen at once, each at its end: the reveal or pull out, the
## choice (going on at once), the pips, the draw, the swap offer. Any press calls it first.
func skip_motion() -> void:
	for owner_node: Node in [self, _map_view, _vote_status, _swap_status]:
		Motion.skip_sequence(owner_node)


## Whether any of the screen's sequences is playing, for tests and captures.
func is_motion_playing() -> bool:
	for owner_node: Node in [self, _map_view, _vote_status, _swap_status]:
		if Motion.is_playing(owner_node):
			return true
	return false


## Ends the drawn node's moment now: solo and the host go where the run belongs
## ([method RunScreen.go]). Its timer calls it after [member draw_moment]; tests and captures may
## call it sooner. Nothing on a client, before a draw shows, or once the screen is leaving.
func end_draw_moment() -> void:
	if _is_leaving or not _is_drawing or not _gate.routes_here() or not is_inside_tree():
		return
	_is_leaving = true
	RunScreen.go()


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


# Solo: a card per stop the run can enter next, in the map's column order, described for the
# seat's gold.
func _show_stop_cards() -> void:
	for child: Node in _stop_cards.get_children():
		_stop_cards.remove_child(child)
		child.queue_free()
	if _link.is_coop():
		return
	var run: CampaignRunState = _link.session.run
	var seat_run: SeatRun = run.seat_run(_link.seat)
	var gold: int = seat_run.gold if seat_run != null else 0
	for node_id: int in _map_view.get_reachable():
		var type: CampaignGraph.NodeType = run.graph.type_of(node_id)
		var color: Color = _map_view.type_colors.get(type, Color.GRAY)
		var letter: String = _map_view.type_letters.get(type, "?")
		var stop_name: String = CampaignMapView.TYPE_NAMES.get(type, "?")
		var card: MapStopCard = CARD_SCENE.instantiate()
		_stop_cards.add_child(card)
		card.show_stop(node_id, color, letter, stop_name, MapStopCard.description_of(type, gold))


# The vote's Ready, a ReadyToggle in the vote status.
func _ready_toggle() -> ReadyToggle:
	return _vote_status.get_continue_button() as ReadyToggle


# The hint context while the nodes have focus.
func _map_context() -> StringName:
	return HINT_VOTE if _link != null and _link.is_coop() else HINT_CONTEXT


# Whether a panel shows over the map: the army view, with its Team and Swaps tabs.
func _is_panel_open() -> bool:
	return _army_view.visible


# The ScreenHost the screen is shown in; null when opened alone (tests).
func _host() -> ScreenHost:
	var node: Node = get_parent()
	while node != null:
		var host: ScreenHost = node as ScreenHost
		if host != null:
			return host
		node = node.get_parent()
	return null


# The host's hint bar, whose glyphs the vote's Ready shows; null outside a host.
func _host_hint_bar() -> ControlHintBar:
	var host: ScreenHost = _host()
	return host.get_hint_bar().get_bar() if host != null else null


# The host's run bar's heirlooms; null outside a host.
func _host_heirlooms() -> HeirloomBar:
	var host: ScreenHost = _host()
	return host.get_run_bar().get_heirloom_bar() if host != null else null


# Follows bar's focus for the hints, letting go of the one followed before: the bar outlives the
# screen, so it is let go in _exit_tree, its focus dropped.
func _follow_run_heirlooms(bar: HeirloomBar) -> void:
	if is_instance_valid(_run_heirlooms):
		_run_heirlooms.set_navigable(false)
		if _run_heirlooms.navigation_started.is_connected(_on_heirloom_bar_navigation_started):
			_run_heirlooms.navigation_started.disconnect(_on_heirloom_bar_navigation_started)
		if _run_heirlooms.navigation_ended.is_connected(_on_heirloom_bar_navigation_ended):
			_run_heirlooms.navigation_ended.disconnect(_on_heirloom_bar_navigation_ended)
	_run_heirlooms = bar
	if bar != null:
		bar.navigation_started.connect(_on_heirloom_bar_navigation_started)
		bar.navigation_ended.connect(_on_heirloom_bar_navigation_ended)


# Each teammate's vote and swaps, for the Team tab's notes.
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
		_leave_after_choice()
		return
	if is_answer:
		_status_label.text = ""
	_army_view.note_batch(batch, _link.seat)
	_show_coop()
	_show_stop_cards()
	if _army_view.visible and (_link.touches_seat(batch) or _names_seat_in_swap(batch)):
		_army_view.refresh()
	if _link.is_coop():
		_army_view.refresh_team(_team_notes())
	_army_view.refresh_swaps()


# The run left the map with no draw (solo's choice, or a co-op run down to one seat): the chosen
# stop presses and the route dashes to it (motion.md, Choose a stop), then solo and the host go on
# and the map pushes in on the stop as it leaves. The run is already there; any press ends the
# moment at once. A client waits for the host's route.
func _leave_after_choice() -> void:
	_is_leaving = true
	var run: CampaignRunState = _link.session.run
	var chosen: int = run.node
	var from: int = CampaignGraph.NO_NODE
	if run.visited.size() >= 2 and run.visited[run.visited.size() - 1] == chosen:
		from = run.visited[run.visited.size() - 2]
	_push_node = chosen
	var moment: Tween = _map_view.play_choice(from, chosen)
	# Under instant the moment ended as it was tracked, its finished signal already gone.
	if moment == null or not moment.is_valid() or not moment.is_running():
		_go_on_after_choice()
		return
	moment.finished.connect(_go_on_after_choice)


func _go_on_after_choice() -> void:
	if is_inside_tree() and _gate.routes_here():
		RunScreen.go()


# The screen's entrance (motion.md): the run's first map reveals floor by floor from the bottom,
# the view easing to the choices; a return pulls out to the current stop. The ScreenHost's swap
# fades it in meanwhile; focus is placed as without motion.
func _play_enter(run: CampaignRunState) -> void:
	if run.node == CampaignGraph.NO_NODE:
		_eases_view = not Motion.reduced
		_map_view.reveal_floors()
		return
	# ASSUMPTION: (P24 502) the ScreenSlot's 16-unit rise still plays beside the pull out's scale.
	_map_view.pull_out(run.node)


# A seed the same on every seat for one draw, from what every seat's run holds after it: the
# floor, the drawn stop and each seat's vote, in seat order. Feeds only the draw's cosmetic steps;
# integer overflow wraps alike on every machine.
# ASSUMPTION: (P24 505) motion.md's "shared seed" is this one, not the run's RNG: nothing is sent.
func _draw_seed(run: CampaignRunState, drawn: int) -> int:
	var seed_value: int = run.floor_number * _SEED_PRIME + drawn
	for seat: int in run.seat_numbers():
		var vote: int = run.route_votes.get(seat, CampaignGraph.NO_NODE)
		seed_value = seed_value * _SEED_PRIME + seat * run.graph.node_count() + vote
	return seed_value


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
# focusable, the draw's votes on their nodes (followers marked in the status) and the draw's frame
# stepping through them to it (motion.md). Solo and the host move the team on after draw_moment,
# the map pushing in on the drawn stop; a client waits for the host's route.
func _show_draw(drawn: int, followers: PackedInt32Array) -> void:
	_is_drawing = true
	_is_draw_sent = false
	_army_view.close()
	if is_instance_valid(_run_heirlooms):
		_run_heirlooms.close_focus()
	var run: CampaignRunState = _link.session.run
	# The drawn node was in view while voting; the rebuild would scroll the map back to its top.
	var kept_scroll: int = _map_scroll.scroll_vertical
	_map_view.show_run(run, false)
	_map_view.drops_new_votes = false
	_map_view.show_votes(run.route_votes, _link.seat)
	_push_node = drawn
	var voted: PackedInt32Array = PackedInt32Array(run.route_votes.values())
	_map_view.play_draw(voted, drawn, _draw_seed(run, drawn))
	_map_scroll.set_deferred(&"scroll_vertical", kept_scroll)
	_vote_status.show_draw(run, _link.seat, drawn, followers)
	_swap_status.show_swaps(run, _link.seat)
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


# ready_toggle: presses the vote's Ready as a click would; greyed ("vote first"), says why.
func _press_ready() -> void:
	if not _ready_toggle().press():
		_status_label.text = "Vote for a node before you're Ready."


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
	if _army_view.visible and _army_view.get_current_tab() == ArmyView.Tab.SWAPS:
		_army_view.show_swap_refusal(reason)
	elif _army_view.visible:
		_army_view.show_problem("Can't do that: %s." % [reason])
	else:
		_status_label.text = "Can't go there: %s." % [reason]


# Scrolls the focused choice (else the first) into view after a layout pass; done once it shows.
# On the run's first map the view eases there (motion.md, Start run → map) over Motion's Reveal.
func _reveal_choices() -> void:
	var reachable: PackedInt32Array = _map_view.get_reachable()
	if _is_revealed or _is_view_easing or reachable.is_empty() or not is_inside_tree():
		return
	var target: Control = _map_view.get_node_button(reachable[0])
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused is MapNodeButton:
		target = focused
	if _map_scroll.get_global_rect().encloses(target.get_global_rect()):
		_is_revealed = true
		return
	var from: int = _map_scroll.scroll_vertical
	_map_scroll.ensure_control_visible(target)
	var to: int = _map_scroll.scroll_vertical
	if not _eases_view or Motion.reduced or to == from:
		return
	_map_scroll.scroll_vertical = from
	_is_view_easing = true
	var eased: Tween = Motion.tween(self)
	Motion.apply_ease(eased.tween_property(
			_map_scroll, ^"scroll_vertical", to, Motion.seconds(Motion.Duration.REVEAL)
	), Motion.Ease.MOVE)
	eased.tween_callback(_end_view_ease)
	Motion.track(self, eased)


func _end_view_ease() -> void:
	_is_view_easing = false
	_eases_view = false
	_reveal_choices.call_deferred()


func _on_map_scroll_sort_children() -> void:
	if not _is_revealed:
		_reveal_choices.call_deferred()


# Ending a run routes away from the map, but an inspect can still arrive after the run is gone.
# The inspected stop's card is outlined, solo.
func _on_map_view_node_inspected(node_id: int) -> void:
	var session: CampaignSession = CampaignService.session
	if session == null or session.run == null:
		return
	var where: String = RouteVoteStatus.node_text(session.run.graph, node_id)
	var hint: String = "  (vote for it)" if _link.is_coop() else "  (choose it)"
	_info_label.text = where + (hint if _map_view.get_reachable().has(node_id) else "")
	for card: MapStopCard in get_stop_cards():
		card.set_highlighted(card.node_id == node_id)


# Opens the army view on tab to view and scrap, remembering the focus to give back; the view sets
# the hint context of each tab.
func _open_army(tab: ArmyView.Tab = ArmyView.Tab.GEAR) -> void:
	if _is_leaving or _is_drawing or _army_view.visible:
		return
	_focus_before_army = get_viewport().gui_get_focus_owner()
	var notes: Dictionary[int, String] = {}
	if _link.is_coop():
		notes = _team_notes()
	_army_view.open(_link.session, _link.seat, ArmyView.Mode.VIEW, tab, notes)


# Moves focus onto the run bar's heirlooms, or back off them; nothing outside a host or while the
# seat holds none.
func _open_heirlooms() -> void:
	if _is_leaving or _is_drawing or not is_instance_valid(_run_heirlooms):
		return
	if _run_heirlooms.is_navigable():
		_run_heirlooms.close_focus()
	else:
		_run_heirlooms.open_focus()


func _on_army_view_command_ready(command: CampaignCommand) -> void:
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


# Steam reported a name late: the open Team tab's notes again, each row redrawn in place so focus
# on a teammate's heirlooms stays (TeamList.refresh() would rebuild the rows and drop it).
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	var shows_team: bool = (
			_army_view.visible and _army_view.get_current_tab() == ArmyView.Tab.TEAM
	)
	if _is_leaving or _link == null or _link.session == null or not shows_team:
		return
	var notes: Dictionary[int, String] = _team_notes()
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	for row: TeammateRow in _army_view.get_team_list().get_rows():
		var note: String = notes.get(row.shown_seat, "")
		row.show_seat(_link.session.run, row.shown_seat, catalog, note)
