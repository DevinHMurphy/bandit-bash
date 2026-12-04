# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_hint_bars.gd
# Author:
# Created:  November 29, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The hint bars, each staged on a seeded solo run standing in for the run in CampaignService, as
## 498's are, which saves nothing. First a Standard combat's player phase, its bar shot in IDLE and
## in MOVE for keyboard, an Xbox pad, a PlayStation pad and another pad (glyphs on every pad, one
## line inside the bar), then IDLE with a hold halfway: T on keyboard, Menu on an Xbox pad, its
## hint half filled (the controller's frames stopped while shot, so the hold stays where it was
## put). Then a won Standard combat's Results at Rewards, its item pick open on
## three axes, the bar's PICK moves (up, down, left and right) shot by keyboard and by an Xbox pad.
## The run comes back after, so the next group starts on the map as 498 left it.[br]
## Needs: the map, as the Warcaller song shots leave it (498_warcaller_song).

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"
const HELPER_PATH: NodePath = ^"/root/InputHelper"

# The Input Helper's device name for each family drawn, in shot order; "generic" is any pad
# InputDeviceAdapter doesn't name, so another pad.
const DEVICES: PackedStringArray = ["keyboard", "xbox", "playstation", "generic"]

# The item pick staged: three axes, so the row has cards and Skip to move along.
const PICK_ITEMS: PackedStringArray = ["hand_axe", "bearded_axe", "halberd"]

# VictoryOverlay.Stage's Rewards can't be named (the overlay's script names autoloads).
const STAGE_REWARDS: int = 4

# How far the hold shots hold: half its length.
const HOLD_SHOWN: float = 0.5

# Preloaded script used as a type (gdscript.md, Naming): its Duration names the hold's length.
const MotionScript = preload("res://scripts/autoload/motion.gd")


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the hint bar shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _battle_shots()
	node(^"CampaignService").set(&"session", solo)
	await _pick_shots()
	node(^"CampaignService").set(&"session", solo)
	_set_family("keyboard")
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# A solo battle's player phase: IDLE on its first unit, then MOVE with that unit picked, each shot
# by every family.
func _battle_shots() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("the staged solo run couldn't reach a Standard combat")
		if staged != null:
			staged.close()
		return
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null or staged.begin_battle(request) == null:
		fail("the staged battle couldn't begin")
		staged.close()
		return
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var view: BattleView = battle_view()
	var controller: BattleController = battle_controller()
	settle(view)
	controller.request_start()
	settle(view)
	await frames(SETTLE_FRAMES)
	var session: CombatSession = view.get_session()
	var tile: Vector2i = session.state.tile_of(first_player(session))
	controller.move_cursor(tile)
	await _shoot_families("hint_bar_idle")
	await _shoot_hold(controller, "keyboard", &"end_turn", "hint_bar_hold_keys")
	await _shoot_hold(controller, "xbox", &"open_menu", "hint_bar_hold_xbox")
	_set_family("keyboard")
	controller.confirm_tile(tile)
	await _shoot_families("hint_bar_move")
	staged.close()


# IDLE with action held halfway to its hold, shot for device as shot_name; then let go (a tap: End
# Turn's question, or the pause menu) and put back to IDLE.
func _shoot_hold(
		controller: BattleController, device: String, action: StringName, shot_name: String
) -> void:
	_set_family(device)
	controller.set_process(false)
	_push_action(action, true)
	controller.advance_hold(HOLD_SHOWN * _hold_length())
	await frames(SETTLE_FRAMES)
	await capture(shot_name)
	_push_action(action, false)
	controller.set_process(true)
	await frames(SETTLE_FRAMES)
	var pause: Node = scene().get_node_or_null(^"PauseMenu")
	if pause != null and pause.call(&"is_open"):
		pause.call(&"close")
	if controller.get_hint_context() == &"END_CONFIRM":
		controller.step_back()
	await frames(SETTLE_FRAMES)
	if controller.get_hint_context() != &"IDLE":
		fail("the %s hold shot left the battle in %s" % [action, controller.get_hint_context()])


