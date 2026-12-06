# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     loading_gate.gd
# Author:
# Created:  November 14, 2026
# Modified: December 4, 2026
# ==============================================================================

extends Control
## Loading: the gate every run passes on its way in. Under the title, where the run goes ("Floor 8
## · Campaign map", [method destination_text]); a row per player ([TeamReadyStatus]) with their
## commander and sprite, a bar of their machine's load and "Loading 72%", "Done" or "Ready"; then
## Continue ([ReadyToggle]): solo a plain Continue, in co-op this seat's Ready with the line beside
## it. The run's details come from the run on this machine, a client's mirror included, and fill
## in when it arrives.[br]
## Its [ScreenGate] feeds the rows from the host's ready gate; until a state comes, this machine's
## own row shows, full (Done), and Ready once pressed. Once the gate lets every seat through (solo:
## at the press), the host sends everyone on ([method RunScreen.go]). Shown in a [ScreenHost]
## with no run bar; its hints are the host's. Continue has focus from the start.
##
## @tutorial(Co-op ready checks): docs/plans/2026-11-24-coop-ready-checks.md

# ============================================================
# INPUT MAP SETUP (project.godot [input]):
#   "ui_accept"    -> Enter, Space; pad A [Cross] (presses the focused Continue through the GUI)
#   "ready_toggle" -> R; pad Y                    (co-op, read in _unhandled_input: presses the
#                     seat's Ready, or takes it back)
#   Mouse: a click on Continue. Menu does nothing here.
# ============================================================

## The hint context solo, where Continue moves on.
const HINT_SOLO: StringName = &"LOADING"

## The hint context in co-op, where Continue is the seat's Ready.
const HINT_COOP: StringName = &"LOADING_COOP"

## The input action that presses this seat's Ready from anywhere on the screen.
const READY_ACTION: StringName = &"ready_toggle"

## The destination's line on the campaign map: [code]%d[/code] the floor the team chooses next.
const MAP_DESTINATION_FORMAT: String = "Floor %d · Campaign map"

## What the host's hint bar calls each action, by action or [code]CONTEXT/action[/code], as
## [member ControlHintBar.labels] reads them ([method get_hint_labels]). The Ready label follows
## the toggle ([ReadyToggle]).
@export var hint_labels: Dictionary[String, String] = {}

var _seat: int = CampaignData.HOST_SEAT
var _gate: ScreenGate = null

@onready var _glow: BackgroundGlow = %BackgroundGlow
@onready var _eyebrow: Label = %Eyebrow
@onready var _status: TeamReadyStatus = %TeamReadyStatus
@onready var _continue_button: ReadyToggle = %ContinueButton
@onready var _line: Label = %Line
@onready var _hints: ScreenHints = %ScreenHints


func _ready() -> void:
	var session: CampaignSession = CampaignService.session
	var is_coop: bool = session != null and session.seats.size() > 1
	_seat = CampaignService.local_seat()
	_glow.colour = UiTokens.color(UiTokens.ACCENT)
	_continue_button.is_coop = is_coop
	_continue_button.hint_bar = _host_hint_bar()
	_continue_button.pressed.connect(_on_continue_button_pressed)
	_continue_button.ready_changed.connect(_on_continue_button_ready_changed)
	_line.visible = is_coop
	_hints.context = HINT_COOP if is_coop else HINT_SOLO
	_show_destination()
	_show_local(false)
	_gate = ScreenGate.new(SceneRouter.Screen.LOADING, _status)
	_gate.released.connect(_on_gate_released)
	CampaignService.session_started.connect(_on_campaign_service_session_started)
	_continue_button.grab_focus.call_deferred()


func _exit_tree() -> void:
	if _gate != null:
		_gate.close()
	if CampaignService.session_started.is_connected(_on_campaign_service_session_started):
		CampaignService.session_started.disconnect(_on_campaign_service_session_started)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not _continue_button.is_coop:
		return
	if event.is_action_pressed(READY_ACTION):
		get_viewport().set_input_as_handled()
		_continue_button.press()


