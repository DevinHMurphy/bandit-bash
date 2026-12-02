# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_lobby_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 2, 2026
# ==============================================================================

extends "res://tests/net/net_case_base.gd"
## Commander picks in the lobby for tests/net/run_all.gd ([code]SteamNetwork[/code]'s
## [method set_commander], [method member_commander], [code]_request_commander[/code] and the
## members broadcast), on a host and three clients, each branch with its own SteamNetwork whose
## Steam ids stand in by branch, two clients admitted and one not: a client's pick and the host's
## own reach every peer, each firing lobby_state_changed, and a seat with none reads as the
## Serjeant; a Ready member's pick is locked, on its machine and on the host, and taking Ready back
## unlocks it; an unlisted (the Drengr's among them), empty or oversized pick, a pick from a
## machine not admitted and a malformed
## member list are ignored; a resume lobby takes no picks; a client's pick survives its drop and
## readmission; and the host starts a run from the lobby's picks (skipped without a test user
## folder).

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

const NetHarness = preload("res://tests/net/harness/net_harness.gd")
const SteamNetworkScript = preload("res://scripts/autoload/steam_network.gd")

const HOST: int = NetHarness.HOST
# Admitted clients, and one left connected but never admitted.
const FIRST: int = 1
const SECOND: int = 2
const OUTSIDER: int = 3

# Each branch's network under the same name, so RPC paths match.
const NETWORK_NAME: StringName = &"SteamNetwork"
# The lobby every branch says it is in.
const LOBBY_ID: int = 1

# A branch's stand-in Steam id is this plus its index.
const FIRST_STEAM_ID: int = 76561198000000001

const SERJEANT: String = "serjeant"
const IRON_VIPER: String = "iron_viper"
const BERSERKER: String = "berserker"
const NOT_A_COMMANDER: String = "archer"
# A commander in the catalog the faction no longer lists.
const DRENGR: String = "drengr"
# Longer than any content id: an untrusted pick of any size is only ever compared.
const OVERSIZED_LENGTH: int = 4096


func run() -> void:
	_test_picks_reach_everyone()
	_test_ready_lock()
	_test_untrusted()
	_test_resume_lobby()
	_test_reconnect()
	_test_run_from_picks()


# A client's pick and the host's own reach every machine, each change firing lobby_state_changed
# once there; the seat with none reads as the faction's first, the Serjeant.
func _test_picks_reach_everyone() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("commander lobby: the rig starts", false)
		return
	var admitted: bool = rig.net(HOST).get_members().size() == 3
	rig.changes.fill(0)
	var sent: bool = rig.net(FIRST).set_commander(BERSERKER)
	var shown_early: String = rig.net(FIRST).member_commander(_steam(FIRST))
	rig.harness.step_until_idle()
	_check("commander lobby: a client's pick reaches every machine once the host sends it", (
			admitted
			and sent
			and shown_early == SERJEANT
			and _everyone_sees(rig, FIRST, BERSERKER)
			and rig.changes == PackedInt32Array([1, 1, 1, 1])
	), "%s; changes %s" % [_views(rig, FIRST), rig.changes])
	var members: Array[SteamNetworkScript.LobbyMember] = rig.net(SECOND).get_members()
	_check("commander lobby: the member list carries each pick, empty for none", (
			members.size() == 3
			and members[1].commander_type_id == BERSERKER
			and members[2].commander_type_id.is_empty()
			and _everyone_sees(rig, SECOND, SERJEANT)
	), str(_views(rig, SECOND)))

	rig.changes.fill(0)
	var hosted: bool = rig.net(HOST).set_commander(IRON_VIPER)
	rig.harness.step_until_idle()
	var again: bool = rig.net(HOST).set_commander(IRON_VIPER)
	rig.harness.step_until_idle()
	_check("commander lobby: the host's pick takes the same path; an unchanged one sends none", (
			hosted and again
			and _everyone_sees(rig, HOST, IRON_VIPER)
			and _everyone_sees(rig, FIRST, BERSERKER)
			and rig.changes == PackedInt32Array([1, 1, 1, 1])
	), "%s; changes %s" % [_views(rig, HOST), rig.changes])
	_stop(rig)


