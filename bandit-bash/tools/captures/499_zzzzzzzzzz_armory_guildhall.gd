# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzzz_armory_guildhall.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The Armory and Guildhall as their boards draw them, in the screen host: the Armory with a
## weapon's card focused (its pane's art in the rarity frame and the WeaponCompare), with an
## equipment card focused, then after X Compare moved it to the next unit, and buying (its deals);
## the Guildhall's recruit cards with their trait lines, then a full army's hand-over rows. Each
## node, its stock, the gold, the filled army and the staged weapon are staged on the run, noted,
## put back and the node left, so the group ends on the map. Runs after 499_zzzzzzzzz_menu_gaps
## by name.[br]
## Needs: the map with the throwaway run, as 499_zzzzzzzzz_menu_gaps leaves it.

# SceneRouter.Screen values (the script can't name the autoload; see the base).
const SCREEN_ARMORY: int = 16
const SCREEN_GUILDHALL: int = 17

# Gold staged so every card can be bought. Units: gold.
const STAGED_GOLD: int = 300

# The unit type a roomy army is filled with for the hand-over shot.
const FILL_TYPE: String = "archer"


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the armory and guildhall board shots need the map (screen %d)" % [router_screen()])
		return true
	var seat_run: SeatRun = campaign().run.seat_run(0)
	var gold: int = seat_run.gold
	seat_run.gold = STAGED_GOLD
	note("armory and guildhall boards: gold staged at %d" % [STAGED_GOLD])
	if _stage_node(CampaignGraph.NodeType.ARMORY):
		await _armory(seat_run)
		await _leave()
	if _stage_node(CampaignGraph.NodeType.GUILDHALL):
		await _guildhall(seat_run)
		await _leave()
	seat_run.gold = gold
	return router_screen() == SCREEN_MAP


# A weapon the first unit wields and a Common equipment stocked; the weapon's card focused, then
# the equipment's, then Compare pressed by pad on it, then the weapon's deals.
func _armory(seat_run: SeatRun) -> void:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var weapon: WeaponDefinition = _wieldable(seat_run.army[0])
	var equipment: ItemDefinition = _first_common(EffectCatalog.Kind.EQUIPMENT)
	if weapon == null or equipment == null:
		note("no weapon the first unit wields or no Common equipment, so the Armory isn't shot")
		return
	var stock: ArmoryStock = ArmoryStock.new()
	for definition: ItemDefinition in [weapon, equipment]:
		stock.entries.append(ArmoryStock.Entry.new(
				_category_of(definition, catalog), definition.id,
				campaign().ids.next_item_id(definition.id), false
		))
	stock.store(campaign().run)
	note("armory boards: %s and %s stocked" % [weapon.display_name, equipment.display_name])
	node(^"SceneRouter").call(&"goto_screen", SCREEN_ARMORY)
	await frames(SETTLE_FRAMES)
	var view: StockView = scene().call(&"get_stock_view")
	var cards: Array[StockCard] = view.get_cards()
	if cards.size() < 2:
		fail("the staged Armory shows %d cards, not 2" % [cards.size()])
		return
	cards[0].grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("armory_board_weapon")
	cards[1].grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("armory_board_equipment")
	await _press_pad(JOY_BUTTON_X)
	await capture("armory_board_compare_next")
	cards[0].grab_focus()
	await _press_pad(JOY_BUTTON_A)
	await capture("armory_board_deals")
	(scene().call(&"get_purchase_panel") as PurchasePanel).step_back()
	await frames(SETTLE_FRAMES)


