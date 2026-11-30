# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     ready_gate.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

class_name ReadyGate
extends RefCounted
## The host's wait at one co-op hand-off: the seats it waits for, and each one's Ready (its press,
## a toggle it can take back) and Loaded (its machine's acknowledgement, after its load progress).
## It is through once every seat is both. Its key ([method key_of]) is the run's last fact seq when
## the step opened plus the screen, so a message meant for another step is told apart.[br]
## Sessions layer, not rules: nothing here enters the rules, the save or the fact log, and a
## resumed run starts with no gate. Pure: [code]NetRelay[/code] holds the host's, sends its
## [method state] to every client and decides when it lets the team through. A seat that leaves
## the run leaves the gate ([method remove_seat]); a dropped one starts over ([method reset_seat]).
##
## @tutorial(Co-op ready checks): docs/plans/2026-11-24-coop-ready-checks.md

## The key while no gate is open, and of a state that never was one.
const NO_KEY: Vector2i = Vector2i(-1, -1)

var _key: Vector2i = NO_KEY

# Each seat waited for and the name it is shown by, ascending by seat; empty while closed.
var _names: Dictionary[int, String] = {}
var _ready: Dictionary[int, bool] = {}
var _loaded: Dictionary[int, bool] = {}

# Each seat's last load progress, 0.0 to 1.0; full once Loaded.
var _progress: Dictionary[int, float] = {}


## Opens the gate [param gate_key] for the seats of [param seat_names] (seat to the name shown),
## none Ready or Loaded; a gate open before is gone. Returns false, leaving the gate as it was, for
## a key with a part below 0, no seats, or a seat below 0.
func open(gate_key: Vector2i, seat_names: Dictionary[int, String]) -> bool:
	if gate_key.x < 0 or gate_key.y < 0 or seat_names.is_empty():
		return false
	for seat: int in seat_names:
		if seat < 0:
			return false
	close()
	_key = gate_key
	for seat: int in _sorted(seat_names.keys()):
		_names[seat] = seat_names[seat]
	return true


## Closes the gate: it waits for nobody, and every seat's Ready and Loaded go.
func close() -> void:
	_key = NO_KEY
	_names.clear()
	_ready.clear()
	_loaded.clear()
	_progress.clear()


func is_open() -> bool:
	return _key != NO_KEY


## The open gate's key; [constant NO_KEY] while closed.
func get_key() -> Vector2i:
	return _key


## Whether the open gate waits for [param seat].
func has_seat(seat: int) -> bool:
	return _names.has(seat)


## Sets [param seat]'s Ready to [param is_ready]; returns whether it changed. False for a seat the
## gate doesn't wait for.
func set_ready(seat: int, is_ready: bool) -> bool:
	if not has_seat(seat) or _ready.has(seat) == is_ready:
		return false
	if is_ready:
		_ready[seat] = true
	else:
		_ready.erase(seat)
	return true


## Sets [param seat]'s load progress to [param fraction] (0.0 to 1.0) until it is Loaded; returns
## whether it changed. False for a seat the gate doesn't wait for, a Loaded one, or a fraction that
## isn't one ([method is_fraction]).
func set_progress(seat: int, fraction: float) -> bool:
	if not has_seat(seat) or _loaded.has(seat) or not is_fraction(fraction):
		return false
	if _progress.has(seat) and _progress[seat] == fraction:
		return false
	_progress[seat] = fraction
	return true


## Marks [param seat] Loaded, its progress full; final until a drop resets it. Returns whether it
## changed. False for a seat the gate doesn't wait for.
func set_loaded(seat: int) -> bool:
	if not has_seat(seat) or _loaded.has(seat):
		return false
	_loaded[seat] = true
	_progress[seat] = 1.0
	return true


## [param seat]'s machine dropped: its Ready, Loaded and progress go, as its rejoin opens the
## screen again. The gate still waits for it. Returns whether anything changed.
func reset_seat(seat: int) -> bool:
	var had_any: bool = _ready.has(seat) or _loaded.has(seat) or _progress.has(seat)
	_ready.erase(seat)
	_loaded.erase(seat)
	_progress.erase(seat)
	return had_any


## [param seat] left the run (a forfeit, a removal): the gate no longer waits for it. Returns
## whether it did. A gate left with no seats stays open and is never through.
func remove_seat(seat: int) -> bool:
	if not _names.erase(seat):
		return false
	reset_seat(seat)
	return true


