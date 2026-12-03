# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     480_guildhall.gd
# Author:
# Created:  November 20, 2026
# Modified: December 2, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## From the map: a Guildhall (its stock as rolled on entry), a full army's recruit (the unit to
## replace, units carrying nothing priced to recruit at once, then the hand-over at Best fit of
## the first, which carries a staged real weapon; an army with room is filled with archers for
## these and emptied after), a rune with every slot full (the discard choice), the re-roll list,
## and every card the seat can't afford. The node is staged on the run (the screens route by the
## run's stage), then left, so the group ends on the map; staged gold, runes, weapon and units are
## put back first.[br]
## Needs: the map, as the armory shots leave it (470_armory).

# SceneRouter.Screen.GUILDHALL (the script can't name the autoload; see the base).
const SCREEN_GUILDHALL: int = 17

# Gold staged so every card can be bought. Units: gold.
const STAGED_GOLD: int = 300

# The unit type a roomy army is filled with for the replacement shots.
const FILL_TYPE: String = "archer"

# The rune staged into empty slots for the discard shot.
const STAGED_RUNE: String = "mend"


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the guildhall shots need the map (screen %d)" % [router_screen()])
		return true
	if not _stage_node(CampaignGraph.NodeType.GUILDHALL):
		return true
	var seat_run: SeatRun = campaign().run.seat_run(0)
	var gold: int = seat_run.gold
	var runes: Dictionary = seat_run.capture_runes()
	seat_run.gold = STAGED_GOLD
	note("guildhall shots: the seat's gold staged at %d" % [STAGED_GOLD])
	await goto(SCREEN_GUILDHALL, "guildhall")
	await _replace()
	await _rune_discard(seat_run)
	await _reroll()
	seat_run.gold = 0
	note("refused shot: the seat's gold staged at 0")
	await goto(SCREEN_GUILDHALL, "guildhall_refused_gold")
	seat_run.gold = gold
	seat_run.restore_runes(runes)
	node(^"CampaignService").call(&"submit_command", LeaveNodeCommand.new(0))
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return true


# The first recruit's card pressed: with the army full (filled for the shots when it has room),
# the unit to replace, then the hand-over for the first unit that can leave; backed out.
func _replace() -> void:
	var view: GuildhallStockView = scene().call(&"get_stock_view")
	var panel: GuildhallPanel = scene().call(&"get_panel")
	var stock: GuildhallStock = GuildhallStock.pending(campaign().run)
	var indexes: PackedInt32Array = stock.indexes_of(GuildhallStock.CATEGORY_RECRUIT)
	if indexes.is_empty():
		note("no recruit is stocked, so the hand-over isn't shot")
		return
	var seat_run: SeatRun = campaign().run.seat_run(0)
	var filled: Array[UnitInstance] = _fill_army(seat_run)
	var leaving: PackedStringArray = Guildhall.replaceable_units(seat_run)
	# Units start on their defaults, and replacing one that carries nothing recruits at once, so
	# the first that can leave carries a staged real weapon for the hand-over.
	var held: String = "" if leaving.is_empty() else _give_weapon(seat_run.unit(leaving[0]))
	view.card_for(indexes[0]).pressed.emit()
	await frames(SETTLE_FRAMES)
	if panel.get_step() != GuildhallPanel.Step.REPLACE:
		note("the army has room, so the replacement isn't shot")
		panel.step_back()
	else:
		await capture("guildhall_replace")
		if not held.is_empty():
			panel.choose_replaced(leaving[0])
			await frames(SETTLE_FRAMES)
			await capture("guildhall_hand_over")
			panel.step_back()
		panel.step_back()
		await frames(SETTLE_FRAMES)
	_take_weapon(seat_run, leaving, held)
	for unit: UnitInstance in filled:
		seat_run.army.erase(unit)


# Adds FILL_TYPE units on their defaults to seat_run's army until it is full, as the Guildhall
# would but recording nothing, so the replacement can be shot; returns them, for taking out after.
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
		note("guildhall shots: the army filled with %d %s for the replacement" % [
			added.size(), FILL_TYPE,
		])
	return added


# Puts a new Common weapon unit wields in its Weapon slot; returns its id, empty with a NOTE
# when none fits.
func _give_weapon(unit: UnitInstance) -> String:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var types: PackedStringArray = ItemPlacement.weapon_types_of(unit, catalog)
	var kinds: Array[EffectCatalog.Kind] = [EffectCatalog.Kind.WEAPON]
	for definition: ItemDefinition in ItemPools.items_of(catalog, kinds):
		var weapon: WeaponDefinition = definition as WeaponDefinition
		if (
				weapon != null and weapon.rarity == ItemDefinition.Rarity.COMMON
				and types.has(weapon.weapon_type) and unit.weapon_id.is_empty()
		):
			var item_id: String = campaign().ids.next_item_id(weapon.id)
			campaign().run.seat_run(0).items[item_id] = ItemInstance.new(item_id, weapon.id)
			unit.weapon_id = item_id
			note("hand-over shot: the leaving unit carries a staged %s" % [weapon.display_name])
			return item_id
	note("no Common weapon fits the leaving unit, so the hand-over isn't shot")
	return ""


# Takes the staged weapon held back off the first unit of leaving.
func _take_weapon(seat_run: SeatRun, leaving: PackedStringArray, held: String) -> void:
	if held.is_empty() or leaving.is_empty():
		return
	seat_run.unit(leaving[0]).weapon_id = ""
	seat_run.items.erase(held)


# Every rune slot filled, then the first rune's card pressed: the discard choice; backed out.
func _rune_discard(seat_run: SeatRun) -> void:
	var stock: GuildhallStock = GuildhallStock.pending(campaign().run)
	var indexes: PackedInt32Array = stock.indexes_of(GuildhallStock.CATEGORY_RUNE)
	if indexes.is_empty():
		note("no rune is stocked, so the discard isn't shot")
		return
	for slot: int in SeatRun.RUNE_SLOT_COUNT:
		if seat_run.rune_slots[slot].is_empty():
			seat_run.rune_slots[slot] = SeatRun.RuneSlot.new(
					campaign().ids.next_rune_id(STAGED_RUNE), STAGED_RUNE
			)
	note("discard shot: every rune slot staged full")
	var view: GuildhallStockView = scene().call(&"get_stock_view")
	var panel: GuildhallPanel = scene().call(&"get_panel")
	view.card_for(indexes[0]).pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("guildhall_rune_discard")
	panel.step_back()
	await frames(SETTLE_FRAMES)


# Re-roll pressed: each living unit with its price, the commander refused; backed out.
func _reroll() -> void:
	var panel: GuildhallPanel = scene().call(&"get_panel")
	(scene().call(&"get_reroll_button") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)
	await capture("guildhall_reroll")
	panel.step_back()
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
