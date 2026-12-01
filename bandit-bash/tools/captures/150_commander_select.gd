# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     150_commander_select.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The commander select: the New Run screen on each of the three commanders, then the lobby hosted
## on the ENet dev transport with a stand-in second member, on different and on equal picks, the
## commander picker open over it, and the own Commander button locked by Ready. The second member
## and its picks are put in the SteamNetwork autoload's list as the host's admission and its pick
## request would, said in a NOTE; the lobby is left afterwards and no run is started, so 200
## starts the throwaway run as before.[br]
## Needs: save file [constant SAVE_NUMBER] open, as the boot menus leave it (100_boot_menus).

# The stand-in second member: its peer id and, on the dev transport, its Steam id.
const SECOND_PEER: int = 2

const IRON_VIPER: String = "iron_viper"
const DRENGR: String = "drengr"


func run() -> bool:
	await goto(SCREEN_NEW_RUN, "new_run_commander_drengr")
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
	note("lobby commander shots: hosted on the ENet dev transport, a stand-in Player 2 added")
	_add_second_member(net)
	net.call(&"_set_member_commander", SECOND_PEER, IRON_VIPER)
	await frames(SETTLE_FRAMES)
	await capture("lobby_commanders_different")
	net.call(&"_set_member_commander", SECOND_PEER, DRENGR)
	await frames(SETTLE_FRAMES)
	await capture("lobby_commanders_equal")
	var chip_button: Button = _own_pick_button()
	if chip_button == null:
		fail("the lobby has no own Commander button")
	else:
		chip_button.pressed.emit()
		await frames(SETTLE_FRAMES)
		await capture("lobby_commander_overlay")
		(scene().get_node(^"%CommanderPicker/%BackButton") as Button).pressed.emit()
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


# The own row's Commander button in the lobby's member list; null when it isn't shown.
func _own_pick_button() -> Button:
	for row: Node in scene().get_node(^"%MembersList").get_children():
		for child: Node in row.get_children():
			if child.has_method(&"get_pick_button"):
				var button: Button = child.call(&"get_pick_button")
				if button.visible:
					return button
	return null
