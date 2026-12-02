# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     late_name_overlay_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tests/net/net_case_base.gd"
## The wait overlay's late Steam names for tests/net/run_all.gd ([SeatWaitOverlay]), on a relay off
## the network as seat_wait_overlay_cases.gd builds one: a dropped seat whose name Steam lacks
## ("[unknown]", staged) reads "Player N" in its line and on the host's Remove; once the name
## arrives, the next frame's refresh shows it in both. The overlay redraws every frame, so it
## follows no signal of its own. A staged name ([member CampaignLink.staged_names]) and the
## autoload's signal, emitted here, stand in for Steam's.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")

# A Steam account's id, as Steam's persona change carries one.
const STEAM_ID: int = 76561198000000205


func run() -> void:
	var relay: NetRelayScript = NetRelayScript.new()
	relay.name = &"LateNameRelay"
	_root.add_child(relay)
	CampaignLink.staged_names = {1: "[unknown]"}
	relay._seat_changed(1, SeatDirectory.State.DROPPED, NetRelayScript.REMOVE_WAIT)
	var overlay: SeatWaitOverlay = null
	for child: Node in relay.get_children():
		if child is SeatWaitOverlay:
			overlay = child as SeatWaitOverlay
	if overlay == null:
		_check("late names: the wait shows the overlay", false)
		_end(relay)
		return
	overlay.refresh()
	var lines: Label = overlay.get_node(^"%Lines")
	var remove: Button = overlay.get_node(^"%RemoveButton")
	var first: String = lines.text
	var first_remove: String = remove.text
	CampaignLink.staged_names = {1: "Wren"}
	_root.get_node(^"SteamNetwork").emit_signal(&"member_name_changed", STEAM_ID)
	# Stands for the next frame's _process.
	overlay.refresh()
	_check("late names: the overlay's line and Remove name Player N, then the late name", (
			first.begins_with("Waiting for Player 2 · ")
			and first_remove == "Remove Player 2"
			and lines.text.begins_with("Waiting for Wren · ")
			and remove.text == "Remove Wren"
	), "%s, %s -> %s, %s" % [first, first_remove, lines.text, remove.text])
	_end(relay)


func _end(relay: NetRelayScript) -> void:
	CampaignLink.staged_names.clear()
	relay.free()
