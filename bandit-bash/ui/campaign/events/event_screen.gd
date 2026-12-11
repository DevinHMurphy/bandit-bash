# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     event_screen.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

extends Control
## The event an Unknown node holds, for the local seat: the [EventPanel], shown in a [ScreenHost]
## under its run bar ("Event", the seat's heirlooms) and over its hint bar; in co-op, Team opens
## the [TeamPanel] with each teammate's vote or choice. Army, or U, shows the [ArmyView] over the
## event to view and scrap ([ArmyViewLink]) wherever the panel shows its Army button.
##
## Commands go through a [CampaignLink] ([method CampaignService.submit_command], which saves),
## and the screen rebuilds from what the session reports: the seat's own batches show the saved
## step again (a quit Continues there), a teammate's updates votes and choices but keeps the seat's
## picks, and a refusal shows on the panel. Facts play ([CampaignPlayback]). Leave or Fight (the
## panel's [ReadyToggle]) is the seat's Ready at the ready gate ([ScreenGate]); once every seat is
## through (solo: at once) [LeaveNodeCommand] goes, or the team goes to a pending battle
## ([method RunScreen.go]). Opened elsewhere, it sends the run on. Uses the game's events.
## @tutorial(Events and curses plan): docs/plans/2026-11-12-events-and-curses.md

# ============================================================
# INPUT MAP SETUP (project.godot [input]; ui_* through the GUI and the panel, whose own block
# lists what it reads):
#   "ui_up" / "ui_down"    -> arrows; d-pad, left stick      (along the option cards, a picker,
#                             the hand-over's rows or a placement; down from the cards to Leave
#                             or Team; the team panel's rows)
#   "ui_left" / "ui_right" -> arrows; d-pad, left stick      (between a two-column picker's rows,
#                             the rune slots, Leave and Team, the heirlooms)
#   "ui_accept"            -> Enter, Space; pad A [Cross]    (choose or vote for the focused card,
#                             press the focused choice or place, or Leave / Fight / Team)
#   "ui_cancel"            -> Esc; pad B [Circle] (Back in a pick, read by the panel or the
#                             placement panel; the team panel reads it while open; on the cards
#                             and the outcome the pause menu reads it; while the heirlooms have
#                             focus, read here in _input: back to the event)
#   "open_menu"            -> no key; pad Menu    (the pause menu, which reads it)
#   "open_heirlooms"       -> H; pad R3           (read in _unhandled_input: focus onto the run
#                             bar's heirlooms; again, or ui_cancel, back to the event)
#   "ready_toggle"         -> R; pad Y            (co-op, read in _unhandled_input while Leave or
#                             Fight shows: presses it, the seat's Ready, or takes Ready back)
#   "team_panel"           -> Tab; pad X          (co-op, read in _input before the GUI, which
#                             takes Tab for focus, while Team shows: opens the team panel; again
#                             closes it. Not while the army view or the pause menu is open)
#   "open_army"            -> U; pad L3           (read in _unhandled_input while the panel's Army
#                             shows and nothing is open over the event: the army view, to view
#                             and scrap; it reads its own keys while shown, and the screen reads
#                             none of its own)
#   Mouse: a click on a card, choice, Leave, Army or Team presses it; hovering an heirloom or a
#   keyword shows its tooltip.
# ============================================================

## The hint context of each step of the panel; the outcome's is [constant FIGHT_CONTEXT] with a
## surprise combat pending.
const HINT_CONTEXTS: Dictionary[EventPanel.Step, StringName] = {
	EventPanel.Step.CLOSED: &"DONE",
	EventPanel.Step.OPTIONS: &"OPTIONS",
	EventPanel.Step.VOTE: &"VOTE",
	EventPanel.Step.DRAWN: &"OPTIONS",
	EventPanel.Step.CHOOSER: &"CHOOSE",
	EventPanel.Step.PLACEMENT: &"CHOOSE",
	EventPanel.Step.RUNE: &"CHOOSE",
	EventPanel.Step.OUTCOME: &"DONE",
	EventPanel.Step.LEAVING: &"CHOOSE",
	EventPanel.Step.HAND_OVER: &"HAND_OVER",
}

