# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     ready_local_name_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## [TeamReadyStatus]'s name for this machine's seat, for the ui/campaign suite: fed the gate's
## names unchanged ("Player 1", "Player 2"), the host's seat reads "You" and the client's row
## "Player 2"; on a client (the run's local seat 1, as its mirror sets it) seat 1 reads "You" and
## the host "Player 1"; four seats name only the local one "You"; an empty
## [member TeamReadyStatus.local_name] keeps every gate name; outside the tree nothing is renamed.
## The run is a bare two- or four-seat [CampaignSession] set on [code]CampaignService[/code],
## reached as a node, and put back after each case.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const STATUS_SCENE: String = "res://ui/common/team_ready_status.tscn"

const RUN_SEED: int = 3030

const GATE_NAMES: Dictionary[int, String] = {
	0: "Player 1", 1: "Player 2", 2: "Player 3", 3: "Player 4",
}

var _check: Callable
var _root: Window = null
var _service: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the status is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_service = root.get_node(^"CampaignService")


## Runs every case.
func run() -> void:
	_test_host()
	_test_client()
	_test_four_seats()
	_test_no_local_name()
	_test_outside_tree()


# The host plays seat 0: its row reads "You", the client's keeps the gate's name.
func _test_host() -> void:
	var lines: PackedStringArray = _lines_as(2, 0, "You")
	_check.call("ready local name: the host's own row reads You, the client by name", (
			lines == PackedStringArray(["You · Ready", "Player 2 · Choosing"])
	), str(lines))


# A client plays seat 1: its row reads "You", the host keeps the gate's name.
func _test_client() -> void:
	var lines: PackedStringArray = _lines_as(2, 1, "You")
	_check.call("ready local name: a client's own row reads You, the host by name", (
			lines == PackedStringArray(["Player 1 · Ready", "You · Choosing"])
	), str(lines))


func _test_four_seats() -> void:
	var lines: PackedStringArray = _lines_as(4, 2, "You")
	_check.call("ready local name: of four seats only this machine's reads You", (
			lines == PackedStringArray([
				"Player 1 · Ready", "Player 2 · Choosing", "You · Choosing", "Player 4 · Choosing",
			])
	), str(lines))


func _test_no_local_name() -> void:
	var lines: PackedStringArray = _lines_as(2, 1, "")
	_check.call("ready local name: empty keeps every name the gate gives", (
			lines == PackedStringArray(["Player 1 · Ready", "Player 2 · Choosing"])
	), str(lines))


func _test_outside_tree() -> void:
	var status: TeamReadyStatus = (
			load(STATUS_SCENE) as PackedScene
	).instantiate() as TeamReadyStatus
	var seat: int = status.local_seat()
	status.free()
	_check.call("ready local name: outside the tree no seat is this machine's", (
			seat == SeatDirectory.NO_SEAT
	), str(seat))


# The status's lines for a gate of seat_count seats with seat 0 Ready and every seat loaded, on
# a run whose local seat is local, the status's local_name as given. The service's run and local
# seat are put back after.
func _lines_as(seat_count: int, local: int, local_name: String) -> PackedStringArray:
	var seats: PackedInt32Array = []
	var names: Dictionary[int, String] = {}
	for seat: int in seat_count:
		seats.append(seat)
		names[seat] = GATE_NAMES[seat]
	var before: CampaignSession = _service.get(&"session")
	var run: CampaignSession = CampaignSession.new(
			CampaignData.Mode.MULTIPLAYER, RUN_SEED, seats
	)
	_service.set(&"session", run)
	_service.call(&"set_local_seat", local)
	var status: TeamReadyStatus = (
			load(STATUS_SCENE) as PackedScene
	).instantiate() as TeamReadyStatus
	status.local_name = local_name
	_root.add_child(status)
	var progress: Dictionary[int, float] = {}
	status.set_state(PackedInt32Array([0]), seats, progress, names)
	var lines: PackedStringArray = status.get_lines()
	_root.remove_child(status)
	status.free()
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	_service.set(&"session", before)
	run.close()
	return lines
