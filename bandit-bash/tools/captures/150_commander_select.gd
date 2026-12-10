# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     150_commander_select.gd
# Author:
# Created:  November 30, 2026
# Modified: December 9, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The commander select: the New Run screen on each of the three commanders, then the lobby hosted
## on the ENet dev transport, its picker open alone, then with a stand-in second member, on
## different and on equal picks, the commander picker open over it on a shared pick (its marks and
## chip) and on the other's, and Change commander locked by Ready. The second member and its picks
## are put in the SteamNetwork autoload's list as the host's admission and its pick request would,
## said in a NOTE; the lobby is left afterwards and no run is started, so 200 starts the throwaway
## run as before.[br]
## Needs: save file [constant SAVE_NUMBER] open, as the boot menus leave it (100_boot_menus).

# The stand-in second member: its peer id and, on the dev transport, its Steam id.
const SECOND_PEER: int = 2

const IRON_VIPER: String = "iron_viper"

# The host's stand-in Steam id on the dev transport: its peer id.
const HOST_STEAM_ID: int = 1


func run() -> bool:
	await goto(SCREEN_NEW_RUN, "new_run_commander_serjeant")
	var picker: Node = scene().call(&"get_picker")
	var carousel: Node = picker.call(&"get_carousel")
	for shot_name: String in ["new_run_commander_iron_viper", "new_run_commander_berserker"]:
		carousel.call(&"step", 1)
		await frames(SETTLE_FRAMES)
		await capture(shot_name)
	await _lobby_shots()
	return true


func _lobby_shots() -> void:
	node(^"SceneRouter").call(&"goto_screen", SCREEN_LOBBY)
	await frames(SETTLE_FRAMES)
	var net: Node = node(^"SteamNetwork")
	net.call(&"_start_dev_host", 0)
	if not net.call(&"has_active_session"):
		fail("the lobby shots need the ENet dev host, which didn't start")
		return
	var button: Button = scene().get_node_or_null(^"%CommanderButton") as Button
	if button == null:
		fail("the lobby has no Change commander button")
		return
	button.pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("lobby_commander_overlay_solo")
	var picker: Node = scene().get_node(^"%CommanderPicker")
	(picker.get_node(^"%BackButton") as Button).pressed.emit()
	note("lobby commander shots: hosted on the ENet dev transport, a stand-in Player 2 added")
	_add_second_member(net)
	net.call(&"_set_member_commander", SECOND_PEER, IRON_VIPER)
	await frames(SETTLE_FRAMES)
	await capture("lobby_commanders_different")
	button.pressed.emit()
	await frames(SETTLE_FRAMES)
	var carousel: Node = picker.call(&"get_carousel")
	carousel.call(&"step", 1)
	await frames(SETTLE_FRAMES)
	await capture("lobby_commander_overlay_other")
	(picker.get_node(^"%BackButton") as Button).pressed.emit()
	var host_pick: String = net.call(&"member_commander", HOST_STEAM_ID)
	net.call(&"_set_member_commander", SECOND_PEER, host_pick)
	await frames(SETTLE_FRAMES)
	await capture("lobby_commanders_equal")
	button.pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("lobby_commander_overlay")
	(picker.get_node(^"%BackButton") as Button).pressed.emit()
	net.call(&"set_local_ready", true)
	await frames(SETTLE_FRAMES)
	await capture("lobby_commander_ready_locked")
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
