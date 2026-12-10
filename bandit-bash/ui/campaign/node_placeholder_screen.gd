# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     node_placeholder_screen.gd
# Author:
# Created:  November 14, 2026
# Modified: December 10, 2026
# ==============================================================================

extends Control
## The quiet road: an Unknown node with no event open, one that became an event when no event can
## be drawn there ([OpenEventCommand] refused), or one not rolled: nothing happens here. Shown in a
## [ScreenHost] under the run bar (titled as the node's type) and its hint bar: the node's badge,
## where it is ("Floor 8 · Unknown"), its type as the title, the note and Continue.[br]
## Continue ([ReadyToggle], Ready in co-op, taken back by a refusal) is the seat's Ready at the
## ready gate ([ScreenGate], each seat's state in the [TeamReadyStatus]); once every seat is
## through (solo: at once) [LeaveNodeCommand] goes through a [CampaignLink], which saves, and the
## run returns to the map. The node stays visited and its floor locked, so a route through it
## still reaches the Boss. With the game's events it never shows in play, as only the shrine has an
## eligibility rule. Opened at another stage, it sends the run on. Heirlooms moves focus onto the
## run bar's; in co-op, Team opens the [TeamPanel]; Army shows the [ArmyView] to view and scrap
## ([ArmyViewLink]); facts ([CampaignPlayback]) play after each batch.
##
## @tutorial(Campaign and run flow): docs/plans/2026-10-24-campaign-run-flow.md

# ============================================================
# INPUT MAP SETUP (project.godot [input]; ui_* through the GUI unless named here):
#   "ui_accept"      -> Enter, Space; pad A [Cross]     (press Continue, which has focus)
#   "ui_cancel"      -> Esc; pad B [Circle]   (the pause menu, which reads it; while the heirlooms
#                       have focus, read here in _input: back to Continue; the team panel reads its
#                       own)
#   "open_menu"      -> no key; pad Menu      (the pause menu, which reads it)
#   "open_heirlooms" -> H; pad R3             (read in _unhandled_input: focus onto the run bar's
#                       heirlooms, left and right between their icons, the hints HEIRLOOMS; again,
#                       or ui_cancel, back to Continue)
#   "ready_toggle"   -> R; pad Y              (co-op, read in _unhandled_input: presses Continue,
#                       the seat's Ready, or takes it back)
#   "team_panel"     -> Tab; pad X            (co-op, read in _input before the GUI, which takes
#                       Tab for focus: opens the team panel; again closes it. Not while the co-op
#                       menu or the army view is open)
#   "open_army"      -> U; pad L3             (read in _unhandled_input off the heirlooms: the army
#                       view, which reads its own keys while shown; the screen reads none then)
#   Mouse: a click on Continue, Team or Army; hovering an heirloom shows its tooltip.
# ============================================================

# ASSUMPTION: the Note label's copy in the scene, "The road is quiet. Nothing happens here." (P08
# question 71).

## The hint context while the placeholder shows.
const HINT_CONTEXT: StringName = &"NODE"

## The hint context in a session, where Continue is the seat's Ready.
const HINT_COOP: StringName = &"NODE_COOP"

## The input action that moves focus onto the run bar's heirlooms.
const HEIRLOOMS_ACTION: StringName = &"open_heirlooms"

## The input action that opens the army view.
const ARMY_ACTION: StringName = &"open_army"

## The input action that presses Continue, the seat's Ready.
const READY_ACTION: StringName = &"ready_toggle"

## The input action that opens and closes the team panel.
const TEAM_ACTION: StringName = &"team_panel"

## The node type's badge colour; the board draws the quiet road's in the accent token.
const BADGE_COLOR: StringName = UiTokens.ACCENT

## The node's badge, a circle with its letter.[br]
## [b]Units:[/b] base units, its side. Taken from the quiet road's board.
@export_range(40.0, 160.0, 1.0) var badge_size: float = 92.0

## What the host's hint bar calls each action, by action or [code]CONTEXT/action[/code], as
## [member ControlHintBar.labels] reads them ([method get_hint_labels]).
@export var hint_labels: Dictionary[String, String] = {}

var _is_leaving: bool = false
var _link: CampaignLink = null
var _gate: ScreenGate = null
var _context: StringName = HINT_CONTEXT
# The node's type name, the run bar's title; empty until the screen opens on the run.
var _bar_title: String = ""
# The run bar's heirlooms while followed (shown in a ScreenHost); null outside one.
var _run_heirlooms: HeirloomBar = null
var _army: ArmyViewLink = null