## The hints the host's hint bar draws ([ScreenHost]).
func get_hint_source() -> HintSource:
	return _hints


## What the host's hint bar calls each action ([member hint_labels]).
func get_hint_labels() -> Dictionary[String, String]:
	return hint_labels


## Shows the gate's state, as [method TeamReadyStatus.set_state] takes it: a row per seat of
## [param seat_names], each at its machine's load in [param progress_by_seat] (0.0 to 1.0).
func set_state(
		ready_seats: PackedInt32Array,
		loaded_seats: PackedInt32Array,
		progress_by_seat: Dictionary[int, float],
		seat_names: Dictionary[int, String],
) -> void:
	_status.set_state(ready_seats, loaded_seats, progress_by_seat, seat_names)


## The rows, for tests and captures.
func get_status() -> TeamReadyStatus:
	return _status


## Continue, or Ready in co-op, for tests and captures.
func get_continue_button() -> ReadyToggle:
	return _continue_button


## The screen's side of the ready gate, for tests.
func get_gate() -> ScreenGate:
	return _gate


## Where the run goes, as shown above the title; empty while no run is held. For tests.
func get_destination_text() -> String:
	return _eyebrow.text if _eyebrow.visible else ""


## The line beside Ready in co-op; empty solo. For tests.
func get_line_text() -> String:
	return _line.text if _line.visible else ""


# The destination above the title, from the run on this machine; hidden with none yet.
func _show_destination() -> void:
	var session: CampaignSession = CampaignService.session
	var text: String = destination_text(session.run if session != null else null)
	_eyebrow.text = text
	_eyebrow.visible = not text.is_empty()


# The host hint bar, whose glyphs and Ready label the toggle follows; null outside a ScreenHost
# (tests that open the screen alone).
func _host_hint_bar() -> ControlHintBar:
	var node: Node = get_parent()
	while node != null:
		var host: ScreenHost = node as ScreenHost
		if host != null:
			return host.get_hint_bar().get_bar()
		node = node.get_parent()
	return null


# This machine's row alone: loaded on arrival, as nothing here loads in steps; Ready once pressed.
# Named as the gate names it; the status shows it as its local name.
func _show_local(is_ready: bool) -> void:
	var ready_seats: PackedInt32Array = []
	if is_ready:
		ready_seats.append(_seat)
	var names: Dictionary[int, String] = {_seat: CampaignLink.seat_name(_seat)}
	set_state(ready_seats, PackedInt32Array([_seat]), {}, names)


# The press into Ready (a take-back comes as ready_changed). Until the gate's state comes, this
# machine's own row follows the press.
func _on_continue_button_pressed() -> void:
	if _continue_button.is_taking_back():
		return
	if _gate.get_key() == ReadyGate.NO_KEY:
		_show_local(_continue_button.is_coop)
	_gate.set_ready(true)


func _on_continue_button_ready_changed(is_ready: bool) -> void:
	if is_ready:
		return
	if _gate.get_key() == ReadyGate.NO_KEY:
		_show_local(false)
	_gate.set_ready(false)


func _on_gate_released() -> void:
	RunScreen.go()


# A client's mirror arrived after the screen opened: the destination and commanders fill in.
func _on_campaign_service_session_started(_session: CampaignSession) -> void:
	_show_destination()
	_status.refresh_names()


## Where a run in [param run] goes from the loading gate, for the line above its title: on the
## campaign map "Floor 8 · Campaign map" (the floor the team chooses next), at a node that node
## ("Floor 9 · Treasure"). Empty with no run or no map.
static func destination_text(run: CampaignRunState) -> String:
	if run == null or run.graph == null:
		return ""
	if run.flow.stage == RunFlow.Stage.MAP or not run.graph.has_node_id(run.node):
		# ASSUMPTION: the map's floor is the one the team chooses next (P24 question 162).
		return MAP_DESTINATION_FORMAT % [run.floor_number + 1]
	return RouteVoteStatus.node_text(run.graph, run.node)