## The outcome's hint context while a surprise combat waits.
const FIGHT_CONTEXT: StringName = &"FIGHT"

## Each step context that Leave or Fight presses, by its form in a session, where the press is the
## seat's Ready.
const COOP_CONTEXTS: Dictionary[StringName, StringName] = {
	&"DONE": &"DONE_COOP",
	&"FIGHT": &"FIGHT_COOP",
}

## The cards' hint context in co-op, where Team opens the team panel.
const OPTIONS_COOP_CONTEXT: StringName = &"OPTIONS_COOP"

## The hint context while the Team button holds focus, on whatever step shows it: accept opens
## the team panel, whatever the step's own accept does.
const TEAM_FOCUS_CONTEXT: StringName = &"ON_TEAM"

## The outcome's hint context while teammates still choose: Leave is closed, so accept presses
## whatever has focus (Team in co-op).
const WAITING_CONTEXT: StringName = &"WAITING"

## The run bar's title while the event shows.
const RUN_BAR_TITLE: String = "Event"  # ASSUMPTION: (P24 240)

## The input action that moves focus onto the run bar's heirlooms.
const HEIRLOOMS_ACTION: StringName = &"open_heirlooms"

## The input action that presses Leave or Fight, the seat's Ready, in co-op.
const READY_ACTION: StringName = &"ready_toggle"  # ASSUMPTION: (P24 241)

## The input action that opens and closes the team panel, in co-op.
const TEAM_ACTION: StringName = &"team_panel"  # ASSUMPTION: (P24 241)

## The input action that opens the army view.
const ARMY_ACTION: StringName = &"open_army"

## What the host's hint bar calls each action, by action or [code]CONTEXT/action[/code], as
## [member ControlHintBar.labels] reads them ([method get_hint_labels]).
@export var hint_labels: Dictionary[String, String] = {}

var _is_leaving: bool = false
var _step_context: StringName = &"OPTIONS"
var _is_on_heirlooms: bool = false
var _seat: int = CampaignData.HOST_SEAT
var _link: CampaignLink = null
var _gate: ScreenGate = null
# The run bar's heirlooms while followed (shown in a ScreenHost); null outside one.
var _run_heirlooms: HeirloomBar = null
var _army: ArmyViewLink = null

@onready var _panel: EventPanel = %EventPanel
@onready var _team_panel: TeamPanel = %TeamPanel
@onready var _army_view: ArmyView = %ArmyView
@onready var _hints: ScreenHints = %ScreenHints
@onready var _pause_menu: PauseMenu = %PauseMenu


func _ready() -> void:
	var session: CampaignSession = CampaignService.session
	if RunScreen.of(session) != SceneRouter.Screen.EVENT:
		_is_leaving = true
		RunScreen.go()
		return
	_seat = CampaignService.local_seat()
	_link = CampaignLink.new(session, _seat, CampaignService.submit_command)
	_link.batch_resolved.connect(_on_link_batch_resolved)
	_link.refused.connect(_on_link_refused)
	_gate = ScreenGate.new(SceneRouter.Screen.EVENT, _panel.get_ready_status())
	_gate.released.connect(_on_gate_released)
	_follow_run_heirlooms(_host_heirlooms())
	_panel.step_changed.connect(_on_panel_step_changed)
	_panel.command_ready.connect(_on_panel_command_ready)
	_panel.leave_requested.connect(_on_panel_leave_requested)
	_panel.team_requested.connect(_on_panel_team_requested)
	_team_panel.closed.connect(_on_team_panel_closed)
	# After the screen's own link handlers, so the view redraws last. No fallback: the panel's
	# first choice takes focus back instead (_on_army_closed).
	_army = ArmyViewLink.new(_army_view, _link, null)
	_army.closed.connect(_on_army_closed)
	_panel.army_requested.connect(_open_army)
	get_viewport().gui_focus_changed.connect(_on_viewport_gui_focus_changed)
	_panel.offers_team = _link.is_coop()
	_panel.offers_army = true
	var leave: ReadyToggle = _panel.get_leave_button() as ReadyToggle
	if leave != null:
		leave.hint_bar = _host_hint_bar()
		leave.ready_changed.connect(_on_leave_ready_changed)
	_panel.open(session, _seat)
	CampaignPlayback.play_pending(session)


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
	if _team_panel.visible:
		get_viewport().set_input_as_handled()
		_team_panel.close()
	elif _panel.get_team_button().is_visible_in_tree():
		get_viewport().set_input_as_handled()
		_on_panel_team_requested()


