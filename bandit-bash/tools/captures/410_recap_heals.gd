# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     410_recap_heals.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## A heirloom's end-of-combat heal in the victory sequence: a won Standard combat's Results staged
## with a report whose heals name Iron Heart (Blood Mead isn't in the catalog yet), two units
## healed and one at full HP (a fallen unit stands in when too few live, put back after); the
## recap shot as it opens, the icons pulsing, and again at rest.
## Then a lost map's Results, staged with the same heals under the lost map key: its line under
## the ribbon. Each is left; the run's route is put back as 405_reward_cards left it, on the map.
## [br]
## Needs: the map, as 405_reward_cards leaves it (after 400_victory). Runs before 415.

const Fixture = preload("res://tests/campaign/node_fixture.gd")

# VictoryOverlay.Stage values: the script can't name the overlay, whose script names autoloads.
const STAGE_RECAP_DONE: int = 3

const HEIRLOOM_ID: String = "iron_heart"

# The staged heals: the first unit gains 9, the second 4, the third none (it was at full HP).
const FIRST_HEAL: int = 9
const SECOND_HEAL: int = 4

# The recap's rows: two healed and one at full HP.
const STAGED_UNITS: int = 3

# Each staged unit's XP award, so its bar fills a little.
const XP_EACH: int = 12

# Frames for the recap's fade-in to end while its icons still pulse (the stage fades in 0.25 s,
# the pulse lasts 0.6 s).
const PULSE_FRAMES: int = 16


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the recap heal shots need the map (screen %d)" % [router_screen()])
		return true
	var run_state: CampaignRunState = campaign().run
	var visited: PackedInt32Array = run_state.visited.duplicate()
	var floor_number: int = run_state.floor_number
	var at_node: int = run_state.node
	await _won_recap()
	await _lost_map()
	run_state.visited = visited
	run_state.floor_number = floor_number
	run_state.node = at_node
	run_state.flow.stage = RunFlow.Stage.MAP
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return true


# A won Standard combat's Results with heals, its recap shot opening and at rest; then left. With
# fewer than three living units (earlier groups' battles cost some), fallen ones stand in for the
# shot at full HP and are put back after.
func _won_recap() -> void:
	var seat_run: SeatRun = _stage_results("recap_heals")
	if seat_run == null:
		return
	var borrowed: Dictionary[UnitInstance, int] = {}
	for unit: UnitInstance in seat_run.fallen.duplicate():
		if seat_run.army.size() >= STAGED_UNITS:
			break
		borrowed[unit] = unit.hp
		unit.hp = UnitInstance.FULL_HP
		seat_run.fallen.erase(unit)
		seat_run.army.append(unit)
	if not borrowed.is_empty():
		note("recap_heals: %d fallen unit(s) stand in at full HP for the shot" % [borrowed.size()])
	await _show_recap(seat_run)
	# Put back before leaving, whose checkpoint saves the army.
	for unit: UnitInstance in borrowed:
		unit.hp = borrowed[unit]
		seat_run.army.erase(unit)
		seat_run.fallen.append(unit)
	node(^"CampaignService").call(&"submit_command", LeaveNodeCommand.new(0))
	await frames(SETTLE_FRAMES)


# Seat_run's report with heals for its first units, its recap shot opening and at rest.
func _show_recap(seat_run: SeatRun) -> void:
	var units: Array[UnitInstance] = _staged_units(seat_run)
	var xp_data: Array = []
	var stats_data: Dictionary = {}
	for unit: UnitInstance in units:
		var award: XpAward = XpAward.new()
		award.unit_id = unit.instance_id
		award.total = XP_EACH
		award.shared = XP_EACH
		xp_data.append(award.capture())
		stats_data[unit.instance_id] = {
			"kills": 1, "damage_dealt": 12, "damage_taken": 7, "healed": 0,
		}
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": xp_data, "level_ups": [],
		"stats": stats_data, "heals": _heals(units),
	}
	note("recap_heals: a won Standard combat's Results staged with %s healing two of three units"
			% [HEIRLOOM_ID])
	node(^"SceneRouter").call(&"goto_screen", SCREEN_COMBAT_RESULTS)
	await frames(SETTLE_FRAMES)
	var overlay: Node = _victory_overlay()
	if overlay == null:
		fail("the staged Results showed no victory sequence")
		return
	(overlay.call(&"get_primary_button") as Button).pressed.emit()
	await frames(PULSE_FRAMES)
	await capture("recap_heals_opening")
	overlay.call(&"skip")
	await frames(SETTLE_FRAMES)
	if (overlay.call(&"get_stage") as int) != STAGE_RECAP_DONE:
		fail("the staged recap didn't settle (stage %d)" % [overlay.call(&"get_stage") as int])
	await fade_capture("recap_heals")


# A lost map's Results with the same heals, shot; then left.
func _lost_map() -> void:
	var seat_run: SeatRun = _stage_results("lost_map_heals")
	if seat_run == null:
		return
	seat_run.pending_offers[CampaignRunState.LOST_MAP_HEALS_KEY] = _heals(
			_staged_units(seat_run)
	)
	note("lost_map_heals: a lost map's Results staged with %s's heals" % [HEIRLOOM_ID])
	node(^"SceneRouter").call(&"goto_screen", SCREEN_COMBAT_RESULTS)
	await frames(SETTLE_FRAMES)
	if _victory_overlay() == null:
		fail("the staged lost map showed no results")
		return
	await fade_capture("lost_map_heals")
	node(^"CampaignService").call(&"submit_command", LeaveNodeCommand.new(0))
	await frames(SETTLE_FRAMES)


# The run inside a Standard node at its results, with no report; seat 0's run, or null (noted)
# when the map has no Standard node.
func _stage_results(shot_name: String) -> SeatRun:
	var run_state: CampaignRunState = campaign().run
	if not Fixture.enter(run_state, CampaignGraph.NodeType.STANDARD):
		note("the map has no Standard node, so %s isn't shot" % [shot_name])
		return null
	run_state.flow.stage = RunFlow.Stage.RESULTS
	var seat_run: SeatRun = run_state.seat_run(0)
	seat_run.pending_offers.erase(CampaignRunState.COMBAT_REPORT_KEY)
	seat_run.pending_offers.erase(CampaignRunState.LOST_MAP_HEALS_KEY)
	return seat_run


# The first STAGED_UNITS units of seat_run's army.
func _staged_units(seat_run: SeatRun) -> Array[UnitInstance]:
	var units: Array[UnitInstance] = []
	for unit: UnitInstance in seat_run.army:
		if units.size() < STAGED_UNITS:
			units.append(unit)
	return units


# The heals of the shots: the first unit FIRST_HEAL, the second SECOND_HEAL, the third none.
func _heals(units: Array[UnitInstance]) -> Dictionary:
	var by_unit: Dictionary = {}
	if units.size() > 0:
		by_unit[units[0].instance_id] = FIRST_HEAL
	if units.size() > 1:
		by_unit[units[1].instance_id] = SECOND_HEAL
	return {HEIRLOOM_ID: by_unit}


func _victory_overlay() -> Node:
	if scene() == null or not scene().has_method(&"get_overlay"):
		return null
	return scene().call(&"get_overlay") as Node
