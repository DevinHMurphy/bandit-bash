# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     loading_overlay.gd
# Author:
# Created:  November 29, 2026
# Modified: December 6, 2026
# ==============================================================================

class_name LoadingOverlay
extends CanvasLayer
## The loading screen of a co-op hand-off, over every screen of every machine: a row per player
## ([TeamReadyStatus]) with the player's name and commander and "Loading 72%", Done or Ready, filled
## from that machine's load of the next screen. Its relay ([method follow]) decides: it shows while
## the ready gate that relay knows is open with two seats or more and any seat hasn't loaded the
## gate's screen, the battle's start included; it hides once every seat has, or the gate closes.
## Only a hand-off that changes scene shows it: a gate first heard while this machine already shows
## its screen (the battle's end) doesn't, nor does the Loading screen's, which has bars.[br]
## [code]CampaignService[/code] holds one, so it outlives the scenes a route swaps. Clicks stop
## here; keys still reach the screen beneath, as the seat wait overlay's do. Its layer sits under
## that overlay's and the pause menu's, so a pause shows above it.
##
## @tutorial(Co-op ready checks): docs/plans/2026-11-24-coop-ready-checks.md

# ============================================================
# INPUT MAP SETUP: none read here; nothing here takes focus. Mouse: any click stops on this layer.
# ============================================================

# The relay's script, for its type: the autoload has no class name.
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")

# The fewest seats a hand-off shows this for: solo and a run left with one seat never wait.
const _MIN_SEATS: int = 2

var _relay: NetRelayScript = null

# The last gate heard, and whether it came with a scene change: this machine showed another
# screen, or was loading the route, when it first heard it.
var _judged_key: Vector2i = ReadyGate.NO_KEY
var _is_hand_off: bool = false

@onready var _blocker: Control = %Blocker
@onready var _status: TeamReadyStatus = %TeamReadyStatus


func _ready() -> void:
	_blocker.visible = false


func _exit_tree() -> void:
	_unfollow()


## Shows the gate of [param relay] from now on, as it stands and as it changes, letting go of the
## relay followed before.
func follow(relay: NetRelayScript) -> void:
	_unfollow()
	_relay = relay
	if not is_instance_valid(_relay):
		return
	_relay.gate_changed.connect(_on_relay_gate_changed)
	var state: ReadyGate.GateState = _relay.gate_state()
	_show(
			state.key, state.ready_seats, state.loaded_seats, state.progress_by_seat, state.names
	)


## Whether it shows, for tests and captures.
func is_showing() -> bool:
	return _blocker.visible


## The bars, for tests and captures.
func get_status() -> TeamReadyStatus:
	return _status


# While shown, a gate that ended without a closed state (the run's end, a lost session) hides it.
func _process(_delta: float) -> void:
	if not _blocker.visible:
		set_process(false)
		return
	if not is_instance_valid(_relay) or not NetGate.has_session(_relay.multiplayer):
		_hide()
		return
	var state: ReadyGate.GateState = _relay.gate_state()
	if not state.is_open() or state.is_all_loaded():
		_hide()


func _show(
		key: Vector2i,
		ready_seats: PackedInt32Array,
		loaded_seats: PackedInt32Array,
		progress_by_seat: Dictionary[int, float],
		names: Dictionary[int, String],
) -> void:
	# A closed gate is forgotten: the next one may reuse its key (the battle's end, its start's).
	if names.is_empty():
		_judged_key = ReadyGate.NO_KEY
	elif key != _judged_key:
		_judged_key = key
		_is_hand_off = (
				key.y != SceneRouter.current_screen or SceneRouter.is_route_loading()
		)
	var is_waiting: bool = (
			_is_hand_off
			and names.size() >= _MIN_SEATS
			and loaded_seats.size() < names.size()
			and key.y != SceneRouter.Screen.LOADING
	)
	if not is_waiting:
		_hide()
		return
	_status.set_state(ready_seats, loaded_seats, progress_by_seat, names)
	_blocker.visible = true
	set_process(true)


func _hide() -> void:
	_blocker.visible = false
	_status.clear()
	set_process(false)


func _unfollow() -> void:
	if is_instance_valid(_relay) and _relay.gate_changed.is_connected(_on_relay_gate_changed):
		_relay.gate_changed.disconnect(_on_relay_gate_changed)
	_relay = null


func _on_relay_gate_changed(
		key: Vector2i,
		ready_seats: PackedInt32Array,
		loaded_seats: PackedInt32Array,
		progress_by_seat: Dictionary[int, float],
		names: Dictionary[int, String],
) -> void:
	_show(key, ready_seats, loaded_seats, progress_by_seat, names)