# The recruit cards with their trait lines; then, the army filled and its first replaceable unit
# carrying a staged weapon, the hand-over rows. Everything staged is taken back.
func _guildhall(seat_run: SeatRun) -> void:
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GUILDHALL)
	await frames(SETTLE_FRAMES)
	var view: GuildhallStockView = scene().call(&"get_stock_view")
	var stock: GuildhallStock = GuildhallStock.pending(campaign().run)
	var indexes: PackedInt32Array = stock.indexes_of(GuildhallStock.CATEGORY_RECRUIT)
	if indexes.is_empty():
		note("no recruit is stocked, so the Guildhall board isn't shot")
		return
	view.card_for(indexes[0]).grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("guildhall_board_recruits")
	var filled: Array[UnitInstance] = _fill_army(seat_run)
	var leaving: PackedStringArray = Guildhall.replaceable_units(seat_run)
	var held: String = "" if leaving.is_empty() else _give_weapon(seat_run, leaving[0])
	var panel: GuildhallPanel = scene().call(&"get_panel")
	view.card_for(indexes[0]).pressed.emit()
	await frames(SETTLE_FRAMES)
	if panel.get_step() == GuildhallPanel.Step.REPLACE and not held.is_empty():
		panel.choose_replaced(leaving[0])
		await frames(SETTLE_FRAMES)
		await capture("guildhall_board_hand_over")
		panel.step_back()
	else:
		note("the army has room or nothing to hand over, so the hand-over isn't shot")
	panel.step_back()
	await frames(SETTLE_FRAMES)
	if not held.is_empty():
		seat_run.unit(leaving[0]).weapon_id = ""
		seat_run.items.erase(held)
	for unit: UnitInstance in filled:
		seat_run.army.erase(unit)


# A pad button pressed and released, as a player would, then settled.
func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = is_down
		tree.root.push_input(event)
	await frames(SETTLE_FRAMES)


# Adds FILL_TYPE units to seat_run's army until it is full, recording nothing; returns them.
func _fill_army(seat_run: SeatRun) -> Array[UnitInstance]:
	var added: Array[UnitInstance] = []
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	while seat_run.army.size() < RunOperations.max_army_size(seat_run, catalog):
		var joining: RecruitOffer = RecruitOffer.make(catalog, FILL_TYPE, "", 1, campaign().ids)
		if joining == null:
			note("no %s to fill the army with" % [FILL_TYPE])
			break
		seat_run.army.append(joining.unit)
		added.append(joining.unit)
	if not added.is_empty():
		note("guildhall boards: the army filled with %d %s" % [added.size(), FILL_TYPE])
	return added


# A new Common weapon the unit unit_id wields in its Weapon slot; its id, empty with a NOTE for
# none.
func _give_weapon(seat_run: SeatRun, unit_id: String) -> String:
	var unit: UnitInstance = seat_run.unit(unit_id)
	var weapon: WeaponDefinition = _wieldable(unit)
	if weapon == null or not unit.weapon_id.is_empty():
		note("the leaving unit can't take a staged weapon, so the hand-over isn't shot")
		return ""
	var item_id: String = campaign().ids.next_item_id(weapon.id)
	seat_run.items[item_id] = ItemInstance.new(item_id, weapon.id)
	unit.weapon_id = item_id
	note("guildhall boards: the leaving unit carries a staged %s" % [weapon.display_name])
	return item_id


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


# The first Common item of kind; null for none.
func _first_common(kind: EffectCatalog.Kind) -> ItemDefinition:
	var kinds: Array[EffectCatalog.Kind] = [kind]
	for definition: ItemDefinition in ItemPools.items_of(EffectCatalog.index(), kinds):
		if definition.rarity == ItemDefinition.Rarity.COMMON:
			return definition
	return null


# The Armory stock category of definition: a weapon's or equipment's.
func _category_of(definition: ItemDefinition, catalog: EffectCatalog.Index) -> String:
	if catalog.weapon(definition.id) != null:
		return ArmoryStock.CATEGORY_WEAPON
	return ArmoryStock.CATEGORY_EQUIPMENT


# Leaves the staged node for the map.
func _leave() -> void:
	node(^"CampaignService").call(&"submit_command", LeaveNodeCommand.new(0))
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)


# Puts the run inside the first node of type reached from its map's floor 1, one node per floor,
# as choosing each would (the screens route by the run's stage). Returns false, with a NOTE and
# nothing changed, for a map with none.
func _stage_node(type: CampaignGraph.NodeType) -> bool:
	var run: CampaignRunState = campaign().run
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
	note("the map has no %s node to stage" % [CampaignGraph.NodeType.find_key(type)])
	return false
