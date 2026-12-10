# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     starting_heirloom_screen.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

extends Control
## The run's starting heirloom offer, after New Run and before the first node: the
## [StartingOfferView] in a [ScreenHost], under its run bar and over its hint bar (no faction or
## commander picker before it while the MVP has one of each).[br]
## The local seat's offer is sent through a [CampaignLink], which saves; a refusal shows on the
## view. Once the pick resolves its facts play ([CampaignPlayback]); while a teammate's offer is
## open, a line naming who the seat waits for replaces the view, redrawn when a Steam name
## arrives late. The resolved pick is the seat's Ready at the [ScreenGate] ([TeamReadyStatus]);
## once every seat is through the host takes the team to the map ([method RunScreen.go]); with no
## session, the last pick does. A quit Continues here with the same offer; opened at another
## stage, it sends the run on. Army, or U, shows the [ArmyView] over the offer to view and scrap
## ([ArmyViewLink]).
##
## @tutorial(Campaign and run flow): docs/plans/2026-10-24-campaign-run-flow.md

# ============================================================
# INPUT MAP SETUP (project.godot [input]; ui_* through the GUI and the view; the view's own block
# lists what it reads):
#   "ui_left" / "ui_right" -> arrows; d-pad, left stick      (along the cards and Back or Skip;
#                             between a picker's two columns)
#   "ui_up" / "ui_down"    -> arrows; d-pad, left stick      (along a picker or a placement; the
#                             only moves, hinted alone, in a one-column picker or placement)
#   "ui_accept"            -> Enter, Space; pad A [Cross]    (take the focused card or row)
#   "ui_cancel"            -> Esc; pad B [Circle] (Back in a sub-choice, read by the view or the
#                             placement panel; at the three heirlooms and while waiting the pause
#                             menu reads it; while the heirlooms have focus, read here in _input:
#                             back to the offer)
#   "open_menu"            -> no key; pad Menu    (the pause menu, which reads it)
#   "open_heirlooms"       -> H; pad R3           (read in _unhandled_input: focus onto the run
#                             bar's heirlooms; again, or ui_cancel, back; works while waiting too)
#   "open_army"            -> U; pad L3           (read in _unhandled_input off the heirlooms and
#                             the placement: the army view, which reads its own keys while shown;
#                             the screen reads none of its own then; works while waiting too)
#   While waiting for a teammate's pick only the last four act: the cards are hidden.
#   Mouse: a click on a card or row takes it, or on Army; hovering an heirloom shows its tooltip.
# ============================================================

## The hint context of each step of the view: the unit picker's grid moves four ways, the weapon
## picker and the placement are one column (LIST), and the recruits one row.
const HINT_CONTEXTS: Dictionary[StartingOfferView.Step, StringName] = {
	StartingOfferView.Step.HEIRLOOM: &"OFFER",
	StartingOfferView.Step.RECRUIT: &"PICK",
	StartingOfferView.Step.WEAPON: &"LIST",
	StartingOfferView.Step.UNIT: &"CHOOSE",
	StartingOfferView.Step.PLACEMENT: &"LIST",
}

## The run bar's title while the offer shows.
const RUN_BAR_TITLE: String = "Starting heirloom"

## The input action that moves focus onto the run bar's heirlooms.
const HEIRLOOMS_ACTION: StringName = &"open_heirlooms"

## The input action that opens the army view.
const ARMY_ACTION: StringName = &"open_army"

# The hint context while the seat waits for a teammate's pick.
const _WAITING_CONTEXT: StringName = &"WAITING"

## What the host's hint bar calls each action, by action or [code]CONTEXT/action[/code], as
## [member ControlHintBar.labels] reads them ([method get_hint_labels]).
@export var hint_labels: Dictionary[String, String] = {}

var _is_leaving: bool = false
var _step_context: StringName = &"OFFER"
var _link: CampaignLink = null
var _gate: ScreenGate = null
var _chrome: RunScreenChrome = null
var _army: ArmyViewLink = null

