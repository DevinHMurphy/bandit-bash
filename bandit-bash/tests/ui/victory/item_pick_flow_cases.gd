# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     item_pick_flow_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The victory item picker's flow on a real solo run through the real SaveService and
## CampaignService, at 1280×720, each Results staged with a fresh pick: three cards under "Item
## pick"; Compare (C, pad X) shows WeaponCompare for a weapon and ItemComparison for anything else,
## X cycling the unit and Take going on to the placement; a weapon taken to the convoy; equipment
## equipped on a unit; a pouch item sent to a full convoy, which asks for the item to scrap.[br]
## Writes save files, so it runs only with a test user folder; it deletes user://saves/ before
## and after. It never names an autoload: they are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/victory"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const PICKER_SCENE: String = "res://ui/campaign/victory/item_reward_picker.tscn"

const SAVE_NUMBER: int = 3
const RUN_SEED: int = 0x1C3

# Every pick offers three, as the game's rules do.
const OFFERS: int = 3

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the picker is added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")


## Runs every case. Call only with a test user folder.
func run() -> void:
	_catalog = EffectCatalog.index()
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var session: CampaignSession = _service.get(&"session") as CampaignSession
	_check.call("item pick flow: a new solo run starts", (
			err == OK and session != null
	), error_string(err))
	if session != null:
		_test_weapon(session)
		_test_equipment(session)
		_test_full_convoy(session)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# A weapon pick: three cards titled "Item pick"; C opens Compare on the focused card with the