# Ready locks a member's pick: its own machine refuses, and the host refuses a request sent anyway;
# taking Ready back unlocks it. The host's Ready locks its own pick too.
func _test_ready_lock() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("commander lobby: the rig starts", false)
		return
	rig.net(SECOND).set_local_ready(true)
	rig.net(HOST).set_local_ready(true)
	rig.harness.step_until_idle()
	var local_refused: bool = not rig.net(SECOND).set_commander(IRON_VIPER)
	rig.net(SECOND)._request_commander.rpc_id(1, IRON_VIPER)
	rig.harness.step_until_idle()
	var host_refused: bool = not rig.net(HOST).set_commander(BERSERKER)
	rig.harness.step_until_idle()
	_check("commander lobby: a Ready member's pick is refused, by its machine and by the host", (
			local_refused and host_refused
			and _everyone_sees(rig, SECOND, SERJEANT)
			and _everyone_sees(rig, HOST, SERJEANT)
	), "%s / %s" % [_views(rig, SECOND), _views(rig, HOST)])

	rig.net(SECOND).set_local_ready(false)
	rig.harness.step_until_idle()
	var unlocked: bool = rig.net(SECOND).set_commander(IRON_VIPER)
	rig.harness.step_until_idle()
	_check("commander lobby: taking Ready back unlocks the pick", (
			unlocked and _everyone_sees(rig, SECOND, IRON_VIPER)
	), str(_views(rig, SECOND)))
	_stop(rig)


# Untrusted input: an unlisted, empty or oversized pick from an admitted client, any pick from a
# machine connected but not admitted, and a member list whose arrays disagree are all ignored, the
# client's own call refusing what it can check.
func _test_untrusted() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("commander lobby: the rig starts", false)
		return
	rig.net(FIRST).set_commander(BERSERKER)
	rig.harness.step_until_idle()
	rig.changes.fill(0)
	var local_unlisted: bool = rig.net(FIRST).set_commander(NOT_A_COMMANDER)
	var local_drengr: bool = rig.net(FIRST).set_commander(DRENGR)
	var local_empty: bool = rig.net(FIRST).set_commander("")
	var outsider_call: bool = rig.net(OUTSIDER).set_commander(IRON_VIPER)
	for pick: String in [NOT_A_COMMANDER, DRENGR, "", "x".repeat(OVERSIZED_LENGTH)]:
		rig.net(FIRST)._request_commander.rpc_id(1, pick)
	rig.net(OUTSIDER)._request_commander.rpc_id(1, IRON_VIPER)
	rig.harness.step_until_idle()
	_check("commander lobby: an unlisted, empty or oversized pick, or an outsider's, is ignored", (
			not local_unlisted and not local_drengr and not local_empty and not outsider_call
			and _everyone_sees(rig, FIRST, BERSERKER)
			and rig.net(HOST).get_members().size() == 3
			and rig.changes == PackedInt32Array([0, 0, 0, 0])
	), "%s; changes %s" % [_views(rig, FIRST), rig.changes])

	var before: int = rig.net(SECOND).get_members().size()
	rig.net(SECOND)._sync_members(
			PackedInt64Array([1]), PackedInt64Array([_steam(HOST)]), PackedByteArray([0]),
			PackedStringArray()
	)
	_check("commander lobby: a member list whose picks don't match its members is ignored", (
			rig.net(SECOND).get_members().size() == before
			and rig.net(SECOND).member_commander(_steam(FIRST)) == BERSERKER
	))
	_stop(rig)


# A resume lobby (admission limited to the campaign's players) takes no picks: the run already has
# its commanders.
func _test_resume_lobby() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("commander lobby: the rig starts", false)
		return
	var required: PackedInt64Array = []
	for index: int in [HOST, FIRST, SECOND]:
		required.append(_steam(index))
	rig.net(HOST).set_required_steam_ids(required)
	var host_pick: bool = rig.net(HOST).set_commander(BERSERKER)
	rig.net(FIRST).set_commander(BERSERKER)
	rig.harness.step_until_idle()
	_check("commander lobby: a resume lobby takes no picks, the host's or a client's", (
			not host_pick
			and _everyone_sees(rig, HOST, SERJEANT)
			and _everyone_sees(rig, FIRST, SERJEANT)
	), "%s / %s" % [_views(rig, HOST), _views(rig, FIRST)])
	_stop(rig)


# A client with a pick drops (the others hear it leave) and is admitted again with a new peer id:
# its pick is back on every machine, its own included.
func _test_reconnect() -> void:
	var rig: Rig = _start()
	if rig == null:
		_check("commander lobby: the rig starts", false)
		return
	rig.net(FIRST).set_commander(BERSERKER)
	rig.harness.step_until_idle()
	var old_peer: int = rig.harness.peer_id(FIRST)
	rig.harness.drop(FIRST)
	rig.harness.step_until_idle()
	var gone: bool = rig.net(HOST).get_members().size() == 2
	var back: bool = rig.harness.reconnect(FIRST)
	rig.harness.step_until_idle()
	var members: Array[SteamNetworkScript.LobbyMember] = rig.net(HOST).get_members()
	_check("commander lobby: a client's pick survives its drop and readmission", (
			gone and back
			and rig.harness.peer_id(FIRST) != old_peer
			and members.size() == 3
			and members[2].peer_id == rig.harness.peer_id(FIRST)
			and _everyone_sees(rig, FIRST, BERSERKER)
	), "gone %s, back %s, %s" % [gone, back, _views(rig, FIRST)])
	_stop(rig)