func _unhandled_input(event: InputEvent) -> void:
	if _is_leaving or _link == null or _team_panel.visible or event.is_echo():
		return
	if _army.is_open():
		return
	if event.is_action_pressed(ARMY_ACTION) and not _is_on_heirlooms:
		get_viewport().set_input_as_handled()
		_open_army()
		return
	if event.is_action_pressed(HEIRLOOMS_ACTION):
		get_viewport().set_input_as_handled()
		_open_heirlooms()
		return
	if not event.is_action_pressed(READY_ACTION) or not _link.is_coop():
		return
	var leave: ReadyToggle = _panel.get_leave_button() as ReadyToggle
	if leave != null and leave.is_visible_in_tree():
		get_viewport().set_input_as_handled()
		leave.press()


## The run bar's title while the event shows ([ScreenHost]).
func get_run_bar_title() -> String:
	return RUN_BAR_TITLE


## The hints the host's hint bar draws ([ScreenHost]).
func get_hint_source() -> HintSource:
	return _hints


## What the host's hint bar calls each action ([member hint_labels]).
func get_hint_labels() -> Dictionary[String, String]:
	return hint_labels


## Shows the open event again from [param pool], read with [param catalog] (null: the game's
## own): for tests and captures, whose test-only events the game's pool lacks.
func reopen(pool: EventPool, catalog: EffectCatalog.Index = null) -> void:
	_panel.open(CampaignService.session, _seat, pool, catalog)


## The event panel, for tests and captures.
func get_panel() -> EventPanel:
	return _panel


## The run bar's heirlooms the screen moves focus onto, for tests; null outside a [ScreenHost].
func get_heirloom_bar() -> HeirloomBar:
	return _run_heirlooms if is_instance_valid(_run_heirlooms) else null


## The team panel, for tests and captures.
func get_team_panel() -> TeamPanel:
	return _team_panel


## The army view, for tests and captures.
func get_army_view() -> ArmyView:
	return _army_view


## The pause menu, for tests.
func get_pause_menu() -> PauseMenu:
	return _pause_menu


## The hint context shown, for tests.
func get_hint_context() -> StringName:
	return _hints.context


# Whether the run has left this event: it stands elsewhere, and no surprise combat chosen here
# waits for its Fight (which shows on the outcome until pressed).
func _has_left_event() -> bool:
	var run: CampaignRunState = _link.session.run
	if RunScreen.of(_link.session) == SceneRouter.Screen.EVENT:
		return false
	return not run.events.is_combat_pending_at(run.floor_number, run.node)


# Each teammate's vote or choice as a note for the team panel's rows.
func _team_notes() -> Dictionary[int, String]:
	var notes: Dictionary[int, String] = {}
	var view: EventView = _panel.get_view()
	for teammate: int in _link.teammates():
		notes[teammate] = EventTeamStatus.choice_text(view, teammate) if view.is_open() else ""
	return notes


# The ScreenHost the screen is shown in; null when opened alone.
func _host() -> ScreenHost:
	var node: Node = get_parent()
	while node != null:
		var host: ScreenHost = node as ScreenHost
		if host != null:
			return host
		node = node.get_parent()
	return null


# The host's hint bar, whose glyphs Leave's Ready shows; null outside a host.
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


# Focus onto the run bar's heirlooms, or back off them.
func _open_heirlooms() -> void:
	if not is_instance_valid(_run_heirlooms):
		return
	if _run_heirlooms.is_navigable():
		_run_heirlooms.close_focus()
	else:
		_run_heirlooms.open_focus()


func _on_panel_command_ready(command: CampaignCommand) -> void:
	if _is_leaving:
		return
	if command == null:
		_panel.show_problem("Can't do that: no run in progress.")
		return
	_link.send(command)


# Leave or Fight pressed into Ready: the seat's Ready at the gate.
func _on_panel_leave_requested() -> void:
	if _is_leaving:
		return
	_gate.set_ready(true)


