# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzzz_army_gear.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The army view where a run screen gained it, and what opens from it, on seeded runs standing in
## for the run in CampaignService, which saves nothing: the Guildhall with the view open, Compare
## on a held weapon and a unit's detail over it; the Armory with the view open; the node
## placeholder with its Army button; the Camp's re-gear Compare weighing a moved weapon against
## the one held; and a Treasure weapon's "Where does it go" with a unit's stat change. Each item is
## staged on its run and noted. The run comes back after, on its map. Runs after
## 499_zzzzzzzzzz_armory_guildhall by name.[br]
## Needs: the map, as 499_zzzzzzzzzz_armory_guildhall leaves it.

# SceneRouter.Screen values the base doesn't list (see the base's class doc).
const SCREEN_PLACEHOLDER: int = 11
const SCREEN_TREASURE: int = 14
const SCREEN_CAMP: int = 15
const SCREEN_ARMORY: int = 16
const SCREEN_GUILDHALL: int = 17

const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"
const GEAR_SEED: int = 0x6A2D

var _catalog: EffectCatalog.Index = null


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the army gear shots need the map (screen %d)" % [router_screen()])
		return true
	_catalog = EffectCatalog.index()
	var solo: CampaignSession = campaign()
	note("army gear shots: seeded runs stand in for the solo run")
	await _guildhall()
	await _armory()
	await _placeholder()
	await _regear_compare()
	await _treasure_preview()
	_use(solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return true


# The Guildhall's army view, then Compare on the second unit's staged weapon, then its detail.
func _guildhall() -> void:
	var made: CampaignSession = _shown(CampaignGraph.NodeType.GUILDHALL)
	if made == null:
		return
	var seat_run: SeatRun = made.run.seat_run(0)
	var unit: UnitInstance = seat_run.army[1]
	var weapon: WeaponDefinition = unit.default_weapon(_catalog)
	_give_weapon(made, unit, weapon.id)
	note("army_gear_guildhall: a %s staged on the second unit" % [weapon.display_name])
	await goto(SCREEN_GUILDHALL, "army_gear_guildhall")
	var army: ArmyView = await _open_army()
	if army == null:
		return
	await capture("army_gear_guildhall_view")
	_slot(army, unit.instance_id).grab_focus()
	army.compare_focused()
	await frames(SETTLE_FRAMES)
	if not army.get_gear_compare().visible:
		fail("Compare didn't open on the held weapon")
	await capture("army_gear_compare")
	army.get_gear_compare().close()
	army.open_detail(unit.instance_id)
	await frames(SETTLE_FRAMES)
	if army.get_unit_detail() == null:
		fail("the unit's detail didn't open")
	await capture("army_gear_detail")
	army.close()
	await frames(SETTLE_FRAMES)


func _armory() -> void:
	if _shown(CampaignGraph.NodeType.ARMORY) == null:
		return
	await goto(SCREEN_ARMORY, "army_gear_armory")
	var army: ArmyView = await _open_army()
	if army == null:
		return
	await capture("army_gear_armory_view")
	army.close()
	await frames(SETTLE_FRAMES)


func _placeholder() -> void:
	var made: CampaignSession = _shown(CampaignGraph.NodeType.UNKNOWN)
	if made == null:
		return
	made.run.flow.unknown = UnknownResolution.EVENT
	note("army_gear_placeholder: the Unknown node staged as an event with none drawn")
	await goto(SCREEN_PLACEHOLDER, "army_gear_placeholder")
	var army: ArmyView = await _open_army()
	if army == null:
		return
	await capture("army_gear_placeholder_view")
	army.close()
	await frames(SETTLE_FRAMES)


# At a Camp: a second weapon of the second unit's type picked up from the convoy, Compare on the
# unit's held one.
func _regear_compare() -> void:
	var made: CampaignSession = _shown(CampaignGraph.NodeType.CAMP)
	if made == null:
		return
	var seat_run: SeatRun = made.run.seat_run(0)
	var unit: UnitInstance = seat_run.army[1]
	var held: WeaponDefinition = unit.default_weapon(_catalog)
	var other: WeaponDefinition = _other_weapon(held)
	if other == null:
		fail("no second weapon of the %s's type to stage" % [held.display_name])
		return
	_give_weapon(made, unit, held.id)
	var moved: String = made.ids.next_item_id(other.id)
	seat_run.items[moved] = ItemInstance.new(moved, other.id)
	seat_run.convoy.append(moved)
	note("army_gear_regear_compare: a %s held, a %s in the convoy picked up" % [
		held.display_name, other.display_name,
	])
	await goto(SCREEN_CAMP, "army_gear_camp")
	var army: ArmyView = await _open_army()
	if army == null:
		return
	for row: ConvoyItemRow in army.get_convoy_panel().get_rows():
		if row.item_id == moved:
			row.get_item_button().grab_focus()
			row.get_item_button().pressed.emit()
	await frames(SETTLE_FRAMES)
	_slot(army, unit.instance_id).grab_focus()
	army.compare_focused()
	await frames(SETTLE_FRAMES)
	if army.get_gear_compare().get_note().is_empty():
		fail("re-gear Compare didn't name the unit compared on")
	await capture("army_gear_regear_compare")
	army.close()
	await frames(SETTLE_FRAMES)


# A Treasure chest holding a second weapon of the second unit's type: Open asks where it goes,
# that unit's row focused for its stat change.
func _treasure_preview() -> void:
	var made: CampaignSession = _shown(CampaignGraph.NodeType.TREASURE)
	if made == null:
		return
	var seat_run: SeatRun = made.run.seat_run(0)
	var other: WeaponDefinition = _other_weapon(seat_run.army[1].default_weapon(_catalog))
	if other == null:
		fail("no second weapon of the second unit's type to stage")
		return
	var chest: TreasureChest = TreasureChest.new()
	chest.tier = ContentIds.HEIRLOOM_RARE
	chest.item = ItemPick.Offer.new(other.id, made.ids.next_item_id(other.display_name))
	chest.store(seat_run)
	note("army_gear_stat_preview: a chest staged with a %s" % [other.display_name])
	await goto(SCREEN_TREASURE, "army_gear_treasure")
	(scene().call(&"get_open_button") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)
	var panel: PlacementPanel = scene().call(&"get_placement_panel")
	var rows: Array[Button] = panel.get_choice_buttons()
	if not panel.visible or rows.size() < 2:
		fail("Open on the weapon didn't ask where it goes")
		return
	rows[1].grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("army_gear_stat_preview")


# The screen's Army pressed; the view once open, else null with a FAIL line.
func _open_army() -> ArmyView:
	(scene().call(&"get_army_button") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)
	var army: ArmyView = scene().call(&"get_army_view")
	if not army.visible:
		fail("Army didn't open the army view on screen %d" % [router_screen()])
		return null
	return army


func _slot(army: ArmyView, unit_id: String) -> GearSlotButton:
	for row: UnitGearRow in army.get_rows():
		if row.unit_id == unit_id:
			return row.get_slot_button(Loadout.Slot.WEAPON)
	return null


func _give_weapon(made: CampaignSession, unit: UnitInstance, definition_id: String) -> void:
	var seat_run: SeatRun = made.run.seat_run(0)
	var item_id: String = made.ids.next_item_id(definition_id)
	seat_run.items[item_id] = ItemInstance.new(item_id, definition_id)
	ItemPlacement.put_item(unit, Loadout.Slot.WEAPON, item_id)


# Another weapon of held's type; null for none.
func _other_weapon(held: WeaponDefinition) -> WeaponDefinition:
	if held == null:
		return null
	var kinds: Array[EffectCatalog.Kind] = [EffectCatalog.Kind.WEAPON]
	for definition: ItemDefinition in ItemPools.items_of(_catalog, kinds):
		var weapon: WeaponDefinition = definition as WeaponDefinition
		if weapon != null and weapon.id != held.id and weapon.weapon_type == held.weapon_type:
			return weapon
	return null


# A new solo run inside the first node of type, made the session in CampaignService; null, with a
# FAIL line, when it can't be built or its map has none.
func _shown(type: CampaignGraph.NodeType) -> CampaignSession:
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, GEAR_SEED, PackedInt32Array([0])
	)
	var factions: Dictionary[int, String] = {0: FACTION}
	var start: RunStart = RunStart.build(
			load(RULES_PATH) as CampaignMapRules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			_catalog,
			factions,
			made.ids,
			made.starting_offer_streams()
	)
	if start.run == null:
		fail("a run for the army gear shots couldn't be built: %s" % [start.problems])
		return null
	made.run = start.run
	made.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	if not _stage_node(made.run, type):
		fail("the seeded map has no %s node" % [CampaignGraph.NodeType.find_key(type)])
		return null
	_use(made)
	return made


# Makes made the session in CampaignService, seen by the host's seat.
func _use(made: CampaignSession) -> void:
	node(^"CampaignService").set(&"session", made)
	node(^"CampaignService").call(&"set_local_seat", CampaignData.HOST_SEAT)


# Puts run inside the first node of type reached from its map's floor 1, one node per floor, as
# choosing each would (the screens route by the run's stage). Returns false for a map with none.
func _stage_node(run: CampaignRunState, type: CampaignGraph.NodeType) -> bool:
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
