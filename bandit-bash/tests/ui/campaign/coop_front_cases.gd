# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     coop_front_cases.gd
# Author:
# Created:  December 5, 2026
# Modified: December 5, 2026
# ==============================================================================

extends RefCounted
## The co-op front screens' parts for tests/ui/campaign/run_all.gd: the [ReadyToggle]'s hint label
## following it in both states, by press, by set_ready and for a context's press label; Loading's
## destination line (the map's next floor, or the node), its solo row, Continue and no line; a
## loading row's percentage; the lobby picker's chooser marks ([CommanderChoosers]). Changes no
## scene; writes nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const TOGGLE_SCENE: String = "res://ui/common/ready_toggle.tscn"
const BAR_SCENE: String = "res://ui/battle/hud/control_hint_bar.tscn"
const LOADING_SCENE: String = "res://ui/screens/loading_gate.tscn"
const ROW_SCENE: String = "res://ui/common/team_ready_row.tscn"

# The loading gate's script, for its static destination_text: the screen has no class name.
const LoadingGateScript = preload("res://ui/screens/loading_gate.gd")

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

var _check: Callable
var _root: Window = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the elements are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_test_hint_label()
	_test_destination()
	_test_loading_solo()
	_test_loading_row()
	_test_choosers()


# The bar's Ready label, and a context's ui_accept label naming the toggle, read as the toggle.
func _test_hint_label() -> void:
	var holder: Control = Control.new()
	_root.add_child(holder)
	var bar: ControlHintBar = (load(BAR_SCENE) as PackedScene).instantiate() as ControlHintBar
	bar.labels = {
		"ready_toggle": "Ready", "NODE_COOP/ui_accept": "Ready", "ui_accept": "Select",
	}
	holder.add_child(bar)
	var toggle: ReadyToggle = (load(TOGGLE_SCENE) as PackedScene).instantiate() as ReadyToggle
	toggle.is_coop = true
	holder.add_child(toggle)
	toggle.hint_bar = bar
	var before: Dictionary[String, String] = bar.labels.duplicate()
	toggle.press()
	var pressed: Dictionary[String, String] = bar.labels.duplicate()
	toggle.press()
	var taken_back: Dictionary[String, String] = bar.labels.duplicate()
	toggle.set_ready(true)
	var set_on: Dictionary[String, String] = bar.labels.duplicate()
	_check.call("ready toggle: the hint label reads Ready, then Not ready, as the button does", (
			before["ready_toggle"] == "Ready"
			and pressed["ready_toggle"] == "Not ready"
			and pressed["NODE_COOP/ui_accept"] == "Not ready"
			and pressed["ui_accept"] == "Select"
			and toggle.text.begins_with("Not ready")
			and taken_back["ready_toggle"] == "Ready"
			and taken_back["NODE_COOP/ui_accept"] == "Ready"
			and set_on["ready_toggle"] == "Not ready"
	), "%s -> %s -> %s -> %s" % [before, pressed, taken_back, set_on])
	_root.remove_child(holder)
	holder.free()


func _test_destination() -> void:
	var run: CampaignRunState = CampaignRunState.new()
	var no_map: String = LoadingGateScript.destination_text(run)
	run.graph = CampaignGraph.new(10, 3)
	var node_id: int = run.graph.add_node(4, 1, CampaignGraph.NodeType.ARMORY)
	run.floor_number = 7
	run.flow.stage = RunFlow.Stage.MAP
	var on_map: String = LoadingGateScript.destination_text(run)
	run.node = node_id
	run.flow.stage = RunFlow.Stage.NODE
	var at_node: String = LoadingGateScript.destination_text(run)
	_check.call("loading: the destination is the map's next floor, or the node", (
			no_map.is_empty()
			and on_map == "Floor 8 · Campaign map"
			and at_node == RouteVoteStatus.node_text(run.graph, node_id)
			and not at_node.is_empty()
	), "'%s', '%s', '%s'" % [no_map, on_map, at_node])


# With no co-op session: one "You" row, Continue, and no line under it.
func _test_loading_solo() -> void:
	var screen: Control = (load(LOADING_SCENE) as PackedScene).instantiate() as Control
	_root.add_child(screen)
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen.size = SCREEN_SIZE
	var status: TeamReadyStatus = screen.call(&"get_status")
	var button: ReadyToggle = screen.call(&"get_continue_button")
	_check.call("loading: solo shows one You row and Continue, with no line", (
			status.get_lines() == PackedStringArray(["You · Done"])
			and not button.is_coop
			and button.text.begins_with("Continue")
			and (screen.call(&"get_line_text") as String).is_empty()
	), "%s; '%s'" % [status.get_lines(), button.text])
	_root.remove_child(screen)
	screen.free()


# A loading row reads its whole percentage, then Done, then Ready.
func _test_loading_row() -> void:
	var row: TeamReadyRow = (load(ROW_SCENE) as PackedScene).instantiate() as TeamReadyRow
	row.shows_bar = true
	_root.add_child(row)
	row.show_seat("Player 2", TeamReadyStatus.State.LOADING, 0.724, 1, "Serjeant")
	var loading: String = row.get_state_text()
	row.show_seat("Player 2", TeamReadyStatus.State.DONE, 1.0, 1, "Serjeant")
	var done: String = row.get_state_text()
	row.show_seat("Player 2", TeamReadyStatus.State.READY, 1.0, 1, "Serjeant")
	var is_ready: String = row.get_state_text()
	_check.call("loading row: Loading 72%, then Done, then Ready, with the commander", (
			loading == "Loading 72%" and done == "Done" and is_ready == "Ready"
			and row.get_commander_text() == "Serjeant"
			and row.get_swatch_seat() == 1
	), "%s, %s, %s" % [loading, done, is_ready])
	_root.remove_child(row)
	row.free()


func _test_choosers() -> void:
	var choosers: CommanderChoosers = CommanderChoosers.new()
	choosers.own_seat = 1
	choosers.add("serjeant", 0, "Player 1")
	choosers.add("iron_viper", 1, "Player 2")
	choosers.add("berserker", 2, "Player 3")
	choosers.add("berserker", 3, "Player 4")
	choosers.add("serjeant", 2, "Player 3")
	_check.call("choosers: one chooser's name, You for the own pick, N players for more", (
			choosers.mark_for("iron_viper") == "You"
			and choosers.mark_for("serjeant") == "2 players"
			and choosers.mark_for("berserker") == "2 players"
			and choosers.mark_for("drengr").is_empty()
			and choosers.also_text("iron_viper").is_empty()
			and choosers.also_text("serjeant") == "Also chosen by Player 1 and Player 3"
			and choosers.seats_for("serjeant") == PackedInt32Array([0, 2])
	), "%s; %s" % [choosers.mark_for("serjeant"), choosers.also_text("serjeant")])
	var single: CommanderChoosers = CommanderChoosers.new()
	single.own_seat = 0
	single.add("serjeant", 1, "Wren")
	_check.call("choosers: a sole other chooser reads their name", (
			single.mark_for("serjeant") == "Wren"
			and single.also_text("serjeant") == "Also chosen by Wren"
	), single.mark_for("serjeant"))