# A second press takes Ready back; the press into Ready comes as leave_requested.
func _on_leave_ready_changed(is_ready: bool) -> void:
	if _is_leaving or is_ready:
		return
	_gate.set_ready(false)


# Every seat is through (solo: the press): the host or solo goes to the pending battle, or leaves.
func _on_gate_released() -> void:
	if _is_leaving:
		return
	if _panel.get_view().is_combat_pending:
		_is_leaving = true
		RunScreen.go()
		return
	_link.send(LeaveNodeCommand.new(_seat))


func _on_panel_team_requested() -> void:
	_team_panel.open(_link.session, _seat, _team_notes())


# Any seat's batch: one the screen follows plays its facts and, once the run has left the event,
# moves the team on (the host and solo; a client waits for the route). While the run is still
# here, the seat's own batches show the saved step again and a teammate's updates the team's
# parts, keeping the seat's picks under way. The run bar follows the session itself.
func _on_link_batch_resolved(batch: CampaignBatch, is_answer: bool) -> void:
	if _is_leaving:
		return
	var follows: bool = _link.moves_with(batch, is_answer)
	if follows:
		CampaignPlayback.play_pending(_link.session)
	if _has_left_event():
		if follows:
			_is_leaving = true
			if _gate.routes_here():
				RunScreen.go()
		return
	if batch.seat == _seat:
		_panel.refresh()
	else:
		_panel.refresh_team()
	_team_panel.refresh(_team_notes())


# A refusal of the seat's own command says why where it was made; teammates are named. Ready goes
# back (the panel takes Leave's back); a refused Leave after the gate let the team through opens
# it again (host).
func _on_link_refused(reason: String) -> void:
	if _is_leaving:
		return
	_panel.show_problem("Can't do that: %s." % [reason])
	if not _gate.hand_off_refused() and _gate.is_ready():
		_gate.set_ready(false)


func _on_panel_step_changed(step: EventPanel.Step) -> void:
	_step_context = HINT_CONTEXTS.get(step, &"OPTIONS")
	var view: EventView = _panel.get_view()
	if step == EventPanel.Step.OUTCOME and not view.is_finished:
		_step_context = WAITING_CONTEXT
	elif step == EventPanel.Step.OUTCOME and view.is_combat_pending:
		_step_context = FIGHT_CONTEXT
	if _gate.is_gated():
		_step_context = COOP_CONTEXTS.get(_step_context, _step_context)
	if _link.is_coop() and _step_context == &"OPTIONS":
		_step_context = OPTIONS_COOP_CONTEXT
	if not _team_panel.visible:
		_show_hints()


# The step's hints, or Team's while it holds focus; the team panel, the army view and the heirloom
# bar keep their own while open.
func _show_hints() -> void:
	if _is_on_heirlooms or _army.is_open():
		return
	var team_button: Button = _panel.get_team_button()
	var is_on_team: bool = team_button.is_visible_in_tree() and team_button.has_focus()
	_hints.context = TEAM_FOCUS_CONTEXT if is_on_team else _step_context


func _on_team_panel_closed() -> void:
	_show_hints()


# The army view over the event, to view and scrap; only on the steps whose Army button shows (no
# picks under way), and not while the team panel or the pause menu is open.
func _open_army() -> void:
	if _is_leaving or _team_panel.visible or _pause_menu.is_open():
		return
	if not _panel.get_army_button().is_visible_in_tree():
		return
	if is_instance_valid(_run_heirlooms) and _run_heirlooms.is_navigable():
		_run_heirlooms.close_focus()
	_army.open()


# The step's hints again; focus back where it was, or on the panel's first choice when that is
# gone (a mouse open).
func _on_army_closed() -> void:
	_show_hints()
	if get_viewport().gui_get_focus_owner() == null:
		_panel.focus_first()


func _on_heirloom_bar_navigation_started() -> void:
	_is_on_heirlooms = true
	_hints.context = HeirloomBar.HINT_CONTEXT


func _on_heirloom_bar_navigation_ended() -> void:
	_is_on_heirlooms = false
	_show_hints()


func _on_viewport_gui_focus_changed(_control: Control) -> void:
	if not _is_leaving and not _team_panel.visible:
		_show_hints()
