# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     screen_gate.gd
# Author:
# Created:  November 29, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name ScreenGate
extends RefCounted
## One co-op screen's side of the host's ready gate ([code]NetRelay[/code]'s): this seat's Ready
## from the screen, every state of [member screen]'s gate into its [TeamReadyStatus] unchanged,
## and [signal released], after which the screen runs its hand-off with today's commands.[br]
## [b]Solo[/b] (no session): no gate; a Ready emits [signal released] at once. [b]Co-op:[/b] the
## host takes the gate open for [member screen] ([method RunScreen.open_arrival] opens it before
## the route that brought it) or opens one; a client takes the key it hears. A Ready made before
## the key is known goes once it comes; a client's goes again when the host opens the gate afresh
## or its state for the key stops listing the seat as Ready (the same key opened again).
## [signal released] comes on the host only, once a gate. Loaded is each machine's own
## ([code]SceneRouter[/code]). Close it when the screen leaves the tree ([method close]).
##
## @tutorial(Co-op ready checks): docs/plans/2026-11-24-coop-ready-checks.md

## Every seat is through: solo at once on a Ready; on the co-op host, once every seat is Ready
## and Loaded. The screen performs its hand-off and routes. Never on a client.
signal released()

## The Ready seats of [member screen]'s gate changed as this machine knows them, ascending; empty
## once it closed. Co-op only. A screen whose choices lock while Ready redraws them.
signal ready_seats_changed(ready_seats: PackedInt32Array)

# The relay's script, for its type: the autoload has no class name.
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")

## The screen whose gate this follows.
var screen: SceneRouter.Screen = SceneRouter.Screen.LOADING

var _relay: NetRelayScript = null
var _status: TeamReadyStatus = null

# The key of the gate followed; NO_KEY in solo and before a client hears it.
var _key: Vector2i = ReadyGate.NO_KEY

# Whether this seat is Ready, as the screen last said.
var _is_ready: bool = false

# Whether the last state heard for _key listed this seat as Ready; one that stops listing it while
# it still is means the host forgot it, as NetRelay's _gate_state() reads a Loaded forgotten.
var _is_listed_ready: bool = false

# Host: whether the screen's hand-off runs after a release, which a refusal reopens.
var _is_handing_off: bool = false


## Follows the gate of [param gated] on [param relay] (null: the [code]NetRelay[/code] autoload),
## showing its states on [param status] (null: none). On the co-op host it takes the gate open for
## [param gated] or opens one.
func _init(
		gated: SceneRouter.Screen,
		status: TeamReadyStatus = null,
		relay: NetRelayScript = null,
) -> void:
	screen = gated
	_status = status
	_relay = relay if relay != null else NetRelay
	_relay.gate_changed.connect(_on_relay_gate_changed)
	_relay.gate_released.connect(_on_relay_gate_released)
	if not is_gated():
		return
	var state: ReadyGate.GateState = _relay.gate_state()
	if state.is_open() and state.key.y == screen:
		_key = state.key
	elif is_host():
		_key = _relay.open_gate(screen)
		state = _relay.gate_state()
	if state.is_open() and state.key == _key:
		_is_listed_ready = state.ready_seats.has(_own_seat())
		_show(state)


## Whether a session is on, so Ready waits at the host's gate.
func is_gated() -> bool:
	return is_instance_valid(_relay) and NetGate.has_session(_relay.multiplayer)


## Whether this machine hosts the session: it alone hears [signal released].
func is_host() -> bool:
	return is_gated() and _relay.multiplayer.is_server()


## Whether this machine moves the team on once the run has left the screen: solo and the co-op
## host. A co-op client waits for the host's route instead.
func routes_here() -> bool:
	return not is_gated() or is_host()


## The key of the gate followed; [constant ReadyGate.NO_KEY] in solo and before one is known.
func get_key() -> Vector2i:
	return _key


## Whether this seat is Ready, as last set.
func is_ready() -> bool:
	return _is_ready


