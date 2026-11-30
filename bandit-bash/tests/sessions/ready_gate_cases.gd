# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     ready_gate_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends "res://tests/sessions/sessions_case_base.gd"
## Ready gate cases for tests/sessions/run_all.gd ([ReadyGate], pure): opening refuses a bad key
## or no seats and replaces a gate open before; Ready is a toggle; progress takes fractions only,
## until Loaded fills it; through only once every seat is Ready and Loaded; a reset seat starts
## over and a removed one leaves; the state's types and copies; reading a message's state refuses
## what isn't one and keeps the closed state.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "sessions"

# Any key and seats: the gate never reads them.
const KEY: Vector2i = Vector2i(12, 9)
const OTHER_KEY: Vector2i = Vector2i(13, 9)


func run() -> void:
	_run(_test_open)
	_run(_test_ready_and_loaded)
	_run(_test_progress)
	_run(_test_reset_and_remove)
	_run(_test_state)
	_run(_test_read)


func _test_open() -> bool:
	var gate: ReadyGate = ReadyGate.new()
	_check("ready gate: closed when new, with no key", (
			not gate.is_open() and gate.get_key() == ReadyGate.NO_KEY and not gate.is_through()
	))
	var refused: bool = (
			not gate.open(ReadyGate.NO_KEY, _names([0, 1]))
			or not gate.open(Vector2i(-1, 3), _names([0]))
			or not gate.open(Vector2i(3, -1), _names([0]))
			or not gate.open(KEY, _names([]))
			or not gate.open(KEY, _names([0, -2]))
	)
	_check("ready gate: a bad key, no seats or a seat below 0 opens nothing", (
			refused and not gate.is_open()
	))
	_check("ready gate: key_of is the seq and the screen", ReadyGate.key_of(12, 9) == KEY)
	gate.open(KEY, _names([0, 1]))
	gate.set_ready(0, true)
	var opened: bool = gate.open(OTHER_KEY, _names([0, 2]))
	_check("ready gate: opening again replaces the gate, nobody Ready", (
			opened and gate.get_key() == OTHER_KEY
			and gate.has_seat(2) and not gate.has_seat(1)
			and gate.state().ready_seats.is_empty()
	))
	gate.close()
	_check("ready gate: close waits for nobody", not gate.is_open() and not gate.has_seat(0))
	return true


func _test_ready_and_loaded() -> bool:
	var gate: ReadyGate = ReadyGate.new()
	gate.open(KEY, _names([0, 1]))
	_check("ready gate: Ready changes once, and an unknown seat changes nothing", (
			gate.set_ready(1, true) and not gate.set_ready(1, true) and not gate.set_ready(5, true)
	))
	_check("ready gate: Ready can be taken back", (
			gate.set_ready(1, false) and gate.state().ready_seats.is_empty()
	))
	gate.set_ready(0, true)
	gate.set_ready(1, true)
	_check("ready gate: every seat Ready but none Loaded isn't through", not gate.is_through())
	gate.set_loaded(0)
	_check("ready gate: one seat Loaded is neither through nor all loaded", (
			not gate.is_through() and not gate.is_all_loaded()
	))
	_check("ready gate: Loaded changes once", gate.set_loaded(1) and not gate.set_loaded(1))
	_check("ready gate: every seat Ready and Loaded is through", (
			gate.is_through() and gate.is_all_loaded()
	))
	gate.set_ready(1, false)
	_check("ready gate: a Ready taken back isn't through, still all loaded", (
			not gate.is_through() and gate.is_all_loaded()
	))
	return true


func _test_progress() -> bool:
	var gate: ReadyGate = ReadyGate.new()
	gate.open(KEY, _names([0, 1]))
	var bad: bool = true
	for fraction: float in [-0.1, 1.5, NAN, INF]:
		bad = bad and not gate.set_progress(0, fraction)
	_check("ready gate: a progress that isn't a fraction changes nothing", (
			bad and gate.state().progress_by_seat.is_empty()
			and not ReadyGate.is_fraction(NAN) and ReadyGate.is_fraction(0.0)
			and ReadyGate.is_fraction(1.0)
	))
	_check("ready gate: progress changes once per value", (
			gate.set_progress(0, 0.25) and not gate.set_progress(0, 0.25)
			and gate.set_progress(0, 0.5) and gate.state().progress_by_seat[0] == 0.5
	))
	gate.set_loaded(0)
	_check("ready gate: Loaded fills the bar, and later progress changes nothing", (
			gate.state().progress_by_seat[0] == 1.0 and not gate.set_progress(0, 0.75)
	))
	return true


