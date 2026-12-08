# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     502_default_weapon.gd
# Author:
# Created:  December 2, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The default weapon on campaign screens, each over the map on a solo run built in memory (the
## throwaway run has ended by now): a Camp's re-gear rows, the first holding a staged real weapon,
## the second on its default with key focus and its tooltip; the Armory's pane buying, then with
## the first unit chosen, its compare headed by the default; and the Clockwork Hermit's Upgrade
## Gear picker, its first entry a default with key focus and its tooltip. Each panel is freed after
## its shots, so the map stays up for 600_contact_sheets and 700_run_end.[br]
## Needs: the map, as 501_solo_pause_options leaves it.

const ARMY_SCENE: PackedScene = preload("res://ui/campaign/army_view.tscn")
const PURCHASE_SCENE: PackedScene = preload("res://ui/campaign/purchase_panel.tscn")
const EVENT_PANEL_SCENE: PackedScene = preload("res://ui/campaign/events/event_panel.tscn")

# CampaignService.MAP_RULES_PATH, for the runs built in memory (the autoload can't be named).
const MAP_RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"

# The faction of the runs built in memory when the throwaway run has none left to copy.
const FACTION: String = "mercenary"

# The event whose weapon picker is shot, and its option that asks for a weapon.
const HERMIT: String = "clockwork_hermit"
const UPGRADE_GEAR: int = 0

# Gold staged so Upgrade Gear's price and any stocked weapon are affordable. Units: gold.
const STAGED_GOLD: int = 300


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the default weapon shots need the map (screen %d)" % [router_screen()])
		return true
	note("default weapon shots: runs built in memory, drawn over the map")
	await _gear_row()
	await _armory()
	await _picker()
	scene().get_viewport().gui_release_focus()
	await frames(SETTLE_FRAMES)
	return true


# A Camp's re-gear rows: the first unit holding a real Common weapon of its type, for contrast;
# the second on its default, focused by key, its tooltip over the rows below.
func _gear_row() -> void:
	var made: CampaignSession = _session()
	if made == null:
		return
	var seat_run: SeatRun = made.run.seat_run(0)
	_enter(made.run, CampaignGraph.NodeType.CAMP)
	if seat_run.army.size() < 2:
		note("the army has one unit, so the gear row shot isn't taken")
		return
	var weapon: WeaponDefinition = _wieldable(seat_run.army[0])
	if weapon != null:
		var item_id: String = made.ids.next_item_id(weapon.id)
		seat_run.items[item_id] = ItemInstance.new(item_id, weapon.id)
		seat_run.army[0].weapon_id = item_id
		note("gear row shot: the first unit holds a staged %s" % [weapon.display_name])
	var army: ArmyView = _overlay(ARMY_SCENE) as ArmyView
	army.open(made, 0, ArmyView.Mode.REGEAR)
	await frames(SETTLE_FRAMES)
	army.get_rows()[1].get_slot_button(Loadout.Slot.WEAPON).grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("default_gear_row")
	_free(army)


# The Armory's pane buying a Common weapon the first unit wields, then that unit chosen: its deal
# and its compare headed by the default.
func _armory() -> void:
	var made: CampaignSession = _session()
	if made == null:
		return
	var seat_run: SeatRun = made.run.seat_run(0)
	_enter(made.run, CampaignGraph.NodeType.ARMORY)
	seat_run.gold = STAGED_GOLD
	var unit: UnitInstance = seat_run.army[0]
	var weapon: WeaponDefinition = _wieldable(unit)
	if weapon == null:
		note("no Common weapon the first unit wields, so the Armory shots aren't taken")
		return
	var stock: ArmoryStock = ArmoryStock.new()
	stock.entries.append(ArmoryStock.Entry.new(
			ArmoryStock.CATEGORY_WEAPON, weapon.id, made.ids.next_item_id(weapon.id), false
	))
	stock.store(made.run)
	note("armory shots: a %s staged as the only stock, %d gold" % [
		weapon.display_name, STAGED_GOLD,
	])
	# The pane is drawn by the Armory screen's inset panel; alone, it sits in one, centred over a
	# backdrop so the map doesn't show.
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = UiTokens.color(UiTokens.BG)
	scene().add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var holder: PanelContainer = PanelContainer.new()
	holder.theme_type_variation = &"InsetPanel"
	scene().add_child(holder)
	var panel: PurchasePanel = PURCHASE_SCENE.instantiate()
	holder.add_child(panel)
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.open(made.run, 0, 0, EffectCatalog.index(), made.ids)
	await frames(SETTLE_FRAMES)
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	await frames(SETTLE_FRAMES)
	await capture("default_armory_covering")
	panel.choose_unit(unit.instance_id)
	await frames(SETTLE_FRAMES)
	await capture("default_armory_compare")
	_free(holder)
	_free(backdrop)