# Presses or lets go of action as an event, as its key or button does.
func _push_action(action: StringName, is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = is_down
	tree.root.push_input(event, true)


# Motion's Reveal length, the hold's.
func _hold_length() -> float:
	var length: float = node(^"Motion").call(&"seconds", MotionScript.Duration.REVEAL)
	return length


# Shots the screen as it stands once per family, named prefix_<device>.
func _shoot_families(prefix: String) -> void:
	for device: String in DEVICES:
		_set_family(device)
		await frames(SETTLE_FRAMES)
		await capture("%s_%s" % [prefix, device])


# A won Standard combat's Results, staged at Rewards with an item pick; its row opens the picker
# on the first card, shot with the hints by keyboard, then by an Xbox pad.
func _pick_shots() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("the staged solo run couldn't reach a Standard combat for the item pick")
		if staged != null:
			staged.close()
		return
	var seat_run: SeatRun = staged.run.seat_run(0)
	staged.run.flow.stage = RunFlow.Stage.RESULTS
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": [], "level_ups": [],
	}
	var pick: ItemPick = ItemPick.new()
	pick.slot = ItemPick.Slot.WEAPON
	for item: String in PICK_ITEMS:
		pick.offers.append(ItemPick.Offer.new(item, staged.ids.next_item_id(item)))
	pick.store(seat_run)
	note("item pick hints: a won Standard combat's Results staged, unsaved, offering %s" % [
		", ".join(PICK_ITEMS),
	])
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_COMBAT_RESULTS)
	await frames(SETTLE_FRAMES)
	var overlay: Node = null
	if scene() != null and scene().has_method(&"get_overlay"):
		overlay = scene().call(&"get_overlay") as Node
	if overlay == null:
		fail("the staged Standard combat's Results showed no victory sequence")
		staged.close()
		return
	overlay.call(&"skip")
	while (overlay.call(&"get_stage") as int) < STAGE_REWARDS:
		(overlay.call(&"get_primary_button") as Button).pressed.emit()
		await tree.process_frame
	await frames(SETTLE_FRAMES)
	var stage: VictoryRewardsStage = overlay.call(&"get_rewards_stage")
	var rows: Array[RewardRow] = stage.get_rows()
	if rows.is_empty():
		fail("the staged Rewards list no row")
		staged.close()
		return
	rows[0].pressed.emit()
	# After the screen is up: its adapter reads the addon's last device as it enters, and only
	# hears a change from then on.
	_set_family("keyboard")
	await frames(SETTLE_FRAMES)
	await fade_capture("item_pick_hints_keys")
	_set_family("xbox")
	await frames(SETTLE_FRAMES)
	await capture("item_pick_hints_pad")
	_set_family("keyboard")
	await frames(SETTLE_FRAMES)
	staged.close()


# Tells the device adapters the family in use, as the addon does when a device is pressed.
func _set_family(device: String) -> void:
	var helper: Node = node(HELPER_PATH) if tree.root.has_node(HELPER_PATH) else null
	if helper != null:
		helper.emit_signal(&"device_changed", device, -1 if device == "keyboard" else 0)


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone, as after the
# pick.
func _new_solo(run_seed: int) -> CampaignSession:
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, run_seed, PackedInt32Array([0])
	)
	var factions: Dictionary[int, String] = {0: FACTION}
	var start: RunStart = RunStart.build(
			load(RULES_PATH) as CampaignMapRules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			EffectCatalog.index(),
			factions,
			made.ids,
			made.starting_offer_streams()
	)
	if start.run == null:
		made.close()
		return null
	made.run = start.run
	made.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	return made


# Puts run inside the first node of type reached from floor 1, breadth first, as 460 and 496-498
# do. False when the map has none.
static func _stage_node(run: CampaignRunState, type: CampaignGraph.NodeType) -> bool:
	var routes: Array[PackedInt32Array] = []
	for start: int in run.graph.nodes_on_floor(1):
		routes.append(PackedInt32Array([start]))
	while not routes.is_empty():
		var route: PackedInt32Array = routes.pop_front()
		var last: int = route[route.size() - 1]
		if run.graph.type_of(last) == type:
			run.visited = route
			run.floor_number = route.size()
			run.node = last
			run.flow.stage = RunFlow.Stage.NODE
			return true
		for child: int in run.graph.children_of(last):
			var longer: PackedInt32Array = route.duplicate()
			longer.append(child)
			routes.append(longer)
	return false