# The host starts a run from the lobby's picks, as the lobby screen's Start does: each seat's
# commander and army as picked, the seat with no pick the Serjeant's.
func _test_run_from_picks() -> void:
	const CASE_NAME: String = "commander lobby: the host starts a run from the lobby's picks"
	if not _has_test_user_dir():
		_skip(CASE_NAME, "needs a test user folder (see run_all.gd's class doc)")
		return
	var rig: Rig = _start()
	if rig == null:
		_check("commander lobby: the rig starts", false)
		return
	rig.net(HOST).set_commander(IRON_VIPER)
	rig.net(FIRST).set_commander(BERSERKER)
	rig.harness.step_until_idle()
	var steam_ids: PackedInt64Array = []
	var picks: PackedStringArray = []
	for member: SteamNetworkScript.LobbyMember in rig.net(HOST).get_members():
		steam_ids.append(member.steam_id)
		picks.append(rig.net(HOST).member_commander(member.steam_id))
	SaveFile.delete_folder("user://saves/")
	SaveService.open_save_file(1)
	var started: Error = SaveService.start_new_multiplayer_run(steam_ids, picks)
	var session: CampaignSession = CampaignService.session
	var commanders: PackedStringArray = []
	if started == OK and session != null and session.run != null:
		for seat: int in session.run.seat_numbers():
			var seat_run: SeatRun = session.run.seat_run(seat)
			commanders.append(seat_run.unit(seat_run.commander_id).unit_type_id)
	_check(CASE_NAME, (
			picks == PackedStringArray([IRON_VIPER, BERSERKER, SERJEANT])
			and commanders == picks
	), "%s: picks %s, built %s" % [error_string(started), picks, commanders])
	if SaveService.has_multiplayer_campaign():
		SaveService.abandon_run(CampaignData.Mode.MULTIPLAYER)
	SaveService.close_save_file()
	SaveFile.delete_folder("user://saves/")
	_stop(rig)


# Whether every branch reads index's member's pick as expected.
func _everyone_sees(rig: Rig, index: int, expected: String) -> bool:
	for branch: int in rig.harness.size():
		if rig.net(branch).member_commander(_steam(index)) != expected:
			return false
	return true


# What every branch reads as index's member's pick, for a failure's detail.
func _views(rig: Rig, index: int) -> PackedStringArray:
	var views: PackedStringArray = []
	for branch: int in rig.harness.size():
		views.append(rig.net(branch).member_commander(_steam(index)))
	return views


func _steam(index: int) -> int:
	return FIRST_STEAM_ID + index


# A host and three clients, each branch with its own network in the lobby, the host seated and
# the first two clients admitted. Null, stopped, when any of it fails.
func _start() -> Rig:
	var rig: Rig = Rig.new()
	rig.harness = NetHarness.new(_root)
	if not rig.harness.start(OUTSIDER):
		rig.harness.stop()
		return null
	for index: int in rig.harness.size():
		var network: TestNetwork = TestNetwork.new()
		network.name = NETWORK_NAME
		network.harness = rig.harness
		network.first_steam_id = FIRST_STEAM_ID
		rig.harness.branch(index).add_child(network)
		network.current_lobby_id = LOBBY_ID
		network.lobby_state_changed.connect(rig.on_lobby_state_changed.bind(index))
		rig.networks.append(network)
	rig.changes.resize(rig.harness.size())
	rig.net(HOST)._seat_host_member(_steam(HOST))
	for index: int in [FIRST, SECOND]:
		rig.net(index)._on_multiplayer_connected_to_server()
	rig.harness.step_until_idle()
	if rig.net(HOST).get_members().size() != 3:
		_stop(rig)
		return null
	return rig


func _stop(rig: Rig) -> void:
	rig.harness.stop()


func _has_test_user_dir() -> bool:
	for part: String in OS.get_user_data_dir().split("/"):
		if part.begins_with("bandit_bash_tests"):
			return true
	return false


# One case's peers: the harness, each branch's network and how often each fired
# lobby_state_changed.
class Rig:
	extends RefCounted

	var harness: NetHarness = null
	var networks: Array[Node] = []
	var changes: PackedInt32Array = []

	func net(index: int) -> TestNetwork:
		return networks[index] as TestNetwork

	func on_lobby_state_changed(index: int) -> void:
		changes[index] += 1


# SteamNetwork on a harness branch: a peer's Steam id stands in as the first id plus its branch
# index, which a reconnect keeps, as a real account does; a lost host keeps the lobby (no Steam to
# leave), so the client can be admitted again.
class TestNetwork:
	extends SteamNetworkScript

	var harness: NetHarness = null
	var first_steam_id: int = 0

	func get_peer_steam_id(peer_id: int) -> int:
		var index: int = harness.index_of(peer_id)
		return 0 if index < 0 else first_steam_id + index

	func _on_multiplayer_server_disconnected() -> void:
		_clear_members()
