# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     late_name_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## Steam names that arrive late, for the ui/campaign suite: [method CampaignLink.follow_names]
## connects a listener to [code]SteamNetwork[/code]'s member_name_changed once however often it
## is asked; the [TeamReadyStatus] names teammates on this machine, not by the names the gate
## gives (the host's, which may still read "Player N"), and when a name arrives late its rows
## redraw it, each keeping its state, this machine's still "You". A staged name
## ([member CampaignLink.staged_names]) and the autoload's signal, emitted here, stand in for
## Steam's. Autoloads are reached as nodes; the run and names are put back after each case.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const STATUS_SCENE: String = "res://ui/common/team_ready_status.tscn"

const RUN_SEED: int = 3033

# A Steam account's id, as Steam's persona change carries one.
const STEAM_ID: int = 76561198000000202

var _check: Callable
var _root: Window = null
var _service: Node = null
var _steam: Node = null

# The ids heard through follow_names, in order.
var _heard: PackedInt64Array = []


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the status is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_service = root.get_node(^"CampaignService")
	_steam = root.get_node(^"SteamNetwork")


## Runs every case.
func run() -> void:
	_test_follow_once()
	_test_ready_rows()
	CampaignLink.staged_names.clear()


# Asked twice, follow_names connects once, and the listener hears the account.
func _test_follow_once() -> void:
	var tag: String = "seat names: late"
	var listener: Callable = _on_steam_network_member_name_changed
	CampaignLink.follow_names(listener)
	CampaignLink.follow_names(listener)
	var connections: int = 0
	for connection: Dictionary in _steam.get_signal_connection_list(&"member_name_changed"):
		if connection[&"callable"] == listener:
			connections += 1
	_heard.clear()
	_steam.emit_signal(&"member_name_changed", STEAM_ID)
	var heard: PackedInt64Array = _heard.duplicate()
	if _steam.is_connected(&"member_name_changed", listener):
		_steam.disconnect(&"member_name_changed", listener)
	_check.call("%s: follow_names connects once and passes the account on" % [tag], (
			connections == 1 and heard == PackedInt64Array([STEAM_ID])
	), "%d connections, heard %s" % [connections, heard])


# Rows name teammates on this machine, over the gate's "Player N"; a late name redraws its row in
# place, its state kept, and this machine's row stays "You".
func _test_ready_rows() -> void:
	var tag: String = "seat names: late, ready rows"
	var seats: PackedInt32Array = [0, 1, 2]
	var before: CampaignSession = _service.get(&"session")
	var run: CampaignSession = CampaignSession.new(CampaignData.Mode.MULTIPLAYER, RUN_SEED, seats)
	_service.set(&"session", run)
	_service.call(&"set_local_seat", 0)
	# The host's gate, opened before its Steam knew either teammate's name.
	var gate_names: Dictionary[int, String] = {0: "Player 1", 1: "Player 2", 2: "Player 3"}
	CampaignLink.staged_names = {2: "Rook"}
	var status: TeamReadyStatus = (
			load(STATUS_SCENE) as PackedScene
	).instantiate() as TeamReadyStatus
	_root.add_child(status)
	var progress: Dictionary[int, float] = {}
	status.set_state(PackedInt32Array([1]), seats, progress, gate_names)
	var first: PackedStringArray = status.get_lines()
	CampaignLink.staged_names = {1: "Wren", 2: "Rook"}
	_steam.emit_signal(&"member_name_changed", STEAM_ID)
	var late: PackedStringArray = status.get_lines()
	var states_kept: bool = (
			status.state_of(1) == TeamReadyStatus.State.READY
			and status.state_of(2) == TeamReadyStatus.State.CHOOSING
	)
	_root.remove_child(status)
	status.free()
	CampaignLink.staged_names.clear()
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	_service.set(&"session", before)
	run.close()
	_check.call("%s: teammates by this machine's names, not the gate's Player N" % [tag], (
			first == PackedStringArray(["You · Choosing", "Player 2 · Ready", "Rook · Choosing"])
	), str(first))
	_check.call("%s: a late name redraws its row, states kept, this machine still You" % [tag], (
			late == PackedStringArray(["You · Choosing", "Wren · Ready", "Rook · Choosing"])
			and states_kept
	), str(late))


func _on_steam_network_member_name_changed(steam_id: int) -> void:
	_heard.append(steam_id)