# weapon table, pad X moves it to the next unit, B backs out to the same card; Take goes on to
# the placement, which sends it to the convoy.
func _test_weapon(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	var pick: ItemPick = _stage_pick(session, ItemPick.Slot.WEAPON, true)
	if pick == null:
		return
	var picker: Control = _open_picker(pick)
	var panel: ItemPickPanel = picker.call(&"get_pick_panel")
	var cards: Array[RewardCard] = panel.get_offer_cards()
	_check.call("pick: three RewardCards and Skip under \"Item pick\" and the slot's line", (
			cards.size() == OFFERS and panel.get_title() == "Item pick"
			and panel.get_detail() == ItemPickReward.SLOT_DETAILS[ItemPick.Slot.WEAPON]
			and panel.get_skip_button() != null and panel.get_skip_button().visible
	), "%d / %s / %s" % [cards.size(), panel.get_title(), panel.get_detail()])
	var compare: ItemPickCompare = picker.call(&"get_compare")
	if cards.size() < 2:
		_free(picker)
		return
	cards[1].grab_focus()
	_press_key(KEY_C)
	var name_1: String = CombatResultsModel.item_name(
			_catalog.item(pick.offers[1].definition_id), pick.offers[1].definition_id
	)
	_check.call("compare (keys): C opens Compare on the focused weapon, with WeaponCompare", (
			compare.visible and compare.get_title().contains(name_1)
			and compare.get_weapon_compare().visible and not compare.get_comparison().visible
			and picker.call(&"get_hint_context") == &"COMPARE"
			and compare.get_take_button().has_focus()
	), "%s / %s" % [compare.get_title(), picker.call(&"get_hint_context")])
	var first_unit: String = compare.get_compared_unit()
	_press_pad(JOY_BUTTON_X)
	var cycled: bool = compare.get_chips().size() < 2 or compare.get_compared_unit() != first_unit
	_check.call("compare (pad): X moves to the next unit that can take it", (
			cycled and compare.visible
	), "%s -> %s" % [first_unit, compare.get_compared_unit()])
	_press_pad(JOY_BUTTON_B)
	_check.call("compare (pad): B backs out to the same card, the pick untouched", (
			not compare.visible and cards[1].has_focus() and picker.visible
			and picker.call(&"get_hint_context") == &"ITEM"
	))
	var placement: PlacementPanel = picker.call(&"get_placement_panel")
	picker.call(&"open_compare")
	compare.get_take_button().pressed.emit()
	_check.call("compare: Take goes on to the placement for that offer", (
			not compare.visible and placement.visible
			and placement.get_step() == PlacementPanel.Step.DESTINATION
			and picker.call(&"get_hint_context") == &"PLACE"
	))
	var convoy_before: int = seat_run.convoy.size()
	_press_choice(placement, "Send it to the convoy")
	var after: ItemPick = ItemPick.pending(seat_run)
	_check.call("take: the weapon goes to the convoy, and the run accepts the pick", (
			after != null and after.is_resolved and after.taken == 1
			and seat_run.convoy.size() == convoy_before + 1
			and seat_run.convoy.has(pick.offers[1].instance_id) and not picker.visible
	), picker.call(&"get_status_text") as String)
	_free(picker)


# An equipment pick: Compare shows ItemComparison, not the weapon table; Enter on a card opens
# the placement, which equips it on a unit with the slot empty.
func _test_equipment(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	var pick: ItemPick = _stage_pick(session, ItemPick.Slot.EQUIPMENT, false)
	if pick == null:
		return
	var picker: Control = _open_picker(pick)
	var panel: ItemPickPanel = picker.call(&"get_pick_panel")
	var compare: ItemPickCompare = picker.call(&"get_compare")
	_check.call("non-weapon pick: its slot's line, three cards", (
			panel.get_offer_cards().size() == OFFERS
			and panel.get_detail() == ItemPickReward.SLOT_DETAILS[ItemPick.Slot.EQUIPMENT]
	), panel.get_detail())
	_press_pad(JOY_BUTTON_X)
	var has_user: bool = not compare.get_compared_unit().is_empty()
	_check.call("compare (pad): X on equipment shows ItemComparison, never WeaponCompare", (
			compare.visible and not compare.get_weapon_compare().visible
			and compare.get_comparison().visible == has_user
			and (has_user or not compare.get_note().is_empty())
	), compare.get_compared_unit())
	_press_key(KEY_ESCAPE)
	_press_key(KEY_ENTER)
	var placement: PlacementPanel = picker.call(&"get_placement_panel")
	var definition: ItemDefinition = _catalog.item(pick.offers[0].definition_id)
	var slot: Loadout.Slot = ItemPlacement.slot_for(definition)
	var target: UnitInstance = null
	for unit: UnitInstance in seat_run.army:
		var problem: String = ItemPlacement.equip_problem(
				seat_run, unit.instance_id, definition, _catalog
		)
		if target == null and problem.is_empty() and ItemPlacement.item_in(unit, slot).is_empty():
			target = unit
	_check.call("non-weapon pick: the army has a unit with that slot empty", target != null)
	if target == null or not placement.visible:
		_free(picker)
		return
	var unit_name: String = CombatResultsModel.unit_name(
			session.ids, seat_run, target.instance_id, _catalog
	)
	_press_choice(placement, "Equip on %s" % [unit_name])
	var after: ItemPick = ItemPick.pending(seat_run)
	_check.call("non-weapon pick: Enter, then a unit, equips it there", (
			after != null and after.is_resolved and after.taken == 0
			and ItemPlacement.item_in(target, slot) == pick.offers[0].instance_id
			and not picker.visible
	), "%s / %s" % [ItemPlacement.item_in(target, slot), picker.call(&"get_status_text")])
	_free(picker)


# A pouch pick with the convoy full: the convoy choice asks which convoy item to scrap, and the
# taken item takes its place.
func _test_full_convoy(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	var pick: ItemPick = _stage_pick(session, ItemPick.Slot.POUCH, false)
	if pick == null:
		return
	while not ItemPlacement.is_convoy_full(seat_run, _catalog):
		var filler: String = session.ids.next_item_id(pick.offers[2].definition_id)
		seat_run.items[filler] = ItemInstance.new(filler, pick.offers[2].definition_id)
		seat_run.convoy.append(filler)
	var scrapped: String = seat_run.convoy[0]
	var picker: Control = _open_picker(pick)
	var placement: PlacementPanel = picker.call(&"get_placement_panel")
	_press_key(KEY_ENTER)
	_press_choice(placement, "Send it to the convoy")
	_check.call("full convoy: sending it there asks which convoy item to scrap", (
			placement.visible and placement.get_step() == PlacementPanel.Step.CONVOY_SCRAP
			and picker.visible
	), str(placement.get_step()))
	var capacity: int = ItemPlacement.convoy_capacity(seat_run, _catalog)
	var choices: Array[Button] = placement.get_choice_buttons()
	if not choices.is_empty():
		choices[0].pressed.emit()
	var after: ItemPick = ItemPick.pending(seat_run)
	_check.call("full convoy: scrapping one makes room, and the run accepts the pick", (
			after != null and after.is_resolved and after.taken == 0
			and seat_run.convoy.size() == capacity and not seat_run.convoy.has(scrapped)
			and seat_run.convoy.has(pick.offers[0].instance_id) and not picker.visible
	), picker.call(&"get_status_text") as String)
	_free(picker)


# Seat 0's run put at a won combat's Results holding a pick of three offers of slot_kind, from
# the rarities a pick offers; with needs_users, each a weapon some unit wields. Null, with a
# failed check, when the catalog has too few.
func _stage_pick(
		session: CampaignSession, slot_kind: ItemPick.Slot, needs_users: bool
) -> ItemPick:
	var seat_run: SeatRun = session.run.seat_run(0)
	seat_run.pending_offers.erase(StartingOffer.OFFER_KEY)
	var found: Array[ItemDefinition] = []
	for item: ItemDefinition in ItemPick.items_for(slot_kind, _catalog):
		if found.size() == OFFERS or not ItemPick.OFFERED_RARITIES.has(item.rarity):
			continue
		if needs_users and ItemUsableBy.wielders(item, seat_run, _catalog).is_empty():
			continue
		found.append(item)
	_check.call("staging: the catalog has %d %s offers" % [OFFERS, ItemPick.SLOT_IDS[slot_kind]], (
			found.size() == OFFERS
	))
	if found.size() < OFFERS:
		return null
	session.run.flow.stage = RunFlow.Stage.RESULTS
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": [], "level_ups": [],
	}
	var pick: ItemPick = ItemPick.new()
	pick.slot = slot_kind
	for item: ItemDefinition in found:
		pick.offers.append(ItemPick.Offer.new(item.id, session.ids.next_item_id(item.display_name)))
	pick.store(seat_run)
	return pick


func _open_picker(pick: ItemPick) -> Control:
	var scene: PackedScene = load(PICKER_SCENE)
	var picker: Control = scene.instantiate()
	_root.add_child(picker)
	picker.set_anchors_preset(Control.PRESET_TOP_LEFT)
	picker.size = SCREEN_SIZE
	picker.call(&"open", ItemPickReward.new(pick), 0)
	return picker


func _free(picker: Control) -> void:
	_root.remove_child(picker)
	picker.free()


# Presses the shown placement choice whose words start with prefix; a failed check if none does.
func _press_choice(placement: PlacementPanel, prefix: String) -> void:
	var shown: PackedStringArray = []
	for choice: Button in placement.get_choice_buttons():
		var text: String = PlacementPanel.choice_text(choice)
		shown.append(text)
		if text.begins_with(prefix) and not choice.disabled:
			choice.pressed.emit()
			return
	_check.call("placement: a choice starts \"%s\"" % [prefix], false, " | ".join(shown))


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)


func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = is_down
		_root.push_input(event, true)
