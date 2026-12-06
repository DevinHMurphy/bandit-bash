# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzz_coop_front.gd
# Author:
# Created:  December 5, 2026
# Modified: December 6, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The co-op front screens in the screen host, from the solo run's map: the lobby's start; a join
## error and the closed lobby, from the lobby's own handlers (without Steam, whose line stands over
## them, staged on the status label, said in a NOTE); the resume start (a 3-player campaign held in
## SaveService meanwhile, its players Missing), greyed for a campaign another account hosted and,
## with Steam, hostable by this one (its name staged as "Player 1"); and, hosted on the ENet dev
## transport, the lobby alone with its open seats, then with a stand-in Player 2, Ready and locked.
## The lobby is left, the campaign put back and the map reopened, so 500 starts as before.[br]
## Needs: the map, as 499_zzzzz_map_vote_states leaves it.

# The stand-in second member: its peer id and, on the dev transport, its Steam id.
const SECOND_PEER: int = 2

const IRON_VIPER: String = "iron_viper"

# The status lines staged while Steam is off, as the lobby writes them.
const JOIN_ERROR_LINE: String = "Could not join that lobby. Check the code and try again."
const CLOSED_LINE: String = "The host closed the lobby."

# Steam ids for the resume campaign's other players: no account of this machine's.
const OTHER_STEAM_IDS: PackedStringArray = ["11", "12", "13"]
const RESUME_COMMANDERS: PackedStringArray = ["serjeant", "iron_viper", "berserker"]


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the co-op front shots need the map (screen %d)" % [router_screen()])
		return true
	await _start_shots()
	await _resume_start()
	await _lobby_shots()
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	if router_screen() != SCREEN_MAP:
		fail("the run didn't come back on its map (screen %d)" % [router_screen()])
		return false
	return true


func _start_shots() -> void:
	await goto(SCREEN_LOBBY, "lobby_start")
	if router_screen() != SCREEN_LOBBY:
		fail("the lobby didn't open (screen %d)" % [router_screen()])
		return
	var has_steam: bool = node(^"SteamManager").get(&"is_available")
	var status: Label = scene().get_node(^"%Status") as Label
	if not has_steam:
		note("lobby_join_error, lobby_closed: their lines staged on the status label (no Steam)")
	scene().call(&"_on_steam_network_lobby_joined", false)
	if not has_steam:
		status.text = JOIN_ERROR_LINE
	await frames(SETTLE_FRAMES)
	await capture("lobby_join_error")
	scene().call(&"_on_steam_network_session_ended")
	if not has_steam:
		status.text = CLOSED_LINE
	await frames(SETTLE_FRAMES)
	await capture("lobby_closed")


func _resume_start() -> void:
	var saves: Node = node(^"SaveService")
	var kept: CampaignData = saves.get(&"campaign")
	note("lobby_resume_start: a 3-player campaign held in SaveService for the shots")
	await _resume_shot(OTHER_STEAM_IDS, "lobby_resume_start_other_account")
	if node(^"SteamManager").get(&"is_available"):
		var own_ids: PackedStringArray = OTHER_STEAM_IDS.duplicate()
		own_ids[0] = str(Steam.getSteamID())
		CampaignLink.staged_names = {0: "Player 1"}
		await _resume_shot(own_ids, "lobby_resume_start")
		CampaignLink.staged_names.clear()
	saves.set(&"campaign", kept)


# The lobby opened afresh from the Main Menu on a campaign of steam_ids, as the menu opens it.
func _resume_shot(steam_ids: PackedStringArray, shot_name: String) -> void:
	node(^"SaveService").set(&"campaign", CampaignData.create_multiplayer(
			0, steam_ids, RESUME_COMMANDERS
	))
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAIN_MENU)
	await frames(SETTLE_FRAMES)
	await goto(SCREEN_LOBBY, shot_name)


func _lobby_shots() -> void:
	var net: Node = node(^"SteamNetwork")
	net.call(&"_start_dev_host", 0)
	if not net.call(&"has_active_session"):
		fail("the lobby shots need the ENet dev host, which didn't start")
		return
	note("lobby shots: hosted on the ENet dev transport, then a stand-in Player 2 added")
	await frames(SETTLE_FRAMES)
	await capture("lobby_host_open_seats")
	_add_second_member(net)
	net.call(&"_set_member_commander", SECOND_PEER, IRON_VIPER)
	await frames(SETTLE_FRAMES)
	await capture("lobby_host_two")
	net.call(&"set_local_ready", true)
	await frames(SETTLE_FRAMES)
	await capture("lobby_host_ready_locked")
	net.call(&"leave_lobby")
	await frames(SETTLE_FRAMES)


# Player 2 in the host's list, as its admission adds one, sent as the host sends it.
func _add_second_member(net: Node) -> void:
	var peer_ids: PackedInt64Array = net.get(&"_member_peer_ids")
	var steam_ids: PackedInt64Array = net.get(&"_member_steam_ids")
	var ready_flags: PackedByteArray = net.get(&"_member_ready")
	var commanders: PackedStringArray = net.get(&"_member_commanders")
	peer_ids.append(SECOND_PEER)
	steam_ids.append(SECOND_PEER)
	ready_flags.append(0)
	commanders.append("")
	net.set(&"_member_peer_ids", peer_ids)
	net.set(&"_member_steam_ids", steam_ids)
	net.set(&"_member_ready", ready_flags)
	net.set(&"_member_commanders", commanders)
	net.call(&"_broadcast_members")
