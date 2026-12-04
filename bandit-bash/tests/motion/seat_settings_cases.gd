# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     seat_settings_cases.gd
# Author:
# Created:  December 3, 2026
# Modified: December 3, 2026
# ==============================================================================

extends RefCounted
## Reduced motion stays on its machine, for tests/motion/run_all.gd: it is not among the settings a
## co-op client sends the host (NetRelay's seat setting keys, the opening swap alone), and the host
## drops a client's settings that carry it, keeping nothing for that seat. Here rather than in
## tests/save, whose cases run before autoloads exist: the host's check is the NetRelay autoload's.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "motion"

const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")

# A client seat no case of this suite seats; its kept settings are checked and cleared.
const SEAT: int = 3

var _check: Callable
var _relay: NetRelayScript = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, which holds the NetRelay autoload.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_relay = root.get_node(^"NetRelay") as NetRelayScript


func run() -> void:
	var keys: PackedStringArray = NetRelayScript._SEAT_SETTING_KEYS
	_check.call("seat settings: reduced motion is not a setting sent to the host", (
			not keys.has(SettingsData.REDUCED_MOTION_KEY)
			and keys == PackedStringArray([SettingsData.OPENING_SWAP_KEY])
	), str(keys))
	var carrying: Dictionary = {
		SettingsData.OPENING_SWAP_KEY: true,
		SettingsData.REDUCED_MOTION_KEY: true,
	}
	var kept: bool = _relay._keep_settings(SEAT, carrying)
	_check.call("seat settings: the host drops settings carrying reduced motion", (
			not kept and _relay.seat_settings(SEAT).is_empty()
	), str(_relay.seat_settings(SEAT)))