@onready var _badge: Label = %Badge
@onready var _eyebrow_label: Label = %Eyebrow
@onready var _title_label: Label = %Title
@onready var _status_label: Label = %Status
@onready var _continue_button: ReadyToggle = %ContinueButton
@onready var _team_button: Button = %TeamButton
@onready var _army_button: Button = %ArmyButton
@onready var _army_view: ArmyView = %ArmyView
@onready var _ready_status: TeamReadyStatus = %TeamReadyStatus
@onready var _team_panel: TeamPanel = %TeamPanel
@onready var _hints: ScreenHints = %ScreenHints
@onready var _pause_menu: PauseMenu = %PauseMenu


func _ready() -> void:
	var session: CampaignSession = CampaignService.session
	if RunScreen.of(session) != SceneRouter.Screen.NODE_PLACEHOLDER:
		_is_leaving = true
		RunScreen.go()
		return
	_link = CampaignLink.new(
			session, CampaignService.local_seat(), CampaignService.submit_command
	)
	_link.batch_resolved.connect(_on_link_batch_resolved)
	_link.refused.connect(_on_link_refused)
	var run: CampaignRunState = session.run
	_follow_run_heirlooms(_host_heirlooms())
	var type: CampaignGraph.NodeType = run.graph.type_of(run.node)
	var type_name: String = CampaignMapView.TYPE_NAMES.get(type, "?")
	_bar_title = type_name
	_title_label.text = type_name
	_eyebrow_label.text = RouteVoteStatus.node_text(run.graph, run.node)
	_badge.custom_minimum_size = Vector2(badge_size, badge_size)
	_badge.text = "?" if type == CampaignGraph.NodeType.UNKNOWN else type_name.left(1)
	MapStopCard.paint_badge(_badge, UiTokens.color(BADGE_COLOR), badge_size)
	_gate = ScreenGate.new(SceneRouter.Screen.NODE_PLACEHOLDER, _ready_status)
	_gate.released.connect(_on_gate_released)
	_continue_button.is_coop = _link.is_coop()
	_continue_button.hint_bar = _host_hint_bar()
	_continue_button.pressed.connect(_on_continue_button_pressed)
	_continue_button.ready_changed.connect(_on_continue_button_ready_changed)
	_team_button.visible = _link.is_coop()
	_team_button.pressed.connect(_open_team)
	_army = ArmyViewLink.new(_army_view, _link, _continue_button)
	_army.closed.connect(_on_army_closed)
	_army_button.pressed.connect(_open_army)
	_context = HINT_COOP if _gate.is_gated() else HINT_CONTEXT
	_hints.context = _context
	_continue_button.grab_focus.call_deferred()


func _exit_tree() -> void:
	_follow_run_heirlooms(null)
	if _link != null:
		_link.close()
	if _gate != null:
		_gate.close()


func _input(event: InputEvent) -> void:
	if _is_leaving or _link == null or not event.is_pressed() or event.is_echo():
		return
	if _army.is_open():
		return
	if is_instance_valid(_run_heirlooms) and _run_heirlooms.is_navigable():
		if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(HEIRLOOMS_ACTION):
			get_viewport().set_input_as_handled()
			_run_heirlooms.close_focus()
		return
	if not event.is_action_pressed(TEAM_ACTION) or not _link.is_coop() or _pause_menu.is_open():
		return
	get_viewport().set_input_as_handled()
	if _team_panel.visible:
		_team_panel.close()
	else:
		_open_team()


func _unhandled_input(event: InputEvent) -> void:
	if _is_leaving or _link == null or _team_panel.visible or event.is_echo():
		return
	if _army.is_open():
		return
	if event.is_action_pressed(ARMY_ACTION):
		get_viewport().set_input_as_handled()
		_open_army()
	elif event.is_action_pressed(HEIRLOOMS_ACTION):
		get_viewport().set_input_as_handled()
		if is_instance_valid(_run_heirlooms):
			_run_heirlooms.open_focus()
	elif event.is_action_pressed(READY_ACTION) and _link.is_coop():
		get_viewport().set_input_as_handled()
		_continue_button.press()


