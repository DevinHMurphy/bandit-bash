# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     search_pick_flow_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## Search picks on the Rewards stage, on a real solo run through the real SaveService and
## CampaignService, at 1280×720, a Results staged with an open item pick and three search picks
## (a weapon rack's, then two houses'): the rows follow the item pick, each named for its source;
## the picker shows a pick under its source's title; Enter then the convoy takes the rack's weapon
## through SearchPickCommand, leaving the item pick open; the pad's d-pad and A skip a house's;
## a full convoy asks which item to scrap, so the find isn't lost.[br]
## Writes save files, so it runs only with a test user folder; it deletes user://saves/ before
## and after. It never names an autoload: they are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/victory"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const PICKER_SCENE: String = "res://ui/campaign/victory/item_reward_picker.tscn"

const SAVE_NUMBER: int = 3
const RUN_SEED: int = 0x5E4C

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
	_check.call("search picks: a new solo run starts", (
			err == OK and session != null
	), error_string(err))
	if session != null and _stage(session):
		_test_rows(session)
		_test_take(session)
		_test_skip(session)
		_test_full_convoy(session)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# The Rewards stage lists the item pick, then each search pick in order, named for its source.
func _test_rows(session: CampaignSession) -> void:
	var model: CombatResultsModel = CombatResultsModel.build(session, 0)
	var rewards: Array[VictoryReward] = VictoryRewards.build(model)
	var titles: PackedStringArray = []
	for reward: VictoryReward in rewards:
		titles.append(reward.title)
	_check.call("rows: the item pick, then each search pick named for its source", (
			titles == PackedStringArray([
				"Item pick", "From the weapon rack", "From the house", "From the house",
			])
			and rewards[1].detail == "Choose a weapon, or skip"
			and rewards[2].detail == "Choose a consumable, or skip"
			and not model.can_continue()
	), " | ".join(titles))