# The Clockwork Hermit's Upgrade Gear picker, its first entry (a default) focused by key.
func _picker() -> void:
	var events: EventPool = EventPool.load_default()
	var hermit: EventDefinition = events.event(HERMIT)
	if hermit == null:
		fail("the picker shot needs %s in data/events/" % [HERMIT])
		return
	var made: CampaignSession = _session()
	if made == null:
		return
	made.run.seat_run(0).gold = STAGED_GOLD
	var first: int = made.run.graph.nodes_on_floor(1)[0]
	made.run.graph.set_node_type(first, CampaignGraph.NodeType.UNKNOWN)
	made.submit(ChooseNodeCommand.new(0, first))
	var pool: EventPool = EventPool.new([hermit])
	var batch: CampaignBatch = made.submit(EventNode.open(
			made, pool, EffectCatalog.index(), CombatRewardRules.load_default()
	))
	if batch == null or batch.is_rejected():
		fail("%s didn't open in memory: %s" % [
			HERMIT, "no batch" if batch == null else batch.rejected_reason,
		])
		return
	# The panel only asks; with no screen to send it, the chooser is opened on the run here, as
	# 455_event_replace opens the shrine's, and the panel shows it.
	made.submit(EventNode.open_chooser(made, 0, UPGRADE_GEAR, pool, EffectCatalog.index()))
	# The event screen draws the panel's background; alone, it needs one so the map doesn't show.
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = UiTokens.color(UiTokens.BG)
	scene().add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel: EventPanel = _overlay(EVENT_PANEL_SCENE) as EventPanel
	panel.open(made, 0, pool, EffectCatalog.index())
	await frames(SETTLE_FRAMES)
	var buttons: Array[Button] = panel.get_chooser().get_choice_buttons()
	if buttons.is_empty() or not EventChooser.is_default_choice(buttons[0]):
		fail("the Upgrade Gear picker shows no default first")
	else:
		buttons[0].grab_focus()
		await frames(SETTLE_FRAMES)
		await capture("default_event_picker")
	_free(panel)
	_free(backdrop)


# A new solo run built in memory on the throwaway run's faction (else FACTION); null, with a FAIL
# line, when it can't be built.
func _session() -> CampaignSession:
	var map_rules: CampaignMapRules = load(MAP_RULES_PATH) as CampaignMapRules
	if map_rules == null:
		fail("a run built in memory needs %s" % [MAP_RULES_PATH])
		return null
	var faction: String = FACTION
	if campaign() != null and campaign().run != null:
		faction = campaign().run.seat_run(0).faction_id
	var factions: Dictionary[int, String] = {0: faction}
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, RUN_SEED, PackedInt32Array([0])
	)
	var start: RunStart = RunStart.build(
			map_rules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			EffectCatalog.index(),
			factions,
			made.ids
	)
	if start.run == null:
		fail("a run built in memory couldn't be built: %s" % [start.problems])
		return null
	made.run = start.run
	return made


# Puts run inside the first node of type reached from floor 1, one node per floor, as choosing
# each would; a NOTE, changing nothing, for a map with none.
func _enter(run: CampaignRunState, type: CampaignGraph.NodeType) -> void:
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
			return
		for child: int in run.graph.children_of(last):
			var longer: PackedInt32Array = route.duplicate()
			longer.append(child)
			routes.append(longer)
	note("the map has no %s node to stage" % [CampaignGraph.NodeType.find_key(type)])


# A Common weapon unit can wield; null for none.
func _wieldable(unit: UnitInstance) -> WeaponDefinition:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var types: PackedStringArray = ItemPlacement.weapon_types_of(unit, catalog)
	var kinds: Array[EffectCatalog.Kind] = [EffectCatalog.Kind.WEAPON]
	for definition: ItemDefinition in ItemPools.items_of(catalog, kinds):
		var weapon: WeaponDefinition = definition as WeaponDefinition
		if (
				weapon != null and weapon.rarity == ItemDefinition.Rarity.COMMON
				and types.has(weapon.weapon_type)
		):
			return weapon
	return null


# packed instanced over the map, filling the window.
func _overlay(packed: PackedScene) -> Control:
	var shown: Control = packed.instantiate()
	scene().add_child(shown)
	shown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return shown


# Takes shown off the map and frees it, focus released first so it returns to no map node.
func _free(shown: Control) -> void:
	scene().get_viewport().gui_release_focus()
	scene().remove_child(shown)
	shown.free()