func _test_reset_and_remove() -> bool:
	var gate: ReadyGate = ReadyGate.new()
	gate.open(KEY, _names([0, 1, 2]))
	for seat: int in [0, 1, 2]:
		gate.set_ready(seat, true)
		gate.set_loaded(seat)
	_check("ready gate: a reset seat starts over and the gate still waits for it", (
			gate.reset_seat(2) and gate.has_seat(2) and not gate.is_through()
			and not gate.state().loaded_seats.has(2)
			and not gate.state().progress_by_seat.has(2)
			and not gate.reset_seat(2)
	))
	_check("ready gate: a removed seat leaves, which lets the others through", (
			gate.remove_seat(2) and not gate.has_seat(2) and gate.is_through()
			and not gate.remove_seat(2)
			and gate.state().names.keys() == [0, 1]
	))
	gate.remove_seat(0)
	gate.remove_seat(1)
	_check("ready gate: a gate left with no seats stays open and is never through", (
			gate.is_open() and not gate.is_through() and not gate.is_all_loaded()
	))
	return true


func _test_state() -> bool:
	var gate: ReadyGate = ReadyGate.new()
	gate.open(KEY, _names([2, 0, 1]))
	gate.set_ready(2, true)
	gate.set_ready(0, true)
	gate.set_loaded(1)
	gate.set_progress(2, 0.5)
	var state: ReadyGate.GateState = gate.state()
	_check("ready gate: the state's seats are ascending, in the UI's types", (
			state.key == KEY
			and state.ready_seats == PackedInt32Array([0, 2])
			and state.loaded_seats == PackedInt32Array([1])
			and state.progress_by_seat.is_typed_key() and state.progress_by_seat.is_typed_value()
			and state.progress_by_seat.get_typed_key_builtin() == TYPE_INT
			and state.progress_by_seat.get_typed_value_builtin() == TYPE_FLOAT
			and state.names.get_typed_value_builtin() == TYPE_STRING
			and state.names.keys() == [0, 1, 2] and state.names[2] == "Seat 2"
			and state.is_open() and not state.is_all_loaded()
	), str(state.to_args()))
	var copy: ReadyGate.GateState = state.copy()
	copy.ready_seats.append(1)
	copy.names[5] = "Seat 5"
	copy.progress_by_seat[2] = 1.0
	_check("ready gate: a copy shares nothing, and keeps the types", (
			state.ready_seats.size() == 2 and not state.names.has(5)
			and state.progress_by_seat[2] == 0.5
			and copy.progress_by_seat.get_typed_value_builtin() == TYPE_FLOAT
	))
	gate.set_ready(1, true)
	_check("ready gate: the state is a snapshot, not the live gate", state.ready_seats.size() == 2)
	var closed: ReadyGate.GateState = ReadyGate.GateState.closed(KEY)
	_check("ready gate: a closed state keeps its key and has no seats", (
			closed.key == KEY and not closed.is_open() and closed.names.is_empty()
			and ReadyGate.new().state().key == ReadyGate.NO_KEY
	))
	return true


func _test_read() -> bool:
	var names: Dictionary = {0: "Player 1", 1: "Player 2"}
	var read: ReadyGate.GateState = ReadyGate.GateState.read(
			KEY, PackedInt32Array([1, 0]), PackedInt32Array([0]), {1: 0.5}, names
	)
	_check("ready gate: a message's state reads back typed and sorted", (
			read != null and read.key == KEY
			and read.ready_seats == PackedInt32Array([0, 1])
			and read.progress_by_seat.get_typed_value_builtin() == TYPE_FLOAT
			and read.progress_by_seat[1] == 0.5
			and read.names.get_typed_value_builtin() == TYPE_STRING
			and read.names[1] == "Player 2"
	))
	var closed: ReadyGate.GateState = ReadyGate.GateState.read(
			KEY, PackedInt32Array(), PackedInt32Array(), {}, {}
	)
	_check("ready gate: a closed state reads back closed", closed != null and not closed.is_open())
	var none: PackedInt32Array = PackedInt32Array()
	var bad: Array[Array] = [
		[Vector2i(-1, 0), none, none, {}, names],
		[KEY, none, none, {}, {-1: "Player"}],
		[KEY, none, none, {}, {"0": "Player 1"}],
		[KEY, none, none, {}, {0: 7}],
		[KEY, PackedInt32Array([3]), none, {}, names],
		[KEY, none, PackedInt32Array([3]), {}, names],
		[KEY, none, none, {3: 0.5}, names],
		[KEY, none, none, {0: 1.5}, names],
		[KEY, none, none, {0: NAN}, names],
		[KEY, none, none, {0: 1}, names],
		[KEY, PackedInt32Array([0]), none, {}, {}],
	]
	var unrefused: Array = []
	for args: Array in bad:
		var key: Vector2i = args[0]
		var ready_seats: PackedInt32Array = args[1]
		var loaded_seats: PackedInt32Array = args[2]
		var progress: Dictionary = args[3]
		var seat_names: Dictionary = args[4]
		var refused: ReadyGate.GateState = ReadyGate.GateState.read(
				key, ready_seats, loaded_seats, progress, seat_names
		)
		if refused != null:
			unrefused.append(args)
	_check("ready gate: what isn't a gate state is refused", unrefused.is_empty(), str(unrefused))
	return true


# A name per seat of seats, "Seat <n>".
func _names(seats: Array) -> Dictionary[int, String]:
	var names: Dictionary[int, String] = {}
	for seat: int in seats:
		names[seat] = "Seat %d" % [seat]
	return names