@onready var _view: StartingOfferView = %StartingOfferView
@onready var _waiting_line: Label = %WaitingLine
# ASSUMPTION: (P24 294) the team's status under the offer, at the screen's foot.
@onready var _ready_status: TeamReadyStatus = %TeamReadyStatus
@onready var _army_button: Button = %ArmyButton
@onready var _army_view: ArmyView = %ArmyView
@onready var _hints: ScreenHints = %ScreenHints
@onready var _pause_menu: PauseMenu = %PauseMenu


# Follows late Steam names while in the tree, so a screen taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	var session: CampaignSession = CampaignService.session
	if RunScreen.of(session) != SceneRouter.Screen.STARTING_HEIRLOOM:
		_is_leaving = true
		RunScreen.go()
		return
	_link = CampaignLink.new(
			session, CampaignService.local_seat(), CampaignService.submit_command
	)
	_link.batch_resolved.connect(_on_link_batch_resolved)
	_link.refused.connect(_on_link_refused)
	_gate = ScreenGate.new(SceneRouter.Screen.STARTING_HEIRLOOM, _ready_status)
	_gate.released.connect(_on_gate_released)
	# ASSUMPTION: (P24 284) hosted: the host's run bar and hint bar, the heirlooms on its bar.
	_chrome = RunScreenChrome.new(self)
	_chrome.heirlooms_opened.connect(_on_chrome_heirlooms_opened)
	_chrome.heirlooms_closed.connect(_on_chrome_heirlooms_closed)
	_view.step_changed.connect(_on_view_step_changed)
	_view.command_ready.connect(_on_view_command_ready)
	# No fallback: the view's first choice takes focus back instead (_on_army_closed).
	_army = ArmyViewLink.new(_army_view, _link, null)
	_army.closed.connect(_on_army_closed)
	_army_button.pressed.connect(_open_army)
	_view.open(session, _link.seat)
	_show_waiting()
	_show_team()
	_ready_if_picked()
	CampaignPlayback.play_pending(session)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)
	if _chrome != null:
		_chrome.release()
	if _link != null:
		_link.close()
	if _gate != null:
		_gate.close()


func _input(event: InputEvent) -> void:
	if _is_leaving or _chrome == null or not event.is_pressed() or event.is_echo():
		return
	if _army.is_open() or not _chrome.is_on_heirlooms():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(HEIRLOOMS_ACTION):
		get_viewport().set_input_as_handled()
		_chrome.close_heirlooms()


func _unhandled_input(event: InputEvent) -> void:
	if _is_leaving or _chrome == null or event.is_echo() or _pause_menu.is_open():
		return
	if _army.is_open() or _on_placement():
		return
	if event.is_action_pressed(ARMY_ACTION) and not _chrome.is_on_heirlooms():
		get_viewport().set_input_as_handled()
		_open_army()
		return
	if event.is_action_pressed(HEIRLOOMS_ACTION):
		get_viewport().set_input_as_handled()
		_chrome.toggle_heirlooms()


## The run bar's title while the offer shows ([ScreenHost]).
func get_run_bar_title() -> String:
	return RUN_BAR_TITLE


## The hints the host's hint bar draws ([ScreenHost]).
func get_hint_source() -> HintSource:
	return _hints


## What the host's hint bar calls each action ([member hint_labels]).
func get_hint_labels() -> Dictionary[String, String]:
	return hint_labels


## The hint context shown, for tests.
func get_hint_context() -> StringName:
	return _hints.context


## The offer view, for tests and captures.
func get_view() -> StartingOfferView:
	return _view


## The run bar's heirlooms the screen moves focus onto, for tests; null outside a [ScreenHost].
func get_heirloom_bar() -> HeirloomBar:
	return _chrome.get_heirlooms() if _chrome != null else null


## The army view, for tests and captures.
func get_army_view() -> ArmyView:
	return _army_view


## Army, the button, for tests.
func get_army_button() -> Button:
	return _army_button


## The line naming the teammates the seat waits for, shown once its own offer is resolved; for
## tests.
func get_waiting_line() -> Label:
	return _waiting_line


## Every seat's pick as Ready or Choosing, shown in co-op; for tests and captures.
func get_ready_status() -> TeamReadyStatus:
	return _ready_status