# The rack's picker: three cards under "From the weapon rack"; Enter on the first, then the
# convoy, takes it through the search pick, and the item pick stays open.
func _test_take(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	var search: SearchPick = SearchPick.pending(seat_run)[0]
	var picker: Control = _open_picker(SearchPickReward.new(search, 0))
	var panel: ItemPickPanel = picker.call(&"get_pick_panel")
	_check.call("take: three cards and Skip under the rack's title and line", (
			panel.get_offer_cards().size() == OFFERS
			and panel.get_title() == "From the weapon rack"
			and panel.get_detail() == "Choose a weapon, or skip"
			and panel.get_skip_button().visible
	), "%s / %s" % [panel.get_title(), panel.get_detail()])
	var convoy_before: int = seat_run.convoy.size()
	var placement: PlacementPanel = picker.call(&"get_placement_panel")
	_press_key(KEY_ENTER)
	_press_choice(placement, "Send it to the convoy")
	var after: SearchPick = SearchPick.pending(seat_run)[0]
	var item_pick: ItemPick = ItemPick.pending(seat_run)
	_check.call("take: the rack's weapon goes to the convoy; the item pick stays open", (
			after.pick.is_resolved and after.pick.taken == 0
			and seat_run.convoy.size() == convoy_before + 1
			and seat_run.convoy.has(search.pick.offers[0].instance_id)
			and item_pick != null and not item_pick.is_resolved
			and not picker.visible
	), picker.call(&"get_status_text") as String)
	_free(picker)


# A house's picker on the pad: the d-pad steps along to Skip and A skips it.
func _test_skip(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	var search: SearchPick = SearchPick.pending(seat_run)[1]
	var picker: Control = _open_picker(SearchPickReward.new(search, 1))
	var panel: ItemPickPanel = picker.call(&"get_pick_panel")
	for _step: int in OFFERS:
		_press_pad(JOY_BUTTON_DPAD_RIGHT)
	var skip_focused: bool = panel.get_skip_button().has_focus()
	_press_pad(JOY_BUTTON_A)
	var after: SearchPick = SearchPick.pending(seat_run)[1]
	_check.call("skip (pad): the d-pad reaches Skip and A skips the house's pick", (
			skip_focused and panel.get_title() == "From the house"
			and after.pick.is_resolved and after.pick.taken == ItemPick.NOT_TAKEN
			and not picker.visible
	))
	_free(picker)


# The second house's pick with the convoy full: the convoy asks which item to scrap, and the find
# takes its place.
func _test_full_convoy(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	var search: SearchPick = SearchPick.pending(seat_run)[2]
	var filler_id: String = search.pick.offers[2].definition_id
	while not ItemPlacement.is_convoy_full(seat_run, _catalog):
		var filler: String = session.ids.next_item_id(filler_id)
		seat_run.items[filler] = ItemInstance.new(filler, filler_id)
		seat_run.convoy.append(filler)
	var scrapped: String = seat_run.convoy[0]
	var picker: Control = _open_picker(SearchPickReward.new(search, 2))
	var placement: PlacementPanel = picker.call(&"get_placement_panel")
	_press_key(KEY_ENTER)
	_press_choice(placement, "Send it to the convoy")
	_check.call("full convoy: sending a find there asks which convoy item to scrap", (
			placement.visible and placement.get_step() == PlacementPanel.Step.CONVOY_SCRAP
	), str(placement.get_step()))
	var choices: Array[Button] = placement.get_choice_buttons()
	if not choices.is_empty():
		choices[0].pressed.emit()
	var after: SearchPick = SearchPick.pending(seat_run)[2]
	_check.call("full convoy: scrapping one makes room, and the find is kept", (
			after.pick.is_resolved and after.pick.taken == 0
			and not seat_run.convoy.has(scrapped)
			and seat_run.convoy.has(search.pick.offers[0].instance_id)
			and not picker.visible
	), picker.call(&"get_status_text") as String)
	_free(picker)


# Seat 0's run put at a won combat's Results with an open item pick and three search picks: a
# weapon rack's three weapons, then two houses' three consumables each. False, with a failed
# check, when the catalog has too few.
func _stage(session: CampaignSession) -> bool:
	var seat_run: SeatRun = session.run.seat_run(0)
	seat_run.pending_offers.erase(StartingOffer.OFFER_KEY)
	var weapons: Array[ItemDefinition] = _offerable(
			SearchPick.candidates_for(SearchPick.Source.WEAPON_RACK, _catalog)
	)
	var consumables: Array[ItemDefinition] = _offerable(
			SearchPick.candidates_for(SearchPick.Source.HOUSE, _catalog)
	)
	_check.call("staging: the catalog has %d weapons and consumables to offer" % [OFFERS], (
			weapons.size() == OFFERS and consumables.size() == OFFERS
	))
	if weapons.size() < OFFERS or consumables.size() < OFFERS:
		return false
	session.run.flow.stage = RunFlow.Stage.RESULTS
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": [], "level_ups": [],
	}
	var item_pick: ItemPick = _pick_of(session, ItemPick.Slot.WEAPON, weapons)
	item_pick.store(seat_run)
	var picks: Array[SearchPick] = [
		_search_of(session, SearchPick.Source.WEAPON_RACK, weapons),
		_search_of(session, SearchPick.Source.HOUSE, consumables),
		_search_of(session, SearchPick.Source.HOUSE, consumables),
	]
	SearchPick.store_all(seat_run, picks)
	return true


# The first OFFERS of candidates of a rarity a pick offers.
func _offerable(candidates: Array[ItemDefinition]) -> Array[ItemDefinition]:
	var found: Array[ItemDefinition] = []
	for item: ItemDefinition in candidates:
		if found.size() < OFFERS and ItemPick.OFFERED_RARITIES.has(item.rarity):
			found.append(item)
	return found


# An open pick of slot_kind offering items, ids minted from session's allocator.
func _pick_of(
		session: CampaignSession, slot_kind: ItemPick.Slot, items: Array[ItemDefinition]
) -> ItemPick:
	var pick: ItemPick = ItemPick.new()
	pick.slot = slot_kind
	for item: ItemDefinition in items:
		pick.offers.append(ItemPick.Offer.new(item.id, session.ids.next_item_id(item.display_name)))
	return pick


# An open search pick from source offering items.
func _search_of(
		session: CampaignSession, source: SearchPick.Source, items: Array[ItemDefinition]
) -> SearchPick:
	var search: SearchPick = SearchPick.new()
	search.source = source
	search.pick = _pick_of(session, SearchPick.SLOTS[source], items)
	return search


func _open_picker(reward: ItemPickReward) -> Control:
	var scene: PackedScene = load(PICKER_SCENE)
	var picker: Control = scene.instantiate()
	_root.add_child(picker)
	picker.set_anchors_preset(Control.PRESET_TOP_LEFT)
	picker.size = SCREEN_SIZE
	picker.call(&"open", reward, 0)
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
