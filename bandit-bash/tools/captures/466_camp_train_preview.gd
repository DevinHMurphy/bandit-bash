# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     466_camp_train_preview.gd
# Author:
# Created:  November 30, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## A Camp's Train picker open, each unit that can be upgraded with what its upgrade gives at its
## row's right while focused ("Archer+: Volley+, +2 MGT, +1 SPD, +1 Stance"), on a seeded solo run
## standing in for the run in CampaignService (the shot run's army is thin by now), which saves
## nothing, as the 499 groups' are. One unit is staged as upgraded already, so it shows greyed with
## no line; the second unit that can be upgraded is focused by an Xbox pad, its line lit, the hints
## in glyphs. Nothing is chosen. The run comes back after, so 470 starts on the map as 465 left
## it.[br]
## Needs: the map, as the camp Train card shot leaves it (465_camp_train_stance).

# SceneRouter.Screen.CAMP (the script can't name the autoload; see the base).
const SCREEN_CAMP: int = 15

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"
const HELPER_PATH: NodePath = ^"/root/InputHelper"


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the Train preview shot needs the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.CAMP):
		fail("the staged solo run couldn't reach a Camp")
	else:
		var upgraded: String = _upgrade_last(staged.run.seat_run(0))
		note("Train preview: an unsaved seeded run %X, %s staged as upgraded" % [
			RUN_SEED, upgraded,
		])
		node(^"CampaignService").set(&"session", staged)
		node(^"SceneRouter").call(&"goto_screen", SCREEN_CAMP)
		await frames(SETTLE_FRAMES)
		await _preview_shot()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	# Closed once the Camp screen, which holds a link to it, is gone.
	if staged != null:
		staged.close()
	return router_screen() == SCREEN_MAP


# Train pressed, the second unit that can be upgraded focused by a pad.
func _preview_shot() -> void:
	var train: Button = scene().call(&"get_train_card")
	if train.disabled:
		fail("the Train card is greyed out, so its unit choice can't open")
		return
	train.pressed.emit()
	await frames(SETTLE_FRAMES)
	var picker: UnitPicker = scene().call(&"get_unit_picker")
	var enabled: Array[UnitPickRow] = []
	var previews: int = 0
	for row: UnitPickRow in picker.get_rows():
		if not row.disabled:
			enabled.append(row)
		if not row.entry.preview.is_empty():
			previews += 1
	if previews < 2:
		note("the Train picker carries %d previews" % [previews])
	_set_family("xbox")
	if enabled.size() > 2:
		enabled[1].grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("camp_train_preview")
	_set_family("keyboard")
	await frames(SETTLE_FRAMES)


# Upgrades seat_run's last unit that isn't the commander; its type id, or "none".
func _upgrade_last(seat_run: SeatRun) -> String:
	for index: int in range(seat_run.army.size() - 1, -1, -1):
		var unit: UnitInstance = seat_run.army[index]
		if unit.instance_id != seat_run.commander_id:
			unit.is_upgraded = true
			return unit.unit_type_id
	return "none"


func _set_family(device: String) -> void:
	var helper: Node = node(HELPER_PATH) if tree.root.has_node(HELPER_PATH) else null
	if helper != null:
		helper.emit_signal(&"device_changed", device, -1 if device == "keyboard" else 0)


# A new solo run on run_seed, as CampaignService builds one, its starting offer gone, as after the
# pick (499_sapper_and_sticks' form).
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


# Puts run inside the first node of type reached from floor 1, breadth first, as 460 and 496-499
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