## The run bar's title, the node's type ([ScreenHost]).
func get_run_bar_title() -> String:
	return _bar_title


## The hints the host's hint bar draws ([ScreenHost]).
func get_hint_source() -> HintSource:
	return _hints


## What the host's hint bar calls each action ([member hint_labels]).
func get_hint_labels() -> Dictionary[String, String]:
	return hint_labels


## The Continue button, a [ReadyToggle], for tests.
func get_continue_button() -> Button:
	return _continue_button


## The Team button, shown in co-op, for tests.
func get_team_button() -> Button:
	return _team_button


## Army, the button, for tests.
func get_army_button() -> Button:
	return _army_button


## The army view, for tests and captures.
func get_army_view() -> ArmyView:
	return _army_view


## Who the team waits for, from the ready gate's state, shown in a session; for tests and
## captures.
func get_ready_status() -> TeamReadyStatus:
	return _ready_status


## The team panel, for tests and captures.
func get_team_panel() -> TeamPanel:
	return _team_panel


## The status line's text, for tests.
func get_status_text() -> String:
	return _status_label.text


## The title's text, the node's type, for tests.
func get_title_text() -> String:
	return _title_label.text


## Where the node is ("Floor 8 · Unknown"), above the title, for tests.
func get_eyebrow_text() -> String:
	return _eyebrow_label.text


## The run bar's heirlooms the screen moves focus onto, for tests; null outside a [ScreenHost].
func get_heirloom_bar() -> HeirloomBar:
	return _run_heirlooms if is_instance_valid(_run_heirlooms) else null


## The pause menu, for tests and captures.
func get_pause_menu() -> PauseMenu:
	return _pause_menu


# The ScreenHost the screen is shown in; null when opened alone (tests).
func _host() -> ScreenHost:
	var node: Node = get_parent()
	while node != null:
		var host: ScreenHost = node as ScreenHost
		if host != null:
			return host
		node = node.get_parent()
	return null


# The host's hint bar, whose glyphs Continue shows; null outside a host.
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


# A second press takes the seat's Ready back.
func _on_continue_button_ready_changed(is_ready: bool) -> void:
	if not _is_leaving and not is_ready:
		_gate.set_ready(false)


# The press into Ready; a take-back comes as ready_changed.
func _on_continue_button_pressed() -> void:
	if not _is_leaving and not _continue_button.is_taking_back():
		_gate.set_ready(true)


# Every seat is through (solo: the press): the host's or solo's Leave. The army view closes first,
# so a refusal that follows is the Leave's.
func _on_gate_released() -> void:
	if _is_leaving:
		return
	_army_view.close()
	_link.send(LeaveNodeCommand.new(_link.seat))


# Any seat's batch: one the screen follows plays its facts and, once the run left the node, moves
# the team on (the host and solo; a client waits for the route).
func _on_link_batch_resolved(batch: CampaignBatch, is_answer: bool) -> void:
	if _is_leaving:
		return
	var follows: bool = _link.moves_with(batch, is_answer)
	if follows:
		CampaignPlayback.play_pending(_link.session)
	if RunScreen.of(_link.session) != SceneRouter.Screen.NODE_PLACEHOLDER:
		if follows:
			_is_leaving = true
			if _gate.routes_here():
				RunScreen.go()
		return
	_team_panel.refresh()


# Ready goes back; a refused Leave after the gate let the team through opens it again (host). A
# refusal while the army view shows is its own, shown there.
func _on_link_refused(reason: String) -> void:
	if _army.is_open():
		return
	_continue_button.set_ready(false)
	if not _gate.hand_off_refused() and _gate.is_ready():
		_gate.set_ready(false)
	_status_label.text = "Couldn't leave: %s." % [reason]


# Opens the team panel over the screen.
func _open_team() -> void:
	_team_panel.open(_link.session, _link.seat)


# The army view over the screen, to view and scrap; the heirlooms let go first.
func _open_army() -> void:
	if _is_leaving or _team_panel.visible:
		return
	if is_instance_valid(_run_heirlooms) and _run_heirlooms.is_navigable():
		_run_heirlooms.close_focus()
	_army.open()


func _on_army_closed() -> void:
	_hints.context = _context


func _on_heirloom_bar_navigation_started() -> void:
	_hints.context = HeirloomBar.HINT_CONTEXT


func _on_heirloom_bar_navigation_ended() -> void:
	_hints.context = _context