## The seats Ready at the gate followed, ascending, as this machine last heard; empty in solo and
## while no gate is known.
func ready_seats() -> PackedInt32Array:
	if not is_gated() or _key == ReadyGate.NO_KEY:
		return PackedInt32Array()
	var state: ReadyGate.GateState = _relay.gate_state()
	if not state.is_open() or state.key != _key:
		return PackedInt32Array()
	return state.ready_seats


## Makes this seat Ready ([param value] true) or takes it back. Solo: true emits
## [signal released] at once. Co-op: sent to the gate, or held until its key is known. A co-op host
## whose gate won't open (no run or seats) acts at once, with a warning.
func set_ready(value: bool) -> void:
	_is_ready = value
	if not is_gated():
		if value:
			released.emit()
		return
	if _key == ReadyGate.NO_KEY and is_host():
		_key = _relay.open_gate(screen)
		if _key == ReadyGate.NO_KEY:
			push_warning("ScreenGate: no gate opens for %s; going on at once." % [
				SceneRouter.Screen.find_key(screen),
			])
			if value:
				released.emit()
			return
	if _key == ReadyGate.NO_KEY:
		return
	_relay.send_seat_ready(_key, value)


## The screen's hand-off after [signal released] was refused (the rules still wait on a seat).
## The co-op host opens the gate again, once, so every client's Ready made goes again and the
## host's own press retries; true then. False elsewhere, and with no hand-off under way.
func hand_off_refused() -> bool:
	if not _is_handing_off or not is_host():
		return false
	_is_handing_off = false
	# The same key opens again (no fact since) with no close first: each client sends Loaded again
	# (NetRelay) and its Ready (_on_relay_gate_changed()) once a state stops listing them.
	_key = _relay.open_gate(screen)
	return _key != ReadyGate.NO_KEY


## Stops following the gate; nothing more is shown or emitted.
func close() -> void:
	if not is_instance_valid(_relay):
		return
	if _relay.gate_changed.is_connected(_on_relay_gate_changed):
		_relay.gate_changed.disconnect(_on_relay_gate_changed)
	if _relay.gate_released.is_connected(_on_relay_gate_released):
		_relay.gate_released.disconnect(_on_relay_gate_released)
	_relay = null
	_status = null


func _show(state: ReadyGate.GateState) -> void:
	if is_instance_valid(_status):
		_status.set_state(
				state.ready_seats, state.loaded_seats, state.progress_by_seat, state.names
		)


func _own_seat() -> int:
	if _relay.seats == null:
		return SeatDirectory.NO_SEAT
	return _relay.seats.seat_of_peer(_relay.multiplayer.get_unique_id())


# Only this screen's gate: a new key is taken, with a Ready made resent; a client's Ready also goes
# again when the state stops listing it while it still is (only a reopen forgets it: the client's
# own take-back clears _is_ready first). A Ready still on its way was never listed, so it isn't
# sent twice. A closed gate clears the status.
func _on_relay_gate_changed(
		key: Vector2i,
		ready_seats: PackedInt32Array,
		loaded_seats: PackedInt32Array,
		progress_by_seat: Dictionary[int, float],
		names: Dictionary[int, String],
) -> void:
	if key.y != screen:
		return
	if names.is_empty():
		# Forgotten, so a gate opened again with the same key is taken afresh.
		if key == _key:
			_key = ReadyGate.NO_KEY
			_is_listed_ready = false
			if is_instance_valid(_status):
				_status.clear()
			ready_seats_changed.emit(PackedInt32Array())
		return
	var is_listed: bool = ready_seats.has(_own_seat())
	if key != _key:
		_key = key
		if _is_ready:
			_relay.send_seat_ready(_key, true)
	elif _is_listed_ready and not is_listed and _is_ready and not is_host():
		_relay.send_seat_ready(_key, true)
	_is_listed_ready = is_listed
	if is_instance_valid(_status):
		_status.set_state(ready_seats, loaded_seats, progress_by_seat, names)
	ready_seats_changed.emit(ready_seats)


func _on_relay_gate_released(key: Vector2i) -> void:
	if key != _key or key == ReadyGate.NO_KEY:
		return
	_key = ReadyGate.NO_KEY
	_is_ready = false
	_is_listed_ready = false
	_is_handing_off = true
	released.emit()