## Whether every seat waited for is Ready and Loaded. False with none.
func is_through() -> bool:
	return is_all_loaded() and _ready.size() == _names.size()


## Whether every seat waited for is Loaded. False with none.
func is_all_loaded() -> bool:
	return not _names.is_empty() and _loaded.size() == _names.size()


## The gate as it stands, as the host announces it; closed ([method GateState.is_open]) while it
## is.
func state() -> GateState:
	var made: GateState = GateState.new()
	made.key = _key
	made.ready_seats = _sorted(_ready.keys())
	made.loaded_seats = _sorted(_loaded.keys())
	made.progress_by_seat = _progress.duplicate()
	made.names = _names.duplicate()
	return made


## The gate key of the step opened when the run's last fact had [param seq] (0 before any) on the
## screen [param screen] (a [code]SceneRouter.Screen[/code]).
static func key_of(seq: int, screen: int) -> Vector2i:
	return Vector2i(seq, screen)


## Whether [param value] is a load fraction: 0.0 to 1.0, not NaN.
static func is_fraction(value: float) -> bool:
	return not is_nan(value) and value >= 0.0 and value <= 1.0


static func _sorted(seats: Array) -> PackedInt32Array:
	var sorted: PackedInt32Array = PackedInt32Array(seats)
	sorted.sort()
	return sorted


## A gate's state as [code]NetRelay[/code]'s [code]_gate_state[/code] carries it, in the types
## [code]TeamReadyStatus.set_state()[/code] takes. [member names] holds the seats still waited
## for; none means the gate is closed.
class GateState:
	extends RefCounted

	## The gate's key ([method ReadyGate.key_of]).
	var key: Vector2i = ReadyGate.NO_KEY
	## The seats that pressed Ready, ascending.
	var ready_seats: PackedInt32Array = []
	## The seats whose machines have loaded the step, ascending.
	var loaded_seats: PackedInt32Array = []
	## Each seat's load, 0.0 to 1.0, by seat; a seat that reported none is missing.
	var progress_by_seat: Dictionary[int, float] = {}
	## The name each seat waited for is shown by, by seat.
	var names: Dictionary[int, String] = {}

	## Whether a gate is open: it waits for at least one seat.
	func is_open() -> bool:
		return not names.is_empty()

	## Whether every seat waited for has loaded the step: the screen may take input.
	func is_all_loaded() -> bool:
		return is_open() and loaded_seats.size() == names.size()

	## The message's arguments: key, ready seats, loaded seats, progress, names.
	func to_args() -> Array:
		return [key, ready_seats, loaded_seats, progress_by_seat, names]

	## A copy, sharing no container with this state.
	func copy() -> GateState:
		var made: GateState = GateState.new()
		made.key = key
		made.ready_seats = ready_seats.duplicate()
		made.loaded_seats = loaded_seats.duplicate()
		made.progress_by_seat = progress_by_seat.duplicate()
		made.names = names.duplicate()
		return made

	## The closed state of the gate [param gate_key]: no seats.
	static func closed(gate_key: Vector2i) -> GateState:
		var made: GateState = GateState.new()
		made.key = gate_key
		return made

	## The state a message carried, typed; null when it isn't one: a key part below 0, a seat
	## below 0 or not named, a name that isn't a String, a progress that isn't a fraction
	## ([method ReadyGate.is_fraction]), or seats in a closed state.
	static func read(
			gate_key: Vector2i,
			ready_seats: PackedInt32Array,
			loaded_seats: PackedInt32Array,
			progress_by_seat: Dictionary,
			seat_names: Dictionary,
	) -> GateState:
		if gate_key.x < 0 or gate_key.y < 0:
			return null
		var made: GateState = GateState.new()
		made.key = gate_key
		for seat: Variant in seat_names:
			if not seat is int or (seat as int) < 0 or not seat_names[seat] is String:
				return null
			made.names[seat as int] = seat_names[seat] as String
		for seat: int in ready_seats + loaded_seats:
			if not made.names.has(seat):
				return null
		for seat: Variant in progress_by_seat:
			var fraction: Variant = progress_by_seat[seat]
			if (
					not seat is int or not made.names.has(seat as int)
					or not fraction is float or not ReadyGate.is_fraction(fraction as float)
			):
				return null
			made.progress_by_seat[seat as int] = fraction as float
		made.ready_seats = ReadyGate._sorted(Array(ready_seats))
		made.loaded_seats = ReadyGate._sorted(Array(loaded_seats))
		return made