# Once the seat's own offer is resolved: the view gives way to the teammates it waits for, and the
# hints to what still acts (the heirloom bar and the pause menu).
func _show_waiting() -> void:
	var run: CampaignRunState = _link.session.run
	var is_waiting: bool = not StartingOffer.is_open(run.seat_run(_link.seat))
	_view.visible = not is_waiting
	_waiting_line.visible = is_waiting
	if not is_waiting:
		return
	_waiting_line.text = _waiting_text()
	_step_context = _WAITING_CONTEXT
	if not _chrome.is_on_heirlooms():
		_hints.context = _step_context


# "Waiting for" each teammate whose offer is still open, by name.
func _waiting_text() -> String:
	var run: CampaignRunState = _link.session.run
	var open: PackedInt32Array = []
	for teammate: int in _link.teammates():
		if StartingOffer.is_open(run.seat_run(teammate)):
			open.append(teammate)
	return "Waiting for %s." % [EventScreenModel.seat_names(open)]


# With no session, each seat in the TeamReadyStatus: Ready once its offer is resolved, else
# Choosing, every seat loaded. In a session the gate's state shows instead.
func _show_team() -> void:
	if _gate.is_gated():
		return
	var run: CampaignRunState = _link.session.run
	var seats: PackedInt32Array = run.seat_numbers()
	var ready_seats: PackedInt32Array = []
	var names: Dictionary[int, String] = {}
	for seat: int in seats:
		names[seat] = CampaignLink.seat_name(seat)
		if not StartingOffer.is_open(run.seat_run(seat)):
			ready_seats.append(seat)
	_ready_status.set_state(ready_seats, seats, {}, names)


func _on_view_command_ready(command: StartingHeirloomCommand) -> void:
	if _is_leaving:
		return
	_link.send(command)


# In a session, the seat's resolved pick is its Ready; sent once.
func _ready_if_picked() -> void:
	if not _gate.is_gated() or _gate.is_ready():
		return
	if not StartingOffer.is_open(_link.session.run.seat_run(_link.seat)):
		_gate.set_ready(true)


# Any seat's batch: one the screen follows plays its facts; the seat's parts show again. While any
# seat's offer is open the team stays here. In a session the seat's own pick readies it and the
# gate moves the team; with none, the last pick's batch moves the run to the map.
func _on_link_batch_resolved(batch: CampaignBatch, is_answer: bool) -> void:
	if _is_leaving:
		return
	var follows: bool = _link.moves_with(batch, is_answer)
	if follows:
		CampaignPlayback.play_pending(_link.session)
	if RunScreen.of(_link.session) == SceneRouter.Screen.STARTING_HEIRLOOM:
		_show_waiting()
		_show_team()
	if _gate.is_gated():
		_ready_if_picked()
		return
	if follows and RunScreen.of(_link.session) != SceneRouter.Screen.STARTING_HEIRLOOM:
		_is_leaving = true
		RunScreen.go()


# Every seat has picked and loaded: the host takes the team to the map.
func _on_gate_released() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	RunScreen.go()


func _on_link_refused(reason: String) -> void:
	if _army.is_open():
		return
	_view.show_problem("Can't take it: %s." % [reason])


func _on_view_step_changed(step: StartingOfferView.Step) -> void:
	_step_context = HINT_CONTEXTS.get(step, &"OFFER")
	if not _chrome.is_on_heirlooms():
		_hints.context = _step_context


func _on_chrome_heirlooms_opened() -> void:
	_hints.context = HeirloomBar.HINT_CONTEXT


func _on_chrome_heirlooms_closed() -> void:
	_hints.context = _step_context


# Whether the placement panel shows; it reads its own keys, Back among them.
func _on_placement() -> bool:
	return _view.visible and _view.get_step() == StartingOfferView.Step.PLACEMENT


# The army view over the offer, to view and scrap; not on the placement.
func _open_army() -> void:
	if _is_leaving or _on_placement():
		return
	_chrome.close_heirlooms()
	_army.open()


# Focus back where it was, or on the view's first choice when that is gone (a mouse open).
func _on_army_closed() -> void:
	_hints.context = _step_context
	if get_viewport().gui_get_focus_owner() == null and _view.visible:
		_view.focus_first()


# Steam reported a name late: the "Waiting for" line again while it shows; nothing else.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _is_leaving or _link == null or _link.session == null or not _waiting_line.visible:
		return
	_waiting_line.text = _waiting_text()
